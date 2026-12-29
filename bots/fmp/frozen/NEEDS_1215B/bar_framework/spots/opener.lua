-- bar_framework/spots/opener.lua  (2026-12-10, the Supreme bot: the one fixed part of the game -- the user's opening)
-- User 2026-12-10: "The 3 instantly place a arm bot lab, 2 ticks then 1 con, con places nano, after nano you place air lab ... I think
-- other front commander should also instantly build a lab an make rez bots to relcaim trees."  One of the 3 is Cortex ("cortex t1 air has
-- better utility"): it places the air lab, so the transports are Cortex.
-- Roles come from where the commanders stand, not from a table: the TRIO is the largest group of commanders within TRIO_R of each other
-- (they spawned together at the front); the REZ commander is the one nearest the enemy outside it.  Everything else -- the other
-- commanders -- belongs to the planner from the first tick.  The trio stays on the opening the whole way (lab, helping the lab make its
-- Ticks and con, the nano, the air lab: "everything happens much faster" with 3 commanders' build power on each step), then goes to the
-- planner.  The opener's steps are jobs on tasks.lua like any other, so the planner sees their builders as busy.
--
--   local OP = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/opener.lua")
--   local O = OP.New(S)  ;  O.Init()  ;  O.Update(frame)  ;  O.UnitCreated(uid, def, builder)  ;  O.UnitFinished(uid, def)
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")

local M = {}

M.CFG = {
    TRIO_R   = 350,       -- commanders this close at the start are the lab trio
    TICKS    = 2,
    CONS     = 1,
    SCOUT_SPOTS = 3,      -- a Tick visits this many enemy mex spots nearest our front
    REZ_GUARD_N = 3,      -- the rez commander helps its lab until this many rez bots are out
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(S)
    local C = M.CFG
    local O = { stage = "init", trio = {}, labUid = nil, rezLab = nil, conUid = nil, nanoUid = nil, airUid = nil }

    local function pos(u) local x, _, z = Spring.GetUnitPosition(u); return x, z end

    local function startJob(kind, builder, x, z, facing, extra)
        local def = CAT.Def(kind, Spring.GetUnitDefID(builder))
        if not def then S.log("[SUP] opener: " .. kind .. " not buildable by " .. tostring(builder)); return nil end
        local site = S.FindSite(def, x, z, { facing = facing, maxR = 600 })
        if not site then S.log("[SUP] opener: no site for " .. kind); return nil end
        local job = S.tasks.Start({ key = "opener:" .. kind .. ":" .. builder, kind = kind, def = def, x = site.x, z = site.z,
                                    facing = facing, builder = builder, method = "walk", eta = 0, build = 20, opener = true })
        if extra then for k, v in pairs(extra) do job[k] = v end end
        S.log(string.format("[SUP] opener %s: %s by %s at %.0f,%.0f", S.Clock(S.frame), UnitDefs[def].name,
            UnitDefs[Spring.GetUnitDefID(builder)].name, site.x, site.z))
        return job
    end

    function O.Init()
        local coms = {}
        for _, u in ipairs(S.byClass.commander or {}) do
            local x, z = pos(u)
            if x then coms[#coms + 1] = { u = u, x = x, z = z, f = CAT.Faction(Spring.GetUnitDefID(u)) } end
        end
        -- the trio: the largest group within TRIO_R of a member
        local best = {}
        for _, c in ipairs(coms) do
            local g = {}
            for _, o in ipairs(coms) do if D(c.x, c.z, o.x, o.z) <= C.TRIO_R then g[#g + 1] = o end end
            if #g > #best then best = g end
        end
        local ex, ez = S.map.ex, S.map.ez
        if #best < 2 then           -- no group: the commander nearest the enemy plays the trio alone
            table.sort(coms, function(a, b) return D(a.x, a.z, ex, ez) < D(b.x, b.z, ex, ez) end)
            best = { coms[1] }
        end
        O.trio = best
        local inTrio = {}
        local tx, tz = 0, 0
        for _, c in ipairs(best) do inTrio[c.u] = true; tx, tz = tx + c.x, tz + c.z end
        tx, tz = tx / #best, tz / #best
        S.base = { x = tx, z = tz }
        for _, c in ipairs(best) do
            if c.f == "arm" and not O.armA then O.armA = c.u end
            if c.f == "cor" and not O.cor then O.cor = c.u end
        end
        O.armA = O.armA or best[1].u
        O.cor = O.cor or O.armA
        local rez, rd = nil, math.huge
        for _, c in ipairs(coms) do
            if not inTrio[c.u] then
                local d = D(c.x, c.z, ex, ez)
                if d < rd then rez, rd = c, d end
            end
        end
        O.rezCom = rez and rez.u
        local roles = {}
        for _, c in ipairs(coms) do
            roles[#roles + 1] = string.format("%d:%s%s@%.0f,%.0f", c.u, c.f or "?",
                (c.u == O.armA and "(lab)") or (c.u == O.cor and "(air)") or (inTrio[c.u] and "(trio)") or (c.u == O.rezCom and "(rez)") or "",
                c.x, c.z)
        end
        S.log("[SUP] opener roles: " .. table.concat(roles, " "))

        -- the bot lab now (the trio together), and the rez lab
        local facing = S.LabFacing()
        O.labJob = startJob("lab", O.armA, tx + (ex - tx) * 0.04, tz + (ez - tz) * 0.04, facing)
        if O.labJob then
            for _, c in ipairs(best) do if c.u ~= O.armA then S.tasks.Assist(O.labJob, c.u) end end
        end
        if O.rezCom then
            local x, z = pos(O.rezCom)
            O.rezJob = startJob("lab", O.rezCom, x, z, facing)
        end
        O.stage = "lab"
    end

    -- a fresh unit out of the opener's lab
    function O.UnitCreated(uid, def, builder)
        if builder and builder == O.labUid then
            if CAT.KindOf(def) == "con" and not O.conUid then
                O.conUid = uid
                S.tasks.Reserve(uid, "opener")
            end
        end
    end

    local function scout(uid)
        -- the Tick runs to the enemy's spots nearest our front and stays there (vision; the drop module will use it next session)
        local spots = {}
        for _, s in ipairs(S.map.mex) do
            if not s.ours then spots[#spots + 1] = { s = s, d = D(s.x, s.z, S.base.x, S.base.z) } end
        end
        table.sort(spots, function(a, b) return a.d < b.d end)
        local first = true
        local k = (O.ticksOut or 0)
        O.ticksOut = k + 1
        for i = 1 + k, math.min(#spots, C.SCOUT_SPOTS + k) do
            local s = spots[i].s
            Spring.GiveOrderToUnit(uid, (CMD and CMD.MOVE) or 10, { s.x, Spring.GetGroundHeight(s.x, s.z) or 0, s.z }, first and {} or { "shift" })
            first = false
        end
    end

    function O.UnitFinished(uid, def)
        if CAT.KindOf(def) == "tick" and O.labUid then scout(uid) end
    end

    function O.Update(frame)
        if O.stage == "init" then return end
        -- the bot lab: 2 Ticks then a con, then hand the lab to labs.lua
        if O.labJob and O.labJob.state == "done" and not O.labUid then
            O.labUid = O.labJob.uid
            S.labHold[O.labUid] = "opener"
            local ld = Spring.GetUnitDefID(O.labUid)
            local tick, con = CAT.Def("tick", ld), CAT.Def("con", ld)
            for _ = 1, C.TICKS do if tick then Spring.GiveOrderToUnit(O.labUid, -tick, {}, {}) end end
            for _ = 1, C.CONS do if con then Spring.GiveOrderToUnit(O.labUid, -con, {}, {}) end end
            S.log(string.format("[SUP] opener %s: bot lab up, queued %d ticks + %d con", S.Clock(frame), C.TICKS, C.CONS))
            -- the trio helps the lab make them
            for _, c in ipairs(O.trio) do
                if Spring.ValidUnitID(c.u) and not S.tasks.Busy(c.u) then
                    S.tasks.Reserve(c.u, "opener")
                    Spring.GiveOrderToUnit(c.u, (CMD and CMD.GUARD) or 25, { O.labUid }, {})
                end
            end
        end
        if O.labJob and O.labJob.state == "failed" and not O.labUid and not O.retried then
            O.retried = true
            O.labJob = startJob("lab", O.armA, S.base.x, S.base.z, S.LabFacing())
        end
        if O.rezJob and O.rezJob.state == "done" and not O.rezLab then
            O.rezLab = O.rezJob.uid
            S.rezLab = O.rezLab
            S.log(string.format("[SUP] opener %s: rez lab up", S.Clock(frame)))
            if O.rezCom and Spring.ValidUnitID(O.rezCom) and not S.tasks.Busy(O.rezCom) then
                S.tasks.Reserve(O.rezCom, "opener")
                Spring.GiveOrderToUnit(O.rezCom, (CMD and CMD.GUARD) or 25, { O.rezLab }, {})
                O.rezGuard = true
            end
        end
        if O.rezGuard and ((S.count.rez or 0) >= C.REZ_GUARD_N or not Spring.ValidUnitID(O.rezLab)) then
            O.rezGuard = false
            S.tasks.Unreserve(O.rezCom)
        end
        -- the con places a nano by the lab
        if O.conUid and not O.nanoJob and Spring.ValidUnitID(O.conUid) then
            local _, _, _, _, prog = Spring.GetUnitHealth(O.conUid)
            if prog and prog >= 1 then
                S.tasks.Unreserve(O.conUid)
                local lx, _, lz = Spring.GetUnitPosition(O.labUid)
                O.nanoJob = startJob("nano", O.conUid, lx, lz, 0) or { state = "failed" }
                if O.labUid then S.labHold[O.labUid] = nil end      -- the lab's own queue is done: labs.lua has it now
                for _, c in ipairs(O.trio) do                       -- the trio helps the nano up
                    if Spring.ValidUnitID(c.u) and S.tasks.ReservedBy(c.u) == "opener" then
                        if O.nanoJob.id then S.tasks.Assist(O.nanoJob, c.u) end
                        S.tasks.Unreserve(c.u)
                    end
                end
            end
        end
        -- after the nano: the air lab, by the Cortex commander, the con helping
        if O.nanoJob and O.nanoJob.state ~= "build" and O.nanoJob.state ~= "fly" and not O.airJob then
            local b = O.cor
            if b and Spring.ValidUnitID(b) then
                local j = S.tasks.JobOf(b)
                if j and not j.opener then S.tasks.Cancel(j, "opener: air lab") end
                local x, z = S.base.x, S.base.z
                O.airJob = startJob("airlab", b, x, z, S.LabFacing())
                if O.airJob then
                    -- the rest of the trio and the con help (taken off whatever the planner gave them)
                    local helpers = { O.conUid }
                    for _, c in ipairs(O.trio) do if c.u ~= b then helpers[#helpers + 1] = c.u end end
                    for _, h in ipairs(helpers) do
                        if h and Spring.ValidUnitID(h) then
                            local hj = S.tasks.JobOf(h)
                            if hj and hj ~= O.airJob and not hj.opener and hj.builder == h then S.tasks.Cancel(hj, "opener: air lab") end
                            if not S.tasks.JobOf(h) then S.tasks.Assist(O.airJob, h) end
                        end
                    end
                end
            end
            if not O.airJob then O.airJob = { state = "failed" } end
        end
        if O.airJob and (O.airJob.state == "done" or O.airJob.state == "failed") and not S.openerDone then
            S.openerDone = true
            S.log(string.format("[SUP] opener %s: done (air lab %s)", S.Clock(frame), O.airJob.state))
        end
    end

    return O
end

return M
