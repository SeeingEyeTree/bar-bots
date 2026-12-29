-- bar_framework/spine_own.lua -- nano OWNERSHIP for the spine (2026-12-21, slot_spine GRID.UPGRADE).
--
-- User 2026-12-21: "You need to have an idea of 'ownership' for each nano since nanos overlap a lot.  You don't control them just make sure there
-- is enough bp for all the labs."  Bookkeeping only: no orders.  Every nano counts for ONE lab (or one upgrade spot that will hold a lab), so a
-- lab's owned count says whether it has its build power, and a nano in reach of three labs is not counted three times.
--
-- Assign(labs, nanos, reach):
--   labs  = { { key, x, z, tier = "t1" | "t2" | "t3", target = n, rad = footprint half }, ... }
--   nanos = { { id, x, z }, ... }
--   reach = a nano's build distance (a nano reaches a lab when centre distance <= reach + rad)
-- The higher tier takes first; inside a tier the labs take one nano per round (nearest first), so two T2 labs sharing a row of nanos split it.
-- Past every target the left-over nanos count as SPARE for the nearest lab in reach (byLab[key].spare).
-- Returns { byLab = { [key] = { n, target, spare, reach } }, byNano = { [id] = key }, spare = n, free = n (in reach of no lab) }.
-- Cost: labs x nanos distance tests (run it every few seconds, not per frame).

local M = {}

local TIER = { t3 = 3, t2 = 2, t1 = 1 }

function M.Assign(labs, nanos, reach)
    reach = reach or 400
    local byLab, byNano = {}, {}
    local cand = {}
    for _, L in ipairs(labs) do
        local r = reach + (L.rad or 48)
        local r2 = r * r
        local list = {}
        for _, n in ipairs(nanos) do
            local dx, dz = n.x - L.x, n.z - L.z
            local d = dx * dx + dz * dz
            if d <= r2 then list[#list + 1] = { id = n.id, d = d } end
        end
        table.sort(list, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end)
        cand[L.key] = list
        byLab[L.key] = { n = 0, target = L.target or 0, spare = 0, reach = #list, tier = L.tier }
    end
    local order = {}
    for _, L in ipairs(labs) do order[#order + 1] = L end
    table.sort(order, function(a, b)
        local ta, tb = TIER[a.tier] or 0, TIER[b.tier] or 0
        if ta ~= tb then return ta > tb end
        return tostring(a.key) < tostring(b.key)
    end)
    -- round robin inside each tier
    local k = 1
    while k <= #order do
        local tier = order[k].tier
        local group = {}
        while k <= #order and order[k].tier == tier do group[#group + 1] = order[k]; k = k + 1 end
        local pos = {}
        local moved = true
        while moved do
            moved = false
            for _, L in ipairs(group) do
                local o = byLab[L.key]
                if o.n < o.target then
                    local list, p = cand[L.key], pos[L.key] or 1
                    while p <= #list and byNano[list[p].id] do p = p + 1 end
                    pos[L.key] = p + 1
                    if p <= #list then
                        byNano[list[p].id] = L.key
                        o.n = o.n + 1
                        moved = true
                    end
                end
            end
        end
    end
    -- spares: the nearest lab in reach
    local spare, free = 0, 0
    local best = {}
    for _, L in ipairs(labs) do
        for _, c in ipairs(cand[L.key]) do
            if not byNano[c.id] then
                local b = best[c.id]
                if not b or c.d < b.d then best[c.id] = { key = L.key, d = c.d } end
            end
        end
    end
    for _, n in ipairs(nanos) do
        if not byNano[n.id] then
            local b = best[n.id]
            if b then byLab[b.key].spare = byLab[b.key].spare + 1; spare = spare + 1 else free = free + 1 end
        end
    end
    return { byLab = byLab, byNano = byNano, spare = spare, free = free }
end

return M
