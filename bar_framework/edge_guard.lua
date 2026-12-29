-- bar_framework/edge_guard.lua  (unit_runtime EDGE_GUARD; nil = off)
-- A few Gators at the edge of the build power, where it is going up (user 2026-12-22): "making 1 gator that just defends the edge of the bp where
-- it is going up would help ... it just needs to defend where the bp can't reach and help push out the expation".
--
-- The macro (macro_runtime STARTER_ARMY) says how many (mb.edgeWant) and orders them from the starter lab; line_crew's LC.BandEdges gives the two
-- ends of the bands (mb.bandEdge: the outermost nano on each side).  While fewer than wanted are alive, a new UNIT is this module's (army_broker
-- Reserve, role EDGE_GUARD); the rest go to the army as before.  Twice a second, each guard:
--   FIGHT  an enemy ground unit within WATCH_R of its edge (or of the other edge, when its own is quiet): FIGHT to the nearest one.
--   BACK   those enemies are worth over BACK_RATIO x the guards there: MOVE next to the edge nano, whose reach covers it.
--   HOLD   nothing near: just outside the edge nano (OUT further along the bands, AHEAD toward the foe), so it moves out as the nanos do.
-- O(guards + units in two circles) per tick.  [EDGE] rows.
local M = {}
M.CFG = {
    UNIT       = "corgator",
    EVERY      = 15,
    OUT        = 200,
    AHEAD      = 200,
    WATCH_R    = 900,
    BACK_RATIO = 2.0,
    -- ONE_EACH (2026-12-22, user: "The units also over chased the grunt on our side of the map ... you send 1 gator if it dies great if not you only need to
    -- keep chasing it if there is expsoed things"): only as many guards fight as the enemies are worth (value / guard cost, rounded up), the nearest ones;
    -- and nobody follows an enemy further than CHASE_R from the edge nano.  false / nil = every guard, WATCH_R.
    ONE_EACH   = false,
    CHASE_R    = nil,
    BLIP_VALUE = 50,       -- a radar blip with no type
    FRESH      = 300,      -- frames mb.bandEdge / mb.edgeWant stay valid
}

local C, ARMY, MM, WGt, defID, cost, allyID
local guards, n = {}, 0      -- [uid] = { side, mode }
local infoCache = {}

local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

function M.Init(o)
    C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    ARMY, MM, WGt, allyID = o.ARMY, o.MM, o.WG, o.allyID
    local ud = UnitDefNames and UnitDefNames[C.UNIT]
    defID, cost = ud and ud.id, ud and ud.metalCost or 120
end

local function MB() return WGt and WGt.MetalBot end

function M.Owns(uid) return guards[uid] ~= nil end

function M.Take(uid, d)
    local mb = MB()
    local w = mb and mb.edgeWant
    local f = Spring.GetGameFrame()
    if d ~= defID or not w or f - w.frame > C.FRESH or n >= w.n then return false end
    -- the side with fewer guards
    local k = { [1] = 0, [-1] = 0 }
    for _, g in pairs(guards) do k[g.side] = k[g.side] + 1 end
    local side = k[1] < k[-1] and 1 or k[-1] < k[1] and -1 or M.lastSide or 1
    guards[uid], n = { side = side }, n + 1
    mb.edgeHave = n
    ARMY.Reserve(uid, "EDGE_GUARD")
    Spring.Echo(string.format("[EDGE] %s guard %d taken for side %d (%d of %d)", Clock(f), uid, side, n, w.n))
    return true
end

function M.Lost(uid)
    if not guards[uid] then return end
    guards[uid], n = nil, n - 1
    local mb = MB()
    if mb then mb.edgeHave = n end
    ARMY.Unreserve(uid)
    Spring.Echo(string.format("[EDGE] %s guard %d lost (%d left)", Clock(Spring.GetGameFrame()), uid, n))
end

-- value of an enemy unit for this: nil = not a ground unit that moves
local function Value(uid)
    local d = Spring.GetUnitDefID(uid)
    if not d then return C.BLIP_VALUE end
    local v = infoCache[d]
    if v == nil then
        local ud = UnitDefs[d]
        v = ud and not ud.canFly and (ud.speed or 0) > 0 and (ud.metalCost or C.BLIP_VALUE) or false
        infoCache[d] = v
    end
    return v
end

-- the enemies near edge e: nearest position and total value
local function Watch(e)
    local bx, bz, bd, val = nil, nil, nil, 0
    for _, uid in ipairs(Spring.GetUnitsInCylinder(e.x, e.z, C.WATCH_R, Spring.ENEMY_UNITS or -4) or {}) do
        if Spring.GetUnitAllyTeam(uid) ~= allyID then
            local v = Value(uid)
            local x, y, z = Spring.GetUnitPosition(uid)
            if v and x and y - (Spring.GetGroundHeight(x, z) or 0) < 60 then     -- (an air blip has no type either: it is high up)
                val = val + v
                local dd = (x - e.x) ^ 2 + (z - e.z) ^ 2
                if not bd or dd < bd then bx, bz, bd = x, z, dd end
            end
        end
    end
    return bx, bz, val
end

function M.Step(frame)
    if frame % C.EVERY ~= 0 or n == 0 then return end
    local mb = MB()
    local E = mb and mb.bandEdge
    if not E or frame - E.frame > C.FRESH then return end
    local fx, fz
    if MM and MM.Foe then fx, fz = MM.Foe() end
    local seen, have = {}, {}
    for _, side in ipairs({ 1, -1 }) do
        local e = E[side]
        if e then
            local x, z, val = Watch(e)
            seen[side] = { x = x, z = z, val = val }
            have[side] = 0
            if x then M.lastSide = side end
        end
    end
    for _, g in pairs(guards) do
        g.at = E[g.side] and g.side or -g.side
        if seen[g.at] and not seen[g.at].x and seen[-g.at] and seen[-g.at].x then g.at = -g.at end     -- (its own edge is quiet: help the other)
        if have[g.at] then have[g.at] = have[g.at] + cost end
    end
    local send = {}
    if C.ONE_EACH then
        local l = {}
        for uid, g in pairs(guards) do
            local s, x, _, z = seen[g.at], Spring.GetUnitPosition(uid)
            if s and s.x and x then l[#l + 1] = { uid = uid, at = g.at, d = (x - s.x) ^ 2 + (z - s.z) ^ 2 } end
        end
        table.sort(l, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
        local k = {}
        for _, q in ipairs(l) do
            k[q.at] = (k[q.at] or 0) + 1
            if k[q.at] <= math.ceil(seen[q.at].val / cost) then send[q.uid] = true end
        end
    end
    for uid, g in pairs(guards) do
        local e, s = E[g.at], seen[g.at]
        if s and s.x and (C.ONE_EACH and not send[uid] or C.CHASE_R and (s.x - e.x) ^ 2 + (s.z - e.z) ^ 2 > C.CHASE_R ^ 2) then s = { val = s.val } end   -- (hold)
        if e and s then
            local mode, cmd, x, z, prio = "HOLD", ARMY.CMD_FIGHT, nil, nil, ARMY.PRIO.HOME_GUARD
            if s.x and s.val > C.BACK_RATIO * have[g.at] then
                mode, cmd, x, z, prio = "BACK", ARMY.CMD_MOVE, e.x, e.z, ARMY.PRIO.RESPOND
            elseif s.x then
                mode, x, z, prio = "FIGHT", s.x, s.z, ARMY.PRIO.RESPOND
            else
                local dx, dz = (fx or e.x) - e.x, (fz or e.z) - e.z
                local l = math.max(1, math.sqrt(dx * dx + dz * dz))
                x, z = e.x + e.ox * C.OUT + dx / l * C.AHEAD, e.z + e.oz * C.OUT + dz / l * C.AHEAD
            end
            if g.mode ~= mode then
                if g.prio and prio > g.prio then ARMY.Release(uid) end     -- (the broker refuses a less urgent claim over a more urgent one)
                g.mode, g.prio = mode, prio
                g.logF = g.logF or -1e9
                if frame - g.logF >= 150 then
                    g.logF = frame
                    Spring.Echo(string.format("[EDGE] %s guard %d %s at (%.0f, %.0f), side %d: enemy value %.0f, guards there %.0f", Clock(frame), uid,
                        mode, x, z, g.at, s.val, have[g.at]))
                end
            end
            ARMY.Claim(prio, uid, { role = "EDGE_GUARD", cmd = cmd, x = x, z = z, eps = 100 }, frame)
        end
    end
end

return M
