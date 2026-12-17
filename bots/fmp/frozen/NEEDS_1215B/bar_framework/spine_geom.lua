-- bar_framework/spine_geom.lua -- the spine's orientation helpers (slot_spine.lua).
-- Kept from the old bar_framework/spine.lua (LINE_CLICK's cell spine) when that module was removed on 2026-11-30: slot_spine
-- used only these three functions of it.
--   Geometry(baseX, baseZ, mapX, mapZ) -> { dx, dz, px, pz, rot, facing }: the front points from our base toward the map centre
--                                         along the dominant axis; rot turns a blueprint's east (+x) onto it; facing is a lab's.
--   GeometryFor(dx, dz, px, pz)        -> the same for a given front direction.
--   StackOffset(i)                     -> 0, 1, -1, 2, -2, ...: the i-th cell's offset across the front.

local M = {}

local function RotateOffset(x, z, r)    -- same convention as blueprint_placer
    if     r == 0 then return  x,  z
    elseif r == 1 then return -z,  x
    elseif r == 2 then return -x, -z
    elseif r == 3 then return  z, -x
    end
    return x, z
end

local function FacingFor(dx, dz)
    if dz > 0 then return 0 elseif dz < 0 then return 2 elseif dx > 0 then return 1 end
    return 3
end

function M.GeometryFor(dx, dz, px, pz)
    local rot = 0
    for r = 0, 3 do      -- blueprint east (+x) must point along the front
        local rx, rz = RotateOffset(1, 0, r)
        if rx == dx and rz == dz then rot = r end
    end
    return { dx = dx, dz = dz, px = px or dz, pz = pz or dx, rot = rot, facing = FacingFor(dx, dz) }
end

function M.Geometry(baseX, baseZ, mapX, mapZ)
    local ex, ez = mapX - 2 * baseX, mapZ - 2 * baseZ
    local dx, dz
    if math.abs(ex) >= math.abs(ez) then dx, dz = (ex >= 0) and 1 or -1, 0
    else dx, dz = 0, (ez >= 0) and 1 or -1 end
    return M.GeometryFor(dx, dz)
end

function M.StackOffset(i)
    if i <= 1 then return 0 end
    local m = math.floor(i / 2)
    return (i % 2 == 0) and m or -m
end

return M
