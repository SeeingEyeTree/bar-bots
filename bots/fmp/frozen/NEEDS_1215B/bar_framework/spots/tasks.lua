-- bar_framework/spots/tasks.lua  (2026-12-10, the Supreme bot: carries out build jobs; the one owner of builder orders)
-- The planner decides WHAT and WHO (planner.lua); this file gives the orders and follows each job to its end:
--   start -> (fly: logistics carries the builder) -> walk + build (the engine walks a builder to a build order) -> the unit appears
--   (UnitCreated with builderID) -> it is finished (UnitFinished) = done.
-- A job fails when its builder dies, its build order was dropped (the first command is no longer ours and nothing was started), or it runs
-- past its deadline.  A failed site gets a cooldown in the planner.  BAR's unit_auto_repair_idle_builders gives idle builders orders in real
-- games, so a job never reads "idle" from an empty queue (CLAUDE.md): it checks that its own command is still first.
--
--   local TK = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/tasks.lua")
--   local T = TK.New(S)          S = the runtime state (S.frame, S.log)
--   T.Start(job)                 job = { kind, def, x, z, facing, builder, method = "walk"|"fly", eta, spot, site, reclaimFirst }
--   T.Assist(job, uid)           another builder helps (GUARD the builder until the unit exists, then REPAIR it)
--   T.Busy(uid) / T.JobOf(uid)   a builder with a job (or helping one)
--   T.Reserve(uid, owner) / T.Unreserve(uid)   keep a unit out of the planner (opener, logistics cargo)
--   T.Update(frame)              -> list of jobs that ended this call (job.state = "done" | "failed", job.why)
--   T.UnitCreated(uid, defID, builderID)  T.UnitFinished(uid)  T.UnitDestroyed(uid)
local M = {}

M.GRACE = 75            -- frames after an order before "the first command is not ours" means it was dropped.  It must be longer than
                        -- the order lag: the default 3-process server lags 72 frames in the opening (DUEL_v2 game 1, 2026-12-15:
                        -- at 75 every commander job "dropped" and no lab went up); runtime cfg.tasks = { GRACE = ... } sets it
M.MIN_DEADLINE = 45 * 30
M.SLACK = 2.5           -- deadline = start + SLACK x (eta + build) + MIN_DEADLINE

local CMD_REPAIR = (CMD and CMD.REPAIR) or 40
local CMD_GUARD = (CMD and CMD.GUARD) or 25
local CMD_RECLAIM = (CMD and CMD.RECLAIM) or 90
local CMD_STOP = (CMD and CMD.STOP) or 0

function M.New(S)
    local T = { jobs = {}, byUnit = {}, reserved = {}, nextId = 1, ended = {} }

    local function firstCmd(uid)
        local q = Spring.GetUnitCommands(uid, 1)
        return q and q[1]
    end

    local function giveBuild(job)
        local b = job.builder
        local y = Spring.GetGroundHeight(job.x, job.z) or 0
        if Spring.Pos2BuildPos then            -- the engine's own snap (footprint grid; a geo must sit square on its vent)
            local sx, sy, sz = Spring.Pos2BuildPos(job.def, job.x, y, job.z, job.facing or 0)
            if sx then job.x, y, job.z = sx, sy, sz end
        end
        local opts = {}
        if job.reclaimFirst and job.oldUid and Spring.ValidUnitID(job.oldUid) then
            Spring.GiveOrderToUnit(b, CMD_RECLAIM, { job.oldUid }, {})
            opts = { "shift" }
        end
        Spring.GiveOrderToUnit(b, -job.def, { job.x, y, job.z, job.facing or 0 }, opts)
        job.orderF = S.frame
        job.state = "build"
    end

    local function finish(job, state, why)
        if job.ended then return end
        job.ended = true
        job.state, job.why, job.endF = state, why, S.frame
        T.jobs[job.id] = nil
        if T.byUnit[job.builder] == job then T.byUnit[job.builder] = nil end
        for _, h in ipairs(job.helpers or {}) do if T.byUnit[h] == job then T.byUnit[h] = nil end end
        T.ended[#T.ended + 1] = job
    end

    function T.Start(job)
        job.id = T.nextId; T.nextId = T.nextId + 1
        job.startF = S.frame
        job.helpers = job.helpers or {}
        job.deadline = S.frame + math.floor(M.SLACK * ((job.eta or 0) + (job.build or 0)) * 30) + M.MIN_DEADLINE
        T.jobs[job.id] = job
        T.byUnit[job.builder] = job
        if job.method == "fly" and S.logistics then
            job.state = "fly"
            local ok = S.logistics.Fly(job.builder, job.x, job.z, function(done)
                if job.ended then return end
                if done then giveBuild(job) else giveBuild(job) end      -- a failed flight still walks
            end, job.flyFrom)
            if not ok then giveBuild(job) end
        else
            giveBuild(job)
        end
        return job
    end

    -- a GUARD job: the builder helps a lab (or any unit) for `secs` seconds, then is free again
    function T.StartGuard(job, target, secs)
        job.id = T.nextId; T.nextId = T.nextId + 1
        job.startF = S.frame
        job.helpers = {}
        job.guard = target
        job.untilF = S.frame + math.floor((secs or 30) * 30)
        job.deadline = job.untilF + 30
        job.state = "guard"
        T.jobs[job.id] = job
        T.byUnit[job.builder] = job
        Spring.GiveOrderToUnit(job.builder, CMD_GUARD, { target }, {})
        return job
    end

    function T.Assist(job, uid)
        if not job or job.ended then return end
        local old = T.byUnit[uid]
        if old and old ~= job then return end
        job.helpers[#job.helpers + 1] = uid
        T.byUnit[uid] = job
        if job.uid and Spring.ValidUnitID(job.uid) then
            Spring.GiveOrderToUnit(uid, CMD_REPAIR, { job.uid }, {})
        else
            Spring.GiveOrderToUnit(uid, CMD_GUARD, { job.builder }, {})
        end
    end

    function T.Cancel(job, why)
        if not job or job.ended then return end
        if Spring.ValidUnitID(job.builder) then Spring.GiveOrderToUnit(job.builder, CMD_STOP, {}, {}) end
        for _, h in ipairs(job.helpers or {}) do if Spring.ValidUnitID(h) then Spring.GiveOrderToUnit(h, CMD_STOP, {}, {}) end end
        finish(job, "failed", why or "cancelled")
    end

    function T.Busy(uid) return T.byUnit[uid] ~= nil or T.reserved[uid] ~= nil end
    function T.JobOf(uid) return T.byUnit[uid] end
    function T.Reserve(uid, owner) T.reserved[uid] = owner or true end
    function T.Unreserve(uid) T.reserved[uid] = nil end
    function T.ReservedBy(uid) return T.reserved[uid] end

    function T.UnitCreated(uid, defID, builderID)
        local job = builderID and T.byUnit[builderID]
        if job and not job.uid and defID == job.def then
            job.uid = uid
            job.createdF = S.frame
            for _, h in ipairs(job.helpers) do
                if Spring.ValidUnitID(h) then Spring.GiveOrderToUnit(h, CMD_REPAIR, { uid }, {}) end
            end
            if S.onJobCreated then S.onJobCreated(job) end
        end
    end

    function T.UnitFinished(uid)
        for _, job in pairs(T.jobs) do
            if job.uid == uid then finish(job, "done"); return job end
        end
    end

    function T.UnitDestroyed(uid)
        T.reserved[uid] = nil
        local job = T.byUnit[uid]
        if job and job.builder == uid then
            -- the builder died: a started unit is left to the helpers / the planner's next job on that site
            finish(job, "failed", "builder died")
        elseif job then
            T.byUnit[uid] = nil
        end
        for _, j in pairs(T.jobs) do
            if j.uid == uid then finish(j, "failed", "unit died") end
        end
    end

    function T.Update(frame)
        for _, job in pairs(T.jobs) do
            if not Spring.ValidUnitID(job.builder) or Spring.GetUnitIsDead(job.builder) then
                finish(job, "failed", "builder gone")
            elseif job.guard then
                if frame >= job.untilF or not Spring.ValidUnitID(job.guard) then
                    Spring.GiveOrderToUnit(job.builder, CMD_STOP, {}, {})
                    finish(job, "done")
                end
            elseif frame > job.deadline then
                if Spring.ValidUnitID(job.builder) then Spring.GiveOrderToUnit(job.builder, CMD_STOP, {}, {}) end
                finish(job, "failed", "deadline")
            elseif job.state == "build" and not job.uid and frame - (job.orderF or frame) > M.GRACE then
                local c = firstCmd(job.builder)
                local ours = c and (c.id == -job.def or (job.reclaimFirst and c.id == CMD_RECLAIM))
                if not ours then
                    local q = Spring.GetUnitCommands(job.builder, 3) or {}
                    local d = {}
                    for _, qc in ipairs(q) do d[#d + 1] = tostring(qc.id) .. (qc.params and qc.params[1] and ("@" .. math.floor(qc.params[1])) or "") end
                    finish(job, "failed", "order dropped (queue " .. (#d > 0 and table.concat(d, ",") or "empty") .. ")")
                end
            elseif job.state == "build" and job.uid then
                -- the unit exists; if it is gone (reclaimed, killed) UnitDestroyed ended the job.  A builder that wandered off (e.g. an
                -- engine auto-repair) is put back on it.
                local c = firstCmd(job.builder)
                if frame - (job.nudgeF or 0) > 90 and not (c and (c.id == -job.def or c.id == CMD_REPAIR)) and Spring.ValidUnitID(job.uid) then
                    Spring.GiveOrderToUnit(job.builder, CMD_REPAIR, { job.uid }, {})
                    job.nudgeF = frame
                end
            end
        end
        local out = T.ended          -- everything that ended since the last call (callins included)
        T.ended = {}
        return out
    end

    function T.Active()
        local out = {}
        for _, j in pairs(T.jobs) do out[#out + 1] = j end
        return out
    end

    return T
end

return M
