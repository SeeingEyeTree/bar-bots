-- bar_framework/spine_chain.lua -- the spine's CHAIN (slot_spine GRID.CHAIN, 2026-11-29; user: "nothing should take more than 20 seconds
-- to go up ... chain nanos"): a block's nanos go up nearest-first to the build power that stands, so each one is built with nanos helping
-- and then helps the next.  Pure helpers; slot_spine owns the lattice, the anchor search and the lift orders.
--   Standing(teamID)                -> { {x, z, uid = id}, ... }: our finished nano turrets (any: the line's, the labs', the spine's)
--   Reach()                         -> the nano's build reach used for "in reach" (buildDistance - 16)
--   OrderQueue(queue, pts)          -> firstDist: reorders `queue` in place -- its nano items first, each next the one nearest a standing
--                                      point or a nano already chosen (greedy), then the other items in their order; firstDist = the first
--                                      nano's distance to the standing build power (nil with none standing)
--   LiftPool(pts, own, busy, x, z)  -> the nanos to fly to (x, z), best first: our own (own(uid) -> true) rearmost first, then the others
--                                      nearest first; busy(uid) -> true leaves one out

local M = {}

local function Dist2(ax, az, bx, bz) return (ax - bx) ^ 2 + (az - bz) ^ 2 end
local function NanoDef() return UnitDefNames.cornanotc end

function M.Standing(teamID)
    local nd = NanoDef()
    local pts = {}
    if not nd then return pts end
    for _, uid in ipairs(Spring.GetTeamUnits(teamID) or {}) do
        if Spring.GetUnitDefID(uid) == nd.id and not Spring.GetUnitIsBeingBuilt(uid) then
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then pts[#pts + 1] = { x, z, uid = uid } end
        end
    end
    return pts
end

function M.Reach() local nd = NanoDef(); return ((nd and nd.buildDistance) or 400) - 16 end

function M.OrderQueue(queue, pts)
    local nanos, rest = {}, {}
    for _, it in ipairs(queue) do if it.cls == "nano" then nanos[#nanos + 1] = it else rest[#rest + 1] = it end end
    local order, firstDist = {}, nil
    while #nanos > 0 do
        local bk, bd
        for k, it in ipairs(nanos) do
            local d
            for _, p in ipairs(pts) do local e = Dist2(it.wx, it.wz, p[1], p[2]); if not d or e < d then d = e end end
            for _, o in ipairs(order) do local e = Dist2(it.wx, it.wz, o.wx, o.wz); if not d or e < d then d = e end end
            d = d or 0
            if not bd or d < bd then bk, bd = k, d end
        end
        local it = table.remove(nanos, bk)
        if #order == 0 then firstDist = (#pts > 0) and math.sqrt(bd) or nil end
        order[#order + 1] = it
    end
    for k = #queue, 1, -1 do queue[k] = nil end
    for _, it in ipairs(order) do queue[#queue + 1] = it end
    for _, it in ipairs(rest) do queue[#queue + 1] = it end
    return firstDist
end

function M.LiftPool(pts, own, busy, x, z)
    local pool = {}
    for _, p in ipairs(pts) do
        if not busy(p.uid) then pool[#pool + 1] = { uid = p.uid, d = Dist2(p[1], p[2], x, z), own = own(p.uid) and 0 or 1 } end
    end
    table.sort(pool, function(a, b)
        if a.own ~= b.own then return a.own < b.own end
        if a.own == 0 then if a.d ~= b.d then return a.d > b.d end else if a.d ~= b.d then return a.d < b.d end end
        return a.uid < b.uid
    end)
    return pool
end

return M
