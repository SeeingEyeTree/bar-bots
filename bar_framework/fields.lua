-- bar_framework/fields.lua -- the SPINE + FIELDS opening (user 2026-12-20, blueprint blueprints/general/spine_fields_v1.lua; macro_runtime FIELDS).
--
-- The user's drawing: a spine of 2 rows x 4 blocks (a corvp + 4 nanos at +-72, 384 apart) in the middle, four fields of 64-squares on its
-- flanks.  "I am not sure this is a good layout but I want to try it.  Trying to expand as fast as possible in t1."  No starter line, no lanes.
--
-- FRAME: the blueprint's own (b = blueprint offsets, z down in the editor).  Blueprint +x points at the enemy (the spine's axis: every lab door
-- faces it), so the fields lie on the flanks (b-z / b+z).  L.rot is the blueprint's rotation and L.anchor its origin, so line_crew's LC.World
-- and the placer's RotateOffset agree with every position here.
--
-- What is where:
--   * the spine: slot_spine GRID with a fixed lattice (env.GridLayout): origin / axis / pitch 384 / the cells in the drawn order.  Lab #1
--     (the user's build #2) is the commander's, built from F.StarterBlueprint; slot_spine takes it into block 1's lab slot when block 1 opens.
--   * the fields: four line_crew lanes (L.lanes[1..4] = fields A..D) whose slots are the squares in the drawn order (lane.ordered) and whose stops
--     stand on the NEXT column of the run (a con walks on ground it has not built yet).  A square is a mex or a wind (LC.WantWind) or a nano:
--     crew.slotKind = F.SlotKind, the user's rule "place one if slot N+1 would only be in range of 1 nano ... keep slots you are building in
--     range of at least 2 nanos" (COVER_MIN; standing nanos, nano frames and ordered nano squares within NANO_R count).
--   * builders: the commander takes field A (lane 1); con #1 goes to the spine (block 1's nanos); cons #2.. take the free fields B, C, D.
--
-- Log rows: [FLD] (layout, status every 30 s, releases); [FLDX] one row per nano square (off by default, log.lua).

local F = {}

F.CFG = {
    BLUEPRINT  = "spine_fields_v1",      -- blueprints/general/<name>.lua: corvp = spine blocks, cornanotc = block nanos, cormex = field squares
    CMDR_AT    = { x = -224, z = 336 },  -- where the commander stands in the blueprint (the strip between block 1's nanos and field A)
    STARTER    = { "mex", "mex", "wind", "wind", "lab", "wind", "wind", "wind" },   -- the commander's opening (squares of field A nearest it)
    LAB1       = 1,                      -- which corvp of the blueprint is lab #1 (file order)
    LAB1_NAME  = "corlab",               -- (user 2026-12-20: "The first lab should be a bot lab they are cheaper and the cons are cheeper") lab #1's unit
    CONS_PER_FIELD = 3,                  -- builders a field may have (field A counts the commander): a field grows at its frame droppers' rate
    MIN_FREE   = 8,                      -- a field takes one more con only with at least this many free squares per builder it has
    SPINE_FIRST_NANOS = nil,             -- n: once n nanos stand, con #1 leaves block 1 for the nearest field (study how_to_build_the_opening: block 1's 4
                                         -- nanos back to back by one con -- 3200 E each -- stalled the cons on energy 41% at 1:30-2:00, eco_sim); nil = it stays
    SPINE_AGAIN = nil,                   -- m/s: ... and the spine gets one of lab #1's cons again from this income (nil = not before lab #1's hand-over)
    SPINE_CONS = 1,                      -- lab #1's cons the spine gets first (block 1's nanos), then whenever fewer of them are alive
    NANO_UM    = 0.9,                    -- the nano rule waits while metal is stalled (utilisation over this, bank under NANO_BANK): every field
    NANO_BANK  = 0.2,                    -- starting with 2 nanos (460 m each field) stalled the opening at 21 m/s for 2 min (eco_sim 2026-12-20)
    SPINE_GROW = 6,                      -- rows the spine may add past the drawing's 4, toward the enemy (slot_spine fixed lattice `grow`)
    GROW_BLOCKS = 2,                     -- each field may grow this many more blocks of rows outward (away from the spine) when it nears done
    GROW_AT    = 6,                      -- ... the next block opens when the field has fewer free squares than this per builder
    RUNS       = "drawn",                -- "drawn": the squares in the file's order; "serpentine": the same columns, each run the other way from the last;
                                         -- "near" (2026-12-20, study how_to_build_the_opening): each field starts at its edge column nearest lab #1 and
                                         -- sweeps away from it, each column from the spine outward (the first squares are in reach of block 1's nanos;
                                         -- the stop stays on the unbuilt side, the next column -- a filled column is a wall)
    FRAME_HELP = 0,                      -- n: every field frame going up gets the n nearest standing nanos in reach (the spine's too, parked ones included)
                                         -- at the nano broker's HANDOFF priority (above the spine's lab guard / parking) -- every nano builds the eco around
                                         -- it (study how_to_build_the_opening: block 1's nanos had no eco built in their reach); 0 = off
    GUARD      = nil,                    -- k: a field con guards (helps) the nearest frame-dropper of its field with fewer than k helpers, else drops its own
                                         -- frames (line_crew LC.ORDERED_GUARD; nil = every con drops its own: one builder per frame, 19 s a mex)
    GUARD_STALL = nil,                   -- true: GUARD only while metal is stalled (eco_sim: GUARD always cut 8-12 min income, when frames dropped are the limit)
    PICK       = "fewest",               -- a new con's field: "fewest" builders first; "near": the field whose next square is nearest the con (BP is local)
    NANO_HELP  = false,                  -- true: a square becomes a nano only with a standing nano (or the commander) in reach of it -- no nano built by a
                                         -- lone con (62 s against 14 s with the commander; study how_to_build_the_opening)
    COVER_MIN  = 2,                      -- a square is a nano when the next square has fewer nanos in reach than this
    NANO_R     = 400,                    -- nano build reach counted from its centre (cornanotc buildDistance)
    MARGIN     = 96,                     -- squares closer than this to the map edge are dead
    ORDER_WINDOW = 4,                    -- a builder builds at most this many squares ahead of the first free one (drawn order)
    RELEASE_ON_DEMAND = false,           -- n: lab #1 goes to the army on a DEMAND_GRUNTS shortfall once n cons are in the fields (false = never)
    RELEASE_AT = nil,                    -- frame: hand lab #1 over by then whatever (nil = when every field has its con)
    BORROW     = false,                  -- (2026-12-20, user: "spend on t1 eco for longer"; eco_sim: 84 cons 60-73% idle at 10-14 min, 32 allowed in
                                         -- the fields) true: a field with room borrows a FREE spine con (con_broker pool "spine-ground"), one per
                                         -- second; it goes back to the spine when no field has room
    BORROW_KEEP = 1,                     -- ... leaving at least this many idle cons with the spine (PoolCount idle)
    LOG_EVERY  = 900,                    -- [FLD] status row
    -- LAYOUT "stack" (2026-12-20, STACK, question #49; user: "use the nano cols from the start and use it for everything"): no fields -- the
    -- nano-column block (line_transition NANO_COLS with NC_PLACE "center") is the whole base from the first second.  This module then only lays
    -- the block's frame (T.L.ncFrame: the commander's start on the middle nano column, +a toward the enemy), the commander's starter in one cell
    -- (lab #1 + mex / wind round it, the cell pre-claimed for the fronts), and hands every con to the con broker (the block's jobs).
    LAYOUT     = "fields",
    STACK_NC   = 5,                      -- nano columns of the block (building columns = this + 1)
    STACK_STARTER = { { "mex", 288, -64 }, { "mex", 288, 0 }, { "wind", 280, 72 }, { "wind", 40, 72 }, { "lab", 160, 0 },
                      { "wind", 40, 24 }, { "wind", 40, -24 }, { "wind", 40, -72 } },   -- (kind, dc, da) inside lab #1's cell (320 x 192)
    STACK_MAX_CONS = 40,                 -- lab #1 makes a con only while every T1 ground con of the broker is busy, up to this many
    -- STACK_OPENING (2026-12-20, user: "in the first ~4 minutes you can get a decent idea of what the best build and paths are.  It is not really eco
    -- first it is at the same time.  You have cons always adding on eco and a con adding on nanos as the eco grows"): a fixed opening on the block's
    -- first cells, played by the line's crew (line_crew): the commander on the cells beside lab #1 (CMDR cells), con #1 the nano-lane con (its
    -- NANO cell + the middle nano column's spots, one nano per SLOTS_PER_NANO finished slots), the other cons on the CONS cells (shared, guarding
    -- the leader).  At UNTIL (frame) or when its cells are full every builder goes to the block's jobs and the cells become the block's.
    --   { UNTIL = 7200, SLOTS_PER_NANO = 8, CMDR = { {0, -1}, {0, 1} }, NANO = { {1, 0} }, CONS = { {1, -1}, {1, 1} } }   ({dj, r}: dj from lab #1's column)
    STACK_OPENING = false,
    STACK_STARTER_BP = nil,              -- (2026-12-20, user: "just take the first few buildings from the CORE bots ... It is more important that the commander
                                         -- does not walk than anything else"): the commander's starter = this blueprint (blueprints/general/<name>.lua, the
                                         -- CORE line starter "line_com": laid round the commander's spawn, its nano left out) instead of lab #1's cell; the
                                         -- block is then centred on the commander (middle nano column) and the starter just stands in it
    STACK_HELP_R = nil,
    STACK_CMDR_RING = nil,               -- { R, N }: the commander's opening lane also stops on N points R from its spawn (hops of ~R, never long walks)
    STACK_CMDR_STATIC = false,           -- after the opening the commander stays a static helper (frames in its reach) instead of taking the block's jobs
    STACK_CMDR_HELP_R = nil,             -- once its lane has nothing in reach the commander guards the nearest building con within this (no walk); nil = off                  -- the commander helps con #1 with a nano only when that nano is this close to it (no walk); nil = any distance
    STACK_BOOST_R = 0,                   -- the commander guards the builder of a nano row going up within this far (macro TS.StackBoost); 0 = off
    STACK_CMDR_AT_LAB = false,           -- the commander starts on lab #1's cell centre (every starter item in reach, no walk) instead of the middle nano column
    STACK_MIN_CONS = nil,                -- ... and below this many always (the macro's bank / timer con rule paces them; eco_sim: 4 cons at 4:00 against NEEDS' 11)
}

local LOG = VFS.Include("LuaUI/Widgets/bar_framework/log.lua")

local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

local function RotateOffset(x, z, r)    -- blueprint_placer's convention (line_crew's Rotate is the same)
    if     r == 1 then return -z,  x
    elseif r == 2 then return -x, -z
    elseif r == 3 then return  z, -x
    end
    return x, z
end

local function FacingFor(dx, dz)
    if dz > 0 then return 0 elseif dz < 0 then return 2 elseif dx > 0 then return 1 end
    return 3
end

local function Snap16(v) return math.floor(v / 16 + 0.5) * 16 end

local S = { bp = nil }     -- the blueprint and everything derived from it (one per widget: VFS.Include gives each its own copy)

-- ── The blueprint ────────────────────────────────────────────────────────────

local function LoadBlueprint()
    if S.bp then return S.bp end
    local name = F.CFG.BLUEPRINT
    local ok, bp = pcall(VFS.Include, name:find("/") and ("LuaUI/Widgets/blueprints/" .. name .. ".lua") or ("LuaUI/Widgets/blueprints/general/" .. name .. ".lua"))
    if not ok or not bp or not bp.layout then
        Spring.Echo("[FLD] ERROR loading blueprint " .. tostring(name) .. ": " .. tostring(bp))
        return nil
    end
    local labs, squares, nanos = {}, {}, {}
    for i, it in ipairs(bp.layout) do
        if it.n == "corvp" then labs[#labs + 1] = { x = it.x, z = it.z, idx = i }
        elseif it.n == "cormex" then squares[#squares + 1] = { x = it.x, z = it.z, idx = i }
        elseif it.n == "cornanotc" then nanos[#nanos + 1] = { x = it.x, z = it.z, idx = i } end
    end
    -- the back / front split of the fields: the widest gap between square columns (the drawing's 128 road)
    local xs, seen = {}, {}
    for _, sq in ipairs(squares) do if not seen[sq.x] then seen[sq.x] = true; xs[#xs + 1] = sq.x end end
    table.sort(xs)
    local gapX, gapBest = 0, nil
    for i = 2, #xs do
        local g = xs[i] - xs[i - 1]
        if not gapBest or g > gapBest then gapBest, gapX = g, (xs[i] + xs[i - 1]) / 2 end
    end
    S.bp = { labs = labs, squares = squares, nanos = nanos, midX = gapX }
    return S.bp
end

-- The fields: squares split by the sign of b-z (flank) and b-x (back / front half), in file order.  A = +z back (the commander's, next to
-- lab #1), B = +z front, C = -z back, D = -z front.
local FIELD_NAMES = { "A", "B", "C", "D" }
local function FieldOf(sq, midX)
    local front = sq.x > midX
    if sq.z > 0 then return front and 2 or 1 end
    return front and 4 or 3
end

-- The commander's opening, in blueprint coordinates: lab #1 (door to b+x = the enemy) and the field-A squares nearest CMDR_AT.
function F.StarterBlueprint()
    if F.CFG.LAYOUT == "stack" then return F.StackStarter() end
    local B = LoadBlueprint()
    if not B then return nil end
    local lab = B.labs[F.CFG.LAB1] or B.labs[1]
    local C = F.CFG.CMDR_AT
    -- field A's squares (the lab's own flank), nearest the commander first
    local cand = {}
    for _, sq in ipairs(B.squares) do
        if FieldOf(sq, B.midX) == 1 then cand[#cand + 1] = { sq = sq, d = (sq.x - C.x) ^ 2 + (sq.z - C.z) ^ 2 } end
    end
    table.sort(cand, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.sq.idx < b.sq.idx end)
    local out, k = {}, 0
    for _, kind in ipairs(F.CFG.STARTER) do
        if kind == "lab" then
            out[#out + 1] = { n = F.CFG.LAB1_NAME or "corvp", x = lab.x, z = lab.z, f = 1 }   -- f = 1: east in the blueprint = toward the enemy
        else
            k = k + 1
            local c = cand[k]
            if c then out[#out + 1] = { n = (kind == "wind") and "corwin" or "cormex", x = c.sq.x, z = c.sq.z, f = 0 } end
        end
    end
    S.starter = out
    return { layout = out }
end

-- ── The layout (line_crew's L) ───────────────────────────────────────────────

-- The enemy's start, snapped to the 4 directions from the commander: the mirror point of the map (Full Metal Plate's start boxes face across it).
local function Axis(comX, comZ, mapX, mapZ, foeX, foeZ)
    local ex, ez = (foeX or (mapX - comX)) - comX, (foeZ or (mapZ - comZ)) - comZ
    if math.abs(ex) >= math.abs(ez) then return (ex >= 0) and 1 or -1, 0 end
    return 0, (ez >= 0) and 1 or -1
end

local function RotFor(dx, dz)
    for r = 0, 3 do
        local rx, rz = RotateOffset(1, 0, r)
        if rx == dx and rz == dz then return r end
    end
    return 0
end

-- LC = line_crew (for LC.ItemBox / CON_LANES / LANE_CONS); BP = the placer (SnapToBuildGrid).  foeX / foeZ optional.
function F.Layout(LC, comX, comZ, mapX, mapZ, foeX, foeZ)
    if F.CFG.LAYOUT == "stack" then return F.StackLayout(LC, comX, comZ, mapX, mapZ, foeX, foeZ) end
    local B = LoadBlueprint()
    if not B then return nil end
    local K = F.CFG
    local dx, dz = Axis(comX, comZ, mapX, mapZ, foeX, foeZ)
    local rot = RotFor(dx, dz)
    local cx, cz = RotateOffset(K.CMDR_AT.x, K.CMDR_AT.z, rot)
    local ox, oz = Snap16(comX - cx), Snap16(comZ - cz)
    local function W(bx, bz) local x, z = RotateOffset(bx, bz, rot); return ox + x, oz + z end
    -- map edge: shift the whole layout inward so no block and at most 5% of the squares fall off (the commander walks)
    local m = K.MARGIN
    local x0, x1, z0, z1 = 1e9, -1e9, 1e9, -1e9
    for _, l in ipairs(B.labs) do
        local x, z = W(l.x, l.z)
        x0, x1, z0, z1 = math.min(x0, x - 200), math.max(x1, x + 200), math.min(z0, z - 200), math.max(z1, z + 200)
    end
    local sx0, sx1, sz0, sz1 = x0, x1, z0, z1
    for _, sq in ipairs(B.squares) do
        local x, z = W(sq.x, sq.z)
        sx0, sx1, sz0, sz1 = math.min(sx0, x - 32), math.max(sx1, x + 32), math.min(sz0, z - 32), math.max(sz1, z + 32)
    end
    local shx, shz = 0, 0
    if sx0 < m then shx = m - sx0 elseif sx1 > mapX - m then shx = (mapX - m) - sx1 end
    if sz0 < m then shz = m - sz0 elseif sz1 > mapZ - m then shz = (mapZ - m) - sz1 end
    if shx ~= 0 or shz ~= 0 then
        ox, oz = Snap16(ox + shx), Snap16(oz + shz)
        Spring.Echo(string.format("[FLD] layout shifted by (%d, %d) to keep it on the map", shx, shz))
    end
    local L = { rot = rot, mapX = mapX, mapZ = mapZ, anchorX = ox, anchorZ = oz, slots = {}, nanos = {}, lanes = {}, fields = true,
                axis = { dx = dx, dz = dz } }
    S.L, S.rot, S.ox, S.oz, S.dx, S.dz = L, rot, ox, oz, dx, dz
    -- starter boxes (items the commander builds) are never offered to a field builder
    local boxes = {}
    for _, it in ipairs(S.starter or {}) do boxes[#boxes + 1] = LC.ItemBox(it) end
    local function Hits(a, b) return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1 end
    local midX = B.midX
    for id = 1, 4 do
        L.lanes[id] = { id = id, name = "field" .. FIELD_NAMES[id], slots = {}, stops = {}, done = false, dir = 1, ordered = true, field = true }
    end
    local dead, starter = 0, 0
    for _, sq in ipairs(B.squares) do
        local lane = L.lanes[FieldOf(sq, midX)]
        local wx, wz = W(sq.x, sq.z)
        local s = { kind = "slot", lane = lane, bx = sq.x, bz = sq.z, wx = wx, wz = wz, k = #lane.slots + 1, row = 1, state = "free", retries = 0 }
        if wx < m or wz < m or wx > mapX - m or wz > mapZ - m then s.state = "dead"; dead = dead + 1 end
        local box = { x0 = sq.x - 32, x1 = sq.x + 32, z0 = sq.z - 32, z1 = sq.z + 32 }
        for _, b in ipairs(boxes) do if Hits(box, b) then s.state = "starter"; starter = starter + 1 end end
        lane.slots[#lane.slots + 1] = s
        L.slots[#L.slots + 1] = s
    end
    if K.RUNS == "near" then
        local lab = B.labs[K.LAB1] or B.labs[1]
        for _, lane in ipairs(L.lanes) do
            local cols, xs = {}, {}
            for _, s in ipairs(lane.slots) do
                if not cols[s.bx] then cols[s.bx] = {}; xs[#xs + 1] = s.bx end
                local c = cols[s.bx]
                c[#c + 1] = s
            end
            table.sort(xs)
            local sweep = 1
            if #xs > 0 and math.abs(xs[#xs] - lab.x) < math.abs(xs[1] - lab.x) then
                sweep = -1
                local rev = {}
                for i = #xs, 1, -1 do rev[#rev + 1] = xs[i] end
                xs = rev
            end
            local out = {}
            for _, bx in ipairs(xs) do
                local c = cols[bx]
                table.sort(c, function(a, b) return math.abs(a.bz) < math.abs(b.bz) end)     -- from the spine outward
                for _, s in ipairs(c) do out[#out + 1] = s; s.k = #out end
            end
            lane.slots, lane.sweep = out, sweep
        end
    end
    -- GROW_BLOCKS: each field's columns continue outward (away from the spine, the field's own flank) in blocks of as many rows as the field
    -- has; their squares wait ("later") until the field nears done (F.Grow), each column run the other way from the one before it
    for _, lane in ipairs(L.lanes) do
        local rowsZ, colsX = {}, {}
        for _, s in ipairs(lane.slots) do rowsZ[s.bz] = true; colsX[s.bx] = colsX[s.bx] or s.k end
        local zs, xs = {}, {}
        for z in pairs(rowsZ) do zs[#zs + 1] = z end
        for x, k in pairs(colsX) do xs[#xs + 1] = { x = x, k = k } end
        table.sort(zs)
        table.sort(xs, function(a, b) return a.k < b.k end)       -- the columns in the order the field takes them
        local out = (zs[1] or 0) > 0 and 1 or -1                  -- the field's flank: away from the spine (b+z or b-z)
        local nRows = #zs
        local edge = out > 0 and zs[#zs] or zs[1]
        lane.growBlocks = {}
        for gb = 1, (K.GROW_BLOCKS or 0) do
            local blk = {}
            local down = true
            for _, c in ipairs(xs) do
                local col = {}
                for r = 1, nRows do col[#col + 1] = edge + out * 64 * ((gb - 1) * nRows + r) end
                if not down then local rev = {}; for i = #col, 1, -1 do rev[#rev + 1] = col[i] end; col = rev end
                down = not down
                for _, bz in ipairs(col) do
                    local wx, wz = W(c.x, bz)
                    local s = { kind = "slot", lane = lane, bx = c.x, bz = bz, wx = wx, wz = wz, k = 0, row = 1, state = "later", retries = 0, grow = gb }
                    if wx < m or wz < m or wx > mapX - m or wz > mapZ - m then s.offMap = true end
                    blk[#blk + 1] = s
                end
            end
            lane.growBlocks[gb] = blk
        end
    end
    -- RUNS = "serpentine": keep the columns in the order they come, but each column runs the other way from the one before (no walk back)
    if K.RUNS == "serpentine" then
        for _, lane in ipairs(L.lanes) do
            local cols, order = {}, {}
            for _, s in ipairs(lane.slots) do
                if not cols[s.bx] then cols[s.bx] = {}; order[#order + 1] = s.bx end
                local c = cols[s.bx]
                c[#c + 1] = s
            end
            local out, down = {}, nil
            for ci, bx in ipairs(order) do
                local c = cols[bx]
                if ci == 1 then down = #c < 2 or c[2].bz > c[1].bz end       -- the first column keeps its drawn way
                table.sort(c, function(a, b) if down then return a.bz < b.bz end return a.bz > b.bz end)
                for _, s in ipairs(c) do out[#out + 1] = s; s.k = #out end
                down = not down
            end
            lane.slots = out
        end
    end
    for _, lane in ipairs(L.lanes) do           -- the grow blocks go at the end of the field's order
        for _, blk in ipairs(lane.growBlocks or {}) do
            for _, s in ipairs(blk) do lane.slots[#lane.slots + 1] = s; s.k = #lane.slots; L.slots[#L.slots + 1] = s end
        end
    end
    for id in ipairs(L.lanes) do LC.LANE_CONS[id] = K.CONS_PER_FIELD or 1 end
    LC.ORDERED_GUARD, LC.ORDERED_GUARD_STALL = K.GUARD, K.GUARD_STALL
    LC.ORDER_WINDOW = math.max(LC.ORDER_WINDOW or 4, 2 * (K.CONS_PER_FIELD or 1) + 2)     -- (each builder and its queued next)
    -- stops: a square's builder stands on the next column of the field (b+x of it: the field's columns run toward the enemy), between it and
    -- the square after it in the run; one stop per two squares of a column run
    for _, lane in ipairs(L.lanes) do
        local sl = lane.slots
        local i = 1
        while i <= #sl do
            local a, b = sl[i], sl[i + 1]
            local pair = b and b.bx == a.bx and math.abs(b.bz - a.bz) == 64
            local bz = pair and (a.bz + b.bz) / 2 or a.bz
            local side = 64 * (lane.sweep or 1)          -- (RUNS "near": the next column in the sweep, still empty)
            local wx, wz = W(a.bx + side, bz)
            local st = { idx = #lane.stops + 1, wx = wx, wz = wz, bx = a.bx + side, bz = bz }
            lane.stops[#lane.stops + 1] = st
            a.stop = st.idx
            if pair then b.stop = st.idx; i = i + 2 else i = i + 1 end
        end
    end
    LC.CON_LANES = { 2, 3, 4 }          -- the commander has field A (lane 1); cons take B, C, D in that order
    -- the lattice: corvp centres -> (i along the axis, j across); the cells in the file's order
    local u0, vMin, vMax = 1e9, 1e9, -1e9
    for _, l in ipairs(B.labs) do u0, vMin, vMax = math.min(u0, l.x), math.min(vMin, l.z), math.max(vMax, l.z) end
    local v0 = (vMin + vMax) / 2
    local pitch = (vMax > vMin) and (vMax - vMin) or 384
    local cells = {}
    for _, l in ipairs(B.labs) do
        local i = math.floor((l.x - u0) / pitch + 0.5)
        local j = (l.z > v0) and 1 or 0
        cells[#cells + 1] = { i = i, j = j }
    end
    local gox, goz = W(u0, v0)
    local px, pz = RotateOffset(0, 1, rot)
    S.grid = { ox = gox, oz = goz, dx = dx, dz = dz, px = px, pz = pz, pitch = pitch, cells = cells,
               lanes = false,         -- the gaps between the blocks are the drawing's roads: no T2 lane / crossing slots (a later pass)
               grow = K.SPINE_GROW }  -- past the drawn cells: more rows toward the enemy (both columns), up to this many
    -- the footprint in the b-frame (line_transition's LINE_BOX)
    local bx0, bx1, bz0, bz1 = 1e9, -1e9, 1e9, -1e9
    for _, sq in ipairs(B.squares) do bx0, bx1, bz0, bz1 = math.min(bx0, sq.x - 32), math.max(bx1, sq.x + 32), math.min(bz0, sq.z - 32), math.max(bz1, sq.z + 32) end
    for _, l in ipairs(B.labs) do bx0, bx1, bz0, bz1 = math.min(bx0, l.x - 96), math.max(bx1, l.x + 96), math.min(bz0, l.z - 96), math.max(bz1, l.z + 96) end
    S.box = { x0 = bx0 - 48, x1 = bx1 + 48, z0 = bz0 - 48, z1 = bz1 + 48 }
    local per = {}
    for id, lane in ipairs(L.lanes) do per[#per + 1] = FIELD_NAMES[id] .. " " .. #lane.slots end
    local cs = {}
    for _, c in ipairs(cells) do cs[#cs + 1] = c.i .. ":" .. c.j end
    Spring.Echo(string.format("[FLD] layout: origin (%d, %d) axis (%d, %d) rot %d, commander at (%d, %d); squares %s (dead %d, starter %d); lattice origin (%d, %d) pitch %d cells %s",
        ox, oz, dx, dz, rot, comX, comZ, table.concat(per, " / "), dead, starter, gox, goz, pitch, table.concat(cs, ",")))
    return L
end

-- ── LAYOUT "stack" ───────────────────────────────────────────────────────────

-- nano_cols/layout.lua geometry (pure): building column 320, nano column 144, pitch 464
local NC_BW, NC_NW, NC_PITCH = 320, 144, 464
local function StackGeo()
    local n = F.CFG.STACK_NC or 5
    local iMid = math.floor(n / 2)
    local jLab = iMid                                   -- lab #1's building column: left of the middle nano column
    local cMid = iMid * NC_PITCH + NC_BW + NC_NW / 2    -- the middle nano column's centre (the commander starts there)
    return n, jLab, cMid
end
-- the starter in block coordinates (a, c) -- the placer's blueprint x = a, z = c, at the block's origin
function F.StackStarter()
    local sbp = F.CFG.STACK_STARTER_BP
    if sbp then
        local ok, bp = pcall(VFS.Include, "LuaUI/Widgets/blueprints/general/" .. sbp .. ".lua")
        local out = {}
        for _, it in ipairs((ok and bp and bp.layout) or {}) do
            if it.n ~= "cornanotc" then out[#out + 1] = { n = it.n, x = it.x, z = it.z, f = it.f or 0, lineX = it.x, lineZ = it.z, lineF = it.f or 0 } end
        end
        S.starter = out
        S.starterTbl = { layout = out }
        return S.starterTbl
    end
    local _, jLab = StackGeo()
    local c0 = jLab * NC_PITCH
    local out = {}
    for _, it in ipairs(F.CFG.STACK_STARTER) do
        local kind, dc, da = it[1], it[2], it[3]
        local n = (kind == "lab") and (F.CFG.LAB1_NAME or "corlab") or (kind == "wind" and "corwin" or "cormex")
        out[#out + 1] = { n = n, x = da, z = c0 + dc, f = (kind == "lab") and 1 or 0 }       -- f = 1: the lab door to +a (the enemy)
    end
    S.starter = out
    return { layout = out }
end
function F.StackLayout(LC, comX, comZ, mapX, mapZ, foeX, foeZ)
    local n, jLab, cMid = StackGeo()
    if F.CFG.STACK_CMDR_AT_LAB and not F.CFG.STACK_STARTER_BP then cMid = jLab * NC_PITCH + 160 end      -- (user: "The commander walks in the opening when it is the only build power")
    local dx, dz = Axis(comX, comZ, mapX, mapZ, foeX, foeZ)
    local rot = RotFor(dx, dz)
    local vx, vz = RotateOffset(0, 1, rot)
    local ox, oz = Snap16(comX - vx * cMid), Snap16(comZ - vz * cMid)
    local claimed = F.CFG.STACK_STARTER_BP and {} or { { j = jLab, r = 0, kind = "conlab" } }
    local L = { rot = rot, mapX = mapX, mapZ = mapZ, anchorX = ox, anchorZ = oz, slots = {}, nanos = {}, lanes = {}, fields = true, stack = true,
                axis = { dx = dx, dz = dz },
                ncFrame = { ox = ox, oz = oz, ux = dx, uz = dz, vx = vx, vz = vz, nc = n, claimed = claimed } }
    if F.CFG.STACK_STARTER_BP and S.starter then
        -- the CORE starter's items, laid as line_crew lays them round the commander (anchor = spawn + COM_OFFSET, the line's rotation), in the block's
        -- frame (blueprint x = a along +a, z = c along +c) so the placer lays them at the block origin with the block's rotation
        local lrot = LC.Rotation and LC.Rotation(comX, comZ, mapX, mapZ) or rot
        local co = LC.COM_OFFSET or { x = 0, z = 0 }
        local cox, coz = RotateOffset(co.x, co.z, lrot)
        local ax, az = Snap16(comX) + cox, Snap16(comZ) + coz
        for _, it in ipairs(S.starter) do
            local rx, rz = RotateOffset(it.lineX, it.lineZ, lrot)
            local wx, wz = ax + rx - ox, az + rz - oz
            it.x, it.z = wx * dx + wz * dz, wx * vx + wz * vz
            local worldF = (it.lineF - lrot) % 4
            it.f = (worldF + rot) % 4
        end
        S.cmdA, S.cmdC = (comX - ox) * dx + (comZ - oz) * dz, (comX - ox) * vx + (comZ - oz) * vz
    end
    S.L, S.rot, S.ox, S.oz, S.dx, S.dz = L, rot, ox, oz, dx, dz
    S.box = { x0 = -64, x1 = 64, z0 = -64, z1 = 64 }
    S.stackGeo = { geo = { dx = dx, dz = dz, px = vx, pz = vz, rot = rot, facing = FacingFor(dx, dz) }, baseX = ox, baseZ = oz }
    LC.CON_LANES = {}
    local O = F.CFG.STACK_OPENING
    if O then
        local function W(a, c) return ox + dx * a + vx * c, oz + dz * a + vz * c end
        local labA, labC = 0, jLab * NC_PITCH + 160
        if F.CFG.STACK_STARTER_BP then labA, labC = S.cmdA or 0, S.cmdC or cMid end      -- (the CORE starter: everything nearest the commander)
        local function NewLane(id, name, cells, nano)
            local lane = { id = id, name = name, slots = {}, stops = {}, done = false, dir = 1, nano = nano or nil, stackCells = {} }
            for _, jc in ipairs(cells or {}) do
                local j, r = jLab + jc[1], jc[2]
                lane.stackCells[#lane.stackCells + 1] = { j = j, r = r }
                L.ncFrame.claimed[#L.ncFrame.claimed + 1] = { j = j, r = r, kind = "opening" }
                local cs = {}
                for ri = 0, 2 do
                    for ci = 0, 4 do
                        local a, c = 192 * r + 64 * (ri - 1), j * NC_PITCH + 32 + 64 * ci
                        local wx, wz = W(a, c)
                        local sl = { kind = "slot", lane = lane, wx = wx, wz = wz, row = 1, state = "free", retries = 0, stackJ = j, stackR = r,
                                     stackCell = ri * 5 + ci + 1, d = (a - labA) ^ 2 + (c - labC) ^ 2 }
                        if wx < 96 or wz < 96 or wx > mapX - 96 or wz > mapZ - 96 then sl.state = "dead" end
                        cs[#cs + 1] = sl
                    end
                end
                for _, sl in ipairs(cs) do lane.slots[#lane.slots + 1] = sl; L.slots[#L.slots + 1] = sl end
                local sx, sz = W(192 * r, j * NC_PITCH + 160)                     -- the cell's centre: its stop
                lane.stops[#lane.stops + 1] = { idx = #lane.stops + 1, wx = sx, wz = sz, d = (192 * r - labA) ^ 2 + (j * NC_PITCH + 160 - labC) ^ 2 }
            end
            table.sort(lane.slots, function(a, b) return a.d < b.d end)            -- nearest lab #1 first
            for k, sl in ipairs(lane.slots) do sl.k = k end
            table.sort(lane.stops, function(a, b) return (a.d or 0) < (b.d or 0) end)
            if F.CFG.STACK_STARTER_BP and id == 1 then                          -- the commander's lane: where it stands (user: "It is more important
                local cx2, cz2 = W(labA, labC)                                  -- that the commander does not walk than anything else"), then short hops
                lane.stops = { { wx = cx2, wz = cz2 } }                         -- on a ring round it (STACK_CMDR_RING: eco_sim 2026-12-20, standing still
                local RG = F.CFG.STACK_CMDR_RING                                -- it was idle 41 / 70 / 100% at 1-2 / 2-3 / 3-4 min, NEEDS' builds 75-90%)
                if RG then
                    for _, ring in ipairs({ { RG.R or 150, RG.N or 6 }, RG.R2 and { RG.R2, RG.N2 or 8 } or nil }) do
                        for k = 0, ring[2] - 1 do
                            local ang = 2 * math.pi * k / ring[2]
                            local sx2, sz2 = W(labA + ring[1] * math.cos(ang), labC + ring[1] * math.sin(ang))
                            lane.stops[#lane.stops + 1] = { wx = sx2, wz = sz2 }
                        end
                    end
                end
            end
            for k, st in ipairs(lane.stops) do st.idx = k end
            L.lanes[id] = lane
            return lane
        end
        NewLane(1, "stackCmdr", O.CMDR or { { 0, -1 }, { 0, 1 } })
        local nl = NewLane(2, "stackNano", O.NANO or { { 1, 0 } }, true)
        NewLane(3, "stackCons", O.CONS or { { 1, -1 }, { 1, 1 } })
        -- the nano lane works FROM the middle nano column (beside lab #1): its stops are on the column, so the column's spots stay in its reach
        -- (2026-12-20, eco_sim: from its cell's centre the next spot was 184 away, reach 146 -- 1 nano by 4:00 against a floor of 6); its
        -- squares are the ones those stops reach, nearest lab #1 first
        local iMid = math.floor(n / 2)
        local c0 = iMid * NC_PITCH + NC_BW
        nl.stops = {}
        local nstops = F.CFG.STACK_STARTER_BP and { -96, 96, -192, 192, -288, 288 } or { 0, -96, 96, -192, 192, -288, 288 }   -- (not on the commander)
        for _, a in ipairs(nstops) do
            local sx, sz = W(a, c0 + 72)
            nl.stops[#nl.stops + 1] = { idx = #nl.stops + 1, wx = sx, wz = sz }
        end
        local spots = {}
        for q = -8, 7 do
            for kk = 0, 2 do
                local a, c = 48 * q - 72, c0 + 24 + 48 * kk
                local wx, wz = W(a, c)
                local dd = (a - labA) ^ 2 + (c - labC) ^ 2
                if not (F.CFG.STACK_STARTER_BP and dd < 64 * 64) then          -- (not on the commander's own spot)
                    spots[#spots + 1] = { kind = "nano", wx = wx, wz = wz, state = "free", retries = 0, stackQ = q, d = dd }
                end
            end
        end
        table.sort(spots, function(a, b) return a.d < b.d end)
        for _, sp in ipairs(spots) do L.nanos[#L.nanos + 1] = sp end
        L.stackOpening = { col = iMid, untilF = O.UNTIL or 7200 }
        LC.SLOTS_PER_NANO = O.SLOTS_PER_NANO or LC.SLOTS_PER_NANO
        LC.LANE_CONS[1], LC.LANE_CONS[2], LC.LANE_CONS[3] = 1, 1, O.CONS_N or 8
        Spring.Echo(string.format("[FLD] stack opening: %d commander squares, %d nano-lane squares + %d nano spots, %d con squares, until %s",
            #L.lanes[1].slots, #nl.slots, #L.nanos, #L.lanes[3].slots, Clock(L.stackOpening.untilF)))
    end
    Spring.Echo(string.format("[FLD] stack layout: block origin (%d, %d), +a (%d, %d), +c (%d, %d), %d nano columns; lab #1 cell %d:0; commander at (%d, %d)",
        ox, oz, dx, dz, vx, vz, n, jLab, comX, comZ))
    return L
end
-- the con broker (macro FieldsTick): lab #1 makes a con only while every T1 ground con is busy
function F.SetCB(cb, CBmod) S.cb, S.CBmod = cb, CBmod end
function F.StackWantCon(crew)
    -- STACK_OPENING (2026-12-20, real game: 16 cons at 4:00 against NEEDS' 9 -- its lanes pace its cons; the metal went into cons that walked
    -- and idled while NEEDS bought mexes and nanos): during the opening a con only while the opening's lanes have room (nano con + CONS_N)
    if S.L and S.L.stackOpening and not S.L.stackOpening.done and crew then
        local n = 0
        for _, c in pairs(crew.cons) do if not c.cmdr then n = n + 1 end end
        return n < 1 + ((F.CFG.STACK_OPENING and F.CFG.STACK_OPENING.CONS_N) or 8)
    end
    local cb, CBm = S.cb, S.CBmod
    if not (cb and CBm) then return true end
    local total = CBm.Count(cb, 1, nil, "ground")
    if total < (F.CFG.STACK_MIN_CONS or 0) then return true end
    return CBm.NFree(cb, 1, nil, "ground") == 0 and total < (F.CFG.STACK_MAX_CONS or 40)
end

-- ── Hooks for slot_spine / line_transition ───────────────────────────────────

-- slot_spine GRID's fixed lattice (env.GridLayout)
function F.GridLayout() return S.grid end

-- line_transition's SpineGeo: the spine's frame (its geometry and a base point; GRID with a fixed lattice only reads geo)
function F.SpineGeo()
    local g = S.grid
    if not g then return S.stackGeo end
    return { geo = { dx = g.dx, dz = g.dz, px = g.px, pz = g.pz, rot = S.rot, facing = FacingFor(g.dx, g.dz) }, baseX = g.ox, baseZ = g.oz }
end

-- Where a con leaving lab #1 for the spine drives first: the gap in front of the lab's door (a factory starts its next unit only once the
-- last one has left its pad -- a con handed to the spine on the pad built block 1's nanos from there and held con #2 for ~2 min, real game
-- 2026-12-20; eco_sim has no pad)
function F.ExitPoint(x, z)
    if not S.dx then return nil end
    return x + S.dx * 190, z + S.dz * 190
end

-- line_transition's LINE_BOX (b-frame): the whole layout
function F.LineBoxB() return S.box end

-- ── The nano rule ────────────────────────────────────────────────────────────

local nanoDef
local canNano = {}       -- builder defID -> can it build a nano
local function NanoDef()
    nanoDef = nanoDef or (UnitDefNames and UnitDefNames.cornanotc)
    return nanoDef
end
local function BuildsNano(uid)
    local bd = Spring.GetUnitDefID(uid)
    if not bd then return false end
    local v = canNano[bd]
    if v == nil then
        v = false
        local nd = NanoDef()
        for _, o in ipairs((UnitDefs[bd] or {}).buildOptions or {}) do if nd and o == nd.id then v = true; break end end
        canNano[bd] = v
    end
    return v
end

-- nanos of ours within NANO_R of (x, z): standing ones and frames (the engine's units), plus nano squares ordered but not yet up
function F.Cover(crew, x, z)
    local nd = NanoDef()
    local R = F.CFG.NANO_R
    local n = 0
    if nd then
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, R, Spring.GetMyTeamID()) or {}) do
            if Spring.GetUnitDefID(uid) == nd.id then n = n + 1 end
        end
    end
    for _, c in pairs(crew.cons) do
        for _, s in ipairs({ c.target or false, c.next or false }) do
            if s and s.state == "ordered" and s.cls == "nano" and (s.wx - x) ^ 2 + (s.wz - z) ^ 2 <= R * R then n = n + 1 end
        end
    end
    return n
end

-- NANO_HELP: a standing nano in reach of (x, z), or the commander within its reach of it (it will help a nano frame there)
local function Helped(crew, x, z)
    local nd = NanoDef()
    if nd then
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, F.CFG.NANO_R, Spring.GetMyTeamID()) or {}) do
            if Spring.GetUnitDefID(uid) == nd.id and not Spring.GetUnitIsBeingBuilt(uid) then return true end
        end
    end
    local cm = crew.cmdr
    if cm then
        local cx, _, cz = Spring.GetUnitPosition(cm)
        if cx and (cx - x) ^ 2 + (cz - z) ^ 2 <= 250 * 250 then return true end
    end
    return false
end

-- GROW_BLOCKS: a field with fewer than GROW_AT free squares per builder opens its next grow block (its squares become free)
function F.Grow(crew, frame)
    if not S.L then return end
    for id, lane in ipairs(S.L.lanes) do
        local free, n = 0, 0
        for _, s in ipairs(lane.slots) do if s.state == "free" then free = free + 1 end end
        for _, c in pairs(crew.cons) do if c.lane == lane then n = n + 1 end end
        lane.grown = lane.grown or 0
        local nxt = lane.growBlocks and lane.growBlocks[lane.grown + 1]
        if nxt and free < (F.CFG.GROW_AT or 0) * math.max(n, 1) then
            lane.grown = lane.grown + 1
            local live = 0
            for _, s in ipairs(nxt) do
                if s.offMap then s.state = "dead" else s.state = "free"; live = live + 1 end
            end
            crew.lanesDone[id] = nil
            Spring.Echo(string.format("[FLD] %s field %s grows outward: block %d, %d squares (%d free left before it, %d builders)", Clock(frame),
                FIELD_NAMES[id], lane.grown, live, free, n))
        end
    end
end

function F.SetRes(res) S.res = res end

-- FRAME_HELP: field frames going up get the nearest standing nanos in reach (NANO = the nano broker, InRange = blueprint_placer's NanosInRange)
function F.HelpFrames(crew, NANO, InRange)
    local n = F.CFG.FRAME_HELP or 0
    if n <= 0 or not (NANO and NANO.Assist and InRange) then return end
    for fid, s in pairs(crew.byFrame) do
        if s.state == "building" and s.lane and s.lane.field and Spring.GetUnitIsBeingBuilt(fid) then
            local fx, _, fz = Spring.GetUnitPosition(fid)
            if fx then
                local near = {}
                for _, uid in ipairs(InRange(fx, fz) or {}) do
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x then near[#near + 1] = { uid = uid, d = (x - fx) ^ 2 + (z - fz) ^ 2 } end
                end
                table.sort(near, function(a, b) return a.d < b.d end)
                for k = 1, math.min(n, #near) do
                    local a = NANO.Assignment and NANO.Assignment(near[k].uid)
                    if not (a and a.target == fid) then NANO.Assist(NANO.PRIO.HANDOFF, near[k].uid, fid) end
                end
            end
        end
    end
end

-- crew.slotKind: "nano" when the square after s (the next free one in the drawn order) would have fewer than COVER_MIN nanos in reach
function F.SlotKind(crew, c, s)
    local lane = s.lane
    if not (lane and lane.field) or c.cmdr or not BuildsNano(c.id) then return nil end
    local res = S.res
    if res and crew.BP and crew.BP.Utilization then           -- (NANO_UM / NANO_BANK: no nano while metal is stalled)
        local um = crew.BP.Utilization(res)
        local mFrac = (res.metalStorage and res.metalStorage > 0) and res.metal / res.metalStorage or 0
        if um > (F.CFG.NANO_UM or 1e9) and mFrac < (F.CFG.NANO_BANK or 0) then return nil end
    end
    local nxt
    for i = s.k + 1, #lane.slots do
        local o = lane.slots[i]
        if o.state == "free" then nxt = o; break end
    end
    if not nxt then return nil end
    local cov = F.Cover(crew, nxt.wx, nxt.wz)
    if cov >= F.CFG.COVER_MIN then return nil end
    if F.CFG.NANO_HELP and not Helped(crew, s.wx, s.wz) then return nil end     -- (no lone nano: mex / wind until BP stands in reach)
    S.nanoN = (S.nanoN or 0) + 1
    if LOG.On("FLDX") then
        Spring.Echo(string.format("[FLDX] %s %s#%d (%d, %d) -> nano: next square #%d has %d nano(s) in reach (con %d)", Clock(crew.frame or 0),
            lane.name, s.k, s.wx, s.wz, nxt.k, cov, c.id))
    end
    return "nano", cov
end

-- ── Status ───────────────────────────────────────────────────────────────────

function F.Status(crew, frame)
    if not (S.L and crew) or frame % F.CFG.LOG_EVERY ~= 0 then return end
    local out = {}
    local doneAll = true
    for id, lane in ipairs(S.L.lanes) do
        local m, w, n, left, dead = 0, 0, 0, 0, 0
        for _, s in ipairs(lane.slots) do
            if s.state == "mex" then m = m + 1 elseif s.state == "wind" then w = w + 1 elseif s.state == "nano" then n = n + 1
            elseif s.state == "free" or s.state == "ordered" or s.state == "building" then left = left + 1
            elseif s.state == "dead" or s.state == "far" then dead = dead + 1 end
        end
        if left > 0 then doneAll = false end
        local who = "-"
        for _, c in pairs(crew.cons) do if c.lane == lane then who = (c.cmdr and "cmdr " or "con ") .. tostring(c.phase) end end
        if left == 0 and not S["done" .. id] then
            S["done" .. id] = frame
            Spring.Echo(string.format("[FLD] %s field %s DONE: %d mex, %d wind, %d nano (%d dead)", Clock(frame), FIELD_NAMES[id], m, w, n, dead))
        end
        out[#out + 1] = string.format("%s m%d w%d n%d left%d [%s]", FIELD_NAMES[id], m, w, n, left, who)
    end
    Spring.Echo(string.format("[FLD] %s status: %s | nano squares chosen %d", Clock(frame), table.concat(out, " | "), S.nanoN or 0))
end

-- The field a new con should take: one with room (fewer builders than CONS_PER_FIELD, MIN_FREE free squares per builder it would have),
-- the fewest builders first, then the nearest first free square to (x, z).  nil = none wants one.
function F.PickField(crew, x, z, except)
    if not S.L then return nil end
    local best, bn, bd
    for id, lane in ipairs(S.L.lanes) do
        if id ~= except and not crew.lanesDone[id] then
            local n, free, first = 0, 0, nil
            for _, c in pairs(crew.cons) do if c.lane == lane then n = n + 1 end end
            for _, s in ipairs(lane.slots) do if s.state == "free" then free = free + 1; first = first or s end end
            if first and n < (F.CFG.CONS_PER_FIELD or 1) and free >= (F.CFG.MIN_FREE or 0) * (n + 1) then
                local d = x and ((first.wx - x) ^ 2 + (first.wz - z) ^ 2) or 0
                if F.CFG.PICK == "near" and x then
                    if not bd or d < bd then best, bn, bd = id, n, d end          -- (BP is local: the nearest next square, whatever its builders)
                elseif not bn or n < bn or (n == bn and d < bd) then best, bn, bd = id, n, d end
            end
        end
    end
    return best
end
function F.WantCon(crew)
    if F.CFG.LAYOUT == "stack" then return F.StackWantCon(crew) end
    return F.PickField(crew) ~= nil
end

return F
