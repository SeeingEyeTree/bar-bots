-- bar_framework/spots/map_spots.lua  (2026-12-10, the Supreme bot: the map's mex spots, geo vents and water, and whose they are now)
-- Spots come from BAR's own "API Resource Spot Finder": the synced gadget publishes game rules params for AIs (mex_count, mex_x<i>,
-- mex_y<i>, mex_z<i>, mex_metal<i>), which any widget can read, the single-client shim included (map_spots.py checks them).  Geo vents are
-- features with FeatureDefs[..].geoThermal.  Water: a coarse grid of ground heights, read once.  Sea mexes are left out for now (user
-- 2026-12-10: "Ignore the sea mexs for right now").
--
--   local MS = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/map_spots.lua")
--   local map = MS.New(cfg)             -- reads everything once (call after GameStart)
--   map.mex  = { {i, x, z, y, worth, ours = bool, state = "free"|"t1"|"t2"|"enemy", uid}, ... }   land spots only
--   map.geo  = { {i, x, z, ours, state, uid}, ... }
--   MS.Refresh(map, units, frame)       -- spot states from our extractors / geos (units = the runtime's classified unit list)
--   MS.WaterSites(map, x, z, r, depth)  -- water cells within r of (x, z), deep enough, nearest first
--   MS.IsWater(map, x, z)
local M = {}

M.GRID = 64

local function Dist2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end

function M.New(cfg)
    cfg = cfg or {}
    local map = { mex = {}, geo = {}, sea = {}, W = Game.mapSizeX, Z = Game.mapSizeZ, G = M.GRID }
    local gr = Spring.GetGameRulesParam
    local n = gr("mex_count") or 0
    for i = 1, n do
        local x, y, z, m = gr("mex_x" .. i), gr("mex_y" .. i), gr("mex_z" .. i), gr("mex_metal" .. i)
        if x and z then
            local gy = Spring.GetGroundHeight(x, z) or y or 0
            local s = { i = i, x = x, z = z, y = gy, worth = m or 0, state = "free" }
            if gy > 0 then map.mex[#map.mex + 1] = s else map.sea[#map.sea + 1] = s end
        end
    end
    for _, f in ipairs(Spring.GetAllFeatures() or {}) do
        local fd = FeatureDefs[Spring.GetFeatureDefID(f)]
        if fd and fd.geoThermal then
            local x, _, z = Spring.GetFeaturePosition(f)
            map.geo[#map.geo + 1] = { i = #map.geo + 1, x = x, z = z, state = "free" }
        end
    end
    -- heights on a coarse grid (water < 0)
    local G = M.GRID
    map.nx, map.nz = math.floor(map.W / G), math.floor(map.Z / G)
    map.h = {}
    for j = 0, map.nz - 1 do
        local row = {}
        for i = 0, map.nx - 1 do row[i] = Spring.GetGroundHeight(i * G + G / 2, j * G + G / 2) or 0 end
        map.h[j] = row
    end
    return map
end

-- Which side is ours: spots nearer our spawn centroid than the mirror of it (the team maps are point-symmetric).  Called once the
-- commanders are known.
function M.SetHome(map, hx, hz)
    map.hx, map.hz = hx, hz
    map.ex, map.ez = map.W - hx, map.Z - hz
    local function ours(s) return Dist2(s.x, s.z, hx, hz) <= Dist2(s.x, s.z, map.ex, map.ez) end
    map.ourMex = 0
    for _, s in ipairs(map.mex) do s.ours = ours(s); if s.ours then map.ourMex = map.ourMex + 1 end end
    for _, g in ipairs(map.geo) do g.ours = ours(g) end
end

function M.Height(map, x, z)
    local i = math.min(math.max(math.floor(x / map.G), 0), map.nx - 1)
    local j = math.min(math.max(math.floor(z / map.G), 0), map.nz - 1)
    return map.h[j][i]
end

function M.IsWater(map, x, z) return M.Height(map, x, z) < 0 end

-- grid cells within r of (x, z) at least `depth` deep, nearest first (cell centres)
function M.WaterSites(map, x, z, r, depth)
    local G, out = map.G, {}
    local i0, i1 = math.max(0, math.floor((x - r) / G)), math.min(map.nx - 1, math.floor((x + r) / G))
    local j0, j1 = math.max(0, math.floor((z - r) / G)), math.min(map.nz - 1, math.floor((z + r) / G))
    for j = j0, j1 do
        local row = map.h[j]
        for i = i0, i1 do
            if row[i] <= -depth then
                local cx, cz = i * G + G / 2, j * G + G / 2
                local d2 = Dist2(cx, cz, x, z)
                if d2 <= r * r then out[#out + 1] = { x = cx, z = cz, d2 = d2 } end
            end
        end
    end
    table.sort(out, function(a, b) return a.d2 < b.d2 end)
    return out
end

-- Spot states from what stands on them.  byClass = runtime units by class ({ mex = {uid...}, mex2 = ..., geo = ..., geo2 = ... }).
-- Enemy extractors: a spot a build failed on for a reason we cannot see is put on cooldown by the planner, not here.
function M.Refresh(map, byClass, posOf)
    for _, s in ipairs(map.mex) do s.state, s.uid = "free", nil end
    for _, g in ipairs(map.geo) do g.state, g.uid = "free", nil end
    local function mark(list, uids, state, r2)
        for _, u in ipairs(uids or {}) do
            local x, z = posOf(u)
            if x then
                local best, bd = nil, r2
                for _, s in ipairs(list) do
                    local d = Dist2(x, z, s.x, s.z)
                    if d < bd then best, bd = s, d end
                end
                if best and (best.state == "free" or state == "t2") then best.state, best.uid = state, u end
            end
        end
    end
    mark(map.mex, byClass.mex, "t1", 80 * 80)
    mark(map.mex, byClass.mex2, "t2", 80 * 80)
    mark(map.geo, byClass.geo, "t1", 100 * 100)
    mark(map.geo, byClass.geo2, "t2", 100 * 100)
end

return M
