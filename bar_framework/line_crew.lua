-- bar_framework/line_crew.lua  (economy line; used by LINE_CLICK_v16)
-- THE LINE: a strip of slots that starts at the first nano and runs away from the commander's starter,
-- four lanes (corridors), one builder per lane, nanos added only when build power is the limit.
--
-- Frame: the line_com blueprint's own frame ("b" = blueprint offsets from the anchor, 1 cell = 16 elmos;
-- b+x is right, b+z is down in the blueprint editor).  The starter (2 mex, winds, bot lab) sits LEFT of x = 112
-- and is NOT part of the line; the first nano (x 112..160) anchors it: the slot rows start at that nano's left edge.
--
--     z -432..-384   lane 4 (con 3)      outer lane, north
--     z -384..-256   two slot rows       centres -352, -288   (con 3's)
--     z -256..-128   two slot rows       centres -224, -160   (con 1's)
--     z -128..-80    lane 2 (con 1)      inner lane, north    (the only lane that reaches the nanos)
--     z  -80..-32    nano row            nano j at x = 136 + 48 j, z = -56, j = 0 .. 19  (j = 0 is the starter nano)
--     z  -32..16     lane 1 (commander)  inner lane, south
--     z   16..144    two slot rows       centres 48, 112      (the commander's)
--     z  144..272    two slot rows       centres 176, 240     (con 2's)
--     z  272..320    lane 3 (con 2)      outer lane, south
----   * a slot is 4 x 4 cells (64 elmos), 16 per row along x (x centres 144 + 64 k, k = 0 .. 15): a mex or a wind
--     (4 slots in a square would take a vehicle lab, 6 an air lab; not built yet)
--   * a lane serves the two rows beside it: 32 slots, "its section"
--   * nanos are built as needed (build power short), never up front
--   * a builder walks its corridor in ONE direction only, from the start of the line to its far end, and never
--     back; it stays in its corridor until its section is done.

local LC = {}

LC.SLOT       = 64
LC.K_FIRST    = 0              -- slot k has x centre = 144 + 64 k, k = 0 .. 15
LC.K_LAST     = 15
LC.X0         = 144
LC.MIN_NANOS      = 0         -- floor on line nanos whatever the finished slots (PAINTKID_BOT: nanos for the starter lab)
LC.SLOTS_PER_NANO = 8         -- build-power floor: one line nano per this many finished slots
LC.NANO_X0    = 136
LC.NANO_Z     = -56
LC.NANO_J     = { 0, 19 }
LC.COM_OFFSET = { x = -32, z = 16 }    -- commander spawn -> anchor.  The commander stands at b = (32, -16): 64 elmos
                                       -- from the mexes, clear of the lab and of every starter item (tested)
LC.FOOT_HALF  = 24
LC.WIND_U     = 1.0
LC.WIND_LOW_FRAC = 0.25      -- energy bank / storage under this: wind first (if energy is the more pressed resource)
-- Mex-or-wind signal (see WantWind).  Mexes cost energy upkeep and metal is rarely the limit on this line, so the
-- default is leaning to wind: a mex needs the energy to be covered, not just "not yet stalled".
LC.WIND_PULL_RATIO  = 0.90   -- energy pull / income above this: income is spoken for, the next mex would stall it
LC.WIND_BANK_OK     = 0.60   -- ...unless the energy bank is over this share of storage
LC.WIND_METAL_FLOAT = 0.30   -- metal bank over this share of storage: metal is not short, more mex only floats more
LC.WIND_BANK_RICH   = 0.85   -- energy bank over this share (and pull under income): energy is truly spare, mex again

-- z of each lane's centre line and of its two slot rows (nearest row first).
LC.LANES = {
    { id = 1, name = "commander", z =   -8, rows = {   48,  112 } },
    { id = 2, name = "con1",      z = -104, rows = { -160, -224 }, nano = true },
    { id = 3, name = "con2",      z =  296, rows = {  240,  176 } },
    { id = 4, name = "con3",      z = -408, rows = { -352, -288 } },
}
LC.CON_LANES = { 2, 3, 4 }
LC.LANE_CONS = {}        -- { [lane] = builders that share it } (default 1); LC.AddLanes gives the extra lanes 3 each
LC.SITE_K_LAST = nil     -- last column the rez / T2 bot / decoy sites count back from (nil = K_LAST); a longer line keeps them where they were
LC.MAP_MARGIN = 96       -- row halves (LC.GrowRow) never build closer than this to the map edge
LC.ROW_CONS = 3          -- builders on each half of a grown row
LC.GROW = false          -- true: a con with no free lane makes a new row (LC.GrowRow), see LC.NextConLane
LC.PAUSED = false        -- set by the macro each tick while the share governor holds the eco pipeline paused (GOV_LINE): line builders start no new item
LC.HELP_LANES = false    -- true: a builder whose lane is done guards a builder on a lane still being built
-- LC.MOVE_ON (user 2026-12-15: "Insted of having line cons that finsh a lane have them start a new line, having them guard a line that is
-- working is alsmost useless"): a builder whose lane is done takes the free lane whose first stop is NEAREST to it (growing a row if
-- none is free); it guards (HELP_LANES) only when no lane is left.  LC.CAP_FULL (set by cap_mode's ECO_ONLY): no new row, no new item.
LC.MOVE_ON = false
LC.CAP_FULL = false
LC.ROW_BOTH = true      -- true: a grown row is two lanes (east and west of the middle); false: one lane running east
LC.ROW_MAX = nil         -- most rows GrowRow makes (nil = no limit)
LC.ROW_COLS = 16         -- columns in each half of a grown row
-- LC.FAN (user 2026-11-21, "the line expands in 3 directions"): grown rows go three ways instead of one.
--   side   = today's rows on the away side (b-z), running along the line from column 0 (ROW_MAX of them);
--   behind = rows that run BACKWARDS (b-x) from past the starter (column FAN_K0, clear of the 2 mex + 5 winds), on the same 176-elmo
--            grid across the line: over the away-side rows, over the line itself, and FAN_ENEMY more past the enemy-facing edge.
-- A con with no free lane opens the not-yet-open row whose nearest slot is closest to the starter bot lab (where the cons come from),
-- rows past the line's enemy-facing edge counted FAN_ENEMY_PEN further away (the user's drawing opens them last).  So the first
-- rows open close to the lab and get going sooner, and there are more of them.
LC.FAN = false
LC.FAN_K0 = -6           -- first behind column (slot centre 144 + 64 k = -240: right edge -208, past the starter's -160)
LC.FAN_COLS = 16         -- columns in each behind row
LC.FAN_ENEMY = 2         -- behind rows past the line's enemy-facing edge (b+z > 320)
LC.FAN_ENEMY_PEN = 0     -- elmos added to those rows' distance from the lab (user 2026-11-21: 0, rows toward the enemy are fine)
LC.FAN_LAB = { x = 64, z = 64 }   -- the starter bot lab (line_com blueprint), b-frame
LC.ESTOR_KMAX = nil      -- the energy storages go on the last ESTOR_SLOTS near-row slots at or below this column (nil = the whole row)
LC.NANO_CAP = nil        -- { max = n, untilF = frame }: at most n line nanos before that frame (nil = no cap)
LC.LANE_MAX_K = nil      -- nil = every column
LC.ESTOR_SLOTS = 0        -- slots at the far end of the commander lane's near row that hold energy storage, not a mex / wind (0 = none)

-- 2026-10-26 (CORE_LONGLINE): a longer line and extra lanes, set before LC.Layout.
-- Extra lanes sit on the side AWAY from the enemy (b-z): lane 4 + i has its corridor at z = -408 - 176 i and its two rows
-- on the side facing the line (corridor + 56, corridor + 120), the same shape as lane 4.  `cons` builders share each of them.
function LC.AddLanes(n, cons)
    for i = 1, n do
        local id = 4 + i
        local have = false
        for _, d in ipairs(LC.LANES) do if d.id == id then have = true end end
        if not have then
            local zc = -408 - 176 * i
            LC.LANES[#LC.LANES + 1] = { id = id, name = "extra" .. i, z = zc, rows = { zc + 56, zc + 120 } }
            LC.CON_LANES[#LC.CON_LANES + 1] = id
        end
        LC.LANE_CONS[id] = cons or 3
    end
end

-- Columns 0 .. klast; the nano row is stretched to match (it is 48 elmos per nano against 64 per slot column).
function LC.SetLength(klast)
    LC.K_LAST = klast
    LC.NANO_J = { 0, math.floor((64 * (klast + 1) - 16) / 48) - 1 }
end

local ORDER_TIMEOUT = 450
local MOVE_TIMEOUT  = 600
local MAX_RETRIES   = 3
local ARRIVE        = 16     -- elmos from a stop that count as standing on it
local CMD_STOP, CMD_MOVE, CMD_REPAIR, CMD_GUARD = 0, 10, 40, 25

-- Transition (line_transition.lua): an outer lane's builder places the air lab on the closest 6 open slots
-- (3 columns x 2 rows) and two nanos on open slots beside it.  Nothing is reserved ahead of time.
LC.TRANS_LANES = { 4, 3 }

local SIZE = { cormex = { 4, 4 }, corwin = { 3, 3 }, cornanotc = { 3, 3 }, corlab = { 6, 6 }, corrad = { 2, 2 },
               corestor = { 3, 3 },
               corvp = { 6, 6 }, corap = { 9, 6 } }
LC.SIZE = SIZE

local function Rotate(x, z, r)
    if     r == 1 then return -z,  x
    elseif r == 2 then return -x, -z
    elseif r == 3 then return  z, -x
    end
    return x, z
end
LC.Rotate = Rotate

local function Dist(ax, az, bx, bz)
    local dx, dz = ax - bx, az - bz
    return math.sqrt(dx * dx + dz * dz)
end

function LC.World(L, bx, bz)
    local x, z = Rotate(bx, bz, L.rot)
    return L.anchorX + x, L.anchorZ + z
end

-- Footprint of a blueprint item in b-coordinates (facing 0 / 2: w x h, 1 / 3: swapped).
local function ItemBox(it)
    local s = SIZE[it.n]
    if not s and UnitDefNames and UnitDefNames[it.n] then
        local d = UnitDefNames[it.n]
        s = { (d.xsize or 2) / 2, (d.zsize or 2) / 2 }
    end
    s = s or { 2, 2 }
    local w, h = s[1] * 16, s[2] * 16
    if it.f == 1 or it.f == 3 then w, h = h, w end
    return { x0 = it.x - w / 2, x1 = it.x + w / 2, z0 = it.z - h / 2, z1 = it.z + h / 2 }
end
LC.ItemBox = ItemBox

local function Hits(a, b) return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1 end

-- --- Layout ---

local function Sign(v) if v < 0 then return -1 end return 1 end

-- The line runs ACROSS the enemy axis (turned -90 degrees from the first version, which ran toward the map centre):
-- b+x (the line's long axis, the nano column and con 1's side) is perpendicular to the direction of the map centre.
-- The outer lane on the centre side (b-z or b+z, see line_transition's enemyLane) faces the enemy: vehicle lab and
-- spine go there; the mex grids go on the other side.
-- DEFAULT (2026-10-12): rot 3 on the west half of the map, rot 1 on the east half (ECO_V2 / SCALE_BOT's FORCE_ROT, now the
-- framework default): the line runs north-south, the vehicle lane faces the enemy across the map and the grids expand away
-- from it.  LC.FORCE_ROT = false restores the old "line runs across the enemy axis" choice below.
LC.FORCE_ROT = true
if LC_FORCE_ROT ~= nil then LC.FORCE_ROT = LC_FORCE_ROT end    -- a test / bot that pins the old rotation sets the global LC_FORCE_ROT = false before loading
function LC.Rotation(comX, comZ, mapX, mapZ)
    if LC.FORCE_ROT then return (comX < mapX / 2) and 3 or 1 end
    local vx, vz = mapX / 2 - comX, mapZ / 2 - comZ
    local base
    if math.abs(vz) >= math.abs(vx) then
        base = Sign(vz) > 0 and 1 or 3        -- (old) b+x -> world +z / -z
    else
        base = Sign(vx) > 0 and 0 or 2        -- (old) b+x -> world +x / -x
    end
    return (base + 3) % 4                     -- -90 degrees
end

-- starter = the line_com layout (items are b-offsets from the anchor).
function LC.Layout(comX, comZ, mapX, mapZ, starter, rotOverride)
    local rot = rotOverride or LC.Rotation(comX, comZ, mapX, mapZ)
    local ox, oz = Rotate(LC.COM_OFFSET.x, LC.COM_OFFSET.z, rot)
    local L = { rot = rot, mapX = mapX, mapZ = mapZ,
                anchorX = math.floor(comX / 16 + 0.5) * 16 + ox,
                anchorZ = math.floor(comZ / 16 + 0.5) * 16 + oz,
                slots = {}, nanos = {}, lanes = {} }
    local boxes = {}
    for _, it in ipairs(starter and starter.layout or {}) do boxes[#boxes + 1] = ItemBox(it) end

    local function MakeLane(def)
        local lane = { id = def.id, name = def.name, z = def.z, nano = def.nano, rows = def.rows,
                       slots = {}, stops = {}, done = false, dir = def.dir or 1, k0 = def.k0, cols = def.cols }
        -- Walk stops: the midpoint of each pair of slot columns (0,1) (2,3) ... (14,15), in order of x.
        -- A builder only ever moves from one stop to a later one.
        -- A row half (def.dir = -1 west / +1 east, def.cols columns) runs outward from the middle of the line: east columns 0, 1, 2 ..,
        -- west columns -1, -2, ..; its stops are in walking order, so a builder always walks away from the middle.
        -- def.k0 (LC.FAN behind rows): the first column, walking outward from it (default K_FIRST east, -1 west).
        local dir = def.dir or 1
        local cols = def.cols or (LC.K_LAST - LC.K_FIRST + 1)
        local k0 = def.k0 or (dir > 0 and LC.K_FIRST or -1)
        local function KOf(i) return dir > 0 and (k0 + i - 1) or (k0 - i + 1) end      -- the i-th column outward (1-based)
        for i = 1, math.floor(cols / 2) do
            local k0, k1 = KOf(2 * i - 1), KOf(2 * i)
            local bx = LC.X0 + 64 * (k0 + k1) / 2
            local wx, wz = LC.World(L, bx, def.z)
            lane.stops[i] = { idx = i, bx = bx, bz = def.z, wx = wx, wz = wz, lane = def.id, k0 = k0, k1 = k1 }
        end
        for r, rz in ipairs(def.rows) do
            for i = 1, cols do
                local k = KOf(i)
                local bx = LC.X0 + 64 * k
                local wx, wz = LC.World(L, bx, rz)
                local box = { x0 = bx - 32, x1 = bx + 32, z0 = rz - 32, z1 = rz + 32 }
                local s = { kind = "slot", lane = def.id, bx = bx, bz = rz, wx = wx, wz = wz, k = k,
                            row = r, state = "free", retries = 0 }
                for _, b in ipairs(boxes) do
                    if Hits(box, b) then s.state = "starter" end
                end
                -- a row half that runs off the map: those slots are never built (LC.MAP_MARGIN)
                if def.dir and (wx < LC.MAP_MARGIN or wz < LC.MAP_MARGIN or wx > mapX - LC.MAP_MARGIN or wz > mapZ - LC.MAP_MARGIN) then
                    s.state = "dead"
                end
                -- LC.SLOT_FILTER(wx, wz) -> false: not a slot (an extension running into the nano columns, line_transition sets it)
                if def.ext and LC.SLOT_FILTER and not LC.SLOT_FILTER(wx, wz) then s.state = "dead" end
                lane.slots[#lane.slots + 1] = s
                L.slots[#L.slots + 1] = s
            end
        end
        -- LC.LANE_MAX_K = { [lane] = k }: slots of that lane beyond column k are never built (a smaller line: less metal in mex / wind, more in army)
        for _, sl in ipairs(lane.slots) do
            local mk = LC.LANE_MAX_K and LC.LANE_MAX_K[def.id]
            if mk and sl.k > mk and sl.state == "free" then sl.state = "dead" end
        end
        -- user 2026-10-26: the last LC.ESTOR_SLOTS slots of the commander lane's near row are reserved for energy storage (corestor)
        if def.id == 1 and (LC.ESTOR_SLOTS or 0) > 0 then
            local near = {}
            for _, s in ipairs(lane.slots) do if s.row == 1 and s.state == "free" and s.k <= (LC.ESTOR_KMAX or LC.K_LAST) then near[#near + 1] = s end end
            table.sort(near, function(a, b) return a.k < b.k end)
            for i = math.max(1, #near - LC.ESTOR_SLOTS + 1), #near do near[i].reserve = "estor" end
        end
        L.lanes[def.id] = lane
        return lane
    end
    L.makeLane = MakeLane
    if LC.BANDS then LC.BandsLayout(L, boxes); return L end      -- BANDS: the lanes run away from the enemy (see LC.BandsLayout)
    for _, def in ipairs(LC.LANES) do MakeLane(def) end
    for j = LC.NANO_J[1], LC.NANO_J[2] do
        local bx = LC.NANO_X0 + 48 * j
        local wx, wz = LC.World(L, bx, LC.NANO_Z)
        local s = { kind = "nano", bx = bx, bz = LC.NANO_Z, wx = wx, wz = wz, j = j, state = "free", retries = 0 }
        local box = { x0 = bx - 24, x1 = bx + 24, z0 = LC.NANO_Z - 24, z1 = LC.NANO_Z + 24 }
        for _, b in ipairs(boxes) do
            if Hits(box, b) then s.state = "starter" end
        end
        L.nanos[#L.nanos + 1] = s
    end    return L
end

-- ── BANDS (2026-12-20, CORE_v5_BANDS, knowledge/plans/bands_2026-12-20.md) ───────────────────────────────────────────────
-- The line turned into bands.  The b-frame is the line's own (b+z points at the enemy, FORCE_ROT), so the starter, lab #1, the
-- vehicle lab and the spine stay where NEEDS has them; the LANES turn: every band runs along -z (away from the enemy) from the
-- front edge ZF, and the bands stack along b+x with a nano strip between two bands (N B N B):
--   strip S0 x X_S0 .. X_S0 + STRIP (NEEDS' first nano is in it), band +1 just past it, band -1 just before it, then a band and a
--   strip every BAND + STRIP outward.  A band is 5 rows across (x0 + 32 + 64 r) and COLS columns long (z = ZF - 32 - 64 c).
-- Two lines per band: A between rows 1 / 2 (rows 1, 2, 3), B between rows 4 / 5 (rows 5, 4, 3); row 3's cells are shared objects.
-- A line is an ORDERED lane (slots column by column, 3 per column, slot.stop = its column's stop).  A column's stop is STOP_BACK
-- further back than its centre (the corner of four cells not built yet), and a builder only builds a cell at least BEHIND in front
-- of it (PickSlot), so it never builds the column it stands on.  Nanos are an interrupt (LC.BandNano), from a budget the whole
-- crew shares (LC.Update).
LC.BANDS = nil           -- a table (options below) = on; nil = the old line
LC.BANDS_DEFAULTS = {
    ZF = 112,            -- the front edge (b-z) the bands start from: lab #1's front (its door faces +z, never walled in)
    X_S0 = 112,          -- strip S0's -x edge
    STRIP = 144,         -- a nano strip: 3 nanos (48).  96 = 2 nanos (user 2026-12-22): strips repeat every 416, inside a nano's reach of the next
                         -- strip's nano (400 + its half footprint 24); at 144 they repeat every 464, outside it
    BAND = 320,          -- a band: 5 mexes (64) = 4 fusions (80)
    BORROW = nil,        -- { KEEP = 3 }: a lane without a con takes an idle spine con while more than KEEP are idle (macro_runtime TS.BandsBorrow)
    COLS = 32,           -- columns per band (cells past the map margin are dead)
    STOP_BACK = 96,      -- a column's stop, behind its centre
    BEHIND = 48,         -- a cell is built only when it is at least this far in front of the builder (b-z)
    REACH_MAX = 8,       -- user: a con adds a nano only while fewer than this many nanos reach the cell it builds next
    NANO_R = 400,        -- nano reach (cornanotc buildDistance)
    BANK_FLOOR = 100,    -- the budget (BandBudget, in rates): metal spare = income - pull + (bank - BANK_FLOOR) / BANK_S ...
    E_FLOOR_FRAC = 0.25, -- ... energy spare = income - pull + (bank - E_FLOOR_FRAC x storage) / BANK_S ...
    BANK_S = 30,
    NANO_M_RATE = 3.7,   -- ... over what one nano going up (one con) draws: 230 m / 62 s, 3200 E / 62 s; the smaller of the two
    NANO_E_RATE = 52,
    EARLY_FOCUS = nil,   -- n: the first n band nanos on strip S0, by the band spot rule, whatever the budget (LC.BandNano) ...
    EARLY_FOCUS_INC = 20,   -- ... not before this metal income ...
    EARLY_FOCUS_LAB_R = 450,   -- ... and not on spots this close to lab #1 (they would feed the lab, not the eco) -- 0 with EARLY_FOCUS_ECO
    EARLY_FOCUS_ECO = false,   -- the focus nanos are put on band eco frames in reach every second (LC.DirectFocus); the army's priority still wins
    EARLY_UNTIL = nil,   -- frame: the early nano rule (BandBudget) until then ...
    EARLY_METAL_ONLY = false,   -- ... the budget counts spare metal only (energy ignored, the real-stall guard E_STALL_FRAC still holds) ...
    EARLY_PER = nil,     -- ... and / or one band nano per this many finished cells at least ...
    EARLY_UTIL = nil,    -- ... and / or NEEDS' rule: nanos while metal and energy pull are both under this share of supply, EARLY_UTIL_MAX going up at once
    EARLY_UTIL_MAX = 2,
    E_STALL_FRAC = 0.08, -- no nano while the energy bank is under this share of storage with energy pull over income
    MAX_BANDS = 14,      -- most bands (the two first ones included)
    -- CAP_FRAC (user 2026-12-23: "decide how many bands it will make at the start of the game based on unit cap.  Many get half filled ... fewer bands so the base is
    -- smaller and easier to defend"): MAX_BANDS = this share of the unit cap / the units of a full band (its cells + BAND_NANOS), even, at least 2.  nil = MAX_BANDS as it is
    CAP_FRAC = nil,
    BAND_NANOS = 40,
    -- FRONTS (user 2026-12-23: "have an air con build two nanos and then start its own band in the same line to get more bp surface area"): with every band taken a con
    -- starts a new front further down a lane: up to NANOS nanos chained STEP apart from the lane's last one, then the cells from there on; the lane's own con ends where the
    -- new front begins.  MIN_GAP = columns between the two, MIN_CELLS = free cells the new front needs.  nil = off
    FRONTS = nil,        -- e.g. { NANOS = 2, STEP = 384, MIN_GAP = 6, MIN_CELLS = 18 }
    CON_GATE_FROM = nil, -- n: con #n and later wait until every band con has CON_GATE_NANOS finished nanos in reach of its next cell (LC.BandsSaturated;
    CON_GATE_NANOS = 1,  -- macro MaybeQueueNextCon), or the metal bank is over CON_GATE_BANK.  nil = NEEDS' pacing
    CON_GATE_BANK = 400,
    CON_GATE_UNTIL = nil,  -- frame: the gate only before it (the opening).  After it the bands' idle nanos are the sign they want cons: frames placed
                           -- bind (eco_sim bnd9, gate all game: 16% idle BP and a 750-950 bank at 6-8 min, 8:00 income 271 against 335 without it)
    CON_GATE_MAX_S = 30, -- ... and at most this long (user: "slightly later"; no cap held con #5 101 s: 4 cons at 4:00, 8:00 income 251 against 335, eco_sim bnd8)
    AIR_CONS = false,    -- true (or a unit name): once the spine's T1 air lab stands the line's cons are air cons (corca) from it (macro LineConSource)
    SPREAD = true,       -- the budget's nanos go to the cons with the fewest nanos covering their next cell (BandBudget)
    PLACE_NANOS = 3,     -- place-and-go: a band con leaves a frame it placed to the nanos once this many finished ones reach it (0 = off) ...
    PLACE_BANK = 50,     -- ... and the metal bank is at least this (in a metal stall more frames only spread the metal thinner)
    HELP_MAX = 2,        -- band builders (the commander too) helping one band nano frame at most (LC.BandHelp); 0 = off
    CMDR_WALKS = 16,     -- the commander leaves its band before its walk number this many (a con takes the band over).  (4: it left at 1:41 --
                         -- its band's front cells are the starter's, so the first walks are quick -- and its 300 BP went to the lab's cons: eco_sim
                         -- 4:00 income 14 against NEEDS' 39, bnd1)
    OPEN_NANOS = nil,    -- n: a new band opens only when every band con at work has n finished nanos in reach of its next cell (LC.GrowBand) ...
    OPEN_BANK = 1500,    -- ... or the metal bank is over this
    NANO_WALK = 128,     -- a con may walk this far past its reach to place a nano chained to another (LC.BandNanoSpot)
    ESTOR_LANES = {},    -- lanes with an energy-storage cell (e.g. { 1, 2 }) ...
    ESTOR_COL = 6,       -- ... at this column, row 1
    VP_COLS = 2,         -- lane 3's first columns, rows 1-2, are held for the vehicle lab (line_transition PickSite opts.hold = "vp")
    -- RADAR_GAP (user 2026-12-21: "make it so the bands build radar in them so they get more warning time ... only the commander builds a radar at the
    -- start"): a band builder with no own radar tower standing or going up within RADAR_GAP of it builds one (corrad, 60 m, 2100 range) on a free nano
    -- spot of its strip in reach, as an interrupt (LC.BandRadar).  nil = off.  RADAR_FROM: not before this frame
    RADAR_GAP = nil,
    RADAR_FROM = 0,
    -- RADAR_SEE (2026-12-26, #319, user: "you never want to let anything ~1300 elmos near your base for free"; 18 games: a third to half of the eco lost to raids went to groups first seen as they crossed
    -- that line: a radar every RADAR_GAP says the CON is covered, so the second tower came at 7:12, at the back): a tower also where some place OUT beyond the builder, any way that is on the map,
    -- has no radar within COVER, and none stands within GAP.  nil = off   { OUT = 1500, COVER = 1900, GAP = 700 }
    RADAR_SEE = nil,
    -- AA (user 2026-12-22: "a little bit of aa in the base so it can't be flown over for free, just do Thistles for t1 ... don't want to spend too much"):
    -- the same way, a Thistle where no own ground AA building stands within GAP, from frame FROM, at most MAX standing.  nil = off
    AA = nil,            -- e.g. { FROM = 5 * 60 * 30, GAP = 1100, MAX = 6 }
    -- EXPLOITER (user 2026-12-21: "have new mexs be exploiters if there is a unmatched threat or if there is an enemy within 500 elmos"): a band mex is
    -- ordered as an Exploiter (corexp: armed T1 mex, 240 m, 1440 hp, 435 range) while area_defence publishes an uncovered threat near the eco
    -- (one in WG.MetalBot.cover.uncoveredList within THREAT_R: units and production cannot cover it, UNMATCHED) or an armed enemy (or an unknown radar blip) is within R of the cell.  nil = off
    EXPLOITER = nil,     -- e.g. { FROM = 8 * 60 * 30, R = 600, UNMATCHED = true, THREAT_R = 1500, VALUE = 800 }: FROM = not before this frame; R = enemy
                         -- distance; THREAT_R = distance to a threat area_defence cannot cover; VALUE = metal value of defence one Exploiter stands for
    -- COVER_MIN (user 2026-12-22: "make sure that if the next building that a con would place is out side of range of a nano it places a nano on the
    -- side. I have seen bands run away with out a nano"): a band con whose next cell has fewer than this many nanos (standing or going up) in reach
    -- places one that reaches the cell first, whatever the budget says (not in a real energy stall).  nil = off
    COVER_MIN = nil,
    COVER_INC = 0,       -- ... from this metal income on
    -- NANO_MIN_BANK (2026-12-22, user: "50% behind just because of poor building placement and nanos a tiny bit to early"): the two rules that skip the
    -- budget (EARLY_FOCUS, COVER_MIN) wait until this much metal is banked.  With the bank at 0 the build power that stands is already more than the
    -- income feeds: 1,610 m of nanos by 4:00 against UPG's 460, and 23 m/s less income
    NANO_MIN_BANK = 0,
    -- NANO_PACE = { INC, E, N } (2026-12-22): under INC m/s at most N (1) band nanos go up at once, and one starts only with E energy banked.  A nano is
    -- 3200 E, as much as 6 mexes: three at once on ~400 E/s stalled every mex and wind at 3:00-3:40 with 100-300 metal banked (eco_sim).  nil = off
    NANO_PACE = nil,
    -- FOCUS_ALL_INC (2026-12-22, user: "Make sure the first nano does not help the lab but makes eco and other nanos"): until this metal income every nano
    -- of ours is put on the nearest band mex / wind / nano frame in its reach (LC.DirectFocus), so none works for the lab while eco is going up; nil = off
    FOCUS_ALL_INC = nil,
    -- FOCUS_OLD_S (2026-12-22): FOCUS_ALL_INC's nanos finish a frame this many s old first (eco_sim: a mex the commander left at 1:17 stood unfinished to
    -- 3:06, the nanos always had a nearer frame); nil = the nearest frame
    FOCUS_OLD_S = nil,
    -- FIRST_COVER = { COLS, WALK } (2026-12-22): the first focus nano takes the S0 spot that reaches the most free cells in the first COLS columns of all
    -- lanes, up to WALK past the con's reach -- both sides' lanes, not only the con's own; nil = the band spot rule
    FIRST_COVER = nil,
    -- GUARD_NANOS = { N, SEEN_R, R, WALK, UNTIL } (2026-12-22, user: "The grunts were not able to get meaning full damge and would have gotten near none of
    -- there was a nano on that side"): with a seen threat group within SEEN_R of lab #1, strip nanos go up beside the lab until N reach it (within R), past the
    -- budget and the pacing, one at a time, before frame UNTIL.  Nanos reclaim the raiders and repair the lab (home_defence).  nil = off
    GUARD_NANOS = nil,
    -- FRONT_NANO = { N, ROWS, WALK, INC } (user 2026-12-22: "having a frount nano so that it can chain faster ... easier to bridge the gap and get the
    -- next band running quickly"): from INC m/s a band con first puts N nanos in the front ROWS rows of its strip (not S0), past the budget but not
    -- the pacing: only where a standing or rising nano reaches the spot, the column nearest the next band first, up to WALK past its reach.  nil = off
    FRONT_NANO = nil,
    LANE_CONS = nil,     -- { [lane] = cons }: more than one con on a lane (2 = con #1's, beside the first nano; con #3 otherwise walks ~700 to lane 3)
    -- NANO_SHARE (user 2026-12-22: "the early nano budget is good but when there is more income it is defintly too tight"): the budget is at least as many
    -- nanos going up as this share of the income (metal and energy, the smaller) pays for, from NANO_SHARE_INC m/s.  Without it the budget is what nobody
    -- spends, and that is 0 once the labs run (eco_sim: 0 at 8:00 with 370 m/s, 21 builders, 20 nanos).  nil = off
    NANO_SHARE = nil,
    NANO_SHARE_INC = 80,
    LOG = true,
}
local function BC(k)
    local b = LC.BANDS
    if type(b) == "table" and b[k] ~= nil then return b[k] end
    return LC.BANDS_DEFAULTS[k]
end
LC.BandCfg = BC

local function BandX0(i)       -- a band's -x edge (i = +1, +2 .. or -1, -2 ..)
    local P = BC("BAND") + BC("STRIP")
    if i > 0 then return BC("X_S0") + BC("STRIP") + (i - 1) * P end
    return BC("X_S0") - BC("BAND") - (-i - 1) * P
end

local function OffMap(L, wx, wz)
    local m = LC.MAP_MARGIN
    return wx < m or wz < m or wx > L.mapX - m or wz > L.mapZ - m
end

-- The strip of 3 x n nano spots with its -x edge at sx (made once, shared by the two bands beside it).
local function BandStrip(L, sx)
    L.strips = L.strips or {}
    if L.strips[sx] then return L.strips[sx] end
    local st = { x0 = sx, spots = {} }
    local n = math.floor(BC("COLS") * 64 / 48)
    for m = 0, n - 1 do
        for j = 0, math.floor(BC("STRIP") / 48) - 1 do
            local bx, bz = sx + 24 + 48 * j, BC("ZF") - 24 - 48 * m
            local wx, wz = LC.World(L, bx, bz)
            local s = { kind = "nano", bx = bx, bz = bz, wx = wx, wz = wz, j = j, m = m, strip = sx, state = "free", retries = 0, band = true }
            local box = { x0 = bx - 24, x1 = bx + 24, z0 = bz - 24, z1 = bz + 24 }
            for _, b in ipairs(L.bandBoxes or {}) do if Hits(box, b) then s.state = "starter" end end
            if OffMap(L, wx, wz) then s.state = "dead" end
            st.spots[#st.spots + 1] = s
            L.nanos[#L.nanos + 1] = s
        end
    end
    L.strips[sx] = st
    return st
end

-- Band i: its 5 x COLS cells, its two strips, and its two lanes (ids idA = line A, idB = line B).  Returns the two lanes.
local function MakeBand(L, i, idA, idB)
    local x0, ZF = BandX0(i), BC("ZF")
    local cols = BC("COLS")
    local cells = {}
    for r = 1, 5 do
        cells[r] = {}
        for c = 0, cols - 1 do
            local bx, bz = x0 + 32 + 64 * (r - 1), ZF - 32 - 64 * c
            local wx, wz = LC.World(L, bx, bz)
            local s = { kind = "slot", bx = bx, bz = bz, wx = wx, wz = wz, col = c, state = "free", retries = 0, band = i }
            local box = { x0 = bx - 32, x1 = bx + 32, z0 = bz - 32, z1 = bz + 32 }
            for _, b in ipairs(L.bandBoxes or {}) do if Hits(box, b) then s.state = "starter" end end
            if OffMap(L, wx, wz) then s.state = "dead" end
            cells[r][c] = s
        end
    end
    -- strips: inner (toward S0) and outer
    local inner = (i > 0) and BandStrip(L, x0 - BC("STRIP")) or BandStrip(L, x0 + BC("BAND"))
    local outer = (i > 0) and BandStrip(L, x0 + BC("BAND")) or BandStrip(L, x0 - BC("STRIP"))
    local function Lane(id, lineX, rows, strip, name)
        local lane = { id = id, name = name, band = i, ordered = true, x = lineX, z = lineX, rows = {}, slots = {}, stops = {},
                       done = false, dir = 1, L = L, nanoSpots = strip.spots }
        local k = 0
        for c = 0, cols - 1 do
            local sbz = ZF - 32 - 64 * c - BC("STOP_BACK")
            local swx, swz = LC.World(L, lineX, sbz)
            lane.stops[c + 1] = { idx = c + 1, bx = lineX, bz = sbz, wx = swx, wz = swz, lane = id, col = c }
            local stopOff = OffMap(L, swx, swz)
            for ri, r in ipairs(rows) do
                local s = cells[r][c]
                k = k + 1
                s.k, s.stop, s.row = k, c + 1, ri          -- (row 3 gets the same k / stop / row from both lanes: 3c + 3, c + 1, 3)
                s.lane = s.lane or id
                if stopOff and s.state == "free" then s.state = "dead" end
                lane.slots[#lane.slots + 1] = s
                if not s.inL then s.inL = true; L.slots[#L.slots + 1] = s end
            end
        end
        L.lanes[id] = lane
        return lane
    end
    -- the line nearer S0 is the "inner" one: band +1's line A, band -1's line B
    local A = Lane(idA, x0 + 64, { 1, 2, 3 }, (i > 0) and inner or outer, "band" .. i .. "A")
    local B = Lane(idB, x0 + 256, { 5, 4, 3 }, (i > 0) and outer or inner, "band" .. i .. "B")
    L.bands = L.bands or {}
    L.bands[i] = { i = i, x0 = x0, cells = cells, A = A, B = B }
    return A, B
end

function LC.BandsLayout(L, boxes)
    if BC("CAP_FRAC") and type(LC.BANDS) == "table" then
        local cap = Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(Spring.GetMyTeamID()) or 3000
        local per = 5 * BC("COLS") + BC("BAND_NANOS")
        LC.BANDS.MAX_BANDS = math.max(2, 2 * math.floor(BC("CAP_FRAC") * cap / per / 2 + 0.5))
        Spring.Echo(string.format("[BND] unit cap %d: %d bands of up to %d units (%.0f%% of the cap)", cap, LC.BANDS.MAX_BANDS, per, 100 * BC("CAP_FRAC")))
    end
    L.bandBoxes = boxes
    L.isBands = true
    -- NEEDS' roles: 1 = the commander (band -1 line B, where it stands), 2 = con #1 (band +1 line A, beside S0 and the first nano),
    -- 3 = con #2 (band +1 line B: the vehicle lab's lane), 4 = con #3 (band -1 line A)
    MakeBand(L, 1, 2, 3)
    MakeBand(L, -1, 4, 1)
    -- the vehicle labs' sites: the first VP_COLS columns of band +1, rows 1-2 of lane 3 (cells 5, 4) and of lane 2 (cells 1, 2) -- NEEDS'
    -- VP2 makes a second lab, and the spine waits for it; side by side at the front, both doors face the spine (+z)
    for _, id in ipairs({ 3, 2 }) do
        for _, s in ipairs(L.lanes[id].slots) do
            if s.col < BC("VP_COLS") and s.row <= 2 and s.state == "free" then s.state, s.hold = "held", "vp" end
        end
    end
    -- energy storage (user 2026-12-21: "You can add in an energy storage once the metal cost is not to much but it has 30k wasted at 6:00"): one cell of
    -- lanes ESTOR_LANES at column ESTOR_COL, row 1, reserved for a corestor (175 m, +6000 storage) -- reached at ~2:30-3:00
    for _, id in ipairs(BC("ESTOR_LANES") or {}) do
        for _, s in ipairs(L.lanes[id] and L.lanes[id].slots or {}) do
            if s.col == BC("ESTOR_COL") and s.row == 1 and s.state == "free" then s.reserve = "estor" end
        end
    end
    L.bandSeq = { 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8, -8 }
    L.bandNext = 1
    LC.CON_LANES = { 2, 3, 4, 1 }       -- lane 1 once the commander has left it
    for id, n in pairs(BC("LANE_CONS") or {}) do LC.LANE_CONS[id] = n end
    LC.LANE_ROUTES = {}                 -- (the old line's route round the starter does not apply)
    local free = 0
    for _, s in ipairs(L.slots) do if s.state == "free" then free = free + 1 end end
    Spring.Echo(string.format("[BND] bands laid out: 2 bands, %d free cells, %d nano spots; front z %d, S0 x %d", free, #L.nanos, BC("ZF"), BC("X_S0")))
end

-- The next band (alternately +x / -x).  Returns true if a band with live cells was made.
function LC.GrowBand(crew)
    local L = crew.L
    -- OPEN_NANOS (user 2026-12-21: "fewer bands but the bands that are working get more bp to try and balance it out"): a new band opens only once every
    -- band con at work has OPEN_NANOS finished nanos in reach of its next cell (the budget's nanos go where the cons are), or the bank floats past OPEN_BANK
    local k = BC("OPEN_NANOS")
    if k and k > 0 and LC.BandsSaturated then
        local ok, nb, short = LC.BandsSaturated(crew, k)
        local bank = crew.lastRes and crew.lastRes.metal or 0
        if not ok and bank < (BC("OPEN_BANK") or 1e9) then
            if crew.frame - (crew.bandOpenLog or -1e9) >= 900 then
                crew.bandOpenLog = crew.frame
                Spring.Echo(string.format("[BND] %d:%02d next band waits: %d of %d band cons have fewer than %d nanos in reach (bank %d)",
                    math.floor(crew.frame / 1800), math.floor(crew.frame / 30) % 60, short, nb, k, bank))
            end
            return false
        end
    end
    while L.bandNext <= #L.bandSeq and L.bandNext <= BC("MAX_BANDS") - 2 do
        local i = L.bandSeq[L.bandNext]
        L.bandNext = L.bandNext + 1
        local top = 0
        for id in pairs(L.lanes) do if id > top then top = id end end
        local A, B = MakeBand(L, i, top + 1, top + 2)
        local live = 0
        for _, lane in ipairs({ A, B }) do
            local n = 0
            for _, s in ipairs(lane.slots) do if s.state == "free" then n = n + 1 end end
            if n >= 6 then
                LC.CON_LANES[#LC.CON_LANES + 1] = lane.id
                LC.LANE_CONS[lane.id] = 1
            end
            live = live + n
        end
        if live >= 12 then
            Spring.Echo(string.format("[BND] %d:%02d band %d made (lanes %d / %d, %d free cells)", math.floor(crew.frame / 1800),
                math.floor(crew.frame / 30) % 60, i, A.id, B.id, live))
            return true
        end
        Spring.Echo(string.format("[BND] band %d is off the map (%d live cells): skipped", i, live))
    end
    crew.rowsExhausted = true
    return false
end

-- FRONTS: a second (third ...) front on a lane that is still being built.  Returns true if one was made.
function LC.OpenFront(crew)
    local F = BC("FRONTS")
    if not F or (crew.frontNo and crew.frame < crew.frontNo) then return false end
    local L, ZF = crew.L, BC("ZF")
    local best
    for id, lane in pairs(L.lanes) do
        if lane.band and not lane.cut then
            local c
            for _, s in ipairs(lane.slots) do if s.state == "free" and not s.lost then c = s.col; break end end
            if c then
                -- the lane's last nano (standing or going up) on its strip, else its front
                local z0 = ZF - 32 - 64 * c
                for _, sp in ipairs(lane.nanoSpots or {}) do
                    if (sp.state == "nano" or sp.state == "building" or sp.state == "ordered") and sp.bz < z0 then z0 = sp.bz end
                end
                local mate = L.bands[lane.band]
                mate = mate and ((mate.A.id == id or mate.A.tail == id) and mate.B or mate.A)
                local lead, z = {}, z0
                if not (mate and mate.c0 and mate.c0 >= c + F.MIN_GAP) then
                    for _ = 1, F.NANOS or 2 do
                        local pick
                        for _, sp in ipairs(lane.nanoSpots or {}) do
                            if sp.state == "free" and sp.bz >= z - (F.STEP or 384) and sp.bz < z - 96 and (not pick or sp.bz < pick.bz) then pick = sp end
                        end
                        if not pick then break end
                        lead[#lead + 1] = pick
                        z = pick.bz
                    end
                end
                local c0 = #lead > 0 and math.floor((ZF - 32 - z) / 64) or (mate and mate.c0) or nil
                if c0 and c0 >= c + F.MIN_GAP then
                    local n = 0
                    for _, s in ipairs(lane.slots) do if s.state == "free" and s.col >= c0 then n = n + 1 end end
                    if n >= F.MIN_CELLS then
                        local score = #lead * 1000 + math.abs(L.bands[lane.band].x0 + 160 - BC("X_S0")) + id * 0.01     -- (a place its mate's nanos already serve, then the middle bands)
                        if not best or score < best.score then best = { score = score, lane = lane, c0 = c0, lead = lead, n = n, c = c } end
                    end
                end
            end
        end
    end
    if not best then
        crew.frontNo = crew.frame + 300
        return false
    end
    local top = 0
    for id in pairs(L.lanes) do if id > top then top = id end end
    local o, nl = best.lane, {}
    for k, v in pairs(o) do nl[k] = v end
    nl.id, nl.name, nl.from, nl.c0, nl.lead, nl.slots, nl.done, nl.cut = top + 1, o.name .. "+" .. best.c0, best.c0, nil, best.lead, {}, false, nil
    local keep = {}
    for _, s in ipairs(o.slots) do local t = s.col >= best.c0 and nl.slots or keep; t[#t + 1] = s end
    o.slots, o.cut, o.tail = keep, best.c0, nl.id
    local b = L.bands[o.band]
    if b.A == o then b.A.c0 = best.c0 elseif b.B == o then b.B.c0 = best.c0 end
    L.lanes[nl.id] = nl
    LC.CON_LANES[#LC.CON_LANES + 1] = nl.id
    LC.LANE_CONS[nl.id] = 1
    crew.fronts = (crew.fronts or 0) + 1
    Spring.Echo(string.format("[BND] %d:%02d front %d: lane %d (%s) is at column %d, lane %d starts at column %d with %d nanos, %d free cells", math.floor(crew.frame / 1800),
        math.floor(crew.frame / 30) % 60, crew.fronts, o.id, o.name, best.c, nl.id, best.c0, #best.lead, best.n))
    return true
end

-- The world corners of the area the bands may take (MAX_BANDS of them): x0 / x1 along the front, z1 = the front edge, z0 = the far end
function LC.BandsBox()
    local n = math.ceil(BC("MAX_BANDS") / 2)
    local P = BC("BAND") + BC("STRIP")
    return BC("X_S0") - BC("BAND") - (n - 1) * P - BC("STRIP"), BC("X_S0") + BC("STRIP") + (n - 1) * P + BC("BAND") + BC("STRIP"),
           BC("ZF") - 64 * BC("COLS"), BC("ZF")
end

-- The crew's nano budget, every second: nanos it may have going up.  Shared by every band (user: "you don't want every band placing a
-- nano at the same time if there is 200 to spend but you want more ... if there is 2k").
local function BandBudget(crew, res)
    local inc = res.metalIncomeS or res.metalIncome or 0
    local pull = res.metalPullS or res.metalPull or 0
    local surplus = (res.metal or 0) - BC("BANK_FLOOR")
    local rising = 0
    for _, s in ipairs(crew.L.nanos) do
        if s.band and (s.state == "ordered" or s.state == "building") then rising = rising + 1 end
    end
    -- In RATES: a nano going up with one con draws NANO_M_RATE m/s and NANO_E_RATE E/s (230 m / 3200 E over ~62 s); what is not being
    -- spent is income - pull plus the bank over its floor spread over BANK_S.  Pull already counts the nanos going up, so the budget is
    -- the number of NEW nanos the unspent resources cover, the smaller of metal and energy (a nano is the most energy-heavy T1 build:
    -- 3200 E for 230 m, a mex 500 / 50, a wind 175 / 43).  (Metal alone, eco_sim bnd5: 15 nanos going up at 6:00, a 48% energy stall.)
    local eStore = (res.energyStorage and res.energyStorage > 0) and res.energyStorage or 1
    local eInc = res.energyIncomeS or res.energyIncome or 0
    local ePull = res.energyPullS or res.energyPull or 0
    local spareM = inc - pull + surplus / BC("BANK_S")
    local spareE = eInc - ePull + ((res.energy or 0) - BC("E_FLOOR_FRAC") * eStore) / BC("BANK_S")
    local allowM, allowE = spareM / BC("NANO_M_RATE"), spareE / BC("NANO_E_RATE")
    local allow = math.max(0, math.floor(math.min(allowM, allowE)))
    -- EARLY (user 2026-12-21: "It is very important to get close to a zero metal bank early ... if the nano rule is relaxed or you just have a fixed amount of
    -- nanos built quickly early it can be brought even"; real game vs NEEDS at 4:00: 2 band nanos against 5, a 490 bank against 349): before EARLY_UNTIL
    -- the budget is metal only (EARLY_METAL_ONLY) and / or keeps a floor of one band nano per EARLY_PER finished cells (NEEDS' line floor)
    if BC("EARLY_UNTIL") and (crew.frame or 0) < BC("EARLY_UNTIL") then
        if BC("EARLY_METAL_ONLY") then allow = math.max(allow, math.floor(math.max(0, allowM))) end
        -- EARLY_UTIL (NEEDS' nano-lane rule): one more nano going up while metal and energy pull are both under EARLY_UTIL of supply (income + bank over
        -- the placer's horizon) -- the income is not all being used
        if BC("EARLY_UTIL") and crew.BP.Utilization then
            local um, ue = crew.BP.Utilization(res)
            if um < BC("EARLY_UTIL") and ue < BC("EARLY_UTIL") then allow = math.max(allow, 1 + (BC("EARLY_UTIL_MAX") or 2) - 1 - rising) end
        end
        if BC("EARLY_PER") then
            local standing = 0
            for _, s in ipairs(crew.L.nanos) do if s.band and s.state == "nano" then standing = standing + 1 end end
            local floor = math.floor(((crew.nMex or 0) + (crew.nWind or 0)) / BC("EARLY_PER"))
            allow = math.max(allow, floor - standing - rising)
        end
    end
    if BC("NANO_SHARE") and inc >= BC("NANO_SHARE_INC") then
        local up = BC("NANO_SHARE") * math.min(inc / BC("NANO_M_RATE"), eInc / BC("NANO_E_RATE"))
        allow = math.max(allow, math.ceil(up) - rising)
    end
    crew.bandStall = res.energy / eStore < BC("E_STALL_FRAC") and ePull > eInc
    if crew.bandStall or (WG and WG.MetalBot and WG.MetalBot.nanoHold) then allow = 0 end        -- (nanoHold: line_transition NANO_BRAKE)
    crew.bandAllowM, crew.bandAllowE = allowM, allowE
    crew.bandAllow, crew.bandRising, crew.bandSurplus = allow, rising, surplus
    crew.bandTokens = allow        -- (new starts this second; the next second's pull carries them)
    -- SPREAD (user 2026-12-21: "spread out the nanos a tiny bit more. It looks like all the nanos got added in on the same bands"): the budget's
    -- nanos go to the cons whose next cell has the FEWEST finished nanos in reach, among those with a free strip spot in reach -- not to whoever
    -- asks first
    crew.bandEligible = nil
    if BC("SPREAD") and allow > 0 then
        local list = {}
        for _, c in pairs(crew.cons) do
            if c.lane.band and not c.cmdr then
                local x, _, z = Spring.GetUnitPosition(c.id)
                local t = c.target or LC.FirstFree(c.lane)
                if x and t and LC.NearestSpot(c.lane.nanoSpots or {}, x, z, LC.ReachOf(c.id) + (BC("NANO_WALK") or 0)) then
                    list[#list + 1] = { id = c.id, cover = #(crew.BP.NanosInRange and crew.BP.NanosInRange(t.wx, t.wz) or {}) }
                end
            end
        end
        table.sort(list, function(a, b) if a.cover ~= b.cover then return a.cover < b.cover end return a.id < b.id end)
        crew.bandEligible = {}
        for i = 1, math.min(allow, #list) do crew.bandEligible[list[i].id] = true end
    end
end
LC.BandBudget = BandBudget

-- Nanos finished or going up within NANO_R of (x, z): the engine's finished ones plus the crew's frames.
local function BandCover(crew, x, z)
    local n = #(crew.BP.NanosInRange and crew.BP.NanosInRange(x, z) or {})
    local R2 = BC("NANO_R") ^ 2
    for _, s in ipairs(crew.L.nanos) do
        if s.band and (s.state == "ordered" or s.state == "building") and (s.wx - x) ^ 2 + (s.wz - z) ^ 2 <= R2 then n = n + 1 end
    end
    return n
end
LC.BandCover = BandCover

-- COVER_MIN: does this cell need a nano before it is built?
local function NanoPaced(crew)          -- NANO_PACE / NANO_MIN_BANK: is a band nano held back now?
    local r = crew.lastRes
    if not r then return false end
    if (r.metal or 0) < BC("NANO_MIN_BANK") then return true end
    local P = BC("NANO_PACE")
    if not P or (r.metalIncomeS or r.metalIncome or 0) >= P.INC then return false end
    if (r.energy or 0) < (P.E or 0) then return true end
    local n = 0
    for _, s in ipairs(crew.L.nanos) do if s.band and (s.state == "ordered" or s.state == "building") then n = n + 1 end end
    return n >= (P.N or 1)
end
local function NeedsCover(crew, c, t)
    local k = BC("COVER_MIN")
    if not (k and t and c.lane.band) or c.cmdr or crew.bandStall then return false end
    local r = crew.lastRes
    if ((r and (r.metalIncomeS or r.metalIncome)) or 0) < BC("COVER_INC") then return false end
    if NanoPaced(crew) or (BC("FIRST_COVER") and (crew.bandFocus or 0) == 0) then return false end      -- (FIRST_COVER places the first one)
    return BandCover(crew, t.wx, t.wz) < k
end
-- measure (status row): band cells a con started, and how many of them with no nano in reach
local function CountBare(crew, c, s)
    if not c.lane.band or c.cmdr then return end
    crew.bandCells = (crew.bandCells or 0) + 1
    if BandCover(crew, s.wx, s.wz) == 0 then crew.bandBare = (crew.bandBare or 0) + 1 end
end

-- BANDS con gate (user 2026-12-21: "add cons as the bands that you have are getting saturated, try to open up the bands a tiny bit later so
-- that each con can work with a nano"): true when every band con at work (not the commander) has at least k finished nanos in reach of the
-- cell it builds next.  Returns ok, the number of band cons, the number short.
function LC.BandsSaturated(crew, k)
    local n, short = 0, 0
    for _, c in pairs(crew.cons) do
        if c.lane.band and not c.cmdr then
            n = n + 1
            local t = c.target or LC.FirstFree(c.lane)
            local have = t and #(crew.BP.NanosInRange and crew.BP.NanosInRange(t.wx, t.wz) or {}) or k
            if have < k then short = short + 1 end
        end
    end
    return short == 0, n, short
end

function LC.HasFree(lane)
    for _, s in ipairs(lane.slots) do if s.state == "free" then return true end end
    return false
end

-- --- The crew ---

function LC.NewCrew(opts)
    local L = opts.layout
    local crew = { BP = opts.BP, L = L, cons = {}, byFrame = {}, frame = 0, onLaneDone = opts.onLaneDone,
                   nMex = 0, nWind = 0, nNano = 0, nEstor = 0, defs = {}, lanesDone = {}, laneOfBuilder = {},
                   onJobDone = opts.onJobDone, onJobStarted = opts.onJobStarted }
    for cls, name in pairs({ mex = "cormex", wind = "corwin", nano = "cornanotc", estor = "corestor", radar = "corrad", exp = "corexp", aa = "corrl" }) do
        crew.defs[cls] = UnitDefNames and UnitDefNames[name]
    end
    local free = 0
    for _, s in ipairs(L.slots) do if s.state == "free" then free = free + 1 end end
    Spring.Echo(string.format("[LN] line laid out: anchor (%d, %d) rot %d, %d slots (%d free after the starter), %d nano spots",
        L.anchorX, L.anchorZ, L.rot, #L.slots, free, #L.nanos))
    return crew
end

local function ReachOf(id)
    local d = UnitDefs[Spring.GetUnitDefID(id) or -1]
    return ((d and d.buildDistance) or 128) + LC.FOOT_HALF - 8
end
LC.ReachOf = ReachOf

local function LaneOwner(crew, laneID)
    for _, c in pairs(crew.cons) do
        if c.lane.id == laneID then return c end
    end
    return nil
end

local function LaneCount(crew, laneID)
    local n = 0
    for _, c in pairs(crew.cons) do
        if c.lane.id == laneID then n = n + 1 end
    end
    return n
end

-- A lane is free while it has fewer builders than LC.LANE_CONS[lane] (default 1).
function LC.LaneFree(crew, laneID) return LaneCount(crew, laneID) < (LC.LANE_CONS[laneID] or 1) end

-- The first lane with room for another builder (lane 2 first: it has the nano column), or nil.
function LC.FreeConLane(crew)
    for _, id in ipairs(LC.CON_LANES) do
        if LC.LaneFree(crew, id) and not (crew.reserved and crew.reserved[id]) then return id end
    end
    return nil
end

-- CORE_ROWS: one more row on the side away from the enemy, as two halves that run east and west from the middle of the line, each with
-- LC.ROW_CONS builders.  A row that would be all off the map is not made (returns false: the line cannot grow any further).
-- LC.FAN: every row the fan can make, nearest to the starter lab first (see LC.FAN above).  b-frame geometry only, so the order is
-- the same for every rotation; rows that run off the map are found when they are made (fewer than 4 live slots: skipped).
function LC.FanRows()
    local defs = {}
    local function Add(kind, i, dir, k0, cols)
        local zc = -408 - 176 * i
        local rows = { zc + 56, zc + 120 }
        local best = math.huge
        for c = 1, cols do
            local k = dir > 0 and (k0 + c - 1) or (k0 - c + 1)
            local bx = LC.X0 + 64 * k
            for _, rz in ipairs(rows) do
                local dx, dz = bx - LC.FAN_LAB.x, rz - LC.FAN_LAB.z
                best = math.min(best, math.sqrt(dx * dx + dz * dz))
            end
        end
        local enemy = rows[1] > 320
        defs[#defs + 1] = { kind = kind, i = i, z = zc, rows = rows, dir = dir, k0 = k0, cols = cols,
                            dist = best + (enemy and LC.FAN_ENEMY_PEN or 0), enemy = enemy }
    end
    local side = LC.ROW_MAX or 3
    for i = 1, side do Add("side", i, 1, LC.K_FIRST, LC.ROW_COLS) end
    for i = -(4 + LC.FAN_ENEMY), side do Add("back", i, -1, LC.FAN_K0, LC.FAN_COLS) end
    table.sort(defs, function(a, b) if a.dist ~= b.dist then return a.dist < b.dist end return a.i > b.i end)
    return defs
end

-- world -> b-frame (the inverse of LC.World)
function LC.ToB(L, wx, wz) return Rotate(wx - L.anchorX, wz - L.anchorZ, (4 - (L.rot or 0)) % 4) end
-- a fan row's first stop in the b-frame (column k0, the corridor)
function LC.FanStart(d) return LC.X0 + 64 * d.k0, d.z end

local function GrowFan(crew, wx, wz, pick)
    local L = crew.L
    crew.fanQueue = crew.fanQueue or LC.FanRows()
    while #crew.fanQueue > 0 do
        -- (2026-12-15, CON_LAB2) with a point: the row whose start is nearest to it; with pick: that row
        local idx = 1
        if pick then
            idx = nil
            for i, d in ipairs(crew.fanQueue) do if d == pick then idx = i end end
            if not idx then return false end
        elseif wx then
            local bx, bz = LC.ToB(L, wx, wz)
            local bd
            for i, d in ipairs(crew.fanQueue) do
                local sx, sz = LC.FanStart(d)
                local dd = (sx - bx) ^ 2 + (sz - bz) ^ 2
                if not bd or dd < bd then idx, bd = i, dd end
            end
        end
        local d = table.remove(crew.fanQueue, idx)
        local top = 0
        for id in pairs(L.lanes) do if id > top then top = id end end
        local lane = L.makeLane({ id = top + 1, name = d.kind .. d.i, z = d.z, rows = d.rows, dir = d.dir, k0 = d.k0, cols = d.cols })
        local n = 0
        for _, sl in ipairs(lane.slots) do if sl.state == "free" then n = n + 1 end end
        crew.rowsGrown = (crew.rowsGrown or 0) + 1
        if n >= 4 then
            LC.CON_LANES[#LC.CON_LANES + 1] = lane.id
            LC.LANE_CONS[lane.id] = LC.ROW_CONS or 3
            Spring.Echo(string.format("[LN] fan row %s%d made (lane %d, %d live slots, %.0f from the lab%s; %d rows left)",
                d.kind, d.i, lane.id, n, d.dist, d.enemy and ", enemy side" or "", #crew.fanQueue))
            return true, lane
        end
        Spring.Echo(string.format("[LN] fan row %s%d is off the map (%d live slots): skipped", d.kind, d.i, n))
        if pick then return false end
    end
    crew.rowsExhausted = true
    Spring.Echo("[LN] fan: every row is open, the line stops growing")
    return false
end

-- LC.MakeFanRow (CON_LAB2): make that fan row now (returns the lane, or nil)
function LC.MakeFanRow(crew, d)
    if crew.rowsExhausted or not crew.L.makeLane or not LC.FAN then return nil end
    local ok, lane = GrowFan(crew, nil, nil, d)
    return ok and lane or nil
end

function LC.GrowRow(crew, wx, wz)
    local L = crew.L
    if L.isBands and BC("FRONTS") then return LC.GrowBand(crew) or LC.OpenFront(crew) end
    if crew.rowsExhausted or not L.makeLane then return false end
    if L.isBands then return LC.GrowBand(crew) end      -- BANDS: the next band (top / bottom)
    if LC.FAN then return GrowFan(crew, wx, wz) end
    if LC.ROW_MAX and (crew.rowsGrown or 0) >= LC.ROW_MAX then return false end
    local i = (crew.rowsGrown or 0) + 1
    local zc = -408 - 176 * i
    local top = 0
    for id in pairs(L.lanes) do if id > top then top = id end end
    local made = {}
    for h, dir in ipairs(LC.ROW_BOTH and { 1, -1 } or { 1 }) do      -- LC.ROW_BOTH = false: one lane per row, running east only
        made[h] = L.makeLane({ id = top + h, name = "row" .. i .. (dir > 0 and "E" or "W"), z = zc, rows = { zc + 56, zc + 120 },
                               dir = dir, cols = LC.ROW_COLS })
    end
    local live, usable = 0, {}
    for _, lane in ipairs(made) do
        local n = 0
        for _, sl in ipairs(lane.slots) do if sl.state == "free" then n = n + 1 end end
        live = live + n
        if n >= 4 then usable[#usable + 1] = lane end      -- a half that is (nearly) all off the map gets no builders
    end
    crew.rowsGrown = i
    if #usable == 0 then                          -- (the lanes stay in L.lanes, all dead; they are never offered to a con)
        crew.rowsExhausted = true
        Spring.Echo(string.format("[LN] row %d would be off the map: the line stops growing at %d rows", i, i - 1))
        return false
    end
    for _, lane in ipairs(usable) do
        LC.CON_LANES[#LC.CON_LANES + 1] = lane.id
        LC.LANE_CONS[lane.id] = LC.ROW_CONS or 3
    end
    Spring.Echo(string.format("[LN] row %d made (lanes %d%s, %d live slots)", i, made[1].id, made[2] and ("/" .. made[2].id) or "", live))
    return true
end

function LC.NextConLane(crew)
    local id = LC.FreeConLane(crew)
    if id then return id end
    if LC.GROW and LC.GrowRow(crew) then return LC.FreeConLane(crew) end
    return nil
end

-- LC.EXTEND (2026-12-15, user: "They can build the same line further out" / "1 is good"): a done lane grows a continuation of EXTEND_COLS
-- columns past its far end, same corridor and rows, same builders per lane -- the con that finished it takes it with no walk (it is the
-- nearest free lane).  Once per lane (an extension extends again when it is done).  false = off.
LC.EXTEND = false
LC.EXTEND_COLS = 16
LC.SLOT_FILTER = nil
function LC.ExtendLane(crew, lane)
    if not LC.EXTEND or lane.extended or not crew.L.makeLane then return nil end
    lane.extended = true
    local dir = lane.dir or 1
    local lastK
    for _, sl in ipairs(lane.slots) do
        if not lastK or (dir > 0 and sl.k > lastK) or (dir < 0 and sl.k < lastK) then lastK = sl.k end
    end
    if not lastK then return nil end
    local top = 0
    for id in pairs(crew.L.lanes) do if id > top then top = id end end
    local nl = crew.L.makeLane({ id = top + 1, name = (lane.name or "lane") .. "+", z = lane.z, rows = lane.rows, dir = dir, k0 = lastK + dir,
                                 cols = LC.EXTEND_COLS, ext = true })
    local n = 0
    for _, sl in ipairs(nl.slots) do if sl.state == "free" then n = n + 1 end end
    if n < 4 then return nil end
    LC.CON_LANES[#LC.CON_LANES + 1] = nl.id
    LC.LANE_CONS[nl.id] = LC.LANE_CONS[lane.id] or 1
    Spring.Echo(string.format("[LN] lane %d (%s) extended: lane %d, %d live slots past column %d", lane.id, lane.name or "?", nl.id, n, lastK))
    return nl
end

-- LC.MOVE_ON: the free lane (or a newly grown row) whose first stop is nearest to (x, z)
function LC.NearestFreeLane(crew, x, z)
    local best, bd
    local function Scan()
        for _, id in ipairs(LC.CON_LANES) do
            local lane = crew.L.lanes[id]
            -- (BANDS: the band the commander left is "done" for the macro's commander rules, but open to a con while it has free cells)
            local done = crew.lanesDone[id] and not (crew.bandCmdrLane == id and lane and LC.HasFree(lane))
            if lane and LC.LaneFree(crew, id) and not done and not (crew.reserved and crew.reserved[id]) then
                local st = lane.stops and lane.stops[(lane.from or 0) + 1]
                local d = st and Dist(x, z, st.wx, st.wz) or 1e9
                if not bd or d < bd then best, bd = id, d end
            end
        end
    end
    Scan()
    if not best and LC.GROW and not LC.CAP_FULL and LC.GrowRow(crew, x, z) then Scan() end
    return best, bd
end

function LC.RowsAvailable(crew)
    local n = 0
    for _, id in ipairs(LC.CON_LANES) do if LC.LaneFree(crew, id) and not crew.lanesDone[id] then n = n + 1 end end
    return n
end

-- A walk a con makes before it starts on its lane, in the b-frame (world points are made by LC.World).  Con #1 leaves
-- the starter's bot lab (south of the line's start) for lane 2 (north of the nano column).  The direct way is through
-- the choke at the commander's spawn, where the commander stands building: the con walked into it and stuck.  So it
-- goes round the WEST end of the starter instead (clear of the starter mexes, which end at x = -160).
LC.LANE_ROUTES = {
    -- user 2026-10-26: the old walk went round the west end of the winds (x = -208), a long way.  The commander only blocks the gap right
    -- at his spawn, so go down the corridor between the starter's mexes / winds (x <= -40) and the bot lab / commander (x >= 8): x = -24.
    [2] = { { -24, 128 }, { -24, -120 }, { 100, -120 } },
}

function LC.LaneRoute(L, laneID)
    local r = LC.LANE_ROUTES[laneID]
    if not r then return nil end
    local out = {}
    for _, p in ipairs(r) do
        local wx, wz = LC.World(L, p[1], p[2])
        out[#out + 1] = { wx = wx, wz = wz }
    end
    return out
end

local function AddBuilder(crew, id, laneID, isCmdr, route)
    if crew.cons[id] then return end
    if not laneID and not isCmdr and LC.MOVE_ON and not route then
        local x, _, z = Spring.GetUnitPosition(id)
        if x then laneID = LC.NearestFreeLane(crew, x, z) end      -- LC.MOVE_ON: the free lane nearest to where the con came out
    end
    laneID = laneID or (isCmdr and 1 or LC.NextConLane(crew))
    local lane = laneID and crew.L.lanes[laneID]
    if not lane then return false end
    crew.cons[id] = { id = id, cmdr = isCmdr, lane = lane, phase = "idle", joinFrame = crew.frame, route = route }
    if isCmdr then crew.cmdr = id end
    Spring.GiveOrderToUnit(id, CMD_STOP, {}, {})
    if LC.CON_HIGH and not isCmdr then      -- LINE_CONS_HIGH: high builder priority, first dibs on metal
        local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
        Spring.GiveOrderToUnit(id, (gc and gc.PRIORITY) or 34571, { 1 }, {})
        -- ... and once more a second later: BAR's stock "Builder Priority" widget sets every con LOW in its own UnitFinished, which runs after ours
        -- for the row cons (they join the crew in UnitFinished; the first cons join later, so only they stayed high -- user 2026-11-08)
        crew.cons[id].highAt = (crew.frame or Spring.GetGameFrame()) + 30
    end
    -- Slots no stop of this lane can reach with THIS builder's range are marked, not left to hang the lane.
    local reach, far = ReachOf(id), 0
    for _, s in ipairs(lane.slots) do
        if s.state == "free" then
            local ok = false
            for _, st in ipairs(lane.stops) do
                if Dist(st.wx, st.wz, s.wx, s.wz) <= reach then ok = true; break end
            end
            if not ok then s.state = "far"; far = far + 1 end
        end
    end
    Spring.Echo(string.format("[LN] %s %d takes lane %d (%s), reach %d%s", isCmdr and "commander" or "con", id,
        lane.id, lane.name, reach, far > 0 and (", WARNING " .. far .. " slots out of reach") or ""))
    return true
end

function LC.AddCon(crew, id, laneID, route) return AddBuilder(crew, id, laneID, false, route) end
function LC.AddCommander(crew, id) return AddBuilder(crew, id, 1, true) end

-- LC.QUEUE2 helpers (see PromoteNext below): a queued slot back to free, without a retry counted
local function ResetSlot(s)
    if s and s.state == "ordered" then s.state, s.owner, s.cls, s.defID = "free", nil, nil, nil end
end
local function DropNext(crew, c)
    if c.next then ResetSlot(c.next); c.next = nil end
end

local function FreeSlot(crew, s)
    if s.state == "free" or s.state == "dead" or s.state == "starter" or s.state == "far" then return end
    if s.frameID then crew.byFrame[s.frameID] = nil end
    if s.state ~= "ordered" then s.lost = true end      -- (it stood or was going up: a rebuild, not the lane's front -- ordered lanes)
    s.state, s.owner, s.frameID, s.cls, s.defID = "free", nil, nil, nil, nil
    s.retries = s.retries + 1
    if s.retries >= MAX_RETRIES then s.state = "dead" end
end

function LC.Release(crew, id)
    local c = crew.cons[id]
    if not c then return end
    if c.target and c.target.state == "ordered" then FreeSlot(crew, c.target) end
    DropNext(crew, c)
    crew.cons[id] = nil
    if crew.cmdr == id then crew.cmdr = nil end
end

function LC.IsBuilder(crew, id) return crew.cons[id] ~= nil end

-- Hand a builder to someone else for a while (LINE_CLICK_v2: the commander walks away from a raid) and take it
-- back.  While suspended the crew gives it no orders.  An item it had only ordered is given up; a frame it was
-- building is kept, and on Resume it goes back to finishing it (REPAIR) if the frame still stands.
function LC.Suspend(crew, id)
    local c = crew.cons[id]
    if not c or c.phase == "suspended" then return end
    DropNext(crew, c)
    if c.target and c.target.state == "ordered" then FreeSlot(crew, c.target); c.target = nil end
    c.phase, c.hold = "suspended", nil
end

function LC.Resume(crew, id)
    local c = crew.cons[id]
    if not c or c.phase ~= "suspended" then return end
    local s = c.target
    if s and s.state == "building" and s.frameID and Spring.GetUnitDefID(s.frameID) then
        Spring.GiveOrderToUnit(id, CMD_REPAIR, { s.frameID }, {})
        c.phase = "build"
    else
        if s then FreeSlot(crew, s) end
        c.target, c.phase = nil, "idle"
    end
end

-- --- Deciding what to build ---

-- BANDS RADAR_GAP: an own radar tower (finished or a frame) within r of (x, z), or a radar order of the crew not yet started there
local function RadarNear(crew, x, z, r)
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, Spring.GetMyTeamID()) or {}) do
        local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if d and (d.radarDistance or d.radarRadius or 0) >= 1000 and (d.isBuilding or d.isImmobile) then return true end
    end
    for sp in pairs(crew.radarSpots or {}) do
        if sp.state ~= "radar" and sp.state ~= "ordered" and sp.state ~= "building" then crew.radarSpots[sp] = nil
        elseif Dist(x, z, sp.wx, sp.wz) <= r then return true end
    end
    return false
end

local IssueBuild
-- BANDS RADAR_GAP: c builds a radar on a free nano spot of its strip in reach when no radar covers where it stands.  Checked at most every 3 s
-- per builder (one cylinder query).  Returns true if it ordered one.
function LC.BandRadar(crew, c, x, z, reach)
    local gap = BC("RADAR_GAP")
    if not gap or c.cmdr or not crew.defs.radar or crew.frame < (BC("RADAR_FROM") or 0) then return false end   -- (not the commander: its band is the start)
    if crew.frame - (c.radarCheckF or -1e9) < 90 then return false end
    c.radarCheckF = crew.frame
    if RadarNear(crew, x, z, gap) then
        local S, blind = BC("RADAR_SEE"), false
        if not S or RadarNear(crew, x, z, S.GAP) then return false end
        for k = 0, 7 do
            local px, pz = x + S.OUT * math.cos(k * math.pi / 4), z + S.OUT * math.sin(k * math.pi / 4)
            if px > 0 and pz > 0 and px < Game.mapSizeX and pz < Game.mapSizeZ and not RadarNear(crew, px, pz, S.COVER) then blind = true; break end
        end
        if not blind then return false end
        gap = S.GAP
    end
    local sp = LC.NearestSpot(c.lane.nanoSpots or {}, x, z, reach) or LC.NearestSpot(crew.L.nanos, x, z, reach)
    if not sp then return false end
    if IssueBuild(crew, c, sp, "radar") then
        crew.radarSpots = crew.radarSpots or {}
        crew.radarSpots[sp] = true
        crew.nRadarOrd = (crew.nRadarOrd or 0) + 1
        if BC("LOG") then
            Spring.Echo(string.format("[BND] %d:%02d radar #%d at (%d, %d), lane %d: none within %d", math.floor(crew.frame / 1800),
                math.floor(crew.frame / 30) % 60, crew.nRadarOrd, sp.wx, sp.wz, c.lane.id, gap))
        end
        return true
    end
    return false
end

-- BANDS AA: c builds a Thistle on a free nano spot in reach when none covers where it stands (LC.BandRadar's way).  Returns true if it ordered one
-- LOSS = { WINDOW_S, R, MAX, GAP } (2026-12-23, game n59: 176 enemy fighters against our 20, 25 T1 air cons shot down over the bands from 9:00 to 12:00, 7 Thistles in the whole base; a
-- fighter has 156 health and cannot hit a tower): each air con shot down within R of here in the last WINDOW_S allows one Thistle more (up to MAX), GAP apart instead of GAP of A
local CanBuild
function LC.BandAA(crew, c, x, z, reach)
    local A = BC("AA")
    if not A or c.cmdr or not crew.defs.aa or crew.frame < (A.FROM or 0) or crew.frame - (c.aaCheckF or -1e9) < 90 then return false end
    c.aaCheckF = crew.frame
    if not CanBuild(c.id, crew.defs.aa.id) then return false end
    local gap, max, lost = A.GAP, A.MAX, 0
    if A.LOSS and crew.airLost then
        for i = #crew.airLost, 1, -1 do
            local p = crew.airLost[i]
            if crew.frame - p.f > (A.LOSS.WINDOW_S or 180) * 30 then table.remove(crew.airLost, i)
            elseif Dist(x, z, p.x, p.z) <= (A.LOSS.R or 1200) then lost = lost + 1 end
        end
        if lost > 0 then gap, max = A.LOSS.GAP or 450, math.min(A.LOSS.MAX or 18, A.MAX + #crew.airLost) end
    end
    crew.aaSpots = crew.aaSpots or {}
    local n = #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), crew.defs.aa.id) or {})
    for sp in pairs(crew.aaSpots) do
        if sp.state ~= "aa" and sp.state ~= "ordered" and sp.state ~= "building" then crew.aaSpots[sp] = nil
        else
            if sp.state == "ordered" then n = n + 1 end
            if Dist(x, z, sp.wx, sp.wz) <= gap then return false end
        end
    end
    if n >= max then return false end
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, gap, Spring.GetMyTeamID()) or {}) do
        if Spring.GetUnitDefID(uid) == crew.defs.aa.id then return false end
    end
    local sp = LC.NearestSpot(c.lane.nanoSpots or {}, x, z, reach) or LC.NearestSpot(crew.L.nanos, x, z, reach)
    if not (sp and IssueBuild(crew, c, sp, "aa")) then return false end
    crew.aaSpots[sp] = true
    if BC("LOG") then
        Spring.Echo(string.format("[BND] %d:%02d Thistle #%d at (%d, %d), lane %d: none within %d%s", math.floor(crew.frame / 1800),
            math.floor(crew.frame / 30) % 60, n + 1, sp.wx, sp.wz, c.lane.id, gap, lost > 0 and string.format(" (%d air cons shot down near)", lost) or ""))
    end
    return true
end

-- BANDS EXPLOITER: can builder id build defID (cached per builder type)
local canBuildCache = {}
function CanBuild(id, defID)          -- (the local declared above LC.BandAA)
    local bd = Spring.GetUnitDefID(id)
    if not bd then return false end
    local key = bd * 100000 + defID
    local v = canBuildCache[key]
    if v == nil then
        v = false
        for _, o in ipairs((UnitDefs[bd] and UnitDefs[bd].buildOptions) or {}) do if o == defID then v = true; break end end
        canBuildCache[key] = v
    end
    return v
end

-- BANDS EXPLOITER: own Exploiters (standing, frames, or ordered and not started) within r of (x, z)
local function ExpNear(crew, x, z, r)
    local n, expID = 0, crew.defs.exp.id
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, Spring.GetMyTeamID()) or {}) do
        if Spring.GetUnitDefID(uid) == expID then n = n + 1 end
    end
    for sp in pairs(crew.expOrders or {}) do
        if sp.state ~= "ordered" or sp.defID ~= expID then crew.expOrders[sp] = nil
        elseif Dist(x, z, sp.wx, sp.wz) <= r then n = n + 1 end
    end
    return n
end

-- BANDS EXPLOITER: should the mex at (wx, wz) be an Exploiter.  Not before FROM (user 2026-12-21: "Don't build exploiters till 8 minutes it is way to
-- costly before then").  Then:
--   UNMATCHED: a threat area_defence cannot cover with its units AND its production (cover.uncoveredList) within THREAT_R of the cell, and fewer own
--     Exploiters near that threat than its gap needs: ceil(gap / VALUE), gap = need - have - production in metal value (user: "only make exploiters to
--     match the size of the raid ... you only need enough to fill the gap left by area defend").  (The first version read the count uncoveredNear --
--     standing units only, anywhere: 168 Exploiters in one game, 16:00 income 1667 vs 2667-2788.)
--   R: an armed enemy (or an unknown radar blip) within R of the cell and no own Exploiter within R of it yet.
local function ExpThreat(crew, wx, wz)
    local E = BC("EXPLOITER")
    if not E or crew.frame < (E.FROM or 0) then return false end
    if E.UNMATCHED ~= false then
        local mb = WG and WG.MetalBot
        local cv = mb and mb.cover
        if cv and cv.uncoveredList and (crew.frame - (cv.frame or crew.frame)) <= 150 then
            local tr = E.THREAT_R or 1500
            for _, t in ipairs(cv.uncoveredList) do
                if t.x and (t.gap or 0) > 0 and Dist(wx, wz, t.x, t.z) <= tr then
                    local want = math.ceil(t.gap / (E.VALUE or 800))
                    if ExpNear(crew, t.x, t.z, tr) < want then return true, "unmatched", want end
                end
            end
        end
    end
    local R = E.R or 600
    for _, eid in ipairs(Spring.GetUnitsInCylinder(wx, wz, R, Spring.ENEMY_UNITS or -4) or {}) do
        local ed = Spring.GetUnitDefID(eid)
        local d = ed and UnitDefs[ed]
        if not d or (d.weapons and #d.weapons > 0) then
            if ExpNear(crew, wx, wz, R) == 0 then return true, "enemy", 1 end
            return false
        end
    end
    return false
end

-- The def a slot of class cls is ordered as: a band mex is an Exploiter while the cell is under threat (BANDS EXPLOITER) and the builder can make one
local function DefFor(crew, c, s, cls)
    local d = crew.defs[cls]
    if cls == "mex" and s.band and crew.defs.exp and BC("EXPLOITER") and CanBuild(c.id, crew.defs.exp.id) then
        local hot, why, want = ExpThreat(crew, s.wx, s.wz)
        if hot then
            crew.nExp = (crew.nExp or 0) + 1
            crew.expOrders = crew.expOrders or {}
            crew.expOrders[s] = true          -- (counted by ExpNear until its frame is up; IssueBuild / QueueNext set s.state "ordered" next)
            if BC("LOG") then
                Spring.Echo(string.format("[BND] %d:%02d exploiter #%d (%s, want %d) at (%d, %d), lane %d", math.floor(crew.frame / 1800),
                    math.floor(crew.frame / 30) % 60, crew.nExp, why, want or 1, s.wx, s.wz, c.lane.id))
            end
            return crew.defs.exp
        end
    end
    return d
end

function IssueBuild(crew, c, s, cls)      -- (the local declared above LC.BandRadar)
    local d = DefFor(crew, c, s, cls)
    if not d then return false end
    local x, z = crew.BP.SnapToBuildGrid(d.id, s.wx, s.wz, 0)
    local y = Spring.GetGroundHeight(x, z) or 0
    if Spring.TestBuildOrder(d.id, x, y, z, 0) == 0 then return false end
    Spring.GiveOrderToUnit(c.id, -d.id, { x, y, z, 0 }, {})
    s.state, s.owner, s.cls, s.defID, s.orderFrame = "ordered", c.id, cls, d.id, crew.frame
    c.target, c.phase = s, "build"
    return true
end

-- LC.QUEUE2 (2026-12-15, user: "Make sure line cons have two things queued. So mex mex or wind wind ect just whatever is needed, so there is no
-- pause waiting for the next order"): once a con's frame is up, the nearest free slot in its reach is queued behind it (shift), as c.next; when
-- the frame finishes (or dies) c.next becomes the target at once, so the con never waits an order round trip between two items.  Only plain
-- slots (no nanos, no storage); not while the con has jobs or a hold, the line is paused or the cap is full.
LC.QUEUE2 = false
-- c's target is done: the queued item (if still ours) becomes the target; else idle.  Returns true if it promoted.
local function PromoteNext(crew, c)
    local n = c.next
    c.next = nil
    if n and n.state == "ordered" and n.owner == c.id and not c.hold and not (c.jobs and #c.jobs > 0) and not c.preempt then
        c.target, c.phase, n.orderFrame = n, "build", crew.frame
        crew.q2n = (crew.q2n or 0) + 1
        return true
    end
    ResetSlot(n)
    c.target, c.phase = nil, "idle"
    return false
end
LC.PromoteNext = PromoteNext

-- Free spots of `list` (slots or nano spots) within `reach` of (x, z): the nearest one.
local function Nearest(list, x, z, reach, wantLane)
    local best, bd = nil, math.huge
    for _, s in ipairs(list) do
        if s.state == "free" and (not wantLane or s.lane == wantLane) then
            local d = Dist(x, z, s.wx, s.wz)
            if d <= reach and d < bd then best, bd = s, d end
        end
    end
    return best
end
LC.NearestSpot = Nearest

-- ORDERED LANES (fields.lua, 2026-12-20): a lane with `ordered` has its slots in build order (slot.k = list index) and every slot names
-- the stop it is built from (slot.stop).  Its builder takes the first free slot in reach, at most ORDER_WINDOW past the first free one of
-- the lane (so it never fills the column it walks on before the one beside it), and walks to the first free slot's stop.
LC.ORDER_WINDOW = 4
LC.ORDERED_GUARD = nil    -- k: on an ordered lane a builder guards a leader with fewer than k guards (nil = each drops its own frames)
LC.ORDERED_GUARD_R = 600
LC.ORDERED_GUARD_STALL = nil   -- true: ORDERED_GUARD only while metal is stalled
local function FirstFree(lane)
    for _, s in ipairs(lane.slots) do if s.state == "free" then return s end end
    return nil
end
local function PickSlot(lane, x, z, reach)
    if not lane.ordered then return Nearest(lane.slots, x, z, reach) end
    -- BANDS: only a cell at least BEHIND in front of the builder (b-z): never the column it stands on
    local minBz
    if lane.band then
        local _, cbz = LC.ToB(lane.L, x, z)
        minBz = cbz + BC("BEHIND")
    end
    -- the window counts from the lane's FRONT (the first free slot never built): a lost one behind it (raided, s.lost) is rebuilt by a builder
    -- in reach of it but does not hold the lane (2026-12-20, real game: 18 field cons walked to one lost square and nothing else could be placed)
    local first
    for _, s in ipairs(lane.slots) do
        if s.state == "free" then
            if not s.lost then first = first or s.k end
            if first and s.k > first + LC.ORDER_WINDOW then return nil end
            if Dist(x, z, s.wx, s.wz) <= reach and (not minBz or s.bz >= minBz) then return s end
        end
    end
    return nil
end
LC.PickSlot, LC.FirstFree = PickSlot, FirstFree
-- crew.slotKind (optional, fields.lua): function(crew, c, slot) -> "nano" or nil; a "nano" slot gets a nano instead of a mex / wind

-- Wind or mex for the next slot?  Returns true for wind, plus a short reason for the log.
--   * energy stalled / draining: bank under WIND_LOW_FRAC, or utilisation over WIND_U      -> wind
--   * energy income already spoken for (pull > WIND_PULL_RATIO x income) with the bank under WIND_BANK_OK -> wind
--     (the old rule waited for the stall; the pull test sees it coming, and uses smoothed flows)
--   * metal floating (bank over WIND_METAL_FLOAT) and energy not spare                       -> wind
--     (a mex adds metal the bot is not spending; energy is what its spending lacks)
--   * otherwise mex.  Energy spare = bank over WIND_BANK_RICH and pull under income.
-- LC.WIND_RULE = "tandem" (opener study 2026-11-27; nil = the rule below): wind when energy is the scarcer resource against what the builders
-- pull, counting the slots already ordered / being built as if they stood and the bank spread over WIND_TAU s:
--   metal  (income + MEX_YIELD x mexes on the way + bank / TAU) / pull     energy (income + WIND_E x winds on the way - upkeep + bank / TAU) / pull
-- The bank-fraction rule reads the lab's con draw (74 E/s) as an energy stall and built 4 winds per mex in a cons-on-repeat opener (eco_sim).
LC.WIND_RULE = nil
LC.WIND_TAU = 60
LC.WIND_FLOAT = nil      -- { S, TAU, FROM }: see TandemWantWind
LC.MEX_YIELD = 2.37      -- T1 mex on a metal map (Full Metal Plate); the rule only compares the two ratios, so it is not sensitive to it
LC.WIND_E = 25
LC.WIND_SPILL = nil      -- a fraction: no wind while the energy bank is over it and income is above pull (the energy is spilling, not short)
LC.WIND_SPILL_STORE = nil   -- ... only with more energy storage than this (2026-12-20: the opening's ~1.3k bank is full and still nothing -- one nano
                            -- frame pulls 3200 E; the spill rule there gave the field cons a 41% energy stall at 1:30-2:00, eco_sim)
local function TandemWantWind(crew, res)
    if LC.WIND_SPILL and (res.energyStorage or 0) > (LC.WIND_SPILL_STORE or 0) and res.energy / res.energyStorage >= LC.WIND_SPILL
       and (res.energyIncomeS or res.energyIncome or 0) > (res.energyPullS or res.energyPull or 0) then
        return false, "tandem-spill"
    end
    local pm, pw = 0, 0
    for _, c in pairs(crew.cons) do
        for _, s in ipairs({ c.target or false, c.next or false }) do
            if s and (s.state == "ordered" or s.state == "building") then
                if s.cls == "mex" then pm = pm + 1 elseif s.cls == "wind" then pw = pw + 1 end
            end
        end
    end
    local tau = LC.WIND_TAU
    -- LC.WIND_FLOAT = { S, TAU, FROM } (user 2026-12-24: "Lower the value to place a mex when metal is floating ... Just weigh the bank based on incom"): over S seconds of
    -- metal income banked, both banks count over TAU s, so 15 s of metal against 2 s of energy asks for wind.  From frame FROM (the start bank is not a float)
    local WF = LC.WIND_FLOAT
    if WF and (crew.frame or 0) >= (WF.FROM or 0) and (res.metal or 0) > (WF.S or 5) * math.max(res.metalIncomeS or res.metalIncome or 0, 1) then tau = WF.TAU or 20 end
    local sm = (res.metalIncomeS or res.metalIncome or 0) + LC.MEX_YIELD * pm + (res.metal or 0) / tau
    local se = (res.energyIncomeS or res.energyIncome or 0) + LC.WIND_E * pw - 3 * pm + (res.energy or 0) / tau
    local rm = sm / math.max(res.metalPullS or res.metalPull or 0, 1)
    local ePullT = res.energyPullS or res.energyPull or 0
    -- LC.WIND_E_BIAS = { untilF, mult } (BANDS, user 2026-12-21: "test over building energy a tiny bit so the nanos can go up faster ... mexs and wind need
    -- much less energy so when swapping to building a nano energy stalls"): before untilF energy demand counts mult times
    local EB = LC.WIND_E_BIAS
    if EB and (crew.frame or 0) < (EB.untilF or 0) then ePullT = ePullT * (EB.mult or 1) end
    local re = se / math.max(ePullT, 1)
    if re < rm then return true, "tandem-e" end
    return false, "tandem-m"
end

-- LC.QUEUE2: queue the next slot behind the frame c is building (see PromoteNext)
local function QueueNext(crew, c, res)
    if c.next or c.hold or c.preempt or (c.jobs and #c.jobs > 0) or LC.PAUSED or LC.CAP_FULL then return end
    local x, _, z = Spring.GetUnitPosition(c.id)
    if not x then return end
    local s = PickSlot(c.lane, x, z, ReachOf(c.id))
    if not s or s.reserve == "estor" then return end
    if NeedsCover(crew, c, s) then return end          -- (COVER_MIN: not queued -- the con decides again when this frame is done, and places the nano)
    local wantWind = LC.WantWind(crew, res)
    local order = wantWind and { "wind", "mex" } or { "mex", "wind" }
    if crew.slotKind and crew.slotKind(crew, c, s) == "nano" then order = { "nano" } end      -- (fields: the nano rule)
    for _, cls in ipairs(order) do
        local d = DefFor(crew, c, s, cls)
        if d then
            local bx, bz = crew.BP.SnapToBuildGrid(d.id, s.wx, s.wz, 0)
            local by = Spring.GetGroundHeight(bx, bz) or 0
            if Spring.TestBuildOrder(d.id, bx, by, bz, 0) ~= 0 then
                Spring.GiveOrderToUnit(c.id, -d.id, { bx, by, bz, 0 }, { "shift" })
                s.state, s.owner, s.cls, s.defID, s.orderFrame = "ordered", c.id, cls, d.id, crew.frame
                c.next = s
                CountBare(crew, c, s)
                return
            end
        end
    end
end

function LC.WantWind(crew, res)
    if LC.WIND_RULE == "tandem" then return TandemWantWind(crew, res) end
    local um, ue = crew.BP.Utilization(res)
    local eStore = (res.energyStorage and res.energyStorage > 0) and res.energyStorage or 1
    local mStore = (res.metalStorage and res.metalStorage > 0) and res.metalStorage or 1
    local eFrac, mFrac = res.energy / eStore, res.metal / mStore
    local eInc = math.max(res.energyIncomeS or res.energyIncome or 0, 1)
    local ePull = res.energyPullS or res.energyPull or 0
    local ratio = ePull / eInc
    if eFrac < LC.WIND_LOW_FRAC or ue > LC.WIND_U then return true, "stall" end
    if ratio > LC.WIND_PULL_RATIO and eFrac < LC.WIND_BANK_OK then return true, "pull" end
    local spare = eFrac > LC.WIND_BANK_RICH and ratio < 1
    -- Float = a bank that is growing, i.e. income above pull (the opening bank with pull above income is not float).
    local mInc, mPull = res.metalIncomeS or res.metalIncome or 0, res.metalPullS or res.metalPull or 0
    if mFrac > LC.WIND_METAL_FLOAT and mInc > mPull and not spare then return true, "float" end
    return false, "mex"
end

-- True while the line has fewer nanos than the floor (one per SLOTS_PER_NANO finished slots).
function LC.NanoFloorShort(crew)
    local finished = crew.nMex + crew.nWind + crew.nEstor
    return crew.nNano < math.max(LC.MIN_NANOS or 0, math.floor(finished / LC.SLOTS_PER_NANO))
end

-- Energy stall: energy is the more pressed resource and either at its limit or nearly empty.
local function EnergyStalled(crew, res)
    local um, ue = crew.BP.Utilization(res)
    local eFrac = (res.energyStorage and res.energyStorage > 0) and res.energy / res.energyStorage or 1
    return ue > um and (ue > LC.WIND_U or eFrac < LC.WIND_LOW_FRAC)
end

-- While energy stalls, more build power cannot be spent (the stall caps every build) -- the cure is wind.  So the
-- line's nanos in reach of a wind being built all go onto it (above the lab guard, below hand-offs).
local function FocusNanosOnWind(crew, res)
    local NANO = crew.BP.NANO
    if not (NANO and crew.BP.NanosInRange) or not EnergyStalled(crew, res) then return end
    for fid, s in pairs(crew.byFrame) do
        if s.cls == "wind" and s.state == "building" and Spring.GetUnitDefID(fid) then
            local x, _, z = Spring.GetUnitPosition(fid)
            if x then
                for _, n in ipairs(crew.BP.NanosInRange(x, z) or {}) do NANO.Assist(NANO.PRIO.CLEAR, n, fid) end
            end
        end
    end
end

-- The builder that started the item it is on (a leader), nearest first: on the con's own lane, or (anyLane) on any other lane that still has slots.
-- The con guards it (follows it and assists what it builds; the engine's normal way to help another builder).  Returns true if it did.
-- maxGuards / maxDist (optional, LC.ORDERED_GUARD): only a leader with fewer guards than that, within that distance
function LC.GuardLeader(crew, c, anyLane, maxGuards, maxDist)
    local x, _, z = Spring.GetUnitPosition(c.id)
    if not x then return false end
    local guards
    if maxGuards then
        guards = {}
        for _, o in pairs(crew.cons) do if o.guard then guards[o.guard] = (guards[o.guard] or 0) + 1 end end
    end
    local lead, bd = nil, maxDist or math.huge
    for _, o in pairs(crew.cons) do
        local t = o ~= c and not o.cmdr and (anyLane or o.lane.id == c.lane.id) and not o.guard and o.phase == "build" and o.target
        if t and guards and (guards[o.id] or 0) >= maxGuards then t = nil end
        if t and t.owner == o.id and (t.state == "ordered" or t.state == "building") and Spring.GetUnitDefID(o.id) then
            local ox, _, oz = Spring.GetUnitPosition(o.id)
            local d = ox and Dist(x, z, ox, oz) or 0
            if d < bd then lead, bd = o, d end
        end
    end
    if not lead then return false end
    Spring.GiveOrderToUnit(c.id, CMD_GUARD, { lead.id }, {})
    c.guard, c.guardSince, c.idleLead, c.phase = lead.id, crew.frame, nil, "guard"
    return true
end

-- BANDS: the nano interrupt.  A band con builds a nano on the strip beside it (the spot nearest it, in reach: no walk) when the crew's
-- budget has a nano to spare (BandBudget: metal is not all being spent) and fewer than REACH_MAX nanos reach the cell it builds next.
-- Can builder c place slot t from (x, z)?  In reach; on a band also at least BEHIND in front of it.
function LC.CanBuildFrom(c, t, x, z)
    if Dist(x, z, t.wx, t.wz) > ReachOf(c.id) - 24 then return false end
    if c.lane.band then
        local _, cbz = LC.ToB(c.lane.L, x, z)
        return t.bz >= cbz + BC("BEHIND")
    end
    return true
end

-- BANDS: finish before starting (study 2026-12-20_how_to_build_the_opening).  A band nano frame going up in reach of a band builder
-- gets its help (REPAIR) before that builder starts a cell of its own, at most HELP_MAX helpers a frame.  The commander cannot start a
-- nano but can help one (eco_sim bnd3: 1 nano at 4:00 against NEEDS' 6 -- each band nano was one con alone, ~62 s).
function LC.BandHelp(crew, c, x, z, reach)
    if (BC("HELP_MAX") or 0) <= 0 then return false end
    local helpers = {}
    for _, o in pairs(crew.cons) do if o.helpFrame then helpers[o.helpFrame] = (helpers[o.helpFrame] or 0) + 1 end end
    local best, bd = nil, math.huge
    for _, s in ipairs(c.lane.nanoSpots or {}) do
        if s.state == "building" and s.frameID and s.owner ~= c.id and (helpers[s.frameID] or 0) < BC("HELP_MAX") then
            local d = Dist(x, z, s.wx, s.wz)
            if d <= reach + 8 and d < bd then best, bd = s, d end
        end
    end
    if not best or not Spring.GetUnitDefID(best.frameID) then return false end
    Spring.GiveOrderToUnit(c.id, CMD_REPAIR, { best.frameID }, {})
    c.helpFrame, c.phase, c.helpSince = best.frameID, "bandhelp", crew.frame
    crew.bandHelps = (crew.bandHelps or 0) + 1
    if c.cmdr then crew.bandCmdrHelps = (crew.bandCmdrHelps or 0) + 1 end
    return true
end

-- BANDS: where a new nano goes (user 2026-12-21: "cover as much open build area as possible but you still don't want to con to walk at all ...
-- also want to place it in range of at least 1 nano if possible"): among the free strip spots in the con's reach (no walk), those within NANO_R of
-- a standing or rising nano first (the nanos chain: each new one is helped and helps); then the most free band cells within NANO_R; then the nearest.
-- (Geometry: the middle columns of two strips are 464 apart, past a nano's ~424 reach; the columns facing each other across a band are 368 apart.)
-- must (optional): only spots whose nano reaches this cell (COVER_MIN)
function LC.BandNanoSpot(crew, c, x, z, reach, must)
    local R2 = BC("NANO_R") ^ 2
    -- (user 2026-12-21: "Let cons walk a little bit to place a nano in range.  I think it is better to walk a little and place a nano in range than to
    -- place one out of range"): spots up to NANO_WALK past the con's reach count too; a chained spot first, then the least walk, then the most cover
    local walkMax = BC("NANO_WALK") or 0
    local best, bChain, bCover, bD, bWalk
    for _, sp in ipairs(c.lane.nanoSpots or {}) do
        if sp.state == "free" and (not must or (sp.wx - must.wx) ^ 2 + (sp.wz - must.wz) ^ 2 <= R2) then
            local d = Dist(x, z, sp.wx, sp.wz)
            local walk = math.max(0, d - reach)
            if walk <= walkMax then
                local chain = #(crew.BP.NanosInRange and crew.BP.NanosInRange(sp.wx, sp.wz) or {}) > 0
                if not chain then
                    for _, o in ipairs(crew.L.nanos) do
                        if o.band and (o.state == "ordered" or o.state == "building") and (o.wx - sp.wx) ^ 2 + (o.wz - sp.wz) ^ 2 <= R2 then chain = true; break end
                    end
                end
                local cover = 0
                for _, s in ipairs(crew.L.slots) do
                    if s.state == "free" and (s.wx - sp.wx) ^ 2 + (s.wz - sp.wz) ^ 2 <= R2 then cover = cover + 1 end
                end
                local wb = math.ceil(walk / 32)       -- (walk in steps of 32: a few elmos do not beat cover)
                local better
                if not best then better = true
                elseif chain ~= bChain then better = chain
                elseif wb ~= bWalk then better = wb < bWalk
                elseif cover ~= bCover then better = cover > bCover
                else better = d < bD end
                if better then best, bChain, bCover, bD, bWalk = sp, chain, cover, d, wb end
            end
        end
    end
    if best then
        crew.bandChained = (crew.bandChained or 0) + (bChain and 1 or 0)
        if (bWalk or 0) > 0 then crew.bandNanoWalks = (crew.bandNanoWalks or 0) + 1 end
    end
    return best, bCover
end

local function GuardNano(crew, c, x, z, reach)
    local G = BC("GUARD_NANOS")
    if not G or c.cmdr or (crew.frame or 0) > (G.UNTIL or 1e12) or crew.bandStall then return false end
    local mb = WG and WG.MetalBot
    local S0 = crew.L.strips and crew.L.strips[BC("X_S0")]
    if not (mb and mb.threats and #mb.threats > 0 and S0) then return false end
    local lx, lz = LC.World(crew.L, 64, 64)                        -- (lab #1)
    local near = false
    for _, t in ipairs(mb.threats) do if t.x and t.channel ~= "air" and Dist(lx, lz, t.x, t.z) <= G.SEEN_R then near = true end end
    if not near then return false end
    local have, best, bd = 0, nil, nil
    for _, sp in ipairs(S0.spots) do
        local d = Dist(lx, lz, sp.wx, sp.wz)
        if d <= G.R then
            if sp.state == "ordered" or sp.state == "building" then return false end
            if sp.state == "nano" then have = have + 1
            elseif sp.state == "free" and Dist(x, z, sp.wx, sp.wz) <= reach + G.WALK and (not bd or d < bd) then best, bd = sp, d end
        end
    end
    if have >= G.N or not best then return false end
    if not IssueBuild(crew, c, best, "nano") then best.state = "dead"; return false end
    crew.guardNanos = (crew.guardNanos or 0) + 1
    Spring.Echo(string.format("[BND] %d:%02d guard nano %d at (%d, %d), %d from the lab, by con %d (%d cover it)", math.floor(crew.frame / 1800),
        math.floor(crew.frame / 30) % 60, crew.guardNanos, best.wx, best.wz, bd, c.id, have))
    return true
end

-- The two ends of the build power (edge_guard.lua): per side (+1 / -1 from the start strip) the outermost band nano that stands or goes up, the front one
-- of its strip, and the unit vector (ox, oz) pointing out along the bands.  nil while the start strip has no nano.
function LC.BandEdges(crew)
    local X0 = BC("X_S0")
    local base, out = nil, {}
    for _, o in ipairs(crew.L.nanos) do
        if o.band and (o.state == "building" or o.state == "nano") then
            local d = o.bx - X0
            local side = d > 60 and 1 or d < -60 and -1 or 0            -- (a strip is 2 nanos wide: the start strip itself is no side)
            if side == 0 then
                if not base or o.m < base.m then base = o end
            else
                local e = out[side]
                if not e or math.abs(d) > e.d + 60 or (math.abs(d) > e.d - 60 and o.m < e.m) then out[side] = { d = math.abs(d), m = o.m, x = o.wx, z = o.wz } end
            end
        end
    end
    if not base then return nil end
    for _, side in ipairs({ 1, -1 }) do
        local e = out[side]
        if e then
            local dx, dz = e.x - base.wx, e.z - base.wz
            local l = math.max(1, math.sqrt(dx * dx + dz * dz))
            e.ox, e.oz = dx / l, dz / l
        end
    end
    if not (out[1] or out[-1]) then out[1] = { x = base.wx, z = base.wz, ox = 0, oz = 0 } end
    return out
end

-- FRONTS: the nanos a new front begins with, in order; true while the con is given one
local function LeadNano(crew, c)
    local lead = c.lane.lead
    if not lead or c.cmdr or crew.bandStall then return false end
    for i, sp in ipairs(lead) do
        if sp.state == "free" then
            if IssueBuild(crew, c, sp, "nano") then crew.leadNanos = (crew.leadNanos or 0) + 1; return true end
            sp.state = "dead"
        end
    end
    c.lane.lead = nil
    return false
end
LC.LeadNano = LeadNano

-- FRONT_NANO: the front of the strip beside c, chained from the last strip, before the band's cells go on
local function FrontNano(crew, c, x, z, reach)
    local F = BC("FRONT_NANO")
    local spots = c.lane.nanoSpots
    local S0 = crew.L.strips and crew.L.strips[BC("X_S0")]
    if not (F and spots and S0) or spots == S0.spots or c.cmdr or crew.bandStall then return false end
    local r = crew.lastRes
    if ((r and (r.metalIncomeS or r.metalIncome)) or 0) < (F.INC or 0) or NanoPaced(crew) then return false end
    local R2, have, best, bOut = 420 ^ 2, 0, nil, nil
    for _, sp in ipairs(spots) do
        if sp.m >= (F.ROWS or 2) then break end                    -- (spots are made front row first)
        if sp.state == "ordered" or sp.state == "building" or sp.state == "nano" then have = have + 1 end
    end
    if have >= (F.N or 1) then return false end
    for _, sp in ipairs(spots) do
        if sp.m >= (F.ROWS or 2) then break end
        if sp.state == "free" and Dist(x, z, sp.wx, sp.wz) <= reach + (F.WALK or 0) then
            local out = math.abs(sp.bx - BC("X_S0")) - 8 * sp.m
            if not bOut or out > bOut then
                for _, o in ipairs(crew.L.nanos) do
                    if o.band and (o.state == "ordered" or o.state == "building" or o.state == "nano") and (o.wx - sp.wx) ^ 2 + (o.wz - sp.wz) ^ 2 <= R2 then
                        best, bOut = sp, out; break
                    end
                end
            end
        end
    end
    if not best then return false end
    if not IssueBuild(crew, c, best, "nano") then best.state = "dead"; return false end
    crew.frontNanos = (crew.frontNanos or 0) + 1
    Spring.Echo(string.format("[BND] %d:%02d front nano %d at (%d, %d) by con %d (lane %d, %s)", math.floor(crew.frame / 1800),
        math.floor(crew.frame / 30) % 60, crew.frontNanos, best.wx, best.wz, c.id, c.lane.id, c.lane.name or ""))
    return true
end

function LC.BandNano(crew, c, x, z, reach, slot)
    if GuardNano(crew, c, x, z, reach) then return true end
    -- EARLY_FOCUS = n (user 2026-12-21: "I do want to Concentrate the first few nanos"): the first n band nanos go on strip S0 (beside lab #1 and the
    -- commander, where the first lanes meet), front spots first, whatever the budget says, one going up at a time; only the cons beside S0 build them
    local nf = BC("EARLY_FOCUS")
    local S0 = crew.L.strips and crew.L.strips[BC("X_S0")]
    -- (only the cons beside S0; the others keep the normal rule meanwhile -- eco_sim bndG2n: holding every con until the focus nanos stood left the bank at
    -- 730-980 at 4-5 min)
    if nf and nf > 0 and (crew.bandFocus or 0) < nf and S0 and c.lane.nanoSpots == S0.spots and LC.BandFocus(crew, c, x, z, reach, S0, nf) then
        return true
    end
    if nf and nf > 0 and BC("FIRST_COVER") and (crew.bandFocus or 0) == 0 then return false end      -- (the first band nano is the focus rule's, the budget waits for it)
    if FrontNano(crew, c, x, z, reach) then return true end
    local t = slot or FirstFree(c.lane)
    if NeedsCover(crew, c, t) and LC.BandNanoNormal(crew, c, x, z, reach, t, t) then
        crew.bandCoverNanos = (crew.bandCoverNanos or 0) + 1
        return true
    end
    if (crew.bandTokens or 0) <= 0 or (BC("NANO_PACE") and NanoPaced(crew)) then return false end
    if crew.bandEligible and not crew.bandEligible[c.id] then return false end     -- (SPREAD: the least-covered cons first)
    return LC.BandNanoNormal(crew, c, x, z, reach, slot)
end

function LC.BandFocus(crew, c, x, z, reach, S0, nf)
    do
        -- (eco_sim bndF2n: focus nanos at 1:21 on ~7 m/s stalled energy 26% of 0-2 min, and beside lab #1 their BP went 36% to army; so not before
        -- EARLY_FOCUS_INC m/s, and only on S0 spots out of lab #1's reach)
        local inc = crew.lastRes and (crew.lastRes.metalIncomeS or crew.lastRes.metalIncome) or 0
        if inc < (BC("EARLY_FOCUS_INC") or 0) or NanoPaced(crew) then return false end
        for _, s in ipairs(S0.spots) do if s.state == "ordered" or s.state == "building" then return false end end
        -- the spot: the band rule's (chained first, the least walk, the most free cells covered) on S0 -- not the front (eco_sim bndF: front spots stand
        -- beside lab #1, the starter and the held lab cells, nothing to build; 12:00 income 609 against 1278)
        local lx, lz = LC.World(crew.L, 64, 64)                        -- (lab #1, the line_com starter's corlab)
        local keep = {}
        for _, sp in ipairs(S0.spots) do
            if sp.state == "free" and (sp.wx - lx) ^ 2 + (sp.wz - lz) ^ 2 < (BC("EARLY_FOCUS_LAB_R") or 0) ^ 2 then keep[#keep + 1] = sp; sp.state = "focusskip" end
        end
        local best
        local FC = (crew.bandFocus or 0) == 0 and BC("FIRST_COVER")
        if FC then
            local R2, bn, bd = BC("NANO_R") ^ 2, 0, 0
            for _, sp in ipairs(S0.spots) do
                local d = Dist(x, z, sp.wx, sp.wz)
                if sp.state == "free" and d <= reach + (FC.WALK or 0) then
                    local n = 0
                    for _, s in ipairs(crew.L.slots) do
                        if s.state == "free" and s.col < FC.COLS and (s.wx - sp.wx) ^ 2 + (s.wz - sp.wz) ^ 2 <= R2 then n = n + 1 end
                    end
                    if n > bn or (n == bn and best and d < bd) then best, bn, bd = sp, n, d end
                end
            end
        end
        best = best or LC.BandNanoSpot(crew, c, x, z, reach)
        for _, sp in ipairs(keep) do sp.state = "free" end
        if not best then return false end
        if IssueBuild(crew, c, best, "nano") then
            crew.bandNanos = (crew.bandNanos or 0) + 1
            crew.bandFocus = (crew.bandFocus or 0) + 1
            crew.focusSpots = crew.focusSpots or {}
            crew.focusSpots[#crew.focusSpots + 1] = best
            if BC("LOG") then
                Spring.Echo(string.format("[BND] %d:%02d early nano %d of %d on S0 by con %d (lane %d) at (%d, %d)", math.floor(crew.frame / 1800),
                    math.floor(crew.frame / 30) % 60, crew.bandFocus, nf, c.id, c.lane.id, best.wx, best.wz))
            end
            return true
        end
        best.state = "dead"
        return false
    end
end

-- EARLY_FOCUS_ECO (user 2026-12-21: "You want them next to the lab you would just manually have them build eco.  You want the ability to make army if
-- needed but still focus on eco"): every second a focus nano not on an eco frame is put on the nearest band mex / wind / storage frame going up in its
-- reach (nano_broker FOCUS); with none in reach it is left to the default (the lab).  The broker's army priority (ARMY, RAID_FOCUS) beats FOCUS.
function LC.DirectFocus(crew)
    local NANO = crew.BP and crew.BP.NANO
    local all = BC("FOCUS_ALL_INC") and ((crew.lastRes and (crew.lastRes.metalIncomeS or crew.lastRes.metalIncome)) or 0) < BC("FOCUS_ALL_INC")
    if not (NANO and NANO.Assist and (crew.focusSpots or all)) then return end
    local frames = {}
    for fid, s in pairs(crew.byFrame) do
        if s.kind == "slot" and (s.cls == "mex" or s.cls == "wind" or s.cls == "estor") and Spring.GetUnitDefID(fid) and Spring.GetUnitIsBeingBuilt(fid) then
            crew.frameSeen = crew.frameSeen or {}
            crew.frameSeen[fid] = crew.frameSeen[fid] or crew.frame
            local old = all and BC("FOCUS_OLD_S") and crew.frame - crew.frameSeen[fid] >= BC("FOCUS_OLD_S") * 30
            frames[#frames + 1] = { id = fid, x = s.wx, z = s.wz, old = old }
        elseif all and s.kind == "nano" and Spring.GetUnitDefID(fid) and Spring.GetUnitIsBeingBuilt(fid) then
            frames[#frames + 1] = { id = fid, x = s.wx, z = s.wz }
        end
    end
    if #frames == 0 then return end
    local eco = {}
    for _, f in ipairs(frames) do eco[f.id] = true end
    local R2 = (BC("NANO_R") + 24) ^ 2
    local list = crew.focusSpots or {}
    if all then                      -- (few nanos stand below FOCUS_ALL_INC: the starter's and the first band nanos)
        list = {}
        local nd = UnitDefNames and UnitDefNames.cornanotc
        for _, id in ipairs(nd and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), { nd.id }) or {}) do
            local x, _, z = Spring.GetUnitPosition(id)
            if x then list[#list + 1] = { unitID = id, wx = x, wz = z } end
        end
    end
    for _, sp in ipairs(list) do
        local id = sp.unitID
        if id and Spring.GetUnitDefID(id) and not Spring.GetUnitIsBeingBuilt(id) then
            local cur = Spring.GetUnitIsBuilding(id)
            if not (cur and eco[cur]) then
                local best, bd
                for _, f in ipairs(frames) do
                    local d = (f.x - sp.wx) ^ 2 + (f.z - sp.wz) ^ 2
                    if d <= R2 then
                        if f.old then d = d - 1e9 end
                        if not bd or d < bd then best, bd = f.id, d end
                    end
                end
                if best and NANO.Assist(NANO.PRIO.FOCUS, id, best) then crew.focusDirected = (crew.focusDirected or 0) + 1 end
            end
        end
    end
end

function LC.BandNanoNormal(crew, c, x, z, reach, slot, must)
    local t = slot or FirstFree(c.lane)
    if not t then return false end
    local cover = BandCover(crew, t.wx, t.wz)
    if cover >= BC("REACH_MAX") then return false end
    local sp = LC.BandNanoSpot(crew, c, x, z, reach, must)
    if not sp then return false end
    if IssueBuild(crew, c, sp, "nano") then
        crew.bandTokens = (crew.bandTokens or 0) - 1
        crew.bandNanos = (crew.bandNanos or 0) + 1
        if BC("LOG") then
            Spring.Echo(string.format("[BND] %d:%02d con %d (lane %d) nano at (%d, %d): %d in reach of its next cell, budget %d of %d (surplus %.0f)",
                math.floor(crew.frame / 1800), math.floor(crew.frame / 30) % 60, c.id, c.lane.id, sp.wx, sp.wz, cover,
                crew.bandTokens, crew.bandAllow or 0, crew.bandSurplus or 0))
        end
        return true
    end
    sp.state = "dead"
    return false
end

-- Next job for an idle builder standing at (x, z).  Returns true if it ordered a build.
local function Decide(crew, c, res)
    local x, _, z = Spring.GetUnitPosition(c.id)
    if not x then return false end
    local reach = ReachOf(c.id)
    local um, ue = crew.BP.Utilization(res)
    local U = crew.BP.BALANCE_BP_U or 0.8
    local slot = PickSlot(c.lane, x, z, reach)

    -- Build power: neither resource under pressure -> money goes unspent, so spend capacity is short.
    -- Only the nano lane can reach the nano column; the commander cannot build nanos at all.
    -- Floor: one nano per SLOTS_PER_NANO finished slots, so there is always build power in range of the line.
    -- Above the floor, nanos follow the utilisation rule (an energy stall means energy is short, not build power).
    local belowFloor = LC.NanoFloorShort(crew)
    -- LC.NANO_CAP = { max, until }: until that frame the line holds at most `max` nanos (every nano is 230 metal of army not built)
    local capped = LC.NANO_CAP and crew.frame < (LC.NANO_CAP.untilF or 0) and crew.nNano >= LC.NANO_CAP.max
    if c.lane.nano and not c.cmdr and not capped and (belowFloor or (um < U and ue < U)) then
        local sp = Nearest(crew.L.nanos, x, z, reach)
        if sp then
            if IssueBuild(crew, c, sp, "nano") then return true end
            sp.state = "dead"
            return Decide(crew, c, res)
        end
    end

    -- Lanes shared by several builders (LC.LANE_CONS > 1): the builder that STARTED an item is its leader; the others GUARD it (they follow it and
    -- assist whatever it builds, the engine's normal way to help another builder) instead of each picking a slot of its own.  A mate that is
    -- not building anything for a moment keeps its guards for 2 s; after that they pick their own slots (and one of them leads).
    if (LC.LANE_CONS[c.lane.id] or 1) > 1 and not c.lane.ordered and LC.GuardLeader(crew, c, false) then return true end   -- (ordered lanes: each builder drops its own frames)
    -- LC.ORDERED_GUARD = k (2026-12-20, study how_to_build_the_opening: field mexes took 19 s median against the line's 7 -- every frame had one
    -- con): on an ordered lane a builder guards the nearest leader within ORDERED_GUARD_R that has fewer than k guards, else drops its own frames
    -- ORDERED_GUARD_STALL: only while metal is stalled (then metal, not frames dropped, is the limit; floating, every con drops its own)
    local guardOK = LC.ORDERED_GUARD and c.lane.ordered
    if guardOK and LC.ORDERED_GUARD_STALL and res and crew.BP.Utilization then
        local umG = crew.BP.Utilization(res)
        local mFracG = (res.metalStorage and res.metalStorage > 0) and res.metal / res.metalStorage or 0
        guardOK = umG > 0.9 and mFracG < 0.2
    end
    if guardOK and LC.GuardLeader(crew, c, false, LC.ORDERED_GUARD, LC.ORDERED_GUARD_R or 600) then return true end

    if c.lane.band and LC.BandHelp(crew, c, x, z, reach) then return true end                          -- BANDS: help a nano frame in reach first
    if c.lane.band and LC.BandRadar(crew, c, x, z, reach) then return true end                         -- BANDS: a radar where none covers
    if c.lane.band and LC.BandAA(crew, c, x, z, reach) then return true end                            -- BANDS: a Thistle where none covers
    if c.lane.band and not c.cmdr and LC.BandNano(crew, c, x, z, reach, slot) then return true end     -- BANDS: the nano interrupt
    if slot and slot.reserve == "estor" then
        if IssueBuild(crew, c, slot, "estor") then return true end
        slot.reserve = nil                 -- storage cannot go here: an ordinary slot after all
    end
    if slot and crew.slotKind and crew.slotKind(crew, c, slot) == "nano" and IssueBuild(crew, c, slot, "nano") then return true end   -- (fields)
    if slot then
        -- Mex or wind: see LC.WantWind.  (Utilisation alone sits at ~0.99 in a stall and never clears 1.0, which is why
        -- the old rule left every slot a mex with the energy bank at 3-4%; WantWind also reads pull vs income and the
        -- metal float.)
        local wantWind, why = LC.WantWind(crew, res)
        if why ~= crew.lastWhy then
            crew.lastWhy = why
            Spring.Echo(string.format("[LN] %d:%02d slot choice -> %s (%s): energy %.0f%% inc %.0f pull %.0f | metal %.0f%% inc %.1f pull %.1f",
                math.floor(crew.frame / 1800), math.floor(crew.frame / 30) % 60, wantWind and "wind" or "mex", why,
                100 * res.energy / math.max(res.energyStorage or 1, 1), res.energyIncomeS or res.energyIncome or 0,
                res.energyPullS or res.energyPull or 0, 100 * res.metal / math.max(res.metalStorage or 1, 1),
                res.metalIncomeS or res.metalIncome or 0, res.metalPullS or res.metalPull or 0))
        end
        local first, second = "mex", "wind"
        if wantWind then first, second = "wind", "mex" end
        if IssueBuild(crew, c, slot, first) or IssueBuild(crew, c, slot, second) then CountBare(crew, c, slot); return true end
        slot.state = "dead"            -- blocked terrain: never offer it again
        return Decide(crew, c, res)
    end
    return false
end

-- The first stop (outward from the centre) with something free in reach of it for this builder.
local function NextStop(crew, c)
    local reach = ReachOf(c.id)
    local x, _, z = Spring.GetUnitPosition(c.id)
    if c.lane.ordered then              -- ORDERED LANES: the first free slot's own stop (back too: a lost square is rebuilt)
        -- ... whose stop no other builder of the lane is heading for (2026-12-20, real game: 10-20 field cons all walked to the first free
        -- square's stop and crowded it -- 58 of 79 builders "walking" at 11:45; eco_sim lets units overlap, so it never showed); every stop in
        -- the ORDER_WINDOW taken -> the first free one, as before
        local taken = {}
        for _, o in pairs(crew.cons) do
            if o ~= c and o.lane == c.lane and o.orderTarget and o.orderTarget.stop then taken[o.orderTarget.stop] = true end
        end
        -- (a lost slot behind the front: one builder for its stop, never the fallback for all)
        local s, first, anyFree = nil, nil, nil
        for _, o in ipairs(c.lane.slots) do
            if o.state == "free" then
                anyFree = anyFree or o
                if not o.lost then first = first or o end
                if first and o.k > first.k + LC.ORDER_WINDOW then break end
                if not taken[o.stop] then s = o; break end
            end
        end
        s = s or first or anyFree
        c.orderTarget = s
        return s and c.lane.stops[s.stop] or nil
    end
    local from = c.ptr or 1          -- builders only walk AHEAD, away from the start of the line, never back
    for _, st in ipairs(c.lane.stops) do
        if st.idx >= from and not (c.skip and c.skip[st.idx])
           and Nearest(c.lane.slots, st.wx, st.wz, reach) then return st end
    end
    -- Below the nano floor (LC.MIN_NANOS) the nano lane goes for the nano row BEFORE its slots are done.
    if c.lane.nano and not c.cmdr and (LC.MIN_NANOS or 0) > 0 and LC.NanoFloorShort(crew) then
        local best, bd = nil, math.huge
        for _, st in ipairs(c.lane.stops) do
            if st.idx >= from and Nearest(crew.L.nanos, st.wx, st.wz, reach) then
                local d = x and Dist(x, z, st.wx, st.wz) or 0
                if d < bd then best, bd = st, d end
            end
        end
        if best then return best end
    end
    -- Slots done.  The nano lane keeps going for nano spots while build power is short (Decide gates that).
    if c.lane.nano and not c.cmdr then
        local best, bd = nil, math.huge
        for _, st in ipairs(c.lane.stops) do
            if st.idx >= from and Nearest(crew.L.nanos, st.wx, st.wz, reach) then
                local d = x and Dist(x, z, st.wx, st.wz) or 0
                if d < bd then best, bd = st, d end
            end
        end
        return best
    end
    return nil
end

local function LaneRemaining(lane)
    local n = 0
    for _, s in ipairs(lane.slots) do
        if s.state == "free" or s.state == "ordered" or s.state == "building" then n = n + 1 end
    end
    return n
end

-- Slots still to be built on the whole line (free, ordered or being built; held lab sites are not counted).
function LC.SlotsRemaining(L)
    local n = 0
    for _, lane in ipairs(L.lanes) do n = n + LaneRemaining(lane) end
    return n
end

-- --- Jobs: one-off builds at a world position (the air lab, its nanos), run by one builder in turn ---
-- A job is issued when the builder is between items, never in place of a frame it is working on.

local JOB_TIMEOUT, JOB_TRIES = 900, 3

local function FinishJob(crew, c, j, state)
    j.state = state
    c.curJob = nil
    if c.phase == "job" then c.phase = "idle" end
    if crew.onJobDone then
        local ok, err = pcall(crew.onJobDone, j, state)
        if not ok then Spring.Echo("[LN] ERROR in job-done handler (" .. tostring(j.tag) .. "): " .. tostring(err)) end
    end
end

local function RetryJob(crew, c, j)
    j.tries = j.tries + 1
    if j.tries >= JOB_TRIES then
        FinishJob(crew, c, j, "failed")
    else
        j.state, j.unitID, c.curJob = "queued", nil, nil
        if c.phase == "job" then c.phase = "idle" end
        table.insert(c.jobs, 1, j)
    end
end

-- job = { name = unit def name, x, z = world position, f = facing, tag = anything the macro wants back }
function LC.QueueJob(crew, builderID, job)
    local c = crew.cons[builderID]
    if not c then return false end
    job.state, job.tries = "queued", 0
    c.jobs = c.jobs or {}
    -- job.first (2026-12-23, game match1: the extra T2 lab waited 40 s three times behind its con's other jobs and was given up, 94k banked by 18:00):
    -- before the con's other jobs; a job it is only walking to goes back on the list behind it
    if job.first then
        table.insert(c.jobs, 1, job)
        local cj = c.curJob
        if cj and cj.state == "ordered" and c.phase == "job" then
            cj.state, cj.unitID, c.curJob, c.phase = "queued", nil, nil, "idle"
            table.insert(c.jobs, 2, cj)
            Spring.GiveOrderToUnit(c.id, CMD_STOP, {}, {})
        end
    else
        c.jobs[#c.jobs + 1] = job
    end
    if job.urgent then c.preempt = true end
    return true
end

function LC.LaneBuilder(crew, laneID) return LaneOwner(crew, laneID) end

local function StepJob(crew, c)
    local j = c.curJob
    if j then
        if j.state == "ordered" and crew.frame - j.orderFrame > JOB_TIMEOUT then
            RetryJob(crew, c, j)
        elseif j.state == "ordered" or j.state == "building" then
            return true
        else
            c.curJob = nil
        end
    end
    if not (c.jobs and #c.jobs > 0) then return false end
    j = table.remove(c.jobs, 1)
    local d = UnitDefNames and UnitDefNames[j.name]
    if not d then FinishJob(crew, c, j, "failed"); return false end
    local x, z = crew.BP.SnapToBuildGrid(d.id, j.x, j.z, j.f or 0)
    local y = Spring.GetGroundHeight(x, z) or 0
    if Spring.TestBuildOrder(d.id, x, y, z, j.f or 0) == 0 then
        c.curJob = j
        RetryJob(crew, c, j)
        return false
    end
    Spring.GiveOrderToUnit(c.id, -d.id, { x, y, z, j.f or 0 }, {})
    j.state, j.orderFrame, j.defID, j.wx, j.wz = "ordered", crew.frame, d.id, x, z
    c.curJob, c.phase = j, "job"
    return true
end

local ROUTE_ARRIVE, ROUTE_TIMEOUT = 40, 900

local function Step(crew, c, res)
    if c.phase == "help" then return end       -- guarding another builder (the macro ends it)
    if c.phase == "bandhelp" then              -- BANDS: helping a band nano frame (LC.BandHelp) until it stands
        local f = c.helpFrame
        if f and Spring.GetUnitDefID(f) and Spring.GetUnitIsBeingBuilt(f) and crew.frame - (c.helpSince or 0) < 1800 then return end
        c.helpFrame, c.phase = nil, "idle"
    end
    if c.phase == "suspended" then return end  -- LC.Suspend: someone else commands it (the commander evading)
    -- An urgent job (the vehicle lab) drops whatever the builder is on: a slot frame it was "stuck" on stays in the
    -- world for the nanos / a later visit, and the builder goes straight to the job.
    if c.preempt and c.phase ~= "job" then
        DropNext(crew, c)
        local s = c.target
        if s and (s.state == "ordered" or s.state == "building") then
            if s.frameID then crew.byFrame[s.frameID] = nil end
            s.state, s.owner, s.frameID, s.cls, s.defID = "free", nil, nil, nil, nil
        end
        c.target, c.phase, c.preempt = nil, "idle", nil
        Spring.GiveOrderToUnit(c.id, CMD_STOP, {}, {})
    end
    -- Walk the lane's route first (see LC.LANE_ROUTES).
    if c.route then
        local wp = c.route[1]
        if not wp then
            c.route = nil
        elseif c.phase ~= "route" then
            c.phase, c.moveFrame = "route", crew.frame
            Spring.GiveOrderToUnit(c.id, CMD_MOVE, { wp.wx, Spring.GetGroundHeight(wp.wx, wp.wz) or 0, wp.wz }, {})
            return
        else
            local x, _, z = Spring.GetUnitPosition(c.id)
            if x and (Dist(x, z, wp.wx, wp.wz) <= ROUTE_ARRIVE or crew.frame - c.moveFrame > ROUTE_TIMEOUT) then
                table.remove(c.route, 1)
                c.phase = "idle"                 -- next waypoint (or the lane) on the next call
                if #c.route == 0 then
                    Spring.Echo(string.format("[LN] %d:%02d con %d finished its walk to lane %d (%ds after it joined)", math.floor(crew.frame / 1800),
                        math.floor(crew.frame / 30) % 60, c.id, c.lane.id, math.floor((crew.frame - (c.joinFrame or crew.frame)) / 30)))
                end
            end
            return
        end
    end
    if c.phase == "move" then
        local x, _, z = Spring.GetUnitPosition(c.id)
        -- Builders that share a lane are sent to the SAME stop: they cannot all stand on one point, and the engine ends a move order whose point
        -- is taken as soon as the unit is blocked by the others -- standing 20-45 elmos short, so the old 16-elmo test never passed and they stood
        -- idle until the move timeout (real game 2026-10-27).  So: near enough (a stop is 128 elmos from the next and reach is ~146), or stopped
        -- for 20 frames within 150 elmos of it, counts as arrived.
        local d = x and Dist(x, z, c.stop.wx, c.stop.wz)
        local shared = (LC.LANE_CONS[c.lane.id] or 1) > 1 or LC.HELP_LANES
        local still = false
        if x and shared then
            local _, _, _, sp = Spring.GetUnitVelocity(c.id)
            if sp and sp < 0.3 then c.stillSince = c.stillSince or crew.frame else c.stillSince = nil end
            still = c.stillSince ~= nil and crew.frame - c.stillSince >= 20 and crew.frame - c.moveFrame >= 45
        end
        local t = c.lane.ordered and c.orderTarget        -- (ORDERED LANES: close enough to build the target counts as there)
        local exact = c.exact == c.stop.idx               -- (sent here again: 64 away was not near enough to place anything)
        if x and (d <= ARRIVE or (shared and ((d <= 64 and not exact) or (still and d <= 150)))
                  or (t and t.state == "free" and LC.CanBuildFrom(c, t, x, z))) then
            c.phase, c.stillSince = "idle", nil
            c.lastStop, c.lastStopF = c.stop.idx, crew.frame
        elseif x and crew.frame - c.moveFrame > (c.moveTimeout or MOVE_TIMEOUT) then
            -- Never arrived (blocked path, cliff, wreck in the corridor).  Retrying the same stop forever left builders
            -- "walking" for minutes without placing anything; after two timeouts the stop is skipped and the builder
            -- places whatever is in reach of where it stands.
            local st = c.stop
            c.fails = c.fails or {}
            c.fails[st.idx] = (c.fails[st.idx] or 0) + 1
            Spring.Echo(string.format("[LN] builder %d did not reach stop %d of lane %d in %ds (at %d,%d; stop %d,%d; try %d)",
                c.id, st.idx, c.lane.id, MOVE_TIMEOUT / 30, x, z, st.wx, st.wz, c.fails[st.idx]))
            if c.fails[st.idx] >= 2 then
                c.skip = c.skip or {}
                c.skip[st.idx] = true
                Spring.Echo(string.format("[LN] builder %d skips stop %d of lane %d (unreachable)", c.id, st.idx, c.lane.id))
            end
            c.phase = "idle"
        else
            return
        end
    end
    if c.phase == "guard" then          -- helping the builder that started the item (see Decide)
        local L = crew.cons[c.guard]
        local t = L and L.target
        if L and Spring.GetUnitDefID(c.guard) and L.phase ~= "suspended" and not L.guard and t and (t.state == "ordered" or t.state == "building") then
            c.idleLead = nil
            return
        end
        c.idleLead = c.idleLead or crew.frame
        if L and Spring.GetUnitDefID(c.guard) and not L.guard and crew.frame - c.idleLead < 60 then return end    -- between two items: keep guarding
        c.guard, c.idleLead, c.phase = nil, nil, "idle"
        Spring.GiveOrderToUnit(c.id, CMD_STOP, {}, {})
    end
    if c.phase == "build" then
        local s = c.target
        if not s then c.phase = "idle"
        elseif s.state == "ordered" then
            if crew.frame - s.orderFrame > ORDER_TIMEOUT then
                FreeSlot(crew, s)
                c.target, c.phase = nil, "idle"
            else
                return
            end
        elseif s.state == "building" then
            -- BANDS place-and-go (user 2026-12-21: "they don't need to finish building a frame once they place it.  If the con knows there are
            -- many nanos working in the area they can place all 3 frames and then walk again ... Its own bp is negligible and it is more important
            -- to keep it moving"): with PLACE_NANOS finished nanos in reach of the frame (and the bank not empty) the con leaves it to them and
            -- places its next cell at once.  The slot stays "building" (byFrame) until the frame finishes or dies.
            if c.lane.band and not c.cmdr and not s.placeChecked and (BC("PLACE_NANOS") or 0) > 0 then
                s.placeChecked = true
                local cover = #(crew.BP.NanosInRange and crew.BP.NanosInRange(s.wx, s.wz) or {})
                -- spare BP, not just nanos: the nanos in reach must outnumber the frames already left to them nearby (PLACE_NANOS each).  (Any 3
                -- nanos, eco_sim bndS: builds over 20 s 66-101 -> 252-613, the frames queued on nanos that were already busy.)
                local wip, R2 = 0, BC("NANO_R") ^ 2
                for fid, o in pairs(crew.byFrame) do
                    if o ~= s and o.band and (o.wx - s.wx) ^ 2 + (o.wz - s.wz) ^ 2 <= R2 then
                        local own = crew.cons[o.owner or -1]
                        if not (own and own.target == o) then wip = wip + 1 end        -- (left to the nanos: its builder has moved on)
                    end
                end
                if cover >= BC("PLACE_NANOS") * (wip + 1) and (res and (res.metal or 0) >= BC("PLACE_BANK")) then
                    DropNext(crew, c)
                    c.target, c.phase = nil, "idle"
                    crew.bandPlaced = (crew.bandPlaced or 0) + 1
                    Decide(crew, c, res)
                    return
                end
            end
            if LC.QUEUE2 and not c.next then QueueNext(crew, c, res) end      -- LC.QUEUE2: the next item queued behind this frame
            return                       -- stay on the frame until it is finished
        else
            if c.next then
                if PromoteNext(crew, c) then return end
            else
                c.target, c.phase = nil, "idle"
            end
        end
    end
    if c.hold then return end        -- the macro wants this builder free (after the item it just finished)
    if StepJob(crew, c) then return end
    if LC.PAUSED and not c.cmdr and c.phase == "idle" then return end      -- LC.PAUSED (share governor): no new slot until the army has its share
    if LC.CAP_FULL and c.phase == "idle" then return end                   -- LC.CAP_FULL (cap_mode ECO_ONLY): T1 eco is being culled, build none
    if c.lane.lead and c.phase == "idle" and LeadNano(crew, c) then return end
    if Decide(crew, c, res) then
        -- (2026-12-15, user: "how much walk time"): a con's first build order on a lane, how long after it joined it -- the walk
        if not c.firstF and not c.cmdr then
            c.firstF = crew.frame
            local w = (crew.frame - (c.joinFrame or crew.frame)) / 30
            crew.walkN, crew.walkS = (crew.walkN or 0) + 1, (crew.walkS or 0) + w
            Spring.Echo(string.format("[LN] %d:%02d con %d first build on lane %d %.0f s after it joined (%d cons, %.0f s walking in all)",
                math.floor(crew.frame / 1800), math.floor(crew.frame / 30) % 60, c.id, c.lane.id, w, crew.walkN, crew.walkS))
        end
        return
    end
    local stop = NextStop(crew, c)
    if stop then
        local x, _, z = Spring.GetUnitPosition(c.id)
        local d = x and Dist(x, z, stop.wx, stop.wz) or 0
        local t = c.lane.ordered and c.orderTarget
        -- BANDS: the commander builds its band for CMDR_WALKS walks, then leaves it to a con (user: "it can't build nanos so it should
        -- eventually get taken over by a con and it can go guard a lab"); the macro sends it to a lab (crew.bandCmdrOut)
        if c.cmdr and c.lane.band and d > ARRIVE and (c.walks or 0) >= BC("CMDR_WALKS") then
            crew.lanesDone[c.lane.id] = crew.frame
            crew.bandCmdrOut, crew.bandCmdrLane = crew.frame, c.lane.id
            Spring.Echo(string.format("[BND] %d:%02d commander leaves band lane %d after %d walks: a con takes it over",
                math.floor(crew.frame / 1800), math.floor(crew.frame / 30) % 60, c.lane.id, c.walks or 0))
            LC.Release(crew, c.id)             -- (lanesDone[1] stays set: the macro's CMDR_TO_SPINE / CMDR_HIDE read it; FreeConLane still offers the lane)
            return
        end
        if t and t.state == "free" and x and LC.CanBuildFrom(c, t, x, z) then
            -- ORDERED LANES: in reach of the first free slot and Decide placed nothing there -> it cannot be built from here: give it up
            t.state = "far"
            Spring.Echo(string.format("[LN] builder %d: %s slot %d cannot be placed from its stop (%d, %d): given up", c.id, c.lane.name or "?", t.k, t.wx, t.wz))
            return
        end
        -- EXACT (2026-12-23, game 012616: lane 9's con stood 58 from its stop from 9:15 to 14:00, two more like it): with HELP_LANES a con has arrived
        -- at 64, but a lane with one con skips a stop only within ARRIVE -- so the same stop was ordered again, reached at once from where it stood, and
        -- so on.  Ordered again to the stop it just came to, it goes all the way; nothing to place from there either, it skips the stop.
        local again = c.lastStop == stop.idx and c.lastStopF and crew.frame - c.lastStopF < 90
        if d <= ARRIVE or ((LC.LANE_CONS[c.lane.id] or 1) > 1 and d <= 64) or (again and c.exact == stop.idx) then
            c.exact, c.lastStop = nil, nil
            -- Standing on the stop and Decide found nothing in reach.  Nano lane with the nano rule gated
            -- off: wait.  Otherwise the stop has nothing this builder can place (a slot Nearest sees from
            -- the stop but not from here): skip the stop for good instead of waiting on it forever.
            if c.lane.ordered then
                if t then t.state = "far" end     -- (ordered: the target slot is out of reach of its own stop)
            elseif not c.lane.nano or LaneRemaining(c.lane) > 0 then
                c.skip = c.skip or {}
                c.skip[stop.idx] = true
                Spring.Echo(string.format("[LN] builder %d skips stop %d of lane %d (nothing placeable from it)",
                    c.id, stop.idx, c.lane.id))
            end
            return
        end
        c.exact = again and stop.idx or nil
        if again then crew.exactN = (crew.exactN or 0) + 1 end
        c.stop, c.phase, c.moveFrame, c.ptr, c.stillSince = stop, "move", crew.frame, stop.idx, nil
        c.moveTimeout = MOVE_TIMEOUT + 2 * d            -- a con's first walk to a far lane of the long line takes minutes, not 20 s
        c.walks = (c.walks or 0) + 1
        Spring.GiveOrderToUnit(c.id, CMD_MOVE, { stop.wx, Spring.GetGroundHeight(stop.wx, stop.wz) or 0, stop.wz }, {})
        return
    end
    -- Nothing ahead and nothing in reach: the builder is at the far end of its section.
    if not crew.lanesDone[c.lane.id] then
        crew.lanesDone[c.lane.id] = crew.frame
        local left = LaneRemaining(c.lane)
        Spring.Echo(string.format("[LN] %d:%02d lane %d (%s) DONE, walked %d stops%s", math.floor(crew.frame / 1800),
            math.floor(crew.frame / 30) % 60, c.lane.id, c.lane.name, c.walks or 0,
            left > 0 and (", " .. left .. " slots left behind") or ""))
        if crew.onLaneDone then pcall(crew.onLaneDone, c.lane.id, c.id) end
    end
    -- LC.MOVE_ON: start a new lane (the nearest free one, or a new row) instead of guarding a lane that is still being built
    if LC.MOVE_ON and not c.cmdr and crew.frame % 30 == 0 and not (c.nextLaneTry and crew.frame < c.nextLaneTry) then
        if LC.EXTEND and not LC.CAP_FULL then LC.ExtendLane(crew, c.lane) end      -- LC.EXTEND: the same line further out first
        local x, _, z = Spring.GetUnitPosition(c.id)
        local id, d = nil, nil
        if x then id, d = LC.NearestFreeLane(crew, x, z) end
        if id then
            local from = c.lane.id
            crew.cons[c.id] = nil
            if AddBuilder(crew, c.id, id, false, nil) then
                Spring.Echo(string.format("[LN] %d:%02d con %d moves on from done lane %d to lane %d (%.0f away)", math.floor(crew.frame / 1800),
                    math.floor(crew.frame / 30) % 60, c.id, from, id, d or 0))
                return
            end
            crew.cons[c.id] = c
        end
        c.nextLaneTry = crew.frame + 300          -- (nothing free: look again in 10 s; guard meanwhile)
    end
    -- LC.HELP_LANES: a builder whose lane is done helps (guards) a builder on a lane that is still being built, instead of standing at the far end
    if LC.HELP_LANES and not c.cmdr and crew.frame % 30 == 0 then LC.GuardLeader(crew, c, true) end
end

function LC.Update(crew, frame, res)
    crew.frame = frame
    crew.lastRes = res
    if frame % 30 == 0 then FocusNanosOnWind(crew, res) end
    if crew.L.isBands and res and (frame % 30 == 0 or not crew.bandTokens) then
        BandBudget(crew, res)      -- (no nano in a real energy stall: E_STALL_FRAC)
        if BC("EARLY_FOCUS_ECO") or BC("FOCUS_ALL_INC") then LC.DirectFocus(crew) end
        if BC("LOG") and frame % 1800 == 0 then
            local nb, nl = 0, 0
            for _, c in pairs(crew.cons) do if c.lane.band then nb = nb + 1 end end
            for _, s in ipairs(crew.L.nanos) do if s.band and s.state == "nano" then nl = nl + 1 end end
            Spring.Echo(string.format("[BND] %d:00 status: %d band builders, band nanos standing %d going up %d (ordered %d in all), budget %d (metal %.1f energy %.1f), helps %d (commander %d), placed-and-left %d, chained %d of %d (%d with a walk), stops walked to twice %d, cover nanos %d, cells started with no nano in reach %d of %d",
                frame / 1800, nb, nl, crew.bandRising or 0, crew.bandNanos or 0, crew.bandAllow or 0, crew.bandAllowM or 0, crew.bandAllowE or 0,
                crew.bandHelps or 0, crew.bandCmdrHelps or 0, crew.bandPlaced or 0, crew.bandChained or 0, crew.bandNanos or 0, crew.bandNanoWalks or 0, crew.exactN or 0,
                crew.bandCoverNanos or 0, crew.bandBare or 0, crew.bandCells or 0))
        end
    end
    for id, c in pairs(crew.cons) do
        if not Spring.GetUnitDefID(id) then
            Spring.Echo(string.format("[LN] builder %d on lane %d died", id, c.lane.id))
            LC.Release(crew, id)
        else
            if c.highAt and frame >= c.highAt then          -- LINE_CONS_HIGH: re-sent after the stock widget's low (AddBuilder)
                c.highAt = nil
                local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
                Spring.GiveOrderToUnit(id, (gc and gc.PRIORITY) or 34571, { 1 }, {})
            end
            Step(crew, c, res)
        end
    end
end

-- --- Unit events ---

function LC.OnUnitCreated(crew, unitID, defID, builderID)
    local c = builderID and crew.cons[builderID]
    local j = c and c.curJob
    if j and j.state == "ordered" and j.defID == defID then
        j.state, j.unitID = "building", unitID
        if crew.onJobStarted then
            local ok, err = pcall(crew.onJobStarted, j)
            if not ok then Spring.Echo("[LN] ERROR in job-started handler (" .. tostring(j.tag) .. "): " .. tostring(err)) end
        end
        return
    end
    local s = c and c.target
    if s and s.state == "ordered" and s.defID == defID then
        s.state, s.frameID = "building", unitID
        crew.byFrame[unitID] = s
    elseif c and c.next and c.next.state == "ordered" and c.next.defID == defID and not (s and s.state == "building" and s.frameID
           and Spring.GetUnitIsBeingBuilt(s.frameID)) then
        -- LC.QUEUE2: the queued item went up before the crew saw the first one end
        local n = c.next
        c.next, c.target, c.phase = nil, n, "build"
        n.state, n.frameID = "building", unitID
        crew.byFrame[unitID] = n
    end
end

function LC.OnUnitFinished(crew, unitID, defID)
    for _, c in pairs(crew.cons) do
        local j = c.curJob
        if j and j.unitID == unitID then FinishJob(crew, c, j, "done"); return end
    end
    local s = crew.byFrame[unitID]
    if not s then return end
    crew.byFrame[unitID] = nil
    s.state = (s.cls == "mex" and "mex") or (s.cls == "wind" and "wind") or (s.cls == "estor" and "estor") or ((s.cls == "radar" or s.cls == "aa") and s.cls) or "nano"
    s.unitID = unitID
    if s.cls == "mex" then crew.nMex = crew.nMex + 1
    elseif s.cls == "wind" then crew.nWind = crew.nWind + 1
    elseif s.cls == "estor" then crew.nEstor = crew.nEstor + 1
    elseif s.cls == "radar" then crew.nRadar = (crew.nRadar or 0) + 1
    elseif s.cls == "aa" then                                                -- (counted by LC.BandAA from the units)
    else crew.nNano = crew.nNano + 1 end
    for _, c in pairs(crew.cons) do
        if c.target == s then
            if c.next then PromoteNext(crew, c) else c.target, c.phase = nil, "idle" end
        end
    end
end

-- cap_mode ECO_ONLY: a T1 mex / wind culled for the unit cap is not rebuilt (its slot is "culled")
function LC.MarkCulled(crew, unitID)
    for _, o in ipairs(crew.L.slots) do
        if o.unitID == unitID then o.noRebuild = true; o.culled = true; return true end
    end
    return false
end

function LC.OnUnitDestroyed(crew, unitID, attackerID)
    local AA = BC("AA")
    if AA and AA.LOSS and not (attackerID and Spring.GetUnitTeam(attackerID) == Spring.GetMyTeamID()) then      -- (an air con shot down, not eaten by ours: LC.BandAA)
        local d = UnitDefs[Spring.GetUnitDefID(unitID) or -1]
        if d and d.canFly and d.isBuilder then
            local px, _, pz = Spring.GetUnitPosition(unitID)
            if px then crew.airLost = crew.airLost or {}; crew.airLost[#crew.airLost + 1] = { x = px, z = pz, f = crew.frame or 0 } end
        end
    end
    for _, c in pairs(crew.cons) do
        local j = c.curJob
        if j and j.unitID == unitID and j.state == "building" then RetryJob(crew, c, j) end
    end
    local s = crew.byFrame[unitID]
    if s then
        FreeSlot(crew, s)
        for _, c in pairs(crew.cons) do
            if c.target == s then
                if c.next then PromoteNext(crew, c) else c.target, c.phase = nil, "idle" end
            end
        end
    end
    for _, list in ipairs({ crew.L.slots, crew.L.nanos }) do
        for _, o in ipairs(list) do
            if o.unitID == unitID and (o.state == "mex" or o.state == "wind" or o.state == "nano" or o.state == "estor" or o.state == "radar" or o.state == "aa") then
                if o.state == "mex" then crew.nMex = crew.nMex - 1
                elseif o.state == "radar" then crew.nRadar = (crew.nRadar or 1) - 1
                elseif o.state == "aa" then
                elseif o.state == "estor" then crew.nEstor = crew.nEstor - 1
                elseif o.state == "wind" then crew.nWind = crew.nWind - 1
                else crew.nNano = crew.nNano - 1 end
                -- rebuilt by its lane's builder -- unless the slot was given to something else (line_decoy.lua turns the line into T2 bot labs and
                -- reclaims the winds / mexes on purpose: the crew rebuilding them fought the reclaim and the site never cleared)
                o.state, o.unitID = o.noRebuild and "reserved" or "free", nil
            end
        end
    end
    if crew.cons[unitID] then LC.Release(crew, unitID) end
end

-- --- Reporting ---

-- Per-lane counts for the [LN] log line.
function LC.LaneSummary(crew)
    local out = {}
    for _, lane in ipairs(crew.L.lanes) do
        local mex, wind, left = 0, 0, 0
        for _, s in ipairs(lane.slots) do
            if s.state == "mex" then mex = mex + 1
            elseif s.state == "wind" then wind = wind + 1
            elseif s.state == "free" or s.state == "ordered" or s.state == "building" then left = left + 1 end
        end
        out[#out + 1] = string.format("L%d m%d w%d left%d", lane.id, mex, wind, left)
    end
    return table.concat(out, " | ")
end

-- One word per builder for the [LN] status line: lane, phase, and for a walker its stop and distance to it.
function LC.BuilderSummary(crew)
    local out = {}
    for id, c in pairs(crew.cons) do
        local s = string.format("L%d:%s", c.lane.id, tostring(c.phase))
        if (c.phase == "move") and c.stop then
            local x, _, z = Spring.GetUnitPosition(id)
            s = s .. string.format(" s%d d%d", c.stop.idx, x and Dist(x, z, c.stop.wx, c.stop.wz) or -1)
        end
        out[#out + 1] = s
    end
    table.sort(out)
    return table.concat(out, ", ")
end

-- Builder time split since the last call: { build = n, walk = n, idle = n } samples.
function LC.SampleBuilders(crew)
    local t = crew.samples or { build = 0, walk = 0, idle = 0 }
    crew.samples = t
    for _, c in pairs(crew.cons) do
        if c.phase == "build" then t.build = t.build + 1
        elseif c.phase == "move" then t.walk = t.walk + 1
        else t.idle = t.idle + 1 end
    end
    return t
end

return LC
