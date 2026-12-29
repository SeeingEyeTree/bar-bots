-- bar_framework/line_transition/radar_ring.lua
-- The radar ring (user 2026-10-31, close-spawn game c: "an attack at ~7:26 just comes into view but by that point it is too late to respond.
-- Send out two bot cons at ~5 min that build radar around the base").  At RADAR_RING_FRAME the line's bot lab gets RADAR_RING_CONS T1 bot cons
-- ordered at the head of its queue; the first that many it makes are the ring's (macro_runtime does not count them as line cons:
-- LT.RadarRingOwns), registered with the con broker under the owner "radarring" so no job, defense_crew or line takes them.  They build
-- RADAR_RING_N radar towers on a ring RADAR_RING_OUT outside our structures (the 90th-percentile radius round their centre), on bearings spread
-- round the base and starting with the enemy side; a tower that dies is built again.  When both cons are dead and a site is open, two more are
-- ordered (at most every RADAR_RING_RETRY frames).  Plain build orders (no placer session): a con with an empty queue is given the open site
-- nearest it.  Log rows: [LT] ... radar ring.
-- Part of line_transition (bar_framework/line_transition.lua installs it).  Options read (LT.CFG): RADAR_RING RADAR_RING_FRAME RADAR_RING_CONS
-- RADAR_RING_N RADAR_RING_OUT RADAR_RING_COVER RADAR_RING_RETRY RADAR_RING_OFFSHOOTS RADAR_RING_LINE

local M = {}
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")
local CB = VFS.Include("LuaUI/Widgets/bar_framework/con_broker.lua")

local function Dist(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

function M.Install(X)
    local Clock = X.Clock

    local function State(T)
        T.rr = T.rr or { cons = {}, mine = {}, pending = 0, orderedF = nil, lab = nil, sites = nil, siteF = -1e9, logF = -1e9, built = 0 }
        return T.rr
    end

    -- our radar towers (any static unit with a radar this big) and the structure footprint: centre + 90th-percentile radius
    local function Survey(T)
        local radarDef = UnitDefNames[ROLES.Get("radar")]
        local minR = radarDef and (radarDef.radarRadius or radarDef.radarDistance or 1500) * 0.8 or 1500
        local radars, pts = {}, {}
        for _, uid in ipairs(Spring.GetTeamUnits(T.teamID) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            if d and not d.canMove then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then
                    pts[#pts + 1] = { x = x, z = z }
                    if (d.radarRadius or d.radarDistance or 0) >= minR then radars[#radars + 1] = { x = x, z = z } end
                end
            end
        end
        return radars, pts
    end

    -- the ring's sites: RADAR_RING_N bearings round the structures' centre, the first toward the enemy
    local function Sites(T, pts)
        local C = T.CFG
        if #pts == 0 then return nil end
        local cx, cz = 0, 0
        for _, p in ipairs(pts) do cx, cz = cx + p.x, cz + p.z end
        cx, cz = cx / #pts, cz / #pts
        local ds = {}
        for i, p in ipairs(pts) do ds[i] = Dist(p.x, p.z, cx, cz) end
        table.sort(ds)
        local R = ds[math.max(1, math.ceil(#ds * 0.9))] + C.RADAR_RING_OUT
        local mb = T.WG and T.WG.MetalBot
        local ax, az = (mb and mb.axisX) or 1, (mb and mb.axisZ) or 0
        local a0 = math.atan2(az, ax)
        local mx, mz = Game.mapSizeX, Game.mapSizeZ
        local out = {}
        for k = 0, C.RADAR_RING_N - 1 do
            -- 0, +1, -1, +2, -2 ... steps of 360/N: the enemy side first
            local step = math.ceil(k / 2) * ((k % 2 == 1) and 1 or -1)
            local a = a0 + step * 2 * math.pi / C.RADAR_RING_N
            local x = math.max(200, math.min(mx - 200, cx + math.cos(a) * R))
            local z = math.max(200, math.min(mz - 200, cz + math.sin(a) * R))
            out[#out + 1] = { x = x, z = z }
        end
        return out
    end

    -- RADAR_RING_LINE { R = a tower's reach, IN = this far inside our ground, MIN = the least new ground worth a tower (cells of 384), BACK = the weight of ground behind our base, STEP = no further than this from a tower that stands (nil = anywhere:
    -- game 10 2026-12-26: a con sent 3,300 to the far edge turned back from raiders three times, its first tower stood at 9:39; short steps leave something behind) }: up to n places, each the one that
    -- uncovers most of our ground that no tower of ours reaches and no con of ours is on its way to cover
    local function LineSites(T, radars, busy, x0, z0, L, n)
        local O = T.WG and T.WG.OurGround
        if not O then return {} end
        local mb, r2, open, out = T.WG.MetalBot, (L.R or 1900) ^ 2, {}, {}
        local ax, az = mb and mb.axisX or 0, mb and mb.axisZ or 0
        local function Covered(x, z, l) for _, r in ipairs(l) do if (r.x - x) ^ 2 + (r.z - z) ^ 2 <= r2 then return true end end return false end
        for _, c in ipairs(O.list) do
            if not Covered(c.x, c.z, radars) and not Covered(c.x, c.z, busy) then
                open[#open + 1] = { x = c.x, z = c.z, w = ((c.x - x0) * ax + (c.z - z0) * az < -600) and (L.BACK or 0.3) or 1 }
            end
        end
        local into, cand = L.IN or 700, {}
        for i, c in ipairs(O.list) do
            local gi, gj = math.floor(c.x / O.cell), math.floor(c.z / O.cell)
            if gi % 2 == 0 and gj % 2 == 0 and O.Ours(c.x + into, c.z) and O.Ours(c.x - into, c.z) and O.Ours(c.x, c.z + into) and O.Ours(c.x, c.z - into) then
                local near = not L.STEP
                for _, r in ipairs(near and {} or radars) do if (r.x - c.x) ^ 2 + (r.z - c.z) ^ 2 <= L.STEP ^ 2 then near = true; break end end
                if near then cand[#cand + 1] = c end
            end
        end
        for _ = 1, n do
            local best, bv
            for _, c in ipairs(cand) do
                local v = 0
                for _, o in ipairs(open) do if (o.x - c.x) ^ 2 + (o.z - c.z) ^ 2 <= r2 then v = v + o.w end end
                if v >= (L.MIN or 20) and (not bv or v > bv) then best, bv = c, v end
            end
            if not best then break end
            out[#out + 1] = { x = best.x, z = best.z, gain = bv }
            for i = #open, 1, -1 do if (open[i].x - best.x) ^ 2 + (open[i].z - best.z) ^ 2 <= r2 then table.remove(open, i) end end
        end
        return out, #open
    end

    -- a legal spot near (x, z) for the tower
    local function Spot(defID, x, z, T)
        -- (2026-12-13) never on the forward spine's lattice or where it grows next: a tower in a lane blocked every T2 lab there for the
        -- rest of the game (eco_sim CORE_v5: lane 19 at 6:19, lane 33 at 13:59)
        local SP = T and T.spineOn and T.spineMod
        local function ok(px, pz)
            if SP and SP.OnLattice and SP.OnLattice(px, pz, 48, true) then return false end
            local y = Spring.GetGroundHeight(px, pz) or 0
            return Spring.TestBuildOrder(defID, px, y, pz, 0) ~= 0
        end
        if ok(x, z) then return x, z end
        for ring = 1, 3 do
            for k = 0, 7 do
                local a = k * math.pi / 4
                local px, pz = x + math.cos(a) * 96 * ring, z + math.sin(a) * 96 * ring
                if ok(px, pz) then return px, pz end
            end
        end
        return nil
    end

    -- the lab that makes the cons: one of ours that can build a T1 bot con (the line's starter lab first: the lowest id)
    local function BotLab(T, conDef)
        local best
        for _, uid in ipairs(Spring.GetTeamUnits(T.teamID) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            if d and d.isFactory and T.BP.CanBuild(Spring.GetUnitDefID(uid), conDef.id) then
                local _, _, _, _, bp = Spring.GetUnitHealth(uid)
                if (not bp or bp >= 1) and (not best or uid < best) then best = uid end
            end
        end
        return best
    end

    -- RADAR_RING_ANY_LAB: any finished lab that makes a T1 ground con (bot or vehicle) -- a spine lab first, then any other, the starter lab
    -- last -- and the con it makes; nil when none
    local function AnyLab(T)
        local cons = { UnitDefNames[ROLES.Get("con_t1_veh")], UnitDefNames[ROLES.Get("con_t1_bot")] }
        local starter = T.WG and T.WG.StarterLab and T.WG.StarterLab()
        local sp = T.WG and T.WG.Spine
        local best, bestCon, bestRank
        for _, uid in ipairs(Spring.GetTeamUnits(T.teamID) or {}) do
            local ldef = Spring.GetUnitDefID(uid)
            local d = UnitDefs[ldef or -1]
            if d and d.isFactory then
                local _, _, _, _, bp = Spring.GetUnitHealth(uid)
                if not bp or bp >= 1 then
                    for _, cd in ipairs(cons) do
                        if cd and T.BP.CanBuild(ldef, cd.id) then
                            local rank = (uid == starter) and 2 or ((sp and sp.IsLab and sp.IsLab(uid)) and 0 or 1)
                            if not bestRank or rank < bestRank or (rank == bestRank and uid < best) then best, bestCon, bestRank = uid, cd, rank end
                            break
                        end
                    end
                end
            end
        end
        return best, bestCon
    end

    local function Risk(T, x, z)
        local e, o = 0, 0
        for _, u in ipairs(Spring.GetUnitsInCylinder(x, z, 900) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
            if Spring.GetUnitTeam(u) ~= T.teamID and not Spring.IsUnitAllied(u) then
                if not d then e = e + 50 elseif #(d.weapons or {}) > 0 and not d.canFly then e = e + (d.metalCost or 50) end
            elseif d and #(d.weapons or {}) > 0 and (d.speed or 0) > 0 and not d.canFly and Spring.GetUnitTeam(u) == T.teamID then o = o + (d.metalCost or 50) end
        end
        return e > o
    end

    local function UpdateRadarRing(T, frame, res)
        if T.rrF == frame then return end                                  -- (LT.Update runs it in every phase with FORWARD, UpdateGrids too)
        T.rrF = frame
        local C = T.CFG
        if not C.RADAR_RING or frame < C.RADAR_RING_FRAME then return end
        local S = State(T)
        local conDef, radarDef = UnitDefNames[ROLES.Get("con_t1_bot")], UnitDefNames[ROLES.Get("radar")]
        if not (conDef and radarDef) then return end
        if frame - S.siteF < 150 then return end
        S.siteF = frame
        local radars, pts = Survey(T)
        S.sites = Sites(T, pts) or S.sites
        if not S.sites then return end
        -- RADAR_RING_OFFSHOOTS (2026-12-15, user: "Make sure offshoots build a radar"): one site per spine offshoot, just behind its first
        -- block (toward the base: never in front of its lab's door), done only by a tower within RADAR_RING_OFFSHOOTS elmos of it
        local sites = S.sites
        local OR = C.RADAR_RING_OFFSHOOTS
        local SP = T.spineOn and T.spineMod
        if OR and SP and SP.Offshoots then
            sites = {}
            for _, s in ipairs(S.sites) do sites[#sites + 1] = s end
            for _, o in ipairs(SP.Offshoots()) do
                if o.blocks and o.blocks > 0 and o.x then
                    sites[#sites + 1] = { x = o.x - (o.dx or 0) * 220, z = o.z - (o.dz or 0) * 220, cover = (type(OR) == "number") and OR or 400, off = o.id }
                end
            end
        end
        -- RADAR_RING_FORWARD { STEP, N } (2026-12-23, user: "it is 7:50 and there is not a radar out side the base and we know where none of the enemy units
        -- are really" / "have a con follow up and place radar some point later"): after the ring's enemy side, N towers STEP apart further on toward the enemy
        local FW = C.RADAR_RING_FORWARD
        if FW then
            if sites == S.sites then sites = {}; for _, s in ipairs(S.sites) do sites[#sites + 1] = s end end
            local mb = T.WG and T.WG.MetalBot
            local a = S.sites[1]
            local fx, fz = mb and mb.foeBX, mb and mb.foeBZ
            if a and not fx and mb and mb.axisX then fx, fz = a.x + mb.axisX * 6000, a.z + mb.axisZ * 6000 end
            if a and fx then
                local d = math.max(1, Dist(a.x, a.z, fx, fz))
                for k = 1, FW.N or 2 do
                    local l = k * (FW.STEP or 1500)
                    if l < d - 1800 then sites[#sites + 1] = { x = a.x + (fx - a.x) / d * l, z = a.z + (fz - a.z) / d * l, fwd = k } end
                end
            end
        end
        local LN = C.RADAR_RING_LINE
        if LN then
            local cx, cz, busy = 0, 0, {}
            for _, p in ipairs(pts) do cx, cz = cx + p.x / #pts, cz + p.z / #pts end
            for uid, g in pairs(S.goal or {}) do if Spring.GetUnitDefID(uid) then busy[#busy + 1] = g end end
            sites, FW = LineSites(T, radars, busy, cx, cz, LN, 3), {}
        end
        -- open sites: no tower of ours within RADAR_RING_COVER
        local open = {}
        for _, s in ipairs(sites) do
            local covered = false
            for _, r in ipairs(radars) do if Dist(r.x, r.z, s.x, s.z) <= (s.cover or C.RADAR_RING_COVER) then covered = true; break end end
            if not covered then open[#open + 1] = s end
        end
        if S.pending > 0 and S.orderedF and frame - S.orderedF > 3600 then S.pending = 0 end   -- an order that never came out (lab lost)
        -- cons alive
        local alive = {}
        for uid in pairs(S.cons) do if Spring.GetUnitDefID(uid) then alive[#alive + 1] = uid else S.cons[uid] = nil end end
        -- order the cons: once at the start, again when every one is dead and a site is open
        if #alive == 0 and S.pending <= 0 and #open > 0 and (not S.orderedF or frame - S.orderedF >= C.RADAR_RING_RETRY) then
            local lab, cd
            if C.RADAR_RING_ANY_LAB then lab, cd = AnyLab(T) else lab, cd = BotLab(T, conDef), conDef end
            if lab then
                for _ = 1, C.RADAR_RING_CONS do CB.OrderCon(T.WG, lab, cd.id, frame, true) end
                S.lab, S.pending, S.orderedF, S.conDefID = lab, C.RADAR_RING_CONS, frame, cd.id
                Spring.Echo(string.format("[LT] %s radar ring: %d %s ordered from lab %d (%s) for %d sites", Clock(frame), C.RADAR_RING_CONS,
                    cd.name, lab, (UnitDefs[Spring.GetUnitDefID(lab) or -1] or {}).name or "?", #open))
            elseif frame - S.logF >= 1800 then
                S.logF = frame
                Spring.Echo("[LT] " .. Clock(frame) .. " radar ring: no lab of ours can build " .. conDef.name .. " yet")
            end
        end
        -- an idle con takes the open site nearest it (two cons never take the same site)
        local taken = {}
        S.goal = S.goal or {}
        for _, uid in ipairs(alive) do                                     -- (a site a busy con is on its way to: both went to the same one, eco_sim 2026-12-23)
            local g, q = S.goal[uid], Spring.GetUnitCommands(uid, 1)
            if g and (q and #q > 0 and (q[1].id < 0 or q[1].id == 10) or frame - g.f < 90) then
                for i, s in ipairs(open) do if Dist(g.x, g.z, s.x, s.z) < 700 then taken[i] = true end end
            else S.goal[uid] = nil end
        end
        for _, uid in ipairs(alive) do
            local q = Spring.GetUnitCommands(uid, 1)
            -- (a build or a walk; the stock widgets' GUARD on the lab is no work: real game 20261223_001317, both cons stood at the lab for minutes)
            local busy = q and #q > 0 and (not FW or q[1].id < 0 or q[1].id == 10)
            local x, _, z = Spring.GetUnitPosition(uid)
            -- FORWARD: from armed enemies worth more than ours beside it, back toward the base
            if FW and x and Risk(T, x, z) and S.sites[1] then
                local hx, hz = 0, 0
                for _, p in ipairs(pts) do hx, hz = hx + p.x / #pts, hz + p.z / #pts end
                local d = Dist(x, z, hx, hz)
                if d > 900 then
                    local gx, gz = x + (hx - x) / d * 600, z + (hz - z) / d * 600
                    Spring.GiveOrderToUnit(uid, 10, { gx, Spring.GetGroundHeight(gx, gz) or 0, gz }, {})
                    busy = true
                    if S.goal then S.goal[uid] = nil end
                end
            end
            if not busy and x and not Spring.GetUnitIsBeingBuilt(uid) and not S.goal[uid] then
                local best, bd
                for i, s in ipairs(open) do
                    if not taken[i] and not (FW and Risk(T, s.x, s.z)) then
                        -- (FORWARD: the enemy's side first -- the front of the ring, the forward ones, its flanks, last its back)
                        local d = Dist(x, z, s.x, s.z)
                        if LN then d = (d + 1500) / s.gain
                        elseif FW then d = d + 3000 * ((s == S.sites[1] and 0) or (s.fwd and s.fwd) or ((s == S.sites[2] or s == S.sites[3]) and 1) or 4) end
                        if not bd or d < bd then best, bd = i, d end
                    end
                end
                if best then
                    taken[best] = true
                    local s = open[best]
                    local sx, sz = Spot(radarDef.id, s.x, s.z, T)
                    if sx then
                        Spring.GiveOrderToUnit(uid, -radarDef.id, { sx, Spring.GetGroundHeight(sx, sz) or 0, sz, 0 }, {})
                        S.built = S.built + 1
                        S.goal[uid] = { x = sx, z = sz, f = frame }
                        Spring.Echo(string.format("[LT] %s radar ring: con %d builds %s at (%d, %d)%s%s (%d of %d sites open)", Clock(frame), uid,
                            radarDef.name, sx, sz, s.off and (" for offshoot " .. s.off) or "", s.fwd and (" forward " .. s.fwd) or s.gain and string.format(" uncovers %.0f cells", s.gain) or "", #open, #sites))
                    end
                end
            end
        end
    end

    -- a bot con the ring ordered: the next RADAR_RING_CONS that lab makes are the ring's (macro_runtime skips them: RadarRingOwns)
    local function Created(T, unitID, defID, builderID)
        local S = T.rr
        if not S or S.pending <= 0 or builderID ~= S.lab then return end
        local conDef = UnitDefNames[ROLES.Get("con_t1_bot")]
        if defID ~= (S.conDefID or (conDef and conDef.id)) then return end
        S.pending = S.pending - 1
        S.mine[unitID] = true
        S.cons[unitID] = true
    end

    local function Finished(T, unitID)
        local S = T.rr
        if not (S and S.mine[unitID]) then return end
        X.LT.AdoptCon(T, unitID, "radarring")          -- the broker knows it, and that it is taken
        Spring.Echo(string.format("[LT] %s radar ring: con %d out", Clock(T.frame or 0), unitID))
    end

    X.UpdateRadarRing, X.RadarRingCreated, X.RadarRingFinished = UpdateRadarRing, Created, Finished
    X.RadarRingOwns = function(T, unitID) return T.rr ~= nil and T.rr.mine[unitID] == true end
end

return M
