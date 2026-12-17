-- bar_framework/line_transition/nano_cols/measure.lua
-- NC_MEASURE (2026-11-29, logging only): a [NCM] row each minute -- nano rows started and how many had a standing nano in reach of their
-- first nano, the block sessions started by air / ground cons (T1, T2), blocks past the predicted extent (NC_KEEP_OFF_SPINE) and near the
-- spine, and the block's frame (origin, axes, width) for nc_measure.py.  Part of line_transition (installed with nano_cols/*).

local M = {}

function M.Install(X)
    local Clock = X.Clock

    function X.NcIsAir(id)
        local d = UnitDefs[Spring.GetUnitDefID(id) or -1]
        return d ~= nil and d.canFly == true
    end

    -- the standing nanos in reach of (x, z) that stand in the block's strip (NC_MEASURE's "first nano in reach")
    function X.NcStripNanos(T, nc, x, z, except)
        local out, L = {}, nc.L
        for _, nid in ipairs(T.BP.NanosInRange(x, z, except) or {}) do
            local nx, _, nz = Spring.GetUnitPosition(nid)
            if nx then
                local _, c = L.Local(nx, nz)
                if c >= -48 and c <= L.width + 48 then out[#out + 1] = nid end
            end
        end
        return out
    end

    -- NC_MEASURE counters (a [NCM] row each minute)
    function X.NcMeasure(nc)
        nc.m = nc.m or { rows = 0, chained = 0, airT1 = 0, airT2 = 0, ground = 0, lifts = 0 }
        return nc.m
    end
    -- a nano row started: was its first nano in reach of a standing nano?
    function X.NcMeasureNanoRow(T, nc, items)
        if not (T.CFG.NC_MEASURE and items[1]) then return end
        local m = X.NcMeasure(nc)
        m.rows = m.rows + 1
        if #(X.NcStripNanos(T, nc, items[1].x, items[1].z) or T.BP.NanosInRange(items[1].x, items[1].z) or {}) > 0 then m.chained = m.chained + 1 end
    end
    function X.NcMeasureTick(T, nc, frame)
        if not (T.CFG.NC_MEASURE and frame % 1800 == 0) then return end
        local m = X.NcMeasure(nc)
        local past, nearSpine = 0, 0
        local e = nc.extent
        local SP = T.spineOn and T.spineMod
        for _, b in pairs(nc.blocks) do
            local a = nc.L.RowA(b.r)
            if e and (a < e.a0 or a > e.a1) then past = past + 1 end
            local cx, cz = nc.L.BlockCenter(b.j, b.r)
            if SP and SP.OnLattice and SP.OnLattice(cx, cz, 200) then nearSpine = nearSpine + 1 end
        end
        local L = nc.L
        Spring.Echo(string.format("[NCM] %s nano rows %d (first nano in reach %d) | T1 sessions air %d ground %d, T2 air %d, lifts %d | blocks %d past extent %d near spine %d | t2 %s | origin %d %d u %d %d v %d %d w %d",
            Clock(frame), m.rows, m.chained, m.airT1, m.ground, m.airT2, m.lifts, (function() local n = 0; for _ in pairs(nc.blocks) do n = n + 1 end; return n end)(),
            past, nearSpine, tostring(nc.t2), L.ox, L.oz, L.ux, L.uz, L.vx, L.vz, L.width))
    end
end

return M
