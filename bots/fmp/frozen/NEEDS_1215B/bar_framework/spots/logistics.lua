-- bar_framework/spots/logistics.lua  (2026-12-10, the Supreme bot: the one owner of transport orders)
-- User 2026-12-10: "The macro is a lot more building one con and then transporting nanos around to follow it ... Capping all the t1 mexs as
-- fast as t1 cons and transports allow".  Two services, both on air_transport.lua (AT.Move: LOAD on the cargo, UNLOAD at the spot):
--   * Fly(cargo, x, z, cb): carry a builder to a job (the planner chose "fly" because it beats walking, FlyEta); cb(true|false) on landing.
--   * Nanos follow the work: every FOLLOW_EVERY frames, the active job with the most build work left and fewer than NANO_PER_JOB nanos in
--     reach (NANO_R) gets the nearest idle nano flown to a spot beside it -- when the flight is shorter than the time the nano would save.
-- A transport carries one unit (T1); what it can lift is AT.CanCarry (unit mass vs transportMass), so a nano too heavy for the light
-- transport simply is not picked.  Transports nobody is using wait where they are.
--
--   local LG = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/logistics.lua")
--   local L = LG.New(S)
--   L.FlyEta(cargo, x, z) -> seconds (nil = no free transport can carry it)
--   L.Fly(cargo, x, z, cb) -> true | false
--   L.Update(frame)
local AT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/air_transport.lua")
local LOG = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/log.lua")

local M = {}

M.CFG = {
    OVERHEAD_S   = 6,       -- load + unload + climb, seconds, on top of the flight
    FOLLOW_EVERY = 10,      -- frames between nano-follow passes
    MOVES_PER_PASS = 2,     -- nanos sent per pass, at most
    NANO_PER_JOB = 4,       -- nanos in reach a long job wants
    NANO_R       = 380,     -- a nano's reach (armnanotc buildDistance 400, less a margin)
    NANO_MIN_LEFT_S = 8,    -- a job with less work left than this (at its current BP) gets no nanos flown
    NANO_IDLE_F  = 45,      -- frames a nano must have been idle before it is moved
    FLY_TIMEOUT  = 60 * 30,
    LOGI_EVERY_SAFE = 5,    -- (the park check runs once a second: frame % 30 below this, at the 6 Hz logistics tick)
    -- (user 2026-12-12: "it drops a con on the mex spot so the con needs to walk out of the way and then place the mex. Just drop it next to
    -- it where the con is in range still") a builder is set down DROP_REACH x its build distance (at most DROP_MAX) short of the job, on the
    -- side it comes from
    DROP_REACH   = 0.7,
    DROP_MAX     = 110,
    -- (user 2026-12-12: "have one transport that flies around a nano with the con so it goes faster") BUDDY teams: a transport kept for one
    -- nano that it sets down beside each new job of one T1 con
    BUDDY        = 0,
    BUDDY_EVERY  = 15,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function Pos(u) local x, _, z = Spring.GetUnitPosition(u); return x, z end

function M.New(S)
    local C = M.CFG
    local L = { cb = {}, cargoOf = {}, nanoIdleSince = {}, followF = 0, flights = 0, flightsFailed = 0, nanoMoves = 0,
                canCarry = {}, incoming = {}, parkedAt = {}, teams = {}, buddyT = {}, buddyN = {} }

    local function freeTransports()
        local out = {}
        for _, t in ipairs(S.byClass.transport or {}) do
            if not AT.Job(t) and S.units[t] and S.units[t].built and not (S.tasks and S.tasks.ReservedBy(t)) and not L.buddyT[t] then out[#out + 1] = t end
        end
        return out
    end

    local function carries(tDef, uDef)
        if not (tDef and uDef) then return false end      -- (a unit that just died)
        local k = tDef .. ":" .. uDef
        local v = L.canCarry[k]
        if v == nil then
            local ok, why = AT.CanCarry(tDef, uDef)
            v = ok and true or false
            L.canCarry[k] = v
            S.log(string.format("[SUP] carry %s -> %s: %s%s", UnitDefs[tDef].name, UnitDefs[uDef].name, tostring(v), why and (" (" .. why .. ")") or ""))
        end
        return v
    end

    local function bestTransport(cargo, x, z)
        local cdef = Spring.GetUnitDefID(cargo)
        local cx, cz = Pos(cargo)
        if not (cdef and cx) then return nil end
        local best, bt = nil, math.huge
        for _, t in ipairs(freeTransports()) do
            local tdef = Spring.GetUnitDefID(t)
            if tdef and carries(tdef, cdef) then
                local tx, tz = Pos(t)
                local sp = math.max(1, UnitDefs[tdef].speed or 100)
                local s = (D(tx, tz, cx, cz) + D(cx, cz, x, z)) / sp + C.OVERHEAD_S
                if s < bt then best, bt = t, s end
            end
        end
        return best, bt
    end

    function L.FlyEta(cargo, x, z)
        local t, s = bestTransport(cargo, x, z)
        return t and s or nil
    end

    function L.Fly(cargo, x, z, cb, _)
        local t = bestTransport(cargo, x, z)
        if not t then return false end
        Spring.GiveOrderToUnit(cargo, (CMD and CMD.STOP) or 0, {}, {})
        -- a builder: set down in reach of the job, not on it
        local cdef = Spring.GetUnitDefID(cargo)
        local bd = cdef and UnitDefs[cdef].isBuilder and (UnitDefs[cdef].buildDistance or 0) or 0
        if bd > 0 then
            local cx, cz = Pos(cargo)
            local dd = cx and D(cx, cz, x, z) or 0
            local off = math.min(C.DROP_REACH * bd, C.DROP_MAX)
            if dd > off then
                local nx, nz = x + (cx - x) / dd * off, z + (cz - z) / dd * off
                if (Spring.GetGroundHeight(nx, nz) or 0) > 0 or (Spring.GetGroundHeight(x, z) or 0) <= 0 then x, z = nx, nz end
            end
        end
        local job, why = AT.Move(t, cargo, x, z, S.frame, { timeout = C.FLY_TIMEOUT, arrive = 160, force = true })
        if not job then
            S.log("[SUP] fly refused: " .. tostring(why))
            return false
        end
        L.cb[t] = cb
        L.cargoOf[t] = cargo
        L.flights = L.flights + 1
        return true
    end

    -- the nanos follow the work
    local function follow(frame)
        local nanoDef = nil
        local jobs = S.tasks.Active()
        local best, bestLeft = nil, 0
        for _, j in ipairs(jobs) do
            if j.uid and Spring.ValidUnitID(j.uid) and j.state == "build" then
                local _, _, _, _, prog = Spring.GetUnitHealth(j.uid)
                local bt = UnitDefs[j.def] and UnitDefs[j.def].buildTime or 0
                local bp = (S.BuildPowerAt and S.BuildPowerAt(j.x, j.z, j.builder)) or 1
                local left = (1 - (prog or 0)) * bt / math.max(bp, 1)
                local near = S.NanosNear(j.x, j.z, C.NANO_R) + (L.incoming[j.id] or 0)
                if left > C.NANO_MIN_LEFT_S and near < C.NANO_PER_JOB and left > bestLeft then best, bestLeft = j, left end
            end
        end
        if not best then return end
        -- the nearest idle nano (idle a while, not already near a long job)
        local pick, pd = nil, math.huge
        for _, n in ipairs(S.byClass.nano or {}) do
            local u = S.units[n]
            if u and u.built and not L.cargoMoving(n) and not S.tasks.ReservedBy(n) and not L.buddyN[n] and (frame - (L.nanoIdleSince[n] or frame)) >= C.NANO_IDLE_F then
                local d = D(u.x, u.z, best.x, best.z)
                if d > C.NANO_R and d < pd then pick, pd = n, d end
            end
        end
        if not pick then return end
        local t, s = bestTransport(pick, best.x, best.z)
        if not t or s > bestLeft * 0.6 then
            if not t then S.flyDemand = (S.flyDemand or 0) + 0.2 end
            return
        end
        -- a spot beside the job where the nano can stand
        nanoDef = Spring.GetUnitDefID(pick)
        local site = S.FindSite and S.FindSite(nanoDef, best.x, best.z, { minR = 90, maxR = C.NANO_R - 60, step = 40 })
        if not site then return end
        Spring.GiveOrderToUnit(pick, (CMD and CMD.STOP) or 0, {}, {})
        local job = AT.Move(t, pick, site.x, site.z, frame, { timeout = C.FLY_TIMEOUT, arrive = 120, force = true })
        if not job then return end
        local target = best
        L.cargoOf[t] = pick
        L.incoming[target.id] = (L.incoming[target.id] or 0) + 1
        L.cb[t] = function()
            L.incoming[target.id] = math.max(0, (L.incoming[target.id] or 1) - 1)
            if target.uid and Spring.ValidUnitID(target.uid) and Spring.ValidUnitID(pick) then
                Spring.GiveOrderToUnit(pick, (CMD and CMD.REPAIR) or 40, { target.uid }, {})
            end
        end
        L.nanoMoves = L.nanoMoves + 1
        if LOG.On("PLAN") then S.log(string.format("[SUP] nano %d -> job %s (%s) %.0f elmos, %.0f s flight for %.0f s of work", pick, target.kind,
            UnitDefs[target.def].name, pd, s, bestLeft)) end
    end

    -- the buddy teams: transport + nano + T1 con; the nano is set down beside each new job of the con
    local function buddies(frame)
        for i = 1, C.BUDDY do
            local tm = L.teams[i] or {}
            L.teams[i] = tm
            local function ok(u) return u and Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) and S.units[u] and S.units[u].built end
            if not ok(tm.t) then if tm.t then L.buddyT[tm.t] = nil end; tm.t = nil end
            if not ok(tm.nano) then if tm.nano then L.buddyN[tm.nano] = nil end; tm.nano = nil end
            if not ok(tm.con) then tm.con = nil end
            if not tm.nano then
                local best, bd
                for _, n in ipairs(S.byClass.nano or {}) do
                    local u = S.units[n]
                    if u and u.built and not L.buddyN[n] and not L.cargoMoving(n) and not S.tasks.ReservedBy(n)
                        and (frame - (L.nanoIdleSince[n] or frame)) >= C.NANO_IDLE_F then
                        local d = D(u.x, u.z, S.base.x, S.base.z)
                        if not bd or d < bd then best, bd = n, d end
                    end
                end
                if best then tm.nano = best; L.buddyN[best] = true end
            end
            if tm.nano and not tm.t then
                local ndef = Spring.GetUnitDefID(tm.nano)
                for _, t in ipairs(freeTransports()) do
                    local tdef = Spring.GetUnitDefID(t)
                    if tdef and carries(tdef, ndef) then tm.t = t; L.buddyT[t] = true; break end
                end
            end
            if not tm.con then
                local nx, nz
                if tm.nano then nx, nz = Pos(tm.nano) end
                local best, bd
                for _, c in ipairs(S.byClass.con or {}) do
                    local j = S.tasks.JobOf(c)
                    local taken = false
                    for k, o in ipairs(L.teams) do if k ~= i and o.con == c then taken = true end end
                    if not taken and j and j.builder == c and S.units[c] and S.units[c].built then
                        local d = nx and D(S.units[c].x, S.units[c].z, nx, nz) or 0
                        if not bd or d < bd then best, bd = c, d end
                    end
                end
                tm.con = best
            end
            local j = tm.con and S.tasks.JobOf(tm.con)
            if tm.t and tm.nano and j and j.builder == tm.con and not AT.Job(tm.t) and j ~= tm.lastJob then
                local nx, nz = Pos(tm.nano)
                if nx and D(nx, nz, j.x, j.z) > C.NANO_R - 80 then
                    local ndef = Spring.GetUnitDefID(tm.nano)
                    local site = S.FindSite and S.FindSite(ndef, j.x, j.z, { minR = 80, maxR = 260, step = 40 })
                    if site then
                        Spring.GiveOrderToUnit(tm.nano, (CMD and CMD.STOP) or 0, {}, {})
                        local mv = AT.Move(tm.t, tm.nano, site.x, site.z, frame, { timeout = C.FLY_TIMEOUT, arrive = 120, force = true })
                        if mv then
                            local nano, con, job = tm.nano, tm.con, j
                            L.cargoOf[tm.t] = nano
                            L.cb[tm.t] = function()
                                if job.uid and Spring.ValidUnitID(job.uid) then Spring.GiveOrderToUnit(nano, (CMD and CMD.REPAIR) or 40, { job.uid }, {})
                                elseif Spring.ValidUnitID(con) then Spring.GiveOrderToUnit(nano, (CMD and CMD.GUARD) or 25, { con }, {}) end
                            end
                            tm.lastJob = j
                        end
                    end
                else
                    tm.lastJob = j
                    if Spring.ValidUnitID(tm.con) then Spring.GiveOrderToUnit(tm.nano, (CMD and CMD.GUARD) or 25, { tm.con }, {}) end
                end
            elseif tm.t and not AT.Job(tm.t) and tm.con then
                -- between jobs: the transport waits over the con
                local cx, cz = Pos(tm.con)
                local tx, tz = Pos(tm.t)
                if cx and tx and D(cx, cz, tx, tz) > 300 then Spring.GiveOrderToUnit(tm.t, (CMD and CMD.MOVE) or 10, { cx, Spring.GetGroundHeight(cx, cz) or 0, cz }, {}) end
            end
        end
    end

    function L.cargoMoving(u)
        for t, c in pairs(L.cargoOf) do if c == u and AT.Job(t) then return true end end
        return false
    end

    function L.Update(frame)
        for _, job in ipairs(AT.Update(frame)) do
            local t = job.transport or job.tid
            local cb = t and L.cb[t]
            if job.state ~= "done" then L.flightsFailed = L.flightsFailed + 1 end
            if t then L.cb[t], L.cargoOf[t], L.parkedAt[t] = nil, nil, nil end
            if cb then cb(job.state == "done") end
        end
        -- idle nanos: not building anything
        for _, n in ipairs(S.byClass.nano or {}) do
            if Spring.GetUnitIsBuilding(n) then L.nanoIdleSince[n] = nil
            elseif not L.nanoIdleSince[n] then L.nanoIdleSince[n] = frame end
        end
        -- S.transportPark (the army module sets it: the front bot lab, where the Centurions come out): free transports wait there, not
        -- where their last job ended (user 2026-12-11: "I saw one made but then it just does nothing ... have it pre move to the bot lab")
        if S.transportPark and frame % 30 < C.LOGI_EVERY_SAFE then
            local px, pz = S.transportPark.x, S.transportPark.z
            for _, t in ipairs(freeTransports()) do
                local tx, tz = Pos(t)
                if tx and D(tx, tz, px, pz) > 300 and L.parkedAt[t] ~= px .. ":" .. pz then
                    Spring.GiveOrderToUnit(t, (CMD and CMD.MOVE) or 10, { px + 80, Spring.GetGroundHeight(px, pz) or 0, pz + 80 }, {})
                    L.parkedAt[t] = px .. ":" .. pz
                elseif tx and D(tx, tz, px, pz) <= 300 then
                    L.parkedAt[t] = px .. ":" .. pz
                end
            end
        end
        if C.BUDDY > 0 and frame % C.BUDDY_EVERY < 5 then buddies(frame) end
        if frame - L.followF >= C.FOLLOW_EVERY then
            L.followF = frame
            for _ = 1, C.MOVES_PER_PASS do follow(frame) end
        end
    end

    function L.Busy()
        local n = 0
        for t, _ in pairs(L.cargoOf) do if AT.Job(t) then n = n + 1 end end
        return n
    end

    return L
end

return M
