-- bar_framework/early_pair.lua  (unit_runtime EARLY_PAIR; nil = off)
-- The early Grunt raiders.  2026-12-14, user:
--   "Raid if they are caught lacking.  I just tried to stay out of range of any nanos and enemy units and just killed what I could."
--   "Skip the scouting part ... just go straight to raiding.  Try to keep the grunts away from mexes and wind: when they die they deal damage
--    and hurt the grunts.  Also try and have the grunts get flanking damage, attack from different angles to get more dps ... Don't use attack
--    command, use set target and move around ... ground units should never be using attack command."
--   "The extra grunts should not join the ones [already out]: they go to different spots around the base, or at least try to."
--
-- The first N units of type UNIT (CORE_v5: the starter lab's early Grunts, macro EARLY_SCOUTS: 2 at ~2:25, then 2 every 30 s to 4:00) are this
-- module's for the whole game (army_broker Reserve, role EARLY_PAIR, RAID priority).  They form SQUADS of SQUAD_N in the order they are built
-- (the first two are squad 1, the next two squad 2 ...).  Each squad, every EVERY frames:
--   1 EVADE   armed enemies in sight worth more than the squad (start FIGHT_RATIO, keep KEEP_RATIO, hp-weighted): every unit MOVEs out.
--   2 FIGHT   weaker armed enemies in sight: SET_TARGET the nearest, every unit MOVEs to its own spot round it (flanking).
--   3 RAID    the best target with safe firing spots: cons x CON_W, mexes x MEX_W, other eco x ECO_W, value over distance, no fresh armed enemy
--             within GUARD_R, and x SPREAD_W when another squad's target is within SPREAD_R (squads take different parts of the base).
--             SET_TARGET it, every unit MOVEs to its own firing spot on a ring at FIRE_FRAC x range round it, spread over the safe part of the
--             ring (different angles: flanking bonus).
--   4 GO      nothing known to raid: MOVE to a safe spot by the enemy start, each squad on its own side of it.
-- Always: a unit standing in a danger zone or a death blast steps out of it.
--   Danger zones: known enemy armed units (weapon range + SAFE, + MOBILE_EXTRA mobile, + CMD_EXTRA the commander) and enemy nano turrets (build
--   range + NANO_MARGIN).  Weak mobile units (scouts, or worth under FIGHT_RATIO x a squad) make no zone: squads fight them.
--   Death blasts: every enemy building's deathExplosion radius + BLAST_MARGIN (a dying mex / wind hurts what stands next to it).
-- Orders: MOVE through army_broker; SET_TARGET (BAR's unit_target_on_the_move) sent directly on a change.  Never ATTACK.
-- O(squads x (enemy records + ring points)) per tick.  [EP] rows when a squad's mode or target changes (log channel EP).
local LOG_EP = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("EP")
local BC = VFS.Include("LuaUI/Widgets/bar_framework/bot_config.lua")
local M = {}

M.CFG = {
    UNIT         = "corak",
    FRONT        = false,    -- true: the group is the main front for the Banishers (skirmish.lua) when there is no contest front
    N            = 8,        -- units the module takes in all
    SQUAD_N      = 2,        -- units per squad (in the order they are built) ...
    SQUADS       = false,    -- ... or squad sizes in order, e.g. { 2, 6 } (user 2026-12-14: "1 group of two and the rest join as a group of 6 so
                             -- they can actually fight things"); past the list, SQUAD_N
    EVERY        = 15,       -- frames between decisions (2 Hz)
    SAFE         = 120,      -- elmos kept outside an enemy weapon's range
    MOBILE_EXTRA = 150,      -- ... more for mobile units (they close in)
    CMD_EXTRA    = 250,      -- ... more for the commander (D-gun, it walks at you)
    NANO_MARGIN  = 100,      -- elmos kept outside an enemy nano turret's build range
    BLAST_MARGIN = 40,       -- elmos kept outside an enemy building's death blast (mex / wind / solar: radius 90)
    SIGHT_R      = 800,      -- armed enemies in sight within this of a squad are weighed for EVADE / FIGHT
    FIGHT_RATIO  = 0.6,      -- start a fight only while what is in sight (hp-weighted) <= this x the squad (hp-weighted) ...
    KEEP_RATIO   = 1.1,      -- ... keep fighting until it is worth more than this x ours (no fight / evade flipping)
    GUARD_R      = 700,      -- a raid target with a fresh armed enemy (not a scout) this close is not "caught lacking"
    SPREAD_R     = 500,      -- a squad picks a target at least this far from every other squad's target while there is one (squads take
                             -- different parts of the base; game 2026-12-14: with a x0.15 score penalty inside 1200 three squads took the
                             -- same con -- an early base is smaller than 1200, so the penalty hit every target alike)
    FRESH        = 450,      -- frames a mobile record's position counts as known
    FIRE_FRAC    = 0.88,     -- firing spots stand this x our weapon range from the target
    RING_N       = 24,       -- candidate spots on the ring
    CON_W = 3.0, MEX_W = 2.0, ECO_W = 1.2, OTHER_W = 0.6,
    STICKY       = 1.3,      -- a squad keeps its target unless another scores this x better
    -- ROAM (2026-12-21, user: "Make sure the grunts raid diffrent areas.  They do a good job raiding when there is no respons but you want them to
    -- try and raid diffrent to see more area and make enemy units that respond to them chase further"; far games 2026-12-21: a squad raided the
    -- same mex 9 times, evade -> back -> evade, and no enemy lab was known until 9:00):
    --   VISITS     a squad remembers the areas it raided (VISIT_R); once it has been in one DWELL_S, targets within VISIT_R of it score x VISIT_W
    --              for MEMORY_S after it was last there -- it moves on to another part of the base.
    --   RESPONSES  where an enemy that made a squad evade stood: targets within RESP_R score x RESP_W for MEMORY_S, for every squad -- the next
    --              raid is away from the responders, so they chase further.
    --   GO         nothing known to raid: the safe spot round their base (rings at 500..2500) farthest from every squad's areas and the
    --              responses, kept until reached (then that area counts as visited) -- new ground is seen.
    --   false = off (identical behaviour).
    ROAM         = false,
    -- SEARCH (2026-12-21, user: "how do the grunts and scouts find the enemy base ... I want to test vs real people soon so it will be ~random"):
    --   while the foe point is only a guess (map_model FoeSource start_box / mirror, never a sighting), GO searches the enemy start box: the box is
    --   cut along its long side into one slice per squad (squad 1 the slice nearest our spawn), each slice a grid of CELL; a squad walks to the
    --   nearest cell of its slice none of our units has been within CELL/2 of; all seen -> start over.  Raids still come first (a building seen
    --   is a sighting: scout_lanes sets the foe and SEARCH stops).  { CELL = 900 }; false = off.
    SEARCH       = false,
    -- PLAN (2026-12-22, user: "the first 6 can find the enemy base as fast as possible then the gators can go towards it and then the extra scouts can
    -- catch up since they are faster"): squads by unit type, e.g. { { corfav = 6 }, { corgator = 4, corfav = 10, LEAD = "corgator" } }; replaces
    -- UNIT / N / SQUADS.  A squad with a LEAD decides from where its LEAD units are; the others run to them (nobody waits) and far from the target keep
    -- ESCORT_AHEAD in front of them instead of running in alone.
    -- FIND = true in a squad: until their base is sighted its units neither fight nor run: each heads for it on its own and runs round whatever armed
    -- unit it meets (game 202756: 5 of the first 6 Rascals turned on or fled from the first two Grunts and died one by one, the base unseen).
    PLAN         = false,
    ESCORT_AHEAD = 150,      -- (negative = behind them)
    -- MICRO (2026-12-22, user: "get the one gator to get in range of the enemies and then the scouts come in and give flanking damage ... grouped up and
    -- used well they can kill 1-3 Grunts or Incisors"; studies/2026-12-22_rascal_micro.md): with PLAN, how a squad fights and when.
    --   A unit is hit for 0.9x from the side it is already being shot from and up to 1.9x from the other side (Spring.GetUnitFlanking).
    --   how    the LEAD walks in and is shot at first; the Rascals stay behind it, and as it makes contact drive through to the target's weak side, all on
    --          one target, IN elmos from it.  No lead there: every Rascal straight in at once, nobody waits outside (they are picked off one by one).
    --   when   NEED = what an enemy is worth in Rascals (arena: 4 beat a Grunt, 8 two, 12 three, 8 an Incisor, 16 two); start at START x, keep at KEEP x.
    --   EVERY  frames between fight orders;  LAG = frames an order takes (targets are led by it);  MERGE = finders within this of the lead squad join it.
    -- { EVERY = 6, LAG = 10, IN = 110, ARC = 100, ARC_ALONE = 200, START = 1, KEEP = 0.7, MERGE = 1200, NEED = {...}, NEED_VALUE = 20 }; false = off
    MICRO        = false,
    -- DODGE (2026-12-22, user: "have them check the enemy range and moveing out of the way faster"; games 211459 / 212023 / 212612: 3 of the 6 finders dead
    -- by 3:30 each time, after ~1 s in the range of a Grunt they ran straight past): every EVERY frames a fast unit (speed >= FAST) with an armed enemy
    -- near is steered by bar_framework/dodge.lua round every range on its way to wherever the rest of this module sends it.  Not while its squad is in a
    -- fight it chose (mode "fight").  M = elmos outside the range, LAG = frames an order takes (real games: 22-26).
    -- A squad of fast units only never EVADEs with it: it goes on to its target, round whatever is there (game 220646: go / evade every second, hovering
    -- next to a Gator).
    -- { EVERY = 6, M = 60, LAG = 24, HORIZON = 72, HYST = 60, FAST = 120 }; false = off
    DODGE        = false,
    ESCORT_FAR   = 700,
    -- TOUR (2026-12-22, user: "limit expand speed of the enemy and keep enemy units busy.  The best way to do that is to keep moving and see as many different parts
    -- of the enemy base as it can ... move to the exposed parts of the base as much as possible not linger"; question #89.  Game 223432: 155 of 167 samples in
    -- front of their base, 7 beside it, 5 behind; raid / evade on the same mex every few seconds): once their base is found
    --   fast units go in groups of N, not with the LEAD squad, every other group the other way round; the LEAD squad tours too
    --   the ring = the outermost enemy building in each of SECT directions + OUT, pushed out of danger zones; a group heads STEP degrees ahead of itself on it
    --   on the way: a target that can be shot from outside every danger zone, within REACH, not left behind (BACK degrees), at most DWELL_S on one, then on;
    --   the same one not again for AGAIN_S.  No way through for STUCK_S: round the other way.  A stronger group in sight: away from it and ALONG, never back.
    --   WATCH = { N = 10, ... } (scout_watch.lua, #333; nil = off): N of the scouts stand round their base, out of sight, and see what comes out
    -- { N = 3, SECT = 24, OUT = 150, STEP = 30, REACH = 800, BACK = 30, DWELL_S = 8, AGAIN_S = 45, STUCK_S = 7, MIN_R = 700 }; false = off
    TOUR         = false,
    -- PLAYS (2026-12-23, user: "after the first wave of rascles and gators the bot does almost nothing to pressure the enemy ... Every 2:30 they should be forced to respond with
    -- something ... Work on having a new attack every 2:30"; games n89-n96: raids held 60-100% of 5:00-15:00 by HOLD_COVER, 0% of the army forward at 10:00).  Needs TOUR.
    --   from FROM_S on, every EVERY_S: a new squad worth SHARE of the metal made since the last one (MIN_M..MAX_M), out of the raiders that
    --   already stand within HOME_R of our base (so nobody waits for anybody), the ones in EXCEPT roles left alone; it goes out over a flank (VIA elmos beside the
    --   straight line, the other side each time) and tours their base.  It leaves on time with GO of that worth, up to LATE_S late with less, and with under MIN_M as soon as MIN_M is there (never dropped: the next one is due EVERY_S after the later of the two).
    --   the labs are asked ASK_S before it is due.  The hold gate (HOLD_COVER) does not apply to it.  [PLAY] rows.
    -- { FROM_S = 300, EVERY_S = 150, ASK_S = 110, LATE_S = 30, GO = 0.4, SHARE = 0.1, MIN_M = 450, MAX_M = 5000, VIA = 3000, HOME_R = 2500, OWN_R = 5000, PICKS = { "corraid", "corgator" }, EXCEPT = { CONTEST = true } }
    PLAYS        = false,
    -- GUARD (2026-12-23, user, game e2 at 5:30: "we see 2 brutes and 1 gator moving to our base but we just let them run past ... if we see enemy units coming to attack our base we
    -- should try and fight them instead of raiding, just use a few scouts to keep some stuff"; #158: MICRO.PASS_HOME leaves everything on our half to one edge guard).
    --   an armed ground enemy (no scout, no commander) seen within HALF of the way from our base to theirs: the raiders nearest to it, up to OVER x what it is worth,
    --   go and meet it together; KEEP_OUT fast ones stay in their base.  Strong enough (START, kept to KEEP) or EDGE from our buildings: they fight.  Else they stay
    --   HOLD in front of it on our side, going back as it comes, so the others and the edge guards are with them when they fight.  Needs MICRO.
    -- { HALF = 0.6, OVER = 2, KEEP_OUT = 4, START = 0.9, KEEP = 0.6, EDGE = 500, HOLD = 520, JOIN_R = 900, UNTIL_S = 900 }
    -- STAY_S (2026-12-25, #269, a game against a person: 9 Platypuses ate the eco for 90 s, 3 units on them, 40 Brutes joining the front group): a raider within EDGE of our
    -- buildings stays there and kills them, it does not run through: whoever gets there within STAY_S is sent, however fast the raider is.  nil = off
    -- FLANK (#275, default nil = off): the raids that go round our main group each get their own pack, sent to their way in time and remembered out of sight
    -- (defence/flank_guard.lua; {} = its defaults); GuardStep answers what is left
    GUARD        = false,
    -- GROUP (user 2026-12-23): the PLAN squads' lead units (Gators) are one group with one target, gator_group.lua; needs MICRO + TOUR.  { ... its DEFAULTS }
    GROUP        = false,
    -- NANOS (user 2026-12-24, #203: exposed nanos were never a target): the group's and the FOLLOW squads' weight for an enemy nano; PER of worth (a Gator 7) for each one within 600 of it, MAX of them
    -- at most, and its reclaim circle no longer keeps them out (560 hp: 4 Gators, 1.5 s).  { W = 3, PER = 14, MAX = 6 }
    NANOS        = false,
    -- FOLLOW (user 2026-12-24, #201): a few of the group down a way a scout has shown to be open, follow_path.lua; needs GROUP.  { ... its DEFAULTS }
    FOLLOW       = false,
    -- KEEP_OFF (user 2026-12-23: "When fighting pounders never try and kill them with gators either use brutes range and speed advantage or only try and kill them when they are
    -- stunned by shuriken.  You almost never want to walk in range of a pounder unless you have a lot more army and are well spread out"; games plan2 / plan2n: their Pounders
    -- killed 30 Gators, no Pounder died to one).  Awake ones of UNITS: a circle of their range + PAD nobody of ours goes into (who is in it walks straight out: 85 against 40) and
    -- nothing in it is a target.  Stunned: off, the first target.  The Gator group from OVER x their worth on: off too, SPREAD elmos between its Gators round them.
    --   A Gator sees 330 and a Pounder shoots 315: PAD is the room to turn round in; one out of sight may have come GROW elmos nearer a second (GROW_MAX at most).
    --   SLIDE (user 2026-12-24: "If you see pounders try to go around them"; game br1n 5:31, wr2n 5:00: a Gator whose goal lay behind the circle drove in, was pushed straight out, drove in ... and
    --   stood on its edge facing the Pounder until that had it in range): round the circle toward the goal, everybody on the same side of one Pounder for SIDE_S; well in its range: straight out.
    -- { UNITS = { corlevlr = true }, PAD = 130, GROW = 40, GROW_MAX = 200, OVER = 6, SPREAD = 95 }
    COUNT        = false,    -- true: M.Units() lists what it holds, so the army value, the share and the rez bots see it (user 2026-12-24: "it also made rez bots but did not send them forward")
    KEEP_OFF     = false,
    -- JOIN_STRIKE (user 2026-12-24: "If the shuiken are going in to stun the ground units need to be going in to kill them ... The ground units can't be kiting back when the air ones are going in"):
    -- WG.StunStrike (defence/stun_wing.lua) names who is being stunned.  From ETA s before the Shurikens are there such an enemy counts W of itself, its KEEP_OFF circle is its range without the PAD; a group
    -- within R of the strike goes at those enemies (stunned first, a target per PER units) while it is worth K x what is awake, before anything else it does.
    -- IN (#276, user 2026-12-25: "it tries to keep its units right on the edge of range instead of moving them closer in"; fg2: 8 of 28 ground units near a stunned enemy had it in
    -- range): at a target that is stunned or about to be they drive in to IN x their range, not 0.85; the line too while most of theirs are down.  nil = off
    -- { R = 1000, ETA = 3, W = 0.4, K = 0.85, PER = 5, IN = 0.5 }
    JOIN_STRIKE  = false,
}
local C = M.CFG

local ARMY, EI, MM, UQ
local allyID
local CMD_MOVE = 10
local CMD_SET_TARGET, CMD_CANCEL_TARGET = 34923, 34924
do
    local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
    if gc then CMD_SET_TARGET, CMD_CANCEL_TARGET = gc.UNIT_SET_TARGET or CMD_SET_TARGET, gc.UNIT_CANCEL_TARGET or CMD_CANCEL_TARGET end
end
local squads = {}                   -- array of { id, units = { [uid] = true }, mode, target }
local PG, PF, OWAY                    -- GROUP, FOLLOW, open_way.lua
local offStrong = false
local LEADS = {}                     -- [defID] = true: the PLAN's LEAD types (Gators; with a Brute squad in the PLAN, Brutes: user 2026-12-24 "give them mostly the same logic as gators")
local function Outranges(defID) local K = M.CFG.KEEP_OFF; return K and K.EXEMPT and K.EXEMPT[(UnitDefs[defID or -1] or {}).name] or false end
local offZ, offAt = {}, -1e9          -- KEEP_OFF: { x, z, r, uid }
local function Stunned(uid) return Spring.GetUnitIsStunned and Spring.GetUnitPosition(uid) and Spring.GetUnitIsStunned(uid) or false end
local function Struck(eid)            -- JOIN_STRIKE: Shurikens are on it or nearly
    local J, l = M.CFG.JOIN_STRIKE, WG and WG.StunStrike
    if not (J and l) then return false end
    local frame = Spring.GetGameFrame()
    for _, p in ipairs(l) do if p.ids[eid] and p.eta <= J.ETA and frame - p.f <= 15 then return true end end
    return false
end
local function OffZones(frame)        -- where they are now, at most every 6 frames
    local K = M.CFG.KEEP_OFF
    if not K or frame - offAt < 6 then return offZ end
    offAt, offZ = frame, {}
    local need = 0
    for _, rec in ipairs(EI.ArmedRecords()) do
        local d = UnitDefs[rec.defID]
        if d and K.UNITS[d.name] and frame - rec.frame <= M.CFG.FRESH and not Stunned(rec.uid) then
            local x, _, z = Spring.GetUnitPosition(rec.uid)
            offZ[#offZ + 1] = { x = x or rec.x, z = z or rec.z, r = (rec.c.range or 315) + (Struck(rec.uid) and 15 or K.PAD) + (x and 0 or math.min(K.GROW_MAX, K.GROW * (frame - rec.frame) / 30)), uid = rec.uid, fixed = true, off = true }
            need = need + (d.metalCost or 0) / 17
        end
    end
    offStrong = PG and need > 0 and (PG.worth or 0) >= K.OVER * need or false        -- (the body only: a lone reinforcement still keeps out)
    return offZ
end
-- (x, z) for a unit at (ux, uz): straight out of a circle it is in, else the goal moved to the circle's edge
local sideOf = {}                    -- SLIDE: [Pounder] = { s = 1 | -1, f }
local function KeepOff(frame, ux, uz, x, z, uid)
    local zs = OffZones(frame)
    if offStrong and PG and PG.inBody[uid] or Outranges(Spring.GetUnitDefID(uid)) then return x, z, false end
    for _, zn in ipairs(zs) do
        local a, b = ux - zn.x, uz - zn.z
        local d = math.max(1, math.sqrt(a * a + b * b))
        if M.CFG.KEEP_OFF.SLIDE and d < zn.r + 60 and d > zn.r - 90 then
            local wx, wz = x - ux, z - uz
            local w2 = wx * wx + wz * wz
            local t = w2 > 1 and math.max(0, math.min(1, -(a * wx + b * wz) / w2)) or 0
            local px, pz = a + t * wx, b + t * wz                                        -- (the nearest the straight way comes to it)
            if t > 0 and px * px + pz * pz < zn.r * zn.r then
                local at = math.atan2(b, a)
                local da = (math.atan2(z - zn.z, x - zn.x) - at + math.pi) % (2 * math.pi) - math.pi
                local s = sideOf[zn.uid]
                if not s or frame - s.f > M.CFG.KEEP_OFF.SIDE_S * 30 then s = { s = da >= 0 and 1 or -1 }; sideOf[zn.uid] = s end
                s.f = frame
                local dir = math.abs(da) > 1.6 and s.s or (da >= 0 and 1 or -1)          -- (nearly past it: the short way)
                at = at + dir * 0.6
                return zn.x + math.cos(at) * (zn.r + 130), zn.z + math.sin(at) * (zn.r + 130), true
            end
        end
        if d < zn.r then return zn.x + a / d * (zn.r + 90), zn.z + b / d * (zn.r + 90), true end
        local p, q = x - zn.x, z - zn.z
        if p * p + q * q < zn.r * zn.r then
            local e = math.sqrt(p * p + q * q)
            if e < 1 then p, q, e = a, b, d end
            x, z = zn.x + p / e * (zn.r + 20), zn.z + q / e * (zn.r + 20)
        end
    end
    return x, z, false
end
local squadOf = {}                  -- [uid] = squad
local taken = 0
local setT = {}                     -- [uid] = the target its SET_TARGET is on
local unitDefID
local blastOf = {}                  -- [defID] = death blast radius
local S = { range = 215, unitValue = 55 }
local valueOf, rangeOf = {}, {}     -- PLAN: [defID] = value / range
local function DefValue(d) return (d.metalCost or 0) + (d.energyCost or 0) / 70 end

local function Log(frame, fmt, ...)
    if LOG_EP then Spring.Echo(string.format("[EP] %d:%02d " .. fmt, math.floor(frame / 1800), math.floor(frame / 30) % 60, ...)) end
end
local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.Init(o)
    ARMY, EI, MM, UQ, allyID = o.ARMY, o.EI, o.MM, o.UQ, o.allyID
    BC.Apply("early_pair", C, o.cfg, o.label)
    -- a partial ROAM table gets the rest from here (games 212612 / 220348: ROAM = {} crashed every step from 3:15 on)
    if C.ROAM then
        local R = { VISIT_R = 700, DWELL_S = 30, VISIT_W = 0.1, RESP_R = 1200, RESP_W = 0.1, MEMORY_S = 90 }
        for k, v in pairs(type(C.ROAM) == "table" and C.ROAM or {}) do R[k] = v end
        C.ROAM = R
    end
    local ud = UnitDefNames and UnitDefNames[C.UNIT]
    if ud then
        unitDefID = ud.id
        S.range = (UQ and UQ.max_weapon_range and UQ.max_weapon_range(ud.id)) or 215
        S.unitValue = (ud.metalCost or 0) + (ud.energyCost or 0) / 70
    end
    if C.TOUR then
        local R = { N = 3, SECT = 24, OUT = 150, STEP = 30, REACH = 800, BACK = 30, DWELL_S = 8, AGAIN_S = 45, STUCK_S = 7, MIN_R = 700 }
        for k, v in pairs(type(C.TOUR) == "table" and C.TOUR or {}) do R[k] = v end
        C.TOUR = R
    end
    if C.KEEP_OFF then
        local R = { UNITS = { corlevlr = true }, PAD = 130, GROW = 40, GROW_MAX = 200, OVER = 6, SPREAD = 95, SLIDE = false, SIDE_S = 6, EXEMPT = false }      -- EXEMPT { corraid = true }: these outrange them (350 against 315): no circle for them, they shoot from the edge of their own range
        for k, v in pairs(type(C.KEEP_OFF) == "table" and C.KEEP_OFF or {}) do R[k] = v end
        C.KEEP_OFF = R
    end
    if C.GUARD then
        local R = { HALF = 0.6, OVER = 2, KEEP_OUT = 4, START = 0.9, KEEP = 0.6, EDGE = 500, HOLD = 520, JOIN_R = 900, UNTIL_S = 900 }
        for k, v in pairs(type(C.GUARD) == "table" and C.GUARD or {}) do R[k] = v end
        C.GUARD = R
    end
    if C.PLAYS then
        local R = { FROM_S = 300, EVERY_S = 150, ASK_S = 110, LATE_S = 30, GO = 0.4, SHARE = 0.1, MIN_M = 450, MAX_M = 5000, VIA = 3000, HOME_R = 2500, OWN_R = 5000, VIA_S = 90,
                    PICKS = { "corraid", "corgator" }, EXCEPT = { CONTEST = true } }
        for k, v in pairs(type(C.PLAYS) == "table" and C.PLAYS or {}) do R[k] = v end
        C.PLAYS = R
        for _, name in ipairs(R.PICKS) do
            local d = UnitDefNames[name]
            if d then
                valueOf[d.id] = DefValue(d)
                rangeOf[d.id] = (UQ and UQ.max_weapon_range and UQ.max_weapon_range(d.id)) or S.range
            end
        end
    end
    for i, p in ipairs(C.PLAN or {}) do
        local sq = { id = i, units = {}, n = 0, left = {}, find = p.FIND, lead = p.LEAD and UnitDefNames[p.LEAD] and UnitDefNames[p.LEAD].id }
        for name, n in pairs(p) do
            local d = name ~= "LEAD" and UnitDefNames[name]
            if d then
                sq.left[d.id] = n
                if p.LEAD == name then LEADS[d.id] = true end
                valueOf[d.id] = DefValue(d)
                rangeOf[d.id] = (UQ and UQ.max_weapon_range and UQ.max_weapon_range(d.id)) or S.range
            end
        end
        squads[i] = sq
    end
end

-- the radius a building's death explosion hurts (its deathExplosion weapon's area of effect)
local function BlastR(defID)
    local r = blastOf[defID]
    if r then return r end
    r = 0
    local d = UnitDefs[defID]
    local name = d and d.deathExplosion
    local wd = name and WeaponDefNames and WeaponDefNames[string.lower(name)]
    if wd then r = wd.damageAreaOfEffect or 0 end
    blastOf[defID] = r
    return r
end

function M.Take(uid, defID)
    if C.PLAN then
        for _, sq in ipairs(squads) do
            if (sq.left[defID] or 0) > 0 then
                sq.left[defID] = sq.left[defID] - 1
                sq.units[uid], sq.n, squadOf[uid], taken = true, sq.n + 1, sq, taken + 1
                if C.TOUR and (sq.lead and defID ~= sq.lead or C.TOUR.WATCH and C.PLAN[sq.id] and C.PLAN[sq.id].FIND and not sq.find) then M.Loose(uid, sq) end      -- (WATCH: made after their base was found)
                ARMY.Reserve(uid, "EARLY_PAIR")
                Log(Spring.GetGameFrame(), "unit %d (%s) joins squad %d (%d in it)", uid, UnitDefs[defID].name, sq.id, sq.n)
                return true
            end
        end
        return false
    end
    if not unitDefID or defID ~= unitDefID or taken >= C.N then return false end
    taken = taken + 1
    local sq = squads[#squads]
    local size = sq and ((C.SQUADS and C.SQUADS[sq.id]) or C.SQUAD_N)
    if not sq or sq.n >= size then
        sq = { id = #squads + 1, units = {}, n = 0 }
        squads[#squads + 1] = sq
    end
    sq.units[uid], sq.n = true, sq.n + 1
    squadOf[uid] = sq
    ARMY.Reserve(uid, "EARLY_PAIR")
    Log(Spring.GetGameFrame(), "unit %d joins squad %d (%d taken of %d)", uid, sq.id, taken, C.N)
    return true
end

-- a scout from a flood lab (line_transition/contain.lua FLOOD): a squad of its own, over its lab's way points, then the tour
function M.Flood(uid, way)
    if not C.TOUR then return false end
    local hx, hz = MM.Home()
    local f = Spring.GetGameFrame()
    local sq = { id = #squads + 1, units = { [uid] = true }, n = 1, left = {}, tour = true, flood = true, dir = #squads % 2 == 0 and 1 or -1, vias = {} }
    for i, p in ipairs(way) do
        local x, z = MM.Clamp(p.x, p.z, 200)
        sq.vias[i] = { x = x, z = z, f = f, nx = way.nx, nz = way.nz, hx = hx, hz = hz, strict = true }
    end
    sq.via = table.remove(sq.vias, 1)
    for i = #squads, 1, -1 do if squads[i].flood and not next(squads[i].units) then sq.id = squads[i].id; squads[i] = sq; break end end      -- (an empty one's place: the list stays short)
    if squads[sq.id] ~= sq then squads[#squads + 1] = sq end
    squadOf[uid] = sq
    valueOf[Spring.GetUnitDefID(uid)] = valueOf[Spring.GetUnitDefID(uid)] or S.unitValue
    ARMY.Reserve(uid, "EARLY_PAIR")
    return true
end

-- TOUR: a fast unit into the youngest group with room, else its own
function M.Loose(uid, from)
    local best
    for _, sq in ipairs(squads) do
        if sq.tour and sq ~= from and not sq.flood then
            local n = 0; for _ in pairs(sq.units) do n = n + 1 end
            if n < C.TOUR.N and n > 0 then best = sq end
        end
    end
    if not best then
        local k = 0
        for _, sq in ipairs(squads) do if sq.tour then k = k + 1 end end
        best = { id = #squads + 1, units = {}, n = 0, left = {}, tour = true, dir = k % 2 == 0 and 1 or -1 }
        squads[#squads + 1] = best
    end
    if from then from.units[uid] = nil end
    best.units[uid], best.n, squadOf[uid] = true, best.n + 1, best
end

function M.Lost(uid)
    local sq = squadOf[uid]
    if sq then
        sq.units[uid], squadOf[uid], setT[uid] = nil, nil, nil; M.Forget(uid)
        if ARMY.Unreserve then ARMY.Unreserve(uid) end
        Log(Spring.GetGameFrame(), "unit %d of squad %d lost", uid, sq.id)
        if PG and PG.Lost then PG.Lost(Spring.GetGameFrame(), uid) end
    end
end
-- where the squad with a LEAD is (nil: none): its lead units' middle
function M.Front()
    if not (MM and MM.Ready()) then return end
    if PG then local x, z = PG.Body(); return x, z end
    for _, sq in ipairs(squads) do
        if sq.lead and sq.fx and (sq.leadN or 0) > 0 and next(sq.units) then return sq.fx, sq.fz end
    end
end
function M.Owns(uid) return squadOf[uid] ~= nil end

-- danger zones { x, z, r } and death blasts { x, z, r }
local function Zones(frame, squadV)
    local zones, blasts = {}, {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        local weak = c.mobile and not c.commander and (c.scout or c.value < C.FIGHT_RATIO * squadV)
        if c.hitsGnd and not c.aaOnly and not weak and (not c.mobile or frame - rec.frame <= C.FRESH) then
            local r = (c.range or 0) + C.SAFE
            if c.mobile then r = r + C.MOBILE_EXTRA end
            if c.commander then r = math.max(r, 300 + C.SAFE) + C.CMD_EXTRA end
            zones[#zones + 1] = { x = rec.x, z = rec.z, r = r, fixed = not c.mobile or c.commander or nil }
        end
        if not c.mobile then
            local b = BlastR(rec.defID)
            if b > 0 then blasts[#blasts + 1] = { x = rec.x, z = rec.z, r = b + C.BLAST_MARGIN } end
        end
    end
    for _, zn in ipairs(OffZones(frame)) do zones[#zones + 1] = zn end
    local nanoN = {}                                               -- (nanos per 600 x 600 cell)
    if C.NANOS then
        for _, rec in ipairs(EI.EcoRecords()) do
            if not rec.c.mobile and rec.c.builder and not rec.c.factory then local k = math.floor(rec.x / 600) * 1000 + math.floor(rec.z / 600); nanoN[k] = (nanoN[k] or 0) + 1 end
        end
    end
    for _, rec in ipairs(EI.EcoRecords()) do
        local c = rec.c
        if not c.mobile then
            if c.builder and not c.factory then        -- a nano turret
                local kn
                if C.NANOS then
                    kn = 0
                    local ci, cj = math.floor(rec.x / 600), math.floor(rec.z / 600)
                    for a = -1, 1 do for b = -1, 1 do kn = kn + (nanoN[(ci + a) * 1000 + cj + b] or 0) end end
                end
                local d = UnitDefs[rec.defID]
                zones[#zones + 1] = { x = rec.x, z = rec.z, r = ((d and d.buildDistance) or 400) + C.NANO_MARGIN, fixed = true, nano = kn }
            end
            local b = BlastR(rec.defID)
            if b > 0 then blasts[#blasts + 1] = { x = rec.x, z = rec.z, r = b + C.BLAST_MARGIN } end
        end
    end
    return zones, blasts
end
-- NANOS: the zones that count for a group worth `ours` (few enough nanos are no danger to it)
local function SoftZone(zn, ours) return zn.nano and C.NANOS and zn.nano <= (C.NANOS.MAX or 6) and ours >= (C.NANOS.PER or 14) * zn.nano end
local function Soft(zones, ours)
    if not C.NANOS then return zones end
    -- (one list per answer and tick: only how many nanos are no danger to `ours` matters, 0 .. MAX)
    local k = 0
    for i = 1, C.NANOS.MAX or 6 do if ours >= (C.NANOS.PER or 14) * i then k = i end end
    local memo = zones.soft
    if not memo then memo = {}; zones.soft = memo end
    local out = memo[k]
    if out then return out end
    out = {}
    for _, zn in ipairs(zones) do if not SoftZone(zn, ours) then out[#out + 1] = zn end end
    memo[k] = out
    return out
end
local ZI                                                       -- (zone_index.lua: only the circles near a point are asked)
local function Depth(zones, x, z)
    local worst, wz = 0, nil
    ZI = ZI or VFS.Include("LuaUI/Widgets/bar_framework/zone_index.lua")
    local near = ZI.At(zones, x, z)
    for i = 1, #near do
        local zn = near[i]
        local d = zn.r - Dist(x, z, zn.x, zn.z)
        if d > worst then worst, wz = d, zn end
    end
    return worst, wz
end
local function Safe(zones, blasts, x, z) return Depth(zones, x, z) <= 0 and Depth(blasts, x, z) <= 0 end

local guards = { units = {} }        -- GUARD: who meets the enemy on our half now
local function Members(sq)
    local list, cx, cz = {}, 0, 0
    for uid in pairs(sq.units) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x and (guards.units[uid] and sq ~= guards or PG and PG.lent[uid]) then              -- (its squad goes on without it)
        elseif x then list[#list + 1] = { uid = uid, x = x, z = z, d = C.PLAN and Spring.GetUnitDefID(uid) or nil }; cx, cz = cx + x, cz + z else sq.units[uid] = nil end
    end
    if #list == 0 then return nil end
    if sq.lead then              -- PLAN LEAD: the squad is where its lead units are (the others are catching up)
        local n, lx, lz = 0, 0, 0
        local px, pz, pd                                        -- MICRO: the front lead unit and the ones with it (game 211459: one Gator there, one at
        if C.MICRO then                                         -- home -> the middle was 800 from both, "ours 0", and it ran from a Grunt)
            local fx, fz = MM.Foe()
            for _, u in ipairs(list) do
                if u.d == sq.lead then local d = fx and Dist(u.x, u.z, fx, fz) or 0; if not pd or d < pd then px, pz, pd = u.x, u.z, d end end
            end
        end
        for _, u in ipairs(list) do if u.d == sq.lead and (not px or Dist(u.x, u.z, px, pz) <= 600) then n, lx, lz = n + 1, lx + u.x, lz + u.z end end
        sq.leadN = n
        if n > 0 then return list, lx / n, lz / n end
    end
    return list, cx / #list, cz / #list
end

-- DETOUR (game 2026-12-14: 3 of 8 Grunts were reclaimed by enemy nanos -- the firing spots were safe, the straight walk to them was not):
-- the first danger zone the straight line from (ux, uz) to (x, z) crosses -> a point beside it, on the side the unit is on
local detourZones = {}
local function Detour(ux, uz, x, z, uid)
    local ours = PG and uid and (PG.inBody[uid] and PG.worth or squadOf[uid] and squadOf[uid].worth) or 0
    local dx, dz = x - ux, z - uz
    local len = math.sqrt(dx * dx + dz * dz)
    if len < 50 then return x, z end
    ZI = ZI or VFS.Include("LuaUI/Widgets/bar_framework/zone_index.lua")
    local steps = math.floor(len / 80)
    for i = 1, steps do
        local px, pz = ux + dx * i / steps, uz + dz * i / steps
        for _, zn in ipairs(ZI.At(detourZones, px, pz)) do
            if (px - zn.x) ^ 2 + (pz - zn.z) ^ 2 < zn.r * zn.r and (ux - zn.x) ^ 2 + (uz - zn.z) ^ 2 >= zn.r * zn.r and not SoftZone(zn, ours) then
                -- perpendicular to the path, through the zone centre, on the unit's side of the line
                local nx, nz = -dz / len, dx / len
                local side = ((ux - zn.x) * nx + (uz - zn.z) * nz) >= 0 and 1 or -1
                return zn.x + nx * side * (zn.r + 80), zn.z + nz * side * (zn.r + 80)
            end
        end
    end
    return x, z
end
local goalOf, dodged, wayOf = {}, {}, {}         -- DODGE: [uid] = where the module wants it / the last frame it was steered
local DG
local function Dodging(frame, uid, x, z)
    if not C.DODGE then return false end
    local g = goalOf[uid] or {}
    g.x, g.z, g.f = x, z, frame; goalOf[uid] = g
    return dodged[uid] ~= nil and frame - dodged[uid] <= (C.DODGE.EVERY or 6)
end
function M.Forget(uid) goalOf[uid], dodged[uid], wayOf[uid] = nil, nil, nil end
local function DodgeStep(frame)
    local D = C.DODGE
    local foesN                                                              -- (with their nanos: scouts on a post)
    DG = DG or VFS.Include("LuaUI/Widgets/bar_framework/dodge.lua")
    local foes
    for _, sq in ipairs(squads) do
        local tx, tz
        if sq.mode == "fight" and sq.target then local a, _, b = Spring.GetUnitPosition(sq.target); tx, tz = a, b end
        do
            for uid in pairs(sq.units) do
                local x, _, z = Spring.GetUnitPosition(uid)
                -- (only who is AT the fight stops dodging: game 221218, joiners still on their way ran straight through Grunts)
                if x and tx and Dist(x, z, tx, tz) <= 450 then x, dodged[uid] = nil, nil end
                local d = x and UnitDefs[Spring.GetUnitDefID(uid) or -1]
                local g = goalOf[uid]
                if d and g and (d.speed or 0) >= (D.FAST or 120) then
                    if not foes then                                     -- once a step, for every unit
                        foes = {}
                        for _, rec in ipairs(EI.ArmedRecords()) do
                            local c = rec.c
                            if c.hitsGnd and not c.aaOnly and not c.air and (not c.mobile or frame - rec.frame <= 150) then
                                local ex, _, ez = Spring.GetUnitPosition(rec.uid)
                                local vx, _, vz
                                if ex and c.mobile then vx, _, vz = Spring.GetUnitVelocity(rec.uid) end
                                foes[#foes + 1] = { x = ex or rec.x, z = ez or rec.z, vx = vx or 0, vz = vz or 0, r = c.commander and math.max(300, c.range or 0) or c.range or 200,
                                                    v = c.mobile and ((UnitDefs[rec.defID] or {}).speed or 60) or 0 }
                            end
                        end
                    end
                    local hx, _, hz = Spring.GetUnitDirection(uid)
                    local list = foes
                    if sq.mode == "post" then                            -- (pb1, pc1, pc2: 13 of the scouts that died before 9:00 were reclaimed, 50-330 inside the reach of nanos that had stood a minute)
                        if not foesN then
                            foesN = {}
                            for i, e in ipairs(foes) do foesN[i] = e end
                            for _, rec in ipairs(EI.EcoRecords()) do
                                local c = rec.c
                                if c.builder and not c.mobile and not c.factory then
                                    foesN[#foesN + 1] = { x = rec.x, z = rec.z, vx = 0, vz = 0, r = (UnitDefs[rec.defID] or {}).buildDistance or 400, v = 0 }
                                end
                            end
                        end
                        list = foesN
                    end
                    local sx, sz, way = DG.Steer({ prev = wayOf[uid], x = x, z = z, hx = hx or 1, hz = hz or 0, v = d.speed }, g.x, g.z, list, D)
                    wayOf[uid] = way
                    if sx then
                        dodged[uid] = frame
                        sx, sz = MM.Clamp(sx, sz, 80)
                        ARMY.Claim(ARMY.PRIO.RAID, uid, { role = "EARLY_PAIR", cmd = CMD_MOVE, x = sx, z = sz, urgent = true, route = false, eps = 50,
                                                         interval = D.EVERY or 6 }, frame)
                    elseif dodged[uid] then                                 -- clear again: on to the goal
                        dodged[uid] = nil
                        ARMY.Claim(ARMY.PRIO.RAID, uid, { role = "EARLY_PAIR", cmd = CMD_MOVE, x = g.x, z = g.z, urgent = true, route = false, eps = 50, interval = 6 }, frame)
                    end
                end
            end
        end
    end
end

local function Move(frame, uid, x, z, straight)            -- straight: no way round towers / nanos (the unit is there for one of them)
    local ux, _, uz = Spring.GetUnitPosition(uid)
    local out
    if ux then x, z, out = KeepOff(frame, ux, uz, x, z, uid) end
    if Dodging(frame, uid, x, z) then return end
    if ux and not out and not straight and not (PG and PG.dive and PG.inBody[uid]) then x, z = Detour(ux, uz, x, z, uid) end      -- (DIVE: straight in)
    x, z = MM.Clamp(x, z, 80)
    -- (the broker drops a goal within 250 of the last one: inside a base that was the next building over, and the raiders stayed where they were)
    local eps = C.MICRO and C.MICRO.EPS and ux and math.max(60, math.min(250, 0.15 * Dist(ux, uz, x, z))) or nil
    ARMY.Claim(ARMY.PRIO.RAID, uid, { role = "EARLY_PAIR", cmd = CMD_MOVE, x = x, z = z, urgent = true, route = false, eps = eps }, frame)
end
local function SetTarget(uid, tid)
    if setT[uid] == tid then return end
    if tid then Spring.GiveOrderToUnit(uid, CMD_SET_TARGET, { tid }, {})
    else Spring.GiveOrderToUnit(uid, CMD_CANCEL_TARGET, {}, {}) end
    setT[uid] = tid
end

-- MICRO ------------------------------------------------------------------------------------------------------------------------------------------------
local MICRO_NEED = { corfav = 1, armfav = 1, legscout = 1, corak = 4, armpw = 4, leggob = 4, corgator = 7, armflash = 7, leghades = 7, corllt = 15, armllt = 15 }
local needOf = {}
local function Need(defID)                                   -- what a unit is worth in a fight, in Rascals
    local n = needOf[defID]
    if n then return n end
    local d = UnitDefs[defID] or {}
    n = (C.MICRO.NEED and C.MICRO.NEED[d.name]) or MICRO_NEED[d.name]
        or ((d.customParams or {}).iscommander and 1000) or DefValue(d) / (C.MICRO.NEED_VALUE or 20)
    needOf[defID] = n
    return n
end
-- a stunned enemy does not shoot: this share of its worth counts (defence/stun_wing.lua STRIKE)
local function Awake(eid) return Spring.GetUnitIsStunned and Spring.GetUnitIsStunned(eid) and 0.15 or Struck(eid) and M.CFG.JOIN_STRIKE.W or 1 end
local function HpFrac(uid) local h, m = Spring.GetUnitHealth(uid); return (h and m and m > 0) and math.max(0.25, h / m) or 1 end
local function Wrap(a) while a > math.pi do a = a - 2 * math.pi end while a < -math.pi do a = a + 2 * math.pi end return a end
local function Around(x, z, cx, cz, R, ga)                   -- a step round (cx, cz) at radius R toward angle ga, never through the middle
    local a = math.atan2(z - cz, x - cx)
    local d = Wrap(ga - a)
    if math.abs(d) > 0.6 then
        a = a + (d > 0 and 0.6 or -0.6)
        return cx + math.cos(a) * R * 1.08, cz + math.sin(a) * R * 1.08
    end
    return cx + math.cos(ga) * R, cz + math.sin(ga) * R
end
-- weigh the fight round (cx, cz): need (theirs), ours, the armed enemies in sight; `zones`: an enemy covered by a tower or a nano is not a target
local function Weigh(sq, list, cx, cz, zones)
    local foes, need, ours = {}, 0, 0
    for _, eid in ipairs(Spring.GetUnitsInCylinder(cx, cz, C.SIGHT_R, Spring.ENEMY_UNITS or -4) or {}) do
        if Spring.GetUnitAllyTeam(eid) ~= allyID then
            local defID = Spring.GetUnitDefID(eid)
            local c = defID and EI.Class and EI.Class(defID)
            -- (the commander is not weighed: its danger zone keeps them off; game 211459: raid / evade every second with it 700 away)
            if c and c.armed and c.hitsGnd and not c.aaOnly and not c.commander and not (C.DODGE and c.scout) and not (UnitDefs[defID] or {}).canFly then   -- (DODGE: nobody stops for a scout)
                local x, _, z = Spring.GetUnitPosition(eid)
                -- PASS_HOME (user 2026-12-22, a Grunt on our side had 4 Gators and 7 Rascals on it): on our half it is the edge guards' job, the pack goes on
                if x and C.MICRO.PASS_HOME and not sq.allHalf then
                    local hx, hz = MM.Home()
                    local fx, fz = MM.Foe()
                    if hx and fx and Dist(x, z, hx, hz) < Dist(x, z, fx, fz) then x = nil end
                end
                if x then
                    local e = { uid = eid, x = x, z = z, d = Dist(cx, cz, x, z), def = defID, mobile = c.mobile, r = c.range or 200 }
                    for _, zn in ipairs(zones and ZI and ZI.At(zones, x, z) or zones or {}) do if zn.fixed and Dist(x, z, zn.x, zn.z) < zn.r then e.covered = not (zn.off and (offStrong and sq.body or sq.outrange)); if e.covered then break end end end
                    need = need + Need(defID) * HpFrac(eid) * Awake(eid)
                    foes[#foes + 1] = e
                end
            end
        end
    end
    -- MEM (games 211459 / 212023): the enemies seen a moment ago near one in sight still count -- the squad ran from 5 Grunts, forgot them out of sight
    -- and walked back into them 10 s later (evade / go / fight three times in 20 s)
    if C.MICRO.MEM and #foes > 0 then
        local frame, have = Spring.GetGameFrame(), {}
        for _, e in ipairs(foes) do have[e.uid] = true end
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c and c.mobile and c.hitsGnd and not c.aaOnly and not c.commander and not have[rec.uid] and frame - rec.frame <= C.MICRO.MEM
               and not (UnitDefs[rec.defID] or {}).canFly then
                for _, e in ipairs(foes) do
                    if Dist(rec.x, rec.z, e.x, e.z) <= (C.MICRO.MEM_R or 600) then need = need + Need(rec.defID); break end
                end
            end
        end
    end
    if C.KEEP_OFF then for _, e in ipairs(foes) do if C.KEEP_OFF.UNITS[(UnitDefs[e.def] or {}).name] and Stunned(e.uid) then e.d = e.d - 2000 end end end      -- (a stunned one first)
    table.sort(foes, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
    for _, u in ipairs(list) do if Dist(u.x, u.z, cx, cz) <= C.SIGHT_R then ours = ours + Need(u.d) * HpFrac(u.uid) end end
    return foes, need, ours
end
-- MICRO.LINE { battle_line.lua's options } (user 2026-12-24): from N lead units on they stand in a line along the enemy's front instead of round one target; false = never
local BL
local function LinePlan(frame, sq, lead, tx, tz)
    local L = C.MICRO.LINE
    if not BL then
        BL = VFS.Include("LuaUI/Widgets/bar_framework/battle_line.lua")
        local d = {}
        for k, v in pairs(BL.CFG) do d[k] = v end
        for k, v in pairs(type(L) == "table" and L or {}) do d[k] = v end
        BL.O = d
    end
    local O = BL.O
    sq.line = sq.line or {}
    local S = sq.line
    if #lead < O.N * (S.on and 0.75 or 1) then S.on = nil; return nil end
    local foes, nanos = {}, {}
    for _, eid in ipairs(Spring.GetUnitsInCylinder(tx, tz, O.FOE_R, Spring.ENEMY_UNITS or -4) or {}) do
        if Spring.GetUnitAllyTeam(eid) ~= allyID then
            local defID = Spring.GetUnitDefID(eid)
            local c = defID and EI.Class and EI.Class(defID)
            if O.NANO and c and c.builder and not c.factory and not c.mobile then
                local x, _, z = Spring.GetUnitPosition(eid)
                if x then nanos[#nanos + 1] = { uid = eid, x = x, z = z, n = 0 } end
            end
            if c and c.armed and c.hitsGnd and not c.aaOnly and not c.commander and not (UnitDefs[defID] or {}).canFly then
                local x, _, z = Spring.GetUnitPosition(eid)
                if x then foes[#foes + 1] = { uid = eid, x = x, z = z, d = Dist(x, z, tx, tz) } end
            end
        end
    end
    if #foes < 3 then S.on = nil; return nil end                      -- (a few: round them, everybody reaches)
    table.sort(foes, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
    for i = #foes, O.FOES + 1, -1 do foes[i] = nil end
    local us = {}
    for _, u in ipairs(lead) do us[#us + 1] = { uid = u.uid, x = u.x, z = u.z, r = rangeOf[u.d] or 230 } end
    local close = C.JOIN_STRIKE and C.JOIN_STRIKE.IN
    if close then                                                    -- (most of them stunned: right up to them, so the rows behind reach as well)
        local n = 0
        for _, e in ipairs(foes) do if Stunned(e.uid) or Struck(e.uid) then n = n + 1 end end
        if n * 2 > #foes then
            if not BL.near then BL.near = {}; for k, v in pairs(O) do BL.near[k] = v end; BL.near.EDGE, BL.near.NEAREST = close + 0.1, math.min(O.NEAREST, close - 0.1) end
            O = BL.near
        end
    end
    local at, cols, rows = BL.Plan(us, foes, O, S)
    -- LINE.NANO = guns per nano (2026-12-24, #233): a nano turret RECLAIMS what stands within 400 of it whatever its hp (a Brute in 19 s, ten nanos in 2) and has 560 hp:
    -- whoever has one in range shoots it before the tanks
    if #nanos > 0 then
        local shot = 0
        for _, u in ipairs(us) do
            local b, bd
            for _, e in ipairs(nanos) do local d = Dist(u.x, u.z, e.x, e.z); if d <= u.r and e.n < O.NANO and (not b or d < bd) then b, bd = e, d end end
            if b and at[u.uid] then b.n, shot = b.n + 1, shot + 1; at[u.uid].tid = b.uid end
        end
        if shot > 0 and frame - (S.nanoF or -1e9) >= 300 then S.nanoF = frame; Log(frame, "line: %d of %d shoot nanos (%d in reach of the fight)", shot, #us, #nanos) end
    end
    if not S.on or frame - (S.sayF or -1e9) >= 450 then
        S.sayF = frame
        Log(frame, "line: %d of ours in %d columns, %d rows, along %d of theirs", #lead, cols, rows, #foes)
    end
    S.on = true
    return at
end
-- one round of fight orders on sq.target
-- MICRO.EPS (#276, 2026-12-25): the army broker sends a MOVE again only when its goal is 250 from the last one it sent (ORDER_MOVE_EPS), more than a Gator's range: in fights units drove to
-- an old spot and stood there (sf1, 6:56-7:05: four Gators 370-440 from seven stunned Blitzes for 9 s, one order).  EPS = that distance in a fight (or 0.15 x the way to the target); nil = 250
local function FightStep(frame, sq, list)
    local g, tid = C.MICRO, sq.target
    local tx, _, tz = Spring.GetUnitPosition(tid)
    if not tx then return false end
    local vx, _, vz = Spring.GetUnitVelocity(tid)
    tx, tz = tx + (vx or 0) * (g.LAG or 10), tz + (vz or 0) * (g.LAG or 10)
    local rIn = g.IN or 110
    local lead, sc, lx, lz, cx, cz = {}, {}, 0, 0, 0, 0
    for _, u in ipairs(list) do
        cx, cz = cx + u.x, cz + u.z
        if sq.lead and (u.d == sq.lead or LEADS[u.d]) then if Dist(u.x, u.z, tx, tz) < 900 then lx, lz = lx + u.x, lz + u.z end; lead[#lead + 1] = u else sc[#sc + 1] = u end
    end
    cx, cz = cx / #list, cz / #list
    local near = 0
    for _, u in ipairs(lead) do if Dist(u.x, u.z, tx, tz) < 900 then near = near + 1 end end
    local function Go(u, x, z, own)
        x, z = KeepOff(frame, u.x, u.z, x, z, u.uid)
        x, z = MM.Clamp(x, z, 80)
        if Dist(u.x, u.z, tx, tz) > 450 and Dodging(frame, u.uid, x, z) then return end
        ARMY.Claim(ARMY.PRIO.RAID, u.uid, { role = "EARLY_PAIR", cmd = CMD_MOVE, x = x, z = z, urgent = true, route = false, interval = #list > 16 and 2 * (g.EVERY or 6) or g.EVERY or 6,
            eps = g.EPS and math.max(g.EPS, 0.15 * Dist(u.x, u.z, tx, tz)) or nil }, frame)
        SetTarget(u.uid, own or tid)
    end
    local td = Spring.GetUnitDefID(tid)
    local er = td and UQ and UQ.max_weapon_range and UQ.max_weapon_range(td) or 215
    local hurt = HpFrac(tid) < 0.999
    local touch = hurt
    -- (KEEP_OFF.SPREAD: round one of those, never closer to each other than that: their shot hurts 72 round where it lands)
    local wide = C.KEEP_OFF and td and C.KEEP_OFF.UNITS[(UnitDefs[td] or {}).name] and #lead > 1
    if wide then
        local mx, mz = 0, 0
        for _, u in ipairs(lead) do mx, mz = mx + u.x, mz + u.z end
        local mid = math.atan2(mz / #lead - tz, mx / #lead - tx)
        for _, u in ipairs(lead) do u.a = Wrap(math.atan2(u.z - tz, u.x - tx) - mid) end
        table.sort(lead, function(p, q) if p.a ~= q.a then return p.a < q.a end return p.uid < q.uid end)
        local gap = math.min(2 * math.pi / #lead, C.KEEP_OFF.SPREAD / ((rangeOf[lead[1].d] or 230) * 0.85))
        for i, u in ipairs(lead) do u.a = mid + (i - (#lead + 1) / 2) * gap end
    end
    local line = g.LINE and LinePlan(frame, sq, lead, tx, tz)
    local close = C.JOIN_STRIKE and C.JOIN_STRIKE.IN and (Stunned(tid) or Struck(tid)) and C.JOIN_STRIKE.IN
    if line then
        touch = true
        for _, u in ipairs(lead) do local p = line[u.uid]; if p then Go(u, p.x, p.z, p.tid) end end
    else for _, u in ipairs(lead) do
        local a, r = wide and u.a or math.atan2(u.z - tz, u.x - tx), (rangeOf[u.d] or 230) * (close or wide and Outranges(u.d) and 0.96 or 0.85)
        if Dist(u.x, u.z, tx, tz) <= math.max(er, r / 0.85) + 10 then touch = true end
        Go(u, tx + math.cos(a) * r, tz + math.sin(a) * r)
    end end
    if #sc == 0 then return true end
    -- the weak side: opposite the direction the target is being hit from; before the first hit, opposite the lead
    local back, arc
    local fx, fz
    if hurt and Spring.GetUnitFlanking then local _, _, _, _, x, _, z = Spring.GetUnitFlanking(tid); fx, fz = x, z end
    if near > 0 then
        lx, lz = lx / near, lz / near
        back, arc = math.atan2(tz - lz, tx - lx), (g.ARC or 100) * math.pi / 180
        if not touch then                                    -- behind the lead until it is in range
            local dx, dz = lx - tx, lz - tz
            local d = math.max(1, math.sqrt(dx * dx + dz * dz)); dx, dz = dx / d, dz / d
            for i, u in ipairs(sc) do
                local side = (i - (#sc + 1) / 2) * 32
                Go(u, lx + dx * 50 - dz * side, lz + dz * 50 + dx * side)
            end
            return true
        end
    else
        back, arc = math.atan2(cz - tz, cx - tx), 2 * math.pi * (1 - 1 / #sc)
        if hurt then arc = (g.ARC_ALONE or 200) * math.pi / 180 end
    end
    if fx and fz and fx * fx + fz * fz > 0.01 then back = math.atan2(-fz, -fx) end
    for _, u in ipairs(sc) do u.a = Wrap(math.atan2(u.z - tz, u.x - tx) - back) end
    table.sort(sc, function(p, q) if p.a ~= q.a then return p.a < q.a end return p.uid < q.uid end)      -- (in angle order: nobody crosses)
    for i, u in ipairs(sc) do
        local ga = back + (#sc > 1 and (i - 1) / (#sc - 1) * arc - arc / 2 or 0)
        local d = Dist(u.x, u.z, tx, tz)
        if near == 0 and d > rIn + 120 then Go(u, tx + math.cos(ga) * rIn, tz + math.sin(ga) * rIn)
        else Go(u, Around(u.x, u.z, tx, tz, d > rIn * 1.6 and math.max(rIn, math.min(d - 60, 160)) or rIn, ga)) end
    end
    return true
end

-- FIND: one unit's next step to (gx, gz): inside a danger zone that lies ahead it passes on its own side of it, never back the way it came
local function RunPast(frame, u, zones, gx, gz)
    local dx, dz = gx - u.x, gz - u.z
    local d = math.max(1, math.sqrt(dx * dx + dz * dz))
    dx, dz = dx / d, dz / d
    local deep, zn = Depth(zones, u.x, u.z)
    if zn and deep > 0 and not C.DODGE then
        local ax, az = u.x - zn.x, u.z - zn.z
        local a = math.max(1, math.sqrt(ax * ax + az * az))
        ax, az = ax / a, az / a
        if ax * dx + az * dz < 0.3 then                      -- not past it yet: along the circle round it, a little outward
            local px, pz = -az, ax
            if px * dx + pz * dz < 0 then px, pz = -px, -pz end
            gx, gz = u.x + (px + 0.5 * ax) * 400, u.z + (pz + 0.5 * az) * 400
            gx, gz = MM.Clamp(gx, gz, 80)
            if Dodging(frame, u.uid, gx, gz) then return end
            ARMY.Claim(ARMY.PRIO.RAID, u.uid, { role = "EARLY_PAIR", cmd = CMD_MOVE, x = gx, z = gz, urgent = true, route = false }, frame)
            return
        end
    end
    Move(frame, u.uid, gx, gz)
end

local function InSight(cx, cz)
    local v, best, bd = 0, nil, nil
    for _, eid in ipairs(Spring.GetUnitsInCylinder(cx, cz, C.SIGHT_R, Spring.ENEMY_UNITS or -4) or {}) do
        if Spring.GetUnitAllyTeam(eid) ~= allyID then
            local defID = Spring.GetUnitDefID(eid)
            local c = defID and EI.Class and EI.Class(defID)
            if c and c.armed and c.hitsGnd and not c.aaOnly and not (UnitDefs[defID] or {}).canFly then
                local ex, _, ez = Spring.GetUnitPosition(eid)
                if ex then
                    local hp, mhp = Spring.GetUnitHealth(eid)
                    local f = (hp and mhp and mhp > 0) and math.max(0.2, hp / mhp) or 1
                    v = v + (c.commander and 3000 or c.value * f)
                    local d = Dist(cx, cz, ex, ez)
                    if not bd or d < bd then best, bd = eid, d end
                end
            end
        end
    end
    return v, best
end

-- the safe spots on a ring of radius r round (tx, tz)
local function SafeRing(zones, blasts, tx, tz, r)
    local out = {}
    for k = 0, C.RING_N - 1 do
        local a = k * 2 * math.pi / C.RING_N
        local px, pz = MM.Clamp(tx + math.cos(a) * r, tz + math.sin(a) * r, 80)
        if Safe(zones, blasts, px, pz) then out[#out + 1] = { x = px, z = pz, a = a } end
    end
    return out
end

-- one spot per unit, as far apart in angle as the safe spots allow, each unit to the nearest free spot (flanking; no single file)
local function Spread(list, spots)
    local n = #list
    if #spots == 0 then return nil end
    local pick = {}
    if #spots <= n then
        for i = 1, n do pick[i] = spots[((i - 1) % #spots) + 1] end
    else
        local step = #spots / n
        for i = 1, n do pick[i] = spots[math.floor((i - 1) * step) + 1] end
    end
    local out, used = {}, {}
    for _, u in ipairs(list) do
        local bi, bd
        for j, p in ipairs(pick) do
            if not used[j] then
                local d = Dist(u.x, u.z, p.x, p.z)
                if not bd or d < bd then bi, bd = j, d end
            end
        end
        if not bi then bi = 1 end
        used[bi] = true
        out[u.uid] = pick[bi]
    end
    return out
end

-- ROAM memory
local responses = {}       -- { x, z, f }
local function RoamNote(sq, frame, cx, cz)
    local R = C.ROAM
    sq.visits = sq.visits or {}
    for _, v in ipairs(sq.visits) do
        if Dist(cx, cz, v.x, v.z) <= R.VISIT_R * 0.5 then v.fl = frame; return end
    end
    sq.visits[#sq.visits + 1] = { x = cx, z = cz, f0 = frame, fl = frame }
    if #sq.visits > 16 then table.remove(sq.visits, 1) end
end
-- the score multiplier ROAM puts on a target at (x, z) for squad sq
local function RoamMult(sq, frame, x, z)
    local R = C.ROAM
    local m, mem = 1, (R.MEMORY_S or 90) * 30
    for _, v in ipairs(sq.visits or {}) do
        if frame - v.fl <= mem and frame - v.f0 >= (R.DWELL_S or 30) * 30 and Dist(x, z, v.x, v.z) <= R.VISIT_R then m = m * (R.VISIT_W or 0.1); break end
    end
    for _, r in ipairs(responses) do
        if frame - r.f <= mem and Dist(x, z, r.x, r.z) <= R.RESP_R then m = m * (R.RESP_W or 0.1); break end
    end
    return m
end
-- GO with ROAM: how far (x, z) is from everything already seen / answered (every squad's recent areas, the responses)
local function RoamFresh(frame, x, z)
    local mem, best = (C.ROAM.MEMORY_S or 90) * 30, 3000
    for _, sq in ipairs(squads) do
        for _, v in ipairs(sq.visits or {}) do if frame - v.fl <= mem * 2 then best = math.min(best, Dist(x, z, v.x, v.z)) end end
    end
    for _, r in ipairs(responses) do if frame - r.f <= mem then best = math.min(best, Dist(x, z, r.x, r.z)) end end
    return best
end

-- SEARCH SPOTS (user 2026-12-24: "have the first 4 scouts spread out until they find the enemy base.  The most likely spawn locations are somewhere in the corners of the map or the middle ... send the
-- first few scouts to look around there and sweep until the enemy base is found"): each FIND unit has a goal of its own.  First the likely spots on the enemy's side -- the middle, the corner nearer to
-- us, the other corner, then between the middle and that one --, one unit each, a dead one's spot open again; then every cell nobody has seen, near to the unit and far from the others' goals.
local spots, goals = nil, {}             -- { x, z, seen, name } / [uid] = { x, z, spot | cell }
-- SEARCH: the enemy start box cut into one slice per squad, cells seen
local function FoeHalf()                  -- no start boxes: the half of the map away from us
    local mx, mz = MM.MapSize()
    local hx, hz = MM.Home()
    if not (mx and hx) then return nil end
    if math.abs(hx - mx / 2) / mx >= math.abs(hz - mz / 2) / mz then
        if hx < mx / 2 then return mx / 2, 0, mx, mz end
        return 0, 0, mx / 2, mz
    end
    if hz < mz / 2 then return 0, mz / 2, mx, mz end
    return 0, 0, mx, mz / 2
end
local searchCells        -- { [i] = { x, z, slice, seen } }
local function SearchCells()
    if searchCells then return searchCells end
    if not MM.EnemyStartBox then return nil end
    local x1, z1, x2, z2 = MM.EnemyStartBox()          -- (not "MM.EnemyStartBox and MM.EnemyStartBox()": that keeps only the first value)
    if not x1 and C.SEARCH.SPOTS then x1, z1, x2, z2 = FoeHalf() end
    if not (x1 and z2) then return nil end
    local cell = C.SEARCH.CELL or 900
    local K = math.max(1, #squads)
    if C.SQUADS then K = math.max(K, #C.SQUADS) end
    local hx, hz = MM.Home()
    local long_z = (z2 - z1) >= (x2 - x1)
    local lo, hi = long_z and z1 or x1, long_z and z2 or x2
    local homeL = long_z and hz or hx
    local flip = homeL and math.abs(homeL - hi) < math.abs(homeL - lo)   -- slice 1 = the end nearest our spawn
    searchCells = {}
    for x = x1 + cell / 2, x2, cell do
        for z = z1 + cell / 2, z2, cell do
            local L = long_z and z or x
            local f = (L - lo) / math.max(1, hi - lo)
            if flip then f = 1 - f end
            searchCells[#searchCells + 1] = { x = x, z = z, slice = math.min(K, math.floor(f * K) + 1) }
        end
    end
    return searchCells
end
local function SearchMark()
    local cells = SearchCells()
    if not cells then return end
    local r = (C.SEARCH.CELL or 900) * 0.5
    for _, sq in ipairs(squads) do
        for uid in pairs(sq.units) do
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then for _, c in ipairs(cells) do if not c.seen and math.abs(c.x - x) < r and math.abs(c.z - z) < r then c.seen = true end end end
        end
    end
end
local function SearchGoal(frame, u)
    if not spots then
        local x1, z1, x2, z2 = MM.EnemyStartBox()
        if not x1 then x1, z1, x2, z2 = FoeHalf() end
        if not x1 then return nil end
        local hx, hz = MM.Home()
        local long_z = (z2 - z1) >= (x2 - x1)
        local lo, hi = long_z and z1 or x1, long_z and z2 or x2
        local inn = math.min(1400, 0.2 * (hi - lo))
        local ends = { lo + inn, hi - inn }
        local h = long_z and hz or hx
        if math.abs(ends[2] - h) < math.abs(ends[1] - h) then ends[1], ends[2] = ends[2], ends[1] end
        local mid = (lo + hi) / 2
        spots = {}
        for i, l in ipairs({ mid, ends[1], ends[2], (mid + ends[2]) / 2 }) do
            local s = long_z and { x = (x1 + x2) / 2, z = l } or { x = l, z = (z1 + z2) / 2 }
            s.name = ({ "the middle", "the nearer corner", "the far corner", "between the middle and the far corner" })[i]
            spots[i] = s
        end
    end
    for uid, g in pairs(goals) do if not Spring.GetUnitPosition(uid) then goals[uid] = nil; if g.spot then g.spot.by = nil end end end
    for _, s in ipairs(spots) do if not s.seen and Dist(u.x, u.z, s.x, s.z) < 500 then s.seen = true end end
    local g = goals[u.uid]
    if g and not ((g.spot or g.cell).seen) then return g end
    goals[u.uid] = nil
    local new
    for _, s in ipairs(spots) do if not s.seen and not s.by then s.by = u.uid; new = { x = s.x, z = s.z, spot = s }; break end end
    if not new then
        local cells = SearchCells()
        if not cells then return nil end
        for pass = 1, 2 do
            local best, bs
            for _, c in ipairs(cells) do
                if not c.seen then
                    local off = 3000
                    for o, og in pairs(goals) do if o ~= u.uid then off = math.min(off, Dist(c.x, c.z, og.x, og.z)) end end
                    local s = Dist(u.x, u.z, c.x, c.z) - 0.6 * off
                    if not bs or s < bs then best, bs = c, s end
                end
            end
            if best then new = { x = best.x, z = best.z, cell = best }; break end
            for _, c in ipairs(cells) do c.seen = false end              -- all seen: start over
        end
    end
    goals[u.uid] = new
    if new and new.spot then Log(frame, "scout %d looks at %s, %.0f,%.0f", u.uid, new.spot.name, new.x, new.z) end
    return new
end
-- the nearest unseen cell of squad sq's slice from (cx, cz), or nil (no box)
local function SearchTarget(sq, cx, cz)
    local cells = SearchCells()
    if not cells then return nil end
    local K = 0
    for _, c in ipairs(cells) do K = math.max(K, c.slice) end
    local slice = ((sq.id - 1) % math.max(1, K)) + 1
    for pass = 1, 2 do
        local best, bd
        for _, c in ipairs(cells) do
            if c.slice == slice and not c.seen then
                local d = Dist(cx, cz, c.x, c.z)
                if not bd or d < bd then best, bd = c, d end
            end
        end
        if best then return best end
        for _, c in ipairs(cells) do if c.slice == slice then c.seen = false end end    -- all seen: start over
    end
    return nil
end

local function TargetWeight(c, strong)
    if strong and C.NANOS and c.builder and not c.mobile and not c.factory then return C.NANOS.W or 3 end
    if c.factory or c.commander then return 0 end
    if c.builder and c.mobile then return C.CON_W end
    if c.builder then return 0 end                 -- nanos: danger zones, not targets
    if c.mex then return C.MEX_W end
    if c.eco then return C.ECO_W end
    return C.OTHER_W
end

-- ── TOUR ───────────────────────────────────────────────────────────────────
local ring = { f = -1e9 }
local tourDone = {}                              -- [building] = frame it was left (dead or given up)
local function Ring(frame, zones)
    if frame - ring.f < 60 then return ring end
    local R = C.TOUR
    local fx, fz = MM.Foe()
    local far, n, sx, sz = {}, 0, 0, 0
    for _, rec in ipairs(EI.EcoRecords()) do
        if not rec.c.mobile and Dist(rec.x, rec.z, fx, fz) <= 3500 then n, sx, sz = n + 1, sx + rec.x, sz + rec.z end
    end
    if n >= 3 then fx, fz = sx / n, sz / n end   -- (the middle of what they have built)
    for _, rec in ipairs(EI.EcoRecords()) do
        if not rec.c.mobile then
            local dx, dz = rec.x - fx, rec.z - fz
            local d = math.sqrt(dx * dx + dz * dz)
            if d <= 3500 then
                local s = math.floor((math.atan2(dz, dx) % (2 * math.pi)) / (2 * math.pi) * R.SECT)
                for k = -1, 1 do local i = (s + k) % R.SECT; far[i] = math.max(far[i] or 0, d) end
            end
        end
    end
    ring = { f = frame, x = fx, z = fz, far = far }
    for i = 0, R.SECT - 1 do
        local a = (i + 0.5) / R.SECT * 2 * math.pi
        for k = 0, 8 do
            local r = math.max(R.MIN_R, (far[i] or 0) + R.OUT) + k * 130
            local x, z = MM.Clamp(fx + math.cos(a) * r, fz + math.sin(a) * r, 120)
            if Depth(zones, x, z) <= 0 then ring[i] = { x = x, z = z }; break end
        end
    end
    return ring
end
local POSTS, WATCH
-- TOUR.POST (scout_post.lua, #294): true = the scouts of this group stay where the enemy builds next.  Asked before MICRO's fight: a group of three spread over the map drove at one Grunt together
-- (pa1 3:16-4:00: the one at their edge came 2,300 back for it, nothing killed)
local function PostStep(frame, sq, list, zones, blasts)
    if not (C.TOUR.POST or C.TOUR.WATCH) or not sq.tour or sq.lead or sq.play or sq.flood or not MM.Foe() then return false end
    if C.TOUR.WATCH then                                                       -- (scout_watch.lua, #333: the scouts stand round their base and see who comes out; what is left over goes to the posts)
        WATCH = WATCH or VFS.Include("LuaUI/Widgets/bar_framework/scout_watch.lua").New({ C = C, EI = EI, MM = MM, Dist = Dist, Move = Move, SetTarget = SetTarget, Log = Log }, C.TOUR.WATCH)
        local n = #list
        list = WATCH.Step(frame, list, Ring(frame, zones))
        if #list == 0 then sq.mode, sq.target, sq.aim = "watch", nil, nil; return true end
        if not C.TOUR.POST then if #list < n then return true end return false end
    end
    POSTS = POSTS or VFS.Include("LuaUI/Widgets/bar_framework/scout_post.lua").New({ C = C, EI = EI, Dist = Dist, SafeRing = SafeRing, Move = Move, SetTarget = SetTarget, Log = Log, allyID = allyID,
        RangeOf = function(d) return rangeOf[d] or S.range end }, C.TOUR.POST)
    if not POSTS.Step(frame, list, zones, blasts, Ring(frame, zones)) then return false end
    sq.mode, sq.target, sq.aim = "post", nil, POSTS.At(list, frame)            -- (aim: where the Gators lean to, SCOUT_K)
    return true
end
local function TourStep(frame, sq, list, cx, cz, zones, blasts, picks, foe)
    local R = C.TOUR
    local rg = Ring(frame, zones)
    local a = math.atan2(cz - rg.z, cx - rg.x)
    sq.dir = sq.dir or 1
    local cd = Dist(cx, cz, rg.x, rg.z)
    -- progress round it, and no way through -> the other way
    if not sq.tA then sq.tA, sq.tF, sq.swept = a, frame, 0 end
    local da = Wrap(a - sq.tA) * sq.dir
    if da > 0.15 then sq.swept = sq.swept + da; sq.tA, sq.tF = a, frame
    elseif cd > 4500 or sq.aim then sq.tF = frame
    elseif frame - sq.tF > R.STUCK_S * 30 then sq.dir = -sq.dir; sq.tA, sq.tF = a, frame; Log(frame, "squad %d no way through, round the other way", sq.id) end
    if frame - (sq.sayF or -1e9) >= 900 then
        sq.sayF = frame
        Log(frame, "squad %d tours (%d units): at %.0f deg, %.0f out, %.0f deg round so far", sq.id, #list, a * 180 / math.pi, cd, (sq.swept or 0) * 180 / math.pi)
    end
    -- a target on the way
    local fireR
    for _, u in ipairs(list) do local r = (rangeOf[u.d] or S.range) * C.FIRE_FRAC; if not fireR or r < fireR then fireR = r end end
    if sq.aim then
        local alive = Spring.GetUnitPosition(sq.aim.uid) or not (Spring.IsPosInLos and Spring.IsPosInLos(sq.aim.x, 0, sq.aim.z, allyID))
        sq.aim.near = sq.aim.near or (Dist(cx, cz, sq.aim.x, sq.aim.z) < fireR + 120 and frame) or nil
        if not alive or frame - (sq.aim.near or frame) > R.DWELL_S * 30 or frame - sq.aim.f > 2 * R.DWELL_S * 30 or foe then
            tourDone[sq.aim.uid] = frame; sq.aim = nil
        end
    end
    local spots
    if not sq.aim and not foe then
        local best, bs
        for _, rec in ipairs(EI.EcoRecords()) do
            local c = rec.c
            local d = Dist(cx, cz, rec.x, rec.z)
            local w = d <= R.REACH and TargetWeight(c) or 0
            if w > 0 and (not c.mobile or frame - rec.frame <= 90) and frame - (tourDone[rec.uid] or -1e9) > R.AGAIN_S * 30
               and (cd > 4500 or Wrap(math.atan2(rec.z - rg.z, rec.x - rg.x) - a) * sq.dir > -R.BACK * math.pi / 180) then
                local taken = false
                for _, t in ipairs(picks) do if t.uid == rec.uid then taken = true end end
                local s = w * c.value / (d + 300)
                if not taken and (not bs or s > bs) then
                    local sr = SafeRing(zones, blasts, rec.x, rec.z, fireR)
                    if #sr > 0 then best, bs, spots = rec, s, sr end
                end
            end
        end
        if best then
            sq.aim = { uid = best.uid, x = best.x, z = best.z, f = frame, name = (UnitDefs[best.defID] or {}).name }
            Log(frame, "squad %d trims %s at %.0f,%.0f (%d units, %.0f deg round)", sq.id, sq.aim.name or "?", best.x, best.z, #list, (sq.swept or 0) * 180 / math.pi)
        end
    end
    if sq.aim then
        spots = spots or SafeRing(zones, blasts, sq.aim.x, sq.aim.z, fireR)
        local assign = Spread(list, spots)
        if assign then
            for _, u in ipairs(list) do
                Move(frame, u.uid, assign[u.uid].x, assign[u.uid].z)
                if Spring.GetUnitPosition(sq.aim.uid) then SetTarget(u.uid, sq.aim.uid) end
            end
            picks[#picks + 1] = { x = sq.aim.x, z = sq.aim.z, uid = sq.aim.uid }
            sq.mode, sq.target = "trim", sq.aim.uid
            return
        end
        tourDone[sq.aim.uid] = frame; sq.aim = nil
    end
    -- along the ring
    local step = R.STEP * math.pi / 180
    local G
    for k = 1, 4 do
        local i = math.floor(((a + sq.dir * step * k) % (2 * math.pi)) / (2 * math.pi) * R.SECT) % R.SECT
        if rg[i] then G = rg[i]; break end
    end
    for _, u in ipairs(list) do
        local gx, gz = G and G.x or rg.x, G and G.z or rg.z
        if foe then                                              -- away from them, along the ring
            local ux, uz = u.x - foe.x, u.z - foe.z
            local d = math.max(1, math.sqrt(ux * ux + uz * uz))
            local tx, tz = gx - u.x, gz - u.z
            local e = math.max(1, math.sqrt(tx * tx + tz * tz))
            gx, gz = u.x + (ux / d + tx / e) * 350, u.z + (uz / d + tz / e) * 350
        end
        Move(frame, u.uid, gx, gz)
        SetTarget(u.uid, nil)
    end
    sq.mode, sq.target = foe and "slip" or "tour", nil
end

-- PLAYS -------------------------------------------------------------------------------------------------------------------------------------------------
local play = { k = 0, side = 1 }
local function PlayPool(vx, vz)                                   -- free raiders at home, the nearest to the way round first; the metal they are worth
    local P, out, m = C.PLAYS, {}, 0
    local LO = WG and WG.LabOrders
    local hx, hz = MM.Home()
    for _, name in ipairs(P.PICKS) do
        local d = UnitDefNames[name]
        for _, uid in ipairs(d and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), d.id) or {}) do
            local x, _, z = Spring.GetUnitPosition(uid)
            local hp, mhp, _, _, bp = Spring.GetUnitHealth(uid)
            if x and (bp or 1) >= 1 and (hp or 1) >= 0.5 * (mhp or 1) and not squadOf[uid] and not ARMY.Reserved(uid) then
                -- (built for a play: it helps wherever it is taken until the play is due, contest front included, so nobody stands waiting)
                local own = LO and LO.Origin and LO.Origin(uid) == "play"
                local dh = MM.BaseDist and MM.BaseDist(x, z) or Dist(x, z, hx, hz)
                if dh <= (own and P.OWN_R or P.HOME_R) and (own or not P.EXCEPT[ARMY.RoleOf(uid) or ""]) then
                    out[#out + 1] = { uid = uid, d = Dist(x, z, vx, vz), def = d.id, m = d.metalCost or 0 }
                    m = m + (d.metalCost or 0)
                end
            end
        end
    end
    table.sort(out, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
    return out, m
end
local function PlayStep(frame)
    local P = C.PLAYS
    local due = play.due or P.FROM_S * 30
    local LO = WG and WG.LabOrders
    if frame < due - P.ASK_S * 30 then return end
    local _, _, _, inc = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
    local want = math.max(P.MIN_M, math.min(P.MAX_M, P.SHARE * (inc or 0) * P.EVERY_S))
    local hx, hz = MM.Home()
    local fx, fz = MM.Foe()
    if not fx then return end
    local l = math.max(1, Dist(hx, hz, fx, fz))
    local nx, nz = -(fz - hz) / l, (fx - hx) / l
    local side = -play.side                                       -- (the other side each time)
    local vx, vz = MM.Clamp((hx + fx) / 2 + nx * side * P.VIA, (hz + fz) / 2 + nz * side * P.VIA, 400)
    local pool, have = PlayPool(vx, vz)
    if LO then
        local d = UnitDefNames[P.PICKS[1]]
        if have < want then LO.Request("play", { picks = P.PICKS, n = math.ceil((want - have) / math.max(1, d and d.metalCost or 200)), tier = "high", budget = true, require = false })
        else LO.Drop("play") end
    end
    if frame < due or have < P.MIN_M or have < P.GO * want and frame <= due + P.LATE_S * 30 then return end      -- (what stands there keeps doing what it does)
    play.k, play.side = play.k + 1, side
    play.due = math.max(due, frame - P.LATE_S * 30) + P.EVERY_S * 30
    if LO then LO.Drop("play") end
    local clock = string.format("%d:%02d", math.floor(frame / 1800), math.floor(frame / 30) % 60)
    local sq = { id = #squads + 1, units = {}, n = 0, left = {}, dir = play.side, via = { x = vx, z = vz, f = frame, nx = nx * side, nz = nz * side, hx = hx, hz = hz }, play = play.k }
    squads[#squads + 1] = sq
    local m, by = 0, {}
    for _, q in ipairs(pool) do
        if m >= want then break end
        ARMY.Release(q.uid)
        ARMY.Reserve(q.uid, "EARLY_PAIR")
        sq.units[q.uid], sq.n, squadOf[q.uid] = true, sq.n + 1, sq
        m, by[q.def] = m + q.m, (by[q.def] or 0) + q.m
        if not sq.lead or by[q.def] > by[sq.lead] then sq.lead = q.def end          -- (the squad is where most of it is)
    end
    local mix = {}
    for _, name in ipairs(P.PICKS) do
        local d = UnitDefNames[name]
        if d and by[d.id] then mix[#mix + 1] = string.format("%d %s", math.floor(by[d.id] / d.metalCost + 0.5), name) end
    end
    Spring.Echo(string.format("[PLAY] %s play %d: %s (%.0f metal of %.0f) over (%.0f, %.0f), squad %d, %d s late", clock, play.k, table.concat(mix, " + "), m, want, vx, vz, sq.id,
        math.floor((frame - due) / 30)))
end

local function StepSquad(frame, sq, zones, blasts, fresh, picks)
    if PG and sq.lead and not sq.play and not sq.solo then return end          -- (gator_group's)
    local list, cx, cz = Members(sq)
    if not list then return end
    sq.fx, sq.fz = cx, cz
    local ourV = 0
    for _, u in ipairs(list) do
        local hp, mhp = Spring.GetUnitHealth(u.uid)
        local near = not sq.lead or Dist(u.x, u.z, cx, cz) <= C.SIGHT_R             -- (PLAN LEAD: only who is there counts)
        ourV = ourV + (near and (valueOf[u.d] or S.unitValue) or 0) * ((hp and mhp and mhp > 0) and math.max(0.2, hp / mhp) or 1)
    end
    local fireR = S.range * C.FIRE_FRAC
    if C.PLAN then
        fireR = nil
        for _, u in ipairs(list) do local r = (rangeOf[u.d] or S.range) * C.FIRE_FRAC; if not fireR or r < fireR then fireR = r end end
    end
    local mode, why, tid, tx, tz

    if sq.find then
        local src = MM.FoeSource and MM.FoeSource()
        if src == "sighted" then
            sq.find = nil
            Log(frame, "squad %d: their base is found (%d units there)", sq.id, #list)
            if C.TOUR then
                table.sort(list, function(p, q) return p.uid < q.uid end)
                for _, u in ipairs(list) do M.Loose(u.uid, sq) end
                return
            end
        else
            local guess = src == "start_box" or src == "mirror"
            local each = C.SEARCH and C.SEARCH.SPOTS and guess
            local c = C.SEARCH and guess and not each and SearchTarget(sq, cx, cz)
            local gx, gz = MM.Foe()
            if c then gx, gz = c.x, c.z end
            for _, u in ipairs(list) do
                local g = each and SearchGoal(frame, u)
                RunPast(frame, u, zones, g and g.x or gx, g and g.z or gz); SetTarget(u.uid, nil)
            end
            if sq.mode ~= "find" then Log(frame, "squad %d find (%d units): to %d,%d (%s)", sq.id, #list, gx, gz, tostring(src)) end
            sq.mode, sq.target = "find", nil
            return
        end
    end

    if sq.play == "follow" and PF and PF.Drive(frame, sq, list, cx, cz, zones, blasts) then return end
    if C.TOUR and PostStep(frame, sq, list, zones, blasts) then return end
    local seenV, nearest = InSight(cx, cz)
    local limit = (sq.mode == "fight") and C.KEEP_RATIO or C.FIGHT_RATIO
    if C.MICRO and nearest then
        local foes, need, ours = Weigh(sq, list, cx, cz, zones)
        local g = C.MICRO
        if #foes == 0 or ours >= need * (sq.mode == "fight" and (g.KEEP or 0.7) or (g.START or 1)) then
            local T
            for _, e in ipairs(foes) do if e.uid == sq.target and sq.mode == "fight" and not e.covered then T = e end end
            if not T then for _, e in ipairs(foes) do if not e.covered then T = e; break end end end
            if T then
                if sq.mode ~= "fight" then
                    Log(frame, "squad %d fight (%d units worth %.1f): %d armed in sight worth %.1f, first %s", sq.id, #list, ours, #foes, need, (UnitDefs[T.def] or {}).name or "?")
                end
                sq.mode, sq.target = "fight", T.uid
                picks[#picks + 1] = { x = T.x, z = T.z, uid = T.uid }
                FightStep(frame, sq, list)
                return
            end
            seenV, nearest = 0, nil                          -- (all of them under a tower or a nano: raid elsewhere)
        else
            seenV, limit, ourV, nearest = need, 0, ours, foes[1].uid               -- (evade below)
        end
        if #foes == 0 then seenV, nearest = 0, nil end
    end
    if C.TOUR and (sq.tour or sq.lead) and MM.Foe() then
        local foe
        if seenV > limit * ourV and nearest and not (C.DODGE and not sq.lead) then local ex, _, ez = Spring.GetUnitPosition(nearest); foe = ex and { x = ex, z = ez } end
        if sq.via then                                           -- PLAYS: out over the flank first (a stronger enemy in sight: past it, away from him)
            local v = sq.via
            local fx, fz = MM.Foe()
            local PV = C.PLAYS or { VIA = 3000, VIA_S = 90 }                       -- (the flood scouts go round too, with PLAYS off: 2026-12-24, an error every step from 11:06)
            local out = (cx - v.hx) * v.nx + (cz - v.hz) * v.nz                    -- (how far out on this play's side: in the middle, near him, is not round yet)
            if Dist(cx, cz, v.x, v.z) < 500 or not v.strict and out > 0.4 * PV.VIA and Dist(cx, cz, fx, fz) < 0.6 * Dist(v.x, v.z, fx, fz) or frame - v.f > PV.VIA_S * 30 then
                if not sq.flood then Log(frame, "squad %d is round (%d units, %d s)", sq.id, #list, math.floor((frame - v.f) / 30)) end
                sq.via = sq.vias and table.remove(sq.vias, 1) or nil
                if sq.via then sq.via.f = frame end
            else
                for _, u in ipairs(list) do
                    local gx, gz = v.x, v.z
                    if foe then
                        local ux, uz, tx, tz = u.x - foe.x, u.z - foe.z, gx - u.x, gz - u.z
                        local d, e = math.max(1, math.sqrt(ux * ux + uz * uz)), math.max(1, math.sqrt(tx * tx + tz * tz))
                        gx, gz = u.x + (ux / d + tx / e) * 350, u.z + (uz / d + tz / e) * 350
                    end
                    Move(frame, u.uid, gx, gz)
                    SetTarget(u.uid, nil)
                end
                sq.mode, sq.target = foe and "slip" or "via", nil
                return
            end
        end
        return TourStep(frame, sq, list, cx, cz, zones, blasts, picks, foe)
    end
    if C.DODGE and not sq.lead and seenV > limit * ourV then seenV, nearest = 0, nil end
    if seenV > limit * ourV then
        -- 1 EVADE: each unit straight away from the nearest armed enemy
        local ex, _, ez = Spring.GetUnitPosition(nearest)
        for _, u in ipairs(list) do
            local ux, uz = u.x - (ex or cx), u.z - (ez or cz)
            local d = math.max(1, math.sqrt(ux * ux + uz * uz))
            Move(frame, u.uid, u.x + ux / d * (C.SIGHT_R - d + 200), u.z + uz / d * (C.SIGHT_R - d + 200))
        end
        mode, why = "evade", string.format("armed in sight %.0f vs ours %.0f", seenV, ourV)
        if C.ROAM and ex then
            sq.go = nil   -- answered: a new spot away from the responses (game 150847: the chasers stood by the squad, not the spot -- 6 evade / go loops)
            local near = false
            for _, r in ipairs(responses) do if Dist(ex, ez, r.x, r.z) < 400 then r.f, near = frame, true; break end end
            if not near then responses[#responses + 1] = { x = ex, z = ez, f = frame }; if #responses > 24 then table.remove(responses, 1) end end
        end
    else
        if nearest then
            -- 2 FIGHT: a weaker armed enemy in sight
            local ex, _, ez = Spring.GetUnitPosition(nearest)
            tid, tx, tz = nearest, ex, ez
            mode, why = "fight", string.format("%s in sight (%.0f vs ours %.0f)", (UnitDefs[Spring.GetUnitDefID(nearest) or -1] or {}).name or "?", seenV, ourV)
        else
            -- 3 RAID: the best target with safe firing spots, away from the other squads' targets
            local best, bs, bestAny, bsAny       -- best away from the other squads' targets, best overall (the fallback)
            for _, rec in ipairs(EI.EcoRecords()) do
                local c = rec.c
                local w = TargetWeight(c)
                if w > 0 and (not c.mobile or frame - rec.frame <= C.FRESH) then
                    local guarded = false
                    for i = 1, #fresh do
                        if Dist(rec.x, rec.z, fresh[i].x, fresh[i].z) <= C.GUARD_R then guarded = true; break end
                    end
                    if not guarded then
                        local s = w * c.value / (Dist(cx, cz, rec.x, rec.z) + 500)
                        if rec.uid == sq.target then s = s * C.STICKY end
                        if C.ROAM and RoamMult(sq, frame, rec.x, rec.z) < 1 then s = nil end   -- ROAM: a worn-out / answered area is skipped (GO finds new ground)
                        local apart = s ~= nil
                        for _, t in ipairs(picks) do
                            if t.uid == rec.uid or Dist(rec.x, rec.z, t.x, t.z) < C.SPREAD_R then apart = false; break end
                        end
                        if s and ((apart and (not bs or s > bs)) or (not bsAny or s > bsAny)) then
                            if #SafeRing(zones, blasts, rec.x, rec.z, fireR) > 0 then        -- (the ring test last: the costly part)
                                if apart and (not bs or s > bs) then best, bs = rec, s end
                                if not bsAny or s > bsAny then bestAny, bsAny = rec, s end
                            end
                        end
                    end
                end
            end
            -- nothing apart from the other squads' targets: the first squad takes the overall best, the others go to their own spot round the
            -- base (GO below) and find new targets there (game 2026-12-14: the fallback had all four squads on one mex at 4:03)
            if not best and #picks == 0 and not C.ROAM then best = bestAny end
            if best then
                tid, tx, tz = best.uid, best.x, best.z
                mode, why = "raid", string.format("%s %d at %d,%d", (UnitDefs[best.defID] or {}).name or "?", best.uid, best.x, best.z)
            end
        end
        if tid then
            -- every unit to its own safe spot round the target, SET_TARGET on it (never ATTACK)
            local assign = Spread(list, SafeRing(zones, blasts, tx, tz, fireR))
            for _, u in ipairs(list) do
                local p = assign and assign[u.uid]
                if p then Move(frame, u.uid, p.x, p.z)
                else   -- (FIGHT with no safe ring spot: hold off at range on our side of it)
                    local ux, uz = u.x - tx, u.z - tz
                    local d = math.max(1, math.sqrt(ux * ux + uz * uz))
                    Move(frame, u.uid, tx + ux / d * fireR, tz + uz / d * fireR)
                end
                if Spring.GetUnitPosition(tid) then SetTarget(u.uid, tid) end
            end
            picks[#picks + 1] = { x = tx, z = tz, uid = tid }
            if C.ROAM and mode == "raid" then RoamNote(sq, frame, tx, tz) end
            sq.go = nil
        else
            -- 4 GO: nothing known to raid -- a safe spot by the enemy start, each squad on its own side of it
            local fx, fz = MM.Foe()
            local spots = {}
            local src = MM.FoeSource and MM.FoeSource()
            local searchC = C.SEARCH and (src == "start_box" or src == "mirror") and SearchTarget(sq, cx, cz)
            if searchC then
                if sq.searchC ~= searchC then
                    sq.searchC = searchC
                    Log(frame, "squad %d searches their start box: cell %d,%d", sq.id, searchC.x, searchC.z)
                end
                for i, u in ipairs(list) do Move(frame, u.uid, searchC.x + (i - 1) * 60, searchC.z) end
                mode, why = "search", string.format("start box cell %d,%d", searchC.x, searchC.z)
            elseif C.ROAM then
                -- the kept spot until reached (or unsafe), then the safe spot farthest from what was seen / answered
                if sq.go and (Dist(cx, cz, sq.go.x, sq.go.z) < 300 or not Safe(zones, blasts, sq.go.x, sq.go.z)) then
                    if Dist(cx, cz, sq.go.x, sq.go.z) < 300 then RoamNote(sq, frame, sq.go.x, sq.go.z) end
                    sq.go = nil
                end
                if not sq.go then
                    local bs
                    for _, k in ipairs({ 1, 2, 3, 4, 5 }) do
                        for _, p in ipairs(SafeRing(zones, blasts, fx, fz, 500 * k)) do
                            -- (games 150555 / 150620: uncapped freshness and only the squad distance sent the first squad to the middle of the map,
                            -- 1 raid in two games) fresh up to 1500 counts; nearer their start is better (their eco is there), then nearer us
                            local sc = math.min(1500, RoamFresh(frame, p.x, p.z)) - 0.3 * Dist(fx, fz, p.x, p.z) - 0.1 * Dist(cx, cz, p.x, p.z)
                            for _, t in ipairs(picks) do if Dist(p.x, p.z, t.x, t.z) < C.SPREAD_R * 2 then sc = sc - 1000 end end
                            if not bs or sc > bs then sq.go, bs = { x = p.x, z = p.z }, sc end
                        end
                    end
                    if sq.go then Log(frame, "squad %d roams to new ground %d,%d (%.0f from anything seen)", sq.id, sq.go.x, sq.go.z, RoamFresh(frame, sq.go.x, sq.go.z)) end
                end
                if sq.go then spots = { sq.go }; picks[#picks + 1] = { x = sq.go.x, z = sq.go.z } end
            else
            for _, k in ipairs({ 1, 2, 3, 4, 6 }) do
                spots = SafeRing(zones, blasts, fx, fz, 500 * k)
                if #spots > 0 then break end
            end
            end
            if searchC then
                -- (moved above)
            elseif C.ROAM and #spots > 0 then
                for i, u in ipairs(list) do Move(frame, u.uid, spots[1].x + (i - 1) * 60, spots[1].z) end
            elseif #spots > 0 then
                local p = spots[((sq.id - 1) * 7) % #spots + 1]      -- (squads spread round the ring)
                for i, u in ipairs(list) do Move(frame, u.uid, p.x + (i - 1) * 60, p.z) end
            end
            for _, u in ipairs(list) do SetTarget(u.uid, nil) end
            if not searchC then
                mode, why = "go", (C.ROAM and sq.go) and string.format("new ground %d,%d", sq.go.x, sq.go.z) or "enemy start"
            end
        end
    end
    -- PLAN LEAD: far from where the squad goes, the fast units keep just ahead of the lead units instead of arriving alone
    if sq.lead and (sq.leadN or 0) > 0 and mode ~= "evade" then
        local gx, gz = tx, tz
        if not gx then gx, gz = MM.Foe() end
        local d = gx and Dist(cx, cz, gx, gz) or 0
        if d > C.ESCORT_FAR then
            local dx, dz, k = (gx - cx) / d, (gz - cz) / d, 0
            for _, u in ipairs(list) do
                if u.d ~= sq.lead then
                    k = k + 1
                    local side = (k % 2 == 0 and 1 or -1) * math.floor((k + 1) / 2) * 50
                    Move(frame, u.uid, cx + dx * C.ESCORT_AHEAD - dz * side, cz + dz * C.ESCORT_AHEAD + dx * side)
                end
            end
        end
    end
    -- a unit standing in a danger zone or a death blast steps out of it (whatever its squad does)
    for _, u in ipairs(list) do
        local dz, zn = Depth(zones, u.x, u.z)
        local db, bn = Depth(blasts, u.x, u.z)
        local z = (dz > 0 and zn) or (db > 0 and bn) or nil
        if z then
            local ux, uz = u.x - z.x, u.z - z.z
            local d = math.max(1, math.sqrt(ux * ux + uz * uz))
            Move(frame, u.uid, z.x + ux / d * (z.r + 60), z.z + uz / d * (z.r + 60))
        end
    end
    if mode ~= sq.mode or ((mode == "raid" or mode == "fight") and tid ~= sq.target) then
        Log(frame, "squad %d %s (%d units): %s", sq.id, mode or "-", #list, why or "")
    end
    sq.mode, sq.target = mode, tid
end

-- GUARD CATCH (user 2026-12-24: "You don't want to chase units that are faster then the unit chascing unless there are shuriken on the way"; game chase1: 53 of 99 guards never
-- in range): a guard with no way to get the raider into range (defence/sent.lua Verdict) is not sent, one without for 4 s is let go for 20 s
local GC = {}
local FG                              -- GUARD.FLANK: defence/flank_guard.lua
local function CannotCatch(frame, uid, d, x, z, T, sent)
    if not (C.GUARD.CATCH and ARMY and ARMY.EachDuty) then return false end
    GC.v = GC.v or VFS.Include("LuaUI/Widgets/bar_framework/defence/sent.lua").New{ ARMY = ARMY }
    GC.no, GC.till = GC.no or {}, GC.till or {}
    if GC.f ~= frame or GC.uid ~= T.uid then
        local vx, _, vz = Spring.GetUnitVelocity(T.uid)
        if not vx then vx, vz = 0, 0; GC.blind = true else vx, vz = vx * 30, vz * 30; GC.blind = false end
        local hx, hz = MM.Base()
        local sp = math.sqrt(vx * vx + vz * vz)
        GC.f, GC.uid = frame, T.uid
        GC.t = { id = T.uid, x = T.x, z = T.z, vx = vx, vz = vz, speed = sp, ex = hx, ez = hz, ids = { T.uid }, closing = vx * (hx - T.x) + vz * (hz - T.z),
                 tThreat = MM.BaseDist(T.x, T.z) / math.max(20, sp) }
    end
    if (GC.till[uid] or 0) > frame then return true end
    if GC.blind or GC.v.Verdict({ uid = uid, defID = d, x = x, z = z, sp = math.max(1, UnitDefs[d].speed or 60) }, GC.t, frame) then GC.no[uid] = nil; return false end
    if not sent then return true end
    GC.no[uid] = GC.no[uid] or frame
    if frame - GC.no[uid] < 120 then return false end
    GC.no[uid], GC.till[uid] = nil, frame + 600
    return true
end

-- GUARD: see CFG
local function GuardStep(frame)
    local g = C.GUARD
    local was, mode0 = guards.units, guards.mode
    guards.units, guards.mode, guards.target = {}, nil, nil
    if frame > g.UNTIL_S * 30 then FG = nil; return end
    if g.FLANK then
        if not FG then
            FG = VFS.Include("LuaUI/Widgets/bar_framework/defence/flank_guard.lua").New({ C = C, EI = EI, MM = MM, Dist = Dist, Need = Need, HpFrac = HpFrac, FightStep = FightStep, Move = Move, Awake = Awake,
                SetTarget = SetTarget, Log = Log, squads = squads, LEADS = LEADS, WAR = function() return VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG) end }, g.FLANK)
        end
        FG.Step(frame, PG)
        for uid in pairs(FG.units) do guards.units[uid] = true end
    end
    local hx, hz = MM.Base()
    local fx, fz = MM.Foe()
    if not (hx and fx) then return end
    local L = Dist(hx, hz, fx, fz)
    local core = type(g.FLANK) == "table" and g.FLANK.RING and MM.BaseRadius() + g.FLANK.RING      -- (#319: only what is near the base, only by what is near it)
    local foes, T = {}, nil
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.mobile and c.hitsGnd and not c.scout and not c.aaOnly and not c.commander and not (UnitDefs[rec.defID] or {}).canFly and frame - rec.frame <= C.FRESH then
            local d = Dist(rec.x, rec.z, hx, hz)
            if d <= (core and math.min(core, g.HALF * L) or g.HALF * L) and not (FG and FG.claimed[rec.uid]) then
                foes[#foes + 1] = rec
                if not T or d < T.d then T = { d = d, x = rec.x, z = rec.z, uid = rec.uid, def = rec.defID } end
            end
        end
    end
    if not T then
        if mode0 then Log(frame, "guard: nothing on our half any more"); for uid in pairs(was) do if not guards.units[uid] then SetTarget(uid, nil) end end end
        return
    end
    -- (game plan1, 5:45-6:21: the nearest one out of sight for a moment turned the fight back into a retreat, and six Blitz drove past 16 of ours into the base): the
    -- nearest one IN SIGHT beside it is the target then
    if not Spring.GetUnitPosition(T.uid) then
        local b
        for _, r in ipairs(foes) do
            if Spring.GetUnitPosition(r.uid) and Dist(r.x, r.z, T.x, T.z) <= g.JOIN_R then
                local d = Dist(r.x, r.z, hx, hz)
                if not b or d < b.d then b = { d = d, x = r.x, z = r.z, uid = r.uid, def = r.defID } end
            end
        end
        T = b or T
    end
    local need, n = 0, 0
    for _, r in ipairs(foes) do if Dist(r.x, r.z, T.x, T.z) <= g.JOIN_R then need, n = need + Need(r.defID), n + 1 end end
    local pool, fast = {}, 0
    local inside = g.STAY_S and MM.BaseDist(T.x, T.z) <= g.EDGE
    for _, sq in ipairs(squads) do
        if not sq.find and not sq.via and not sq.flood and sq.play ~= "follow" then
            for uid in pairs(sq.units) do
                local x, _, z = Spring.GetUnitPosition(uid)
                if FG and FG.units[uid] then x = nil end                 -- (on a raid that goes round)
                if x and core and Dist(x, z, hx, hz) > core + 300 then x = nil end
                local d = x and Spring.GetUnitDefID(uid)
                local late = false
                if d and PG then                                     -- (user, a replay: "units ... are sent back but by the time they get back the fight will be over")
                    local v, tv = UnitDefs[d].speed or 60, (UnitDefs[T.def] or {}).speed or 60
                    -- (games grp1 / grp1n: 77 of 97 and 120 of 157 sent never fired: scouts pulled off their raids, and others swapped as the nearest raider changed)
                    late = PG.inBody[uid] or PG.Out(uid) or v >= 120 and Dist(x, z, T.x, T.z) > 900 or not was[uid] and Dist(x, z, hx, hz) > T.d and math.max(0, Dist(x, z, T.x, T.z) - 300) / v > math.max(0, MM.BaseDist(T.x, T.z)) / tv
                end
                if inside and d and PG and not (PG.inBody[uid] or PG.Out(uid)) and (UnitDefs[d].speed or 60) < 120 then
                    late = math.max(0, Dist(x, z, T.x, T.z) - 300) / math.max(1, UnitDefs[d].speed or 60) > g.STAY_S
                elseif d and not late and CannotCatch(frame, uid, d, x, z, T, was[uid]) then late = true end
                if d and not late and not Spring.GetUnitIsBeingBuilt(uid) then
                    local sc = (UnitDefs[d].speed or 0) >= 120
                    if sc then fast = fast + 1 end
                    pool[#pool + 1] = { uid = uid, x = x, z = z, d = d, sc = sc, k = Dist(x, z, T.x, T.z) * (was[uid] and (PG and 0.3 or 0.6) or 1) }
                    if not sc then guards.lead = d end
                end
            end
        end
    end
    table.sort(pool, function(p, q) if p.k ~= q.k then return p.k < q.k end return p.uid < q.uid end)
    local have, here, list = 0, 0, {}
    fast = fast - g.KEEP_OUT
    for _, u in ipairs(pool) do
        if have >= g.OVER * need then break end
        if not u.sc or fast > 0 then
            if u.sc then fast = fast - 1 end
            local v = Need(u.d) * HpFrac(u.uid)
            have = have + v
            if Dist(u.x, u.z, T.x, T.z) <= g.JOIN_R then here = here + v end
            guards.units[u.uid] = true
            list[#list + 1] = u
        end
    end
    for uid in pairs(was) do if not guards.units[uid] then SetTarget(uid, nil) end end
    if #list == 0 then return end
    local edge = MM.BaseDist(T.x, T.z)
    local fight = Spring.GetUnitPosition(T.uid) and here > 0 and (here >= need * (mode0 == "fight" and g.KEEP or g.START) or edge <= g.EDGE)
    guards.mode = fight and "fight" or "meet"
    if guards.mode ~= mode0 then
        Log(frame, "guard %s: %d enemies worth %.0f, the first at %.0f,%.0f (%.0f from our buildings), %d of ours worth %.0f, %.0f of it there", guards.mode, n, need, T.x, T.z, edge, #list, have, here)
    end
    if fight then guards.target = T.uid; FightStep(frame, guards, list); return end
    local ux, uz = (hx - T.x) / math.max(1, T.d), (hz - T.z) / math.max(1, T.d)
    for i, u in ipairs(list) do
        local side = (i - (#list + 1) / 2) * 45
        local back = math.min(T.d, g.HOLD + (u.sc and 60 or 0))
        Move(frame, u.uid, T.x + ux * back - uz * side, T.z + uz * back + ux * side)
        SetTarget(u.uid, nil)
    end
end

-- MICRO MERGE: the finders that are left join the lead squad when it comes near
local function Merge(frame)
    local L
    for _, sq in ipairs(squads) do if sq.lead then L = sq end end
    if not L then return end
    local _, lx, lz = Members(L)
    if not lx or (L.leadN or 0) == 0 then return end
    for _, sq in ipairs(squads) do
        if sq ~= L and not sq.find then
            for uid in pairs(sq.units) do
                local x, _, z = Spring.GetUnitPosition(uid)
                if x and Dist(x, z, lx, lz) <= (C.MICRO.MERGE or 1200) then
                    sq.units[uid] = nil
                    L.units[uid], squadOf[uid] = true, L
                    Log(frame, "unit %d of squad %d joins squad %d", uid, sq.id, L.id)
                end
            end
        end
    end
end

-- who was sent to meet a raid and never came within range of any of it (user 2026-12-23: "Have a track for units that were sent to defend a raid but never got within range")
local sent, sentN, sentNever, sentM, sentS = {}, 0, 0, 0, 0
local function GuardTrack(frame)
    for uid in pairs(guards.units) do
        if not sent[uid] then sent[uid] = { f = frame }; sentN = sentN + 1 end
        local s, x, _, z = sent[uid], Spring.GetUnitPosition(uid)
        s.d = Spring.GetUnitDefID(uid) or s.d
        if x and not s.hit then
            for _, rec in ipairs(EI.ArmedRecords()) do
                if rec.c.mobile and frame - rec.frame <= 60 and Dist(x, z, rec.x, rec.z) <= (rangeOf[s.d] or S.range) + 60 then s.hit = true; break end
            end
        end
    end
    for uid, s in pairs(sent) do
        if not guards.units[uid] then
            if frame - s.f < 150 then sentN = sentN - 1                   -- (under 5 s: no way made, not counted)
            elseif not s.hit then sentNever = sentNever + 1; sentS = sentS + (frame - s.f) / 30; sentM = sentM + ((UnitDefs[s.d or -1] or {}).metalCost or 0) end
            sent[uid] = nil
        end
    end
    if frame % 1800 < C.EVERY and sentN > 0 then Log(frame, "guard sent %d times so far, %d of them never in range of a raider (%.0f metal, %.0f unit-seconds)", sentN, sentNever, sentM, sentS) end
end

-- the person took this one (human_takeover.lua): out of its squad and the guards, no loss noted -> its squad.  Rejoin: handed back, into the same squad, else a loose group
function M.Let(uid)
    if guards.units then guards.units[uid] = nil end
    local sq = squadOf[uid]
    if not sq then return end
    sq.units[uid], squadOf[uid], setT[uid] = nil, nil, nil; M.Forget(uid)
    if ARMY.Unreserve then ARMY.Unreserve(uid) end
    return sq
end
function M.Rejoin(uid, sq)
    if sq and squads[sq.id] == sq and not sq.flood then sq.units[uid], squadOf[uid] = true, sq
    elseif C.TOUR then M.Loose(uid)
    else return false end
    ARMY.Reserve(uid, "EARLY_PAIR")
    return true
end

-- every unit this module holds: { [uid] = defID } (COUNT: unit_runtime counts them as army; the rez bots' "near our army")
function M.Units()
    local out = {}
    if not C.COUNT then return out end
    for uid in pairs(squadOf) do out[uid] = Spring.GetUnitDefID(uid) end
    for uid in pairs(guards.units or {}) do out[uid] = Spring.GetUnitDefID(uid) end
    return out
end
function M.Tracks() return FG and FG.Known() or {} end      -- the raiders we know of (raid_watch.lua)
function M.Body() if PG then return PG.Body() end end
function M.Main() if PG and PG.Main then return PG.Main() end end      -- (contest.Main's shape: what the Banishers stand behind)

-- sub-step timing under unit_runtime's profiler (WG.MetalBotProf, only while it is on): "ep/<part>" tags
local function T(tag, fn, ...)
    local P = WG and WG.MetalBotProf
    if not P then return fn(...) end
    local t0, m0 = P.Begin()
    local a, b, c = fn(...)
    P.End("ep/" .. tag, t0, m0)
    return a, b, c
end
function M.FoeDead(uid) if PG and PG.FoeDead then PG.FoeDead(uid) end end
function M.Step(frame)
    if PG and PG.Maps and EI and MM and MM.Ready() then T("maps", PG.Maps, frame) end
    if C.DODGE and frame % (C.DODGE.EVERY or 6) == 0 and next(squadOf) and EI and MM and MM.Ready() then T("dodge", DodgeStep, frame) end
    if C.MICRO and frame % C.EVERY ~= 0 and frame % (C.MICRO.EVERY or 6) == 0 and MM and MM.Ready() then      -- fight orders between the decisions
        for _, sq in ipairs(squads) do
            if sq.mode == "fight" and sq.target then
                local list = Members(sq)
                if list then T("fight", FightStep, frame, sq, list) end
            end
        end
        if PG then T("group_fight", PG.Fights, frame) end
        if FG then FG.Fights(frame, function(uid) return guards.units[uid] end) end
        if guards.mode == "fight" and guards.target then
            local list = Members(guards)
            if list and FG then for i = #list, 1, -1 do if FG.units[list[i].uid] then table.remove(list, i) end end if #list == 0 then list = nil end end
            if list then FightStep(frame, guards, list) end
        end
    end
    if C.PLAYS and frame % 30 == 0 and EI and MM and MM.Ready() then PlayStep(frame) end
    if frame % C.EVERY ~= 0 or not next(squadOf) or not (EI and MM and MM.Ready()) then return end
    if C.MICRO and not C.TOUR then Merge(frame) end
    local zones, blasts = T("zones", Zones, frame, S.unitValue * C.SQUAD_N)
    detourZones = zones
    local fresh = {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        if rec.c.mobile and not rec.c.scout and frame - rec.frame <= C.FRESH then fresh[#fresh + 1] = rec end
    end
    if C.SEARCH then SearchMark() end
    if C.GUARD and C.MICRO then T("guard", GuardStep, frame); GuardTrack(frame) end
    if C.GROUP and C.MICRO and C.TOUR and not PG then
        PG = VFS.Include("LuaUI/Widgets/bar_framework/gator_group.lua").New({ C = C, EI = EI, MM = MM, Dist = Dist, Need = Need, HpFrac = HpFrac, Weigh = Weigh, FightStep = FightStep, Move = Move,
            SetTarget = SetTarget, SafeRing = SafeRing, Spread = Spread, TargetWeight = TargetWeight, Ring = Ring, Log = Log, squads = squads, squadOf = squadOf, guards = guards, LEADS = LEADS, Outranges = Outranges, Awake = Awake, Stunned = Stunned, Soft = Soft, Way = function() return OWAY end }, C.GROUP)
    end
    if C.GROUP and C.MICRO and C.TOUR and (C.FOLLOW or C.NANOS) then
        OWAY = OWAY or VFS.Include("LuaUI/Widgets/bar_framework/open_way.lua").New({ EI = EI, Need = Need, allyID = allyID })
        T("open_way", OWAY.Look, frame)
    end
    if C.FOLLOW and PG and not PF then
        PF = VFS.Include("LuaUI/Widgets/bar_framework/follow_path.lua").New({ C = C, EI = EI, Dist = Dist, Need = Need, HpFrac = HpFrac, SafeRing = SafeRing, Spread = Spread, Move = Move, SetTarget = SetTarget, TargetWeight = TargetWeight, Soft = Soft, OWAY = OWAY, Log = Log,
            squads = squads, squadOf = squadOf, guards = guards, LEADS = LEADS }, PG, C.FOLLOW)
    end
    if PG then T("group", PG.Step, frame, zones, blasts) end
    if PF then T("follow", PF.Step, frame, zones, blasts) end
    local picks = {}       -- the targets squads have picked this tick (the next squads spread away from them)
    for _, sq in ipairs(squads) do T(sq.flood and "flood" or "squad", StepSquad, frame, sq, zones, blasts, fresh, picks) end
    -- WAR (war_state.lua, off: nothing happens): where the scout squads look and where a play goes, for everybody else
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    if W.On() then
        for _, sq in ipairs(squads) do
            if next(sq.units) and (sq.play or not (PG and sq.lead)) then
                local x, z, n, v, sp, units = 0, 0, 0, 0, nil, {}
                for uid in pairs(sq.units) do
                    local ux, _, uz = Spring.GetUnitPosition(uid)
                    local d = ux and UnitDefs[Spring.GetUnitDefID(uid) or -1]
                    if d then x, z, n, v, units[uid] = x + ux, z + uz, n + 1, v + (d.metalCost or 0) + (d.energyCost or 0) / 70, true; if not sp or (d.speed or 60) < sp then sp = d.speed end end
                end
                if n > 0 then
                    x, z = x / n, z / n
                    local at = sq.aim or { x = x, z = z }
                    W.Post((sq.play and "play:" or "scouts:") .. sq.id, { owner = "early_pair", strike = sq.play ~= nil, domain = sq.play and "ground" or "eyes", phase = "go", x = x, z = z, tx = at.x, tz = at.z,
                        value = sq.play and v or 0, speed = sp, units = units }, frame)
                end
            end
        end
    end
end

return M
