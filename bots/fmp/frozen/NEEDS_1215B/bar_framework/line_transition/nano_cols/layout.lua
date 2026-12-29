-- bar_framework/line_transition/nano_cols/layout.lua
-- Geometry of the nano-column block (user 2026-10-30): building columns B and nano columns N side by side, B N B N B N B
-- (NC nano columns, NC + 1 building columns; a nano column is shared by the building columns on both sides of it).
-- Pure geometry: no Spring calls.  Two local axes:
--   a  along the columns (the fronts grow in +a and -a from the origin row), world = u * a
--   c  across the columns, 0 at the edge next to the line and growing away from it, world = v * c
-- Sizes (elmos, from the unit defs): building column 320 wide = 5 mexes (64) = 4 fusions (80); 6 winds (288) or 3 AFUS (288) sit
-- centred in it.  Nano column 144 = 3 nanos (48).  A BLOCK is one 192-tall cell of a building column: 6x4 winds, 5x3 mexes / mohos,
-- 4x2 fusions (160 tall), 3x2 AFUS, or two T2 air labs (144x144 each).  Block row r spans a = 192 r +- 96; nano row q (48 tall) sits at
-- a = 48 q - 72, so block row r holds nano rows 4r .. 4r + 3.  Every nano of a nano column reaches the whole width of both building
-- columns beside it (the far mex centre is 360 from the column centre, reach 400 + 32).
-- Offsets keep every centre on the engine's build grid (16 elmos; +8 for 48 / 80 / 144-wide footprints) when the origin is a multiple of 16.

local M = {}

M.BW, M.NW, M.ROW_H, M.NANO_H = 320, 144, 192, 48
M.PITCH = M.BW + M.NW            -- 464: one building column + one nano column

-- item offsets inside a block (dc from the building column's near edge, da from the block row's centre); n = roles.lua role
local SPEC = {}
do
    local function grid(role, dcs, das)
        local out = {}
        for _, da in ipairs(das) do for _, dc in ipairs(dcs) do out[#out + 1] = { role = role, dc = dc, da = da } end end
        return out
    end
    SPEC.mex  = grid("mex",    { 32, 96, 160, 224, 288 }, { -64, 0, 64 })
    SPEC.moho = grid("moho",   { 32, 96, 160, 224, 288 }, { -64, 0, 64 })
    SPEC.wind = grid("wind",   { 40, 88, 136, 184, 232, 280 }, { -72, -24, 24, 72 })
    -- NC_WIND_ROWGAP (user 2026-11-21): a 16-elmo gap between the rows (6 across touching, 3 rows at 64): 18 winds -- a dying wind's blast
    -- (windboom r 90, 89 dmg) reaches fewer neighbours, so a block does not chain away (blueprints/general/nc_wind_block_rowgap16.lua)
    SPEC.wind_rg = grid("wind", { 40, 88, 136, 184, 232, 280 }, { -64, 0, 64 })
    SPEC.fusion = grid("fusion", { 40, 120, 200, 280 }, { -40, 40 })
    SPEC.afus = grid("afus",   { 64, 160, 256 }, { -48, 48 })
    -- two T2 air labs side by side (user 2026-10-31: 2 x 144 fit the 320 cell; one used to sit alone at dc 168).  dc 72 / 232 span 0..144 and
    -- 160..304: both are 8 mod 16 like every 144-wide footprint
    SPEC.lab  = { { role = "lab_t2_air", dc = 72, da = 8 }, { role = "lab_t2_air", dc = 232, da = 8 } }
    SPEC.lab1 = { SPEC.lab[1] }      -- NC_LAB_ONE_FIRST (user 2026-11-21): a lab block that holds one T2 air lab (the second only when it is wanted)
    SPEC.airlab = { { role = "lab_t1_air", dc = 160, da = 0 } }     -- a T1 air lab (144 x 96) when the line's is lost (nano_cols/recovery.lua)
    -- a NURSERY (user 2026-11-04): 6x4 nanos on the wind grid, built to be flown to the metal sink (sink_lift.lua) and rebuilt; an empty one the sink no
    -- longer needs becomes a mex block (nano_cols/recovery.lua)
    SPEC.nursery = grid("nano", { 40, 88, 136, 184, 232, 280 }, { -72, -24, 24, 72 })
    -- an ENERGY STORAGE block (2026-11-27, user: "Add a few energy storages into the nano cols.  Just like one block where it can build storages.  With
    -- pure wind eco you don't get any wiggle room"): 3 x 2 corestor (64 x 64 each), 6 x 6000 E (LT NC_ESTOR)
    SPEC.estor = grid("storage", { 64, 160, 256 }, { -48, 48 })
end
M.SPEC = SPEC

-- ── NC_SLOTS (2026-12-15, user: "Can you do the changes to the nano col where it is slot based like the lines.  I want to spread out the fusions
-- so they can't chain as much like the winds in the past and hopefully make the nano cols more reactive") ──────────────────────────────────
-- A slot block is 5 x 3 cells of 64 (the mex grid).  Each cell holds what the economy needs when the block is built: a mex or a wind (a wind
-- sits in its cell with 16-elmo gaps all round: 4 neighbours at 64, none closer).  At T2 a mex cell becomes a moho; a block that energy is short
-- for gets its fusions (the other cells kept as they are: no moho upkeep in an energy block); a metal block turns every cell into a moho.
-- fusionexplosion: radius 120, 2650 at the centre falling to 0 at the edge (edge effectiveness 0); a fusion is 80 across with 4300 hp.
--   "row3" (default; user 2026-12-15: "Some chaining is fine just try to minimize it ... not 10 dying if 2 die"): 3 fusions in one row, 96
--          apart (centres 72 / 168 / 264 across, da -8: rows 0-1 under them, row 2 kept).  A fusion has at most 2 neighbours in reach (~1400
--          each: 2 dying do 2800 < 4300), the next block's row is 192 away: at worst one block's 3 go.  2550 E a block.
--   "spread2": 2 fusions on 2 x 2 cell groups >= 143 apart in the block and across rows (~700 a neighbour: none can chain).  1700 E a block.
-- (The old 4 x 2 fusion block at 80 pitch: ~1770 a neighbour and 3-5 neighbours each -- it chained.)  One end fusion stands 80-96 from a nano
-- column: its death kills nanos there.
M.SLOT_N = 15
function M.SlotCellOf(ci, ri) return ri * 5 + ci + 1 end
-- the fusions of an energy block: { under = { cells }, at = { [cell] = { dc, da } } } (a fusion's marker cell -> its centre)
function M.FusionPlan(j, r, mode)
    local under, at = {}, {}
    if mode == "spread2" then
        local even = ((j + r) % 2) == 0
        for _, g in ipairs(even and { { 1, 1 }, { 3, 0 } } or { { 2, 1 }, { 0, 0 } }) do
            local c0, r0 = g[1], g[2]
            for _, k in ipairs({ M.SlotCellOf(c0, r0), M.SlotCellOf(c0 + 1, r0), M.SlotCellOf(c0, r0 + 1), M.SlotCellOf(c0 + 1, r0 + 1) }) do
                under[#under + 1] = k
            end
            at[M.SlotCellOf(c0, r0)] = { 64 * c0 + 72, 64 * (r0 - 1) + 40 }
        end
    else
        for ri = 0, 1 do for ci = 0, 4 do under[#under + 1] = M.SlotCellOf(ci, ri) end end
        for _, ci in ipairs({ 0, 2, 4 }) do at[M.SlotCellOf(ci, 0)] = { ({ [0] = 72, [2] = 168, [4] = 264 })[ci], -8 } end
    end
    return { under = under, at = at }
end
-- the items of a slot block from its cells: cells[k] = "mex" | "wind" | "moho" | "fusion" (the 2x2 group's first cell; its other three are
-- "under") | "under" | nil (empty).  Positions keep the 16-elmo build grid: a 64 footprint on a multiple of 16, 48 / 80 on 8 mod 16.
function M.SlotSpec(j, r, cells, mode)
    local out = {}
    for ri = 0, 2 do
        for ci = 0, 4 do
            local k = M.SlotCellOf(ci, ri)
            local role = cells[k]
            local dc, da = 32 + 64 * ci, 64 * (ri - 1)
            if role == "mex" or role == "moho" then
                out[#out + 1] = { role = role, dc = dc, da = da, cell = k }
            elseif role == "wind" then
                out[#out + 1] = { role = "wind", dc = dc + 8, da = da + 8, cell = k }
            elseif role == "fusion" then
                local p = M.FusionPlan(j, r, mode).at[k]        -- (centres on 8 mod 16)
                if p then out[#out + 1] = { role = "fusion", dc = p[1], da = p[2], cell = k } end
            end
        end
    end
    return out
end

M.UNITS ={ mex = 15, moho = 15, wind = 24, fusion = 8, afus = 6, lab = 2, lab1 = 1, airlab = 1, nursery = 24, estor = 6 }

-- o = { ox, oz (world point of a = 0, c = 0), ux, uz (unit vector of +a), vx, vz (unit vector of +c), nc, mapX, mapZ, margin }
function M.New(o)
    local L = { ox = o.ox, oz = o.oz, ux = o.ux, uz = o.uz, vx = o.vx, vz = o.vz, nc = o.nc, nb = o.nc + 1,
                mapX = o.mapX, mapZ = o.mapZ, margin = o.margin or 96 }
    L.width = L.nb * M.BW + L.nc * M.NW
    L.windKind = o.windRowGap and "wind_rg" or "wind"        -- NC_WIND_ROWGAP: the wind block's spec for this block
    L.windN = #SPEC[L.windKind]
    L.fusionMode = o.fusionMode                              -- NC_SLOT_FUSIONS: "row3" (nil) | "spread2"
    function L.World(a, c) return L.ox + L.ux * a + L.vx * c, L.oz + L.uz * a + L.vz * c end
    function L.BC0(j) return j * M.PITCH end                  -- building column j (0 .. nb-1): near edge
    function L.NC0(i) return i * M.PITCH + M.BW end           -- nano column i (0 .. nc-1): near edge
    function L.RowA(r) return M.ROW_H * r end                 -- block row centre
    function L.NanoA(q) return M.NANO_H * q - 72 end          -- nano row centre
    function L.RowOfNano(q) return math.floor(q / 4) end
    -- a world rectangle given in local terms is inside the map (with the margin)
    function L.InMap(a0, a1, c0, c1)
        for _, a in ipairs({ a0, a1 }) do
            for _, c in ipairs({ c0, c1 }) do
                local x, z = L.World(a, c)
                if x < L.margin or z < L.margin or x > L.mapX - L.margin or z > L.mapZ - L.margin then return false end
            end
        end
        return true
    end
    function L.RowFits(r) local a = L.RowA(r); return L.InMap(a - 96, a + 96, 0, L.width) end
    -- the items of a block (world positions), kind = mex | moho | wind | fusion | afus | lab, or (NC_SLOTS) slots | slotsF | slotsM with the
    -- block's `cells` (M.SlotSpec: each cell's role now)
    function L.BlockItems(kind, j, r, cells)
        local out, c0, a0 = {}, L.BC0(j), L.RowA(r)
        if kind == "slots" or kind == "slotsF" or kind == "slotsM" then
            for _, s in ipairs(M.SlotSpec(j, r, cells or {}, L.fusionMode)) do
                local x, z = L.World(a0 + s.da, c0 + s.dc)
                out[#out + 1] = { role = s.role, x = x, z = z, a = a0 + s.da, c = c0 + s.dc, cell = s.cell }
            end
            return out
        end
        for _, s in ipairs(SPEC[kind == "wind" and L.windKind or kind] or {}) do
            local x, z = L.World(a0 + s.da, c0 + s.dc)
            out[#out + 1] = { role = s.role, x = x, z = z, a = a0 + s.da, c = c0 + s.dc }
        end
        return out
    end
    function L.BlockCenter(j, r) return L.World(L.RowA(r), L.BC0(j) + M.BW / 2) end
    -- the 3 nanos of nano row q in nano column i
    function L.NanoItems(i, q)
        local out, c0, a = {}, L.NC0(i), L.NanoA(q)
        for k = 0, 2 do
            local x, z = L.World(a, c0 + 24 + 48 * k)
            out[#out + 1] = { role = "nano", x = x, z = z, a = a, c = c0 + 24 + 48 * k }
        end
        return out
    end
    -- which blocks a nano at local (a, c) reaches at all (any item centre of the block within reach): list of { j, r }
    function L.BlocksInReach(a, c, reach)
        local out = {}
        for j = 0, L.nb - 1 do
            local c0, c1 = L.BC0(j) + 32, L.BC0(j) + 288
            local dc = (c < c0) and (c0 - c) or ((c > c1) and (c - c1) or 0)
            if dc <= reach then
                local r0 = L.RowOfNano(math.floor((a + 72) / M.NANO_H))
                for r = r0 - 3, r0 + 3 do
                    local a0, a1 = L.RowA(r) - 72, L.RowA(r) + 72
                    local da = (a < a0) and (a0 - a) or ((a > a1) and (a - a1) or 0)
                    if da * da + dc * dc <= reach * reach then out[#out + 1] = { j = j, r = r } end
                end
            end
        end
        return out
    end
    -- local coordinates of a world point (inverse of World; the axes are +-1 / 0)
    function L.Local(x, z)
        local dx, dz = x - L.ox, z - L.oz
        return dx * L.ux + dz * L.uz, dx * L.vx + dz * L.vz
    end
    -- the column a local c falls in: "B", j  /  "N", i  /  nil (outside)
    function L.ColumnAt(c)
        if c < 0 or c > L.width then return nil end
        local k = math.floor(c / M.PITCH)
        local rem = c - k * M.PITCH
        if rem < M.BW then return "B", k end
        return "N", k
    end
    return L
end

return M
