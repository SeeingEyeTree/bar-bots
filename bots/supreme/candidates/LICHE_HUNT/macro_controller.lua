-- LICHE_HUNT (2026-12-11): win the 8 v 8 with Liches vs BARb (bot_testing.py --bot2 AI:BARb --per-side 8 --server single).  User: "Make a
-- nuke bomber then scout then second nuke bomber and hunt down all the commanders ... two remote spawns at the front that take mexs and build
-- llts to prevent scouting."  = the shared LICHE_RUSH widget with: a ring of 6 on the front mex trio, 2 remotes across the isthmus (mexes +
-- 3 LLTs each), a T1 scout (SCOUT_T1), the T2 plant's QUEUE Liche, 2 Highwinds, Liche, then CFG.HUNT and FOLLOW_MEX.  Keep it a copy of
-- LICHE_RUSH's apart from CFG.
-- LICHE_RUSH (2026-12-11): 8 Armada commanders, no mexes, solars only -> 2 Liches (armliche, the T2 atomic bomber) as fast as possible.
-- User 2026-12-11: "Just get 2 Liche as fast as possible with 0 mexs and only solors and 8 commanders."  One scripted widget, no framework.
-- Best real games: the 2nd Liche at 2:54 game time (twice; the team merge now runs paused, knowledge/bots/liche_rush_2026-12-11.md).
--
-- The plan (from the resource-flow model liche_model.py in this folder):
--   1. all 8 commanders (a ring of radius 140, spawns.json) build the T1 air plant (armap) in the middle, then assist it on one air con;
--   2. 4 commanders reclaim the air plant (+650 metal back); the air con then places the T2 air plant (armaap) on the same spot;
--   3. the others build SOLARS round it on a diamond lattice, each from where it stands (N_SOLARS, LOW builder priority) and move onto the T2 plant (HIGH priority) only as the energy
--      bank nears its cap -- energy binds, none may overflow; solars go on into the Liche phase until metal first falls below CLOSE_M;
--   4. the T2 plant builds 2 Liches, the commanders guarding (assisting) it;
--   5. at the end metal binds (a Liche is 2200 m : 46000 E): while metal is ~0 and the energy bank is healthy, 2 commanders at a time reclaim
--      a solar (half-built frames first) for its 155 metal.  Both banks are ~0 when the 2nd Liche finishes.
-- Rows: [LICHE] row every 5 s, [LICHE] MILESTONE ..., [LICHE] DONE  (grep "LICHE" in the game's headless.log).
-- Single-client order lag is up to ~30 frames: a role only checks its unit's queue after CFG.GRACE frames.

function widget:GetInfo()
    return {
        name    = "Macro Controller",
        desc    = "LICHE_RUSH: 8 commanders, solars only, 2 Liches",
        author  = "",
        date    = "2026",
        license = "GNU GPL, v3 or later",
        layer   = 0,
        enabled = true
    }
end

local CFG = {
    N_SOLARS       = 30,     -- solars to build (the model's best with solar reclaim at the end)
    LICHES         = 2,      -- how many to build (2026-12-11: 1 with 6 commanders)
    PRODUCT        = "armliche", -- what the T2 air plant builds (2026-12-11: "armdfly", the Abductor, 2 with 4 commanders)
    QUEUE          = { "armliche", "armawac", "armhawk", "armhawk", "armliche" },  -- or the T2 plant's whole queue in order, e.g. { "armliche", "armhawk", "armhawk", "armliche" } (LICHE_HUNT)
    SCOUT_T1       = true,   -- the T1 air plant also builds one armpeep (the hunt's scout) before it is eaten
    REMOTE_LLTS    = 3,      -- LLTs a remote commander builds after its mexes, across the enemy's approach (LICHE_HUNT: no ground scouting)
    LLT_SPREAD     = 260,    -- elmos between a remote's LLTs, side by side facing the enemy (LLT range 430)
    HUNT           = true,   -- the Liches hunt the enemy commanders, the scout finds them, the fighters guard the Liches (LICHE_HUNT)
    HUNT_FRESH     = 20 * 30, -- frames: a commander seen this recently is a target
    HUNT_REBUILD   = 0,      -- after the queue the T2 plant keeps this many Liches alive while enemy commanders remain (LICHE_HUNT: 0, the
                             -- user 2026-12-11: "don't rebuild a lich if one dies")
    HUNT_GUARDS    = 3,      -- after the queue this many commanders assist the T2 plant (the rest take mexes) ...
    HOME_AA        = 5,      -- ... after building this many Nettles (armrl) round the ring (2026-12-11: BARb's Shadows bombed the base
                             -- and the Liches home for repair)
    HUNT_REPAIR    = 0.30,   -- a Liche under this share of its health flies home; the 2 nearest ring commanders repair it ...
    HUNT_REPAIRED  = 0.95,   -- ... until it is back over this (user 2026-12-11: they die to the commander's death explosion)
    FLEE_R         = 1000,   -- a commander's death explosion goes off ~1 s after it dies (2026-12-11: a Liche at 80% died 2 s after
    FLEE_TO        = 1800,   -- its kill): our air units within FLEE_R fly straight away from it, to FLEE_TO, for FLEE_S seconds
    FLEE_S         = 3,
    SCOUT_SHORT    = 450,    -- the scout stops this far short of a mex group (sight 865 > a commander's laser, 300)
    HUNT_PROD      = true,   -- after the queue the T2 plants keep building: Liche (to HUNT_REBUILD) > Oracle (no scout) > Highwinds (to
                             -- the want) > Roughnecks (user 2026-12-11: "figs as needed other wise Roughnecks")
    FIG_MIN        = 2,      -- Highwinds wanted: FIG_MIN + FIG_PER_AIR x enemy aircraft seen in the last 60 s, at most FIG_MAX
    FIG_PER_AIR    = 0.7,
    FIG_MAX        = 6,
    SPOT_HOLD      = 900,    -- a Liche whose target is not in sight holds this far short while 2 Highwinds fly ahead to spot it ...
    SPOT_SHORT     = 350,    -- ... stopping this far short of it (their sight 430; a commander's laser 300) ...
    SPOT_WAIT      = 20 * 30, -- ... and attacks its last spot anyway after this
    -- Liche targets are POINTS (as bar_framework/bomb_run.lua's bombing points): the value one bomb kills = every known enemy target within
    -- POINT_R of a target unit, metal + energy/60, x a weight (lab hunters = the first 2 Liches; then commander hunters).  Score = value /
    -- (1 + distance / DIST_SCALE): head for the best base, not the nearest mex (user 2026-12-11: "you kill a lab go to the next base").
    POINT_R        = 180,
    POINT_MIN      = 300,    -- a point worth less is not worth a run (single mexes), only an on-the-way drop
    DIST_SCALE     = 6000,
    LAB_HUNTERS    = 2,      -- the first Liches: labs; later ones: commanders
    -- commanders weigh 0 (user 2026-12-11: "Ignore the value of commanders for now. Spending ~18 seconds to try and kill one com is not
    -- worth it when you could kill 2 labs")
    -- then, after the first lab pass (a lab killed and none known, or as many lab kills as enemy teams), commanders count: "it is better to
    -- try and kill a commander than a single mex or con" (user 2026-12-11)
    W_LAB          = { air = 5, lab = 2.5, com = 0, comAir = 0, bp = 2, bld = 1, armed = 0.3 },
    W_COM          = { air = 5, lab = 2.5, com = 0.4, comAir = 0.6, bp = 1.5, bld = 1, armed = 0.3 },   -- (user: the Liches keep hunting labs;
                                                                                                  -- commanders "are just not a prio")
    RETARGET       = 1.3,    -- a target scoring this x the current one takes over (checked every second; not within 600 of the current)
    -- on the way (bomb_run's OPPORTUNE / EnRoute): a loaded Liche far from its point drops on the best target in a CORRIDOR of its path, no
    -- nearer the point than reload x speed x SAFETY (it has reloaded by then)
    OPP_CORRIDOR   = 400,
    OPP_LEEWAY     = 4,      -- s: an on-the-way drop is fine if the Liche reloads within this of reaching its main target (user: "give it a
                             -- little bit of leeway ... getting to the main target 2 seconds later ... is worth it"); also on the way home
    OPP_MIN        = 60,
    -- timing (user 2026-12-11: "a stop command and then wait 0.5 seconds then attack or move"): a Liche that would reach firing range 0.5-3 s
    -- before its bomb is back STOPs, waits 0.5 s (it bleeds speed), then gets its attack again.  tests/engine/liche_test.py, targets 2200
    -- apart: a drop every 9.0 s with it, 12.3 s without (every other pass missed).  Much earlier than that it loops anyway.
    -- the pair (user 2026-12-11: "When there are two that is when you want to start going for the com snipes. You have them fly together
    -- to kill a com"): with 2 Liches up, the second joins the first (dropping on the way), then both hit the same commander at once (2 x 3150 >
    -- 3700: one pass); the nearer holds PAIR_HOLD short until the other is within PAIR_NEAR of the target and both bombs are back
    PAIR           = false,
    PAIR_JOIN      = 900,    -- "together": the two this close
    PAIR_HOLD      = 1100,
    PAIR_NEAR      = 1400,
    PAIR_MIN_HP    = 0.6,     -- (0.4: a Liche at 44% died to the death blast of the commander it had just killed with its pair, 2026-12-11)
    -- ground AA (tracked: any enemy weapon that targets aircraft): a target's score / (1 + AA_W x the AA covering it); a Liche under AA_HP skips
    -- covered targets; the flight home goes round it
    AA_W           = 0.5,
    AA_PAD         = 250,
    AA_HP          = 0.5,
    BRAKE_MIN      = 15,     -- frames early
    BRAKE_MAX      = 90,
    BRAKE_WAIT     = 15,
    BOT_LAB        = true,   -- after the queue a commander builds a T1 bot lab: BOT_CONS bot cons take the free mexes, BOT_REZ rez bots repair
    BOT_CONS       = 4,      -- the Liches at home (user 2026-12-11)
    BOT_REZ        = 3,
    SOFTEN_S       = 60,     -- a Liche hit does 3150 to a commander (3700 hp; the game files): a commander hit in the last SOFTEN_S s is
                             -- left to the Roughnecks (range 380, outside its 350 death blast, which killed the Liches that finished one)
    GUN_GROUP      = 1,
    -- gunships by base (user 2026-12-11: "target anything with ground aa first, then bp ... if they killed all the bp in a base they move on to a
    -- different base and leave one gunship to clean up ... send enough to kill the ground aa and bp quickly"): a base = known enemy AA / build
    -- power / labs / commanders within BASE_R; a squad of 2 x AA + 0.5 x build power (GUN_MIN..GUN_MAX) each, best bases first
    BASE_R         = 1000,
    SCOUTS_MAX     = 3,      -- Oracles kept up while no enemy build power (cons, nanos, labs) is known (user 2026-12-11)
    GUN_MIN        = 2,
    GUN_MAX        = 6,      -- Roughnecks go out once this many are up (user 2026-12-11: no groups, "go as fast as you can"), at the nearest
                             -- enemy build power (cons, nanos, labs)
    SCALE          = true,   -- after the queue: the air con (helped by the plant's guards) builds advanced solars when energy is short,
    SCALE_M        = 1200,   -- else nanos round the plant, then a second T2 plant, while metal is over SCALE_M
    NANOS_MAX      = 8,
    FUSION_M       = 2000,   -- the T2 air con (one, from the plant after the queue) builds a fusion when energy is short and metal over this
    SECOND_AAP_M   = 2500,
    MAX_PLANTS     = 3,
    E_PER_M        = 20,     -- energy income under E_PER_M x metal income = energy short (the T2 air units cost ~20 E a metal)      -- T2 air plants the T2 air con builds while metal floats (each builds Roughnecks / Highwinds / Liches)
    FOLLOW_MEX     = true,   -- once the queue is done: idle commanders take the nearest free land mexes on our side
    FOLLOW_R       = 3500,
    RESERVE_M      = 250,    -- no new solar while metal is below this (the chain is paid first)
    CAP_MARGIN     = 700,    -- energy bank within this of the cap -> commanders onto the T2 plant
    FREE_MARGIN    = 2200,   -- energy bank this far below the cap -> commanders back onto solars
    RECLAIM_SOLARS = true,
    RECLAIM_M      = 60,     -- reclaim a solar when metal is below this ...
    RECLAIM_E      = 1500,   -- ... and the energy bank is above this
    RECLAIMERS     = 2,      -- commanders per solar reclaim
    MAX_RECLAIMS   = 3,      -- solars being reclaimed at once
    GRACE          = 45,     -- frames before a new order must show in the queue (single-client order lag is up to ~30)
    SINK_TAU       = 4,      -- s: the chain spends the bank's overshoot over this
    AP_RECLAIMERS  = 4,      -- commanders that eat the T1 air plant
    -- Solar sites: a placed armsolar frame blocks a diamond (yardmap "yyoyy yoooy ooooo yoooy yyoyy"; engine probe 2026-12-11: another
    -- solar's centre is allowed at |dx| + |dz| >= 80 on the 16-elmo build grid).  The densest lattice is (48, 32) x (32, -48): 3328 elmo^2 a
    -- solar, 2.3x denser than an 88 grid, so ~50 sites are in reach of the commanders' standing spots and nobody walks.
    LAT_A          = { 48, 32 },
    LAT_B          = { 32, -48 },
    PLANT_HALF     = 72,     -- the T2 plant's half-size (144 x 144): no solar within ...
    PLANT_GAP      = 48,     -- ... this L1 distance of its square
    COM_KEEP       = 72,     -- no solar within this of a commander's standing spot
    MEXES          = 3,      -- metal extractors on the mex spots nearest the ring (user 2026-12-11: "you can safely expect to spawn near a
                             -- triple mex spot"); the commander nearest each spot builds it at the start, the rest build the T1 air plant
    MEX_R          = 450,    -- only spots this close to the ring's centre (or to a remote commander)
    REMOTE_MEXES   = 3,      -- a REMOTE commander (spawned away from the ring, on its own mex trio) builds this many mexes, then solars
                             -- in reach of where it stands, and eats them back at the end; it never helps the plants
    REMOTE_SOLARS  = 4,      -- the solar cap grows by this per remote commander
    RING_R         = 450,    -- a commander with 2+ others this close is in the ring
    MEX_GAP        = 48,     -- no solar within this L1 distance of a mex's 64 x 64 square
    REACH          = 175,
    SITE_R         = 175,    -- solar sites this far from a standing spot (> REACH: a short walk, used once the sites in reach are gone)    -- a commander builds a solar this far from where it stands (build distance 145 + solar radius 40)
    CLOSE_M        = 150,    -- in the Liche phase, solar building stops for good the first time metal falls below this
    TICK           = 10,     -- frames between decisions
    ROW_EVERY      = 150,
}

local CMD_REPAIR, CMD_GUARD, CMD_RECLAIM, CMD_STOP = CMD.REPAIR, CMD.GUARD, CMD.RECLAIM, CMD.STOP

local function CmdPriority()
    local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
    return (gc and gc.PRIORITY) or 34571
end

local D = {}            -- unit def ids
local team
local startF            -- first frame we acted
local C                 -- {x, z}: the T2 plant's spot (centre of the commander ring)
local coms = {}         -- list of commander uids
local role = {}         -- uid -> { kind = "ap"|"assist"|"reclaim_ap"|"solar"|"chain"|"reclaim", ... }
local prio = {}         -- uid -> last priority sent (0/1)
local phase = "start"   -- start -> ap -> ca -> aap_wait -> aap -> liche -> done
local ap, ca, aap       -- the T1 air plant, the air con, the T2 air plant
local sites = {}        -- solar sites: { x, z, used = false|true, bad = false }
local frames = {}       -- solar uid -> true while a nanoframe
local solarsAlive, solarsStarted, solarsReclaimed = 0, 0, 0
local solarsClosed = false   -- set once metal binds in the Liche phase: no more solar work, the reclaim may start
local solarUnits = {}   -- finished solar uid -> true
local reclaimTarget = {}  -- solar uid -> true while being reclaimed
local liches = 0
local lichesQueued = false
local miles = {}
local mexSpots = {}     -- { x, z } of the mexes we build (the ring's and the remote commanders')
local queue, queueDef, queueDone = {}, {}, 0   -- the T2 plant's queue (def ids), how many of it are out
local peep              -- the T1 scout (SCOUT_T1)
local HuntUnit          -- the hunt's hook for a unit out of the T2 plant (below)
local HomeAA            -- (below)
local HuntDestroyed     -- (below)
local enemySpots, enemyCx, enemyCz = {}, nil, nil   -- the enemy side's land mex spots and their centre
local remote = {}       -- uid -> true: a commander away from the ring
local nRing = 0
local mexesUp = 0
local prioRetry = {}    -- uid -> frame to send HIGH again (BAR's stock Builder Priority widget sets new builders low)

local function Echo(s) Spring.Echo("[LICHE] " .. s) end
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

local function Milestone(what, f)
    if miles[what] then return end
    miles[what] = f
    Echo(string.format("MILESTONE %s frame %d game %s since-start %s", what, f, Clock(f), Clock(f - (startF or 0))))
end

local function Res(kind)
    local cur, stor, pull, inc, exp = Spring.GetTeamResources(team, kind)
    return cur or 0, stor or 1, pull or 0, inc or 0, exp or 0
end

local function SetPrio(u, p)
    if prio[u] == p then return end
    prio[u] = p
    Spring.GiveOrderToUnit(u, CmdPriority(), { p }, {})
end

local function Valid(u) return u and Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) end

local function Build(u, def, x, z, opts)
    local y = Spring.GetGroundHeight(x, z) or 0
    Spring.GiveOrderToUnit(u, -def, { x, y, z, 0 }, opts or {})
end

local function First(u)
    local q = Spring.GetUnitCommands(u, 1)
    return q and q[1]
end

local function D2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end

-- the solar grid: cells round C, the 3 x 3 centre kept for the plants, a solar-free cross through C and a ring of lanes at +-5 cells so a
-- commander can walk out (no cell is more than 2 cells from a lane: reach 145 + 40)
local function MakeSites()
    local spots = {}
    for _, u in ipairs(coms) do
        local x, _, z = Spring.GetUnitPosition(u)
        spots[#spots + 1] = { x = x, z = z }
    end
    local A, B = CFG.LAT_A, CFG.LAT_B
    for i = -12, 12 do
        for k = -12, 12 do
            local dx, dz = i * A[1] + k * B[1], i * A[2] + k * B[2]
            local x, z = C.x + dx, C.z + dz
            local plant = math.max(0, math.abs(dx) - CFG.PLANT_HALF) + math.max(0, math.abs(dz) - CFG.PLANT_HALF)
            local ok = plant >= CFG.PLANT_GAP
            local reach = false
            for _, sp in ipairs(spots) do
                local d2 = D2(x, z, sp.x, sp.z)
                if d2 < CFG.COM_KEEP * CFG.COM_KEEP then ok = false end
                if d2 <= CFG.SITE_R * CFG.SITE_R then reach = true end
            end
            for _, ms in ipairs(mexSpots) do
                if math.max(0, math.abs(x - ms.x) - 32) + math.max(0, math.abs(z - ms.z) - 32) < CFG.MEX_GAP then ok = false end
            end
            if ok and reach and #(Spring.GetFeaturesInCylinder(x, z, 56) or {}) == 0 then
                local y = Spring.GetGroundHeight(x, z) or 0
                if Spring.TestBuildOrder(D.solar, x, y, z, 0) > 0 then
                    sites[#sites + 1] = { x = x, z = z, d = D2(x, z, C.x, C.z) }
                end
            end
        end
    end
    table.sort(sites, function(a, b) return a.d < b.d end)
    Echo(string.format("sites %d in reach (want %d), nearest %.0f, farthest %.0f", #sites, CFG.N_SOLARS, math.sqrt(sites[1].d),
        math.sqrt(sites[#sites].d)))
end

local function SiteAt(x, z)
    for _, s in ipairs(sites) do
        if math.abs(s.x - x) < 24 and math.abs(s.z - z) < 24 then return s end
    end
end

local function Init(f)
    team = Spring.GetMyTeamID()
    D.com = UnitDefNames["armcom"].id
    D.ap = UnitDefNames["armap"].id
    D.ca = UnitDefNames["armca"].id
    D.aap = UnitDefNames["armaap"].id
    D.liche = UnitDefNames[CFG.PRODUCT].id
    D.solar = UnitDefNames["armsolar"].id
    D.mex = UnitDefNames["armmex"].id
    D.peep = UnitDefNames["armpeep"].id
    D.llt = UnitDefNames["armllt"].id
    D.hawk = UnitDefNames["armhawk"].id
    D.awac = UnitDefNames["armawac"].id
    D.aa = UnitDefNames["armrl"].id
    D.gun = UnitDefNames["armbrawl"].id
    D.nano = UnitDefNames["armnanotc"].id
    D.advsol = UnitDefNames["armadvsol"].id
    D.aca = UnitDefNames["armaca"].id
    D.fus = UnitDefNames["armfus"].id
    D.lab = UnitDefNames["armlab"].id
    D.ck = UnitDefNames["armck"].id
    D.rez = UnitDefNames["armrectr"].id
    queue = {}
    if CFG.QUEUE then
        for _, n in ipairs(CFG.QUEUE) do queue[#queue + 1] = UnitDefNames[n].id end
    else
        for _ = 1, CFG.LICHES do queue[#queue + 1] = D.liche end
    end
    for _, d in ipairs(queue) do queueDef[d] = true end
    for _, u in ipairs(Spring.GetTeamUnits(team) or {}) do
        local def = Spring.GetUnitDefID(u)
        if def and UnitDefs[def].customParams and UnitDefs[def].customParams.iscommander then coms[#coms + 1] = u end
    end
    if #coms == 0 then return false end
    -- the ring: commanders with 2+ others within RING_R; the rest are remote
    local sx, sz = 0, 0
    for _, u in ipairs(coms) do
        local x, _, z = Spring.GetUnitPosition(u)
        local near = 0
        for _, o in ipairs(coms) do
            local ox, _, oz = Spring.GetUnitPosition(o)
            if o ~= u and D2(x, z, ox, oz) < CFG.RING_R * CFG.RING_R then near = near + 1 end
        end
        if near >= 2 or #coms <= 2 then nRing = nRing + 1; sx, sz = sx + x, sz + z else remote[u] = true end
    end
    if nRing == 0 then return false end
    C = { x = math.floor(sx / nRing / 16 + 0.5) * 16, z = math.floor(sz / nRing / 16 + 0.5) * 16 }
    startF = f
    local m, ms = Res("metal")
    local e, es = Res("energy")
    Echo(string.format("init frame %d: %d commanders (%d in the ring), centre %d,%d, metal %.0f/%.0f energy %.0f/%.0f", f, #coms, nRing, C.x, C.z, m, ms, e, es))
    if CFG.MEXES > 0 then
        -- BAR's resource spot finder publishes the spots as game rules params (mex_count, mex_x<i>, mex_z<i>)
        local gr, cand = Spring.GetGameRulesParam, {}
        for i = 1, gr("mex_count") or 0 do
            local x, z = gr("mex_x" .. i), gr("mex_z" .. i)
            if x and z and (Spring.GetGroundHeight(x, z) or 0) > 0 and D2(x, z, C.x, C.z) <= CFG.MEX_R * CFG.MEX_R then
                cand[#cand + 1] = { x = x, z = z, d = D2(x, z, C.x, C.z) }
            end
        end
        table.sort(cand, function(a, b) return a.d < b.d end)
        for i = 1, math.min(CFG.MEXES, #cand) do mexSpots[i] = cand[i] end
        Echo(string.format("mex spots: %d of %d wanted within %d", #mexSpots, CFG.MEXES, CFG.MEX_R))
    end
    for _, u in ipairs(coms) do
        if remote[u] then
            local ux, _, uz = Spring.GetUnitPosition(u)
            local gr, cand = Spring.GetGameRulesParam, {}
            for i = 1, gr("mex_count") or 0 do
                local x, z = gr("mex_x" .. i), gr("mex_z" .. i)
                if x and z and (Spring.GetGroundHeight(x, z) or 0) > 0 and D2(x, z, ux, uz) <= CFG.MEX_R * CFG.MEX_R then
                    cand[#cand + 1] = { x = x, z = z, d = D2(x, z, ux, uz), owner = u }
                end
            end
            table.sort(cand, function(a, b) return a.d < b.d end)
            local mine = {}
            for i = 1, math.min(CFG.REMOTE_MEXES, #cand) do mine[i] = cand[i]; mexSpots[#mexSpots + 1] = cand[i] end
            remote[u] = { spots = mine }
            Echo(string.format("remote commander %d at %.0f,%.0f: %d mex spots", u, ux, uz, #mine))
        end
    end
    -- the enemy side: land mex spots nearer the mirror of our centre than our centre (the team maps are point-symmetric)
    do
        local mx, mz, sx, sz = Game.mapSizeX - C.x, Game.mapSizeZ - C.z, 0, 0
        local gr = Spring.GetGameRulesParam
        for i = 1, gr("mex_count") or 0 do
            local x, z = gr("mex_x" .. i), gr("mex_z" .. i)
            if x and z and (Spring.GetGroundHeight(x, z) or 0) > 0 and D2(x, z, mx, mz) < D2(x, z, C.x, C.z) then
                enemySpots[#enemySpots + 1] = { x = x, z = z }
                sx, sz = sx + x, sz + z
            end
        end
        if #enemySpots > 0 then enemyCx, enemyCz = sx / #enemySpots, sz / #enemySpots end
    end
    -- a remote commander's LLTs: side by side across the line from it to the enemy's centre, a little in front of it
    if CFG.REMOTE_LLTS > 0 and enemyCx then
        for _, u in ipairs(coms) do
            if remote[u] then
                local ux, _, uz = Spring.GetUnitPosition(u)
                local dx, dz = enemyCx - ux, enemyCz - uz
                local l = math.sqrt(dx * dx + dz * dz)
                dx, dz = dx / l, dz / l
                local llts = {}
                for k = 1, CFG.REMOTE_LLTS do
                    local off = (k - (CFG.REMOTE_LLTS + 1) / 2) * CFG.LLT_SPREAD
                    local tx, tz = ux + dx * 140 - dz * off, uz + dz * 140 + dx * off
                    local best
                    for _, sh in ipairs({ { 0, 0 }, { 32, 0 }, { -32, 0 }, { 0, 32 }, { 0, -32 }, { 64, 64 }, { -64, -64 }, { 64, -64 }, { -64, 64 } }) do
                        local bx, by, bz = Spring.Pos2BuildPos(D.llt, tx + sh[1], Spring.GetGroundHeight(tx + sh[1], tz + sh[2]) or 0, tz + sh[2])
                        if bx and Spring.TestBuildOrder(D.llt, bx, by, bz, 0) > 0 then best = { x = bx, z = bz }; break end
                    end
                    if best then llts[#llts + 1] = best end
                end
                remote[u].llts = llts
                Echo(string.format("remote commander %d: %d LLT sites", u, #llts))
            end
        end
    end
    local nRemote = #coms - nRing
    CFG.N_SOLARS = CFG.N_SOLARS + CFG.REMOTE_SOLARS * nRemote
    MakeSites()
    return true
end

-- the target the chain commanders work on now
local function ChainCmd()
    if phase == "aap" and Valid(aap) then return CMD_REPAIR, aap end
    if phase == "liche" and Valid(aap) then return CMD_GUARD, aap end
end

local function GiveChain(u)
    local cmd, tgt = ChainCmd()
    if not cmd then return false end
    local q = First(u)
    if not (q and q.id == cmd and q.params and q.params[1] == tgt) then
        Spring.GiveOrderToUnit(u, cmd, { tgt }, {})
    end
    SetPrio(u, 1)
    role[u] = { kind = "chain", f = Spring.GetGameFrame() }
    return true
end

-- a solar job for u: an unfinished frame first, else the nearest free site
local function GiveSolar(u, f)
    local ux, _, uz = Spring.GetUnitPosition(u)
    local best, bd
    for fu in pairs(frames) do
        local helpers = 0
        for _, r in pairs(role) do if r.kind == "solar" and r.frame == fu then helpers = helpers + 1 end end
        if helpers == 0 then
            local x, _, z = Spring.GetUnitPosition(fu)
            local d = D2(ux, uz, x, z)
            if d <= CFG.SITE_R * CFG.SITE_R and (not bd or d < bd) then best, bd = { frame = fu }, d end
        end
    end
    if best then
        Spring.GiveOrderToUnit(u, CMD_REPAIR, { best.frame }, {})
        role[u] = { kind = "solar", frame = best.frame, f = f }
        SetPrio(u, 0)
        return true
    end
    if solarsStarted >= CFG.N_SOLARS then return false end
    for _, s in ipairs(sites) do
        if not s.used and not s.bad and not s.taken then
            local d = D2(ux, uz, s.x, s.z)                    -- the nearest to the commander, in reach only (nobody walks)
            if d > CFG.SITE_R * CFG.SITE_R then d = nil end    -- (nearest first, so in reach before a walk)
            if d and (not bd or d < bd) then best, bd = s, d end
        end
    end
    if not best then return false end
    best.taken = u
    Build(u, D.solar, best.x, best.z)
    role[u] = { kind = "solar", site = best, f = f }
    SetPrio(u, 0)
    return true
end

local function EndRole(u)
    local r = role[u]
    if r and r.site and r.site.taken == u then r.site.taken = nil end
    role[u] = nil
    if r and r.kind == "reclaim" then
        for _, o in pairs(role) do if o.kind == "reclaim" and o.target == r.target then return end end
        reclaimTarget[r.target] = nil
    end
end

-- is u still on its role's work?
local function StillOn(u, f)
    local r = role[u]
    if not r then return false end
    local q = First(u)
    local young = f - (r.f or 0) < CFG.GRACE                  -- the order may not show in the queue yet
    if r.kind == "solar" then
        if r.frame then return frames[r.frame] and (young or (q and (q.id == CMD_REPAIR or q.id == -D.solar))) end
        if r.site.used then return false end                 -- its solar is up (UnitFinished)
        if q and q.id == -D.solar then return true end
        if young then return true end
        r.site.bad = true                                      -- dropped: blocked site
        return false
    elseif r.kind == "reclaim" then
        return reclaimTarget[r.target] and Valid(r.target) and (young or (q and q.id == CMD_RECLAIM))
    elseif r.kind == "reclaim_ap" then
        return Valid(ap)
    elseif r.kind == "mex" then
        if r.llt then                                          -- a remote's mexes + LLTs: on while it has a build order queued
            return f - (r.f or 0) < 120 * 30 and (young or (q ~= nil and q.id < 0))
        end
        return f - (r.f or 0) < 60 * 30                        -- a mex job that never finishes is dropped after a minute
    end
    return true
end

local function Count(kind)
    local n = 0
    for _, u in ipairs(coms) do if role[u] and role[u].kind == kind then n = n + 1 end end
    return n
end

local function Assign(f)
    local m, ms = Res("metal")
    local e, es, _, ei = Res("energy")
    -- roles that ended
    for _, u in ipairs(coms) do
        if Valid(u) and role[u] and role[u].kind ~= "chain" and not StillOn(u, f) then EndRole(u) end
    end
    local cmd = ChainCmd()
    -- how many commanders the chain wants
    local want
    -- new solars only before the Liches (a solar started then does not pay back in time); unfinished frames are always finished
    -- solars go on into the Liche phase while metal lasts (a solar's metal comes back at the reclaim, its energy is kept); the first time
    -- metal falls below CLOSE_M there, solar work stops for good and half-built frames are reclaimed first (below)
    -- (from the T2 plant on: with 4 commanders the 4k bank runs out while the plant builds, 2026-12-11)
    if (phase == "aap" or phase == "liche") and not solarsClosed and m < CFG.CLOSE_M then
        solarsClosed = true
        for _, c in ipairs(coms) do if role[c] and role[c].kind == "solar" then EndRole(c) end end
        Echo(string.format("solars closed at %s: %d up, %d frames", Clock(f), solarsAlive, solarsStarted - solarsAlive))
    end
    local solarsLeft = not solarsClosed and (solarsStarted < CFG.N_SOLARS or next(frames) ~= nil)
    if not cmd then
        want = 0
    elseif not solarsLeft then
        want = nRing
    else
        -- hold the bank near (cap - CAP_MARGIN): the chain spends the income plus the overshoot over SINK_TAU s; below FREE_MARGIN
        -- under the cap it gets no commanders (the bank is a buffer: energy stored now is spent on the Liches later)
        local BT, E, fixed = 32000, 29000, (Valid(ca) and 50 or 0)
        if phase == "liche" then
            local bu = Valid(aap) and Spring.GetUnitIsBuilding(aap)
            local bd = (bu and Spring.GetUnitDefID(bu)) or D.liche
            BT, E, fixed = UnitDefs[bd].buildTime, UnitDefs[bd].energyCost, 600
        end
        local target = es - CFG.CAP_MARGIN
        if e < es - CFG.FREE_MARGIN then
            want = 0
        else
            local rate = math.max(0, ei + (e - target) / CFG.SINK_TAU)
            want = math.ceil((rate * BT / E - fixed) / 300 - 0.3)
        end
        want = math.max(0, math.min(nRing, want))
    end
    -- solar reclaim at the end (metal binds, energy does not)
    local nRecl = 0
    for _ in pairs(reclaimTarget) do nRecl = nRecl + 1 end
    if CFG.RECLAIM_SOLARS and (phase == "aap" or phase == "liche") and m < CFG.RECLAIM_M and e > CFG.RECLAIM_E and nRecl < CFG.MAX_RECLAIMS
        and not solarsLeft and f % 30 == 0 then
        local best, bd
        for su in pairs(frames) do                            -- half-built frames first (their metal back, no output lost)
            if not reclaimTarget[su] then
                local x, _, z = Spring.GetUnitPosition(su)
                local d = D2(x, z, C.x, C.z) - 1e8
                if not bd or d < bd then best, bd = su, d end
            end
        end
        for su in pairs(solarUnits) do
          if not reclaimTarget[su] then
            local x, _, z = Spring.GetUnitPosition(su)
            local d = D2(x, z, C.x, C.z)
            if not bd or d < bd then best, bd = su, d end
          end
        end
        if best then
            local bx, _, bz = Spring.GetUnitPosition(best)
            table.sort(coms, function(a, b)
                local ax, _, az = Spring.GetUnitPosition(a)
                local cx, _, cz = Spring.GetUnitPosition(b)
                return D2(ax, az, bx, bz) < D2(cx, cz, bx, bz)
            end)
            reclaimTarget[best] = true
            local n = 0
            for _, u in ipairs(coms) do
                if n >= CFG.RECLAIMERS then break end
                if Valid(u) and not remote[u] and not (role[u] and role[u].kind == "reclaim") then
                    Spring.GiveOrderToUnit(u, CMD_RECLAIM, { best }, {})
                    role[u] = { kind = "reclaim", target = best, f = f }
                    SetPrio(u, 1)
                    n = n + 1
                end
            end
        end
    end
    -- chain: add the commanders nearest C without a job first, then pull solar builders; drop the farthest when over
    local nChain = Count("chain")
    if nChain < want then
        local cand = {}
        for _, u in ipairs(coms) do
            local r = role[u]
            if Valid(u) and not remote[u] and (not r or (r.kind == "solar" and (not r.frame or e > es - 300))) then
                local x, _, z = Spring.GetUnitPosition(u)
                cand[#cand + 1] = { u = u, k = (r and 1e9 or 0) + D2(x, z, C.x, C.z) }
            end
        end
        table.sort(cand, function(a, b) return a.k < b.k end)
        for i = 1, math.min(#cand, want - nChain) do EndRole(cand[i].u); GiveChain(cand[i].u) end
    elseif nChain > want then
        local cand = {}
        for _, u in ipairs(coms) do
            if role[u] and role[u].kind == "chain" then
                local x, _, z = Spring.GetUnitPosition(u)
                cand[#cand + 1] = { u = u, k = -D2(x, z, C.x, C.z) }
            end
        end
        table.sort(cand, function(a, b) return a.k < b.k end)
        for i = 1, nChain - want do role[cand[i].u] = nil end
    end
    -- everyone else: solars (metal permitting), else the chain; a remote commander eats its own solars once metal binds
    for _, u in ipairs(coms) do
        if Valid(u) and not role[u] then
            local ok = false
            if solarsLeft and (m > CFG.RESERVE_M or next(frames)) then ok = GiveSolar(u, f) end
            if not ok and remote[u] then
                if CFG.RECLAIM_SOLARS and solarsClosed and m < CFG.RECLAIM_M and e > CFG.RECLAIM_E then
                    local ux, _, uz = Spring.GetUnitPosition(u)
                    local best, bd
                    for su in pairs(frames) do
                        local x, _, z = Spring.GetUnitPosition(su)
                        local d = D2(ux, uz, x, z) - 1e8
                        if not reclaimTarget[su] and D2(ux, uz, x, z) <= CFG.REACH * CFG.REACH and (not bd or d < bd) then best, bd = su, d end
                    end
                    for su in pairs(solarUnits) do
                        local x, _, z = Spring.GetUnitPosition(su)
                        local d = D2(ux, uz, x, z)
                        if not reclaimTarget[su] and d <= CFG.REACH * CFG.REACH and (not bd or d < bd) then best, bd = su, d end
                    end
                    if best then
                        reclaimTarget[best] = true
                        Spring.GiveOrderToUnit(u, CMD_RECLAIM, { best }, {})
                        role[u] = { kind = "reclaim", target = best, f = f }
                        SetPrio(u, 1)
                    end
                end
            elseif not ok then
                GiveChain(u)
            end
        end
    end
end


-- ============================================================================================================================================
-- THE HUNT (CFG.HUNT, LICHE_HUNT 2026-12-11; user: "Nuke bomber as soon as it is done it goes hunting, scout follows up to find all the
-- commanders, 2 fighters ... see commander go kill it, use scout to find the next one").
--   * enemy commanders: every enemy unit whose type we know and that is a commander; its position follows it on radar once identified
--   * each Liche: the nearest commander seen in the last HUNT_FRESH frames that the other Liche is not after -> ATTACK it (the unit while we
--     see it, else its last spot); none -> fly to the enemy mex group seen longest ago (commanders start on the mexes)
--   * the scout: the enemy mex group (or a lost commander's last spot) seen longest ago, nearest first
--   * the fighters: GUARD a Liche each
--   * the mex follow-up (FOLLOW_MEX, after the queue): idle commanders take the nearest free land mex on our side
-- Rows: [HUNT] ...
-- ============================================================================================================================================
local H = { coms = {}, kills = 0, groups = {}, liche = {}, hawk = {}, tgt = {}, key = {}, keyF = {}, ally = nil, nEnemy = 0, started = false,
            claimed = {}, away = {}, pending = 0, repair = {}, dead = {}, flee = {}, shots = {}, probable = 0, brake = {}, aa = {}, pairCmd = {},
            labs = {}, bp = {}, air = {}, gun = {}, plants = {}, nanos = {}, pend = {}, spotF = {}, labKills = 0, shotBy = {}, badSite = {},
            scouts = {}, scoutGoals = {},
            bld = {}, recent = {}, lastFire = {}, drops = 0, opp = {}, licheNo = {}, nLiche = 0, cons = {}, rez = {}, retF = {}, pendF = {} }
local function HEcho(s) Spring.Echo("[HUNT] " .. s) end

local function HuntInit()
    H.ally = Spring.GetMyAllyTeamID()
    local gaia = Spring.GetGaiaTeamID()
    for _, t in ipairs(Spring.GetTeamList() or {}) do
        local at = select(6, Spring.GetTeamInfo(t, false))
        if t ~= gaia and at ~= H.ally then H.nEnemy = H.nEnemy + 1 end
    end
    -- the enemy's mex spots in groups of up to 3 (a start is a mex trio)
    local used = {}
    for i, sp in ipairs(enemySpots) do
        if not used[i] then
            used[i] = true
            local grp = { sp }
            for _ = 1, 2 do
                local bj, bd
                for j, o in ipairs(enemySpots) do
                    if not used[j] then
                        local d = D2(sp.x, sp.z, o.x, o.z)
                        if d < 700 * 700 and (not bd or d < bd) then bj, bd = j, d end
                    end
                end
                if bj then used[bj] = true; grp[#grp + 1] = enemySpots[bj] end
            end
            local sx, sz = 0, 0
            for _, g in ipairs(grp) do sx, sz = sx + g.x, sz + g.z end
            H.groups[#H.groups + 1] = { x = sx / #grp, z = sz / #grp, n = #grp, seen = -1e9 }
        end
    end
    -- the whole map in GRID_CELL cells: searched too once no enemy build power is known (2026-12-11: the last commander, off the mex spots,
    -- was never found)
    H.cells = {}
    local G = 1536
    for x = G / 2, Game.mapSizeX, G do
        for z = G / 2, Game.mapSizeZ, G do H.cells[#H.cells + 1] = { x = x, z = z, seen = -1e9 } end
    end
    HEcho(string.format("init: %d enemy commanders to kill, %d enemy mex spots in %d groups, %d map cells", H.nEnemy, #enemySpots, #H.groups, #H.cells))
end

local function HuntUnitImpl(u, def, f)
    if def == D.liche then
        H.liche[#H.liche + 1] = u
        H.nLiche = H.nLiche + 1
        H.licheNo[u] = H.nLiche
        HEcho(string.format("liche %d is number %d: hunts %s", u, H.nLiche, H.nLiche <= CFG.LAB_HUNTERS and "labs" or "commanders"))
    elseif def == D.hawk then H.hawk[#H.hawk + 1] = u
    elseif def == D.gun then H.gun[#H.gun + 1] = u
    elseif def == D.awac and not Valid(peep) then peep = u
    elseif def == D.awac then H.scouts[#H.scouts + 1] = u
    elseif def == D.aca then H.aca = u end
    for p, d in pairs(H.pend) do if d == def then H.pend[p] = nil; break end end
end
HuntUnit = CFG.HUNT and HuntUnitImpl or nil

local function Fresh(rec, f) return rec and f - rec.f < CFG.HUNT_FRESH end

local function HuntScan(f)
    for _, u in ipairs(Spring.GetAllUnits() or {}) do
        local at = Spring.GetUnitAllyTeam(u)
        if at and at ~= H.ally then
            local def = Spring.GetUnitDefID(u)
            local rec = H.coms[u]
            local isCom = def and UnitDefs[def].customParams and UnitDefs[def].customParams.iscommander
            if def and not isCom and not H.dead[u] then
                local ud = UnitDefs[def]
                local x, _, z = Spring.GetUnitPosition(u)
                if x and not ud.canFly then
                    -- ground AA: a weapon that only targets aircraft (its range from the weapon def)
                    local r = 0
                    for _, w in ipairs(ud.weapons or {}) do
                        if w.onlyTargets and w.onlyTargets.vtol then
                            local wd = WeaponDefs[w.weaponDef]
                            r = math.max(r, wd and wd.range or 600)
                        end
                    end
                    if r > 0 then
                        if not H.aa[u] then HEcho(string.format("seen AA %s %d (range %.0f) at %.0f,%.0f, %s", ud.name, u, r, x, z, Clock(f))) end
                        H.aa[u] = { x = x, z = z, f = f, r = r, static = (ud.speed or 0) == 0 }
                    end
                end
                if x then
                    if ud.isFactory then
                        local lr = H.labs[u]
                        if not lr then
                            local air = false
                            for _, bo in ipairs(ud.buildOptions or {}) do if UnitDefs[bo] and UnitDefs[bo].canFly then air = true end end
                            lr = { air = air, t2 = (ud.customParams and tonumber(ud.customParams.techlevel or 1) or 1) >= 2, name = ud.name, def = def }
                            H.labs[u] = lr
                            HEcho(string.format("seen %s %s %d at %.0f,%.0f, %s", air and "AIR lab" or "lab", ud.name, u, x, z, Clock(f)))
                        end
                        lr.x, lr.z, lr.f = x, z, f
                    elseif ud.isBuilder and (ud.buildSpeed or 0) > 0 then
                        H.bp[u] = { x = x, z = z, f = f, static = ud.isImmobile or (ud.speed or 0) == 0, def = def }
                    elseif ud.canFly and #(ud.weapons or {}) > 0 then
                        H.air[u] = f
                        H.airPos = H.airPos or {}
                        H.airPos[u] = { x = x, z = z, f = f }
                    elseif ud.isBuilding or (ud.speed or 0) == 0 then
                        H.bld[u] = { x = x, z = z, f = f, static = true, armed = #(ud.weapons or {}) > 0, def = def }
                    end
                end
            end
            if (isCom or rec) and not H.dead[u] then
                local x, _, z = Spring.GetUnitPosition(u)
                if x then
                    if not rec then
                        rec = { first = f }
                        H.coms[u] = rec
                        HEcho(string.format("seen commander %d (team %s) at %.0f,%.0f, %s", u, tostring(Spring.GetUnitTeam(u)), x, z, Clock(f)))
                    end
                    rec.x, rec.z, rec.f = x, z, f
                end
            end
        end
    end
    for _, g in ipairs(H.groups) do
        if Spring.IsPosInLos(g.x, Spring.GetGroundHeight(g.x, g.z) or 0, g.z, H.ally) then g.seen = f end
    end
    for _, c in ipairs(H.cells or {}) do
        if Spring.IsPosInLos(c.x, Spring.GetGroundHeight(c.x, c.z) or 0, c.z, H.ally) then c.seen = f end
    end
    for _, tbl in ipairs({ H.labs, H.bp, H.bld }) do
        for u, r in pairs(tbl) do
            if r.f < f and Spring.IsPosInLos(r.x, Spring.GetGroundHeight(r.x, r.z) or 0, r.z, H.ally) and not Spring.GetUnitPosition(u) then
                tbl[u] = nil
            elseif not r.static and tbl == H.bp and f - r.f > 90 * 30 then
                tbl[u] = nil
            end
        end
    end
    for u, af in pairs(H.air) do if f - af > 60 * 30 then H.air[u] = nil end end
    for u, ap in pairs(H.airPos or {}) do if f - ap.f > 20 * 30 then H.airPos[u] = nil end end
    for u, a in pairs(H.aa) do
        if (not a.static and f - a.f > 60 * 30)
            or (a.f < f and Spring.IsPosInLos(a.x, Spring.GetGroundHeight(a.x, a.z) or 0, a.z, H.ally) and not Spring.GetUnitPosition(u)) then
            H.aa[u] = nil
        end
    end
end

-- order a unit only when its job changes, or every 2 s for a moving target (sticky: only on a change)
local function Order(u, key, f, cmd, params, sticky)
    if H.key[u] == key then
        if not sticky and f - (H.keyF[u] or 0) < 60 then return end
        if sticky and (First(u) ~= nil or f - (H.keyF[u] or 0) < 90) then return end   -- sticky: again only if it went idle
    end
    H.key[u], H.keyF[u] = key, f
    Spring.GiveOrderToUnit(u, cmd, params, {})
end

-- the stalest place to look: an enemy mex group or a lost commander's last spot (age / (1 + distance / 3000)), skipping `avoid`
local function Stalest(x, z, f, avoid)
    local best, bs
    local function try(px, pz, seen, key)
        if key == avoid or (type(avoid) == "table" and avoid[key]) then return end
        local age = math.min(f - seen, 180 * 30)
        local sc = age / (1 + math.sqrt(D2(x, z, px, pz)) / 3000)
        if not bs or sc > bs then best, bs = { x = px, z = pz, key = key }, sc end
    end
    for i, g in ipairs(H.groups) do
        local armed = 0
        for _, br in pairs(H.bld) do if br.armed and D2(br.x, br.z, g.x, g.z) < 900 * 900 then armed = armed + 1 end end
        if armed == 0 then try(g.x, g.z, g.seen, "g" .. i) else try(g.x, g.z, g.seen + armed * 60 * 30, "g" .. i) end   -- (armed: less stale)
    end
    for cu, rec in pairs(H.coms) do
        if not Fresh(rec, f) then try(rec.x, rec.z, rec.f, "c" .. cu) end
    end
    if H.noBP then
        for i, c in ipairs(H.cells or {}) do
            if D2(c.x, c.z, C.x, C.z) > 2000 * 2000 then try(c.x, c.z, c.seen, "m" .. i) end   -- (not our own base)
        end
    end
    return best
end


-- a Liche's target (user 2026-12-11: "air labs and commanders near them #1 prio"): score = priority / (1 + distance / 4000)
--   commander near an enemy air lab 3.5, air lab 2.5, commander 2, other T2 lab 1.2
local function TargetRec(id) return H.coms[id] or H.labs[id] or H.bp[id] or H.bld[id] end
local function TargetValid(id, f)
    if H.coms[id] then return Fresh(H.coms[id], f) end
    return (H.labs[id] or H.bp[id] or H.bld[id]) ~= nil
end
local function TargetKind(id)
    if H.coms[id] then return "commander" end
    if H.labs[id] then return H.labs[id].air and "AIR lab" or "lab" end
    if H.bp[id] then return "builder" end
    return "building"
end
local function HpFracU(u)
    local hp, mx = Spring.GetUnitHealth(u)
    return (hp and mx and mx > 0) and hp / mx or 0
end

local function UValue(def)
    local ud = def and UnitDefs[def]
    return ud and ((ud.metalCost or 0) + (ud.energyCost or 0) / 60) or 50
end

-- every known enemy target as { id, x, z, v } under the weights W, and the value points (one bomb's worth round each), cached 1 s
local function Items(f, W)
    local it = {}
    for cu, rec in pairs(H.coms) do
        if Fresh(rec, f) then
            local nearAir = false
            for _, lr in pairs(H.labs) do if lr.air and D2(lr.x, lr.z, rec.x, rec.z) < 900 * 900 then nearAir = true end end
            local w = nearAir and W.comAir or W.com
            if w > 0 then it[#it + 1] = { id = cu, x = rec.x, z = rec.z, v = 2700 * w, com = true } end
        end
    end
    for lu, lr in pairs(H.labs) do it[#it + 1] = { id = lu, x = lr.x, z = lr.z, v = UValue(lr.def) * (lr.air and W.air or W.lab) } end
    for bu, br in pairs(H.bp) do if br.static or Fresh(br, f) then it[#it + 1] = { id = bu, x = br.x, z = br.z, v = UValue(br.def) * W.bp } end end
    for bu, br in pairs(H.bld) do it[#it + 1] = { id = bu, x = br.x, z = br.z, v = UValue(br.def) * (br.armed and W.armed or W.bld) } end
    return it
end
local function Points(f, mode)
    H.ptCache = H.ptCache or {}
    local pc = H.ptCache[mode]
    if pc and f - pc.f < 30 then return pc.pts, pc.items end
    local W = mode == "lab" and CFG.W_LAB or CFG.W_COM
    local items = Items(f, W)
    local R = CFG.POINT_R
    local grid = {}
    for i, t in ipairs(items) do
        local k = math.floor(t.x / R) * 65536 + math.floor(t.z / R)
        grid[k] = grid[k] or {}
        local g = grid[k]; g[#g + 1] = i
    end
    local pts = {}
    for _, c in ipairs(items) do
        local sum, best, bv = 0, c, c.v
        local gx, gz = math.floor(c.x / R), math.floor(c.z / R)
        for ix = gx - 1, gx + 1 do
            for iz = gz - 1, gz + 1 do
                for _, j in ipairs(grid[ix * 65536 + iz] or {}) do
                    local t = items[j]
                    if D2(c.x, c.z, t.x, t.z) <= R * R then
                        sum = sum + t.v
                        if t.v > bv and not t.com then best, bv = t, t.v end      -- aim at the biggest building in it
                    end
                end
            end
        end
        if c.com then best = c end                                               -- (a commander: aim at it)
        pts[#pts + 1] = { id = best.id, x = c.x, z = c.z, v = sum }
    end
    table.sort(pts, function(a, b) return a.v > b.v end)
    local byId = {}
    for _, p in ipairs(pts) do if not byId[p.id] or p.v > byId[p.id].v then byId[p.id] = p end end
    H.ptCache[mode] = { f = f, pts = pts, items = items, byId = byId }
    return pts, items
end
-- the enemy ground AA covering (x, z): how many, with AA_PAD to spare
local function AANear(x, z, pad)
    local n = 0
    for _, a in pairs(H.aa) do if D2(x, z, a.x, a.z) < (a.r + (pad or CFG.AA_PAD)) ^ 2 then n = n + 1 end end
    return n
end

local function LicheMode(u)
    if not H.labPass then
        local known = 0
        for _ in pairs(H.labs) do known = known + 1 end
        local seen = 0
        for _, g in ipairs(H.groups) do if g.seen > 0 then seen = seen + 1 end end
        -- (2026-12-11: "a lab killed and none known" fired at 2:36 after ONE lab, when only one was known yet)
        if (H.labKills >= 1 and known == 0 and seen >= 0.9 * #H.groups) or H.labKills >= H.nEnemy then
            H.labPass = true
            HEcho(string.format("first lab pass done (%d labs killed): commanders are targets now, %s", H.labKills, Clock(Spring.GetGameFrame())))
        end
    end
    return H.labPass and "com" or "lab"
end
local function PickTarget(lx, lz, f, taken, u)
    local pts = Points(f, LicheMode(u))
    local best, bs
    local hurt = u and HpFracU(u) < CFG.AA_HP
    for _, p in ipairs(pts) do
        -- another Liche's target is off limits unless it is a commander (user 2026-12-11: "I saw them both pick the same lab target and drop 2
        -- bombs on one lab. They should only drop their bombs on the same target if it is a commander")
        if p.v >= CFG.POINT_MIN and not (taken[p.id] and not H.coms[p.id]) and TargetRec(p.id) then
            local aa = AANear(p.x, p.z)
            local sc = (hurt and aa > 0) and -1 or p.v / (1 + math.sqrt(D2(lx, lz, p.x, p.z)) / CFG.DIST_SCALE) / (1 + CFG.AA_W * aa)
            if sc > 0 and (not bs or sc > bs) then best, bs = p.id, sc end
        end
    end
    return best, bs
end
local function ScoreOf(id, lx, lz, f, u)
    Points(f, LicheMode(u))
    local p = H.ptCache[LicheMode(u)].byId[id]
    if not p then return 0 end
    return p.v / (1 + math.sqrt(D2(lx, lz, p.x, p.z)) / CFG.DIST_SCALE)
end

-- bomb_run's EnRoute: the best target in a corridor of the straight path to the main one, far enough from it to reload on the way
local function OnTheWay(u, f, tx0, tz0, ex, main)
    local lx, _, lz = Spring.GetUnitPosition(u)
    local dx, dz = tx0 - lx, tz0 - lz
    local Dd = math.sqrt(dx * dx + dz * dz)
    if Dd < 1 then return nil end
    local keep = math.max(0, 9 - CFG.OPP_LEEWAY) * UnitDefs[D.liche].speed     -- it reloads by then (less the leeway)
    local ux, uz = dx / Dd, dz / Dd
    local _, items = Points(f, LicheMode(u))
    local best, bv
    for _, t in ipairs(items) do
        if not ex[t.id] and t.id ~= main and TargetRec(t.id) then
            local px, pz = t.x - lx, t.z - lz
            local along = px * ux + pz * uz
            if along >= 200 and along <= Dd - keep and math.abs(-px * uz + pz * ux) <= CFG.OPP_CORRIDOR and t.v >= CFG.OPP_MIN
                and (not bv or t.v > bv) then best, bv = t.id, t.v end
        end
    end
    return best
end

local function AnyFighter()
    for _, h in ipairs(H.hawk) do if Valid(h) then return true end end
    return false
end

-- where a fleeing aircraft goes: straight on along its heading (it flies over its target after firing; turning back keeps it in the
-- blast, 2026-12-11), or straight away from (fx, fz) when it is not moving
local function StraightOn(u, dist, fx, fz)
    local x, _, z = Spring.GetUnitPosition(u)
    local vx, _, vz = Spring.GetUnitVelocity(u)
    local l = math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2)
    if l > 0.5 then return x + vx / l * dist, z + vz / l * dist end
    local dx, dz = x - fx, z - fz
    l = math.max(1, math.sqrt(dx * dx + dz * dz))
    return x + dx / l * dist, z + dz / l * dist
end

local function HpFrac(u)
    local hp, mx = Spring.GetUnitHealth(u)
    return (hp and mx and mx > 0) and hp / mx or 0
end

-- a Liche low on health: home to the ring, where the 2 nearest ring commanders repair it
local function RepairLiche(u, f)
    local rl = Spring.GetUnitWeaponState(u, 1, "reloadState") or 0
    if H.repair[u] and rl > f + 15 and H.lastFire[u] ~= rl then
        H.lastFire[u] = rl
        H.drops = H.drops + 1
        local tg = H.opp[u]
        H.opp[u] = nil
        H.key[u] = nil
        HEcho(string.format("liche %d fired on its way home at %s on %s %s, drop %d", u, Clock(f), tg and TargetKind(tg) or "?", tostring(tg), H.drops))
    end
    local fr = HpFrac(u)
    local r = H.repair[u]
    if not r and fr >= CFG.HUNT_REPAIR then return false end
    if r and fr >= CFG.HUNT_REPAIRED then
        HEcho(string.format("liche %d repaired (%.0f%%) at %s", u, fr * 100, Clock(f)))
        for _, c in ipairs(r.coms or {}) do if role[c] and role[c].kind == "repair" then role[c] = nil; H.key[c] = nil end end
        H.repair[u] = nil
        return false
    end
    if not r then
        r = { f = f }
        H.repair[u] = r
        H.tgt[u] = nil
        HEcho(string.format("liche %d at %.0f%% health: home for repair, %s", u, fr * 100, Clock(f)))
    end
    local lx, _, lz = Spring.GetUnitPosition(u)
    -- a loaded Liche flying home drops on what it passes (user: "make sure the EnRoute also works when they are going back home")
    if not r.coms and (Spring.GetUnitWeaponState(u, 1, "reloadState") or 0) <= f and D2(lx, lz, C.x, C.z) > 1500 * 1500 then
        local o = OnTheWay(u, f, C.x, C.z, {}, nil)
        if o then
            local orc = TargetRec(o)
            local ols = Spring.GetUnitLosState(o, H.ally)
            if ols and ols.los then Order(u, "hopp" .. o, f, CMD.ATTACK, { o }, true)
            else Order(u, "hoppg" .. o, f, CMD.ATTACK, { orc.x, Spring.GetGroundHeight(orc.x, orc.z) or 0, orc.z }, true) end
            H.opp[u] = o
            return true
        end
    end
    if f % 300 == 0 then
        local _, ly = Spring.GetUnitPosition(u)
        HEcho(string.format("liche %d repairing: %.0f%%, %.0f over the ground, %.0f from home, helpers %d, %s", u, fr * 100,
            (ly or 0) - (Spring.GetGroundHeight(lx, lz) or 0), math.sqrt(D2(lx, lz, C.x, C.z)), #(r.coms or {}), Clock(f)))
    end
    if D2(lx, lz, C.x, C.z) < 400 * 400 then
        Order(u, "land", f, CMD_STOP, {}, true)                  -- an idle aircraft lands; a hovering one was not repaired (2026-12-11)
    else
        -- round the known ground AA on the straight line home: a waypoint beside the worst one (user: "it mainly matters for running back home")
        local dx, dz = C.x - lx, C.z - lz
        local Dd = math.max(1, math.sqrt(dx * dx + dz * dz))
        local ux, uz = dx / Dd, dz / Dd
        local worst, wl
        for _, a in pairs(H.aa) do
            local px, pz = a.x - lx, a.z - lz
            local along = px * ux + pz * uz
            local lat = -px * uz + pz * ux
            if along > 0 and along < Dd and math.abs(lat) < a.r + CFG.AA_PAD and (not wl or along < wl) then worst, wl = { a = a, lat = lat }, along end
        end
        if worst then
            local a = worst.a
            local side = worst.lat > 0 and -1 or 1                  -- pass on the side the line already leans to
            local wx, wz = a.x + (-uz) * side * (a.r + CFG.AA_PAD + 200), a.z + ux * side * (a.r + CFG.AA_PAD + 200)
            Order(u, string.format("homevia%d:%d", math.floor(wx / 200), math.floor(wz / 200)), f, CMD.MOVE,
                { wx, Spring.GetGroundHeight(wx, wz) or 0, wz }, true)
        else
            Order(u, "home", f, CMD.MOVE, { C.x, Spring.GetGroundHeight(C.x, C.z) or 0, C.z }, true)
        end
    end
    if D2(lx, lz, C.x, C.z) < 600 * 600 and not r.coms then
        local cand = {}
        for _, c in ipairs(coms) do
            if Valid(c) and not remote[c] then
                local x, _, z = Spring.GetUnitPosition(c)
                cand[#cand + 1] = { c = c, d = D2(x, z, lx, lz) }
            end
        end
        table.sort(cand, function(a, b) return a.d < b.d end)
        for _, z in ipairs(H.rez) do
            if Valid(z) then
                local x, _, zz = Spring.GetUnitPosition(z)
                cand[#cand + 1] = { c = z, d = D2(x, zz, lx, lz) - 1e8 }   -- the rez bots first
            end
        end
        table.sort(cand, function(a, b) return a.d < b.d end)
        r.coms = {}
        for i = 1, math.min(4 + CFG.BOT_REZ, #cand) do
            local c = cand[i].c
            r.coms[#r.coms + 1] = c
            role[c] = { kind = "repair", f = f }
            Spring.GiveOrderToUnit(c, CMD_REPAIR, { u }, {})
            H.key[c] = "repair" .. u
        end
    end
    return true
end

-- a Liche on its way to (tx, tz) that would reach firing range BRAKE_MIN..BRAKE_MAX frames before its bomb is back: STOP now (the attack
-- is given again BRAKE_WAIT frames later, by OneLiche).  Once per second, at most 3 times a target.
local function Brake(u, f, reload, tx, tz, key)
    local b = H.brake[u]
    if not b or b.key ~= key then b = { key = key, n = 0, f = -1e9 }; H.brake[u] = b end
    if reload <= f or b.n >= 3 or f - b.f < 30 then return false end
    local x, _, z = Spring.GetUnitPosition(u)
    local vx, _, vz = Spring.GetUnitVelocity(u)
    local sp = math.max(0.1, math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2))
    local arrive = math.max(0, math.sqrt(D2(x, z, tx, tz)) - 250) / sp
    local early = (reload - f) - arrive
    if early > CFG.BRAKE_MIN and early <= CFG.BRAKE_MAX then
        Spring.GiveOrderToUnit(u, CMD_STOP, {}, {})
        b.n, b.f = b.n + 1, f
        H.key[u] = nil                                     -- the attack is given again after the wait
        return true
    end
    return false
end

local function OneLiche(u, f, taken)
        if Valid(u) then
            if H.flee[u] and f < H.flee[u] then return end      -- running from a commander's death explosion
            local bk = H.brake[u]
            if bk and f - bk.f < CFG.BRAKE_WAIT then return end   -- braking: the 0.5 s after a STOP
            if RepairLiche(u, f) then return end
            local lx, _, lz = Spring.GetUnitPosition(u)
            local reload = Spring.GetUnitWeaponState(u, 1, "reloadState") or 0
            if reload > f + 15 and H.lastFire[u] ~= reload then
                -- it has just fired: log it, and chain on to the next target at once (tests/engine/liche_test.py: ATTACK the next target the
                -- moment it fires = a drop every 10.3 s; flying 1500 out and back = 19.8 s)
                H.lastFire[u] = reload
                H.drops = H.drops + 1
                local tg = H.opp[u] or H.tgt[u]
                if H.opp[u] then H.opp[u] = nil; H.key[u] = nil end
                HEcho(string.format("liche %d fired at %s on %s %s (health %.0f%%), drop %d", u, Clock(f), tg and TargetKind(tg) or "?",
                    tostring(tg), HpFrac(u) * 100, H.drops))
                if tg and H.coms[tg] then
                    H.shots[#H.shots + 1] = { t = tg, x = H.coms[tg].x, z = H.coms[tg].z, f = f }
                    if H.coms[tg].hit and f - H.coms[tg].hit < CFG.SOFTEN_S * 30 then
                        -- its second hit kills it (3150 x 2 > 3700) and its death blast (radius ~350) follows: straight on, out of it, before the
                        -- next target (2026-12-11: the Liches that chained on from a kill shot died 2-100 elmos from the commander)
                        local ax, az = StraightOn(u, 900, H.coms[tg].x, H.coms[tg].z)
                        ax = math.max(64, math.min(Game.mapSizeX - 64, ax))
                        az = math.max(64, math.min(Game.mapSizeZ - 64, az))
                        Spring.GiveOrderToUnit(u, CMD.MOVE, { ax, Spring.GetGroundHeight(ax, az) or 0, az }, {})
                        H.flee[u], H.key[u] = f + 75, "flee"
                        HEcho(string.format("liche %d: kill shot on commander %d, clearing its blast", u, tg))
                    end
                    H.coms[tg].hit = f
                end
                if tg then H.shotBy[tg] = { u = u, f = f }; H.recent[u] = { t = tg, f = f } end
                H.tgt[u] = nil
                H.spotF[u] = nil
            end
            local pc = H.pairCmd[u]
            if pc and pc.kind == "join" then
                -- to the lead, dropping on what is on the way if the bomb is back
                if reload <= f then
                    local o = OnTheWay(u, f, pc.x, pc.z, {}, nil)
                    if o then
                        H.opp[u] = o
                        local orc = TargetRec(o)
                        local ols = Spring.GetUnitLosState(o, H.ally)
                        if ols and ols.los then Order(u, "jopp" .. o, f, CMD.ATTACK, { o }, true)
                        else Order(u, "joppg" .. o, f, CMD.ATTACK, { orc.x, Spring.GetGroundHeight(orc.x, orc.z) or 0, orc.z }, true) end
                        return
                    end
                end
                Order(u, string.format("join%d:%d", math.floor(pc.x / 300), math.floor(pc.z / 300)), f, CMD.MOVE,
                    { pc.x, Spring.GetGroundHeight(pc.x, pc.z) or 0, pc.z }, true)
                return
            elseif pc and pc.kind == "hold" then
                Order(u, string.format("phold%d:%d:%d", pc.t, math.floor(pc.x / 200), math.floor(pc.z / 200)), f, CMD.MOVE,
                    { pc.x, Spring.GetGroundHeight(pc.x, pc.z) or 0, pc.z }, true)
                H.tgt[u] = pc.t
                return
            elseif pc and (pc.kind == "strike" or pc.kind == "go") then
                H.tgt[u] = pc.t                                      -- (the attack code below; "go" may still drop on the way)
            end
            local t = H.tgt[u]
            if t and not TargetValid(t, f) then t = nil end
            if t and taken[t] and not H.coms[t] and not pc and (H.licheNo[u] or 0) > 1 then t = nil; H.tgt[u] = nil end   -- (the later one gives way)
            if t and f - (H.retF[u] or 0) >= 30 and not pc then
                H.retF[u] = f
                local cr = TargetRec(t)
                if cr and D2(lx, lz, cr.x, cr.z) > 600 * 600 then
                    local ex0 = {}
                    for k2, v2 in pairs(taken) do ex0[k2] = v2 end
                    local nt, ns = PickTarget(lx, lz, f, ex0, u)
                    if nt and nt ~= t and ns > CFG.RETARGET * ScoreOf(t, lx, lz, f, u) then
                        HEcho(string.format("liche %d re-targets to %s %d (%.0f vs %.0f), %s", u, TargetKind(nt), nt, ns, ScoreOf(t, lx, lz, f, u), Clock(f)))
                        t = nil
                        H.tgt[u] = nil
                    end
                end
            end
            -- another Liche has just fired at it: keep off (its blast, and the commander's death explosion; 2026-12-11)
            local function hot(id) local sb = id and H.shotBy[id]; return sb and sb.u ~= u and f - sb.f < 8 * 30 end
            if hot(t) and not pc then t = nil end                     -- (a pair strike: both on the same commander, on purpose)
            if not t then
                local ex = {}
                for k, v in pairs(taken) do ex[k] = v end
                for id in pairs(H.shotBy) do if hot(id) then ex[id] = true end end
                local rc = H.recent[u]
                if rc and f - rc.f < 9 * 30 then ex[rc.t] = true end   -- (not the one it has just shot, until it has reloaded)
                t = PickTarget(lx, lz, f, ex, u)
                if hot(t) then t = nil end
            end
            if t and not TargetRec(t) then t = nil end
            if t ~= H.tgt[u] and t then
                local rec = TargetRec(t)
                HEcho(string.format("liche %d -> %s %d at %.0f,%.0f, %s", u, TargetKind(t), t, rec.x, rec.z, Clock(f)))
                H.spotF[u] = nil
            end
            H.tgt[u] = t
            if t and reload <= f then
                local ex = {}
                for k2, v2 in pairs(taken) do if not H.coms[k2] then ex[k2] = v2 end end
                local rc2 = H.recent[u]
                if rc2 and f - rc2.f < 9 * 30 then ex[rc2.t] = true end
                local o = H.opp[u]
                if not (o and TargetRec(o)) then
                    local mr = TargetRec(t)
                    o = mr and OnTheWay(u, f, mr.x, mr.z, ex, t) or nil
                end
                H.opp[u] = o
                if o then
                    local orc = TargetRec(o)
                    if Brake(u, f, Spring.GetUnitWeaponState(u, 1, "reloadState") or 0, orc.x, orc.z, "o" .. o) then return end
                    local ols = Spring.GetUnitLosState(o, H.ally)
                    if ols and ols.los then Order(u, "opp" .. o, f, CMD.ATTACK, { o }, true)
                    else Order(u, "oppg" .. o, f, CMD.ATTACK, { orc.x, Spring.GetGroundHeight(orc.x, orc.z) or 0, orc.z }, true) end
                    taken[t] = true
                    return
                end
            elseif H.opp[u] then
                H.opp[u] = nil
            end
            if t then
                taken[t] = true
                local rec = TargetRec(t)
                if Brake(u, f, reload, rec.x, rec.z, "t" .. t) then return end
                local ls = Spring.GetUnitLosState(t, H.ally)
                if ls and ls.los then
                    Order(u, "a" .. t, f, CMD.ATTACK, { t }, true)        -- in sight: one clean run, never re-sent while it flies it
                elseif false then                                            -- (the spotting hold: removed, it made the Liches wait)
                    -- not in sight: hold short while the Highwinds fly ahead to spot it (user: "the bombers are targeting in fog")
                    H.spotF[u] = H.spotF[u] or f
                    local dx, dz = lx - rec.x, lz - rec.z
                    local l = math.max(1, math.sqrt(dx * dx + dz * dz))
                    local k = math.min(1, CFG.SPOT_HOLD / l)
                    local hx, hz = rec.x + dx * k, rec.z + dz * k
                    Order(u, "hold" .. t, f, CMD.MOVE, { hx, Spring.GetGroundHeight(hx, hz) or 0, hz }, true)
                else
                    Order(u, string.format("g%d:%d:%d", t, math.floor(rec.x / 300), math.floor(rec.z / 300)), f, CMD.ATTACK,
                        { rec.x, Spring.GetGroundHeight(rec.x, rec.z) or 0, rec.z }, true)
                end
            else
                local p = Stalest(lx, lz, f) or (enemyCx and { x = enemyCx, z = enemyCz, key = "centre" })
                if p then Order(u, "m" .. p.key, f, CMD.MOVE, { p.x, Spring.GetGroundHeight(p.x, p.z) or 0, p.z }, true) end
            end
        end
end

-- the pair's plan for this tick: H.pairCmd[u] = { kind = "join", x, z } | { kind = "hold", t, x, z } | { kind = "strike", t } | nil (alone)
local function PairPlan(f)
    H.pairCmd = {}
    if not CFG.PAIR then return end
    local up = {}
    for _, l in ipairs(H.liche) do
        if Valid(l) and not H.repair[l] and not (H.flee[l] and f < H.flee[l]) and HpFracU(l) >= CFG.PAIR_MIN_HP then up[#up + 1] = l end
    end
    if #up < 2 then H.pairT = nil; return end
    table.sort(up, function(a, b) return (H.licheNo[a] or 0) < (H.licheNo[b] or 0) end)
    local a, b = up[1], up[2]
    local ax, _, az = Spring.GetUnitPosition(a)
    local bx, _, bz = Spring.GetUnitPosition(b)
    if not H.pairJoined then
        if D2(ax, az, bx, bz) < CFG.PAIR_JOIN * CFG.PAIR_JOIN then
            H.pairJoined = true
            HEcho(string.format("liches %d + %d joined up: commander snipes, %s", a, b, Clock(f)))
        else
            H.pairCmd[b] = { kind = "join", x = ax, z = az }        -- the lead keeps hunting; the second flies to it, dropping on the way
            return
        end
    end
    -- a commander for both: the best fresh one by distance from the pair, an air lab next to it (x1.5) and the AA round it
    local cx, cz = (ax + bx) / 2, (az + bz) / 2
    local t = H.pairT
    if t and not (H.coms[t] and Fresh(H.coms[t], f)) then t = nil end
    if not t then
        local bs
        for cu, rec in pairs(H.coms) do
            if Fresh(rec, f) then
                local nearAir = false
                for _, lr in pairs(H.labs) do if lr.air and D2(lr.x, lr.z, rec.x, rec.z) < 900 * 900 then nearAir = true end end
                local sc = (nearAir and 1.5 or 1) / (1 + math.sqrt(D2(cx, cz, rec.x, rec.z)) / CFG.DIST_SCALE) / (1 + CFG.AA_W * AANear(rec.x, rec.z))
                if not bs or sc > bs then t, bs = cu, sc end
            end
        end
        if t then HEcho(string.format("pair -> commander %d at %.0f,%.0f (AA %d), %s", t, H.coms[t].x, H.coms[t].z, AANear(H.coms[t].x, H.coms[t].z), Clock(f))) end
    end
    H.pairT = t
    if not t then
        if D2(ax, az, bx, bz) > (2 * CFG.PAIR_JOIN) ^ 2 then H.pairCmd[b] = { kind = "join", x = ax, z = az } end   -- stay together
        return
    end
    local rec = H.coms[t]
    local da, db = math.sqrt(D2(ax, az, rec.x, rec.z)), math.sqrt(D2(bx, bz, rec.x, rec.z))
    local ra = (Spring.GetUnitWeaponState(a, 1, "reloadState") or 0) - f
    local rb = (Spring.GetUnitWeaponState(b, 1, "reloadState") or 0) - f
    local sp = UnitDefs[D.liche].speed / 30
    -- strike together: both within PAIR_NEAR of it and both bombs back by the time they are there; else the nearer holds short
    local ready = da < CFG.PAIR_NEAR and db < CFG.PAIR_NEAR and ra <= (da - 250) / sp + 15 and rb <= (db - 250) / sp + 15
    for _, l in ipairs({ a, b }) do
        local lx, _, lz = Spring.GetUnitPosition(l)
        local d = (l == a) and da or db
        if ready then
            H.pairCmd[l] = { kind = "strike", t = t }
        elseif d < CFG.PAIR_HOLD + 200 then
            local k = CFG.PAIR_HOLD / math.max(d, 1)
            H.pairCmd[l] = { kind = "hold", t = t, x = rec.x + (lx - rec.x) * k, z = rec.z + (lz - rec.z) * k }
        else
            H.pairCmd[l] = { kind = "go", t = t }                    -- on its way in (drops on the way if it reloads in time)
        end
    end
end

local function HuntLiches(f)
    PairPlan(f)
    for _, u in ipairs(H.liche) do
        -- what the other Liches are going for (their main targets and their on-the-way drops)
        local taken = {}
        for _, o in ipairs(H.liche) do
            if o ~= u and Valid(o) then
                if H.tgt[o] then taken[H.tgt[o]] = true end
                if H.opp[o] then taken[H.opp[o]] = true end
            end
        end
        OneLiche(u, f, taken)
    end
end

local function ExtraScouts(f)
    for _, sc in ipairs(H.scouts) do
        if Valid(sc) and not (H.flee[sc] and f < H.flee[sc]) then
            local x, _, z = Spring.GetUnitPosition(sc)
            local cur = H.scoutGoals[sc]
            if not (cur and D2(x, z, cur.x, cur.z) > 300 * 300 and f - cur.f < 45 * 30) then
                local avoid = {}
                for _, g in pairs(H.scoutGoals) do avoid[g.key] = true end
                if H.scoutGoal then avoid[H.scoutGoal.key] = true end
                if cur then avoid[cur.key] = true end
                local best = Stalest(x, z, f, avoid)                -- an area no other scout is heading for
                if best then
                    local dx, dz = x - best.x, z - best.z
                    local l = math.sqrt(dx * dx + dz * dz)
                    local k = l > CFG.SCOUT_SHORT and CFG.SCOUT_SHORT / l or 0
                    local gx2, gz2 = best.x + dx * k, best.z + dz * k
                    H.scoutGoals[sc] = { x = gx2, z = gz2, f = f, key = best.key }
                    Spring.GiveOrderToUnit(sc, CMD.MOVE, { gx2, Spring.GetGroundHeight(gx2, gz2) or 0, gz2 }, {})
                end
            end
        end
    end
end

local function HuntScout(f)
    ExtraScouts(f)
    if not Valid(peep) or (H.flee[peep] and f < H.flee[peep]) then return end
    local x, _, z = Spring.GetUnitPosition(peep)
    local cur = H.scoutGoal
    if cur and D2(x, z, cur.x, cur.z) > 300 * 300 and f - (H.scoutF or 0) < 45 * 30 then return end   -- still on its way
    local p = Stalest(x, z, f, cur and cur.key)
    if p then
        -- stop short of it: the scout sees 865, a commander's laser (which hits aircraft) reaches 300
        local dx, dz = x - p.x, z - p.z
        local l = math.sqrt(dx * dx + dz * dz)
        local k = l > CFG.SCOUT_SHORT and CFG.SCOUT_SHORT / l or 0
        p.x, p.z = p.x + dx * k, p.z + dz * k
        H.scoutGoal, H.scoutF = p, f
        Spring.GiveOrderToUnit(peep, CMD.MOVE, { p.x, Spring.GetGroundHeight(p.x, p.z) or 0, p.z }, {})
    end
end

local function HuntFighters(f)
    -- the targets the Liches cannot see: 2 Highwinds each fly ahead to SPOT_SHORT short of it (from our side); the rest fight over home
    local spots = {}
    for _, l in ipairs(H.liche) do
        local t = H.tgt[l]
        if Valid(l) and t and TargetRec(t) and not H.repair[l] then
            local ls = Spring.GetUnitLosState(t, H.ally)
            local rec = TargetRec(t)
            local lx, _, lz = Spring.GetUnitPosition(l)
            local dx, dz = lx - rec.x, lz - rec.z
            local d = math.max(1, math.sqrt(dx * dx + dz * dz))
            spots[#spots + 1] = { t = t, x = rec.x + dx / d * CFG.SPOT_SHORT, z = rec.z + dz / d * CFG.SPOT_SHORT, seen = ls and ls.los }
        end
    end
    local free = {}
    for _, h in ipairs(H.hawk) do
        if Valid(h) and not (H.flee[h] and f < H.flee[h]) then free[#free + 1] = h end
    end
    -- one escort per Liche (user 2026-12-11: "one lich does die to a fig so maybe try and keep a fig with each bomber"): the nearest free
    -- Highwind GUARDs it; it keeps that Liche while both live
    H.escort = H.escort or {}
    for _, l in ipairs(H.liche) do
        -- only while the Liche is on the enemy's side of the map (user 2026-12-11: "the escorts should still stay but only when they are on
        -- the enemy side of the map")
        local lx0, _, lz0 = Spring.GetUnitPosition(l)
        local enemySide = lx0 and D2(lx0, lz0, Game.mapSizeX - C.x, Game.mapSizeZ - C.z) < D2(lx0, lz0, C.x, C.z)
        if Valid(l) and not H.repair[l] and enemySide then
            local e = H.escort[l]
            if not Valid(e) then
                local lx, _, lz = Spring.GetUnitPosition(l)
                local bi, bd
                for i, h in ipairs(free) do
                    local x, _, z = Spring.GetUnitPosition(h)
                    local d = D2(x, z, lx, lz)
                    if not bd or d < bd then bi, bd = i, d end
                end
                e = bi and free[bi] or nil
                H.escort[l] = e
            end
            if e then
                for i, h in ipairs(free) do if h == e then table.remove(free, i); break end end
                Order(e, "escort" .. l, f, CMD.GUARD, { l }, true)
            end
        end
    end
    for _, sp in ipairs(spots) do
        for _ = 1, 2 do
            local bi, bd
            for i, h in ipairs(free) do
                local x, _, z = Spring.GetUnitPosition(h)
                local d = D2(x, z, sp.x, sp.z)
                if not bd or d < bd then bi, bd = i, d end
            end
            if bi then
                local h = table.remove(free, bi)
                Order(h, "spot" .. sp.t, f, sp.seen and CMD.FIGHT or CMD.MOVE, { sp.x, Spring.GetGroundHeight(sp.x, sp.z) or 0, sp.z }, true)
            end
        end
    end
    -- then one per gunship squad on the enemy side (user: "make sure that fighters protect them")
    local guarded = {}
    for _, g in ipairs(H.gun) do
        local k = H.gunBase and H.gunBase[g]
        if Valid(g) and k and not guarded[k] and #free > 0 then
            local gx, _, gz = Spring.GetUnitPosition(g)
            if D2(gx, gz, Game.mapSizeX - C.x, Game.mapSizeZ - C.z) < D2(gx, gz, C.x, C.z) then
                guarded[k] = true
                local bi, bd
                for i, h in ipairs(free) do
                    local x, _, z = Spring.GetUnitPosition(h)
                    local d = D2(x, z, gx, gz)
                    if not bd or d < bd then bi, bd = i, d end
                end
                local h = table.remove(free, bi)
                Order(h, "gesc" .. g, f, CMD.GUARD, { g }, true)
            end
        end
    end
    -- the rest hunt enemy aircraft seen in the last 20 s (user: "have them try and kill enemy figs if they are seen, not just hang around"),
    -- the nearest to each; none seen -> over home
    for _, h in ipairs(free) do
        local hx, _, hz = Spring.GetUnitPosition(h)
        local best, bd
        for u, ap in pairs(H.airPos or {}) do
            local d = D2(hx, hz, ap.x, ap.z)
            if not bd or d < bd then best, bd = u, d end
        end
        if best then
            local ap = H.airPos[best]
            local ls = Spring.GetUnitLosState(best, H.ally)
            if ls and ls.los then Order(h, "air" .. best, f, CMD.ATTACK, { best }, true)
            else Order(h, string.format("airmv%d:%d", math.floor(ap.x / 400), math.floor(ap.z / 400)), f, CMD.FIGHT,
                { ap.x, Spring.GetGroundHeight(ap.x, ap.z) or 0, ap.z }, true) end
        else
            Order(h, "home", f, CMD.FIGHT, { C.x, Spring.GetGroundHeight(C.x, C.z) or 0, C.z }, true)
        end
    end
end

-- the enemy bases the gunships clear: clusters of known AA, build power, labs and commanders (BASE_R)
local function Bases(f)
    local pts = {}
    for u, a in pairs(H.aa) do if a.static or f - a.f < 30 * 30 then pts[#pts + 1] = { u = u, x = a.x, z = a.z, k = "aa" } end end
    for u, r in pairs(H.labs) do pts[#pts + 1] = { u = u, x = r.x, z = r.z, k = "bp" } end
    for u, r in pairs(H.bp) do if r.static or Fresh(r, f) then pts[#pts + 1] = { u = u, x = r.x, z = r.z, k = "bp" } end end
    for u, r in pairs(H.coms) do if Fresh(r, f) then pts[#pts + 1] = { u = u, x = r.x, z = r.z, k = "com" } end end
    -- user 2026-12-11: "they want to kill cons, nanos, labs, coms. Killing random mexs or llts is the lowest priority"
    -- armed buildings (LLTs ...) before mexes / winds (user 2026-12-11: "so it stops shooting them and ground units can clean up")
    for u, r in pairs(H.bld) do if not H.aa[u] then pts[#pts + 1] = { u = u, x = r.x, z = r.z, k = r.armed and "def" or "low" } end end
    local bases, R2 = {}, CFG.BASE_R * CFG.BASE_R
    for _, p in ipairs(pts) do
        local home
        for _, bs in ipairs(bases) do if D2(p.x, p.z, bs.x, bs.z) < R2 then home = bs; break end end
        if not home then home = { x = p.x, z = p.z, aa = {}, bp = {}, com = {}, def = {}, low = {}, n = 0 }; bases[#bases + 1] = home end
        local l = home[p.k]; l[#l + 1] = p
        home.n = home.n + 1
        home.x, home.z = home.x + (p.x - home.x) / home.n, home.z + (p.z - home.z) / home.n
    end
    -- no known build power but commanders anywhere: the commanders, and the buildings, are what is left (user 2026-12-11)
    local anyBP = false
    for _, bs in ipairs(bases) do if #bs.bp > 0 or #bs.aa > 0 then anyBP = true end end
    H.noBP = not anyBP
    for _, bs in ipairs(bases) do
        bs.key = math.floor(bs.x / 1500) .. ":" .. math.floor(bs.z / 1500)
        bs.need = math.max(CFG.GUN_MIN, math.min(CFG.GUN_MAX, math.ceil(2 * #bs.aa + 0.5 * #bs.bp + 2 * #bs.com)))
        bs.live = (#bs.aa + #bs.bp + #bs.com) > 0 or (H.noBP and (#bs.def + #bs.low) > 0)
    end
    return bases
end

-- gunships: squads on the best bases, AA first then build power then commanders; a cleared base keeps one gunship
local function HuntGunships(f)
    local alive = {}
    for _, g in ipairs(H.gun) do if Valid(g) then alive[#alive + 1] = g end end
    if #alive == 0 then return end
    local bases = Bases(f)
    local byKey = {}
    for _, bs in ipairs(bases) do byKey[bs.key] = bs end
    H.gunBase = H.gunBase or {}
    H.cleanup = H.cleanup or {}
    -- keep squads on live bases (up to their need); a base gone quiet keeps its cleaner, the rest are free
    local count, free = {}, {}
    for _, g in ipairs(alive) do
        local k = H.gunBase[g]
        local bs = k and byKey[k]
        if bs and bs.live and (count[k] or 0) < bs.need then
            count[k] = (count[k] or 0) + 1
        elseif k and H.cleanup[k] == g and bs and (#bs.def + #bs.low) > 0 then
            -- the one left to kill the mexes / winds of a cleared base, while there are any (user: "if there is nothing left to kill there is no
            -- point in staying there")
        elseif k and not (bs and bs.live) and not H.cleanup[k] and bs and (#bs.def + #bs.low) > 0 then
            H.cleanup[k] = g
            HEcho(string.format("gunship %d stays to clean up base %s (%d buildings), %s", g, k, #bs.low, Clock(f)))
        else
            if k and H.cleanup[k] == g then H.cleanup[k] = nil end
            H.gunBase[g] = nil
            free[#free + 1] = g
        end
    end
    -- free gunships to the best bases still short: (2 x AA + build power) / (1 + distance / 4000), the nearest gunships first
    local cx, cz = 0, 0
    for _, g in ipairs(alive) do local x, _, z = Spring.GetUnitPosition(g); cx, cz = cx + x, cz + z end
    cx, cz = cx / #alive, cz / #alive
    table.sort(bases, function(p, q)
        local sp = (2 * #p.aa + #p.bp) / (1 + math.sqrt(D2(cx, cz, p.x, p.z)) / 4000)
        local sq = (2 * #q.aa + #q.bp) / (1 + math.sqrt(D2(cx, cz, q.x, q.z)) / 4000)
        return sp > sq
    end)
    for _, bs in ipairs(bases) do
        if bs.live then
            while (count[bs.key] or 0) < bs.need and #free > 0 do
                local bi, bd
                for i, g in ipairs(free) do
                    local x, _, z = Spring.GetUnitPosition(g)
                    local d = D2(x, z, bs.x, bs.z)
                    if not bd or d < bd then bi, bd = i, d end
                end
                local g = table.remove(free, bi)
                H.gunBase[g] = bs.key
                count[bs.key] = (count[bs.key] or 0) + 1
                if H.cleanup[bs.key] == g then H.cleanup[bs.key] = nil end
            end
        end
    end
    -- orders: in its base, the nearest AA, else build power, else a commander; a cleaner / an idle one fights over its spot
    for _, g in ipairs(alive) do
        local k = H.gunBase[g]
        local bs = k and byKey[k]
        local gx, _, gz = Spring.GetUnitPosition(g)
        local tgt
        if bs then
            local bpc = {}
            for _, p in ipairs(bs.bp) do bpc[#bpc + 1] = p end
            for _, p in ipairs(bs.com) do bpc[#bpc + 1] = p end
            local tiers = (H.cleanup[k] == g or H.noBP) and { bs.aa, bpc, bs.def, bs.low } or { bs.aa, bpc }
            for _, list in ipairs(tiers) do
                local bd
                for _, p in ipairs(list) do
                    local d = D2(gx, gz, p.x, p.z)
                    if not bd or d < bd then tgt, bd = p, d end
                end
                if tgt then break end
            end
        end
        local aaTgt = tgt and bs and H.aa[tgt.u] ~= nil
        if aaTgt and (count[k] or 0) < 2 then
            -- (user 2026-12-11: "if gunships are going to kill aa they should go as a group of at least two"): hold short of its reach
            local a = H.aa[tgt.u]
            local dx, dz = gx - a.x, gz - a.z
            local l = math.max(1, math.sqrt(dx * dx + dz * dz))
            local hx, hz = a.x + dx / l * (a.r + 400), a.z + dz / l * (a.r + 400)
            Order(g, "gwait" .. tgt.u, f, CMD.MOVE, { hx, Spring.GetGroundHeight(hx, hz) or 0, hz }, true)
        elseif tgt then
            local ls = Spring.GetUnitLosState(tgt.u, H.ally)
            -- (user 2026-12-11: "don't fight command the gunships": FIGHT stops for any mex or LLT on the way; on MOVE they shoot what they pass)
            if ls and ls.los then Order(g, "g" .. tgt.u, f, CMD.ATTACK, { tgt.u }, true)
            else Order(g, "gm" .. tgt.u, f, CMD.MOVE, { tgt.x, Spring.GetGroundHeight(tgt.x, tgt.z) or 0, tgt.z }, true) end
        else
            -- nothing to do: to the stalest enemy area (it looks as it flies), not sitting still (user: "too many gunships ended up doing nothing")
            H.gunBase[g] = nil
            local p = Stalest(gx, gz, f) or (enemyCx and { x = enemyCx, z = enemyCz, key = "centre" })
            if p then Order(g, "glook" .. p.key, f, CMD.MOVE, { p.x, Spring.GetGroundHeight(p.x, p.z) or 0, p.z }, true) end
        end
    end
    H.gunSquads = count
end

-- after the queue: idle commanders take the nearest free land mex on our side
local function FollowMex(f)
    local builders = {}
    for _, u in ipairs(coms) do builders[#builders + 1] = u end
    for _, u in ipairs(H.cons) do builders[#builders + 1] = u end
    for _, u in ipairs(builders) do
        if Valid(u) then
            local q = First(u)
            local busy = q and q.id < 0
            if not busy and not (role[u] and (role[u].kind == "reclaim" or role[u].kind == "guard" or role[u].kind == "repair")) then
                local ux, _, uz = Spring.GetUnitPosition(u)
                local best, bd
                local gr = Spring.GetGameRulesParam
                for i = 1, gr("mex_count") or 0 do
                    local x, z = gr("mex_x" .. i), gr("mex_z" .. i)
                    if x and z and not H.claimed[i] and (Spring.GetGroundHeight(x, z) or 0) > 0
                        and D2(x, z, C.x, C.z) < D2(x, z, Game.mapSizeX - C.x, Game.mapSizeZ - C.z) then
                        local d = D2(ux, uz, x, z)
                        if d < CFG.FOLLOW_R * CFG.FOLLOW_R and (not bd or d < bd)
                            and Spring.TestBuildOrder(D.mex, x, Spring.GetGroundHeight(x, z) or 0, z, 0) > 0 then
                            best, bd = i, d
                        end
                    end
                end
                if best then
                    H.claimed[best] = f
                    Build(u, D.mex, gr("mex_x" .. best), gr("mex_z" .. best))
                    role[u] = { kind = "fmex", f = f }
                elseif CFG.SCALE then
                    local m = Res("metal")
                    local e, es = Res("energy")
                    if m > CFG.SCALE_M and e < 0.5 * es then
                        CFG.N_SOLARS = math.max(CFG.N_SOLARS, solarsStarted + 1)   -- (the cap no longer binds after the queue)
                        GiveSolar(u, f)
                    end
                end
            end
        end
    end
    for i, cf in pairs(H.claimed) do if f - cf > 60 * 30 then H.claimed[i] = nil end end   -- a claim lapses after a minute
end

-- after the queue: the T2 plant keeps HUNT_REBUILD Liches alive (and a radar plane when the scout is gone); HUNT_GUARDS commanders help it
local function CountAlive(list) local n = 0; for _, u in ipairs(list) do if Valid(u) then n = n + 1 end end; return n end
local function Pending(def) local n = 0; for _, d in pairs(H.pend) do if d == def then n = n + 1 end end; return n end

local function HuntSupply(f)
    if not Valid(aap) or phase ~= "hunt" then return end
    if #H.plants == 0 then H.plants[1] = aap end
    if CFG.HUNT_PROD then
        local nAir = 0
        for _ in pairs(H.air) do nAir = nAir + 1 end
        local wantFig = math.min(CFG.FIG_MAX, math.ceil(CFG.FIG_MIN + CFG.FIG_PER_AIR * nAir))
        for _, p in ipairs(H.plants) do
            if Valid(p) then
                local done = select(5, Spring.GetUnitHealth(p))
                local q = Spring.GetFactoryCommands(p, 2) or {}
                -- one order at a time: the queue shows an order ~1 s late, so a plant waits for the unit it was given (or 60 s)
                local waiting = H.pend[p] and f - (H.pendF[p] or 0) < 60 * 30
                if (done or 0) >= 1 and #q == 0 and not Spring.GetUnitIsBuilding(p) and not waiting then
                    local d
                    local e, es = Res("energy")
                    if not Valid(peep) and Pending(D.awac) == 0 then d = D.awac        -- user: "it should always be a scout"
                    elseif CFG.SCALE and not Valid(H.aca) and Pending(D.aca) == 0 then d = D.aca
                    elseif CountAlive(H.liche) + Pending(D.liche) < CFG.HUNT_REBUILD and (next(H.coms) or next(H.labs) or H.nEnemy - H.kills > 0)
                        and (e > 0.5 * es or CountAlive(H.liche) == 0) then d = D.liche
                    elseif not Valid(peep) and Pending(D.awac) == 0 then d = D.awac
                    elseif H.noBP and 1 + CountAlive(H.scouts) + Pending(D.awac) < CFG.SCOUTS_MAX then d = D.awac
                    elseif CountAlive(H.hawk) + Pending(D.hawk) < wantFig then d = D.hawk
                    else d = D.gun end
                    Spring.GiveOrderToUnit(p, -d, {}, {})
                    H.pend[p], H.pendF[p] = d, f
                    HEcho(string.format("plant %d -> %s, %s (liches %d, hawks %d/%d, guns %d, enemy air %d)", p, UnitDefs[d].name, Clock(f),
                        CountAlive(H.liche), CountAlive(H.hawk), wantFig, CountAlive(H.gun), nAir))
                end
            end
        end
    end
    local n = 0
    for _, c in ipairs(coms) do
        if Valid(c) and not remote[c] then
            n = n + 1
            local q = First(c)
            local idle = not q or (q.id >= 0 and q.id ~= CMD_REPAIR and q.id ~= CMD_RECLAIM and q.id ~= CMD_GUARD)
            if (n <= CFG.HUNT_GUARDS or idle) and not (role[c] and (role[c].kind == "repair" or role[c].kind == "fmex" or role[c].kind == "botlab")) then
                role[c] = { kind = "guard", f = f }
                Order(c, "guardplant", f, CMD.GUARD, { aap }, true)
            end
        end
    end
end

-- a shot whose target we did not see die: a commander wreck near the impact = a kill (wrecks are always visible and name their unit);
-- 20 s on, its last spot in our sight without it = not there any more (dropped from the targets; the scout finds it again)
local function CheckShots(f)
    for i = #H.shots, 1, -1 do
        local sh = H.shots[i]
        local rec = H.coms[sh.t]
        if not rec or rec.f > sh.f + 30 then
            table.remove(H.shots, i)                               -- seen dying (KILL), or seen alive after the shot
        elseif f - sh.f > 90 then
            local found
            for _, fid in ipairs(Spring.GetFeaturesInCylinder(sh.x, sh.z, 450) or {}) do
                local name = Spring.GetFeatureResurrect(fid)
                local ud = name and UnitDefNames[name]
                if ud and ud.customParams and ud.customParams.iscommander then found = true; break end
            end
            if found then
                table.remove(H.shots, i)
                HEcho(string.format("commander %d: a commander wreck at the impact (%.0f,%.0f), %s", sh.t, sh.x, sh.z, Clock(f)))
                HuntDestroyed(sh.t)
            elseif f - sh.f > 20 * 30 then
                table.remove(H.shots, i)
                if Spring.IsPosInLos(rec.x, Spring.GetGroundHeight(rec.x, rec.z) or 0, rec.z, H.ally) then
                    H.coms[sh.t] = nil
                    H.probable = H.probable + 1
                    HEcho(string.format("commander %d: not at its last spot 20 s after a shot and no wreck; dropped, %s", sh.t, Clock(f)))
                end
            end
        end
    end
end

-- HOME_AA Nettles on a ring of 300 round the plant, split over the HUNT_GUARDS commanders, then they guard the plant
HomeAA = function(f)
    local guards = {}
    for _, c in ipairs(coms) do
        if Valid(c) and not remote[c] and #guards < CFG.HUNT_GUARDS then guards[#guards + 1] = c end
    end
    if #guards == 0 then return end
    local placed = 0
    for k = 1, CFG.HOME_AA do
        local a = (k - 1) / CFG.HOME_AA * 2 * math.pi
        for _, r in ipairs({ 300, 360, 240, 420 }) do
            local bx, by, bz = Spring.Pos2BuildPos(D.aa, C.x + r * math.cos(a), 0, C.z + r * math.sin(a))
            if bx and Spring.TestBuildOrder(D.aa, bx, Spring.GetGroundHeight(bx, bz) or 0, bz, 0) > 0 then
                local g = guards[placed % #guards + 1]
                Build(g, D.aa, bx, bz, { "shift" })
                placed = placed + 1
                break
            end
        end
    end
    for _, g in ipairs(guards) do
        Spring.GiveOrderToUnit(g, CMD_GUARD, { aap }, { "shift" })
        H.key[g], H.keyF[g] = "guardplant", f
        role[g] = { kind = "guard", f = f }
    end
    HEcho(string.format("home AA: %d Nettles queued on %d commanders, %s", placed, #guards, Clock(f)))
end

-- after the queue (SCALE): spend a metal float -- energy short: advanced solar; else nanos round the plant, then a second T2 plant.
-- The air con places it (50 BP); the plant's guard commanders repair the frame.
local function ScaleSite(def, r0, r1)
    for r = r0, r1, 48 do
        for k = 0, 17 do
            local a = k / 18 * 2 * math.pi + r * 0.01
            local bx, by, bz = Spring.Pos2BuildPos(def, C.x + r * math.cos(a), 0, C.z + r * math.sin(a))
            local key = math.floor(bx or 0) .. ":" .. math.floor(bz or 0)
            -- 2 = free (1 = a unit in the way: a ring commander stood on a nano site and the order never started, 2026-12-11)
            if bx and not H.badSite[key] and Spring.TestBuildOrder(def, bx, Spring.GetGroundHeight(bx, bz) or 0, bz, 0) >= 2
                and #(Spring.GetFeaturesInCylinder(bx, bz, 64) or {}) == 0 then
                return bx, bz
            end
        end
    end
end

-- what each air con can build (2026-12-11: the T2 air con cannot build nanos -- a T1 building -- so its nano orders were refused):
--   T2 air con: another T2 plant (to MAX_PLANTS, metal over SECOND_AAP_M), else a fusion when energy is short
--   T1 air con: an advanced solar when energy is short, else nanos round the plant (to NANOS_MAX), else an advanced solar when metal floats
local function ScaleChoice(B, m, e, es)
    local _, _, _, mi = Res("metal")
    local _, _, _, ei = Res("energy")
    -- what the plants build costs ~20 energy a metal; a full bank is never short (2026-12-11: 9 advanced solars went up with the bank full)
    local eShort = e < 0.5 * es or (ei < CFG.E_PER_M * mi and e < 0.8 * es)
    if B == H.aca then
        if #H.plants < 2 and m > CFG.SECOND_AAP_M then return D.aap, 420, 1100 end   -- (energy was "short" all game, so no 2nd plant came)
        if eShort and m > CFG.FUSION_M then return D.fus, 450, 1100 end
        if #H.plants < CFG.MAX_PLANTS and m > CFG.SECOND_AAP_M then return D.aap, 420, 1100 end
        return nil
    end
    if eShort then return D.advsol, 420, 900 end
    if CountAlive(H.nanos) < CFG.NANOS_MAX then return D.nano, 150, 330 end
    if m > 3000 then return D.advsol, 420, 900 end
    return nil
end

local function ScaleOne(f, B)
    H.sc = H.sc or {}
    local st = H.sc[B]
    if not st then st = {}; H.sc[B] = st end
    if st.frame and Valid(st.frame) and (select(5, Spring.GetUnitHealth(st.frame)) or 1) < 1 then return st.frame end
    local bq = First(B)
    if st.site and not st.frame and f - (st.f or 0) > 45 and not (bq and bq.id < 0) then
        H.badSite[st.site] = true                                    -- refused / never started: skip that spot from now on
        st.site = nil
    end
    if bq and bq.id < 0 and f - (st.f or 0) < 60 * 30 then return end
    st.frame = nil
    local m = Res("metal")
    local e, es = Res("energy")
    if m < CFG.SCALE_M then return end
    local def, r0, r1 = ScaleChoice(B, m, e, es)
    if not def then return end
    local x, z = ScaleSite(def, r0, r1)
    if x then
        Build(B, def, x, z)
        st.f, st.site = f, math.floor(x) .. ":" .. math.floor(z)
        HEcho(string.format("scale: %s by %s at %.0f,%.0f, %s (metal %.0f, energy %.0f/%.0f)", UnitDefs[def].name, UnitDefs[Spring.GetUnitDefID(B)].name,
            x, z, Clock(f), m, e, es))
    end
end

local function Scale(f)
    if not CFG.SCALE or phase ~= "hunt" then return end
    local f2 = Valid(H.aca) and ScaleOne(f, H.aca) or nil
    local f1 = Valid(ca) and ScaleOne(f, ca) or nil
    -- every ring commander not repairing a Liche or building the bot lab helps ONE frame: the T2 con's (a plant / fusion) first (2026-12-11:
    -- the air cons alone, 50 / 120 BP, managed 1 fusion in 6 minutes; then both cons' frames pulled the commanders to and fro and a T2
    -- plant took 3 minutes and more); they go back to the plant when it is up
    local help = (f2 and Valid(f2)) and f2 or ((f1 and Valid(f1)) and f1 or nil)
    if help then
        for _, c in ipairs(coms) do
            if Valid(c) and not remote[c] and not (role[c] and (role[c].kind == "repair" or role[c].kind == "botlab")) then
                role[c] = { kind = "guard", f = f }
                Order(c, "frame" .. help, f, CMD_REPAIR, { help }, true)
            end
        end
    end
end

-- BOT_LAB: one T1 bot lab near the plant after the queue; it keeps BOT_CONS cons (they take mexes: FollowMex) and BOT_REZ rez bots (they repair
-- the Liches at home: RepairLiche; else they wait at the plant)
local function BotLab(f)
    if not CFG.BOT_LAB or phase ~= "hunt" then return end
    if not H.botLab then
        if H.botLabBuilder and Valid(H.botLabBuilder) then
            local q = First(H.botLabBuilder)
            if q and q.id == -D.lab then return end
        end
        local best
        for _, c in ipairs(coms) do if Valid(c) and not remote[c] then best = c; break end end
        local x, z = ScaleSite(D.lab, 420, 1000)
        if best and x then
            Build(best, D.lab, x, z)
            role[best] = { kind = "botlab", f = f }
            H.botLabBuilder = best
            HEcho(string.format("bot lab ordered at %.0f,%.0f, %s", x, z, Clock(f)))
        end
        return
    end
    if not Valid(H.botLab) then H.botLab = nil; return end
    local q = Spring.GetFactoryCommands(H.botLab, 2) or {}
    if #q == 0 and not Spring.GetUnitIsBuilding(H.botLab) then
        local d = (CountAlive(H.rez) < CFG.BOT_REZ) and D.rez or ((CountAlive(H.cons) < CFG.BOT_CONS) and D.ck or nil)
        if d then Spring.GiveOrderToUnit(H.botLab, -d, {}, {}) end
    end
    for _, z in ipairs(H.rez) do
        if Valid(z) and not (role[z] and role[z].kind == "repair") then Order(z, "rezhome", f, CMD.GUARD, { aap }, true) end
    end
end

local function HuntTick(f)
    if H.checkHp and f >= H.checkHp then
        H.checkHp = nil
        local hs = {}
        for _, l in ipairs(H.liche) do if Valid(l) then hs[#hs + 1] = string.format("%d:%.0f%%", l, HpFrac(l) * 100) end end
        HEcho("2 s after the kill: liche health " .. table.concat(hs, " "))
    end
    HuntSupply(f)
    CheckShots(f)
    HuntScan(f)
    HuntGunships(f)
    if f % 60 == 0 then Scale(f); BotLab(f) end
    HuntLiches(f)
    HuntScout(f)
    HuntFighters(f)
end

local function HuntRow(f)
    local fresh, known = 0, 0
    for _, rec in pairs(H.coms) do known = known + 1; if Fresh(rec, f) then fresh = fresh + 1 end end
    local la, ha = 0, 0
    for _, l in ipairs(H.liche) do if Valid(l) then la = la + 1 end end
    for _, h in ipairs(H.hawk) do if Valid(h) then ha = ha + 1 end end
    local seenG = 0
    for _, g in ipairs(H.groups) do if g.seen > 0 then seenG = seenG + 1 end end
    local hs = {}
    for _, l in ipairs(H.liche) do if Valid(l) then hs[#hs + 1] = string.format("%.0f%%", HpFrac(l) * 100) end end
    local nl, na, nb = 0, 0, 0
    for _, lr in pairs(H.labs) do nl = nl + 1; if lr.air then na = na + 1 end end
    for _ in pairs(H.bp) do nb = nb + 1 end
    local m = Res("metal")
    HEcho(string.format("row t=%s kills=%d left=%d labkills=%d known=%d fresh=%d liches=%d (%s) hawks=%d guns=%d scout=%s labs=%d(air %d) bp=%d "
        .. "plants=%d nanos=%d metal=%.0f groups_seen=%d/%d", Clock(f), H.kills, H.nEnemy - H.kills, H.labKills, known, fresh, la,
        table.concat(hs, " "), ha, CountAlive(H.gun), Valid(peep) and "up" or "-", nl, na, nb, #H.plants, CountAlive(H.nanos), m, seenG, #H.groups))
end

HuntDestroyed = function(u)
    if not H.coms[u] then return end
    local rec = H.coms[u]
    H.coms[u] = nil
    H.dead[u] = true
    H.kills = H.kills + 1
    local f = Spring.GetGameFrame()
    -- its death explosion follows in ~1 s: every air unit of ours near it flies straight away from it
    local air = {}
    for _, l in ipairs(H.liche) do air[#air + 1] = l end
    for _, h in ipairs(H.hawk) do air[#air + 1] = h end
    if peep then air[#air + 1] = peep end
    local hs = {}
    for _, a in ipairs(air) do
        if Valid(a) then
            local ax, _, az = Spring.GetUnitPosition(a)
            local d = math.sqrt(D2(ax, az, rec.x, rec.z))
            if d < CFG.FLEE_R then
                local tx, tz = StraightOn(a, CFG.FLEE_TO, rec.x, rec.z)
                tx = math.max(64, math.min(Game.mapSizeX - 64, tx))
                tz = math.max(64, math.min(Game.mapSizeZ - 64, tz))
                Spring.GiveOrderToUnit(a, CMD.MOVE, { tx, Spring.GetGroundHeight(tx, tz) or 0, tz }, {})
                H.flee[a] = f + CFG.FLEE_S * 30
                H.key[a] = "flee"
            end
            if Spring.GetUnitDefID(a) == D.liche then hs[#hs + 1] = string.format("%d:%.0f%%@%.0f", a, HpFrac(a) * 100, d) end
        end
    end
    HEcho(string.format("KILL %d: commander %d at %s; %d left; liche health%%@distance %s", H.kills, u, Clock(f), H.nEnemy - H.kills,
        table.concat(hs, " ")))
    H.checkHp = f + 60                                          -- and again 2 s later (the death explosion)
    Milestone("kill" .. H.kills, f)
    for l, t in pairs(H.tgt) do if t == u then H.tgt[l] = nil end end
end

local StartReclaimAp
local function Row(f)
    local m, ms, mp, mi = Res("metal")
    local e, es, ep, ei = Res("energy")
    local prog = 0
    if phase == "aap" and Valid(aap) then prog = select(5, Spring.GetUnitHealth(aap)) or 0 end
    if phase == "liche" and Valid(aap) then
        local bu = Spring.GetUnitIsBuilding(aap)
        if bu then prog = select(5, Spring.GetUnitHealth(bu)) or 0 end
    end
    local nf = 0
    for _ in pairs(frames) do nf = nf + 1 end
    Echo(string.format("row t=%s since=%s phase=%s m=%.0f/%.0f +%.1f -%.1f e=%.0f/%.0f +%.0f -%.0f solars=%d frames=%d reclaimed=%d "
        .. "chain=%d solar=%d recl=%d liches=%d prog=%.2f mex=%d", Clock(f), Clock(f - startF), phase, m, ms, mi, mp, e, es, ei, ep,
        solarsAlive, nf, solarsReclaimed, Count("chain"), Count("solar"), Count("reclaim") + Count("reclaim_ap"), liches, prog, mexesUp))
end

function widget:GameFrame(f)
    if CFG.HUNT and H.started and f % 3 == 0 and f % 15 ~= 0 then HuntLiches(f) end   -- (fire -> away at once)
    if CFG.HUNT and phase ~= "start" and f % 15 == 0 then
        if not H.started then H.started = true; HuntInit() end
        HuntTick(f)
        if f % 150 == 0 then HuntRow(f) end
    end
    if phase == "hunt" then
        if CFG.FOLLOW_MEX and f % 30 == 0 then FollowMex(f) end
        if f % 900 == 0 then Row(f) end
        return
    end
    if phase == "done" then
        if f % 900 == 0 then Row(f) end
        return
    end
    if phase == "start" then
        if f < 2 then return end
        if not Init(f) then return end
        -- 0. remote commanders queue their own mexes (nearest first); the ring's mexes go to the ring commander nearest each spot
        for _, u in ipairs(coms) do
            if remote[u] then
                local ux, _, uz = Spring.GetUnitPosition(u)
                local left, first = {}, true
                for _, ms in ipairs(remote[u].spots) do left[#left + 1] = ms end
                local px, pz = ux, uz
                while #left > 0 do
                    local bi, bd
                    for i, ms in ipairs(left) do
                        local d = D2(px, pz, ms.x, ms.z)
                        if not bd or d < bd then bi, bd = i, d end
                    end
                    local ms = table.remove(left, bi)
                    Build(u, D.mex, ms.x, ms.z, first and {} or { "shift" })
                    first, px, pz = false, ms.x, ms.z
                end
                for _, lt in ipairs(remote[u].llts or {}) do
                    Build(u, D.llt, lt.x, lt.z, first and {} or { "shift" })
                    first = false
                end
                SetPrio(u, 1)
                role[u] = { kind = "mex", spots = remote[u].spots, done = 0, f = f, llt = (#(remote[u].llts or {}) > 0) }
            end
        end
        -- at least 2 ring commanders (1 in a ring of 2) stay for the T1 plant: past that, a spot is queued on the nearest mex builder
        local maxMexers, nMexers = nRing - math.min(2, nRing - 1), 0
        for _, ms in ipairs(mexSpots) do
          if not ms.owner then
            local best, bd
            for _, u in ipairs(coms) do
                local r = role[u]
                local mine = r and r.kind == "mex" and not remote[u]
                if (not r and nMexers < maxMexers) or mine then
                    local x, _, z = Spring.GetUnitPosition(u)
                    local d = D2(x, z, ms.x, ms.z)
                    if not bd or d < bd then best, bd = u, d end
                end
            end
            if best and role[best] then
                Build(best, D.mex, ms.x, ms.z, { "shift" })
                local sp = role[best].spots
                sp[#sp + 1] = ms
            elseif best then
                Build(best, D.mex, ms.x, ms.z)
                SetPrio(best, 1)
                role[best] = { kind = "mex", spots = { ms }, done = 0, f = f }
                nMexers = nMexers + 1
            end
          end
        end
        -- 1. the T1 air plant: one commander builds, the rest guard it (assist)
        local lead
        for _, u in ipairs(coms) do
            if not role[u] then
                if not lead then
                    lead = u
                    Build(u, D.ap, C.x, C.z)
                    role[u] = { kind = "ap" }
                else
                    Spring.GiveOrderToUnit(u, CMD_GUARD, { lead }, {})
                    role[u] = { kind = "assist" }
                end
                SetPrio(u, 1)
            end
        end
        phase = "ap"
        Row(f)
        return
    end
    for u, rf in pairs(prioRetry) do
        if f >= rf then prioRetry[u] = nil; prio[u] = nil; SetPrio(u, 1) end
    end
    if f % CFG.TICK ~= 0 then return end
    if phase == "aap" or phase == "liche" then Assign(f) end
    if phase == "aap_wait" and not Valid(ap) and Valid(ca) then
        Build(ca, D.aap, C.x, C.z)
        SetPrio(ca, 1)
        phase = "aap_place"
        Milestone("armap_reclaimed", f)
    end
    if phase == "aap_wait" or phase == "aap_place" then Assign(f) end
    if f % CFG.ROW_EVERY == 0 then Row(f) end
end

function widget:UnitCreated(u, def, t, builder)
    if t ~= team then return end
    if def == D.ap then ap = u; Milestone("armap_started", Spring.GetGameFrame())
    elseif def == D.aap and not aap then
        aap = u
        phase = "aap"
        prio[u] = nil
        Milestone("armaap_started", Spring.GetGameFrame())
    elseif builder and (builder == ca or builder == H.aca) and phase == "hunt" and (def == D.advsol or def == D.nano or def == D.aap or def == D.fus) then
        H.sc = H.sc or {}
        H.sc[builder] = H.sc[builder] or {}
        H.sc[builder].frame, H.sc[builder].site = u, nil
        HEcho(string.format("scale frame %s %d started, %s", UnitDefs[def].name, u, Clock(Spring.GetGameFrame())))
    elseif def == D.solar then
        frames[u] = true
        solarsStarted = solarsStarted + 1
        local x, _, z = Spring.GetUnitPosition(u)
        local s = SiteAt(x, z)
        if s then s.used = "frame" end
        -- the builder's role now follows the frame (so a switch can hand it to another commander)
        if builder and role[builder] and role[builder].kind == "solar" then
            if role[builder].site and role[builder].site.taken == builder then role[builder].site.taken = nil end
            role[builder].site = nil
            role[builder].frame = u
        end
    end
end

-- eat the T1 air plant (its metal back, and its spot is the T2 plant's); the others start on solars
StartReclaimAp = function(f)
    local nr = 0
    for _, c in ipairs(coms) do
        if (role[c] and role[c].kind == "mex") or remote[c] then
            -- still on its mex / a remote commander
        elseif nr < CFG.AP_RECLAIMERS then
            nr = nr + 1
            Spring.GiveOrderToUnit(c, CMD_RECLAIM, { ap }, {})
            role[c] = { kind = "reclaim_ap" }
            SetPrio(c, 1)
        else
            role[c] = nil
        end
    end
    phase = "aap_wait"
end

function widget:UnitFinished(u, def, t)
    if t ~= team then return end
    local f = Spring.GetGameFrame()
    if def == D.ap then
        Milestone("armap_done", f)
        Spring.GiveOrderToUnit(u, -D.ca, {}, {})
        if CFG.SCOUT_T1 then Spring.GiveOrderToUnit(u, -D.peep, {}, {}) end
        SetPrio(u, 1)
        for _, c in ipairs(coms) do
            if not (role[c] and role[c].kind == "mex") and not remote[c] then
                Spring.GiveOrderToUnit(c, CMD_GUARD, { u }, {})
                role[c] = { kind = "assist" }
            end
        end
        phase = "ca"
    elseif def == D.peep and CFG.SCOUT_T1 and not peep then
        peep = u
        Milestone("scout_done", f)
        if ca then StartReclaimAp(f) end
    elseif def == D.ca and not ca then
        ca = u
        Milestone("armca_done", f)
        if not CFG.SCOUT_T1 or peep then StartReclaimAp(f) end
    elseif def == D.mex then
        mexesUp = mexesUp + 1
        Milestone("mex" .. mexesUp, f)
        local x, _, z = Spring.GetUnitPosition(u)
        for _, c in ipairs(coms) do
            local r = role[c]
            local mine = false
            for _, sp in ipairs(r and r.kind == "mex" and r.spots or {}) do
                if D2(x, z, sp.x, sp.z) < 64 * 64 then mine = true end
            end
            if mine then r.done = r.done + 1 end
            if mine and r.done >= #r.spots then
                if remote[c] then
                    if not r.llt then role[c] = nil end        -- (with LLTs queued, StillOn ends the job when the queue is empty)
                elseif (phase == "ap" or phase == "ca") and Valid(ap) then
                    Spring.GiveOrderToUnit(c, CMD_GUARD, { ap }, {})
                    role[c] = { kind = "assist" }
                else
                    role[c] = nil
                end
            end
        end
    elseif def == D.aap and u == aap then
        Milestone("armaap_done", f)
        for _, d in ipairs(queue) do Spring.GiveOrderToUnit(u, -d, {}, {}) end
        prio[u] = nil
        SetPrio(u, 1)
        prioRetry[u] = f + 30
        if Valid(ca) then Spring.GiveOrderToUnit(ca, CMD_GUARD, { u }, {}); SetPrio(ca, 1) end
        phase = "liche"
        for _, c in ipairs(coms) do if role[c] and role[c].kind == "chain" then EndRole(c) end end
    elseif CFG.HUNT and phase == "hunt" and (def == D.liche or def == D.awac or def == D.hawk or def == D.gun or def == D.aca) then
        if def == D.liche then liches = liches + 1; Milestone("liche" .. liches, f) end
        HuntUnit(u, def, f)
    elseif def == D.aap and aap and u ~= aap then
        H.plants[#H.plants + 1] = u                               -- a second T2 plant (SCALE)
        HEcho(string.format("T2 plant %d up (%d plants), %s", u, #H.plants, Clock(f)))
        Spring.GiveOrderToUnit(u, CmdPriority(), { 1 }, {})
        Milestone("armaap2_done", f)
    elseif def == D.lab and CFG.BOT_LAB and not H.botLab then
        H.botLab = u
        if H.botLabBuilder and role[H.botLabBuilder] then role[H.botLabBuilder] = nil end
        Milestone("botlab", f)
    elseif def == D.ck and CFG.BOT_LAB then
        H.cons[#H.cons + 1] = u
    elseif def == D.rez and CFG.BOT_LAB then
        H.rez[#H.rez + 1] = u
    elseif def == D.nano and CFG.SCALE then
        H.nanos[#H.nanos + 1] = u
        if Valid(aap) then Spring.GiveOrderToUnit(u, CMD_GUARD, { aap }, {}) end
    elseif def == D.advsol then
        Milestone("advsol", f)
    elseif def == D.fus then
        Milestone("fusion", f)
    elseif queueDef[def] and phase == "liche" then
        queueDone = queueDone + 1
        if def == D.liche then liches = liches + 1; Milestone("liche" .. liches, f)
        else Milestone(UnitDefs[def].name .. queueDone, f) end
        if HuntUnit then HuntUnit(u, def, f) end
        if queueDone >= #queue then
            Echo(string.format("DONE queue of %d (%d liches) frame %d game %s since-start %s solars built %d reclaimed %d", #queue, liches, f,
                Clock(f), Clock(f - startF), solarsStarted, solarsReclaimed))
            if CFG.HUNT or CFG.FOLLOW_MEX then
                phase = "hunt"
                for _, c in ipairs(coms) do EndRole(c) end
                if CFG.HOME_AA > 0 and HomeAA then HomeAA(f) end
            else
                phase = "done"
                for _, c in ipairs(coms) do if Valid(c) then Spring.GiveOrderToUnit(c, CMD_STOP, {}, {}) end end
            end
            Row(f)
        end
    elseif def == D.solar then
        frames[u] = nil
        solarUnits[u] = true
        solarsAlive = solarsAlive + 1
        local x, _, z = Spring.GetUnitPosition(u)
        local s = SiteAt(x, z)
        if s then s.used = true end
        if solarsAlive == CFG.N_SOLARS then Milestone("solars_all", f) end
    end
end

function widget:UnitDestroyed(u, def, t)
    if t ~= team and CFG.HUNT and H.started and H.labs[u] then
        local lr = H.labs[u]
        H.labs[u] = nil
        H.dead[u] = true
        H.labKills = H.labKills + 1
        HEcho(string.format("LAB KILL %d: %s %s %d at %s", H.labKills, lr.air and "AIR lab" or "lab", lr.name or "?", u, Clock(Spring.GetGameFrame())))
        for l, tg in pairs(H.tgt) do if tg == u then H.tgt[l] = nil end end
    end
    if t ~= team and CFG.HUNT and H.started then H.bp[u] = nil; H.air[u] = nil; H.bld[u] = nil; H.aa[u] = nil; H.ptCache = nil end
    if t == team and CFG.HUNT and (def == D.liche or def == D.hawk or def == D.peep or def == D.awac or def == D.gun) then
        local x, _, z = Spring.GetUnitPosition(u)
        HEcho(string.format("LOST %s %d at %s (%s)", UnitDefs[def].name, u, Clock(Spring.GetGameFrame()),
            x and string.format("%.0f,%.0f", x, z) or "?"))
    end
    if t ~= team then
        if CFG.HUNT and H.started then HuntDestroyed(u) end
        return
    end
    if def == D.solar then
        if solarUnits[u] then solarUnits[u] = nil; solarsAlive = solarsAlive - 1 end
        if reclaimTarget[u] then
            reclaimTarget[u] = nil
            solarsReclaimed = solarsReclaimed + 1
            for _, c in ipairs(coms) do if role[c] and role[c].kind == "reclaim" and role[c].target == u then role[c] = nil end end
        end
        if frames[u] then frames[u] = nil; solarsStarted = solarsStarted - 1 end
    elseif u == ap then
        ap = nil
        for _, c in ipairs(coms) do if role[c] and role[c].kind == "reclaim_ap" then role[c] = nil end end
    end
end
