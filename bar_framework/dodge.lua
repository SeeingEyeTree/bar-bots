-- bar_framework/dodge.lua -- steer a fast, fragile unit past enemies without entering their weapon range
-- (2026-12-22, user: "check the enemy range and moveing out of the way faster.  The only time they should ever die to grunts or gatos is if they get cut
-- off, or if they are trying to kill them").
--
-- D.Steer(u, gx, gz, foes, o) -> x, z, a   where to MOVE now, or nil: nothing near, go straight on
--   u     { x, z, hx, hz (heading, unit vector), v (its speed, elmos/s), prev = the a of the last call (nil = none) }
--   o.HYST  a heading costs this much per 180 degrees it is off prev: without it a unit whose goal is behind the enemy picks a new way every call, goes
--           nowhere and is walked down (game 220646, 5:29-5:35)
--   foes  { { x, z, vx, vz (elmos/frame), r (weapon range), v (its top speed, elmos/s; 0 = static) }, ... }
--   o     { M = elmos kept outside the range, LAG = frames an order takes, TURN = its turn rate (degrees/s), HORIZON = frames looked ahead, LOOK = 350 }
-- For DIRS headings it plays the next HORIZON frames forward -- the unit keeps its old heading for LAG frames, then turns at TURN while the enemies walk
-- at it -- and takes the heading that spends the least time in range (deeper = worse), then the one that gets nearest the goal.
-- Pure (no Spring calls): early_pair DODGE and the arena (combat_arena/skirm.lua "run") share it.  O(DIRS x steps x foes near) per call.
local M = {}
local sqrt, cos, sin, atan2, pi, max, min = math.sqrt, math.cos, math.sin, math.atan2, math.pi, math.max, math.min
local STEP = 6

function M.Steer(u, gx, gz, foes, o)
    local m, look = o.M or 50, o.LOOK or 350
    local near = {}
    for i = 1, #foes do
        local e = foes[i]
        local R = e.r + m
        local dx, dz = e.x - u.x, e.z - u.z
        if dx * dx + dz * dz < (R + look) ^ 2 then near[#near + 1] = e end
    end
    if #near == 0 then return nil end
    local lag, turn, hor, dirs = o.LAG or 12, (o.TURN or 120) * pi / 180 / 30, o.HORIZON or 60, o.DIRS or 20
    local v = u.v / 30
    local a0 = atan2(u.hz, u.hx)
    local goalA = atan2(gz - u.z, gx - u.x)
    local g0 = sqrt((gx - u.x) ^ 2 + (gz - u.z) ^ 2)
    local best, ba
    local hyst = u.prev and (o.HYST or 0) or 0
    for k = 0, dirs - 1 do
        local want = goalA + k * 2 * pi / dirs
        local x, z, a, cost, closest = u.x, u.z, a0, 0, g0
        for f = STEP, hor, STEP do
            if f > lag then
                local d = (want - a + pi) % (2 * pi) - pi
                a = a + max(-turn * STEP, min(turn * STEP, d))
            end
            x, z = x + cos(a) * v * STEP, z + sin(a) * v * STEP
            for i = 1, #near do
                local e = near[i]
                -- the enemy walks at us (its own velocity for the lag)
                local ex, ez = e.x + (e.vx or 0) * min(f, lag), e.z + (e.vz or 0) * min(f, lag)
                local dx, dz = x - ex, z - ez
                local d = sqrt(dx * dx + dz * dz) - (e.v or 0) / 30 * max(0, f - lag)
                if d < e.r + m then cost = cost + 1 + 3 * (e.r + m - d) / (e.r + m) + (d < e.r and 2 or 0) end
            end
            closest = min(closest, sqrt((gx - x) ^ 2 + (gz - z) ^ 2))
        end
        cost = cost * 100 + (sqrt((gx - x) ^ 2 + (gz - z) ^ 2) * 0.5 + closest * 0.5) * 0.2
        if hyst > 0 then cost = cost + hyst * math.abs((want - u.prev + pi) % (2 * pi) - pi) / pi end
        if not best or cost < best then best, ba = cost, want end
    end
    if ba == goalA and g0 < 260 then return gx, gz, ba end
    return u.x + cos(ba) * 260, u.z + sin(ba) * 260, ba
end

return M
