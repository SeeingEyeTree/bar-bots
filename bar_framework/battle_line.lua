-- bar_framework/battle_line.lua -- a big group's places in a fight: a line along THEIR front, every gun in range (early_pair MICRO.LINE; combat_arena/skirm.lua "line")
-- User 2026-12-24: "The concave logic ... works really well in the early game but does not scale well to when you have 25+ units.  It breaks combat width princples ... you want to more fight in a
-- line where everyone can shoot then have units pilling up at the back that can't do much."  Until then every unit drove to 0.85 x its range from ONE target on its own bearing: thirty that come from
-- the same side share a bearing and a spot (knowledge/learning/concepts.md, combat width; questions #228).
--   columns GAP apart across their front and WRAP x the range round each end; as many rows as that takes, ROWS at most (then the line is wider)
--   a column stands in range of the nearest enemies before it; past their last unit it bends round it (their flank), BEND radians at most
--   the front row stands closer by a row's depth, so the last row still reaches
--   nobody crosses: columns go by where the units are across the front; the front's direction turns slowly (TURN of the way a call)
--   each unit shoots at the enemy nearest to it, so the shots spread along their front
-- Plan(units { uid, x, z, r }, foes { uid, x, z }, cfg, state) -> { [uid] = { x, z, tid } }, columns, rows.  O(units x foes): give it the FOES nearest ones.
local M = {}
M.CFG = { N = 16, GAP = 52, ROW = 42, ROWS = 3, WRAP = 1.0, BEND = 1.9, EDGE = 0.92, NEAREST = 0.5, TURN = 0.3, FOES = 40, FOE_R = 900,
          NANO = false }   -- NANO (early_pair LinePlan): guns per enemy nano turret in range, before the tanks; false = tanks only

local sqrt, cos, sin, abs, min, max, ceil, floor = math.sqrt, math.cos, math.sin, math.abs, math.min, math.max, math.ceil, math.floor

function M.Plan(units, foes, C, S)
    local n, m = #units, #foes
    if n == 0 or m == 0 then return {}, 0, 0 end
    local cx, cz, ex, ez, r = 0, 0, 0, 0, 1e9
    for _, u in ipairs(units) do cx, cz, r = cx + u.x / n, cz + u.z / n, min(r, u.r) end
    for _, e in ipairs(foes) do ex, ez = ex + e.x / m, ez + e.z / m end
    local ax, az = ex - cx, ez - cz
    local d = sqrt(ax * ax + az * az)
    if d < 40 and S.ax then ax, az, d = S.ax, S.az, 1 end                    -- (among each other: the direction of before)
    ax, az = ax / max(1e-3, d), az / max(1e-3, d)
    if S.ax and S.ax * ax + S.az * az > 0 then
        ax, az = S.ax + C.TURN * (ax - S.ax), S.az + C.TURN * (az - S.az)
        d = sqrt(ax * ax + az * az); ax, az = ax / d, az / d
    end
    S.ax, S.az = ax, az
    local tx, tz = -az, ax
    local lo, hi
    for _, e in ipairs(foes) do
        e.f, e.l = (e.x - ex) * ax + (e.z - ez) * az, (e.x - ex) * tx + (e.z - ez) * tz
        if not lo or e.l < lo.l then lo = e end
        if not hi or e.l > hi.l then hi = e end
    end
    local wide = hi.l - lo.l + 2 * C.WRAP * r
    local rows = max(1, min(C.ROWS, ceil(n * C.GAP / wide)))
    local cols = ceil(n / rows)
    for _, u in ipairs(units) do u.l, u.f = (u.x - ex) * tx + (u.z - ez) * tz, (u.x - ex) * ax + (u.z - ez) * az end
    table.sort(units, function(p, q) if p.l ~= q.l then return p.l < q.l end return p.uid < q.uid end)
    local out, mid = {}, (lo.l + hi.l) / 2
    for c = 1, cols do
        local col = {}
        for i = (c - 1) * rows + 1, min(n, c * rows) do col[#col + 1] = units[i] end
        table.sort(col, function(p, q) if p.f ~= q.f then return p.f > q.f end return p.uid < q.uid end)
        local q = mid + (c - (cols + 1) / 2) * C.GAP
        for k, u in ipairs(col) do
            local R = max(C.NEAREST * u.r, C.EDGE * u.r - (rows - 1) * C.ROW)
            local f, l
            local e = q < lo.l and lo or q > hi.l and hi or nil
            if e then
                local a = min(C.BEND, abs(q - e.l) / R)
                local R2 = R + (k - 1) * C.ROW                               -- (rows round the end stand further out, not behind)
                f, l = e.f - cos(a) * R2, e.l + (q < e.l and -1 or 1) * sin(a) * R2
            else
                for _, o in ipairs(foes) do
                    local dl = o.l - q
                    if abs(dl) < R then local g = o.f - sqrt(R * R - dl * dl); if not f or g < f then f = g end end
                end
                f, l = (f or min(lo.f, hi.f)) - (k - 1) * C.ROW, q
            end
            local best, bd
            for _, o in ipairs(foes) do local dd = (o.x - u.x) ^ 2 + (o.z - u.z) ^ 2; if not bd or dd < bd then best, bd = o, dd end end
            out[u.uid] = { x = ex + ax * f + tx * l, z = ez + az * f + tz * l, tid = best.uid }
        end
    end
    return out, cols, rows
end
return M
