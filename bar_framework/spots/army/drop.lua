-- bar_framework/spots/army/drop.lua  (2026-12-11, BANSHEE_DROP: the commander drop)
-- User: "a t2 trans that does a com drop ... You just pick up a com and drop it right next to a enemy base d gun a few things pick it up and go
-- to the next one. Make sure the trans drops out early if it is going to die. Just drop as soon as possible. I had one with 1hp."  The replay:
-- a FRONT commander lifted at 4:39, dropped at 4:52 / 5:18 / 5:30 (a vehicle plant, a nano, 2 LLTs; a vehicle plant; an air plant + eco), died
-- 5:41; the POST commander dropped at 5:59 with the Abductor at 2 / 1170 hp.
-- States (fast tick, 6 Hz):
--   wait   an Abductor (production's T2 queue) and a commander: the healthiest FRONT / POST commander nearest it (hp > PICK_HP, the energy
--          bank >= DGUN_E_K D-gun shots); a base: value (labs x3, build power x2, the rest) / route exposure / distance; the route = the
--          best of straight / left / right by expected damage on the way (model.Incoming along it)
--   load   LOAD_UNITS on the commander (it stands still)
--   fly    waypoints, then UNLOAD_UNITS beside the target (DROP_BACK on the near side)
--   fight  the commander D-guns (CMD.MANUALFIRE) the best target in reach (lab > build power > defence > energy > mex), else ATTACK / MOVE
--          on the next building; the Abductor waits HOVER_BACK behind where no known air weapon reaches
--   lift   when nothing worth it is left within CLEAR_R, the commander is under LIFT_HP or would live under COM_TTL_S (its measured incoming
--          dps), or after FIGHT_S: LOAD again, then the next base (both healthy enough) or home (unload by the air plant: the AIR group repairs)
--   BAIL   from any carrying state: the Abductor would not live T_BAIL more seconds (measured / predicted dps) or is under BAIL_FRAC:
--          UNLOAD where it is (just ahead, on land) and run home.  The cargo dies with the transport.
local M = {}

M.CFG = {
    PICK_HP     = 0.8,
    LIFT_HP     = 0.4,
    NEXT_HP     = 0.55,     -- the commander goes on to the next base only over this (else home)
    TRANS_NEXT_HP = 0.5,
    BAIL_FRAC   = 0.3,
    T_BAIL      = 2.5,
    BAIL_MARGIN = 150,
    LOAD_S      = 25,
    FIGHT_S     = 25,
    CLEAR_R     = 450,
    DROP_BACK   = 140,
    HOVER_BACK  = 700,
    DGUN_E_K    = 2,
    COM_TTL_S   = 6,
    ROUTE_OFF   = 900,
    ROUTE_STEP  = 300,
    BASE_MIN    = 300,      -- a base worth less than this (metal-eq, labs / bp / eco) is not a drop
    REVISIT_S   = 90,
    MAX_COMS_LOST = 3,
    COOLDOWN_S  = 15,
    DIST_SCALE  = 3000,     -- a base's score / (1 + flight / this) (game 1: 8000 sent the first drop across the map, 33 s)
    AIR_KEEP    = 2,        -- AIR-group commanders always left at home (the rest can be dropped when no front commander is fit)
    REPAIR_BELOW = 0.6,     -- an Abductor under this waits by the air plant to be repaired
    ROUTE_DMG_MAX = 0.5,    -- a base whose best route costs the Abductor more than this share of its hp is not a drop (game 2: 2990 accepted)
    W           = { lab = 5, bp = 3, def = 2.5, energy = 1.5, mex = 1, bld = 0.5, unit = 0.8, unitu = 1 },
    DPS_TAU     = 1.0,
    -- (user 2026-12-12, on the replay's third drop: "This was fine the com died but it killed the whole base ... It is fine to just throw a com
    -- in a base to have the death explostion kill a bunch of stuff ... You can just pick a diffrent com to do more com drops") STAY: a dropped
    -- commander is never lifted for being hurt / about to die or for time while anything worth it is left; it is lifted only when the base is clear
    STAY        = true,
    -- ("have the commander repaire it and then fly thorugh. The transport is fast enough and has enough hp to just fly through light aa ...
    -- This unit is fine to repair") before a pick-up the chosen commander repairs the Abductor to REPAIR_TO (both where the commander is)
    COM_REPAIR  = true,
    REPAIR_TO   = 0.9,
    REPAIR_S    = 30,
    -- (user 2026-12-12: "You can have it fly to rez bots to get repaired make sure it is landed. You can also just make a new one from the main
    -- base") the repairer is the nearest of our rez bots / commanders (not the one being dropped); the Abductor lands beside it (idle mode
    -- land + STOP within LAND_R); a spare Abductor is made while the one we have is under SPARE_BELOW
    LAND_R      = 140,
    -- (user 2026-12-12: "The com drop also waits a little bit to long and it should just keep going if it has ~40% hp just take the same com and
    -- go to the next base don't pull back ... dgun it or die there. Also have it count a base as dead earlier ... if it has gotten all the labs
    -- and bp in less than 3 second walk time just have the transport take it to the next base") LABS_DONE: a base is done when no lab / build
    -- power is within the commander's D-gun range + 3 s of walking; NEVER_HOME: a lift always goes on to the next base
    LABS_DONE   = false,
    WALK_S      = 3,
    NEVER_HOME  = false,
    SPARE_BELOW = 0.5,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S, MD = M.CFG, A.S, A.model
    local R = { st = "wait", stF = 0, visited = {}, comsLost = 0, drops = 0, hp = {}, dps = {} }

    local function setState(s, why)
        if R.st ~= s then A.Log(string.format("drop %s -> %s%s %s", R.st, s, why and (" (" .. why .. ")") or "", A.Clock())) end
        R.st, R.stF = s, S.frame
    end
    function R.State() return "drop " .. R.st .. (R.com and (" com " .. R.com) or "") end
    function R.Has(u) return R.com == u and R.st ~= "wait" end
    function R.Active() return R.st ~= "wait" and R.t and A.Valid(R.t) end
    function R.T() return R.t end
    function R.Escort(u) return false end
    function R.WantAbductor()
        if R.comsLost >= C.MAX_COMS_LOST then return false end
        local n = A.Count("abductor")
        if n == 0 then return true end
        return n == 1 and R.t and A.Valid(R.t) and A.HpFrac(R.t) < C.SPARE_BELOW
    end
    -- the nearest rez bot / commander of ours to (x, z) that is not carried and not the drop's commander
    local function repairer(x, z)
        local best, bd
        for _, u in ipairs(Spring.GetTeamUnits(S.team) or {}) do
            local d = Spring.GetUnitDefID(u)
            local ud = d and UnitDefs[d]
            if ud and u ~= R.com and (ud.name == "armrectr" or (ud.customParams and ud.customParams.iscommander)) and not Spring.GetUnitTransporter(u) then
                local ux, uz = A.Pos(u)
                local dd = ux and D(x, z, ux, uz)
                if dd and (not bd or dd < bd) then best, bd = u, dd end
            end
        end
        return best, bd
    end

    local function measure(u, f)
        local _, hp = A.HpFrac(u)
        local last = R.hp[u]
        if last then
            local dt = math.max(1, f - last.f) / 30
            local a = math.min(1, dt / C.DPS_TAU)
            R.dps[u] = (R.dps[u] or 0) * (1 - a) + math.max(0, (last.hp - hp) / dt) * a
        end
        R.hp[u] = { f = f, hp = hp }
        return hp, R.dps[u] or 0
    end

    local function isLand(x, z) return A.Ground(x, z) > 0 end

    local function routeCost(x0, z0, pts)
        local cost, px, pz = 0, x0, z0
        local sp = math.max(50, (R.t and UnitDefs[Spring.GetUnitDefID(R.t)].speed) or 200)
        for _, p in ipairs(pts) do
            local d = D(px, pz, p[1], p[2])
            local n = math.max(1, math.floor(d / C.ROUTE_STEP))
            for i = 1, n do
                local k = i / n
                local sx, sz = px + (p[1] - px) * k, pz + (p[2] - pz) * k
                cost = cost + MD.Incoming(A.intel.AirThreats(sx, sz)) * (d / n) / sp
            end
            px, pz = p[1], p[2]
        end
        return cost
    end

    -- the route with the least expected damage: straight, or bent left / right round the middle
    local function bestRoute(x0, z0, x1, z1)
        local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        local dd = math.max(1, D(x0, z0, x1, z1))
        local px, pz = -(z1 - z0) / dd, (x1 - x0) / dd
        local routes = { { { x1, z1 } }, { { mx + px * C.ROUTE_OFF, mz + pz * C.ROUTE_OFF }, { x1, z1 } },
                         { { mx - px * C.ROUTE_OFF, mz - pz * C.ROUTE_OFF }, { x1, z1 } } }
        local best, bc
        for _, r in ipairs(routes) do
            local okR = true
            for _, p in ipairs(r) do if p[1] < 100 or p[2] < 100 or p[1] > S.map.W - 100 or p[2] > S.map.Z - 100 then okR = false end end
            if okR then
                local c = routeCost(x0, z0, r)
                if not bc or c < bc then best, bc = r, c end
            end
        end
        return best, bc or 0
    end

    local function itemScore(rec)
        local w = C.W[rec.kind]
        return w and rec.value * w or 0
    end

    -- the best base to drop on from (x, z): its main target and the drop point
    local function pickBase(x, z)
        local best, bs
        for _, b in ipairs(A.intel.Bases()) do
            local key = math.floor(b.x / 600) .. ":" .. math.floor(b.z / 600)
            local v = 0
            local main, mv
            for _, l in ipairs({ b.labs, b.bp, b.def, b.eco }) do
                for _, rec in ipairs(l) do
                    local s = itemScore(rec)
                    v = v + s
                    if (rec.kind == "lab" or rec.kind == "bp") and (not mv or s > mv) and rec.static then main, mv = rec, s end
                end
            end
            if not main then for _, rec in ipairs(b.eco) do if not mv or itemScore(rec) > mv then main, mv = rec, itemScore(rec) end end end
            local fresh = R.visited[key] and S.frame - R.visited[key] < C.REVISIT_S * 30
            if main and v >= C.BASE_MIN and not fresh then
                -- the drop point: DROP_BACK on our side of the main target, on land
                local dd = math.max(1, D(x, z, main.x, main.z))
                local ux, uz = (x - main.x) / dd, (z - main.z) / dd
                local dx, dz = main.x + ux * C.DROP_BACK, main.z + uz * C.DROP_BACK
                for _ = 1, 6 do if isLand(dx, dz) then break end; dx, dz = dx + ux * 100, dz + uz * 100 end
                local route, rc = bestRoute(x, z, dx, dz)
                local tmax = (R.t and A.Valid(R.t)) and select(2, A.HpFrac(R.t)) or 1170
                if route and isLand(dx, dz) and rc < C.ROUTE_DMG_MAX * tmax then
                    local sc = v / (1 + rc / 300) / (1 + D(x, z, dx, dz) / C.DIST_SCALE) * A.Pull(main.x, main.z, "drop", "drop")      -- (WAR: with the lanes / strikes)
                    if not bs or sc > bs then best, bs = { key = key, main = main, x = dx, z = dz, route = route, rc = rc, v = v }, sc end
                end
            end
        end
        return best
    end

    local function candidates(fallback)
        local out = {}
        if not fallback then
            for c in pairs((A.front and A.front.coms) or {}) do if A.Valid(c) then out[#out + 1] = c end end
        else
            local air = (A.prod and A.prod.AirGroup and A.prod.AirGroup()) or {}
            for i = C.AIR_KEEP + 1, #air do out[#out + 1] = air[i] end
        end
        return out
    end

    local function give(u, cmd, params, opts) Spring.GiveOrderToUnit(u, cmd, params or {}, opts or {}) end

    local function flyRoute(base)
        local first = true
        for i, p in ipairs(base.route) do
            if i < #base.route then
                give(R.t, CMD.MOVE, { p[1], A.Ground(p[1], p[2]), p[2] }, first and {} or { "shift" })
                first = false
            end
        end
        give(R.t, CMD.UNLOAD_UNITS, { base.x, A.Ground(base.x, base.z), base.z, 120 }, first and {} or { "shift" })
        R.base = base
        R.visited[base.key] = S.frame
        R.drops = R.drops + 1
        A.Log(string.format("drop %d -> base %.0f,%.0f (%s %d, value %.0f, route damage %.0f) %s", R.drops, base.x, base.z,
            UnitDefs[base.main.def].name, base.main.u, base.v, base.rc, A.Clock()))
        if R.drops == 1 then A.Milestone("drop1") end
    end

    local function release(why)
        if R.com and A.Valid(R.com) then A.Forget(R.com) end
        R.com, R.base = nil, nil
        setState("wait", why)
        R.cool = S.frame + C.COOLDOWN_S * 30
    end

    local function home()
        local lab = A.labs and (A.labs.air2 or A.labs.air)
        if lab and A.Valid(lab) then return A.Pos(lab) end
        return S.base.x, S.base.z
    end

    local function bail(why)
        local x, z = A.Pos(R.t)
        local vx, _, vz = Spring.GetUnitVelocity(R.t)
        local bx, bz = x + (vx or 0) * 30, z + (vz or 0) * 30
        if not isLand(bx, bz) then bx, bz = x, z end
        local hx, hz = home()
        for _ = 1, 6 do if isLand(bx, bz) then break end; bx, bz = bx + (hx - bx) * 0.1, bz + (hz - bz) * 0.1 end
        give(R.t, CMD.UNLOAD_UNITS, { bx, A.Ground(bx, bz), bz, 200 }, {})
        give(R.t, CMD.MOVE, { hx, A.Ground(hx, hz), hz }, { "shift" })
        A.Log(string.format("drop BAIL (%s) transport hp %.0f%% at %.0f,%.0f %s", why, A.HpFrac(R.t) * 100, bx, bz, A.Clock()))
        R.bailed = true
        setState("fight", "bail")
    end

    local function bestDgun(cx, cz, range)
        local best, bs
        for _, rec in pairs(A.intel.rec) do
            if rec.kind ~= "com" and rec.kind ~= "air" and rec.kind ~= "airu" and Spring.GetUnitPosition(rec.u) then
                local d = D(cx, cz, rec.x, rec.z)
                if d < range then
                    local s = itemScore(rec) / (1 + d / 400)
                    if not bs or s > bs then best, bs = rec, s end
                end
            end
        end
        return best
    end

    local function fight(f)
        local com = R.com
        local cx, cz = A.Pos(com)
        local cdef = Spring.GetUnitDefID(com)
        local st = MD.Stats(cdef)
        local dg = st and st.dgun
        if f % 15 < 5 then
            local fired = false
            if dg then
                local ready = (Spring.GetUnitWeaponState(com, dg.wi, "reloadState") or 0) <= f
                if ready and S.res.e.cur >= dg.energy then
                    local t = bestDgun(cx, cz, dg.range + 60)
                    if t then
                        give(com, CMD.MANUALFIRE, { t.u }, {})
                        A.orders[com] = "dgun" .. t.u
                        R.dguns = (R.dguns or 0) + 1
                        fired = true
                    end
                end
            end
            if not fired then
                local t = bestDgun(cx, cz, 450)
                if t then A.Order(com, "datk" .. t.u, CMD.ATTACK, { t.u }, {})
                else
                    local n = bestDgun(cx, cz, 800)
                    if n then A.MoveTo(com, "dmv" .. n.u, n.x, n.z) end
                end
            end
        end
        -- the transport waits behind, where no known air weapon reaches
        if R.t and A.Valid(R.t) and not R.bailed and f % 15 < 5 then
            local hx, hz = home()
            local dd = math.max(1, D(cx, cz, hx, hz))
            local ux, uz = (hx - cx) / dd, (hz - cz) / dd
            local px, pz = cx + ux * C.HOVER_BACK, cz + uz * C.HOVER_BACK
            for _ = 1, 4 do
                if #A.intel.AirThreats(px, pz, 100) == 0 then break end
                px, pz = px + ux * 400, pz + uz * 400
            end
            A.MoveTo(R.t, "hover" .. math.floor(px / 200) .. ":" .. math.floor(pz / 200), px, pz)
        end
    end

    local function worthLeft(cx, cz)
        if C.LABS_DONE and R.com and A.Valid(R.com) then
            local d = Spring.GetUnitDefID(R.com)
            local st = MD.Stats(d)
            local r = ((st and st.dgun and st.dgun.range) or 250) + (UnitDefs[d].speed or 37.5) * C.WALK_S
            for _, rec in pairs(A.intel.rec) do
                if (rec.kind == "lab" or rec.kind == "bp") and not rec.prior and rec.x and D(cx, cz, rec.x, rec.z) < r then return true end
            end
            return false
        end
        for _, rec in pairs(A.intel.rec) do
            if rec.kind ~= "com" and rec.kind ~= "air" and rec.kind ~= "airu" and itemScore(rec) > 0 and D(cx, cz, rec.x, rec.z) < C.CLEAR_R then return true end
        end
        return false
    end

    function R.OwnDestroyed(uid)
        if uid == R.com then
            R.comsLost = R.comsLost + 1
            A.Log(string.format("drop commander %d died (%d lost) %s", uid, R.comsLost, A.Clock()))
            R.com = nil
            if R.t and A.Valid(R.t) then local hx, hz = home(); give(R.t, CMD.MOVE, { hx, A.Ground(hx, hz), hz }, {}) end
            setState("wait", "commander died")
            R.cool = S.frame + C.COOLDOWN_S * 30
        elseif uid == R.t then
            A.Log(string.format("drop transport %d died in %s %s", uid, R.st, A.Clock()))
            R.t = nil
            if R.st ~= "fight" then release("transport died") end
        end
        R.hp[uid], R.dps[uid] = nil, nil
    end

    function R.Fast(f)
        if not A.intel then return end
        -- the Abductor: the healthiest finished one (a spare replaces a hurt one between drops)
        if not (R.t and A.Valid(R.t)) or (R.st == "wait" and A.HpFrac(R.t) < C.SPARE_BELOW) then
            local best, bh = (R.t and A.Valid(R.t)) and R.t or nil, (R.t and A.Valid(R.t)) and A.HpFrac(R.t) or -1
            for _, t in ipairs(A.List("abductor")) do
                local _, _, _, _, prog = Spring.GetUnitHealth(t)
                if (prog or 0) >= 1 and A.HpFrac(t) > bh then best, bh = t, A.HpFrac(t) end
            end
            if best ~= R.t and best then
                R.t = best
                Spring.GiveOrderToUnit(best, CMD.IDLEMODE, { 1 }, {})       -- lands when idle (repairs happen on the ground)
            end
        end
        local carrying = R.t and R.com and Spring.GetUnitTransporter(R.com) == R.t
        if R.t then
            local hp, dps = measure(R.t, f)
            if carrying and not R.bailed then
                local x, z = A.Pos(R.t)
                local pred = MD.Incoming(A.intel.AirThreats(x, z, 0))
                local fr = A.HpFrac(R.t)
                -- (game 1: a bail at 38% on the prediction alone, taking 8 dps; the prediction counts only once it is hurt)
                local use = dps
                if fr < MD.CFG.PRED_BAIL_FRAC then use = math.max(dps, pred) end
                if fr < C.BAIL_FRAC or (use > 5 and hp < use * C.T_BAIL + C.BAIL_MARGIN) then
                    bail(string.format("hp %.0f dps %.0f pred %.0f", hp, dps, pred))
                    return
                end
            end
        end
        if R.com and A.Valid(R.com) then measure(R.com, f) end
        -- WAR: where the commander goes and when it is there, for the lanes and the strikes
        if A.war then
            local phase = (R.st == "fly" and "go") or (R.st == "fight" and "fight") or (R.st == "load" and "form") or nil
            if phase and R.com and R.base then A.Post("drop", "drop", "ground", phase, { R.com }, R.base.main.x, R.base.main.z, true) else A.war.Drop("drop") end
        end

        if R.st == "wait" then
            if not R.t or R.comsLost >= C.MAX_COMS_LOST or f < (R.cool or 0) then return end
            if A.HpFrac(R.t) < C.REPAIR_BELOW and not C.COM_REPAIR then
                local hx, hz = home()
                A.MoveTo(R.t, "drep", hx + 120, hz)
                return
            end
            R.bailed = false
            local tx, tz = A.Pos(R.t)
            local best, bd
            local cands = candidates(false)
            local fit = false
            for _, c in ipairs(cands) do if A.HpFrac(c) >= C.PICK_HP then fit = true end end
            if not fit then cands = candidates(true) end
            for _, c in ipairs(cands) do
                local x, z = A.Pos(c)
                local cs = MD.Stats(Spring.GetUnitDefID(c))
                local eok = not (cs and cs.dgun) or S.res.e.cur >= C.DGUN_E_K * cs.dgun.energy
                if x and A.HpFrac(c) >= C.PICK_HP and eok and not Spring.GetUnitTransporter(c) then
                    local d = D(tx, tz, x, z)
                    if not bd or d < bd then best, bd = c, d end
                end
            end
            if not best then return end
            local cx, cz = A.Pos(best)
            local base = pickBase(cx, cz)
            if not base then return end
            R.com, R.next = best, base
            local job = S.tasks.JobOf(best)
            if job then S.tasks.Cancel(job, "drop") end
            give(best, CMD.STOP, {}, {})
            A.orders[best] = "drop"
            if C.COM_REPAIR and A.HpFrac(R.t) < C.REPAIR_TO then
                -- the Abductor flies to the nearest rez bot / commander, lands, is repaired; then the pick-up
                local rp = repairer(tx, tz) or best
                R.rep = rp
                local bx, bz = A.Pos(rp)
                give(R.t, CMD.IDLEMODE, { 1 }, {})
                give(R.t, CMD.MOVE, { bx + 60, A.Ground(bx + 60, bz), bz }, {})
                setState("repair", string.format("unit %d repairs the Abductor (%.0f%%)", rp, A.HpFrac(R.t) * 100))
                return
            end
            give(R.t, CMD.LOAD_UNITS, { best }, {})
            setState("load", string.format("commander %d, base %.0f,%.0f", best, base.x, base.z))
        elseif R.st == "repair" then
            if not (R.com and A.Valid(R.com)) then release("no commander"); return end
            if not R.t then release("no transport"); return end
            local rp = (R.rep and A.Valid(R.rep)) and R.rep or R.com
            if A.HpFrac(R.t) >= C.REPAIR_TO or f - R.stF > C.REPAIR_S * 30 then
                if rp ~= R.com then give(rp, CMD.STOP, {}, {}) end
                give(R.t, CMD.LOAD_UNITS, { R.com }, {})
                setState("load", string.format("repaired to %.0f%%", A.HpFrac(R.t) * 100))
            elseif f % 15 < 5 then
                local bx, bz = A.Pos(rp)
                local tx, tz = A.Pos(R.t)
                if bx and tx then
                    local d = D(bx, bz, tx, tz)
                    if d > C.LAND_R then give(R.t, CMD.MOVE, { bx + 60, A.Ground(bx + 60, bz), bz }, {})
                    elseif #(Spring.GetUnitCommands(R.t, 1) or {}) > 0 then give(R.t, CMD.STOP, {}, {}) end      -- idle = lands
                    if d < 400 then give(rp, CMD.REPAIR, { R.t }, {}) end
                end
            end
        elseif R.st == "load" then
            if not (R.com and A.Valid(R.com)) then release("no commander"); return end
            if not R.t then release("no transport"); return end
            if carrying then
                local x, z = A.Pos(R.t)
                local base = R.next or pickBase(x, z)
                if not base then
                    local hx, hz = home()
                    give(R.t, CMD.UNLOAD_UNITS, { hx, A.Ground(hx, hz), hz, 200 }, {})
                    setState("home", "no base")
                    return
                end
                flyRoute(base)
                setState("fly")
            elseif f - R.stF > C.LOAD_S * 30 then
                release("load timed out")
            elseif f % 60 < 5 then
                give(R.t, CMD.LOAD_UNITS, { R.com }, {})
                -- (game 2: two loads timed out) the commander walks to meet it
                local tx, tz = A.Pos(R.t)
                local cx, cz = A.Pos(R.com)
                if tx and cx and D(tx, tz, cx, cz) > 300 then A.MoveTo(R.com, "dmeet" .. math.floor(tx / 300) .. math.floor(tz / 300), tx, tz) end
            end
        elseif R.st == "fly" then
            if not (R.com and A.Valid(R.com)) then release("commander gone"); return end
            if not carrying then
                R.fightF = f
                setState("fight", "dropped")
            elseif R.t and #(Spring.GetUnitCommands(R.t, 1) or {}) == 0 and f - R.stF > 60 then
                local x, z = A.Pos(R.t)
                give(R.t, CMD.UNLOAD_UNITS, { x, A.Ground(x, z), z, 250 }, {})
            end
        elseif R.st == "fight" then
            if not (R.com and A.Valid(R.com)) then release("commander gone"); return end
            if carrying then return end                                   -- (a bail unload in progress)
            R.fightF = R.fightF or f
            fight(f)
            local cx, cz = A.Pos(R.com)
            local fr, chp = A.HpFrac(R.com)
            local ttl = (R.dps[R.com] or 0) > 1 and chp / R.dps[R.com] or 1e9
            local why
            if not worthLeft(cx, cz) then why = "clear"
            elseif C.STAY then why = nil                                    -- fight on (the death explosion is part of the drop)
            elseif fr < C.LIFT_HP then why = "hurt"
            elseif ttl < C.COM_TTL_S then why = string.format("ttl %.1f s", ttl)
            elseif f - R.fightF > C.FIGHT_S * 30 then why = "time" end
            if why then
                if R.t and A.Valid(R.t) and not R.bailed then
                    give(R.t, CMD.LOAD_UNITS, { R.com }, {})
                    setState("lift", why)
                elseif why ~= "clear" or not worthLeft(cx, cz) then
                    -- no transport (bailed / dead): the commander walks home to the front, and the front has it again
                    A.MoveTo(R.com, "dhome", S.base.x, S.base.z)
                    release("no transport, " .. why)
                end
            end
        elseif R.st == "lift" then
            if not (R.com and A.Valid(R.com)) then release("commander gone"); return end
            if not (R.t and A.Valid(R.t)) then release("transport gone"); return end
            if carrying then
                local x, z = A.Pos(R.t)
                local base = (C.NEVER_HOME or (A.HpFrac(R.com) >= C.NEXT_HP and A.HpFrac(R.t) >= C.TRANS_NEXT_HP)) and pickBase(x, z)
                if base then flyRoute(base); setState("fly", "next base")
                else
                    local hx, hz = home()
                    give(R.t, CMD.UNLOAD_UNITS, { hx, A.Ground(hx, hz), hz, 200 }, {})
                    setState("home")
                end
            else
                local tx, tz = A.Pos(R.t)
                A.MoveTo(R.com, "dlift" .. math.floor(tx / 200) .. math.floor(tz / 200), tx, tz)
                if f % 60 < 5 then give(R.t, CMD.LOAD_UNITS, { R.com }, {}) end
                if f - R.stF > C.LOAD_S * 30 then R.fightF = f; setState("fight", "lift timed out") end
            end
        elseif R.st == "home" then
            if not (R.com and A.Valid(R.com)) then release("commander gone"); return end
            if not carrying then release("home") end
        end
    end

    return R
end

return M
