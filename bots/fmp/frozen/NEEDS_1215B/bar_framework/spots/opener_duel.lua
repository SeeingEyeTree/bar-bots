-- bar_framework/spots/opener_duel.lua  (2026-12-15, DUEL_v2: the 1v1 opening on a normal metal-spot map; runtime OPENER = "opener_duel")
-- The replay study (knowledge/bar_play/README.md section 1; 82 top-player openings): the commander builds 2-3 mexes, then 3-5 energy, then
-- the factory (median ~0:50), then more energy; the first con comes at ~1:10; a Cortex vehicle plant makes 1-3 Rascals and cons, then
-- Incisors.  Comet Catcher has wind 1-4, so the energy is solars, put BEHIND the base (away from the enemy) so the eco is off the approach.
-- User 2026-12-15 (plan review): "The commander needs to assist the lab in general.  You need the 300 bp on the lab to spend and get out new
-- cons when you can.  After the first few nanos it matters less but until then it is important.  You also want to put the com on low prio
-- and expanding cons on high prio."  So after the lab the commander GUARDs it (leaving only for a solar when energy stalls, or a nano at the
-- lab when metal banks) until NANOS_UNTIL nanos stand at the lab; then the planner has it (spots/duel_eco.lua leashes it to home).
-- The commander's builder priority is LOW from the first frame (duel_eco keeps it there).
--
-- The lab's opening queue is QUEUE; then the lab is the army's (S.labHold = "army": spots/army/duel_prod.lua), or labs.lua's without one.
-- Publishes S.mainLab, S.BackPoint(d) / S.FrontPoint(d) (points d elmos behind / ahead of the base on the line to the enemy), S.openerDone
-- (commander released), S.comFree.
--
--   local OP = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/opener_duel.lua")
--   local O = OP.New(S)  ;  O.Init()  ;  O.Update(frame)  ;  O.UnitCreated(uid, def, builder)  ;  O.UnitFinished(uid, def)
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")

local M = {}

M.CFG = {
    MEXES        = 3,         -- mexes first (the nearest own spots) ...
    MEX_R        = 450,       -- ... within this of the start (eco_sim 2026-12-15: a third mex 550 out + solars behind put the lab at 1:22)
    SOLARS_PRE   = 3,         -- solars before the lab
    SOLARS_POST  = 0,         -- solars after it
    LAB          = "vlab",    -- the factory kind (catalog): the vehicle plant
    LAB_AHEAD    = 160,       -- the lab sits this far toward the enemy from the start (its door faces the enemy)
    BACK         = 110,       -- the opening solars go round a point this far behind the start (the commander is standing there)
    QUEUE        = { "con", "rascal", "con", "con", "rascal", "con" },   -- the lab's opening queue
    NANOS_UNTIL  = 3,         -- the commander guards the lab until this many nanos stand at it
    NANO_R       = 380,       -- "at the lab": within this (the cons build them: a commander cannot build a nano)
    STALL_E_FRAC = 0.10,      -- energy stall: the bank under this share of storage, income under STALL_PULL x the pull ...
    STALL_PULL   = 1.0,
    STALL_M      = 100,       -- ... metal banked over this (metal is not what binds) ...
    STALL_E_PER_M = 16,       -- ... and energy income under this x metal income
    PRIO_LOW     = true,      -- the commander's builder priority LOW from the first frame
}

local CMD_GUARD = (CMD and CMD.GUARD) or 25
local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(S)
    local C = M.CFG
    local O = { stage = "init", steps = {}, made = 0, labUid = nil, com = nil }

    local function prioCmd()
        local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
        return (gc and gc.PRIORITY) or 34571
    end

    -- the line from our base to the enemy's (unit vector), and points along it
    local function axis()
        local dx, dz = S.map.ex - S.base.x, S.map.ez - S.base.z
        local l = math.max(1, math.sqrt(dx * dx + dz * dz))
        return dx / l, dz / l
    end
    function S.BackPoint(d)
        local ux, uz = axis()
        local x = math.max(64, math.min(S.map.W - 64, S.base.x - ux * d))
        local z = math.max(64, math.min(S.map.Z - 64, S.base.z - uz * d))
        return x, z
    end
    function S.FrontPoint(d)
        local ux, uz = axis()
        return S.base.x + ux * d, S.base.z + uz * d
    end

    local function startJob(kind, x, z, facing, extra)
        local com = O.com
        local bdef = Spring.GetUnitDefID(com)
        local def = bdef and CAT.Def(kind, bdef)
        if not def then S.log("[SUP] opener: " .. kind .. " not buildable by the commander"); return nil end
        local tx, tz = x, z
        if not (extra and extra.spot) then
            local site = S.FindSite(def, x, z, { facing = facing, maxR = (extra and extra.maxR) or 600 })
            if not site then S.log("[SUP] opener: no site for " .. kind); return nil end
            tx, tz = site.x, site.z
        end
        local bt = UnitDefs[def].buildTime or 1000
        local job = { key = (extra and extra.key) or ("opener:" .. kind .. ":" .. S.frame), kind = kind, def = def, x = tx, z = tz,
                      facing = facing or 0, builder = com, method = "walk", eta = 0, build = bt / 300, opener = true,
                      spot = extra and extra.spot }
        job = S.tasks.Start(job)
        S.log(string.format("[SUP] opener %s: %s at %.0f,%.0f", S.Clock(S.frame), UnitDefs[def].name, tx, tz))
        return job
    end

    function O.Init()
        O.com = (S.byClass.commander or {})[1]
        if not O.com then O.stage = "done"; S.openerDone = true; return end
        S.tasks.Reserve(O.com, "opener")
        if C.PRIO_LOW then Spring.GiveOrderToUnit(O.com, prioCmd(), { 0 }, {}) end
        local cx, cz = S.base.x, S.base.z
        -- the nearest own mex spots
        local spots = {}
        for _, s in ipairs(S.map.mex) do
            local d = D(s.x, s.z, cx, cz)
            if s.ours and d <= C.MEX_R then spots[#spots + 1] = { s = s, d = d } end
        end
        table.sort(spots, function(a, b) return a.d < b.d end)
        for i = 1, math.min(C.MEXES, #spots) do O.steps[#O.steps + 1] = { kind = "mex", spot = spots[i].s } end
        for _ = 1, C.SOLARS_PRE do O.steps[#O.steps + 1] = { kind = "solar" } end
        O.steps[#O.steps + 1] = { kind = C.LAB, lab = true }
        for _ = 1, C.SOLARS_POST do O.steps[#O.steps + 1] = { kind = "solar" } end
        O.stage = "steps"
        O.step = 0
        S.log(string.format("[SUP] opener duel: %d steps (%d mexes, %d + %d solars, %s)", #O.steps, math.min(C.MEXES, #spots), C.SOLARS_PRE,
            C.SOLARS_POST, C.LAB))
    end

    function O.UnitCreated(uid, def, builder)
        if builder and builder == O.labUid then O.made = O.made + 1 end
    end
    function O.UnitFinished(uid, def) end

    local function nanosAtLab()
        if not O.labUid then return 0 end
        local u = S.units[O.labUid]
        if not u then return 0 end
        local n = 0
        for _, nu in ipairs(S.byClass.nano or {}) do
            local i = S.units[nu]
            if i and i.built and D(i.x, i.z, u.x, u.z) <= C.NANO_R then n = n + 1 end
        end
        return n
    end

    local function labUp(frame)
        local lab = O.labUid
        S.mainLab = lab
        S.labHold[lab] = "opener"
        local ld = Spring.GetUnitDefID(lab)
        local n = 0
        for _, kind in ipairs(C.QUEUE) do
            local def = CAT.Def(kind, ld)
            if def then Spring.GiveOrderToUnit(lab, -def, {}, {}); n = n + 1 end
        end
        O.queued = n
        S.log(string.format("[SUP] opener %s: lab up (%s), queued %d", S.Clock(frame), UnitDefs[ld].name, n))
    end

    local function release(frame, why)
        if O.com and S.tasks.ReservedBy(O.com) == "opener" then S.tasks.Unreserve(O.com) end
        S.openerDone, S.comFree = true, true
        O.stage = "done"
        S.log(string.format("[SUP] opener %s: commander to the planner (%s)", S.Clock(frame), why))
    end

    function O.Update(frame)
        if O.stage == "init" or O.stage == "done" then
            if O.stage == "done" then O.LabQueue(frame) end
            return
        end
        local com = O.com
        if not com or not Spring.ValidUnitID(com) or Spring.GetUnitIsDead(com) then O.stage = "done"; S.openerDone = true; return end
        O.LabQueue(frame)
        -- the commander is fleeing (duel_eco took it): wait
        if S.tasks.ReservedBy(com) ~= "opener" then return end
        local job = O.curJob                   -- (tasks.JobOf forgets a job once it ends)
        if job and not job.ended then return end
        O.curJob = nil
        if O.stage == "steps" then
            if job and job.lab then
                if job.state == "done" and job.uid then O.labUid = job.uid; labUp(frame)
                elseif job.state == "failed" and not O.labRetry then
                    O.labRetry = true
                    O.step = O.step - 1                -- once more, at the base
                end
            end
            O.step = O.step + 1
            local st = O.steps[O.step]
            if not st then
                if O.labUid then O.stage = "assist" else release(frame, "no lab") end
                return
            end
            local nj
            if st.kind == "mex" then
                if st.spot.state == "free" then
                    nj = startJob("mex", st.spot.x, st.spot.z, 0, { spot = st.spot, key = "mex:" .. st.spot.i })
                end
            elseif st.lab then
                local fx, fz = S.FrontPoint(O.labRetry and 0 or C.LAB_AHEAD)
                nj = startJob(st.kind, fx, fz, S.LabFacing(), { maxR = 700 })
                if nj then nj.lab = true end
            else
                local bx, bz = S.BackPoint(C.BACK)
                nj = startJob(st.kind, bx, bz, 0)
            end
            O.curJob = nj
            return
        end
        if O.stage == "assist" then
            if not O.labUid or not Spring.ValidUnitID(O.labUid) then release(frame, "lab gone"); return end
            local n = nanosAtLab()
            if n >= C.NANOS_UNTIL then release(frame, n .. " nanos at the lab"); return end
            local r = S.res
            local lu = S.units[O.labUid]
            local eb = S.duel_eco and S.duel_eco.energyBound
            if eb or (r.e.cur < C.STALL_E_FRAC * r.e.stor and r.e.inc < C.STALL_PULL * r.e.pull and r.m.cur > C.STALL_M
               and r.e.inc < C.STALL_E_PER_M * math.max(1, r.m.inc)) then
                local bx, bz = S.BackPoint(C.BACK)
                O.curJob = startJob("solar", bx, bz, 0)
                O.guarding, O.guardF = false, nil
                return
            end
            local q = Spring.GetUnitCommands(com, 1)
            local c = q and q[1]
            -- (every tick: eco_sim drops a factory GUARD, and a 1-2 s gap there cost 30% of the income at 10:00; in BAR the GUARD stays, so
            -- this re-sends only while the order is in flight)
            if not (c and c.id == CMD_GUARD) then
                Spring.GiveOrderToUnit(com, CMD_GUARD, { O.labUid }, {})
                O.guarding, O.guardF = true, frame
            end
        end
    end

    -- the lab's opening queue out: the lab goes to the army (or to labs.lua)
    function O.LabQueue(frame)
        local lab = O.labUid
        if not lab or O.labFreed then return end
        if not Spring.ValidUnitID(lab) then O.labFreed = true; return end
        local q = Spring.GetFactoryCommands(lab, 1)
        local n = type(q) == "table" and #q or (q or 0)
        if O.made >= (O.queued or 0) and n == 0 then
            O.labFreed = true
            S.labHold[lab] = S.army and "army" or nil
            S.log(string.format("[SUP] opener %s: lab queue out (%d made), lab to %s", S.Clock(frame), O.made, S.army and "the army" or "labs.lua"))
        end
    end

    return O
end

return M
