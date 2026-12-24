-- bar_framework/line_transition/strat_bp.lua
-- STRAT_BP (2026-12-23, user: "add a idea of 'strategic' bp ... a bunch of nanos that are near each other so they can all reach and work on the same kind of thing.  The spine is
-- good at continuous production but there is not anything right now that can build anything very very quickly.  All you need is a bunch of nanos and some open space and a con of
-- every type to make any lab.  If the play is make tigers for 2.5 min you can drop a t2 vech lab and start printing tigers, [then] all the nanos can eat the lab and drop t2 air labs
-- ..."; questions #146).  Build times: 20 nanos (4,600 metal) make a T2 lab in 7 s, a Tiger in 3.5 s, a gantry in 17 s, a Demon in 28 s; a Tiger play pulls 200 m/s and 2,900 e/s.
--   LT.CFG.STRAT_BP = { INC = 300, NANOS = 20, MIN_NANOS = 8, EVERY_S = 150, SHARE = 0.2,
--                       PLAYS = { { LAB = "corgant", UNIT = "cordemon", CONS = { "coracv", "coraca" }, MIN = 2, MAX = 6, INC = 1500 },
--                                 { LAB = "coravp", UNIT = "correap", CONS = { "corcv" }, MIN = 12, MAX = 30 } } }
--   PAD     from INC metal income on: open ground for a gantry, off the bands and the spine's lattice, near the base on the side away from the enemy; a con of ours puts NANOS nanos
--           round three sides of it, the fourth is the way out.  Lost nanos are put back, not while an enemy is within 1100.
--           Ground to the side of the bands counts double its distance sideways (SIDE): there it stands outside the walls on the raid lane (s2, lost at 11:04).  A pad that lost
--           its lab and has under MIN_NANOS left is given up; the next one goes elsewhere.
--   PLAY    every EVERY_S the entry of PLAYS with the best score (see NEXT PLAY below) whose INC is met and whose lab one of our cons can place: its lab goes onto the pad, every nano on it, then UNIT x (SHARE of the metal made in EVERY_S / its cost, MIN..MAX), high priority, every nano on the unit in the lab.
--           An entry's FIRST { UNIT, MAX }: that unit instead while the ground is not won (needs.lua WON -> mb.groundLead) and there are under MAX of it; looked at for every unit
--           ordered (games s1 / s2: 365 Tigers against Brutes and Gators killed 0.55 / 0.33 of their cost, Banishers 2.7 / 3.8).
--   NEXT    the same lab again: it stays.  Another one: the nanos eat it first (all its metal comes back).
--   CONS    taken from the line / the con broker when needed and kept (CB.Reserve); none there: one is ordered from a lab.
-- The lab controller leaves the pad's lab alone (T.stratLab, macro_runtime TileLabHold).  [SBP] rows.
local M = {}
local CBM = VFS.Include("LuaUI/Widgets/bar_framework/con_broker.lua")
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")

function M.Install(X)
    local Clock = X.Clock
    local function Log(f, fmt, ...) Spring.Echo("[SBP] " .. Clock(f or 0) .. " " .. string.format(fmt, ...)) end
    local function Alive(id) return id ~= nil and Spring.GetUnitDefID(id) ~= nil and not Spring.GetUnitIsDead(id) end
    local DIR = { [0] = { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
    -- nano spots: { to the side, to the front }; the sides first, then the back
    local SPOTS = {}
    for _, s in ipairs({ 128, 176 }) do
        for _, f in ipairs({ 0, -48, 48, -96, 96 }) do SPOTS[#SPOTS + 1] = { s, f }; SPOTS[#SPOTS + 1] = { -s, f } end
    end
    for _, f in ipairs({ -128, -176 }) do for _, s in ipairs({ 0, -48, 48, -96, 96 }) do SPOTS[#SPOTS + 1] = { s, f } end end

    local function Can(def, x, z, f)
        local o = Spring.TestBuildOrder(def.id, x, Spring.GetGroundHeight(x, z) or 0, z, f or 0)
        return o and o ~= 0
    end
    local function World(p, s, f)                                      -- pad coordinates -> world
        local d = DIR[p.f]
        return p.x + d[1] * f + d[2] * s, p.z + d[2] * f - d[1] * s
    end

    local function Site(T, C, bad)
        local big, nd = UnitDefNames["corgant"], UnitDefNames["cornanotc"]
        if not (big and nd) then return end
        local cells, n, cx, cz = {}, 0, 0, 0                           -- the ground the bands plan to use, 64 a cell
        for _, L in ipairs({ T.L.slots or {}, T.L.nanos or {} }) do
            for _, c in ipairs(L) do
                cells[math.floor(c.wx / 64) * 1000 + math.floor(c.wz / 64)] = true
            end
        end
        for _, c in ipairs(T.L.nanos or {}) do if c.state == "nano" then n, cx, cz = n + 1, cx + c.wx, cz + c.wz end end
        if n == 0 then return end
        cx, cz = cx / n, cz / n
        local function Taken(x, z)
            if cells[math.floor(x / 64) * 1000 + math.floor(z / 64)] then return true end
            return T.spineMod and T.spineMod.OnLattice and T.spineMod.OnLattice(x, z, 32, true) or false
        end
        local ex, ez = Game.mapSizeX / 2 - cx, Game.mapSizeZ / 2 - cz   -- (the enemy is past the middle of the map)
        local el = math.max(1, math.sqrt(ex * ex + ez * ez))
        ex, ez = ex / el, ez / el
        local cand = {}
        for ox = -2400, 2400, 96 do
            for oz = -2400, 2400, 96 do
                local x, z = cx + ox, cz + oz
                if x > 320 and z > 320 and x < Game.mapSizeX - 320 and z < Game.mapSizeZ - 320 then
                    local near = false
                    for _, b in ipairs(bad) do if (x - b.x) ^ 2 + (z - b.z) ^ 2 < 900 * 900 then near = true; break end end
                    if not near then
                        cand[#cand + 1] = { x = x, z = z, s = math.sqrt(ox * ox + oz * oz) + 1.5 * math.max(0, ox * ex + oz * ez) + C.SIDE * math.abs(ox * ez - oz * ex) }
                    end
                end
            end
        end
        table.sort(cand, function(a, b) if a.s ~= b.s then return a.s < b.s end if a.x ~= b.x then return a.x < b.x end return a.z < b.z end)
        for _, c in ipairs(cand) do                                     -- the first one that fits
            local x, z = T.BP.SnapToBuildGrid(big.id, c.x, c.z, 0)
            if Can(big, x, z, 0) then
                local free = true
                for a = -224, 224, 64 do
                    for b = -224, 224, 64 do if Taken(x + a, z + b) then free = false; break end end
                    if not free then break end
                end
                if free then
                    local bestF, bs
                    for f = 0, 3 do
                        local p, d, ok = { x = x, z = z, f = f }, DIR[f], 0
                        for _, q in ipairs(SPOTS) do
                            local px, pz = World(p, q[1], q[2])
                            if Can(nd, px, pz, 0) then ok = ok + 1 end
                        end
                        local open = true
                        for l = 144, 720, 48 do                          -- the way out
                            for _, s in ipairs({ -48, 0, 48 }) do
                                local px, pz = World(p, s, l)
                                if Taken(px, pz) or not Can(nd, px, pz, 0) then open = false; break end
                            end
                            if not open then break end
                        end
                        local s = d[1] * ex + d[2] * ez
                        if open and ok >= C.NANOS and (not bs or s > bs) then bestF, bs = f, s end
                    end
                    if bestF then return { x = x, z = z, f = bestF, d = math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2) } end
                end
            end
        end
    end

    -- a con of one of these types: ours already, from the line (one without a job first), from the broker, else ordered
    -- (slot: the second, third ... con of a type; nil = the first)
    local function Con(T, S, names, frame, slot)
        for _, name in ipairs(names) do if Alive(S.cons[name .. (slot or "")]) then return S.cons[name .. (slot or "")] end end
        if slot and frame - (S.slotF or -1e9) < 60 then return end
        if slot then S.slotF = frame end
        for _, name in ipairs(names) do
            local cd = UnitDefNames[name]
            local best, bd
            for id, c in pairs(T.crew.cons) do
                if cd and not c.cmdr and Spring.GetUnitDefID(id) == cd.id then
                    local x, _, z = Spring.GetUnitPosition(id)
                    local d = math.sqrt((x - S.pad.x) ^ 2 + (z - S.pad.z) ^ 2) + ((c.curJob or c.phase == "job" or (c.jobs and #c.jobs > 0)) and 1e5 or 0)
                    if not bd or d < bd or (d == bd and id < best) then best, bd = id, d end
                end
            end
            if best and bd < 1e5 then T.LC.Release(T.crew, best) else best = nil end
            if cd and not best and T.CB then
                for _, id in ipairs(CBM.Free(T.CB, nil, { [name] = true })) do
                    local x, _, z = Spring.GetUnitPosition(id)
                    local d = (x - S.pad.x) ^ 2 + (z - S.pad.z) ^ 2
                    if not best or d < bd then best, bd = id, d end
                end
            end
            if best then
                if T.CB then CBM.Reserve(T.CB, best) end
                S.cons[name .. (slot or "")] = best
                Spring.GiveOrderToUnit(best, 0, {}, {})
                Log(frame, "%s %d is the pad's", name, best)
                return best
            end
        end
        if slot or frame - (S.orderF or -1e9) < 45 * 30 then return end      -- (the extra ones are only taken, not ordered)
        for _, name in ipairs(names) do                                  -- (it comes into the line or the broker when it is out, and is taken from there)
            local cd = UnitDefNames[name]
            for _, l in ipairs(cd and Spring.GetTeamUnits(T.teamID) or {}) do
                local ld = Spring.GetUnitDefID(l)
                if ld and UnitDefs[ld].isFactory and l ~= S.lab and T.BP.CanBuild(ld, cd.id) and not Spring.GetUnitIsBeingBuilt(l) then
                    S.orderF = frame
                    X.LT.OrderCon(T.WG, l, cd.id, frame, true)
                    Log(frame, "%s ordered from %s %d", name, UnitDefs[ld].name, l)
                    return
                end
            end
        end
    end

    local function Nanos(T, S, C, frame)                                 -- the finished ones round the pad; the con puts the missing ones up
        local nd = UnitDefNames["cornanotc"]
        local list, frames, miss = {}, {}, {}
        for i = 1, C.NANOS do
            local x, z = World(S.pad, SPOTS[i][1], SPOTS[i][2])
            local at
            for _, u in ipairs(Spring.GetUnitsInCylinder(x, z, 20, T.teamID) or {}) do if Spring.GetUnitDefID(u) == nd.id then at = u end end
            if not at then miss[#miss + 1] = { x, z } elseif Spring.GetUnitIsBeingBuilt(at) then frames[#frames + 1] = at else list[#list + 1] = at end
        end
        if frames[1] and T.BP.NANO and S.state == "idle" then
            for _, nid in ipairs(list) do T.BP.NANO.Assist(T.BP.NANO.PRIO.HANDOFF, nid, frames[1]) end
        end
        if #list >= C.MIN_NANOS and T.CFG.NANO_BRAKE and WG.MetalBot and WG.MetalBot.nanoHold then miss = {} end        -- (the metal is all spent already)
        -- NANO_CONS: one builder per entry; the first places the next nano, the others work on the frame there is (all on one: it stands, then builds the next with them)
        if (miss[1] or frames[1]) and not Spring.GetUnitsInCylinder(S.pad.x, S.pad.z, 1100, Spring.ENEMY_UNITS or -4)[1] then
            local used, first = {}, true
            for _, name in ipairs(C.NANO_CONS) do
                used[name] = (used[name] or 0) + 1
                local con = Con(T, S, { name }, frame, used[name] > 1 and used[name] or nil)
                if con and not (S.state == "lab" and con == S.labCon) and Spring.GetUnitCommandCount(con) == 0 then
                    if frames[1] then Spring.GiveOrderToUnit(con, CMD.REPAIR or 40, { frames[1] }, {})
                    elseif miss[1] and first then
                        local x, z = T.BP.SnapToBuildGrid(nd.id, miss[1][1], miss[1][2], 0)
                        Spring.GiveOrderToUnit(con, -nd.id, { x, Spring.GetGroundHeight(x, z) or 0, z, 0 }, {})
                    end
                    first = false
                end
            end
        end
        return list
    end

    local function LabAt(T, S)
        for _, u in ipairs(Spring.GetUnitsInCylinder(S.pad.x, S.pad.z, 60, T.teamID) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
            if d and d.isFactory then return u, d end
        end
    end
    local function Hot(S, list, on)
        for _, id in ipairs(list) do
            if Alive(id) and (S.hot[id] or false) ~= on then
                if on then BPR.SetHigh(id) else BPR.SetLow(id) end
                S.hot[id] = on or nil
            end
        end
    end

    local function Won(T, frame)
        local mb = T.WG and T.WG.MetalBot
        return mb and (mb.groundLead or 1) > 1 and frame - (mb.groundLeadF or -1e9) < 600 or false
    end
    local function Have(T, name) local d = UnitDefNames[name]; return d and #(Spring.GetTeamUnitsByDefs(T.teamID, d.id) or {}) or 0 end
    local function UnitOf(T, p, frame)                                   -- what the play makes right now
        local E, mb = p.ESCORT, T.WG and T.WG.MetalBot
        local ed = E and UnitDefNames[E.UNIT]
        if ed then                                                       -- (fighters first, by what was scouted: user "scout how many enemy figs there are make more and then make bombers")
            -- (counted once a play: game pl1 made 46 fighters and one bomber, the fighters died as fast as they came)
            local S = T.sbp
            if S and S.play == p and S.state ~= "idle" and (S.esc or 0) < (S.escN or 0) then return ed end
        end
        local F = p.FIRST
        local ud = F and UnitDefNames[F.UNIT]
        if not ud or Won(T, frame) or Have(T, F.UNIT) >= (F.MAX or 40) then return UnitDefNames[p.UNIT] end
        return ud
    end
    local function Escort(T, p)                                          -- fighters to make first: K x what was scouted, less what we have
        local E, mb = p.ESCORT, T.WG and T.WG.MetalBot
        local ed = E and UnitDefNames[E.UNIT]
        if not ed then return 0, 0 end
        local v = ed.metalCost + (ed.energyCost or 0) / 70
        local foe = mb and mb.enemyModel and mb.enemyModel.fighters or 0
        local t1 = UnitDefNames["corveng"]
        local ours = Have(T, E.UNIT) * v + (t1 and Have(T, "corveng") * (t1.metalCost + (t1.energyCost or 0) / 70) or 0)
        return math.min(E.MAX, math.max(E.MIN, math.ceil((E.K * foe - ours) / v))), ed.metalCost
    end
    -- how many: SHARE of the metal, at most E_SHARE of the energy made in EVERY_S + half the bank
    local function Count(C, p, ud, inc, res, nn)
        local k = C.SHARE * inc * C.EVERY_S / math.max(1, ud.metalCost)
        local e = res and (res.energyIncomeS or res.energyIncome)
        if e then k = math.min(k, (C.E_SHARE * e * C.EVERY_S + 0.5 * (res.energy or 0)) / math.max(1, ud.energyCost or 1)) end
        -- what the nanos there can build in the window (game pl1: 40 Hailstorms asked for, 5 made: 36,000 build time each)
        if nn then k = math.min(k, 1.2 * (nn * 200 + 300) * (C.EVERY_S - 35) / math.max(1, ud.buildTime or 1)) end
        return math.max(p.MIN or 1, math.min(p.MAX or 100, math.floor(k))), k
    end

    -- MIX { UNIT, PER }: after PER of the play's own unit one of UNIT (5 Shivas, 1 Catapult); the count is made for the mean of the two
    local function Mixed(p, ud)
        local m = p.MIX and UnitDefNames[p.MIX.UNIT]
        if not m then return ud end
        local k = p.MIX.PER or 5
        local function Mean(f) return (k * (ud[f] or 0) + (m[f] or 0)) / (k + 1) end
        return { name = ud.name, id = ud.id, metalCost = Mean("metalCost"), energyCost = Mean("energyCost"), buildTime = Mean("buildTime") }
    end

    -- NEXT PLAY (user 2026-12-23: "a few more options for 'plays' ... shiva and demons ... bombers can also work"; questions #148): the highest score whose lab a con can place.
    --   ground   what its unit leaves over against the enemy's ground army as scouted (VS: arena value left, ours - theirs at equal metal), + WON[unit] once the ground is won
    --   BOMBS    1 - 2 x the AA and fighters known / the worth of the wave; needs energy buildings known (bomb_wave.EnergyKnown) and a part of the base seen
    --   both     - the lab's price that does not stand yet (LAB_K x price / budget), - REPEAT if it was the last one, and out when under MIN of them can be paid
    local VS = {                                                         -- knowledge/combat: vs Brute, Gator, Pounder, Tiger, Banisher
        correap  = { corraid = -0.25, corgator = 0.59, corlevlr = 0.39, correap = 0, corban = -0.35 },
        corban   = { corraid = 0.18, corgator = 0.76, corlevlr = 0.68, correap = 0.35, corban = 0 },
        corshiva = { corraid = 0.47, corgator = 0.91, corlevlr = 1.00, correap = 0.53, corban = 0.55 },
        cordemon = { corraid = 0.22, corgator = 0.61, corlevlr = 0.51, correap = 0, corban = 0.15 },
    }
    local WON = { correap = 0.6, cordemon = 0.5, corshiva = 0.2 }        -- (what can go into a base)
    local function Score(T, S, C, p, i, inc, frame, res)
        if not (UnitDefNames[p.LAB] and UnitDefNames[p.UNIT]) or inc < (p.INC or 0) then return end
        local mb = T.WG and T.WG.MetalBot
        local em = mb and mb.enemyModel
        if p.ECO then                                                    -- the T2 areas' missing cons and nanos (eco_ferry.lua); not while the army is well behind
            local short, idle, cons, elig, work = X.EcoNeed(T, frame)
            short, idle, cons, elig, work = short or 0, idle or 0, cons or 0, elig or 0, work or 0      -- (nothing to count yet: sim sh1 seed 3, 9:43)
            local fly = math.min(short, idle)
            local rich = (res and res.metal or 0) > 8 * inc
            local want, move = X.EcoTransportsWanted(T, frame, rich and math.max(0, (S.nn or 0) - C.MIN_NANOS) or 0)
            fly = move
            -- (game e1: never offered -- 4 areas wanted with 18 ready, the count was held down by the income; none of the 4 done by 19:11, income 515 -> 711 in four minutes)
            if elig + work < 3 or mb and mb.airDeny then return end
            cons = math.min(p.MAX or 8, elig, cons + (p.AREAS or 2))
            if cons <= 0 and (fly or 0) <= 0 then return end                 -- (game t1, 17:26: a play of 0 cons and 0 nanos, 2:30 of the pad for nothing)
            local s = 0.5 + 0.3 * math.min(1, cons / 6 + fly / 60) + ((em and em.inc or 0) > inc and 0.2 or 0) + (p.BIAS or 0) + ((res and res.metal or 0) > 8 * inc and 0.2 or 0)
            -- (groundLead is 1 unless the ground is won, so it never said "behind": game e4 took eco at 10:24 with 6.9k of army against 13k, dead at 12:24)
            local k = em and (em.armyEst or 0) >= 4000 and (mb.armyValue or 0) / em.armyEst or 1
            s = s - 1.5 * math.min(0.5, math.max(0, 0.9 - k))
            local _, ld = LabAt(T, S)
            if ld ~= UnitDefNames[p.LAB] then s = s - C.LAB_K * UnitDefNames[p.LAB].metalCost / math.max(1, C.SHARE * inc * C.EVERY_S) end
            if S.last == i then s = s - C.REPEAT end
            return s, string.format("eco (army x%.2f; cons; %d areas at work, %d ready, %d nanos short, %d idle)", k, work, elig, short, idle), cons
        end
        local ud = p.BOMBS and UnitDefNames[p.UNIT] or UnitOf(T, p, frame)
        local n, k = Count(C, p, Mixed(p, ud), inc, res, S.nn)
        if k < (p.MIN or 1) * 0.8 and (p.INC or p.BOMBS) then return end
        local s
        if p.BOMBS then
            local bw = mb and mb.bombWave
            if not (em and bw and bw.EnergyKnown() >= p.BOMBS and (em.view or 0) >= 0.25) then return end
            local en, em1 = Escort(T, p)
            if en * em1 > 0.4 * C.SHARE * inc * C.EVERY_S then return end        -- (too many fighters to make first)
            local worth = n * (ud.metalCost + (ud.energyCost or 0) / 70)
            s = 1 - 2 * ((em.cls.aaFix or 0) + (em.cls.aaMob or 0) + (em.fighters or 0)) / math.max(1, worth)
        else
            local t, sum, w = VS[ud.name] or {}, 0, 0
            for _, e in ipairs(em and em.mix or {}) do
                local v = t[e.name] or t[e.value / math.max(1, e.n) < 260 and "corgator" or "corraid"] or 0
                sum, w = sum + v * e.value, w + e.value
            end
            s = (w > 0 and sum / w or t.corraid or 0) + (Won(T, frame) and WON[ud.name] or 0)
        end
        local _, ld = LabAt(T, S)
        if ld ~= UnitDefNames[p.LAB] then s = s - C.LAB_K * UnitDefNames[p.LAB].metalCost / math.max(1, C.SHARE * inc * C.EVERY_S) end
        if mb and mb.shivaPhase and p.PHASE then s = s + 1                    -- (needs.lua SHIVA: this play, again and again)
        elseif S.last == i then s = s - C.REPEAT end
        return s, ud.name, n
    end
    local function Next(T, S, C, inc, frame, res)
        local l, txt = {}, {}
        for i, p in ipairs(C.PLAYS) do
            local s, name, k = Score(T, S, C, p, i, inc, frame, res)
            if s then l[#l + 1] = { s = s, i = i }; txt[#txt + 1] = string.format("%d %s %.2f", k, name, s) end
        end
        table.sort(l, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.i < b.i end)
        for _, q in ipairs(l) do
            local p = C.PLAYS[q.i]
            if S.lab and select(2, LabAt(T, S)) == UnitDefNames[p.LAB] or Con(T, S, p.CONS, frame) then return p, q.i, table.concat(txt, ", ") end
        end
    end

    function X.UpdateStratBP(T, frame, res)
        local C = T.CFG.STRAT_BP
        if not (T.crew and T.L and T.BP) or frame - (T.sbpF or -1e9) < 15 then return end
        do                                                               -- (bomb_wave PLAY: the T1 bombers that come off this pad are the wave's)
            local mb, s = T.WG and T.WG.MetalBot, T.sbp
            if mb then mb.playBomb = s and s.play and s.play.BOMBS and s.pad and { unit = s.play.UNIT, x = s.pad.x, z = s.pad.z } or nil end
        end
        T.sbpF = frame
        local S = T.sbp
        if not S then
            S = { state = "idle", cons = {}, hot = {}, k = 0, nextF = 0, bad = {} }
            T.sbp = S
            local D = { INC = 300, NANOS = 20, MIN_NANOS = 8, EVERY_S = 150, SHARE = 0.2, E_SHARE = 0.35, LAB_K = 0.3, REPEAT = 0.35, SIDE = 1, NANO_CONS = { "corcv", "corcv", "corca" }, PLAYS = {} }
            for k, v in pairs(D) do if C[k] == nil then C[k] = v end end
        end
        local inc = (res and (res.metalIncomeS or res.metalIncome)) or 0
        if not S.pad then
            if inc < C.INC then S.incF = nil return end
            S.incF = S.incF or frame                                     -- (15 s: the refund of an eaten lab reads as income)
            if frame - S.incF < 450 or frame < (S.siteF or 0) then return end
            S.siteF = frame + 600
            S.pad = Site(T, C, S.bad)
            if S.pad then Log(frame, "pad at (%.0f, %.0f), facing %d, %.0f from the bands' middle (income %.0f)", S.pad.x, S.pad.z, S.pad.f, S.pad.d, inc)
            else Log(frame, "no open ground for a pad") end
            return
        end
        local NANO = T.BP.NANO
        -- the pad's own nanos fly too (user: "it can just transport the bp") while metal is banked and no band nano is idle; the con puts new ones up for the next play
        local flying = S.play and S.play.ECO and S.state == "idle" and frame < S.nextF - 40 * 30 and (res and res.metal or 0) > 8 * inc
        local list = Nanos(T, S, C, frame)
        T.ecoPad = flying and #list > C.MIN_NANOS and list or nil
        if #list ~= S.nn then
            if #list == C.NANOS or (S.nn or 0) < C.MIN_NANOS and #list >= C.MIN_NANOS then Log(frame, "%d nanos stand at the pad", #list) end
            S.nn = #list
        end
        local lab, ld = LabAt(T, S)
        S.lab, T.stratLab = lab, lab
        if T.WG and T.WG.MetalBot then
            T.WG.MetalBot.stratLab = lab                                      -- (lab_rules WAR_BUDGET)
            T.WG.MetalBot.stratPrint = S.state == "print" and lab or nil      -- (lab_rules: this lab's queue is the play's alone; game fix1: "deny-air" cleared 30 Whirlwinds for Valiants, 5 made)
        end
        local p = S.play

        if S.lost and S.state == "idle" then
            if #list >= C.MIN_NANOS then if frame - S.lost > 900 then S.lost = nil end
            elseif frame - S.lost > 300 then
                Log(frame, "the pad is given up: %d nanos left", #list)
                S.bad[#S.bad + 1] = S.pad
                S.pad, S.lost, S.nn, S.siteF = nil, nil, nil, frame + 900
                return
            end
        end
        if S.state == "idle" then
            if frame < S.nextF or #list < C.MIN_NANOS then return end
            local q, i, why = Next(T, S, C, inc, frame, res)
            if not q then
                if frame - (S.waitF or -1e9) >= 900 then S.waitF = frame; Log(frame, "no play: no con for a lab yet") end
                return
            end
            S.play, S.last, S.k, S.t0, S.nextF = q, i, S.k + 1, frame, frame + C.EVERY_S * 30
            S.n = Count(C, q, Mixed(q, q.BOMBS and UnitDefNames[q.UNIT] or UnitOf(T, q, frame)), inc, res, #list)
            S.asked = 0
            Log(frame, "choice: %s", why)
            S.made, S.printF, S.uids = 0, nil, {}
            S.esc, S.escN = 0, Escort(T, q)
            if q.ECO then                                                -- first the transports from a T1 air lab (LAB1), then the cons
                local rich = (res and res.metal or 0) > 8 * inc
                local want, move = X.EcoTransportsWanted(T, frame, rich and math.max(0, #list - C.MIN_NANOS) or 0)
                local _, _, cons, elig = X.EcoNeed(T, frame)
                S.n = math.min(q.MAX or 8, elig, cons + (q.AREAS or 2))
                T.ecoUntil, T.ecoAreas = S.nextF, q.AREAS or 2
                T.ecoFly, T.ecoTr = true, want
                local lack = want - X.EcoTransports(T)
                Log(frame, "eco: %d nanos to move, %d transports for it (%d there), %d cons", move, want, want - lack, S.n)
                if lack > 0 then
                    S.play = { ECO = true, LAB = "corap", UNIT = "corvalk", CONS = { "corca", "corcv" }, THEN = q, N2 = S.n }
                    S.n = lack
                    q = S.play
                end
            end
            S.state = lab and ld.name ~= q.LAB and "eat" or "lab"
            Log(frame, "play %d: %d %s from a %s (income %.0f, bank %.0f, %d nanos)%s", S.k, S.n, UnitOf(T, q, frame).name, q.LAB, inc, res and res.metal or 0, #list,
                S.state == "eat" and ", the " .. ld.name .. " is eaten first" or lab and ", the lab is there" or "")
            return
        end
        if S.state == "eat" then
            if not lab then S.state = "lab"; Log(frame, "the old lab is gone after %d s", math.floor((frame - S.t0) / 30)); return end
            if not S.stopped then S.stopped = true; Spring.GiveOrderToUnit(lab, CMD.STOP or 0, {}, {}) end
            if NANO then NANO.EatAll(lab) end
            return
        end
        S.stopped = nil
        if S.state == "lab" then
            local def = UnitDefNames[p.LAB]
            if lab and not Spring.GetUnitIsBeingBuilt(lab) then
                S.state, S.printF = "print", frame
                Hot(S, list, true); Hot(S, { lab }, true)
                Log(frame, "%s stands %d s into the play", p.LAB, math.floor((frame - S.t0) / 30))
                return
            end
            if lab then
                Hot(S, list, true)
                if NANO then NANO.BuildAll(lab) end
                return
            end
            if frame - S.t0 > 90 * 30 then Log(frame, "play %d is given up: the %s was not started in 90 s", S.k, p.LAB); S.state = "idle"; Hot(S, list, false); return end
            local con = Con(T, S, p.CONS, frame)
            S.labCon = con
            -- (doing anything else = asked again: game f1, 17:30, the con went on with another job's repair for 90 s and the Demons were never made)
            if con and (S.askF ~= S.k or frame - (S.askT or 0) >= 60 and Spring.GetUnitCurrentCommand(con) ~= -def.id) then
                S.askF, S.askT = S.k, frame
                local bx, bz = T.BP.SnapToBuildGrid(def.id, S.pad.x, S.pad.z, S.pad.f)
                if not Can(def, bx, bz, S.pad.f) and frame - (S.blockF or -1e9) >= 300 then 
                    S.blockF = frame
                    local w = {}
                    for _, u in ipairs(Spring.GetUnitsInRectangle(bx - 72, bz - 72, bx + 72, bz + 72) or {}) do
                        w[#w + 1] = ((UnitDefs[Spring.GetUnitDefID(u) or -1] or {}).name or "?") .. " " .. u
                        if Spring.GetUnitTeam(u) == T.teamID and u ~= con and ((UnitDefs[Spring.GetUnitDefID(u) or -1] or {}).speed or 0) > 0 then     -- (ours: out of the way)
                            local ox, oz = World(S.pad, 0, 260)
                            Spring.GiveOrderToUnit(u, CMD.MOVE or 10, { ox, Spring.GetGroundHeight(ox, oz) or 0, oz }, {})
                        end
                    end
                    Log(frame, "in the way on the pad: %s", #w > 0 and table.concat(w, ", ") or "no unit (a wreck or the ground)")
                end
                Spring.GiveOrderToUnit(con, -def.id, { bx, Spring.GetGroundHeight(bx, bz) or 0, bz, S.pad.f }, {})
            end
            return
        end
        -- print
        local ud = UnitOf(T, p, frame)
        if not lab then Log(frame, "the %s is lost, %d of %d made", p.LAB, S.made, S.n); S.state = "idle"; S.lost = frame; Hot(S, list, false); return end
        local q = Spring.GetFactoryCommands and Spring.GetFactoryCommands(lab, -1) or {}
        local late = frame - S.t0 > (C.EVERY_S - 10) * 30
        if p.THEN and not late and S.made >= S.n then
            Log(frame, "%d transports are out %d s into the play", S.made, math.floor((frame - S.t0) / 30))
            S.play, S.n, S.made, S.askF = p.THEN, p.N2, 0, nil
            if S.n > 0 then S.state = "eat"; return end
            p = S.play
        end
        if S.made >= S.n or late then
            if p.PHASE and T.WG and T.WG.MetalBot and T.WG.MetalBot.shivaPhase then S.nextF = frame + 30 end      -- (the Shiva phase: play after play, no pause; match1 lost 20-50 s each time)
            if p.ECO and p.SHORT then S.nextF = frame + 60 end             -- (else no army from the pad for the whole window: that metal is the play)
            Log(frame, "play %d is over: %d of %d %s in %d s, the lab stood for %d s of it", S.k, S.made, S.n, ud.name, math.floor((frame - S.t0) / 30), math.floor((frame - S.printF) / 30))
            S.state = "idle"
            if #q > 0 and S.made >= S.n then Spring.GiveOrderToUnit(lab, CMD.STOP or 0, {}, {}) end
            if NANO then for _, nid in ipairs(list) do NANO.Release(nid) end end
            Hot(S, list, false); Hot(S, { lab }, false)
            return
        end
        -- the con for a dearer play soon to be affordable: from this lab, now (band_t2 keeps every other T2 con; eco_sim plays3: Shivas chosen from 14:29, no con until 19:29)
        if frame - (S.conF or -1e9) > 900 then
            for _, e in ipairs(C.PLAYS) do
                if e.INC and inc >= 0.8 * e.INC then
                    local have, make = false, nil
                    for _, name in ipairs(e.CONS) do
                        if Alive(S.cons[name]) then have = true end
                        local cd = UnitDefNames[name]
                        if cd and not make and T.BP.CanBuild(Spring.GetUnitDefID(lab), cd.id) then make = cd end
                    end
                    if make and not have then
                        S.conF, S.wantCon = frame, make.name
                        Spring.GiveOrderToUnit(lab, -make.id, {}, { "alt" })
                        Log(frame, "%s for the pad, from its own lab", make.name)
                        return
                    end
                end
            end
        end
        if #q < math.min(2, S.n - S.made) and frame - (S.qF or -1e9) >= 30 then S.qF = frame
            local m = p.MIX and UnitDefNames[p.MIX.UNIT]
            S.asked = (S.asked or 0) + 1
            Spring.GiveOrderToUnit(lab, -(m and S.asked % ((p.MIX.PER or 5) + 1) == 0 and m or ud).id, {}, {})
        end
        if NANO then for _, nid in ipairs(list) do NANO.Guard(NANO.PRIO.PROJECT, nid, lab) end end
    end

    function X.StratUnitFinished(T, uid, defID)
        local S = T.sbp
        local name = (UnitDefs[defID] or {}).name
        if S and S.wantCon == name and S.pad then
            local x, _, z = Spring.GetUnitPosition(uid)
            if x and (x - S.pad.x) ^ 2 + (z - S.pad.z) ^ 2 <= 150 * 150 then
                S.wantCon, S.cons[name] = nil, uid
                if T.CB then CBM.Reserve(T.CB, uid) end
                local ox, oz = World(S.pad, 0, 240)
                Spring.GiveOrderToUnit(uid, CMD.MOVE or 10, { ox, Spring.GetGroundHeight(ox, oz) or 0, oz }, {})
                Log(Spring.GetGameFrame(), "%s %d is the pad's own", name, uid)
                return true
            end
        end
        if S and S.state == "print" and S.play then
            if S.play.ESCORT and name == S.play.ESCORT.UNIT then S.esc = (S.esc or 0) + 1 end
            if S.play.ECO and name == "corvalk" then X.EcoTransportOut(T, uid) end
        end
        if not (S and S.state == "print" and S.play and (name == S.play.UNIT or S.play.MIX and name == S.play.MIX.UNIT or S.play.FIRST and name == S.play.FIRST.UNIT)) then return end
        local x, _, z = Spring.GetUnitPosition(uid)
        if x and (x - S.pad.x) ^ 2 + (z - S.pad.z) ^ 2 <= 150 * 150 then S.made = S.made + 1 end
    end
end

return M
