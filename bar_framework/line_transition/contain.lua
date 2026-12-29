-- bar_framework/line_transition/contain.lua
-- CONTAIN (2026-12-22, user: "adding a little bit of a contain, don't commit to it and don't let it stop units from pushing but having one con that just goes
-- forward and makes walls, and radar can help ... Just make 1 con once the location of the enemy base is known that goes forward making radar along the way and
-- tries to build t1 walls along one direction of the enemy base"; questions #92)
--   * ONE Trapper (UNIT; user: "Use a minelayer not a con to make the walls": 65 metal and 69 a second against a con's 145 and 51, 6 s a tooth against 3), ordered when the enemy base has been SEEN (mb.foeSeen) and FROM_CONS line cons are out; never replaced
--   * it only walls (user 2026-12-23: "don't have the traper place camras, just have a con follow up and place radar some point later"): the radar is
--     radar_ring.lua's FORWARD towers.  (A UNIT that can build one of RADAR still leaves them RADAR_D apart)
--   * the wall: dragon's teeth (8 metal, 2800 hp) on a line DIST from the enemy base, SIDE_DEG off the straight way between the bases, on the side with
--     more map.  A tooth every PITCH elmos (32 wide, so 16 between them): engine test tests/engine/wall_test.py -- 16 stops Rascals, Grunts, Gators, Januses
--     and Brutes, 32 only the last two, 48 nobody; a Mammoth drives over teeth at any spacing.  
--   * nothing self-destructs a wall (user 2026-12-24, #207: "get rid of the logic to self d walls I have not seen a need for it so far"): until then teeth blew up to let our units
--     through, when a wall was given up, and at the unit cap
--   * armed enemies in sight or on radar within FLEE_R, worth more than our own units beside it: it walks back toward home; after every FLEES of those with fewer than KEEP teeth standing, the wall is planned STEP nearer to us and the few teeth left behind self-destruct
--   * ONE WAY (user 2026-12-23: "make walls in one direction so it does not walk back and forth. You would just add on a second traper latter to build walls in
--     the other direction"): the first Trapper builds from the middle toward the straight way between the bases, always the next place beyond the furthest tooth of
--     its arm; the second is ordered once SECOND teeth stand (or that arm does) and builds the other arm.  At the end of its arm it goes over the holes
--     once REFILL of them are open.
--   * SIDES (user 2026-12-23: "With a set number of bands have the traper make walls along the side of the bands so it is harder for raids to get in ... Make a
--     traper for each side, the wall is just a cheap way to slow the enemy down and give us more time to react"): instead of the wall by the enemy base, one wall
--     MARGIN outside each side of the bands (their planned number, LC.BandsBox), from FRONT past their front edge back to the map's edge, front end first, one
--     Trapper each; a dead one is replaced after 60 s, LIVES times in all.
--   * the unit cap (user: "The walls will take up a lot of unit cap but that does not matter till it binds. Just have walls be the first thing that goes"):
--     no new tooth over CAP_STOP of the cap.
--   * SIDE CONS (user 2026-12-23, game e2, #156 / #157: "do it with a con so later other things can be added to the wall ... Just move it later"; "just have one con per direction ... walk along
--     a path on the side of the base building radar ... nearest first"): with ROUTE the men of SIDES are cons (UNIT = "corcv"), ordered once the creep crew is out and our army is worth
--     MATCH x the enemy's seen.  First ROUTE.N radars from the wall's front on toward the enemy, STEP apart, in and out by ZIG; one that fled TURNS times goes home.  The wall only from
--     WALL_AT (seconds, metal income) on, and only while the army matches.  Then every AGAIN_S the radars that are gone.
--   * FLOOD (user 2026-12-23, picture 3, #163: "Have the cons that make the walls slowly add on vech labs and 1 nano per lab that just make scouts to give vision of the whole map and
--     find any angles ... Just have a cheap unit attacking everywhere always ... slowly add it on as it is less of a cost to upkeep"): with the wall begun, the side's con puts up to N
--     vehicle labs outside it, one nano each.  One more on the whole map every NEXT_S, from INC metal income on, STEP more for each that stands, while the army matches.  A lab makes one
--     UNIT after the other while under ALIVE of its own live and SHARE of the income pays for it.  Each drives its lab's own lane: out LANE x its number past the wall, along
--     the edge to beside their base, then early_pair.lua's tour (mb.floodUnits).
-- [CTN] rows.
local M = {}
M.DEFAULTS = { UNIT = "cormlv", LAB = "corvp", FROM_CONS = 4, WALL = "cordrag", RADAR = { "corrad" }, RADAR_D = { 1500 }, DIST = 2000, SIDE_DEG = 35, HALF = 800,
               PITCH = 48,  FLEE_R = 1100, PASS_R = 600, RADAR_FROM = 400, FLEES = 2, STEP = 600, DIST_MAX = 3900, BACK_D = 350, BATCH = 6, KEEP = 5,
               SECOND = 8, REFILL = 4,
               ROUTE = false, FLOOD = false, MATCH = 1, WALL_AT = false, SIDES = false, MARGIN = 350, FRONT = 100, LIVES = 4, CAP_STOP = 0.75 }

local BPRC = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")

function M.Install(X)
    local Clock = X.Clock
    local function Log(f, fmt, ...) Spring.Echo("[CTN] " .. Clock(f or 0) .. " " .. string.format(fmt, ...)) end
    local function Dist(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
    local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end
    local function State(T)
        if not T.ctn then
            local C = {}
            for k, v in pairs(M.DEFAULTS) do C[k] = v end
            for k, v in pairs(type(T.CFG.CONTAIN) == "table" and T.CFG.CONTAIN or {}) do C[k] = v end
            T.ctn = { C = C, men = {}, flees = 0, teeth = 0, radars = 0, back = 0 }
        end
        return T.ctn
    end
    local function MB(T) return T.WG and T.WG.MetalBot end

    -- the wall's middle, its direction, and the way there from (hx, hz)
    local function Plan(T, S, hx, hz, fx, fz)
        local C = S.C
        local a = math.atan2(hz - fz, hx - fx)
        local mx, mz = Game.mapSizeX, Game.mapSizeZ
        if not S.side then
            local function Room(s) local b = a + s * math.rad(90); local x, z = fx + math.cos(b) * 3000, fz + math.sin(b) * 3000; return math.min(x, mx - x, z, mz - z) end
            S.side = Room(1) >= Room(-1) and 1 or -1
        end
        local b = a + S.side * math.rad(C.SIDE_DEG)
        local d = math.min(C.DIST_MAX, C.DIST + S.back * C.STEP)
        S.cx = math.max(200, math.min(mx - 200, fx + math.cos(b) * d))
        S.cz = math.max(200, math.min(mz - 200, fz + math.sin(b) * d))
        S.tx, S.tz, S.ox, S.oz = -math.sin(b), math.cos(b), math.cos(b), math.sin(b)
        -- the first arm runs toward the straight way between the bases
        local px, pz = S.cx + S.tx * 100 - fx, S.cz + S.tz * 100 - fz
        local ex, ez = (hx - fx) / math.max(1, Dist(hx, hz, fx, fz)), (hz - fz) / math.max(1, Dist(hx, hz, fx, fz))
        S.dir1 = math.abs(px * ez - pz * ex) < math.abs((S.cx - fx) * ez - (S.cz - fz) * ex) and 1 or -1
        S.sites = {}
        -- PITCH counts along the axis the line mostly follows: what matters is the free square between two teeth
        S.cx, S.cz = math.floor(S.cx / 16) * 16, math.floor(S.cz / 16) * 16
        local step = C.PITCH / math.max(math.abs(S.tx), math.abs(S.tz))
        for o = 0, C.HALF, step do
            for s = -1, 1, 2 do
                if (o > 0 or s > 0) then
                    local x, z = S.cx + S.tx * o * s, S.cz + S.tz * o * s
                    if x > 64 and z > 64 and x < mx - 64 and z < mz - 64 then S.sites[#S.sites + 1] = { x = x, z = z, o = o * s } end
                end
            end
        end
        Log(T.frame, "wall planned round (%.0f, %.0f), %.0f from their base, %d teeth", S.cx, S.cz, d, #S.sites)
    end

    -- SIDES: wall k (1 / 2) outside one side of the bands, o = 0 at the front end; planned once
    local function PlanSide(T, S)
        local C, L = S.C, T.L
        local x0, x1, z0, z1 = T.LC.BandsBox()
        local bx = S.wall == 1 and x0 - C.MARGIN or x1 + C.MARGIN
        local ax, az = T.LC.World(L, bx, z1 + C.FRONT)
        local ex, ez = T.LC.World(L, bx, z1 + C.FRONT - 100)
        S.cx, S.cz = math.floor(ax / 16) * 16, math.floor(az / 16) * 16
        S.tx, S.tz = (ex - ax) / 100, (ez - az) / 100                      -- backward along the wall
        local hx, hz = T.LC.World(L, (x0 + x1) / 2, z1)
        local ox, oz = ax - hx, az - hz
        local along = ox * S.tx + oz * S.tz
        ox, oz = ox - along * S.tx, oz - along * S.tz
        local l = math.max(1, math.sqrt(ox * ox + oz * oz))
        S.ox, S.oz = ox / l, oz / l                                        -- away from the bands
        S.dir1, S.sites = 1, {}
        local mx, mz = Game.mapSizeX, Game.mapSizeZ
        local o, n = 0, 0
        while o < 9000 do
            local x, z = S.cx + S.tx * o, S.cz + S.tz * o
            if x < 32 or z < 32 or x > mx - 32 or z > mz - 32 then break end
            S.sites[#S.sites + 1] = { x = x, z = z, o = o }
            o = o + C.PITCH
        end
        if #S.sites < 4 then S.dead = true; Log(T.frame, "side %d: off the map, no wall", S.wall); return end
        S.len = S.sites[#S.sites].o
        S.C = setmetatable({ HALF = S.len }, { __index = C })
        Log(T.frame, "side %d: wall from (%.0f, %.0f) to (%.0f, %.0f), %d teeth", S.wall, S.cx, S.cz, S.sites[#S.sites].x, S.sites[#S.sites].z, #S.sites)
    end

    -- the teeth that stand
    local function Standing(T, S)
        local n, id = 0, UnitDefNames[S.C.WALL].id
        for _, s in ipairs(S.sites or {}) do
            for _, w in ipairs(Spring.GetUnitsInCylinder(s.x, s.z, 24, T.teamID) or {}) do
                if Spring.GetUnitDefID(w) == id and not Spring.GetUnitIsBeingBuilt(w) then
                    n = n + 1
                    break
                end
            end
        end
        return n
    end

    local function RadarNear(T, x, z, r, def)
        for _, u in ipairs(Spring.GetUnitsInCylinder(x, z, r, T.teamID) or {}) do if Spring.GetUnitDefID(u) == def.id then return true end end
        return false
    end
    -- armed enemies in FLEE_R worth more than our own armed units within PASS_R of the con (a con drives 51 a second, a Rascal 130: at 650 it was
    -- caught 33 s after it left -- game 20261222_233812); a blip with no type counts 50
    local function Danger(T, S, x, z)
        local e, o = 0, 0
        for _, u in ipairs(Spring.GetUnitsInCylinder(x, z, S.C.FLEE_R) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
            local armed = d and #(d.weapons or {}) > 0 and not d.canFly
            if Spring.GetUnitTeam(u) ~= T.teamID and not Spring.IsUnitAllied(u) then
                if not d then e = e + 50 elseif armed then e = e + (d.metalCost or 50) end
            elseif armed and Spring.GetUnitTeam(u) == T.teamID and (d.speed or 0) > 0 then
                local ux, _, uz = Spring.GetUnitPosition(u)
                if Dist(ux, uz, x, z) <= S.C.PASS_R then o = o + (d.metalCost or 50) end
            end
        end
        return e > o
    end

    local function ToothAt(T, s, id)
        for _, w in ipairs(Spring.GetUnitsInCylinder(s.x, s.z, 24, T.teamID) or {}) do if Spring.GetUnitDefID(w) == id then return true end end
        return false
    end
    -- the next BATCH places of a man's arm, in order outward; the second value: every place of the arm is taken
    local function Next(T, S, m, wd)
        local C, arm, last, holes, out = S.C, {}, 0, {}, {}
        local dir = m.k == 1 and S.dir1 or -S.dir1
        for _, s in ipairs(S.sites) do if s.o * dir > 0 or (s.o == 0 and m.k == 1) then arm[#arm + 1] = s end end
        table.sort(arm, function(a, b) return math.abs(a.o) < math.abs(b.o) end)
        for i, s in ipairs(arm) do if ToothAt(T, s, wd.id) then last = i end end
        for i, s in ipairs(arm) do
            local bx, bz = T.BP.SnapToBuildGrid(wd.id, s.x, s.z, 0)
            if not ToothAt(T, s, wd.id) and (Spring.TestBuildOrder(wd.id, bx, Gy(bx, bz), bz, 0) or 0) ~= 0 then
                if i > last then if #out < C.BATCH then out[#out + 1] = { bx, bz } end
                else holes[#holes + 1] = { bx, bz } end
            end
        end
        if #out > 0 then return out, false end
        if #holes >= C.REFILL then return holes, true end
        return out, true
    end

    -- one more Trapper from a vehicle lab
    local function Order(T, S, k, frame, why)
        local C = S.C
        local cd, ld = UnitDefNames[C.UNIT], UnitDefNames[C.LAB]
        if not (cd and ld) or (S.orderF and frame - S.orderF < 90 * 30) then return end
        for _, lab in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, { ld.id }) or {}) do
            if not Spring.GetUnitIsBeingBuilt(lab) and not (T.t2dEating and T.t2dEating[lab]) then
                X.LT.OrderCon(T.WG, lab, cd.id, frame, true)
                S.orderF, S.lab, S.pending = frame, lab, k
                Log(frame, "%s: %s #%d ordered from lab %d", why, C.UNIT, k, lab)
                return
            end
        end
    end

    -- ROUTE: the radar places of a side, from the wall's front toward the enemy
    local function Route(T, S)
        local R = { STEP = 1500, ZIG = 700, OUT = 250, N = 5, NEAR = 1100, FOE_D = 1800, TURNS = 2, AGAIN_S = 120 }
        for k, v in pairs(type(S.C.ROUTE) == "table" and S.C.ROUTE or {}) do R[k] = v end
        S.route = { R = R, at = {}, turns = 0 }
        local mb = MB(T)
        for i = 0, R.N - 1 do
            local out = R.OUT + (i % 2 == 1 and R.ZIG or 0)
            local x, z = S.cx - S.tx * i * R.STEP + S.ox * out, S.cz - S.tz * i * R.STEP + S.oz * out
            if x < 150 or z < 150 or x > Game.mapSizeX - 150 or z > Game.mapSizeZ - 150 then break end
            if mb and mb.foeBX and Dist(x, z, mb.foeBX, mb.foeBZ) < R.FOE_D then break end
            S.route.at[#S.route.at + 1] = { x = x, z = z }
        end
    end
    -- true = it is busy with the route
    local function Radars(T, S, m, x, z, frame)
        if not S.C.ROUTE then return false end
        if not S.route then Route(T, S) end
        local Q = S.route
        if Q.done and frame - Q.done < Q.R.AGAIN_S * 30 then return false end
        local rd = UnitDefNames["corrad"]
        for i, p in ipairs(Q.at) do
            if not p.skip and not RadarNear(T, p.x, p.z, Q.R.NEAR, rd) then
                for k = 0, 24 do
                    local a, r = k * 2.4, 40 * math.sqrt(k)
                    local bx, bz = T.BP.SnapToBuildGrid(rd.id, p.x + math.cos(a) * r, p.z + math.sin(a) * r, 0)
                    if (Spring.TestBuildOrder(rd.id, bx, Gy(bx, bz), bz, 0) or 0) ~= 0 and not X.InLabWay(T, rd, bx, bz) then
                        Spring.GiveOrderToUnit(m.uid, -rd.id, { bx, Gy(bx, bz), bz, 0 }, {})
                        if Q.on ~= i then Q.on = i; S.radars = S.radars + 1; Log(frame, "side %d: radar %d of %d at (%.0f, %.0f)", S.wall, i, #Q.at, bx, bz) end
                        return true
                    end
                end
                p.skip = true
            elseif RadarNear(T, p.x, p.z, Q.R.NEAR, rd) then
                for _, u in ipairs(Spring.GetUnitsInCylinder(x, z, 220, T.teamID) or {}) do          -- (its own, not finished: it goes on)
                    if Spring.GetUnitDefID(u) == rd.id and Spring.GetUnitIsBeingBuilt(u) then Spring.GiveOrderToUnit(m.uid, CMD.REPAIR or 40, { u }, {}); return true end
                end
            end
        end
        Q.done, Q.on = frame, nil
        return false
    end

    -- FLOOD: labs outside the wall, every second
    local function FloodCfg(T, S)
        local G = T.ctn
        if not G.fl then
            G.fl = { UNIT = "corfav", LAB = "corvp", N = 3, FIRST_O = 300, PITCH = 750, OUT = 220, IN = 150, INC = 350, STEP = 120, NEXT_S = 60, ALIVE = 5, SHARE = 0.015, LANE = 650, nextF = 0 }
            for k, v in pairs(type(S.C.FLOOD) == "table" and S.C.FLOOD or {}) do G.fl[k] = v end
        end
        return G.fl
    end
    local function Flood(T, frame)
        local G = T.ctn
        local F = FloodCfg(T, G.walls[1])
        T.floodLabs = {}
        local mb, ud = MB(T), UnitDefNames[F.UNIT]
        for _, S in ipairs(G.walls) do
            for k, L in pairs(S.labs or {}) do
                if L.uid and (Spring.GetUnitIsDead(L.uid) or not Spring.GetUnitDefID(L.uid)) then L.uid = nil; Log(frame, "side %d: scout lab %d is lost (%d scouts made)", S.wall, k, L.made or 0) end
                if L.uid then
                    T.floodLabs[L.uid] = true
                    local n = 0
                    for u in pairs(L.units or {}) do if Spring.GetUnitDefID(u) and not Spring.GetUnitIsDead(u) then n = n + 1 else L.units[u] = nil end end
                    if not Spring.GetUnitIsBeingBuilt(L.uid) then
                        local cur = Spring.GetUnitIsBuilding(L.uid)
                        if cur and L.nano and T.BP.NANO and Spring.GetUnitDefID(L.nano) then T.BP.NANO.Assist(T.BP.NANO.PRIO.HANDOFF, L.nano, cur) end
                        local pay = ud.metalCost / math.max(0.1, F.SHARE * (T.ctnInc or 0))
                        if n < F.ALIVE and not cur and #(Spring.GetFactoryCommands and Spring.GetFactoryCommands(L.uid, 2) or {}) == 0 and frame - (L.ordF or -1e9) >= pay * 30 then
                            L.ordF = frame
                            Spring.GiveOrderToUnit(L.uid, -ud.id, {}, {})
                        end
                    end
                end
            end
        end
    end
    -- the con's part: true = busy with it
    local function FloodWork(T, S, m, x, z, frame)
        if not S.C.FLOOD or not S.wallGo then return false end
        local F = FloodCfg(T, S)
        local ld, nd, G = UnitDefNames[F.LAB], UnitDefNames["cornanotc"], T.ctn
        S.labs = S.labs or {}
        local up = 0
        for _, W in ipairs(G.walls) do for _, L in pairs(W.labs or {}) do if L.uid then up = up + 1 end end end
        for k = 1, F.N do
            local L = S.labs[k]
            if L and L.uid then
                if Spring.GetUnitIsBeingBuilt(L.uid) then Spring.GiveOrderToUnit(m.uid, CMD.REPAIR or 40, { L.uid }, {}); return true end
                if not (L.nano and Spring.GetUnitDefID(L.nano) and not Spring.GetUnitIsDead(L.nano)) and frame - (L.nanoF or -1e9) > 900 then
                    L.nano, L.nanoF = nil, frame
                    -- beside the lab, the way out (away from the wall) left free
                    for _, s in ipairs({ 1, -1 }) do
                        local bx, bz = T.BP.SnapToBuildGrid(nd.id, L.x + S.tx * 90 * s, L.z + S.tz * 90 * s, 0)
                        if (Spring.TestBuildOrder(nd.id, bx, Gy(bx, bz), bz, 0) or 0) ~= 0 then Spring.GiveOrderToUnit(m.uid, -nd.id, { bx, Gy(bx, bz), bz, 0 }, {}); return true end
                    end
                end
            elseif frame >= F.nextF and (T.ctnInc or 0) >= F.INC + F.STEP * up and X.ArmyMatches(T, S.C.MATCH) then
                local out, dx, dz = F.OUT, S.ox, S.oz
                local ex, ez = S.cx + S.ox * (out + 100), S.cz + S.oz * (out + 100)
                if ex < 0 or ez < 0 or ex > Game.mapSizeX or ez > Game.mapSizeZ then out, dx, dz = -F.IN, -S.tx, -S.tz end      -- (the wall is at the map's edge: inside it, out toward the enemy)
                local f = math.abs(dx) > math.abs(dz) and (dx > 0 and 1 or 3) or (dz > 0 and 0 or 2)      -- (out of the lab: away from the wall)
                for i = 0, 5 do
                    local o = F.FIRST_O + (k - 1) * F.PITCH + i * 64
                    if o < S.len then
                        local bx, bz = T.BP.SnapToBuildGrid(ld.id, S.cx + S.tx * o + S.ox * out, S.cz + S.tz * o + S.oz * out, f)
                        if (Spring.TestBuildOrder(ld.id, bx, Gy(bx, bz), bz, f) or 0) >= 2 then
                            S.labs[k] = { x = bx, z = bz, k = k, units = {}, made = 0 }
                            F.nextF = frame + F.NEXT_S * 30
                            Spring.GiveOrderToUnit(m.uid, -ld.id, { bx, Gy(bx, bz), bz, f }, {})
                            if not m.hot then m.hot = true; BPRC.SetHigh(m.uid, frame) end        -- (it stays on this order till the lab stands)
                            Log(frame, "side %d: scout lab %d at (%.0f, %.0f), income %.0f, %d stand", S.wall, k, bx, bz, T.ctnInc or 0, up)
                            return true
                        end
                    end
                end
                F.nextF = frame + 300
            end
        end
        return false
    end
    -- a scout of a flood lab: its two way points, for early_pair
    local function FloodUnit(T, S, L, uid)
        local F, mb = T.ctn.fl, MB(T)
        L.units[uid], L.made = true, (L.made or 0) + 1
        if not mb then return end
        mb.floodUnits = mb.floodUnits or {}
        local fx, fz = mb.foeBX or Game.mapSizeX - S.cx, mb.foeBZ or Game.mapSizeZ - S.cz
        local out = F.OUT + F.LANE * L.k
        local along = (fx - L.x) * -S.tx + (fz - L.z) * -S.tz + (L.k - 2) * 700                     -- (lab 1 turns in before their base, 2 beside it, 3 behind it)
        local ax, az = S.cx + S.ox * out, S.cz + S.oz * out
        local d = (L.x - S.cx) * S.tx + (L.z - S.cz) * S.tz
        ax, az = ax + S.tx * d, az + S.tz * d
        mb.floodUnits[uid] = { { x = ax, z = az }, { x = ax - S.tx * along, z = az - S.tz * along }, nx = S.ox, nz = S.oz }
    end

    local function Work(T, S, m, frame, mb)
        local C = S.C
        local x, _, z = Spring.GetUnitPosition(m.uid)
        if not x or Spring.GetUnitIsDead(m.uid) then
            m.over = true
            if S.wall then
                S.men, S.lives, S.orderF = {}, (S.lives or 1) + 1, frame - 30 * 30          -- (the next one 60 s later)
                Log(frame, "side %d: its con is dead, %d teeth stand", S.wall, Standing(T, S))
                return
            end
            Log(frame, "#%d is dead: %d teeth stand, fled %d times (not replaced)", m.k, Standing(T, S), S.flees)
            return
        end
        if Spring.GetUnitIsBeingBuilt(m.uid) then return end
        S.hx, S.hz = S.hx or x, S.hz or z
        if not S.wall and (not S.sites or S.replan or Dist(S.fx, S.fz, mb.foeBX, mb.foeBZ) > 900) then
            S.fx, S.fz, S.replan = mb.foeBX, mb.foeBZ, nil
            Plan(T, S, S.hx, S.hz, S.fx, S.fz)
            for _, o in ipairs(S.men) do o.full, o.busy = nil, nil end
        end
        if Dist(x, z, S.hx, S.hz) > 700 and Danger(T, S, x, z) then            -- (at home the base deals with it)
            if frame - (m.fleeF or -1e9) > 300 then
                S.flees = S.flees + 1
                local Q = S.route
                if Q and Q.on and Q.at[Q.on] then                                        -- (the same place twice: no further that way for now)
                    Q.at[Q.on].fled = (Q.at[Q.on].fled or 0) + 1
                    if Q.at[Q.on].fled >= Q.R.TURNS then for i = Q.on, #Q.at do Q.at[i].skip = true end; Log(frame, "side %d: no further than radar %d", S.wall, Q.on - 1) end
                end
                if not S.wall and S.flees % C.FLEES == 0 and C.DIST + S.back * C.STEP < C.DIST_MAX and Standing(T, S) < C.KEEP then
                    S.back = S.back + 1; S.replan = true
                end
            end
            m.fleeF = frame
            local d = math.max(1, Dist(x, z, S.hx, S.hz))
            local gx, gz = x + (S.hx - x) / d * math.min(d, C.BACK_D), z + (S.hz - z) / d * math.min(d, C.BACK_D)
            Spring.GiveOrderToUnit(m.uid, 10, { gx, Gy(gx, gz), gz }, {})
            m.busy = nil
            return
        end
        if m.fleeF and frame - m.fleeF < 120 then return end
        -- (busy = on an order of ours: a move or a build.  The stock widgets' GUARD on the lab lands after our first order: game 20261222_233512 sat at home)
        local cur = Spring.GetUnitCurrentCommand(m.uid)
        if cur and m.busy and (cur == 10 or cur < 0) then return end
        m.busy = true
        -- (a scout lab begun is finished first: the radar round took the con off it, r2: two frames begun at 10:21 and 12:53 rotted, no scout before 16:47)
        for _, L in pairs(S.wall and S.labs or {}) do
            if L.uid and Spring.GetUnitDefID(L.uid) and not Spring.GetUnitIsDead(L.uid) and Spring.GetUnitIsBeingBuilt(L.uid) then
                if not m.hot then m.hot = true; BPRC.SetHigh(m.uid, frame) end       -- (4:30 for one lab at low priority in a metal stall)
                if cur ~= (CMD.REPAIR or 40) then Spring.GiveOrderToUnit(m.uid, CMD.REPAIR or 40, { L.uid }, {}) end
                return
            end
        end
        -- (a scout lab comes before the rest of the radar round: s1 / press1, no lab in either game, the cons died on the round or were still on it at 19:00)
        local W0 = S.wall and C.FLOOD and C.WALL_AT
        if W0 and not S.wallGo and frame >= W0.S * 30 and (T.ctnInc or 0) >= FloodCfg(T, S).INC and X.ArmyMatches(T, C.MATCH) then
            S.wallGo = true
            Log(frame, "side %d: scout labs from now on, before the other radars (income %.0f)", S.wall, T.ctnInc or 0)
        end
        if S.wall and S.wallGo and FloodWork(T, S, m, x, z, frame) then return end
        if m.hot then m.hot = nil; BPRC.SetLow(m.uid) end
        if S.wall and Radars(T, S, m, x, z, frame) then return end
        if S.wall and C.WALL_AT and not S.wallGo then
            local inc = T.ctnInc or 0
            if frame < C.WALL_AT.S * 30 or inc < C.WALL_AT.INC or not X.ArmyMatches(T, C.MATCH) then m.busy = nil; return end
            S.wallGo = true
            Log(frame, "side %d: the wall starts (income %.0f)", S.wall, inc)
        end
        if S.wall and FloodWork(T, S, m, x, z, frame) then return end
        local wd = UnitDefNames[C.WALL]
        local todo, done = Next(T, S, m, wd)
        local gx, gz = S.cx, S.cz
        if todo[1] then gx, gz = todo[1][1], todo[1][2] end
        local far = Dist(x, z, gx, gz)
        if frame - (m.logF or -1e9) >= 1800 then
            m.logF = frame
            Log(frame, "#%d at (%.0f, %.0f), %.0f from its next tooth: %d teeth stand, fled %d times", m.k, x, z, far, Standing(T, S), S.flees)
        end
        if C.RADAR and Dist(x, z, S.hx, S.hz) > C.RADAR_FROM then              -- (a UNIT that can build a radar leaves them on its way)
            for i, name in ipairs(C.RADAR) do
                local rd = UnitDefNames[name]
                if rd and T.BP.CanBuild(Spring.GetUnitDefID(m.uid), rd.id) then
                    if not RadarNear(T, x, z, C.RADAR_D[i], rd) then
                        for k = 0, 7 do
                            local bx, bz = T.BP.SnapToBuildGrid(rd.id, x + math.cos(k * math.pi / 4) * 90, z + math.sin(k * math.pi / 4) * 90, 0)
                            if (Spring.TestBuildOrder(rd.id, bx, Gy(bx, bz), bz, 0) or 0) ~= 0 and not X.InLabWay(T, rd, bx, bz) then
                                Spring.GiveOrderToUnit(m.uid, -rd.id, { bx, Gy(bx, bz), bz, 0 }, {})
                                S.radars = S.radars + 1
                                return
                            end
                        end
                    end
                    break
                end
            end
        end
        if #todo == 0 then
            m.busy = nil
            if not m.full then m.full = true; Log(frame, "the arm of #%d stands (%d teeth in the wall)", m.k, Standing(T, S)) end
            return
        end
        if far > 1000 then                                                     -- on the way, a leg at a time
            local l = math.min(far - 300, 500)
            local ax, az = x + (gx - x) / far * l, z + (gz - z) / far * l
            Spring.GiveOrderToUnit(m.uid, 10, { ax, Gy(ax, az), az }, {})
            return
        end
        for i, q in ipairs(todo) do Spring.GiveOrderToUnit(m.uid, -wd.id, { q[1], Gy(q[1], q[2]), q[2], 0 }, i == 1 and {} or { "shift" }) end
        S.teeth = S.teeth + #todo
        if done and not m.full then m.full = true end
    end

    -- SIDES: the walls beside the bands, every second
    local function Sides(T, frame)
        local G = State(T)
        local C = G.C
        if not G.walls then
            if not (T.L and T.L.isBands) then return end
            G.walls = {}
            for k = 1, 2 do
                local S = { C = C, men = {}, flees = 0, teeth = 0, radars = 0, back = 0, wall = k }
                G.walls[k] = S
                PlanSide(T, S)
            end
        end
        local max = Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(T.teamID) or 3000
        if max <= 0 then return end                       -- (0 once the match is over)
        local frac = (Spring.GetTeamUnitCount(T.teamID) or 0) / max
        BPRC.Tick(frame)
        if C.FLOOD then Flood(T, frame) end
        local cons = 0
        for _ in pairs(T.crew and T.crew.cons or {}) do cons = cons + 1 end
        for _, S in ipairs(G.walls) do
            if S.dead then
            elseif #S.men == 0 then
                if frac < C.CAP_STOP and cons >= C.FROM_CONS and frame >= (C.FROM or 0) and (S.lives or 1) <= C.LIVES
                   and (not C.ROUTE or X.ForwardCrewOut(T) and X.ArmyMatches(T, C.MATCH)) then Order(T, S, 1, frame, "side " .. S.wall) end
            elseif frac < C.CAP_STOP then
                for _, m in ipairs(S.men) do if not m.over then Work(T, S, m, frame, nil) end end
            end
        end
    end
    local function All(T)
        local G = T.ctn
        return G and (G.walls or { G }) or {}
    end

    function X.UpdateContain(T, frame, res)
        if not T.CFG.CONTAIN then return end
        T.ctnInc = res and (res.metalIncomeS or res.metalIncome) or 0
        if type(T.CFG.CONTAIN) == "table" and T.CFG.CONTAIN.SIDES then
            if frame - (T.ctnF or -1e9) >= 30 then T.ctnF = frame; Sides(T, frame) end
            return
        end
        if frame - (T.ctnF or -1e9) < 30 then return end
        T.ctnF = frame
        local S = State(T)
        local C, mb = S.C, MB(T)
        if not (mb and mb.foeSeen and mb.foeBX) then return end
        if #S.men == 0 then
            local n = 0
            for _ in pairs(T.crew and T.crew.cons or {}) do n = n + 1 end
            if n >= C.FROM_CONS then Order(T, S, 1, frame, string.format("their base is known at (%.0f, %.0f)", mb.foeBX, mb.foeBZ)) end
            return
        end
        for _, m in ipairs(S.men) do if not m.over then Work(T, S, m, frame, mb) end end
        if #S.men == 1 and C.SECOND and S.sites and frame - (S.secF or -1e9) >= 300 then
            S.secF = frame
            local n = Standing(T, S)
            if n >= C.SECOND or (S.men[1].full and n > 0) then Order(T, S, 2, frame, string.format("%d teeth stand, the other arm", n)) end
        end
    end

    function X.ContainCreated(T, uid, defID, builderID)
        for _, S in ipairs(T.ctn and T.ctn.fl and T.ctn.walls or {}) do
            for _, L in pairs(S.labs or {}) do
                if builderID and L.uid == builderID then FloodUnit(T, S, L, uid); return end
                local x, _, z = Spring.GetUnitPosition(uid)
                local name = (UnitDefs[defID] or {}).name
                if x and not L.uid and name == T.ctn.fl.LAB and Dist(x, z, L.x, L.z) < 40 then L.uid = uid; return end
                if x and L.uid and not L.nano and name == "cornanotc" and Dist(x, z, L.x, L.z) < 160 then L.nano = uid; return end
            end
        end
        for _, S in ipairs(All(T)) do
            if S.pending and builderID == S.lab and (UnitDefs[defID] or {}).name == S.C.UNIT then
                S.men[#S.men + 1] = { uid = uid, k = S.pending }
                S.pending = nil
                return
            end
        end
    end
    function X.ContainOwns(T, uid)
        for _, S in ipairs(All(T)) do for _, m in ipairs(S.men or {}) do if m.uid == uid then return true end end end
        return false
    end
    function X.ContainFinished(T, uid)
        if not X.ContainOwns(T, uid) then return end
        X.LT.AdoptCon(T, uid, "contain")
        Spring.GiveOrderToUnit(uid, 0, {}, {})
        Log(T.frame, "con %d goes forward", uid)
    end
end

return M
