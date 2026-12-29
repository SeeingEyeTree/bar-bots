-- bar_framework/spots/army/front.lua  (2026-12-11, BANSHEE_DROP: the front)
-- User: "The follow up is a bot con to build 2 nanos 2 centruions that lock down mid. The commanders at the frount start walking forward after
-- first and second nano. They don't stop to take mexs they just build radar as needed and try and repair the cents."  In the replay the 2
-- Centurions were flown (Stork) to the middle at 1:34 / 1:55 and walked on into the 2 nearest enemy bases (a bot lab killed at 3:17); the 2
-- walking commanders followed, built radars, repaired them, and at 4:34 / 4:43 each built a forward bot lab on the Centurions' spot (user
-- 2026-12-11: copy that).  Centurions killed 4 of the 8 enemy commanders.
--   LANES: 2, toward the 2 nearest enemy mex groups from the front lab (>= LANE_SEP apart), retargeted to the nearest base left once one is clear.
--   Centurions: flown (logistics.Fly; a Stork asked for when none is free) or walked to the lane's STAGE point (STAGE_SHORT short of the
--     target); they PUSH (FIGHT on the target's buildings) when combat_strength.Predict says they win (y > PUSH_Y) against the armed enemy
--     within PUSH_R of the target, and fall back to the stage when it says they lose (y < BACK_Y).  A hurt one walks back to its commander.
--   Commanders (FRONT pair after nano 1 / nano 2, POST after its mexes + LLTs): COM_BACK behind the lane's Centurions; repair the hurt ones;
--     a radar when none of ours is within RADAR_R; a forward bot lab when the lane has held FWD_HOLD_S; step back when hurt or out-gunned.
--   Front rez bots (production's "rez"): repair the lane's hurt units, else reclaim wrecks round the Centurions, else follow the commander.
--   The front con (production's "fcon"): 2 nanos beside the front lab (they guard it), then it goes to the eco.
local CAT = VFS.Include("LuaUI/Widgets/bar_framework/spots/catalog.lua")
local CS  = VFS.Include("LuaUI/Widgets/bar_framework/combat_strength.lua")
local CMD_SET_TARGET = (Game and Game.CustomCommands and Game.CustomCommands.GameCMD and Game.CustomCommands.GameCMD.UNIT_SET_TARGET) or 34923

local M = {}

M.CFG = {
    LANES       = 2,
    LANE_SEP    = 1500,
    STAGE_SHORT = 1100,
    PUSH_R      = 1100,
    PUSH_Y      = 0.15,
    BACK_Y      = -0.1,
    -- user after game 4: "Make sure the cents are always fight commanding forward only pulling back to be at the edge of range for
    -- commanders ect. It needs to always trying to be fighting from 30 seconds in."  The replay's Centurions: in the enemy half by 1:50,
    -- 100% far forward from minute 3, MOVE / FIGHT all the time.
    ALWAYS_FIGHT = true,    -- no stage / push states: FIGHT forward always (PUSH_Y / BACK_Y unused)
    SEEK_R      = 1500,     -- FIGHT toward the nearest enemy building / armed unit this close to the Centurion, else the lane target
    KITE_FRESH_S = 3,       -- a commander (or a defence with ground dps >= KITE_DPS) seen this recently ...
    KITE_DPS    = 300,
    KITE_PAD    = 40,       -- ... whose range + this reaches a Centurion: it steps back to range + KITE_EDGE (the edge, still in the fight)
    KITE_EDGE   = 70,
    CENT_COM_N  = 3,        -- this many Centurions within CENT_COM_R of a fresh commander go in for the kill (SET_TARGET + walk onto it)
    CENT_COM_R  = 700,
    -- (user 2026-12-12: "move the cents to 6Hz checks ... they mostly don't get d gunned by coms but I saw it happen once") Fast: a
    -- commander within CENT_FAST_R whose D-gun (+ CENT_DGUN_PAD) reaches a Centurion now or in LOOK_S -> it steps back to the laser's
    -- range + KITE_EDGE, unless its lane has committed CENT_COM_N Centurions to killing that commander
    CENT_FAST_R = 600,
    CENT_DGUN_PAD = 60,
    LOOK_S      = 1.0,
    ARRIVE_R    = 500,      -- a lane's Centurions this close to its base with nothing visible left there move on
    WAIT_STORK_S = 5,
    CLEAR_R     = 900,      -- a target with no enemy building / armed unit known this close is clear: the lane moves on
    COM_BACK    = 250,
    COM_HURT    = 0.5,
    REPAIR_R    = 600,
    CENT_HURT   = 0.3,
    RADAR_R     = 1500,
    FWD_HOLD_S  = 30,
    FWD_LABS    = 2,
    FLY_MIN     = 1500,     -- a Centurion further than this from its stage is flown
    STORKS_FOR_FRONT = 3,
    CENT_MAX    = 40,
    WALK_BY     = { 90, 105 },  -- s: the FRONT commanders walk by then even if the nanos are late
    -- chasers (user: "Make pawns or ticks to chase down enemy units that get past them"): Pawns from the front / forward labs go after enemy
    -- armed ground units on our side of the map or within INTRUDER_R of our buildings (seen in the last INTRUDER_S), the ones nearest our
    -- buildings first, CHASE_PER on each; with none, they wait at a post CHASE_POST of the way from the front lab to the nearest lane
    INTRUDER_R  = 1800,
    INTRUDER_S  = 15,
    CHASE_PER   = 3,
    CHASE_MIN   = 2,        -- Pawns wanted: CHASE_MIN + CHASE_PER_INTRUDER x intruders, at most CHASE_MAX and CHASE_MIN + live Centurions
    CHASE_PER_INTRUDER = 2,
    CHASE_MAX   = 14,
    CHASE_POST  = 0.4,
    CHASE_FROM_R = 3000,    -- Pawns this close to an intruder are borrowed to chase it
    REZ_R       = 800,
    -- (user 2026-12-12 after games 85-93: "The cents always need to be moving to the next base and they need to push both sides. They are
    -- mostly all going one way so the enemy can attack on the other side ... at least one com and one cent for each side ... they can move
    -- command through a base instead of stopping to fight command. They can kill things while moving on to the next base, they keep moving as
    -- much as they can only every pulling back to fight units. Make sure they kill llts. You keep transporting cents to reinforce")
    SIDES       = false,    -- lane i keeps to one side of the line base -> enemy centre (its targets: the bases on that side)
    MOVE_THROUGH = false,   -- MOVE through bases (firing on the way); FIGHT only with enemy army within FIGHT_UNITS_R; ATTACK LLTs in LLT_R
    FIGHT_UNITS_R = 500,
    LLT_R       = 600,
    PASS_R      = 350,      -- MOVE_THROUGH: a base is passed when the lane's Centurions are this close to it -> the next base on its side
    REINF_TO_CENTS = false, -- new Centurions are flown to where the lane's Centurions are (not its stage)
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S = M.CFG, A.S
    local F = { lanes = {}, coms = {}, cents = {}, rez = {}, nanoJobs = {}, nanos = {}, walking = {}, wait = {}, flying = {}, chasers = {},
                chase = {}, intruders = {}, kiteUntil = {} }

    local function frontLab() return A.labs and A.labs.front end

    -- the side of (x, z): +1 / -1 across the line from our base to the enemy centre (SIDES)
    local function sideOf(x, z)
        local bx, bz, ex, ez = S.base.x, S.base.z, S.map.ex, S.map.ez
        return ((ex - bx) * (z - bz) - (ez - bz) * (x - bx)) >= 0 and 1 or -1
    end
    F.SideOf = sideOf

    local function setupLanes()
        local lab = frontLab()
        if not (lab and A.Valid(lab)) or #F.lanes > 0 then return end
        local fx, fz = A.Pos(lab)
        local gs = {}
        -- the enemy BASES (their start positions; user: "keep them moving in the direction of the enemy bases"), else mex groups
        local src = (#(A.intel.starts or {}) >= C.LANES) and A.intel.starts or A.intel.groups
        for _, g in ipairs(src) do gs[#gs + 1] = { g = g, d = D(fx, fz, g.x, g.z) } end
        table.sort(gs, function(a, b) return a.d < b.d end)
        local picked = {}
        for _, e in ipairs(gs) do
            local ok = true
            for _, p in ipairs(picked) do if D(p.x, p.z, e.g.x, e.g.z) < C.LANE_SEP then ok = false end end
            if ok then picked[#picked + 1] = e.g end
            if #picked >= C.LANES then break end
        end
        if C.SIDES and #gs > 0 then
            -- one lane per side: the nearest base on each side of the line base -> enemy centre
            picked = {}
            for _, sd in ipairs({ 1, -1 }) do
                for _, e in ipairs(gs) do if sideOf(e.g.x, e.g.z) == sd then picked[#picked + 1] = e.g; e.g._side = sd; break end end
            end
        end
        for i, g in ipairs(picked) do
            F.lanes[i] = { i = i, tx = g.x, tz = g.z, ox = fx, oz = fz, cents = {}, state = "stage", heldF = nil, visited = { [g.key] = true }, side = g._side }
            A.Log(string.format("front lane %d -> %.0f,%.0f (%.0f from the front lab)", i, g.x, g.z, D(fx, fz, g.x, g.z)))
        end
    end

    local function stagePoint(L)
        local dd = math.max(1, D(L.ox, L.oz, L.tx, L.tz))
        local k = math.max(0, dd - C.STAGE_SHORT) / dd
        return L.ox + (L.tx - L.ox) * k, L.oz + (L.tz - L.oz) * k
    end

    local function laneOf(u) for _, L in ipairs(F.lanes) do if L.cents[u] then return L end end end
    local function leastLane()
        local best, bn
        for _, L in ipairs(F.lanes) do
            local n = 0
            for c in pairs(L.cents) do if A.Valid(c) then n = n + 1 end end
            if not bn or n < bn then best, bn = L, n end
        end
        return best
    end

    function F.WantStork()
        local waiting = 0
        for c in pairs(F.wait) do if A.Valid(c) then waiting = waiting + 1 else F.wait[c] = nil end end
        if waiting == 0 then return false end
        local free = 0
        for _, t in ipairs(S.byClass.transport or {}) do
            local i = S.units[t]
            if i and i.built and CAT.KindOf(i.def) == "trans" and not S.tasks.ReservedBy(t) then free = free + 1 end
        end
        return (S.count.trans or 0) < C.STORKS_FOR_FRONT and free == 0
    end
    function F.WantCent() return A.Count("cent") < C.CENT_MAX end

    function F.UnitFinished(uid, def, kind)
        if kind == "pawn" then
            -- (user 2026-12-12) Pawns raid with the Ticks (ticks.lua); the nearest are borrowed as chasers while intruders are on our side
        elseif kind == "cent" then
            setupLanes()
            local L = leastLane()
            if L then L.cents[uid] = true; F.wait[uid] = S.frame end
        elseif kind == "rez" and A.owner[uid] == "rez" then
            F.rez[uid] = true
        elseif kind == "nano" then
            for i, j in ipairs(F.nanoJobs) do
                if j.uid == uid then F.nanos[uid] = true; A.Own(uid, "fnano") end
            end
        end
    end

    function F.OwnDestroyed(uid)
        for _, L in ipairs(F.lanes) do L.cents[uid] = nil; if L.com == uid then L.com = nil end end
        F.wait[uid], F.flying[uid], F.rez[uid], F.nanos[uid], F.chasers[uid], F.chase[uid] = nil, nil, nil, nil, nil, nil
        F.coms[uid] = nil
    end

    -- the front con: 2 nanos beside the front lab; each finished nano lets one more FRONT commander walk
    local function nanoStep(f)
        local lab = frontLab()
        if not (lab and A.Valid(lab)) then return end
        local con
        for u, role in pairs(A.owner) do if role == "fcon" and A.Valid(u) then con = u; break end end
        local done, active = 0, nil
        for _, j in ipairs(F.nanoJobs) do if j.state == "done" then done = done + 1 elseif not j.ended then active = j end end
        if con and done < 2 and not active and #F.nanoJobs < 6 then
            local def = CAT.Def("nano", Spring.GetUnitDefID(con))
            local lx, lz = A.Pos(lab)
            local site = def and S.FindSite(def, lx, lz, { minR = 110, maxR = 350, step = 40 })
            if site then
                local j = S.tasks.Start({ key = "army:fnano" .. #F.nanoJobs, kind = "nano", def = def, x = site.x, z = site.z, builder = con,
                                          method = "walk", eta = 3, build = 15, army = true })
                F.nanoJobs[#F.nanoJobs + 1] = j
                -- the front commanders still at the lab help it
                for _, c in ipairs((S.opener.groups.front) or {}) do
                    if A.Valid(c.u) and not F.walking[c.u] and not S.tasks.JobOf(c.u) then S.tasks.Assist(j, c.u) end
                end
            end
        elseif con and done >= 2 then
            A.Release(con)
        end
        -- nanos guard the front lab
        for n in pairs(F.nanos) do if A.Valid(n) then A.Order(n, "ng" .. lab, CMD.GUARD, { lab }, {}) end end
        -- who walks: FRONT commander k after nano k, or by WALK_BY[k] at the latest
        local fr = (S.opener.groups.front) or {}
        for k, c in ipairs(fr) do
            if A.Valid(c.u) and not F.walking[c.u] and (done >= k or f >= (C.WALK_BY[k] or 120) * 30) then
                F.walking[c.u] = true; F.coms[c.u] = true
                A.Milestone("front_com" .. k .. "_walks")
            end
        end
        local post = S.opener.groups.post
        if post and S.opener.postDone and A.Valid(post.u) and not F.walking[post.u] then
            F.walking[post.u] = true; F.coms[post.u] = true
            A.Milestone("post_walks")
        end
        -- until they walk, the FRONT pair guards the lab
        for _, c in ipairs(fr) do
            -- (game 26: a FRONT commander stood idle 150 s of 1:30-3:00 -- its guard was dropped and never re-sent)
            if A.Valid(c.u) and not F.walking[c.u] and not S.tasks.JobOf(c.u) then A.Order(c.u, "fg" .. lab, CMD.GUARD, { lab }, {}, 150) end
        end
    end

    local function ownRadarNear(x, z, r)
        for u, i in pairs(S.units) do
            if CAT.KindOf(i.def) == "radar" and D(i.x, i.z, x, z) < r then return true end
        end
        return false
    end

    local function enemyNear(x, z, r)
        local out = {}
        for _, rec in pairs(A.intel.rec) do
            if rec.x and D(rec.x, rec.z, x, z) < r then out[#out + 1] = rec end
        end
        return out
    end

    local function nextTarget(L, x, z)
        -- the nearest enemy base with buildings, else the nearest mex group not yet visited (SIDES: on the lane's side first)
        local best, bd
        for pass = 1, 2 do
        for _, b in ipairs(A.intel.Bases()) do
            local key = "b" .. math.floor(b.x / 500) .. math.floor(b.z / 500)
            if (#b.labs + #b.bp + #b.eco + #b.def) > 0 and not (C.MOVE_THROUGH and L.visited[key])
                and (not C.SIDES or not L.side or pass == 2 or sideOf(b.x, b.z) == L.side) then
                local d = D(x, z, b.x, b.z) / A.Pull(b.x, b.z, "ground")      -- (WAR: rather the base the others are attacking)
                if not bd or d < bd then best, bd = { x = b.x, z = b.z, key = key }, d end
            end
        end
        if best then break end
        end
        if not best then
            for _, g in ipairs(A.intel.starts or {}) do
                if not L.visited[g.key] and (not C.SIDES or not L.side or sideOf(g.x, g.z) == L.side) then
                    local d = D(x, z, g.x, g.z)
                    if not bd or d < bd then best, bd = g, d end
                end
            end
        end
        if not best then
            for _, g in ipairs(A.intel.groups) do
                if not L.visited[g.key] then
                    local d = D(x, z, g.x, g.z)
                    if not bd or d < bd then best, bd = g, d end
                end
            end
        end
        return best
    end

    local function laneStep(L, f)
        local alive = {}
        for c in pairs(L.cents) do if A.Valid(c) then alive[#alive + 1] = c else L.cents[c] = nil end end
        table.sort(alive)
        local sx, sz = stagePoint(L)
        -- the commander of this lane
        if not (L.com and A.Valid(L.com) and F.coms[L.com]) or (A.drop and A.drop.Has and A.drop.Has(L.com)) then
            L.com = nil
            for c in pairs(F.coms) do
                local taken = false
                for _, o in ipairs(F.lanes) do if o ~= L and o.com == c then taken = true end end
                if A.Valid(c) and not taken and not (A.drop and A.drop.Has and A.drop.Has(c)) then L.com = c; break end
            end
        end
        -- Centurions: arrive, then stage / push
        local cx, cz, nArr = 0, 0, 0
        local here = {}
        for _, c in ipairs(alive) do
            local x, z = A.Pos(c)
            if F.wait[c] then
                local fx2, fz2 = sx, sz
                if C.REINF_TO_CENTS and (L.nArr or 0) > 0 and L.cx then fx2, fz2 = L.cx, L.cz end
                if x and D(x, z, fx2, fz2) > C.FLY_MIN then
                    if S.logistics.Fly(c, fx2, fz2, function() F.flying[c] = nil end) then
                        F.wait[c] = nil
                        F.flying[c] = true
                        A.Log(string.format("cent %d flown to lane %d %s", c, L.i, A.Clock(f)))
                    elseif f - F.wait[c] > C.WAIT_STORK_S * 30 then
                        F.wait[c] = nil                                  -- no Stork soon: walk
                    end
                else
                    F.wait[c] = nil
                end
            end
            if not F.flying[c] and not F.wait[c] and not Spring.GetUnitTransporter(c) and x then
                here[#here + 1] = c
                cx, cz, nArr = cx + x, cz + z, nArr + 1
            end
        end
        if nArr > 0 then cx, cz = cx / nArr, cz / nArr end
        -- strength at the target
        local ours, theirs = {}, {}
        for _, c in ipairs(here) do ours[#ours + 1] = Spring.GetUnitDefID(c) end
        if L.com and A.Valid(L.com) then ours[#ours + 1] = Spring.GetUnitDefID(L.com) end
        local armed = 0
        for _, rec in ipairs(enemyNear(L.tx, L.tz, C.PUSH_R)) do
            if rec.armed and not (rec.st and rec.st.onlyAA) then theirs[#theirs + 1] = rec.def; armed = armed + 1 end
        end
        local y = 1
        if #theirs > 0 and #ours > 0 then y = CS.Predict(CS.Army(ours), CS.Army(theirs), 1) end
        if #ours == 0 then y = -1 end
        local old = L.state
        if C.ALWAYS_FIGHT then L.state = "push"
        elseif L.state == "stage" and #here >= 2 and y > C.PUSH_Y then L.state = "push"
        elseif L.state == "push" and y < C.BACK_Y then L.state = "stage" end
        if L.state ~= old then A.Log(string.format("front lane %d %s -> %s (cents %d vs armed %d, y %.2f) %s", L.i, old, L.state, #here, armed, y, A.Clock(f))) end
        -- clear: move the lane on
        if L.state == "push" then
            -- (user 2026-12-12: "cents stand in dead bases instead of keeping moving") arrived and nothing we can SEE is left round the base
            -- (stale records out of sight do not hold them) -> the next base
            local left = 0
            for _, rec in ipairs(enemyNear(L.tx, L.tz, C.CLEAR_R)) do
                if (rec.static or rec.armed) and not rec.prior and type(rec.u) == "number" and Spring.GetUnitPosition(rec.u) then left = left + 1 end
            end
            if nArr > 0 and ((left == 0 and D(cx, cz, L.tx, L.tz) < C.ARRIVE_R) or (C.MOVE_THROUGH and D(cx, cz, L.tx, L.tz) < C.PASS_R)) then
                local nt = nextTarget(L, cx, cz)
                if not nt and C.MOVE_THROUGH then L.visited = {}; nt = nextTarget(L, cx, cz) end
                if nt then
                    L.visited[nt.key or "?"] = true
                    L.ox, L.oz, L.tx, L.tz = cx, cz, nt.x, nt.z
                    A.Log(string.format("front lane %d target clear -> %.0f,%.0f %s", L.i, nt.x, nt.z, A.Clock(f)))
                    sx, sz = stagePoint(L)
                end
            end
        end
        -- orders
        for k, c in ipairs(here) do
            local fr = A.HpFrac(c)
            if fr < C.CENT_HURT and L.com and A.Valid(L.com) then
                local mx, mz = A.Pos(L.com)
                A.MoveTo(c, "chome" .. math.floor(mx / 200) .. math.floor(mz / 200), mx, mz)
            elseif C.ALWAYS_FIGHT then
                local x, z = A.Pos(c)
                -- the edge of a fresh commander's / heavy defence's reach
                local kite, kd
                for _, t in ipairs(A.intel.GroundThreats(x, z, C.KITE_PAD)) do
                    if not t.prior and f - (t.f or 0) <= C.KITE_FRESH_S * 30 and t.st and (t.kind == "com" or (t.static and t.st.dpsG >= C.KITE_DPS)) then
                        local d = D(x, z, t.x, t.z)
                        if d < t.st.rG + C.KITE_PAD and (not kd or d < kd) then kite, kd = t, d end
                    end
                end
                -- (user 2026-12-12: "When stepping into range with a cent you should set target on it and make sure to walk close enough to
                -- kill it") CENT_COM_N or more Centurions near a commander: SET_TARGET it and walk in; fewer: the range edge
                local ccount = 0
                if kite and kite.kind == "com" then
                    for _, o in ipairs(here) do local ox, oz = A.Pos(o); if ox and D(ox, oz, kite.x, kite.z) < C.CENT_COM_R then ccount = ccount + 1 end end
                    -- WAR: whatever else is on that commander (the drop, a strike, the other lane, our guns) counts as Centurions of its value
                    if A.war then
                        local v = A.war.Allies(f, { key = "lane:" .. L.i, x = kite.x, z = kite.z, eta = 0, mine = function(o) return L.cents[o] end })
                        ccount = ccount + v / math.max(1, A.Value(Spring.GetUnitDefID(c)))
                    end
                end
                if F.kiteUntil[c] and F.kiteUntil[c] > f then
                    -- stepping back from a D-gun (Fast)
                elseif kite and kite.kind == "com" and ccount >= C.CENT_COM_N then
                    L.commit, L.commitF = kite.u, f
                    A.Order(c, "cstc" .. kite.u, CMD_SET_TARGET, { kite.u }, {}, 90)
                    A.MoveTo(c, "ccom" .. kite.u .. ":" .. math.floor(kite.x / 80) .. ":" .. math.floor(kite.z / 80), kite.x, kite.z, 45)
                elseif kite then
                    local l = math.max(1, kd)
                    local edge = kite.st.rG + C.KITE_EDGE
                    local px, pz = kite.x + (x - kite.x) / l * edge, kite.z + (z - kite.z) / l * edge
                    A.MoveTo(c, "ckite" .. math.floor(px / 60) .. ":" .. math.floor(pz / 60), px, pz)
                elseif C.MOVE_THROUGH then
                    -- MOVE through the base toward the next one; enemy army close -> FIGHT it; an LLT in reach -> ATTACK it
                    local unitNear, und, llt, lld
                    for _, rec in ipairs(enemyNear(x, z, math.max(C.FIGHT_UNITS_R, C.LLT_R))) do
                        if not rec.prior and type(rec.u) == "number" and rec.st then
                            local d = D(x, z, rec.x, rec.z)
                            if rec.static and rec.st.dpsG > 0 and d < C.LLT_R and (not lld or d < lld) then llt, lld = rec, d
                            elseif not rec.static and rec.kind ~= "com" and rec.armed and rec.st.dpsG > 0 and not rec.st.air and d < C.FIGHT_UNITS_R
                                and (not und or d < und) then unitNear, und = rec, d end
                        end
                    end
                    if llt and Spring.GetUnitPosition(llt.u) then
                        A.Order(c, "cllt" .. llt.u, CMD.ATTACK, { llt.u }, {}, 90)
                    elseif unitNear then
                        A.Order(c, "cfu" .. math.floor(unitNear.x / 150) .. ":" .. math.floor(unitNear.z / 150), CMD.FIGHT,
                            { unitNear.x, A.Ground(unitNear.x, unitNear.z), unitNear.z }, {}, 60)
                    else
                        local dd = math.max(1, D(L.ox, L.oz, L.tx, L.tz))
                        local off = (k - (#here + 1) / 2) * 50
                        local px, pz = L.tx - (L.tz - L.oz) / dd * off, L.tz + (L.tx - L.ox) / dd * off
                        A.MoveTo(c, "cm" .. L.i .. ":" .. math.floor(px / 150) .. ":" .. math.floor(pz / 150), px, pz, 300)
                    end
                else
                    -- FIGHT toward the lane's enemy base (user: "Don't have the Centurions fight to the nearest enemy you want to keep
                    -- them moving in the direction of the enemy bases"); FIGHT still shoots what they meet; the Pawns chase what gets past
                    local dd = math.max(1, D(L.ox, L.oz, L.tx, L.tz))
                    local off = (k - (#here + 1) / 2) * 50
                    local px, pz = L.tx - (L.tz - L.oz) / dd * off, L.tz + (L.tx - L.ox) / dd * off
                    A.Order(c, "cf" .. L.i .. ":" .. math.floor(L.tx / 150) .. ":" .. math.floor(L.tz / 150), CMD.FIGHT, { px, A.Ground(px, pz), pz }, {}, 300)
                end
            elseif L.state == "push" then
                -- FIGHT toward the nearest enemy building / armed unit by the target, else the target
                local x, z = A.Pos(c)
                local best, bd
                for _, rec in ipairs(enemyNear(L.tx, L.tz, C.CLEAR_R + 300)) do
                    if rec.static or rec.armed then
                        local d = D(x, z, rec.x, rec.z)
                        if not bd or d < bd then best, bd = rec, d end
                    end
                end
                local px, pz = L.tx, L.tz
                if best then px, pz = best.x, best.z end
                A.Order(c, "cf" .. math.floor(px / 150) .. ":" .. math.floor(pz / 150), CMD.FIGHT, { px, A.Ground(px, pz), pz }, {})
            else
                local off = (k - (#here + 1) / 2) * 60
                local dd = math.max(1, D(L.ox, L.oz, L.tx, L.tz))
                local px, pz = sx - (L.tz - L.oz) / dd * off, sz + (L.tx - L.ox) / dd * off
                A.MoveTo(c, "cs" .. L.i .. ":" .. math.floor(px / 100) .. ":" .. math.floor(pz / 100), px, pz)
            end
        end
        -- the lane is held: Centurions at the stage (or pushing) with no retreat for FWD_HOLD_S
        if nArr >= 2 then L.heldF = L.heldF or f else L.heldF = nil end
        -- the commander
        local com = L.com
        if com and A.Valid(com) then
            local x, z = A.Pos(com)
            local fr = A.HpFrac(com)
            local job = S.tasks.JobOf(com)
            local gthreat = A.intel.GroundThreats(x, z, 50)
            local gdps = 0
            for _, t in ipairs(gthreat) do gdps = gdps + (t.st and t.st.dpsG or 0) end
            local dd = math.max(1, D(L.ox, L.oz, L.tx, L.tz))
            local ux, uz = (L.tx - L.ox) / dd, (L.tz - L.oz) / dd
            if (fr < C.COM_HURT and gdps > 0) or gdps > 400 then
                if job then S.tasks.Cancel(job, "front: commander steps back") end
                A.MoveTo(com, "cback", x - ux * 500, z - uz * 500)
            elseif job and not job.ended then
                -- building (radar / forward lab)
            else
                local hurt, hd
                for _, c in ipairs(here) do
                    local cf = A.HpFrac(c)
                    local hx, hz = A.Pos(c)
                    if cf < 0.95 and hx and D(x, z, hx, hz) < C.REPAIR_R and (not hd or cf < hd) then hurt, hd = c, cf end
                end
                local nFwd = 0
                for _ in pairs(A.labs.fwd or {}) do nFwd = nFwd + 1 end
                if hurt then
                    A.Order(com, "crep" .. hurt, CMD.REPAIR, { hurt }, {}, 90)
                elseif not ownRadarNear(x, z, C.RADAR_R) and S.res.m.cur > 60 then
                    local def = CAT.Def("radar", Spring.GetUnitDefID(com))
                    local site = def and S.FindSite(def, x - ux * 80, z - uz * 80, { maxR = 300, step = 32 })
                    if site then
                        S.tasks.Start({ key = "army:radar:" .. com, kind = "radar", def = def, x = site.x, z = site.z, builder = com, method = "walk",
                                        eta = 3, build = 5, army = true })
                        A.Forget(com)
                    end
                elseif L.heldF and f - L.heldF > C.FWD_HOLD_S * 30 and not (L.fwdLab and A.Valid(L.fwdLab)) and not L.fwdJob
                    and nFwd < C.FWD_LABS and S.res.m.cur > 250 and not L.lltF then
                    -- (user 2026-12-12: "have the com make llt then lab and keep the cents moving forward") an LLT first
                    local ldef = CAT.Def("llt", Spring.GetUnitDefID(com))
                    local lsite = ldef and S.FindSite(ldef, x + ux * 120, z + uz * 120, { maxR = 250, step = 32 })
                    if lsite then
                        S.tasks.Start({ key = "army:fwdllt:" .. L.i, kind = "llt", def = ldef, x = lsite.x, z = lsite.z, builder = com, method = "walk",
                                        eta = 3, build = 8, army = true })
                        A.Forget(com)
                    end
                    L.lltF = f
                elseif L.heldF and f - L.heldF > C.FWD_HOLD_S * 30 and not (L.fwdLab and A.Valid(L.fwdLab)) and not L.fwdJob
                    and nFwd < C.FWD_LABS and S.res.m.cur > 250 then
                    local def = CAT.Def("lab", Spring.GetUnitDefID(com))
                    local face = (math.abs(ux) > math.abs(uz)) and (ux > 0 and 1 or 3) or (uz > 0 and 0 or 2)
                    local site = def and S.FindSite(def, x, z, { maxR = 500, facing = face })
                    if site then
                        L.fwdJob = S.tasks.Start({ key = "army:fwdlab:" .. L.i, kind = "lab", def = def, x = site.x, z = site.z, facing = face, builder = com,
                                                   method = "walk", eta = 3, build = 20, army = true })
                        A.Forget(com)
                        A.Log(string.format("front lane %d: forward lab by %d at %.0f,%.0f %s", L.i, com, site.x, site.z, A.Clock(f)))
                    end
                else
                    -- follow: COM_BACK behind the Centurions (or the stage)
                    local px, pz = (nArr > 0 and cx or sx) - ux * C.COM_BACK, (nArr > 0 and cz or sz) - uz * C.COM_BACK
                    if L.fwdLab and A.Valid(L.fwdLab) and nArr == 0 then
                        A.Order(com, "cgl" .. L.fwdLab, CMD.GUARD, { L.fwdLab }, {})
                    else
                        A.MoveTo(com, "cfol" .. math.floor(px / 150) .. ":" .. math.floor(pz / 150), px, pz)
                    end
                end
            end
            if L.fwdJob and L.fwdJob.ended then
                if L.fwdJob.state == "done" and L.fwdJob.uid then
                    L.fwdLab = L.fwdJob.uid
                    A.prod.AddForwardLab(L.fwdLab)
                    A.Milestone("fwdlab" .. L.i)
                end
                L.fwdJob = nil
            end
        end
        L.here, L.cx, L.cz, L.nArr = here, cx, cz, nArr
        A.Post("lane:" .. L.i, "front", "ground", L.state == "push" and (L.commit and "fight" or "go") or "form", here, L.tx, L.tz, true)
    end

    -- enemy armed ground units that got past the Centurions: on our half, or near our buildings
    local function intruders(f)
        local mine = {}
        for u, i in pairs(S.units) do
            if i.built and (i.cls == "lab" or i.cls == "mex" or i.cls == "mex2" or i.cls == "energy" or i.cls == "nano" or i.cls == "geo") then
                local k = math.floor(i.x / C.INTRUDER_R) .. ":" .. math.floor(i.z / C.INTRUDER_R)
                if not mine[k] then mine[k] = {} end
                local l = mine[k]; l[#l + 1] = i
            end
        end
        local bx, bz, ex, ez = S.base.x, S.base.z, S.map.ex, S.map.ez
        local dx, dz = ex - bx, ez - bz
        local L2 = dx * dx + dz * dz
        local out = {}
        for _, r in pairs(A.intel.rec) do
            if r.kind == "unit" and not r.prior and f - (r.f or 0) <= C.INTRUDER_S * 30 and r.st and r.st.dpsG > 0 then
                local fw = ((r.x - bx) * dx + (r.z - bz) * dz) / L2
                local near, nd = false, nil
                local cx, cz = math.floor(r.x / C.INTRUDER_R), math.floor(r.z / C.INTRUDER_R)
                for i = cx - 1, cx + 1 do
                    for j = cz - 1, cz + 1 do
                        for _, b in ipairs(mine[i .. ":" .. j] or {}) do
                            local d = D(r.x, r.z, b.x, b.z)
                            if d < C.INTRUDER_R and (not nd or d < nd) then near, nd = true, d end
                        end
                    end
                end
                if near or fw < 0.5 then out[#out + 1] = { r = r, d = nd or C.INTRUDER_R * 2, n = 0 } end
            end
        end
        table.sort(out, function(a, b) return a.d < b.d end)
        return out
    end

    -- (games 11-13: chasers ahead of Centurions in the front lab left 2-3 Centurions by 6:00) at most CHASE_MIN + 1 Pawn per live Centurion
    function F.WantChaser() return false end           -- (2026-12-12) Pawns come from the front lab's raider mix (production)

    -- chasers: the Pawns nearest each intruder (CHASE_PER each, CHASE_MAX in all) are borrowed from the raiders while intruders are about
    F.chasing = {}
    local function chaseStep(f)
        F.intruders = intruders(f)
        F.chasing = {}
        if #F.intruders == 0 then return end
        local pawns = A.List("pawn")
        local list, used = {}, {}
        for _, it in ipairs(F.intruders) do
            for _ = 1, C.CHASE_PER do
                if #list >= C.CHASE_MAX then break end
                local best, bd
                for _, u in ipairs(pawns) do
                    if not used[u] then
                        local x, z = A.Pos(u)
                        local d = x and D(x, z, it.r.x, it.r.z)
                        if d and d < C.CHASE_FROM_R and (not bd or d < bd) then best, bd = u, d end
                    end
                end
                if best then used[best] = true; list[#list + 1] = best; F.chasing[best] = true end
            end
        end
        if #list == 0 then return end
        local post
        local lab = frontLab()
        if lab and A.Valid(lab) and F.lanes[1] then
            local lx, lz = A.Pos(lab)
            local L = F.lanes[1]
            local tx, tz = (L.nArr or 0) > 0 and L.cx or L.tx, (L.nArr or 0) > 0 and L.cz or L.tz
            post = { lx + (tx - lx) * C.CHASE_POST, lz + (tz - lz) * C.CHASE_POST }
        end
        for _, u in ipairs(list) do
            local x, z = A.Pos(u)
            local best, bd
            for _, it in ipairs(F.intruders) do
                if it.n < C.CHASE_PER then
                    local d = D(x, z, it.r.x, it.r.z) + it.d * 0.5
                    if not bd or d < bd then best, bd = it, d end
                end
            end
            if best then
                best.n = best.n + 1
                local r = best.r
                if Spring.GetUnitPosition(r.u) then A.Order(u, "pa" .. r.u, CMD.ATTACK, { r.u }, {}, 60)
                else A.Order(u, "pf" .. r.u, CMD.FIGHT, { r.x, A.Ground(r.x, r.z), r.z }, {}, 60) end
            elseif post then
                A.MoveTo(u, "ppost" .. math.floor(post[1] / 200) .. ":" .. math.floor(post[2] / 200), post[1], post[2])
            end
        end
    end

    local function rezStep(f)
        for r in pairs(F.rez) do
            if A.Valid(r) and not Spring.GetUnitTransporter(r) then
                local x, z = A.Pos(r)
                -- the nearest lane
                local L, ld
                for _, o in ipairs(F.lanes) do
                    local px, pz = stagePoint(o)
                    if (o.nArr or 0) > 0 then px, pz = o.cx, o.cz end
                    local d = D(x, z, px, pz)
                    if not ld or d < ld then L, ld = o, d end
                end
                if #A.intel.GroundThreats(x, z, 60) > 0 then
                    A.MoveTo(r, "rback", x + (S.base.x - x) * 0.1, z + (S.base.z - z) * 0.1)
                elseif L then
                    local hurt, hd
                    local cands = {}
                    for _, c in ipairs(L.here or {}) do cands[#cands + 1] = c end
                    if L.com then cands[#cands + 1] = L.com end
                    for _, c in ipairs(cands) do
                        if A.Valid(c) then
                            local cf = A.HpFrac(c)
                            local hx, hz = A.Pos(c)
                            if cf < 0.9 and hx and D(x, z, hx, hz) < C.REZ_R and (not hd or cf < hd) then hurt, hd = c, cf end
                        end
                    end
                    if hurt then
                        A.Order(r, "rrep" .. hurt, CMD.REPAIR, { hurt }, {}, 90)
                    elseif (L.nArr or 0) > 0 then
                        A.Order(r, "rrec" .. L.i .. math.floor(L.cx / 300) .. math.floor(L.cz / 300), CMD.RECLAIM,
                            { L.cx, A.Ground(L.cx, L.cz), L.cz, 500 }, {}, 300)
                    else
                        -- nothing to repair and no Centurions out: reclaim (trees / wrecks) round itself, never idle (user 2026-12-11)
                        A.Order(r, "rself" .. math.floor(x / 400) .. ":" .. math.floor(z / 400), CMD.RECLAIM, { x, A.Ground(x, z), z, 500 }, {}, 300)
                    end
                end
            end
        end
    end

    function F.Fast(f)
        if not A.intel then return end
        for _, L in ipairs(F.lanes) do
            if L.commit and f - (L.commitF or 0) > 60 then L.commit = nil end
            for _, c in ipairs(L.here or {}) do
                if A.Valid(c) and not Spring.GetUnitTransporter(c) then
                    local x, _, z = Spring.GetUnitPosition(c)
                    for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, C.CENT_FAST_R) or {}) do
                        if e ~= L.commit and Spring.GetUnitAllyTeam(e) ~= A.ally then
                            local def = Spring.GetUnitDefID(e)
                            local ud = def and UnitDefs[def]
                            if ud and ud.customParams and ud.customParams.iscommander then
                                local st = A.model.Stats(def)
                                local ex, _, ez = Spring.GetUnitPosition(e)
                                local vx, _, vz = Spring.GetUnitVelocity(e)
                                if ex and st then
                                    local r = ((st.dgun and st.dgun.range) or st.rG) + C.CENT_DGUN_PAD
                                    local px, pz = ex + (vx or 0) * C.LOOK_S * 30, ez + (vz or 0) * C.LOOK_S * 30
                                    local dNow, dLater = D(x, z, ex, ez), D(x, z, px, pz)
                                    if dNow < r or dLater < r then
                                        local l = math.max(1, dNow)
                                        local edge = st.rG + C.KITE_EDGE
                                        local bx, bz = ex + (x - ex) / l * edge, ez + (z - ez) / l * edge
                                        Spring.GiveOrderToUnit(c, CMD.MOVE, { bx, A.Ground(bx, bz), bz }, {})
                                        A.Forget(c)
                                        F.kiteUntil[c] = f + 30
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    function F.Tick(f)
        if not A.intel or not S.opener then return end
        -- free transports wait by the front lab (the Centurions' flights start there; logistics.lua parks them)
        local fl = frontLab()
        if fl and A.Valid(fl) and not S.transportPark then local x, z = A.Pos(fl); S.transportPark = { x = x, z = z } end
        nanoStep(f)
        if f % 30 >= 15 then return end
        setupLanes()
        for _, L in ipairs(F.lanes) do laneStep(L, f) end
        rezStep(f)
        chaseStep(f)
        -- walking commanders with no lane (2 lanes, 3 walkers: game 31's 2nd FRONT commander stood idle 141 s by 3:00): behind the nearest
        -- lane's Centurions, repairing them
        local isLaneCom = {}
        for _, L in ipairs(F.lanes) do if L.com then isLaneCom[L.com] = true end end
        for c in pairs(F.coms) do
            if A.Valid(c) and not isLaneCom[c] and not (A.drop and A.drop.Has and A.drop.Has(c)) and not S.tasks.JobOf(c) then
                local x, z = A.Pos(c)
                local L, ld
                for _, o in ipairs(F.lanes) do
                    local px, pz = stagePoint(o)
                    if (o.nArr or 0) > 0 then px, pz = o.cx, o.cz end
                    local d = D(x, z, px, pz)
                    if not ld or d < ld then L, ld = o, d end
                end
                if L then
                    local hurt, hd
                    for _, u in ipairs(L.here or {}) do
                        local fr = A.HpFrac(u)
                        local hx, hz = A.Pos(u)
                        if fr < 0.95 and hx and D(x, z, hx, hz) < C.REPAIR_R and (not hd or fr < hd) then hurt, hd = u, fr end
                    end
                    if hurt then A.Order(c, "xrep" .. hurt, CMD.REPAIR, { hurt }, {}, 90)
                    else
                        local px, pz = stagePoint(L)
                        if (L.nArr or 0) > 0 then px, pz = L.cx, L.cz end
                        local dd = math.max(1, D(L.ox, L.oz, L.tx, L.tz))
                        px, pz = px - (L.tx - L.ox) / dd * (C.COM_BACK + 150), pz - (L.tz - L.oz) / dd * (C.COM_BACK + 150)
                        A.MoveTo(c, "xfol" .. math.floor(px / 150) .. ":" .. math.floor(pz / 150), px, pz, 150)
                    end
                end
            end
        end
    end

    return F
end

return M
