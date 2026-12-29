-- bar_framework/spots/army/duel_prod.lua  (2026-12-15, DUEL_v2: what the vehicle plants make in a normal-map 1v1)
-- The replay study (knowledge/bar_play/README.md, principles 3-4): "match the army, out-build the economy, then cash it in" -- winners
-- spend 29% on eco and 36% on army at 5-10 min, losers over-build army (43%) and still trade worse.  So the army is sized to the enemy army
-- we have SEEN (x MATCH, never under a floor that grows with time), and over-building stops at OVER x that unless metal floats.
-- The cons come first while there are spots to take (the study: ~5-6 cons by 5:00, ~10-14 by 10:00; Comet Catcher's top players 5-8).
-- Composition (section 3, the Cortex vehicle core): Rascals early (scout, kill cons), Incisors in bulk, Pounders against a light swarm or
-- from ~7 min, a Wolverine per 6 against static, Brutes from ~11 min.  A second plant from 5:00 when the first is busy and metal is there
-- (top players: 2 labs by 7-10 min).
-- Owns every lab the opener hands over or that is built later (S.labHold[lab] = "army"); the eco's unit wants go through CON_CURVE.
-- Publishes P.armyV, P.enemyV, P.want, S.armyReserveM.  Row: [ARMY] prod ... each minute.
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")

local M = {}

M.CFG = {
    DEPTH        = 2,
    CON_CURVE    = { { 0, 3 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 10, 10 }, { 14, 12 } },   -- cons wanted alive by minute (capped by the planner's work)
    CON_MAX      = 14,
    CON_ARMY_MIN = 0.6,       -- a con jumps the queue only while the army is at least this share of its want (or we have < 2 cons)
    FLOOR        = { { 0, 0 }, { 3, 250 }, { 5, 800 }, { 8, 2000 }, { 12, 4200 }, { 16, 7000 }, { 22, 11000 } },  -- army value floor
    MATCH        = 1.15,      -- want = max(floor, MATCH x the enemy army seen in the last ENEMY_MEMORY s)
    OVER         = 1.3,       -- the labs stop at OVER x want ...
    FLOAT_M      = 400,       -- ... unless the metal bank is over this (top players bank 200-450 all game: a float is cashed in as army)
    ENEMY_MEMORY = 90,
    RASCALS      = 3, RASCAL_ALIVE = 3, RASCAL_UNTIL = 7 * 60,
    POUNDER_FROM = 7 * 60, POUNDER_PER = 4, LIGHT_SWARM = 6, LIGHT_COST = 170,
    WOLF_PER     = 6, WOLF_STATIC = 2,
    BRUTE_FROM   = 11 * 60, BRUTE_PER = 1,  -- from then one Brute per BRUTE_PER Incisors
    LABS_CURVE   = { { 0, 1 }, { 5, 2 }, { 12, 3 } },   -- vehicle plants wanted by minute ...
    LAB_INC      = { [2] = 22, [3] = 55 },               -- ... with this much metal income for the n-th
    LAB_BANK     = 300, LAB_BUSY = 0.85,                 -- ... and metal banked or the plants busy this share of the time
    ROW_EVERY    = 1800,
}

local ARMY = { rascal = true, incisor = true, pounder = true, wolverine = true, brute = true }

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function curve(c, x)
    if x <= c[1][1] then return c[1][2] end
    for i = 2, #c do
        if x <= c[i][1] then
            local a, b = c[i - 1], c[i]
            return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
        end
    end
    return c[#c][2]
end

function M.New(A)
    local C, S = M.CFG, A.S
    local P = { armyV = 0, enemyV = 0, want = 0, busy = {}, madeK = {}, lastRow = -1e9, labJobs = 0 }

    local function queueOf(lab)
        local q = Spring.GetFactoryCommands(lab, C.DEPTH + 4)
        return type(q) == "table" and q or {}
    end

    local function armyLabs()
        local out = {}
        for _, l in ipairs(S.byClass.lab or {}) do
            local u = S.units[l]
            if u and u.built then
                if S.labHold[l] == nil and l ~= S.mainLab then S.labHold[l] = "army" end
                if S.labHold[l] == "army" then out[#out + 1] = l end
            end
        end
        return out
    end

    local function enemyPicture(f)
        local I = A.intel
        local v, light, def = 0, 0, 0
        local f0 = f - C.ENEMY_MEMORY * 30
        for _, r in pairs(I.rec) do
            if not r.prior and r.armed then
                if r.kind == "unit" and r.f >= f0 and not (UnitDefs[r.def] and UnitDefs[r.def].canFly) then
                    v = v + (r.value or 0)
                    if (r.value or 0) < C.LIGHT_COST then light = light + 1 end
                elseif r.kind == "def" then
                    def = def + 1
                end
            end
        end
        return v, light, def
    end

    local function pickArmy(lab, ld, t, tally)
        local function n(k) return A.Count(k) + (tally[k] or 0) end
        local function can(k) return CAT.Def(k, ld) end
        if t < C.RASCAL_UNTIL and (A.made.rascal or 0) + (tally.rascal or 0) < C.RASCALS and n("rascal") < C.RASCAL_ALIVE and can("rascal") then
            return "rascal"
        end
        local inc = n("incisor")
        if (P.light >= C.LIGHT_SWARM or t >= C.POUNDER_FROM) and n("pounder") * C.POUNDER_PER < inc and can("pounder") then return "pounder" end
        if P.def >= C.WOLF_STATIC and n("wolverine") * C.WOLF_PER < inc and can("wolverine") then return "wolverine" end
        if t >= C.BRUTE_FROM and n("brute") * C.BRUTE_PER < inc and can("brute") then return "brute" end
        if can("incisor") then return "incisor" end
        return nil
    end

    local function wantLab(f, t, labs)
        if P.labJob and not P.labJob.ended then return end
        local n = #labs
        if n >= math.floor(curve(C.LABS_CURVE, t / 60)) then return end
        local r = S.res
        if r.m.inc < (C.LAB_INC[n + 1] or 1e9) then return end
        local busy = 0
        for _, l in ipairs(labs) do busy = busy + (P.busy[l] or 0) end
        busy = busy / math.max(1, n)
        if not (r.m.cur > C.LAB_BANK or busy >= C.LAB_BUSY) then return end
        -- a free ground con nearest the base builds it, beside the plants (toward the enemy, offset sideways)
        local best, bd
        for _, u in ipairs(S.byClass.con or {}) do
            local i = S.units[u]
            if i and i.built and not S.tasks.Busy(u) then
                local d = D(i.x, i.z, S.base.x, S.base.z)
                if not bd or d < bd then best, bd = u, d end
            end
        end
        if not best then return end
        local def = CAT.Def("vlab", S.units[best].def)
        if not def then return end
        local fx, fz = S.FrontPoint(120)
        local ux, uz = S.map.ex - S.base.x, S.map.ez - S.base.z
        local l = math.max(1, math.sqrt(ux * ux + uz * uz))
        local side = (n % 2 == 1) and 1 or -1
        local px, pz = fx - uz / l * 300 * side, fz + ux / l * 300 * side
        local site = S.FindSite(def, px, pz, { facing = S.LabFacing(), maxR = 800 })
        if not site then return end
        local bdef = UnitDefs[S.units[best].def]
        P.labJobs = P.labJobs + 1
        P.labJob = S.tasks.Start({ key = "duel:lab" .. P.labJobs, kind = "vlab", def = def, x = site.x, z = site.z, facing = S.LabFacing(),
                                   builder = best, method = "walk", eta = bd / math.max(1, bdef.speed or 50),
                                   build = (UnitDefs[def].buildTime or 5000) / math.max(1, bdef.buildSpeed or 90) })
        A.Log(string.format("prod %s: plant #%d by con %d at %.0f,%.0f (inc %.1f bank %.0f busy %.2f)", A.Clock(f), n + 1, best, site.x, site.z,
            r.m.inc, r.m.cur, busy))
    end

    function P.Tick(f)
        local t = (f - (S.startF or 0)) / 30
        local labs = armyLabs()
        -- our army, the enemy's
        local av = 0
        for _, info in pairs(A.units) do if ARMY[info.kind] then av = av + A.Value(info.def) end end
        P.armyV = av
        P.enemyV, P.light, P.def = enemyPicture(f)
        P.want = math.max(curve(C.FLOOR, t / 60), C.MATCH * P.enemyV)
        local r = S.res
        local floating = r.m.cur > C.FLOAT_M
        -- cons
        local cons = (S.count.con or 0)
        local qCons = 0
        local tally = {}                       -- queued (and queued this tick) per kind
        for _, l in ipairs(labs) do
            for _, c in ipairs(queueOf(l)) do
                local k = c.id < 0 and CAT.KindOf(-c.id)
                if k == "vcon" or k == "con" then qCons = qCons + 1 elseif k then tally[k] = (tally[k] or 0) + 1 end
            end
        end
        local conTarget = math.min(C.CON_MAX, math.floor(curve(C.CON_CURVE, t / 60)), cons + ((S.wants or {}).con or 0))
        local reserve = 0
        for _, lab in ipairs(labs) do
            local q = queueOf(lab)
            P.busy[lab] = 0.9 * (P.busy[lab] or 0) + 0.1 * ((#q > 0) and 1 or 0)
            local lq = P.lastQ and P.lastQ[lab]
            local inFlight = lq and f - lq.f < 60 and #q < lq.n         -- (the order lag: our last order is not in the queue yet)
            if #q < C.DEPTH and not inFlight then
                local ld = S.units[lab].def
                local kind
                if cons + qCons < conTarget and (av >= C.CON_ARMY_MIN * P.want or cons + qCons < 2) and CAT.Def("con", ld) then
                    kind = "con"
                    qCons = qCons + 1
                elseif av < P.want * C.OVER or floating then
                    kind = pickArmy(lab, ld, t, tally)
                end
                local def = kind and CAT.Def(kind, ld)
                if def then
                    Spring.GiveOrderToUnit(lab, -def, {}, {})
                    P.lastQ = P.lastQ or {}
                    P.lastQ[lab] = { f = f, n = #q + 1 }
                    tally[kind] = (tally[kind] or 0) + 1
                    P.madeK[kind] = (P.madeK[kind] or 0) + 1
                    if ARMY[kind] then av = av + A.Value(def) * 0.5 end      -- (half: it is not out yet; keeps one tick from over-queueing)
                end
            end
            if av < P.want then
                local u = S.units[lab]
                local bp = (UnitDefs[u.def].buildSpeed or 100) + S.NanoBP(u.x, u.z, 380)
                local hd = CAT.Def("incisor", u.def)
                if hd then reserve = reserve + bp * (UnitDefs[hd].metalCost or 0) / math.max(1, UnitDefs[hd].buildTime or 1) end
            end
        end
        S.armyReserveM = reserve
        wantLab(f, t, labs)
        if f - P.lastRow >= C.ROW_EVERY then
            P.lastRow = f
            local parts = {}
            for _, k in ipairs({ "rascal", "incisor", "pounder", "wolverine", "brute" }) do
                parts[#parts + 1] = string.format("%s %d/%d", k, A.Count(k), A.made[k] or 0)
            end
            A.Log(string.format("prod %s want %.0f army %.0f enemy %.0f light %d def %d labs %d cons %d/%d reserve %.1f | %s", A.Clock(f), P.want,
                P.armyV, P.enemyV, P.light, P.def, #labs, cons, conTarget, reserve, table.concat(parts, " ")))
        end
    end

    return P
end

return M
