-- bar_framework/zone_index.lua -- "which of these circles is this point in", without walking all of them
-- (2026-12-24, user: "make sure nothing grows out of control as unit count does".  early_pair asked every known tower, nano and building of the enemy for every unit, every
-- 80 elmos of its way and every firing spot: 0.5 s of Lua a game-minute at 10:00, 33 s at 17:00, single frames over a second.)
--   ZI.At(list, x, z)  the circles { x, z, r } of `list` that may hold (x, z), in the list's own order: every circle that holds the point is in it, so a test over
--                      At() gives what the same test over the whole list gives.  Built on the first question, kept on the list; append to a list freely (it is
--                      built again), but do not move a circle once a question was asked.
local M = {}
local CELL = 256
local floor = math.floor
local EMPTY = {}

function M.At(list, x, z)
    local g = list.zi
    if not g or list.ziN ~= #list then
        g = {}
        for i = 1, #list do
            local c = list[i]
            local r = c.r
            if r > 0 then
                local cx, cz, r2 = c.x, c.z, r * r
                for a = floor((cx - r) / CELL), floor((cx + r) / CELL) do
                    -- (the nearest point of the cell to the centre: the corners of the box a circle does not reach are left out; + 1 for rounding)
                    local dx = cx < a * CELL and a * CELL - cx or cx > (a + 1) * CELL and cx - (a + 1) * CELL or 0
                    for b = floor((cz - r) / CELL), floor((cz + r) / CELL) do
                        local dz = cz < b * CELL and b * CELL - cz or cz > (b + 1) * CELL and cz - (b + 1) * CELL or 0
                        if dx * dx + dz * dz <= r2 + 1 then
                            local k = a * 4096 + b
                            local l = g[k]
                            if l then l[#l + 1] = c else g[k] = { c } end
                        end
                    end
                end
            end
        end
        list.zi, list.ziN = g, #list
    end
    return g[floor(x / CELL) * 4096 + floor(z / CELL)] or EMPTY
end

return M
