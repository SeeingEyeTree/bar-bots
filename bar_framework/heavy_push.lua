-- bar_framework/heavy_push.lua  (unit_runtime HEAVY_PUSH; nil = off)
-- 2026-11-25, user: "work on adding a pounder attack.  Pounders can be very effective but they are slow.  This is somewhat mitigated by the
-- expanding spine ... The pounders need to always move towards the enemy, you can give them range kite but they need to bias towards attacking
-- the enemy ... They would be separate from the raid groups.  They are creating a new problem that demands a response if they try and fight as
-- much as possible ... Just 3-5 pounders in a group can be a real menace" (and Thugs from the spine's bot labs, "the same control as pounders").
--
-- The heavy units (UNITS: Pounders, Thugs) that no one else holds (area_defence's walls keep what they want; with wall HANDOFF the rest are
-- free) gather in squads of MIN_N..MAX_N at a RALLY point in front of our lab nearest the enemy -- the spine's front, so the walk shortens as the
-- spine grows -- and the squad launches at MIN_N (or FORM_MIN after FORM_S).  A launched squad never pulls back: it attack-moves (FIGHT) all
-- the way to its target (then on to the enemy's start) -- the best enemy target that is not behind it (value / (1 + distance / DIST_SCALE), only targets at most
-- AHEAD_SLACK further from the enemy's start than the squad), else the enemy's start -- shooting whatever it meets on the way.  The units'
-- stance behaviour (range_kite) steps them back from an enemy inside their range and hands them back; the next order sends them forward again.
-- A squad down to one unit joins another within MERGE_R.  Orders through army_broker at MUSTER priority, role "PUSH" (click_army's raid groups
-- leave PUSH units alone; home defence / raid response at higher priority can still borrow them).  Log rows: [PUSH].
local LOG_PUSH = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("PUSH")   -- [PUSH] rows are debug, off by default (2026-11-25; bar_framework/log.lua: METALBOT_LOG=PUSH / bot_testing --log PUSH turns them on)
local function LogPUSH(s) if LOG_PUSH then Spring.Echo(s) end end
local M = {}

M.CFG = {
    UNITS       = { corlevlr = true, corthud = true, armwar = true, armham = true },
    MIN_N       = 3,      -- a squad goes with this many at the rally ...
    MAX_N       = 5,      -- ... or at once with this many
    FORM_S      = 40,     -- ... or with FORM_MIN after this long
    FORM_MIN    = 2,
    FROM        = 0,      -- frame: nothing before this
    RALLY_AHEAD = 400,    -- the rally is this far in front of the front lab, toward the enemy
    RALLY_R     = 500,    -- a unit this close to the rally is there
    LEG         = nil,    -- nil: the attack-move goes all the way to the target (user 2026-11-25: "the fight command orders were not far enough
                          -- ahead of the units, they stopped moving when there was nothing in front of them"); a number caps each order's length
    DIST_SCALE  = 2500,
    AHEAD_SLACK = 300,    -- a target may be at most this much further from the enemy's start than the squad (it never walks back)
    REPICK      = 150,    -- frames between target picks
    -- ARC (2026-11-25, user: "The pounders also need to move more side by side.  If they are in one big ball they cannot shoot over each other.  You
    -- want them to fan out in an arch"): each unit gets a slot on an arc AHEAD in front of the squad's centre, SPACING apart across the way it
    -- goes, the ends BEND further forward (the arc wraps round what it walks into); slots follow the units' order left to right (no crossing).
    -- The order is a FIGHT to its slot with a FIGHT to the far point (the target, offset by the same amount sideways) queued behind it, so the
    -- lanes stay side by side and a unit that reaches its slot keeps going.  false = everyone FIGHTs to the same point (as before).
    -- GAP (user 2026-11-25: "a little less space between pounders, just like 16 elmos"): the slots are the widest unit's footprint + GAP apart
    -- (SPACING, if set, overrides it)
    ARC         = { GAP = 32, AHEAD = 400, BEND = 150 },   -- (GAP 32: user 2026-11-25, "a little bit more room between them")
    MERGE_R     = 1500,
    EVERY       = 30,
    LOG_EVERY   = 900,
    -- RALLY_LINE (2026-11-30, user: "Don't have them move in a spiral ... just have them line up ... as soon as there are 3 next to each other you
    -- want them to move out.  They are very slow"): the forming squad stands on a line across the rally -> enemy way (the arc's spacing), filled
    -- left to right in the units' sideways order; it goes at MIN_N at the rally.  false = the spiral clump (as before).
    RALLY_LINE  = false,
    -- TARGET (2026-11-30, user: "they should just fight command near the closest group of enemy buildings ... a bias towards attacking bp near enemy
    -- labs, but generally just want to move towards the closest thing"): "cluster" = the nearest group of enemy BUILDINGS (static eco / factory /
    -- builder records on a CELL grid, a cell + its 8 neighbours), distance divided by 1 + LAB_BIAS (has a lab) + BP_BIAS x min(1, bp / BP_FULL);
    -- sticky until it falls under GONE_FRAC of its value or another scores under SWITCH x it; at the cluster they stay on it (no walk to the enemy
    -- start) until it is cleared.  nil = one record by value / distance, then the enemy start (as before).
    TARGET      = nil,
    CLUSTER     = { CELL = 600, MIN_VALUE = 100, LAB_BIAS = 0.5, BP_BIAS = 0.5, BP_FULL = 300, GONE_FRAC = 0.2, SWITCH = 0.7,
                    -- CMD_BIAS (2026-11-30, user: "a better target might also be towards the commander ... You would still want to attack the closest
                    -- thing it is just a better thing to consider"): a cluster within CMD_R of the enemy commander's last sighting (at most CMD_FRESH
                    -- frames old) gets + CMD_BIAS x (1 - d / CMD_R) on its bias, and the commander itself is a candidate (bias 1 + CMD_BIAS); with no
                    -- cluster left, the commander, else the enemy start.  0 = off.
                    CMD_BIAS = 0, CMD_R = 2000, CMD_FRESH = 5 * 60 * 30 },
    -- REZ (2026-11-30, user: "give the bots a repair command to the pounders with the lowest health in the squad.  If all the pounders are mostly
    -- healthy ... rez any unit wrecks that the pounders may have pushed past.  They don't go in front of them just stand behind ... Repairing is more
    -- important"; "size it to the need"; "repair rate is based on bp"; "they can be 250 elmos of an enemy unit"): each squad ADOPTS rez bots
    -- (rez_broker job "push", above evade) sized to the build time of its missing hp (REPAIR_S to heal it) plus the build time of the unit wrecks
    -- behind it (REZ_S to raise them), MIN..MAX, falling only after HOLD_S.  Orders: one bot per damaged Pounder, lowest hp first (REPAIR); the
    -- rest RESURRECT the wrecks behind the squad's rear (reclaim what cannot be raised); spare bots repair the lowest; else wait BACK behind the
    -- rear.  Every order point clear of a ground-hitting enemy by CLEAR; an enemy within EVADE_R of the bot hands it to rez_broker's evade.  The
    -- labs build the unmet want (WG.MetalBot.push.rezWant - rezHave, lab_rules RezRoom).  nil = off.
    REZ         = nil,
    -- AA (2026-11-30, user: "The pounders died to shurikens almost every time.  Have there be 1 lasher for every 3 pounders or something"): each
    -- squad (forming ones too) wants ceil(Pounders / PER) of UNIT; the labs are asked for the shortfall (lab_orders "push:aa"); free ones join
    -- the squad shortest of them and MOVE BACK behind its centre (inside the Pounders' cover, never ahead), spread across its way.  The squad never
    -- waits for them.  nil = off.
    AA          = nil,
    -- ONE_GROUP (2026-11-30, user: "there are two different groups or something and they overlap.  Have the heavy push only be one group new units just
    -- add on to it to make it wider or fill in gaps"): once a squad is out, every new unit JOINS it (no second squad forms): it MOVEs to its slot and
    -- counts in the squad's centre only once within CORE_R of it.  The line takes everyone (core + joiners) in sideways order; past ROW_N a unit wide
    -- it splits into rows ROW_GAP apart, staggered half a slot so the back row shoots through the gaps.  When the squad is gone the next forms at the
    -- rally as before.  nil = several squads (as before).
    ONE_GROUP   = nil,   -- { CORE_R = 900, ROW_N = 14, ROW_GAP = 140 }
    -- MOVE_CLEAR (2026-11-30, user: "If there are not many units in front of them they should move command instead of fight"): the squad's orders
    -- are MOVE while the enemy ground threat at AHEAD in front of its centre (EI.ThreatAt: armed enemies whose reach covers it) is under MIN_FRAC
    -- of the squad's value and it is further than AT_TARGET_R from its target; FIGHT otherwise, held HOLD_S after the last reason.  Joiners always
    -- MOVE.  nil = always FIGHT (as before).
    MOVE_CLEAR  = nil,   -- { AHEAD = 300, MIN_FRAC = 0.15, AT_TARGET_R = 700, HOLD_S = 6 }
    -- CMD_NEAR_R (2026-11-30, user: "If they are pushing pretty close to the commander remove the raid negative modifier"): mb.push.nearCmd is true
    -- while a pushing squad is within this of the enemy commander's last sighting (click_army PUSH_AVOID then lets the raids in).  nil = never.
    OBJ_W       = 0.6,     -- WAR (war_state.lua): the distance score of a cluster at the shared objective x this (lower = sooner)
    CMD_NEAR_R  = nil,
    -- LAUNCH (2026-11-30, user: "it would be much more effective if it went with 6 rez bots ready and aa, just go a *little* bit later when all the
    -- pieces are ready.  You still need to go as fast as possible"): a forming squad goes when MIN_N Pounders stand at the rally AND REZ of its rez
    -- bots and its Lashers (ceil(Pounders / AA.PER)) are within NEAR of the rally -- or with what stands after MAX_WAIT_S.  Its rez want is at least
    -- REZ while it forms, so the labs make them in time.  nil = MIN_N Pounders alone (as before).
    LAUNCH      = nil,   -- { REZ = 6, NEAR = 700, MAX_WAIT_S = 75 }
    -- TARGET = "contest" (2026-12-16, user: "a contest made up of brutes and rez bots ... The brutes mainly want to create and fight over reclaim
    -- fields ... You always need to be testing and fighting ... You want units to be in combat generally"): every REPICK the squad weighs
    --   enemy armies   armed enemy ground units seen in the last ARMY_FRESH frames, on a CELL grid: value x W_ARMY (fighting makes the reclaim)
    --   wreck fields   wrecks (rez_broker's list) on the grid with at least WRECK_MIN metal: metal x W_WRECK (and hold them)
    --   buildings      the "cluster" groups: value x W_BLD
    -- each over 1 + distance / DIST_SCALE, and only where the enemy ground threat (enemy_intel ThreatAt) is at most the squad's value / ODDS;
    -- the current one is kept unless another scores STICK x it.  Nothing passes: the nearest building group ("cluster"), so it never stands.
    -- AVOID (2026-12-23, user: "once the banishers are clearly winning the ground just make a big group of tigers and attack where the banishers are not
    -- attacking"; questions #128): with TARGET "cluster", a group of buildings within R of the Banishers' main front (mb.skirmishAtFront) counts as up to
    -- 1 + K x further away, one covered by enemy guns as 1 + THREAT x (their worth / the squad's) further.  FLANK: until the squad is within LAT of its
    -- target's lane (sideways to the way between the bases) it moves across on our side of the front, BACK behind it, and only then goes in.  nil = off.
    AVOID       = nil,   -- { R = 3000, K = 1.5, THREAT = 1.0, FLANK = { LAT = 900, BACK = 700 } }
    ROWS        = nil,   -- { ROW_N = 10, ROW_GAP = 110 }: ONE_GROUP's rows without its joining
    CONTEST     = nil,   -- { CELL = 800, ARMY_FRESH = 600, WRECK_MIN = 400, W_ARMY = 1.5, W_WRECK = 1.0, W_BLD = 0.5, ODDS = 1.0, STICK = 1.4 }
}
local AA_DEF = { UNIT = "cormist", PER = 3, BACK = 150, SPREAD = 90, TIER = "normal" }
local C = M.CFG
local REZ_DEF = {
    MIN = 1, MAX = 8, REPAIR_BELOW = 0.95, REPAIR_S = 20, REZ_S = 30, HOLD_S = 30,
    R = 1200, BEHIND_SLACK = 100, CLEAR = 250, EVADE_R = 250, BACK = 250, SPREAD = 120, DIST_K = 600, PRIO = 95,
    -- FRONT_SLACK (2026-11-30, user: "Almost nothing was rezzed"; the wrecks the squad has pushed past are the ones behind its FRONT row -- the
    -- old rule, behind its rear, saw 0 wrecks all game while 132 lay round the fight): a wreck at most this far ahead of the front row counts.
    FRONT_SLACK = 50,
    -- DETOUR_LAT (2026-11-30, user: "When they go to repair a pounder on the other side of the line sometimes they walk in front of the pounders since
    -- they take the shortest path, have them take a path that keeps them behind the line"): a bot more than this sideways from its target walks
    -- first to the point BACK behind the rear row level with the target, then repairs it from behind.
    DETOUR_LAT = 250,
    -- ESCORT_PER (2026-11-30, user: "never enough to repair ... almost always late"): a standing escort -- the squad always wants at least one rez
    -- bot per this many Pounders, damage or not (the damage / wreck want comes on top).  nil = only what the damage asks for.
    ESCORT_PER = nil,
    -- FRONT_LABS (2026-11-30, same): the push orders its own rez bots (lab_orders "push:rez", tier TIER) from only the FRONT_LABS labs nearest the
    -- squad that can make one, instead of adding to the shared rez room (the line's rez lab at the back of the base).  ADOPT_R: only pool bots
    -- within this of the squad are adopted -- a far one is not walked over, a new one is made at the front.  nil = the shared room / any distance.
    FRONT_LABS = nil, TIER = "normal", ADOPT_R = nil,
    -- LABS_PER (2026-11-30, user: "you want the bot labs forward so they have to walk the shortest distance"; game 8 had ONE bot lab serving the push):
    -- the spine is asked for ceil(rez want / LABS_PER) bot labs (LABS_MIN..LABS_MAX, the highest of the last LABS_HOLD_S), placed in the free slots
    -- nearest the push (slot_spine SetLabMin, through lab_rules).  nil = whatever the comp plans.
    LABS_PER = nil, LABS_MIN = 1, LABS_MAX = 6, LABS_HOLD_S = 120,
    -- JOB_MAX (2026-11-30, user: "5 different wrecks that are 20% done are useless but 1 wreck that is rezzed and healed is useful ... I think raising
    -- the max to 5 rez bots for one job works ... genrally work on the job closest to them ... minimize walking time"): the squad's bots work JOBS --
    -- repair a hurt member or a unit they raised, resurrect (or reclaim) a wreck behind the front -- each wanting enough bots to finish in JOB_S
    -- seconds, at most JOB_MAX.  One greedy pass over (bot, job) pairs, cheapest first: walk distance - STICK (the bot's job last pass) - STARTED (a
    -- job that already has bots) + REZ_EXTRA (not a repair).  Bots left over stack on started jobs up to JOB_MAX.  A unit one of them resurrects
    -- (UnitCreated with a push bot as builder) is a repair job for RAISED_S, kept by the bots that raised it.  nil = one bot per hurt Pounder (as before).
    JOB_MAX = nil, JOB_S = 6, STICK = 300, STARTED = 200, REZ_EXTRA = 400, RAISED_S = 60,
    -- STANDOFF (2026-11-30, user: "The way that I saw them dying mostly was being too close to pounders.  Most units have some aoe ... keep them 72
    -- elmos away from the pounders they are repairing"): with JOB_MAX, a job's order is a MOVE to a spot on the target's back side, STANDOFF clear
    -- of it (radii added; capped to stay in build reach), its bots 40 apart across the back, pushed further back while within STANDOFF of another
    -- member; the REPAIR / RESURRECT is queued behind the MOVE.  nil = the plain order.
    STANDOFF = nil,
}

local ARMY, EI, MM, teamID, Log
local WG = WG   -- the widget's WG, passed in by Init: a module's bare WG is nil in a real game (2026-12-25)
local WAR                                 -- war_state.lua (unit_runtime WAR), nil when off
local RB, RC
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")
local R                                   -- the REZ settings (REZ_DEF + C.REZ), nil when off
local adopted = {}                        -- [rez bot uid] = squad id
local assign = {}                         -- [rez bot uid] = army_broker spec (this second's order)
local AAC, aaDef, aaOf = nil, nil, {}   -- AA: the settings, the unit's defID, [uid] = squad id
local CMD_REPAIR, CMD_RECLAIM = 40, 90
local CMD_RESURRECT = (CMD and CMD.RESURRECT) or 125
local defs, defList = {}, {}
local squads, of, nextId = {}, {}, 1
local labsF, frontLab = -1e9, nil
local lastLog = -1e9
local CMD_MOVE, CMD_FIGHT = 10, 16

local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function Alive(uid) return uid and Spring.GetUnitDefID(uid) ~= nil end
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

function M.Init(o)
    ARMY, EI, MM, teamID = o.ARMY, o.EI, o.MM, o.teamID
    RB, RC = o.RB, o.RC
    WG, WAR = o.WG or WG, o.WAR
    for k, v in pairs(o.cfg or {}) do
        if k == "CLUSTER" and type(v) == "table" then for k2, v2 in pairs(v) do C.CLUSTER[k2] = v2 end
        else C[k] = v end
    end
    adopted, assign = {}, {}
    AAC, aaDef, aaOf = nil, nil, {}
    if C.AA then
        AAC = {}
        for k, v in pairs(AA_DEF) do AAC[k] = v end
        if type(C.AA) == "table" then for k, v in pairs(C.AA) do AAC[k] = v end end
        local d = UnitDefNames[AAC.UNIT]
        aaDef = d and d.id
        if not aaDef then AAC = nil end
    end
    R = nil
    if C.REZ and RB and RC and RB.AddJob then
        R = {}
        for k, v in pairs(REZ_DEF) do R[k] = v end
        if type(C.REZ) == "table" then for k, v in pairs(C.REZ) do R[k] = v end end
        M.InstallRezJob()
    end
    defs, defList = {}, {}
    for name in pairs(C.UNITS) do
        local d = UnitDefNames[name]
        if d then defs[d.id] = true; defList[#defList + 1] = d.id end
    end
    Log = function(frame, fmt, ...) LogPUSH(string.format("[PUSH] %s " .. fmt, Clock(frame), ...)) end
    squads, of, nextId = {}, {}, 1
    LogPUSH("[PUSH] heavy push on: " .. #defList .. " unit types, squads of " .. C.MIN_N .. "-" .. C.MAX_N)
end

-- our finished ground lab nearest the enemy's start (the spine's front), refreshed every 10 s
local function FrontLab(frame)
    if frame - labsF < 300 and frontLab then return frontLab end
    labsF = frame
    local fx, fz = MM.Foe()
    local best, bd
    for _, uid in ipairs(Spring.GetTeamUnits(teamID) or {}) do
        local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if d and d.isFactory and not d.canFly and not Spring.GetUnitIsBeingBuilt(uid) and not (d.name or ""):find("ap$") then
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then
                local dd = Dist(x, z, fx, fz)
                if not bd or dd < bd then best, bd = { x = x, z = z, uid = uid }, dd end
            end
        end
    end
    if not best then local hx, hz = MM.Home(); best = { x = hx, z = hz } end
    frontLab = best
    return best
end

local function Rally(frame)
    local lab = FrontLab(frame)
    local fx, fz = MM.Foe()
    local d = Dist(lab.x, lab.z, fx, fz)
    if d < 1 then return lab.x, lab.z end
    return MM.Clamp(lab.x + (fx - lab.x) / d * C.RALLY_AHEAD, lab.z + (fz - lab.z) / d * C.RALLY_AHEAD, 300)
end

-- units we may command: free, or already ours
local FREE = { BLOB = true, LINE = true, PUSH = true, MUSTER = true }
local function Mine(uid)
    local HT = HUMAN_TAKEOVER
    if HT and HT.owned[uid] then return false end
    local r = ARMY.RoleOf(uid)
    return r == nil or FREE[r]
end

local function Centroid(sq)
    local x, z, n = 0, 0, 0
    local join = sq.join
    for uid in pairs(sq.members) do
        if not (join and join[uid]) then
            local ux, _, uz = Spring.GetUnitPosition(uid)
            if ux then x, z, n = x + ux, z + uz, n + 1 end
        end
    end
    if n == 0 and join and next(join) then          -- (ONE_GROUP: no core left -- everyone counts again)
        sq.join = {}
        return Centroid(sq)
    end
    if n == 0 then return nil end
    return x / n, z / n, n
end

local function Count(sq) local n = 0; for _ in pairs(sq.members) do n = n + 1 end; return n end

local function Claim(frame, uid, cmd, x, z, queue, qkey)
    ARMY.Claim(ARMY.PRIO.MUSTER, uid, { role = "PUSH", cmd = cmd, x = x, z = z, queue = queue, qkey = qkey }, frame)
end

local function PickTarget(frame, cx, cz)
    local fx, fz = MM.Foe()
    local myD = Dist(cx, cz, fx, fz)
    local best, bs
    for _, t in ipairs(EI.RaidTargets(frame)) do
        if Dist(t.x, t.z, fx, fz) <= myD + C.AHEAD_SLACK then
            local v = (t.value or 0) + 4 * (t.bp or 0) + (t.eco and 150 or 0)
            local s = math.max(1, v) / (1 + Dist(cx, cz, t.x, t.z) / C.DIST_SCALE)
            if not bs or s > bs then best, bs = t, s end
        end
    end
    if best then return { x = best.x, z = best.z, uid = best.uid, name = best.defID and UnitDefs[best.defID] and UnitDefs[best.defID].name } end
    return { x = fx, z = fz, name = "the enemy start" }
end

-- the arc's / rally line's spacing: the widest unit's footprint + GAP (or ARC.SPACING)
local function Spacing(uids)
    local A = C.ARC or {}
    if A.SPACING then return A.SPACING end
    local w = 0
    for _, uid in ipairs(uids) do
        local ud = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if ud then w = math.max(w, 8 * math.max(ud.xsize or 0, ud.zsize or 0)) end
    end
    return math.max(16, w) + (A.GAP or 16)
end

-- ── TARGET = "cluster": groups of enemy buildings ───────────────────────────────
local clV, clList = -1, {}
local function Clusters()
    local v = EI.Version and EI.Version() or 0
    if v == clV then return clList end
    clV = v
    local K = C.CLUSTER
    local cell = K.CELL
    local cells = {}
    for _, rec in ipairs(EI.EcoRecords()) do
        local c = rec.c
        if c and not c.mobile and rec.x then
            local cx, cz = math.floor(rec.x / cell), math.floor(rec.z / cell)
            local key = cx * 100003 + cz
            local e = cells[key]
            if not e then e = { cx = cx, cz = cz, v = 0, sx = 0, sz = 0, n = 0, lab = false, bp = 0 }; cells[key] = e end
            local val = math.max(1, c.value or 0)
            e.v, e.sx, e.sz, e.n = e.v + val, e.sx + rec.x * val, e.sz + rec.z * val, e.n + 1
            if c.factory then e.lab = true end
            e.bp = e.bp + (c.bp or 0)
        end
    end
    clList = {}
    for key, e in pairs(cells) do
        local val, sx, sz, n, lab, bp = 0, 0, 0, 0, false, 0
        for i = -1, 1 do
            for j = -1, 1 do
                local o = cells[(e.cx + i) * 100003 + (e.cz + j)]
                if o then val, sx, sz, n, lab, bp = val + o.v, sx + o.sx, sz + o.sz, n + o.n, lab or o.lab, bp + o.bp end
            end
        end
        if val >= K.MIN_VALUE then clList[#clList + 1] = { key = key, x = sx / val, z = sz / val, value = val, n = n, lab = lab, bp = bp } end
    end
    table.sort(clList, function(a, b) return a.key < b.key end)      -- (a fixed order: order_check)
    return clList
end

-- the enemy commander's last sighting while fresh enough (CMD_BIAS / CMD_NEAR_R): x, z, uid
local function CmdPos()
    local x, z, seen, uid = EI.Commander()
    if not x or Spring.GetGameFrame() - (seen or -1e9) > (C.CLUSTER.CMD_FRESH or 9000) then return nil end
    return x, z, uid
end

local function ClusterScore(cl, cx, cz, kx, kz)
    local K = C.CLUSTER
    local b = 1 + (cl.lab and K.LAB_BIAS or 0) + K.BP_BIAS * math.min(1, cl.bp / math.max(1, K.BP_FULL))
    if kx and (K.CMD_BIAS or 0) > 0 then b = b + K.CMD_BIAS * math.max(0, 1 - Dist(cl.x, cl.z, kx, kz) / (K.CMD_R or 2000)) end
    return Dist(cx, cz, cl.x, cl.z) / b
end

local function FrontPos()
    local f = WG and WG.MetalBot and WG.MetalBot.skirmishAtFront
    if C.AVOID and f and f.x and Spring.GetGameFrame() - (f.frame or -1e9) < 900 then return f.x, f.z end
end

-- AVOID.FLANK: the point to move to first, nil once the squad is in its target's lane
local function FlankPoint(cx, cz, t)
    local F = C.AVOID and C.AVOID.FLANK
    local ax, az = FrontPos()
    if not (F and ax) then return nil end
    local hx, hz = MM.Home()
    local fx, fz = MM.Foe()
    local L = math.max(1, Dist(hx, hz, fx, fz))
    local ux, uz = (fx - hx) / L, (fz - hz) / L
    local function Along(x, z) return (x - hx) * ux + (z - hz) * uz end
    local function Side(x, z) return (z - hz) * ux - (x - hx) * uz end
    local st, sf = Side(t.x, t.z), Side(ax, az)
    local line = Along(ax, az) - (F.BACK or 700)
    if math.abs(Side(cx, cz) - st) <= (F.LAT or 900) or math.abs(st - sf) <= (F.LAT or 900) or Along(cx, cz) > line + (F.BACK or 700) then return nil end
    local a = math.max(600, math.min(line, Along(cx, cz) + 1200))
    return MM.Clamp(hx + ux * a - uz * st, hz + uz * a + ux * st, 300)
end

-- the nearest building group not behind the squad (lab / build power biased); sticky (GONE_FRAC / SWITCH)
local function PickCluster(sq, cx, cz)
    local K = C.CLUSTER
    local fx, fz = MM.Foe()
    local myD = Dist(cx, cz, fx, fz)
    local t = sq.target
    local best, bs, cur, cs
    local kx, kz, kuid
    if (K.CMD_BIAS or 0) > 0 then kx, kz, kuid = CmdPos() end
    local cands = Clusters()
    local AV, ax, az, my = C.AVOID, nil, nil, 1
    if AV then
        ax, az = FrontPos()
        my = 0
        for uid in pairs(sq.members) do local ud = UnitDefs[Spring.GetUnitDefID(uid) or -1]; my = my + ((ud and ud.metalCost) or 0) end
        my = math.max(1, my)
    end
    if kx then        -- the commander itself is a candidate (a cluster of one, CMD_BIAS on top)
        local list = {}
        for i, cl in ipairs(cands) do list[i] = cl end
        list[#list + 1] = { key = "cmd", x = kx, z = kz, value = 1, n = 1, lab = false, bp = 0, cmd = true, uid = kuid }
        cands = list
    end
    for _, cl in ipairs(cands) do
        local s = ClusterScore(cl, cx, cz, kx, kz)
        if AV then
            if ax then s = s * (1 + (AV.K or 1.5) * math.max(0, 1 - Dist(cl.x, cl.z, ax, az) / (AV.R or 3000))) end
            s = s * (1 + (AV.THREAT or 1) * EI.ThreatAt(Spring.GetGameFrame(), cl.x, cl.z, "ground") / my)
        end
        if WAR and WAR.OnObjective(cl.x, cl.z) then s = s * (C.OBJ_W or 0.6) end      -- WAR: the push leans on the shared objective
        if t and t.key == cl.key then cur, cs = cl, s end
        if Dist(cl.x, cl.z, fx, fz) <= myD + C.AHEAD_SLACK and (not bs or s < bs) then best, bs = cl, s end
    end
    if cur and not cur.cmd and cur.value >= K.GONE_FRAC * (t.v0 or cur.value) and not (best and best ~= cur and bs < K.SWITCH * cs) then best = cur end
    if cur and cur.cmd and not (best and best ~= cur and bs < K.SWITCH * cs) then best = cur end
    if not best and kx then best = { key = "cmd", x = kx, z = kz, value = 1, n = 1, lab = false, bp = 0, cmd = true, uid = kuid } end   -- (behind us: still go for it)
    if not best then return { x = fx, z = fz, name = "the enemy start" } end
    if best.cmd then return { x = best.x, z = best.z, key = "cmd", uid = best.uid, cmd = true, name = "the enemy commander" } end
    local v0 = (t and t.key == best.key and t.v0) or best.value
    return { x = best.x, z = best.z, key = best.key, v0 = v0, value = best.value, n = best.n, lab = best.lab, bp = best.bp,
             name = string.format("cluster (%d buildings, %.0f metal%s)", best.n, best.value, best.lab and ", lab" or "") }
end

-- ── TARGET = "contest" ───────────────────────────────────────────────────────
local function SquadValue(sq)
    local v = 0
    for uid in pairs(sq.members) do
        local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if d then v = v + (d.metalCost or 0) + (d.energyCost or 0) / 70 end
    end
    return v
end
local function Grid(cell, pts)
    local cells, out = {}, {}
    for _, p in ipairs(pts) do
        local key = math.floor(p.x / cell) * 100003 + math.floor(p.z / cell)
        local e = cells[key]
        if not e then e = { key = key, v = 0, sx = 0, sz = 0, n = 0 }; cells[key] = e end
        e.v, e.sx, e.sz, e.n = e.v + p.v, e.sx + p.x * p.v, e.sz + p.z * p.v, e.n + 1
    end
    for _, e in pairs(cells) do if e.v > 0 then out[#out + 1] = { key = e.key, x = e.sx / e.v, z = e.sz / e.v, v = e.v, n = e.n } end end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end
function M.PickContest(sq, cx, cz)
    local K = C.CONTEST or {}
    local frame = Spring.GetGameFrame()
    local V = math.max(1, SquadValue(sq))
    local odds, cell = K.ODDS or 1.0, K.CELL or 800
    local cands = {}
    local armies = {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.mobile and not c.air and c.armed and not c.scout and frame - rec.frame <= (K.ARMY_FRESH or 600) then armies[#armies + 1] = { x = rec.x, z = rec.z, v = c.value or 0 } end
    end
    for _, e in ipairs(Grid(cell, armies)) do cands[#cands + 1] = { kind = "army", key = "a" .. e.key, x = e.x, z = e.z, w = e.v * (K.W_ARMY or 1.5), v = e.v } end
    local wl = {}
    for _, w in ipairs((RB and RB.AllWrecks and RB.AllWrecks()) or {}) do if w.x and (w.metal or 0) > 0 then wl[#wl + 1] = { x = w.x, z = w.z, v = w.metal } end end
    for _, e in ipairs(Grid(cell, wl)) do
        if e.v >= (K.WRECK_MIN or 400) then cands[#cands + 1] = { kind = "wrecks", key = "w" .. e.key, x = e.x, z = e.z, w = e.v * (K.W_WRECK or 1.0), v = e.v } end
    end
    for _, cl in ipairs(Clusters()) do cands[#cands + 1] = { kind = "buildings", key = "b" .. cl.key, x = cl.x, z = cl.z, w = cl.value * (K.W_BLD or 0.5), v = cl.value } end
    local best, bs, cur, cs
    local t = sq.target
    sq.ban = sq.ban or {}
    for _, cd in ipairs(cands) do
        local threat = EI.ThreatAt(frame, cd.x, cd.z, "ground") or 0
        if threat <= V / odds and not (sq.ban[cd.key] and frame < sq.ban[cd.key]) then
            local sc = cd.w / (1 + Dist(cx, cz, cd.x, cd.z) / C.DIST_SCALE)
            if t and t.ckey == cd.key then cur, cs = cd, sc end
            if not bs or sc > bs then best, bs = cd, sc end
        end
    end
    if cur and best ~= cur and bs < (K.STICK or 1.4) * cs then best = cur end
    if not best then
        local cl = PickCluster(sq, cx, cz)
        if cl.key and sq.ban["b" .. cl.key] and frame < sq.ban["b" .. cl.key] then
            local fx, fz = MM.Foe()
            return { x = fx, z = fz, name = "the enemy start (nothing it can take on; the nearest building group was empty)" }
        end
        cl.ckey = cl.key and ("b" .. cl.key) or nil
        cl.name = "(nothing it can take on) " .. tostring(cl.name)
        return cl
    end
    return { x = best.x, z = best.z, key = best.key, ckey = best.key, kind = best.kind,
             name = string.format("%s (%.0f) [squad %.0f]", best.kind, best.v, V) }
end

-- ── REZ: the squads' rez bots ─────────────────────────────────────────────────
local function RezBP(uid)
    local d = (uid and UnitDefs[Spring.GetUnitDefID(uid) or -1]) or UnitDefNames[ROLES.Get("rez_bot")]
    return math.max(1, (d and d.buildSpeed) or 100)
end
local function MaxUnits() return Game and Game.maxUnits or 32000 end

function M.InstallRezJob()
    if RB.RemoveJob then RB.RemoveJob("push") end
    RB.AddJob{ name = "push", prio = R.PRIO, urgent = true,
        find = function(bot)
            if assign[bot.uid] and RB.ClearR(bot.x, bot.z, R.EVADE_R) then return { fid = bot.uid } end
        end,
        valid = function(bot, st) return assign[bot.uid] ~= nil and RB.ClearR(bot.x, bot.z, R.EVADE_R) end,
        claim = function(bot, st) return assign[bot.uid] end,
    }
end

-- a point at most `tries` x 150 back toward home until clear of the enemy by CLEAR
local function ClearBack(x, z)
    local hx, hz = MM.Home()
    for _ = 1, 6 do
        if RB.ClearR(x, z, R.CLEAR) then return x, z end
        local d = Dist(x, z, hx, hz)
        if d < 1 then break end
        x, z = x + (hx - x) / d * 150, z + (hz - z) / d * 150
    end
    return x, z
end

-- ── JOB_MAX: focused rez-bot jobs ──────────────────────────────────────────────
local lastJob = {}       -- [bot] = the job key it had last pass ("r<unit>" repair, "w<feature>" wreck)
local raised = {}        -- [unit] = { sid, untilF }: units the push's bots resurrected (healed as repair jobs)
local raisedStat = { n = 0, metal = 0 }
local rateLogged = false

-- unit_runtime UnitCreated: a unit whose builder is one of the push's bots was resurrected by it; the bots on that wreck heal it next
function M.NoteCreated(uid, defID, builderID)
    if not (R and R.JOB_MAX and builderID and adopted[builderID]) then return end
    raised[uid] = { sid = adopted[builderID], untilF = Spring.GetGameFrame() + (R.RAISED_S or 60) * 30 }
    local d = UnitDefs[defID]
    raisedStat.n, raisedStat.metal = raisedStat.n + 1, raisedStat.metal + ((d and d.metalCost) or 0)
    local key = lastJob[builderID]
    if key then for b, k in pairs(lastJob) do if k == key then lastJob[b] = "r" .. uid end end end
end

local function DefR(d) return (d and d.radius) or 16 end

-- c = { id, frame, mine, mem, memSet, hurt, wr, busy, bp, mu, cx, cz, hx, hz, qx, qz, rearH } -> free bots, repairs, rezzes, info
local t2LabDefs = nil
function M.ReclaimMode(frame, id, sq, wMetal, cx, cz)
    local K = R.RECLAIM
    local v = SquadValue(sq)
    sq.vh = sq.vh or {}
    local vh = sq.vh
    vh[#vh + 1] = { f = frame, v = v }
    while #vh > 1 and frame - vh[1].f > 1800 do table.remove(vh, 1) end
    local old = vh[1].v
    local thinning = v < (1 - (K.THIN or 0.2)) * old
    local why
    if not thinning then
        if not t2LabDefs then
            t2LabDefs = {}
            for did, d in pairs(UnitDefs) do if d.isFactory and tonumber((d.customParams or {}).techlevel or 1) == 2 then t2LabDefs[#t2LabDefs + 1] = did end end
        end
        local cur, stor = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
        local noT2 = #t2LabDefs > 0 and #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), t2LabDefs) or {}) == 0
        if noT2 and frame >= (K.TECH_FROM or 14400) and (cur or 0) < (K.TECH_M or 3000) then why = "tech"
        elseif wMetal >= (K.PILE or 3000) then why = "pile"
        elseif v >= (K.STRONG or 1.5) * math.max(1, EI.ThreatAt(frame, cx, cz, "ground") or 0) then why = "strong" end
    end
    local want = why ~= nil
    if sq.rcMode ~= nil and want ~= sq.rcMode and frame - (sq.rcF or -1e9) < (K.HOLD_S or 15) * 30 then return sq.rcMode end
    if want ~= sq.rcMode then
        sq.rcMode, sq.rcF = want, frame
        Spring.Echo(string.format("[PUSH] %s squad #%d rez bots %s (%s; squad %.0f, 60 s ago %.0f, wrecks %.0f)", Clock(frame), id,
            want and "RECLAIM" or "resurrect", why or (thinning and "thinning" or "nothing to pay for"), v, old, wMetal))
    end
    return want
end

function M.JobAssign(c)
    local JM, JS = R.JOB_MAX, R.JOB_S or 6
    local jobs = {}
    local function Need(work, rate) return math.max(1, math.min(JM, math.ceil(work / math.max(1, rate * JS)))) end
    local function RepairJob(uid, x, z, h, d, isRaised)
        local rate = c.bp * (d.health or 1) / math.max(1, d.buildTime or 1)        -- (one bot's heal rate, hp/s)
        if not rateLogged then rateLogged = true; Log(c.frame, "rez: one bot heals a %s at %.0f hp/s", d.name or "?", rate) end
        jobs[#jobs + 1] = { key = "r" .. uid, kind = "repair", tid = uid, x = x, z = z, need = Need((1 - h) * (d.health or 0), rate),
                            n = 0, tr = DefR(d), bots = {}, raised = isRaised }
    end
    for _, m in ipairs(c.hurt) do
        local d = UnitDefs[Spring.GetUnitDefID(m.uid) or -1]
        if d then RepairJob(m.uid, m.x, m.z, m.h, d, false) end
    end
    for uid, r in pairs(raised) do
        if r.sid == c.id and c.frame <= r.untilF and not c.memSet[uid] then
            local hp, mx = Spring.GetUnitHealth(uid)
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            local x, _, z = Spring.GetUnitPosition(uid)
            if hp and mx and mx > 0 and d and x and hp / mx < R.REPAIR_BELOW then RepairJob(uid, x, z, hp / mx, d, true) end
        end
    end
    for _, w in ipairs(c.wr) do
        local room = (w.bt and Need(w.bt, c.bp) or 1) - (c.busy[w.fid] or 0)
        if room > 0 then
            jobs[#jobs + 1] = { key = "w" .. w.fid, kind = w.bt and "rez" or "reclaim", fid = w.fid, x = w.x, z = w.z, need = room, n = 0, tr = 24, bots = {} }
        end
    end
    table.sort(jobs, function(a, b) return a.key < b.key end)
    -- greedy over (bot, job): nearest, sticky, started first; repair before the rest
    local free = {}
    for _, b in ipairs(c.mine) do free[#free + 1] = b end
    local function Cost(b, j)
        local cost = Dist(b.x, b.z, j.x, j.z)
        if lastJob[b.uid] == j.key then cost = cost - (R.STICK or 300) end
        if j.n > 0 then cost = cost - (R.STARTED or 200) end
        if j.kind ~= "repair" then cost = cost + (R.REZ_EXTRA or 400) end
        return cost
    end
    local function Greedy(open)
        while #free > 0 do
            local bi, bj, bc
            for i, b in ipairs(free) do
                for _, j in ipairs(jobs) do
                    if open(j) then
                        local cc = Cost(b, j)
                        if not bc or cc < bc then bi, bj, bc = i, j, cc end
                    end
                end
            end
            if not bi then break end
            local b = table.remove(free, bi)
            bj.n = bj.n + 1
            bj.bots[#bj.bots + 1] = b
        end
    end
    Greedy(function(j) return j.n < j.need end)
    Greedy(function(j) return j.n > 0 and j.kind ~= "reclaim" and j.n + (j.fid and c.busy[j.fid] or 0) < JM end)    -- leftovers stack on started jobs
    -- orders
    local nr, nz, nJobs, nBots = 0, 0, 0, 0
    for _, j in ipairs(jobs) do
        if j.n > 0 then
            nJobs, nBots = nJobs + 1, nBots + j.n
            local cmd, tgt
            if j.kind == "repair" then cmd, tgt, nr = CMD_REPAIR, j.tid, nr + j.n
            else
                cmd, tgt, nz = (j.kind == "rez") and CMD_RESURRECT or CMD_RECLAIM, j.fid + c.mu, nz + j.n
                c.busy[j.fid] = (c.busy[j.fid] or 0) + j.n
            end
            local tlat = (j.x - c.cx) * c.qx + (j.z - c.cz) * c.qz
            for k, b in ipairs(j.bots) do
                lastJob[b.uid] = j.key
                local spec = { role = "REZ", cmd = cmd, targetID = tgt }
                if R.STANDOFF then
                    -- a spot on the target's back side, STANDOFF clear of it and of the other members, in build reach
                    local bdef = UnitDefs[Spring.GetUnitDefID(b.uid) or -1]
                    local brr = DefR(bdef)
                    local dmax = ((bdef and bdef.buildDistance) or 128) + j.tr - 8
                    local d = math.min(R.STANDOFF + brr + j.tr, dmax)
                    local l = (k - (j.n + 1) / 2) * 40
                    local sx, sz
                    for _ = 0, 3 do
                        sx, sz = j.x - c.hx * d + c.qx * l, j.z - c.hz * d + c.qz * l
                        local close = false
                        for _, m in ipairs(c.mem) do
                            if m.uid ~= j.tid and (m.x - sx) ^ 2 + (m.z - sz) ^ 2 < (R.STANDOFF + brr + 20) ^ 2 then close = true; break end
                        end
                        if not close or d + 30 > dmax then break end
                        d = d + 30
                    end
                    sx, sz = MM.Clamp(sx, sz, 50)
                    spec = { role = "REZ", cmd = CMD_MOVE, x = sx, z = sz, eps = 60, queue = { { cmd = cmd, targetID = tgt } }, qkey = "j" .. j.key }
                    -- the way there: round behind the line when the job is well off to the side (DETOUR_LAT)
                    local blat = (b.x - c.cx) * c.qx + (b.z - c.cz) * c.qz
                    if math.abs(blat - tlat) > (R.DETOUR_LAT or 1e9) and Dist(b.x, b.z, j.x, j.z) > 250 then
                        local vx, vz = ClearBack(MM.Clamp(c.cx + c.hx * (c.rearH - R.BACK) + c.qx * tlat, c.cz + c.hz * (c.rearH - R.BACK) + c.qz * tlat, 100))
                        spec = { role = "REZ", cmd = CMD_MOVE, x = vx, z = vz, queue = { { cmd = CMD_MOVE, x = sx, z = sz }, { cmd = cmd, targetID = tgt } },
                                 qkey = "v" .. j.key }
                    end
                end
                assign[b.uid] = spec
            end
        end
    end
    for uid, r in pairs(raised) do if c.frame > r.untilF or not Spring.GetUnitDefID(uid) then raised[uid] = nil end end
    return free, nr, nz, string.format("jobs %d, %.1f bots/job", nJobs, nJobs > 0 and nBots / nJobs or 0)
end

local rezLabDefs = nil   -- FRONT_LABS: the lab types that can make a rez bot
local labHold = nil      -- LABS_PER: the recent bot-lab wants (the highest of LABS_HOLD_S counts)
local prevRepair = {}     -- [bot] = the Pounder it repaired last second (kept while still hurt: no churn)
local rezLogF = -1e9
-- PUSH HEALTH / WRECK TIME (2026-11-30, user: "the goal would be most units above 40% hp and 80% total hp of the push group, and wrecks that we
-- control being rezzed in ~15 seconds"): averaged over each LOG_EVERY window, then logged and reset.
local hstat = { n = 0, f40 = 0, tot = 0 }
local wSeen, wLast = {}, {}    -- [wreck] = first frame it was behind a pushing squad's front / last frame it was
local wAges = {}               -- ages (s) of the wrecks that went (raised or eaten) this window
local function Median(t, q)
    if #t == 0 then return 0 end
    local c = {}
    for i, v in ipairs(t) do c[i] = v end
    table.sort(c)
    return c[math.max(1, math.ceil(#c * (q or 0.5)))]
end
local function RezUpdate(frame)
    assign = {}
    local bots = RC.Members() or {}
    local isBot = {}
    for _, uid in ipairs(bots) do isBot[uid] = true end
    for uid, sid in pairs(adopted) do
        if not isBot[uid] or not squads[sid] then adopted[uid] = nil end
    end
    local wl = (RB.AllWrecks and RB.AllWrecks()) or {}
    local bp = RezBP(bots[1])
    local mu = MaxUnits()
    local totalWant, totalHave, nRep, nRez, nWait = 0, 0, 0, 0, 0
    local order = {}
    for id in pairs(squads) do order[#order + 1] = id end
    table.sort(order)
    local logRows = {}
    local busy = {}       -- [wreck] = push bots on it, over ALL squads (two squads never split one wreck past its cap)
    for _, id in ipairs(order) do
        local sq = squads[id]
        local cx, cz = Centroid(sq)
        if cx then
            -- the squad: hp, rear, missing hp in build time
            local mem, rear, rx, rz, repairT = {}, nil, nil, nil, 0
            for uid in pairs(sq.members) do
                local x, _, z = Spring.GetUnitPosition(uid)
                local hp, mx = Spring.GetUnitHealth(uid)
                if x and hp and mx and mx > 0 then
                    local h, f = hp / mx, MM.Forward(x, z)
                    mem[#mem + 1] = { uid = uid, x = x, z = z, h = h, hp = hp, mx = mx }
                    if not rear or f < rear then rear, rx, rz = f, x, z end
                    if h < R.REPAIR_BELOW then
                        local ud = UnitDefs[Spring.GetUnitDefID(uid) or -1]
                        repairT = repairT + (1 - h) * ((ud and ud.buildTime) or 0)
                    end
                end
            end
            table.sort(mem, function(a, b) return a.uid < b.uid end)
            -- the squad's own frame: heading (hx, hz), sideways (qx, qz); each member's forward f / sideways lat; the rear and front rows
            local hx, hz = sq.ux, sq.uz
            if not hx then
                local fx, fz = MM.Foe()
                local d = math.max(1, Dist(cx, cz, fx, fz))
                hx, hz = (fx - cx) / d, (fz - cz) / d
            end
            local qx, qz = -hz, hx
            local rearH, frontH
            for _, m in ipairs(mem) do
                m.f, m.lat = (m.x - cx) * hx + (m.z - cz) * hz, (m.x - cx) * qx + (m.z - cz) * qz
                if not (sq.join and sq.join[m.uid]) then
                    if not rearH or m.f < rearH then rearH = m.f end
                    if not frontH or m.f > frontH then frontH = m.f end
                end
            end
            rearH, frontH = rearH or 0, frontH or 0
            -- the wrecks it has pushed past: behind its FRONT row, near it, clear of the enemy
            local wr, rezT, wMetal = {}, 0, 0
            if rear and sq.state == "push" then
                for _, w in ipairs(wl) do
                    if Dist(w.x, w.z, cx, cz) <= R.R and (w.x - cx) * hx + (w.z - cz) * hz <= frontH + R.FRONT_SLACK and RB.ClearR(w.x, w.z, R.CLEAR) then
                        local name = Spring.GetFeatureResurrect and Spring.GetFeatureResurrect(w.fid)
                        local ud = name and name ~= "" and UnitDefNames[name]
                        local bt = ud and ud.buildTime or nil
                        wr[#wr + 1] = { fid = w.fid, x = w.x, z = w.z, metal = w.metal, bt = bt }
                        rezT, wMetal = rezT + (bt or 0), wMetal + w.metal
                    end
                end
            end
            -- REZ RECLAIM (2026-12-16, user: "rez bots heal like heavy push did and resurrect if there are enough and the main contest group is thining
            -- out.  Else you want to reclaim enough to keep the eco running at max speed and pay for tech ... reclaim 3k for the t2 air lab then go
            -- back to rezing and then if the main contest group is stronger then the enemy you could reclaim a little bit more ... mixing in small
            -- bursts of reclaim if the wreck field is really piling up and units are not desperately needed"): the squad's wrecks are RECLAIMED
            -- instead of raised while it is not thinning (its value did not fall THIN in the last 60 s) and one of: no T2 lab of ours yet from
            -- TECH_FROM and the bank under TECH_M (pay for the tech), the wrecks behind it hold PILE metal, or it is STRONG x the enemy ground
            -- threat at its centre.  A mode holds at least HOLD_S.  { THIN = 0.2, TECH_FROM = 8 * 60 * 30, TECH_M = 3000, PILE = 3000, STRONG = 1.5, HOLD_S = 15 }
            if R.RECLAIM and #wr > 0 and sq.state == "push" then
                if M.ReclaimMode(frame, id, sq, wMetal, cx, cz) then for _, w in ipairs(wr) do w.bt = nil end end
            end
            -- (health / wreck time stats: pushing squads only)
            if sq.state == "push" and #mem > 0 then
                local n40, hs, ms = 0, 0, 0
                for _, m in ipairs(mem) do
                    if m.h >= 0.4 then n40 = n40 + 1 end
                    hs, ms = hs + m.hp, ms + m.mx
                end
                hstat.n, hstat.f40, hstat.tot = hstat.n + 1, hstat.f40 + n40 / #mem, hstat.tot + (ms > 0 and hs / ms or 1)
                for _, w in ipairs(wr) do
                    wSeen[w.fid] = wSeen[w.fid] or frame
                    wLast[w.fid] = frame
                end
            end
            -- want: build time to heal it in REPAIR_S + to raise the wrecks in REZ_S, MIN..MAX; it falls only after HOLD_S
            local want = math.ceil(repairT / (bp * R.REPAIR_S) + rezT / (bp * R.REZ_S))
            if R.ESCORT_PER then want = math.max(want, math.ceil(#mem / R.ESCORT_PER)) end      -- (the standing escort)
            if C.LAUNCH and sq.state == "form" then want = math.max(want, C.LAUNCH.REZ or 0) end  -- (LAUNCH: the rez bots it waits for)
            want = math.max(R.MIN, math.min(math.max(R.MAX, math.ceil(#mem * (R.MAX_FRAC or 0))), want))   -- (MAX_FRAC: a big ONE_GROUP squad may take more)
            if R.CAP then want = math.min(want, R.CAP) end      -- (CAP, 2026-12-16: game t1g_46c had 104 rez bots behind 342 Brutes; the user's own game ~20)
            if not sq.rezWant or want >= sq.rezWant then sq.rezWant, sq.rezWantF = want, frame
            elseif frame - (sq.rezWantF or frame) >= R.HOLD_S * 30 then sq.rezWant, sq.rezWantF = want, frame end
            want = sq.rezWant
            -- adopted bots: let go of the extras (furthest first), take free ones (nearest first)
            local mine = {}
            for uid, sid in pairs(adopted) do
                if sid == id then
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x then mine[#mine + 1] = { uid = uid, x = x, z = z, d = Dist(x, z, cx, cz) } end
                end
            end
            table.sort(mine, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.uid < b.uid end)
            while #mine > want do adopted[table.remove(mine).uid] = nil end
            if #mine < want then
                local cand = {}
                for _, uid in ipairs(bots) do
                    local st = RB.State and RB.State(uid)
                    if not adopted[uid] and not (st and (st.job == "patient" or st.job == "home")) then
                        local x, _, z = Spring.GetUnitPosition(uid)
                        -- (2026-11-30) a bot the push's own lab order made (lab_orders Origin "push:rez") is the push's wherever it was built: 20-34 of them sat in
                        -- the reclaim pool from 15:00 in the sweep games while the push was short (ADOPT_R only kept far POOL bots out)
                        local LO = WG and WG.LabOrders
                        local ours = LO and LO.Origin and LO.Origin(uid) == "push:rez"
                        if x and (ours or not R.ADOPT_R or Dist(x, z, cx, cz) <= R.ADOPT_R) then cand[#cand + 1] = { uid = uid, x = x, z = z, d = Dist(x, z, cx, cz) - (ours and 1e6 or 0) } end
                    end
                end
                table.sort(cand, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.uid < b.uid end)
                for _, c in ipairs(cand) do
                    if #mine >= want then break end
                    adopted[c.uid] = id
                    mine[#mine + 1] = c
                end
            end
            totalWant, totalHave = totalWant + want, totalHave + #mine
            local free, hurt, nr, nz, nw, jinfo = {}, {}, 0, 0, 0, ""
            if R.JOB_MAX then
                for _, m in ipairs(mem) do if m.h < R.REPAIR_BELOW then hurt[#hurt + 1] = m end end
                local memSet = {}
                for _, m in ipairs(mem) do memSet[m.uid] = true end
                free, nr, nz, jinfo = M.JobAssign{ id = id, frame = frame, mine = mine, mem = mem, memSet = memSet, hurt = hurt, wr = wr, busy = busy,
                                                   bp = bp, mu = mu, cx = cx, cz = cz, hx = hx, hz = hz, qx = qx, qz = qz, rearH = rearH }
            else
                -- orders: 1. one bot per hurt Pounder, lowest hp first (its last bot keeps it)
                free = {}
                for _, b in ipairs(mine) do free[#free + 1] = b end
                local function Take(x, z, prefer)
                    local bi, bd
                    for i, b in ipairs(free) do
                        if prefer and prevRepair[b.uid] == prefer then bi = i; break end
                        local d = Dist(b.x, b.z, x, z)
                        if not bd or d < bd then bi, bd = i, d end
                    end
                    return bi and table.remove(free, bi)
                end
                hurt = {}
                for _, m in ipairs(mem) do if m.h < R.REPAIR_BELOW then hurt[#hurt + 1] = m end end
                table.sort(hurt, function(a, b) if a.h ~= b.h then return a.h < b.h end return a.uid < b.uid end)
                nr, nz, nw = 0, 0, 0
                -- a repair from behind the line: a bot well off to the side first walks to the point BACK behind the rear row level with its target
                local function RepairSpec(b, m)
                    local blat = (b.x - cx) * qx + (b.z - cz) * qz
                    if math.abs(blat - m.lat) > (R.DETOUR_LAT or 1e9) and Dist(b.x, b.z, m.x, m.z) > 250 then
                        local vx, vz = ClearBack(MM.Clamp(cx + hx * (rearH - R.BACK) + qx * m.lat, cz + hz * (rearH - R.BACK) + qz * m.lat, 100))
                        return { role = "REZ", cmd = CMD_MOVE, x = vx, z = vz, queue = { { cmd = CMD_REPAIR, targetID = m.uid } }, qkey = "via" .. m.uid }
                    end
                    return { role = "REZ", cmd = CMD_REPAIR, targetID = m.uid }
                end
                for _, m in ipairs(hurt) do
                    local b = Take(m.x, m.z, m.uid)
                    if not b then break end
                    assign[b.uid] = RepairSpec(b, m)
                    prevRepair[b.uid] = m.uid
                    nr = nr + 1
                end
                -- 2. the rest raise the wrecks behind (big ones take several bots)
                if #free > 0 and #wr > 0 then
                    local rest = free
                    free = {}
                    for _, b in ipairs(rest) do
                        local best, bs
                        for _, w in ipairs(wr) do
                            local cap = math.max(1, math.ceil((w.bt or 0) / (bp * R.REZ_S)))
                            if (busy[w.fid] or 0) < cap then
                                local s = w.metal / (Dist(b.x, b.z, w.x, w.z) + R.DIST_K)
                                if not bs or s > bs then best, bs = w, s end
                            end
                        end
                        if best then
                            busy[best.fid] = (busy[best.fid] or 0) + 1
                            assign[b.uid] = { role = "REZ", cmd = best.bt and CMD_RESURRECT or CMD_RECLAIM, targetID = best.fid + mu }
                            prevRepair[b.uid] = nil
                            nz = nz + 1
                        else free[#free + 1] = b end
                    end
                end
                -- 3. spare bots: the lowest-hp Pounder too
                if hurt[1] then
                    for _, b in ipairs(free) do
                        assign[b.uid] = RepairSpec(b, hurt[1])
                        nr = nr + 1
                    end
                    free = {}
                end
            end
            -- 4. nothing to do: wait BACK behind the rear, across the way it goes
            if #free > 0 and rx then
                local ux, uz = sq.ux, sq.uz
                if not ux then
                    local fx, fz = MM.Foe()
                    local d = math.max(1, Dist(cx, cz, fx, fz))
                    ux, uz = (fx - cx) / d, (fz - cz) / d
                end
                local px, pz = -uz, ux
                for k, b in ipairs(free) do
                    local l = (k - (#free + 1) / 2) * R.SPREAD
                    local x, z = ClearBack(MM.Clamp(rx - ux * R.BACK + px * l, rz - uz * R.BACK + pz * l, 100))
                    assign[b.uid] = { role = "REZ", cmd = CMD_MOVE, x = x, z = z }
                    prevRepair[b.uid] = nil
                    nw = nw + 1
                end
            end
            nRep, nRez, nWait = nRep + nr, nRez + nz, nWait + nw
            logRows[#logRows + 1] = string.format("#%d %s want=%d have=%d repair=%d rez=%d wait=%d (hurt %d, missing %.0fs of build; %d wrecks %.0f metal, %.0fs)%s",
                id, sq.state, want, #mine, nr, nz, nw, #hurt, repairT / bp, #wr, wMetal, rezT / bp, jinfo ~= "" and (" " .. jinfo) or "")
        end
    end
    for uid in pairs(prevRepair) do if not adopted[uid] then prevRepair[uid] = nil end end
    for uid in pairs(lastJob) do if not adopted[uid] then lastJob[uid] = nil end end
    -- the wrecks the push bots work are off limits to rez_broker's own wreck job (it would reclaim what they resurrect)
    if RB.SetForeign then
        local set = {}
        for fid in pairs(busy) do set[fid] = true end
        RB.SetForeign(set)
    end
    do
        local alive = {}
        for _, w in ipairs(wl) do alive[w.fid] = true end
        for fid, f0 in pairs(wSeen) do
            if not alive[fid] then
                if frame - (wLast[fid] or f0) <= 90 then wAges[#wAges + 1] = (frame - f0) / 30 end    -- (it went while behind the front)
                wSeen[fid], wLast[fid] = nil, nil
            elseif frame - (wLast[fid] or f0) > 300 then wSeen[fid], wLast[fid] = nil, nil end    -- (out of the zone for 10 s: not ours to time)
        end
    end
    local mb = WG and WG.MetalBot
    local LO = WG and WG.LabOrders
    if R.FRONT_LABS and LO then
        -- FRONT_LABS: the shortfall from the labs nearest the squads (the shared rez room is not told: no double order)
        local front = {}
        local rd = UnitDefNames[ROLES.Get("rez_bot")]
        if rd then
            rezLabDefs = rezLabDefs or (function()
                local out = {}
                for id, d in pairs(UnitDefs) do
                    if d.isFactory then
                        for _, o in ipairs(d.buildOptions or {}) do if o == rd.id then out[#out + 1] = id; break end end
                    end
                end
                return out
            end)()
            local labs = {}
            for _, lid in ipairs(Spring.GetTeamUnitsByDefs(teamID, rezLabDefs) or {}) do
                if not Spring.GetUnitIsBeingBuilt(lid) then
                    local lx, _, lz = Spring.GetUnitPosition(lid)
                    if lx then
                        local best
                        for _, id in ipairs(order) do
                            local cx, cz = Centroid(squads[id])
                            if cx then local d = Dist(lx, lz, cx, cz); if not best or d < best then best = d end end
                        end
                        if best then labs[#labs + 1] = { id = lid, d = best } end
                    end
                end
            end
            table.sort(labs, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end)
            for k = 1, math.min(R.FRONT_LABS, #labs) do front[labs[k].id] = true end
        end
        -- LABS_PER: the spine's bot labs for the push, at the push
        if R.LABS_PER and rd and rezLabDefs[1] then
            local n = math.max(R.LABS_MIN or 1, math.min(R.LABS_MAX or 6, math.ceil(totalWant / R.LABS_PER)))
            labHold = labHold or {}
            labHold[#labHold + 1] = { f = frame, n = n }
            while labHold[1] and frame - labHold[1].f > (R.LABS_HOLD_S or 120) * 30 do table.remove(labHold, 1) end
            for _, h in ipairs(labHold) do n = math.max(n, h.n) end
            local px, pz
            for _, id in ipairs(order) do
                local sq = squads[id]
                if sq.state == "push" then px, pz = Centroid(sq); break end
            end
            if not px then px, pz = Rally(frame) end
            local labName = (R.LAB and UnitDefNames[R.LAB] and R.LAB) or UnitDefs[rezLabDefs[1]].name
            if mb then
                mb.push = mb.push or {}
                mb.push.labWant, mb.push.labF = { [labName] = { n = n, x = px, z = pz } }, frame
            end
        end
        local short = totalWant - totalHave
        if rd and short > 0 and next(front) then
            LO.Request("push:rez", { picks = { rd.name }, n = short, tier = R.TIER or "normal", where = function(lab) return front[lab.id] == true end, require = false })
        else
            LO.Drop("push:rez")
        end
        if mb then mb.push = mb.push or {}; mb.push.rezWant, mb.push.rezHave, mb.push.frame = 0, totalHave, frame end
    elseif mb then mb.push = mb.push or {}; mb.push.rezWant, mb.push.rezHave, mb.push.frame = totalWant, totalHave, frame end
    if frame - rezLogF >= C.LOG_EVERY and #logRows > 0 then
        rezLogF = frame
        Log(frame, "rez: want %d, have %d (repair %d, rez %d, wait %d; raised %d units, %.0f metal) -- %s", totalWant, totalHave, nRep, nRez, nWait,
            raisedStat.n, raisedStat.metal, table.concat(logRows, "; "))
        -- the user's targets: >= most units above 40% hp, total hp >= 80%, wrecks raised in ~15 s
        local oldest, waiting = 0, 0
        for fid, f0 in pairs(wSeen) do waiting = waiting + 1; oldest = math.max(oldest, (frame - f0) / 30) end
        -- (always on, not the PUSH channel: it is the push's tracking measure, tracking_log #16; one row per 30 s; with it the rez bots' have / want)
        Spring.Echo(string.format("[PUSH] %d:%02d health: units >= 40%% hp %.0f%%, total hp %.0f%% (%d samples); wrecks: %d went, age median %.0fs p90 %.0fs; %d waiting, oldest %.0fs; rez have %d / want %d",
            math.floor(frame / 1800), math.floor(frame / 30) % 60,
            hstat.n > 0 and 100 * hstat.f40 / hstat.n or 0, hstat.n > 0 and 100 * hstat.tot / hstat.n or 0, hstat.n,
            #wAges, Median(wAges, 0.5), Median(wAges, 0.9), waiting, oldest, totalHave, totalWant))
        hstat, wAges = { n = 0, f40 = 0, tot = 0 }, {}
    end
end

-- ── AA: the squads' Lashers ───────────────────────────────────────────────────
local aaLogF = -1e9

-- UnitFinished (unit_runtime, before the ground-AA screen takes every Lasher): a new AA unit joins the squad shortest of them; false = not ours
function M.TakeAA(uid, defID)
    if not (AAC and defID == aaDef) then return false end
    local n = {}
    for _, sid in pairs(aaOf) do n[sid] = (n[sid] or 0) + 1 end
    local best, bs
    for id, sq in pairs(squads) do
        local short = math.ceil(Count(sq) / AAC.PER) - (n[id] or 0)
        if short > 0 and (not bs or short > bs or (short == bs and id < best)) then best, bs = id, short end
    end
    if not best then return false end
    aaOf[uid] = best
    return true
end
local function AAUpdate(frame)
    -- the squads and what each is short of
    local order = {}
    for id in pairs(squads) do order[#order + 1] = id end
    table.sort(order)
    local want, have, wantAll = {}, {}, 0
    for _, id in ipairs(order) do
        want[id] = math.ceil(Count(squads[id]) / AAC.PER)
        have[id] = 0
        wantAll = wantAll + want[id]
    end
    -- the Lashers: keep the live ones of live squads, collect the free ones
    local free = {}
    for _, uid in ipairs(Spring.GetTeamUnitsByDefs(teamID, { aaDef }) or {}) do
        if not Spring.GetUnitIsBeingBuilt(uid) and Mine(uid) then
            local sid = aaOf[uid]
            if sid and squads[sid] and have[sid] < want[sid] then have[sid] = have[sid] + 1
            else aaOf[uid] = nil; free[#free + 1] = uid end
        else aaOf[uid] = nil end
    end
    for uid, sid in pairs(aaOf) do if not Alive(uid) then aaOf[uid] = nil end end
    -- free ones join the squad shortest of them (forming squads too), nearest first
    for _, uid in ipairs(free) do
        local ux, _, uz = Spring.GetUnitPosition(uid)
        local best, bs
        for _, id in ipairs(order) do
            local short = want[id] - have[id]
            if short > 0 and ux then
                local cx, cz = Centroid(squads[id])
                local s = short * 1e6 - (cx and Dist(ux, uz, cx, cz) or 0)
                if not bs or s > bs then best, bs = id, s end
            end
        end
        if best then aaOf[uid] = best; have[best] = have[best] + 1 end
    end
    -- orders: MOVE behind the squad's centre (forming: behind the rally line), spread across its way
    local haveAll = 0
    for _, id in ipairs(order) do
        local sq = squads[id]
        local cx, cz = Centroid(sq)
        if sq.state == "form" then cx, cz = Rally(frame) end
        local list = {}
        for uid, sid in pairs(aaOf) do if sid == id then list[#list + 1] = uid end end
        table.sort(list)
        haveAll = haveAll + #list
        if cx and #list > 0 then
            local ux, uz = sq.ux, sq.uz
            if not ux or sq.state == "form" then
                local fx, fz = MM.Foe()
                local d = math.max(1, Dist(cx, cz, fx, fz))
                ux, uz = (fx - cx) / d, (fz - cz) / d
            end
            -- (2026-11-30, user: "keep them ~100 elmos behind the pounders"): BACK behind the rearmost core Pounder, not behind the centre
            if sq.state == "push" then
                local rear
                for uid in pairs(sq.members) do
                    if not (sq.join and sq.join[uid]) then
                        local x, _, z = Spring.GetUnitPosition(uid)
                        if x then local f = (x - cx) * ux + (z - cz) * uz; if not rear or f < rear then rear = f end end
                    end
                end
                if rear then cx, cz = cx + ux * rear, cz + uz * rear end
            end
            local px, pz = -uz, ux
            for k, uid in ipairs(list) do
                local l = (k - (#list + 1) / 2) * AAC.SPREAD
                local x, z = MM.Clamp(cx - ux * AAC.BACK + px * l, cz - uz * AAC.BACK + pz * l, 150)
                Claim(frame, uid, CMD_MOVE, x, z)
            end
        end
    end
    -- the labs: the shortfall
    local LO = WG and WG.LabOrders
    if LO then
        local short = wantAll - haveAll          -- (lab_orders takes off what is queued / building)
        if short > 0 then LO.Request("push:aa", { picks = { AAC.UNIT }, n = short, tier = AAC.TIER })
        else LO.Drop("push:aa") end
    end
    if frame - aaLogF >= C.LOG_EVERY and wantAll > 0 then
        aaLogF = frame
        Log(frame, "aa: %s want %d, with the squads %d", AAC.UNIT, wantAll, haveAll)
    end
end

function M.Update(frame)
    if not (ARMY and EI and MM and MM.Ready and MM.Ready()) or frame % C.EVERY ~= 0 or frame < C.FROM or #defList == 0 then return end
    -- members: drop the dead and the ones someone else took
    for id, sq in pairs(squads) do
        for uid in pairs(sq.members) do
            if not Alive(uid) or not Mine(uid) then sq.members[uid] = nil; of[uid] = nil end
        end
        if not next(sq.members) then
            if sq.state == "push" then Log(frame, "squad #%d is gone", id) end
            squads[id] = nil
        end
    end
    -- the forming squad
    local form
    for _, sq in pairs(squads) do if sq.state == "form" then form = sq end end
    -- ONE_GROUP: the oldest pushing squad is THE group; any other pushing squad folds into it, new units join it
    local G = C.ONE_GROUP
    local main
    if G then
        for id, sq in pairs(squads) do if sq.state == "push" and (not main or id < main.id) then main = sq end end
        if main then
            main.join = main.join or {}
            for id, sq in pairs(squads) do
                if sq ~= main and sq.state == "push" then
                    for uid in pairs(sq.members) do main.members[uid] = true; main.join[uid] = frame; of[uid] = main.id end
                    squads[id] = nil
                end
            end
        end
    end
    for _, uid in ipairs(Spring.GetTeamUnitsByDefs(teamID, defList) or {}) do
        if not of[uid] and not Spring.GetUnitIsBeingBuilt(uid) and Mine(uid) and main then
            main.members[uid] = true; main.join[uid] = frame; of[uid] = main.id
        elseif not of[uid] and not Spring.GetUnitIsBeingBuilt(uid) and Mine(uid) then
            if not form then
                form = { id = nextId, state = "form", members = {}, f0 = frame }
                squads[nextId] = form
                nextId = nextId + 1
            end
            form.members[uid] = true
            of[uid] = form.id
        end
    end
    -- forming: gather at the rally; go at MIN_N there (MAX_N at once, FORM_MIN after FORM_S)
    if form then
        local rx, rz = Rally(frame)
        local n, at, i = Count(form), 0, 0
        if C.RALLY_LINE then
            -- a line across the rally -> enemy way, in the units' sideways order (no crossing)
            local fx, fz = MM.Foe()
            local d = math.max(1, Dist(rx, rz, fx, fz))
            local px, pz = -(fz - rz) / d, (fx - rx) / d
            local list, uids = {}, {}
            for uid in pairs(form.members) do
                local ux, _, uz = Spring.GetUnitPosition(uid)
                if ux then
                    if Dist(ux, uz, rx, rz) <= C.RALLY_R then at = at + 1 end
                    list[#list + 1] = { uid = uid, lat = (ux - rx) * px + (uz - rz) * pz }
                    uids[#uids + 1] = uid
                end
            end
            table.sort(list, function(a, b) if a.lat ~= b.lat then return a.lat < b.lat end return a.uid < b.uid end)
            local sp = Spacing(uids)
            for k, e in ipairs(list) do
                local l = (k - (#list + 1) / 2) * sp
                local sx, sz = MM.Clamp(rx + px * l, rz + pz * l, 150)
                Claim(frame, e.uid, CMD_MOVE, sx, sz)
            end
        else
            for uid in pairs(form.members) do
                local ux, _, uz = Spring.GetUnitPosition(uid)
                if ux and Dist(ux, uz, rx, rz) <= C.RALLY_R then at = at + 1 end
                i = i + 1
                local a = i * 2.4
                Claim(frame, uid, CMD_MOVE, rx + math.cos(a) * 60 * math.sqrt(i), rz + math.sin(a) * 60 * math.sqrt(i))
            end
        end
        local go = at >= C.MIN_N or n >= C.MAX_N or (at >= C.FORM_MIN and frame - form.f0 >= C.FORM_S * 30)
        local why = ""
        local L = C.LAUNCH
        if L then
            -- LAUNCH: the support is at the rally too (or the wait is over)
            local nr, na = 0, 0
            local near2 = (L.NEAR or 700) ^ 2
            for uid, sid in pairs(adopted) do
                if sid == form.id then
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x and (x - rx) ^ 2 + (z - rz) ^ 2 <= near2 then nr = nr + 1 end
                end
            end
            for uid, sid in pairs(aaOf) do
                if sid == form.id then
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x and (x - rx) ^ 2 + (z - rz) ^ 2 <= near2 then na = na + 1 end
                end
            end
            local aaWant = AAC and math.ceil(n / AAC.PER) or 0
            local ready = at >= C.MIN_N and nr >= (L.REZ or 0) and na >= aaWant
            local timeout = at >= C.MIN_N and frame - form.f0 >= (L.MAX_WAIT_S or 75) * 30
            go = ready or timeout
            why = string.format(" (%s: %d rez, %d / %d Lashers at the rally, %ds formed)", ready and "ready" or "waited out", nr, na, aaWant,
                                math.floor((frame - form.f0) / 30))
        end
        if go then
            form.state, form.tf = "push", -1e9
            Log(frame, "squad #%d of %d goes from the rally (%d,%d)%s", form.id, n, rx, rz, why)
        end
    end
    -- pushing squads: merge the remnants, then attack-move a leg toward the target
    for id, sq in pairs(squads) do
        if sq.state == "push" then
            local cx, cz, n = Centroid(sq)
            if cx and n <= 1 then
                for oid, o in pairs(squads) do
                    if oid ~= id and o.state == "push" then
                        local ox, oz = Centroid(o)
                        if ox and Dist(cx, cz, ox, oz) <= C.MERGE_R then
                            for uid in pairs(sq.members) do o.members[uid] = true; of[uid] = oid end
                            sq.members = {}
                            break
                        end
                    end
                end
            end
            if cx and next(sq.members) then
                local t = sq.target
                if not t or frame - (sq.tf or -1e9) >= C.REPICK or (t.uid and not Alive(t.uid) and Dist(cx, cz, t.x, t.z) < 600) then
                    local nt = (C.TARGET == "contest") and M.PickContest(sq, cx, cz) or (C.TARGET == "cluster") and PickCluster(sq, cx, cz) or PickTarget(frame, cx, cz)
                    if not t or (nt.key or false) ~= (t.key or false) or Dist(nt.x, nt.z, t.x, t.z) > 300 then
                        Log(frame, "squad #%d (%d) -> %s at (%d,%d), %dm", id, n, tostring(nt.name or "?"), nt.x, nt.z, Dist(cx, cz, nt.x, nt.z))
                    end
                    sq.target, sq.tf = nt, frame
                    t = nt
                end
                local d = Dist(cx, cz, t.x, t.z)
                -- CONTEST STALE (2026-12-16, game t1g_46c: from 14:40 the 207-Brute squad stood on a building group 6.4k away that was gone --
                -- remembered through fog -- at 100% hp until 20:00): at its target with no enemy unit within STALE_R for STALE_S, the target is
                -- banned for BAN_S and the squad picks again at once
                local K = C.CONTEST
                if C.TARGET == "contest" and K and t.ckey and d <= (K.ARRIVE_R or 700) then
                    local near = Spring.GetUnitsInCylinder(cx, cz, K.STALE_R or 900, Spring.ENEMY_UNITS or -4) or {}
                    if #near > 0 then sq.quietF = nil
                    else
                        sq.quietF = sq.quietF or frame
                        if frame - sq.quietF >= (K.STALE_S or 20) * 30 then
                            sq.ban = sq.ban or {}
                            sq.ban[t.ckey] = frame + (K.BAN_S or 120) * 30
                            Log(frame, "squad #%d: nothing at its target %s (%d,%d) for %ds -- banned %ds, picking again", id, tostring(t.name), t.x, t.z,
                                K.STALE_S or 20, K.BAN_S or 120)
                            Spring.Echo(string.format("[PUSH] %s squad #%d target %s empty for %ds: banned, picking again", Clock(frame), id, tostring(t.kind or t.name), K.STALE_S or 20))
                            sq.quietF, sq.tf = nil, -1e9
                        end
                    end
                else
                    sq.quietF = nil
                end
                local lx, lz = t.x, t.z
                if d <= 300 and not t.key then lx, lz = MM.Foe() end      -- (at the target: on to the enemy base, still fighting on the way; a cluster: stay on it until it is cleared)
                local wx, wz = FlankPoint(cx, cz, t)
                if (wx ~= nil) ~= (sq.flank or false) then
                    sq.flank = wx ~= nil
                    Log(frame, "squad #%d %s", id, wx and string.format("goes round the front first, by (%d,%d)", wx, wz) or "is in its target's lane: in")
                end
                if wx then lx, lz = wx, wz end
                if C.LEG and d > C.LEG then lx, lz = cx + (t.x - cx) / d * C.LEG, cz + (t.z - cz) / d * C.LEG end
                lx, lz = MM.Clamp(lx, lz, 200)
                local A = C.ARC
                local dd = Dist(cx, cz, lx, lz)
                if dd > 1 then sq.ux, sq.uz = (lx - cx) / dd, (lz - cz) / dd end   -- (REZ: the bots wait behind, against this heading)
                if A and dd > 1 then
                    -- the arc: slots across the way to (lx, lz), in the units' current order left to right
                    local ux, uz = (lx - cx) / dd, (lz - cz) / dd
                    local px, pz = -uz, ux
                    local list = {}
                    for uid in pairs(sq.members) do
                        local x, _, z = Spring.GetUnitPosition(uid)
                        if x then list[#list + 1] = { uid = uid, lat = (x - cx) * px + (z - cz) * pz } end
                    end
                    table.sort(list, function(a, b) if a.lat ~= b.lat then return a.lat < b.lat end return a.uid < b.uid end)
                    local m = #list
                    local spacing = A.SPACING
                    if not spacing then
                        local w = 0
                        for _, e in ipairs(list) do
                            local ud = UnitDefs[Spring.GetUnitDefID(e.uid) or -1]
                            if ud then w = math.max(w, 8 * math.max(ud.xsize or 0, ud.zsize or 0)) end
                        end
                        spacing = math.max(16, w) + (A.GAP or 16)
                    end
                    -- ONE_GROUP: rows past ROW_N wide (k-th unit in sideways order -> row (k-1) % rows, column (k-1) // rows), staggered
                    local RW = G or C.ROWS
                    local rows = (RW and RW.ROW_N) and math.max(1, math.ceil(m / RW.ROW_N)) or 1
                    local cols = math.ceil(m / rows)
                    local half = math.max(1, (cols - 1) / 2) * spacing
                    local ahead = math.min(A.AHEAD or 400, dd)
                    local join, coreR2 = sq.join, ((G and G.CORE_R) or 900) ^ 2
                    -- MOVE_CLEAR: MOVE through empty ground, FIGHT where the enemy can shoot or at the target
                    local cmd = CMD_FIGHT
                    local MC = C.MOVE_CLEAR
                    if MC then
                        local val = 0
                        for uid in pairs(sq.members) do
                            local ud = UnitDefs[Spring.GetUnitDefID(uid) or -1]
                            val = val + ((ud and ud.metalCost) or 0)
                        end
                        local thr = EI.ThreatAt(frame, cx + ux * (MC.AHEAD or 300), cz + uz * (MC.AHEAD or 300), "ground")
                        local atT = Dist(cx, cz, t.x, t.z) <= (MC.AT_TARGET_R or 700)
                        if thr >= (MC.MIN_FRAC or 0.15) * val or atT then sq.fightF = frame end
                        local fight = frame - (sq.fightF or -1e9) <= (MC.HOLD_S or 6) * 30
                        cmd = fight and CMD_FIGHT or CMD_MOVE
                        if (sq.mode or "fight") ~= (fight and "fight" or "move") then
                            sq.mode = fight and "fight" or "move"
                            Log(frame, "squad #%d %s (threat ahead %.0f vs squad %.0f%s)", id, sq.mode:upper(), thr, val, atT and ", at its target" or "")
                        end
                    end
                    for k, e in ipairs(list) do
                        local r, c = (k - 1) % rows, math.floor((k - 1) / rows)
                        local l = (c - (cols - 1) / 2) * spacing + ((r % 2 == 1) and spacing / 2 or 0)
                        local f = ahead + (A.BEND or 150) * (math.min(1, math.abs(l) / half)) ^ 2 - r * ((RW and RW.ROW_GAP) or spacing)
                        local sx, sz = MM.Clamp(cx + ux * f + px * l, cz + uz * f + pz * l, 150)
                        local fx2, fz2 = MM.Clamp(lx + px * l, lz + pz * l, 150)
                        local ex, _, ez = Spring.GetUnitPosition(e.uid)
                        if join and join[e.uid] and ex and (ex - cx) ^ 2 + (ez - cz) ^ 2 <= coreR2 then join[e.uid] = nil end   -- (it has caught up)
                        if join and join[e.uid] then
                            Claim(frame, e.uid, CMD_MOVE, sx, sz)                          -- a joiner walks to its slot
                        else
                            Claim(frame, e.uid, cmd, sx, sz, { { cmd = cmd, x = fx2, z = fz2 } },
                                  string.format("far:%d:%d:%d", cmd, math.floor(fx2 / 200), math.floor(fz2 / 200)))
                        end
                    end
                else
                    local i = 0
                    for uid in pairs(sq.members) do
                        i = i + 1
                        local a = i * 2.4
                        Claim(frame, uid, CMD_FIGHT, lx + math.cos(a) * 50 * math.sqrt(i), lz + math.sin(a) * 50 * math.sqrt(i))
                    end
                end
            end
        end
    end
    -- (2026-11-30, user: "give the raids a little bit of a negative score for targets near the heavy push"): where the pushing squads are and
    -- what they go at, for click_army's PUSH_AVOID
    do
        local pts = {}
        for _, sq in pairs(squads) do
            if sq.state == "push" then
                local cx, cz = Centroid(sq)
                if cx then pts[#pts + 1] = { x = cx, z = cz } end
                if sq.target and sq.target.x then pts[#pts + 1] = { x = sq.target.x, z = sq.target.z } end
            end
        end
        -- CMD_NEAR_R: a pushing squad near the enemy commander -> the raids may go in there (click_army PUSH_AVOID)
        local nearCmd = false
        if C.CMD_NEAR_R then
            local kx, kz = CmdPos()
            if kx then
                for _, sq in pairs(squads) do
                    if sq.state == "push" then
                        local cx, cz = Centroid(sq)
                        if cx and Dist(cx, cz, kx, kz) <= C.CMD_NEAR_R then nearCmd = true end
                    end
                end
            end
        end
        local mb = WG and WG.MetalBot
        if mb then
            mb.push = mb.push or {}
            if nearCmd ~= (mb.push.nearCmd or false) then Log(frame, "near the enemy commander: %s (raids %s)", tostring(nearCmd), nearCmd and "free to go in" or "avoid the push") end
            mb.push.pts, mb.push.ptsF, mb.push.nearCmd = pts, frame, nearCmd
        end
    end
    -- WAR: what the push is doing, for everybody else (raids count it as support, the walls know it is not theirs)
    if WAR then
        for id, sq in pairs(squads) do
            local cx, cz = Centroid(sq)
            if cx then
                local v, sp = 0, nil
                for uid in pairs(sq.members) do
                    local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
                    if d then v = v + (d.metalCost or 0) + (d.energyCost or 0) / 70; if not sp or d.speed < sp then sp = d.speed end end
                end
                local push = sq.state == "push" and sq.target ~= nil
                WAR.Post("push:" .. id, { owner = "heavy_push", strike = true, phase = push and (sq.mode == "fight" and "fight" or "go") or "form", x = cx, z = cz,
                    tx = push and sq.target.x or cx, tz = push and sq.target.z or cz, value = v, speed = sp, units = sq.members }, frame)
            end
        end
    end
    if R then RezUpdate(frame) end
    if AAC then AAUpdate(frame) end
    if frame - lastLog >= C.LOG_EVERY then
        lastLog = frame
        local ns, nu = 0, 0
        for _, sq in pairs(squads) do if sq.state == "push" then ns = ns + 1; nu = nu + Count(sq) end end
        local other = {}
        for _, uid in ipairs(Spring.GetTeamUnitsByDefs(teamID, defList) or {}) do
            if not of[uid] and not Spring.GetUnitIsBeingBuilt(uid) then local r = tostring(ARMY.RoleOf(uid)); other[r] = (other[r] or 0) + 1 end
        end
        local s = ""
        for r, k in pairs(other) do s = s .. string.format(" %s %d", r, k) end
        Log(frame, "%d squads pushing with %d units; forming %d%s", ns, nu, form and Count(form) or 0, s ~= "" and "; held by others:" .. s or "")
    end
end

return M
