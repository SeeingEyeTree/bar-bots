-- bar_framework/macro_runtime.lua
-- The macro controller (RAID_BOT's, moved here on 2026-10-16): build the line (commander starter + one builder per lane), queue the
-- line's cons, hand over to line_transition (air lab, mex grids, energy, spine), run the strategy (stances + hooks) and the
-- commander's safety.  Callbacks are added to the widget passed in; WG is passed in too (see lab_rules.lua for why).
--
-- A bot's macro_controller.lua is the widget's GetInfo plus
--     local MACRO = VFS.Include("LuaUI/Widgets/bar_framework/macro_runtime.lua")
--     MACRO.Install(widget, WG, { <overrides of M.DEFAULTS> })
--
-- Configuration (K overrides M.DEFAULTS key by key; `false` switches a stance off, nil means "absent"):
--   NAME          bot name for log rows / the line_transition label
--   LT_PRESETS    line_transition preset groups (bar_framework/presets/line_transition.lua), LT_CFG: options on top of them
--   STANCE, HOLD_STANCE, LATE_STANCE, INCOME_SWITCH, BURST_SWITCH, PLAN, MIX, SHARE, MATCH   the strategy (stances + game_plan / cap_switch / income_switch / income_mix hooks)
--   CON_HOLD_VALUE   a live ground raid worth this holds new air/T2 con orders; absent/false = no hold
--   SPINE, SPINE_CFG   the slot spine on/off and its overrides
--   the line/con/commander timings listed in M.DEFAULTS below
-- Not configurable yet: the strategy wiring assumes RAID_BOT's shape (cap_switch -> game_plan chain, income_mix weights); a
-- bot with another hook set (DRAGON_ECO's income_switch, the metal sink, the line-con hand-over) needs hooks added here.

local M = {}

local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")   -- unit roles per faction (C4)
M.DEFAULTS = {
    MAX_CONS            = 3,         -- one per lane besides the commander's
    -- Con #n (n = 2, 3) is queued once CON_GAP[n] frames have passed since the previous con came out AND any of:
    CON_GAP             = { [2] = 20 * 30, [3] = 20 * 30 },
    CON_INCOME          = { [2] = 20, [3] = 30 },   -- metal income (m/s) that queues con #n
    CON_BANK_TRIGGER    = 130,       -- metal in the bank
    CON_FALLBACK_FRAMES = 45 * 30,   -- frames after the previous con came out (no other condition needed)
    CON1_RELEASE_WAIT   = 20 * 30,   -- frames con #1 may finish a starter item first
    -- (2026-11-27, opener study from the slimegirl G4 replay: "1 wind, lab, cons on repeat"; knowledge/sessions/opener_2026-11-27.md)
    -- A starter blueprint with no nano: con #1 takes its lane (2) as soon as it is out (there is no starter nano for it to build).
    CMDR_HELP_CON1      = true,      -- the commander guards the lab for con #1 once the starter is placed; false = straight to its lane
    -- CMDR_ASSIST_LAB (nil = off): the commander leaves its lane and guards the starter lab (cons faster) while BOTH resources are in surplus:
    -- (income + bank / TAU) / pull >= ON for metal and energy (smoothed); back to its lane when either falls under OFF, after MIN_S at least.
    -- Only before UNTIL (frame) and while the starter lab stands and makes cons.  { ON = 1.1, OFF = 0.9, TAU = 60, MIN_S = 10, UNTIL = 6 * 60 * 30 }
    CMDR_ASSIST_LAB     = nil,
    LINE_WIND_RULE      = nil,
    LINE_WIND_SPILL_STORE = nil,     -- "tandem" + LINE_WIND_SPILL: the spill rule only with more energy storage than this (nil = any)
    LINE_WIND_SPILL     = nil,       -- "tandem": no wind while the energy bank is over this fraction and income is above pull (energy spilling: 2026-12-20, FIELDS eco_sim 2-3k e/s wasted at 12-14 min, the bank/TAU term made a 10k metal bank look like metal income); nil = off
    LINE_WIND_FLOAT     = nil,       -- "tandem": { S, TAU, FROM }: over S s of metal income banked (from frame FROM) both banks count over TAU s: wind while metal floats
    LINE_WIND_TAU       = nil,       -- "tandem": the bank counts as income spread over this many s (nil = line_crew's 60)       -- "tandem": the line's mex / wind choice by supply over pull (line_crew LC.WIND_RULE); nil = the bank-fraction rule
    STARTER_LAB_HIGH    = false,     -- the starter bot lab at HIGH builder priority (its cons are not starved first when the bank runs dry)
    EARLY_GRUNTS        = 2,         -- user 2026-10-26: an enemy unit / radar blip seen before EARLY_GRUNTS_BY: the starter bot lab makes this many Grunts first (0 = off)
    EARLY_GRUNTS_BY     = 4 * 60 * 30,
    EARLY_GRUNTS_MAX    = 8,         -- user 2026-10-26
    EARLY_GRUNT_RATIO   = 0.5,       -- Grunts worth this share of the enemy value seen (same as lab_rules' DEFENDER_ENEMY_RATIO)
    EARLY_BLIP_VALUE    = 50,        -- a radar blip with no unit type counts this much
    EARLY_GRUNT         = ROLES.Get("grunt"),
    EARLY_SCOUTS        = false,     -- needs-opener (2026-11-29): { after = n, unit = "corfav", n = 2 }: once con #after is out, the starter lab makes n of
                                     -- `unit` ahead of its next con (the vehicle-lab opener's 2 Rascals; once per game)
                                     -- 2026-12-14 (CORE_v5's Grunts): `every` (frames) = n more each `every` after the first, until frame `till`
    -- STARTER_ARMY (user 2026-12-22: "making 1 gator that just defends the edge of the bp where it is going up", "the first lab should be makeing gators
    -- once the eco is going"): the starter lab makes UNIT.  GUARD_INC = incomes: with the k-th reached, k guards are kept alive (ahead of the queue; the
    -- unit side's EDGE_GUARD takes them) until GUARD_UNTIL.  From GO_INC on it also makes UNIT behind its cons, at SHARE of the metal income.
    STARTER_ARMY        = false,     -- { UNIT = "corgator", GUARD_INC = { 55, 110, 170, 230 }, GUARD_UNTIL = 12 * 60 * 30, GO_INC = 150, SHARE = 0.15 }
    -- OPENING_PACK (user 2026-12-22: "6 rascles then the 4 gators then the next ten scouts ... Then drop the air lab and make 2 bombers. After that the
    -- bot can do the normal plan"): the starter lab makes LIST in this order from con #AFTER on, one con let in per PER_CON pack units (99 = none until
    -- it is done).  The line's air lab waits for the pack (at most until WAIT_UNTIL) and then goes down whatever VP_MIN_INC says; the first air lab
    -- makes AIR.N x AIR.UNIT before anything else.  STARTER_ARMY starts after the pack.
    BAND_HIGH           = false,     -- {} (user 2026-12-24): the band nanos build at HIGH priority unless we are outmatched (bar_framework/band_high.lua)
    MATCH_FIRST         = false,     -- {} (user 2026-12-23): match the scouted ground army before the T2 lab, options in bar_framework/match_first.lua
    OPENING_PACK        = false,     -- { LIST = { { "corfav", 6 }, { "corgator", 4 }, { "corfav", 10 } }, AFTER = 3, PER_CON = 4, WAIT_UNTIL = 7 * 60 * 30, AIR = { UNIT = "corshad", N = 2 } }
    CMDR_RADAR          = ROLES.Get("radar"), -- user 2026-10-26: the commander builds a radar beside the base once CMDR_RADAR_NANOS nanos stand (early warning); false = none
    CMDR_RADAR_NANOS    = 2,
    CMDR_RADAR_EVERY    = false,     -- (2026-12-16) { DIST, MAX }: more radars along the commander's lane (see UpdateCommander...)
    NANOS_HELPED        = 2,         -- the commander helps con #1 while it places nanos, until this many stand
    NANO_U              = 0.8,       -- both resources under this utilisation -> con #1 builds a nano
    WIND_U              = 1.0,       -- wind instead of mex only when energy utilisation is above this
    FLOAT_FRAC          = 0.25,      -- bank / storage that counts as floating...
    FLOAT_FRAMES        = 10 * 30,   -- ...when held this long
    LOG_EVERY           = 450,
    SPINE               = true,      -- vehicle lab + the spine (army); false = the economy-only bot
    STANCE              = "raid_open",     -- RAID_BOT: stances/<name>.lua, the opening game plan (raid)
    HOLD_STANCE         = "hold",          -- RAID_BOT: the game plan after bad trades (strategy_hooks.game_plan); nil = never
    LATE_STANCE         = "raid_late",     -- stance taken once the unit cap is filling (strategy_hooks.cap_switch): most value per unit slot; nil = never
    INCOME_SWITCH2      = nil,             -- a second, higher income switch { to, income, hold_s }: it wins over INCOME_SWITCH once it holds (T1 -> T2 -> a third stance)
    BURST_SWITCH        = nil,             -- { to, back, income = 250, hold_s = 20, spend, burst_s = 240, minute }: once income holds, stance `to` until `spend` metal went into the army (at most burst_s), then `back` for good (strategy_hooks.burst_switch; after the income switches in the chain)
    INCOME_SWITCH       = nil,             -- { to = "<stance>", income = 1100, hold_s = 20 }: take that stance once smoothed metal income holds (strategy_hooks.income_switch); e.g. a T1 stance -> a T2 stance
    PLAN                = {},              -- strategy_hooks.game_plan options (hold_ratio, trade_ratio, min_lost, ...)
    MIX                 = {},              -- strategy_hooks.income_mix options (lo, hi, mass_lo, ...)
    CON_HOLD_VALUE      = 800,             -- a live ground raid worth at least this holds new air/T2 con orders
    CON_HOLD_S          = false,           -- ... for at most this many seconds; raids under 60 s apart are one (2026-12-24, #241: raided from 8:00 on, 10 air cons against 31 and no growth to 20:00; user: "cut eco for at most a minute")
    LATE_CAP_FRAC       = 0.75,        -- ... cap share at which it is taken (not before LATE_MINUTE)
    LATE_MINUTE         = 12,
    LINE_UNTIL          = nil,       -- frame (2026-12-20, STACK_LINE, user: "Try and get the first 5 min even"): NEEDS' line opening until then; from it the
                                     -- line's cons (not the commander) go to the con broker (the nano-column block's jobs), new cons too, and the starter
                                     -- lab makes a con only while every ground con is busy (LINE_UNTIL_MAX_CONS at most).  nil = the line for good
    LINE_UNTIL_MAX_CONS = nil,
    LINE_UNTIL_GRADUAL  = nil,       -- true: at LINE_UNTIL only new cons go to the broker; a line con follows once its lane has nothing free
    ARMY_SHARE_FIXED    = nil,       -- a number 0..1: the army share is ALWAYS this (pure-economy tests: 0 = no army); nil = the share machine / hooks
    SHARE               = {},        -- strategy_hooks.v16_share / match_enemy options (start, floor, hold, ratio, ...)
    CAP_T1_FRAC         = 0.6,       -- user 2026-10-25: from this unit-cap fill the stances' T1 combat units are dropped (strategy.lua CapFiltered:
                                     -- room for Tigers / Demons / eco instead of hundreds of Grunts); false = never
    ENERGY_FIRST        = nil,       -- (nil = off) { ON = 0.1, OFF = 0.35, N = 20 }: with energy under ON of its storage the nanos on power plants build HIGH until it is over OFF (EnergyFirst)
    NUKE                = nil,       -- (nil = off) { INC = 600, VIEW = 0.6, CLEAR_S = 45, INC2 = 1500 } (questions #113): nuke silos while the scouted enemy base has no anti-nuke
    ECO_CUT             = nil,       -- (nil = off) { MAX_S = 60, SHARE = 0.45, REST = 3 } (user 2026-12-23: "you almost never want to stop scaling ... deal with it while scaling. I would say
                                     -- you can cut eco for a most a minute"): a share above SHARE lasts MAX_S seconds in all, then the army gets SHARE while the attack goes on; every
                                     -- REST seconds at or under SHARE give one second of cut back, and after a full cut none is given until all of it is back
    ARMY_SHARE_MAX      = nil,       -- (nil = off) user 2026-10-29: the army share never goes above this (0.8 = at least 20% of spend stays eco), whatever the machine,
                                     -- the air-rush rule or a stance plan.share say; a person's share (MANUAL_STANCES) is not capped
    AIR_RUSH_SHARE      = 1.0,       -- user 2026-10-25: the army share while a large air raid is on (mb.airRaid.rush, unit_runtime): all of income
                                     -- into the AA the labs are rushing; false = no lift
    LINE_NANO_CAP       = nil,       -- { max = n, untilF = frame }: at most n nanos on the line before that frame (CORE_6K); nil = no cap
    LANE_MAX_K          = nil,       -- { [lane] = last column built } shrinks the line (CORE_6K); nil = the full line
    SCALE_ROWS          = false,     -- CORE_ROWS: no fixed lane count -- a con with no free lane makes a new row (two halves running east / west from the middle of the line, line_crew LC.GrowRow); rows stop at the map edge or ROW_UNIT_FRAC of the unit cap
    PLACER_TEAM_BUILD   = nil,       -- (user 2026-12-15: "have ~3 build the same one") blueprint_placer TEAM_BUILD: builders per frame in a distributed session before a new item
    NANO_LAB_REPAIR     = false,     -- (user 2026-12-15) nano_broker LAB_REPAIR: a nano "guarding" a lab repairs the unit it is building instead (free between units)
    LANE_EXTEND         = false,     -- (user 2026-12-15) a done lane grows a continuation past its end (line_crew LC.EXTEND; { COLS = n }); with LANE_MOVE_ON its con takes it
    LINE_QUEUE2         = false,     -- (user 2026-12-15) a line con queues its next mex / wind behind the frame it builds (line_crew LC.QUEUE2): no order round trip between items
    LANE_MOVE_ON        = false,     -- (user 2026-12-15) a line con whose lane is done starts the nearest free lane / a new row (line_crew LC.MOVE_ON); guards only when none is left
    HELP_LANES          = false,     -- a line builder whose lane is done guards a builder on a lane still being built (line_crew LC.HELP_LANES)
    ROW_BOTH            = true,      -- SCALE_ROWS: false = each row is ONE lane running east (ROW_COLS columns); true = two halves, east and west
    ROW_MAX             = nil,       -- SCALE_ROWS: most rows made (nil = until the map edge / unit cap)
    ROW_CONS            = 3,         -- builders on each half of a grown row
    ROW_COLS            = 16,        -- columns in each half of a grown row
    ROW_FAN             = false,     -- SCALE_ROWS (user 2026-11-21): rows grow 3 ways -- side rows (ROW_MAX, as today) + rows running back past the starter
                                     -- across the line's whole width; the row nearest the starter lab opens first (line_crew LC.FAN)
    FAN_K0              = -6,        -- ROW_FAN: first column of a back row (past the starter's 2 mex + 5 winds)
    FAN_COLS            = 16,        -- ROW_FAN: columns in a back row
    FAN_ENEMY           = 2,         -- ROW_FAN: back rows past the line's enemy-facing edge
    FAN_ENEMY_PEN       = 0,         -- ROW_FAN (user 2026-11-21: 0, rows toward the enemy are fine): elmos added to those rows' distance from the lab (they open last)
    GOV_LINE            = false,     -- the line's builders start no new slot while the share governor holds the eco pipeline paused (army starved of metal)
    GOV_ROWS            = false,     -- SCALE_ROWS: no new row con while the share governor holds the eco pipeline paused (the army is starved of metal)
    CON_HOLD_VP         = false,     -- needs-opener (2026-11-29): no con from #CON_HOLD_VP_FROM on while a line vehicle lab is under way (the first: its
                                     -- nanos queued or its frame up; VP2: from its earliest start, while it waits for the bank), at most CON_HOLD_VP_MAX frames
                                     -- each: cons on repeat left them bank-short (P0 eco_sim: VP1 done 4:54, VP2 5:24)
    CON_GAP_SPAN        = false,     -- needs-opener: { from = n1, to = n2, s = seconds }: cons #n1..#n2 wait at least s after the previous one came out
                                     -- (on top of CON_GAP; a config-settable form of a per-con gap, eco_sim --set macro.CON_GAP_SPAN={...})
    CON_HOLD_VP_FROM    = 4,
    CON_ARMY_GATE       = false,     -- { after = K, per_con = metal, till = frame, pre_lab = bool }: con #n > K waits for army value >= per_con x (n - K)
                                     -- once an army lab stands (pre_lab: from the start too -- the held metal goes to the vehicle lab)
    CON_HOLD_VP_MAX     = 60 * 30,
    ROW_START_FRAME     = 0,         -- SCALE_ROWS: no con beyond the first 3 before this frame (the opening's metal goes to the army; user 2026-10-27, the 5:30 raid)
    ROW_UNIT_FRAC       = 0.5,       -- SCALE_ROWS: no new con once the team has this share of the unit cap
    EXTRA_LANES         = 0,         -- CORE_LONGLINE: extra lanes beyond the 4 (line_crew LC.AddLanes), on the side away from the enemy; each is served by LANE_CONS builders
    LANE_CONS           = 3,         -- builders sharing each extra lane (con #4.. fill the extra lanes in order, LANE_CONS at a time)
    LINE_K_LAST         = 15,        -- last slot column (15 = the 16-column line; 31 doubles it)
    SITE_K_LAST         = nil,       -- the rez / T2 bot / decoy lab sites count back from this column (nil = the line's end)
    ESTOR_KMAX          = nil,       -- the energy storages stay at or below this column of the commander row (nil = the line's end)
    ESTOR_SLOTS         = 0,         -- user 2026-10-26: the last N slots of the commander lane's near row hold energy storage (line_crew LC.ESTOR_SLOTS); 0 = mex / wind as before
    HOME_DEFENCE        = true,      -- user 2026-10-26: nanos / cons reclaim enemy units in reach and nanos repair cons under attack (home_defence.lua); table = its options; false = off
    MATCH               = true,      -- army share follows the scouted enemy army (humans); false = plain v16_share for bot-vs-bot
    SPINE_CFG           = { FLOAT_MULT = 2.5 },   -- slot_spine overrides: while both banks float, plan nanos/labs for 2.5x income
    STARTER_BP          = "line_com",  -- the commander's opening blueprint (blueprints/general/<name>.lua; a path with a "/" is taken from blueprints/); items are built in list order
    RECLAIM_STARTER_LAB = true,      -- reclaim the starter bot lab once the air lab is queued and the cons are out
    -- LINE_CLICK_v13: spine overrides (user: army floor 10%, and more responsive production)
    -- LINE_CLICK_v2 (2026-10-08): commander safety, bar_framework/commander_guard.lua.  In the first v2-vs-LINE_CLICK
    -- match an attack group dove into the base at 9:30, found the commander building its lane with 9 enemies near
    -- and few guards, and killed it at 9:39 (instant loss).  Once it is in its lane, the commander walks away from
    -- armed enemies (the crew gets it back when the area is quiet) and cloaks whenever energy allows.
    CMDR_TO_SPINE       = false,     -- the commander leaves the line when its lane is done and stands at the spine (guards the nearest lab; see UpdateCommanderToSpine)
    LINE_WIND_E_BIAS    = false,     -- { untilF = frame, mult = 1.15 }: the tandem wind rule counts energy demand mult times before untilF (a little energy over-built early)
    LINE_BANDS          = false,     -- a table = BANDS (2026-12-20, knowledge/plans/bands_2026-12-20.md): the line's lanes as bands growing away from the enemy, nanos by a shared budget (line_crew LC.BANDS_DEFAULTS has the options)
    CMDR_EVADE          = true,
    CMDR_CLOAK          = false,     -- v3b: off (cloak rarely affordable, and it toggled in the opening)
    -- ...and once its lane is done, or from this frame on, it retires: leaves the line (game_mechanics 1.5: after the
    -- opening its 300 BP hardly matters) for a safe spot behind the base, where it builds a jammer and 2 AA turrets.
    CMDR_RETIRE_FRAME   = nil,       -- v3b: never retires (it defends the base; v3 lost 4.6k eco by 10:00)
    PLACER_FOREIGN_IDLE = false,     -- blueprint_placer FOREIGN_IDLE (2026-12-15): a builder holding a stock widget's GUARD / REPAIR order counts as idle
    CMDR_FLEE_SMART     = false,     -- commander_guard FLEE_SMART (2026-12-15): flee toward friends and home, not straight away from the danger
    CMDR_HURT_FRAC      = false,     -- (2026-12-16) commander_guard HURT_FRAC: under this hp share it evades any armed enemy
    CMDR_DGUN           = false,     -- (2026-12-16) commander_guard DGUN: { EVERY, W, MIN, E_MIN } -- D-gun along the line through the most enemies
    CMDR_DANGER_VALUE   = 1500,      -- v3b: evade only when armed enemy value near it is at least this (~12 gators)
    -- CMDR_HIDE (2026-11-22, KPF 10; human games: the commander was never hidden): once its lane is done and the nano-column block is placed, the commander
    -- retires to the block edge farthest from the enemy (in nano reach, so it is repaired), builds a jammer + 2 AA there (commander_guard's retire path),
    -- cloaks only while an enemy is within CMDR_HIDE_CLOAK_R (100 E/s standing), and keeps evading.  Until the block is placed CMDR_TO_SPINE still runs.
    -- Falls back to commander_guard's own safe spot (behind the base) when there is no block.  false = off.
    CMDR_HIDE           = false,
    CMDR_HIDE_AT        = "nc",      -- user 2026-11-23: "spine" = the hiding spot is just behind the spine's rearmost block (better defended), not the nano columns
    TICK_PHASE          = 0,         -- (2026-11-22, KPF 20) frames the 10-frame tick runs after frame % 10 == 0 (0 = the old timing; CORE_v4 3)
    CMDR_HIDE_CLOAK_R   = 1400,
    LINE_CONS_HIGH      = false,     -- user 2026-11-08: the line's cons build at HIGH builder priority (BAR GameCMD.PRIORITY; every builder but the commander is low), so the line eco gets first dibs on metal over the spine nanos
    PING_NAME_FRAME     = 150,       -- user 2026-11-08: ~5 s in, the bot marks its NAME on the map at its commander (who is who in a bot-vs-bot game); 0 = off
    NAME                = "CORE",    -- the bot name in the [CFG] / [CFG-slot_spine] log rows and the line_transition label
    -- STANCE_ECO2's economy (user 2026-10-16: "eco2 has a good eco config, make that the default for CORE"; 7.6k m/s mean at 20:00 in 4 real vacuum
    -- games vs 4.2-5.6k for the RAID_BOT-style list this had): T2_TOPUP not T2_UP_FRONT, no second air lab; RECOVER kept (grid / line recovery
    -- is a background system every bot keeps).
    LT_PRESETS          = { "CONS_AT_BACK", "T2_TOPUP", "NO_IDLE", "RETROFIT", "AUDIT", "GRID_HELP", "ENERGY_PUSH", "ENERGY_CELLS", "RECOVER" },
                                 -- bar_framework/presets/line_transition.lua groups, in order
    -- ...and its options (eco_sim tune4 winner): NO nuke silos (SILO_GRIDS = {}: the eco scales much better without them), T2 lab capstones on the first
    -- 10 grids only, 14 fusion jobs at once.  A bot's own LT_CFG is added on top of these.
    LT_CFG              = { HELPER_CAP = 24, LAB2_FRAME = 12 * 60 * 30, LAB2_LATEST = 12 * 60 * 30,
                            SILO_GRIDS = {}, CAPSTONE_MAX = 10, EP_INFLIGHT = 14 },
    -- The metal sink (bar_framework/metal_sink.lua), the last stage of line -> grids -> spine -> sink.  Off by default.  On: when income reaches
    -- SINK_SPEND_FRAC of what the spine can spend, sink labs go up in front of the spine and make SINK_UNIT forever, helped by decoy commanders
    -- (the lab controller needs SINK = true too).  Any SINK_* key of metal_sink.lua's M.CFG may be set here (SINK_UNIT, SINK_MAX, SINK_FRONT ...).
    SINK                = false,
    -- CAP_MODE (user 2026-11-08; false = off, a table = bar_framework/cap_mode.lua's options): at the unit cap, T1 eco is reclaimed (self-destructed where
    -- no nano reaches) so FREE slots stay open for Dragons and the proxy; WG.CapMode tells the unit side (cull + attack) and the labs (the whitelist).
    CAP_MODE            = false,
    -- DEFENCE_INTERRUPTS (user 2026-11-23; false = off, a table = bar_framework/defence_interrupts.lua's options): standby cons drop Twin Guards / Viper
    -- pop-ups / AA at the forward spine and the nano columns when the units cannot hold a raid there (needs the unit side's AREA_DEFENCE threat list)
    DEFENCE_INTERRUPTS  = false,
    -- DEFENCE_FROM (2026-12-14, user: "Turn off the defence interrupt until 8 min, when the offshoot labs start to come up.  It made pounders and
    -- twin guards but that costs too much and prevented Incisors that were needed from being made"): DEFENCE_INTERRUPTS and GUARDS do nothing
    -- before this frame.  0 = from the start.
    DEFENCE_FROM        = 0,
    -- SPINE_FROM_LINE (2026-12-15, user: "You can pull some of the bot cons that are always built into the spine.  It would go faster if there
    -- were a few more early cons"): { from = n, every = k, max = m }: from con #n, every k-th starter-lab con goes to the spine (slot_spine
    -- AdoptCon, con_broker owner "spine") instead of a line lane, up to m of them, once the spine runs.  false = off.
    -- from_open: count from the first con after the spine opened.  air: the line's air cons too (once an air lab stands every line con is one).
    SPINE_FROM_LINE     = false,
    -- NC_FROM_LINE (2026-12-15, with line_transition NC_EARLY): { from, every, max }: from con #from, every k-th starter-lab con is left FREE in the
    -- con broker (no lane) once the nano-column block is open -- the block's jobs (NC_EARLY GROUND) and its air lab (NC_AIRLAB_RECOVER) take it.
    NC_FROM_LINE        = false,
    -- CON2_AFTER_NANO (2026-12-15, user: "Normally the bot lab is not building a con while the commander and the first con build a nano.  Make sure
    -- it only queues the second con after the first nano is done"; the old 20 s CON_GAP for con #2 did this by accident): con #2 waits for the
    -- starter's first nano to stand.
    CON2_AFTER_NANO     = false,
    -- CON_HOLD_INC = { from, inc, step, bank } (2026-12-22, user: "you only really need 3 cons for a bit"): con #n (n >= from) waits for a metal income of
    -- inc + step x (n - from), or for `bank` metal banked.  false = off
    CON_HOLD_INC        = false,
    FRONT_T2            = false,    -- { INC, PER, MAX, UNIT }: the T2 radar and T2 guns at the forward crew's post (defense_crew.lua)
    T2_RADAR            = false,    -- income from which defense_crew keeps one T2 radar in front of home (needs a T2 con)
    -- SPINE_LEND { WAIT_S, KEEP, N, UNTIL } (2026-12-24, #244: over 11 games the second vehicle lab stood ordered 10-119 s, median 43, with nobody to build it: the one vehicle lab makes Gators, no
    -- con, from 4:12 to 5:30): a spine lab job WAIT_S without a builder and no spine con idle -> the nearest line con builds it, while more than KEEP are on the line; N times at most,
    -- before UNTIL.  BANDS BORROW gives it a lane again after.
    SPINE_LEND          = false,
    -- CON_FLOAT { BANK, PER, UNTIL } (2026-12-24, #249, three MASS games: 3-5 cons 3:00-4:30 against 5-8, 5-6 at 5:30 against 9-12, with 300-930 metal banked 3:30-6:30): before UNTIL, with BANK metal
    -- unspent, the starter lab makes the next line con ahead of its queue: PER pack units after the last one (instead of PER_CON), and also while every air lab is held for its first aircraft.
    CON_FLOAT           = false,
    AIR_DENY            = false,    -- { LOST, WINDOW_S, MIN, K, MAX, MAX_S, REST_S } (2026-12-23, air_deny.lua): air cons shot down in a row -> fighters first, no new air con
    LINE_CON_ANY        = false,    -- 2026-12-23 (game n6, lost: 5 band builders from 6:00 to 9:30 with 2-5k banked; con #8 was ordered at 6:20 into a lab that was eaten at 6:26, #9
                                    -- waited 110 s in one air lab behind Shurikens / fighters / scouts put ahead of it): BANDS AIR_CONS orders go to the T1 air lab with the
                                    -- shortest queue, which takes nothing else until the con starts (20 s at most), and an order whose lab died or is being eaten is given up at once
    AIR_CON_LAB_HOLD    = false,    -- true: any lab with an air con (T1 / T2) in its queue is held (TileLabHold) until it is built
    -- Units the stances do not build but still want controlled (stance `extras`, added to every stance when SINK is on): the sink unit waits
    -- at the sink lab and raids in waves (behaviors/dragon_raid.lua, dragon_defend.lua).
    SINK_EXTRAS         = { { n = ROLES.Get("sink_unit"), behaviors = { "dragon_raid", "dragon_defend" }, cfg = { dragon_raid = { wave = 50 } } } },
    -- RESOLVE_UNITS (2026-12-10, toward an Armada bot): stance units may name a unit TYPE ("t1_light_raiders"), a ROLE ("fighter_t1") or the other
    -- faction's unit; each becomes this faction's units through bar_framework/unit_types.lua (a special unit with no equivalent is skipped).
    -- Off: stance names are used as written (the Cortex bots).
    RESOLVE_UNITS       = false,
}

-- Options whose default is nil on purpose (a key set to nil is "absent", so these are the only ones not in M.DEFAULTS).
M.NIL_OPTIONS = { NUKE = true, ENERGY_FIRST = true, ECO_CUT = true, ECO_WINDOW = true, DEMAND_GRUNTS = true,PLACER_TEAM_BUILD = true, NEEDS = true, GUARDS = true, UNIT_SWAP = true, ARMY_SHARE_FIXED = true, ARMY_SHARE_MAX = true, LINE_UNTIL = true, LINE_UNTIL_MAX_CONS = true, LINE_UNTIL_GRADUAL = true, ROW_MAX = true, SITE_K_LAST = true, ESTOR_KMAX = true, MACHINE = true, MANUAL_STANCES = true, CMDR_RETIRE_FRAME = true, INCOME_SWITCH = true, INCOME_SWITCH2 = true, BURST_SWITCH = true,
                  CMDR_ASSIST_LAB = true, LINE_WIND_RULE = true, LINE_WIND_TAU = true, LINE_WIND_FLOAT = true, LINE_WIND_SPILL = true, LINE_WIND_SPILL_STORE = true,
                  FIELDS = true,           -- (2026-12-20) {} or fields.lua CFG overrides: the spine + fields opening instead of the line (bar_framework/fields.lua)
                  GLOBAL_LEDGER = true }   -- (2026-12-13) {} or global_ledger CFG overrides: WG.GlobalLedger + no paused nanos while both banks float

function M.Install(widget, WG, K)
VFS.Include("LuaUI/Widgets/bar_framework/wg_bind.lua")(WG, "macro_runtime")
local CFG = {}
for k, v in pairs(M.DEFAULTS) do CFG[k] = v end
for k, v in pairs(K or {}) do
    CFG[k] = v
    if M.DEFAULTS[k] == nil and not M.NIL_OPTIONS[k] and not tostring(k):find("^SINK_") then      -- same warning bot_config.lua gives the framework modules
        Spring.Echo("[CFG] macro_runtime (" .. tostring(CFG.NAME) .. "): option '" .. tostring(k) .. "' is not in the defaults (typo, or default nil?)")
    end
end
-- eco_sim.py --set macro.KEY=value: the runner sets this global so a sweep can vary macro options without a bot folder per variant
if SIM_MACRO_OVERRIDES then
    -- (eco_sim --set macro.KEY=value; a dotted KEY sets inside a nested table, copied first: macro.SPINE_CFG.GRID.UPGRADE=true)
    for k, v in pairs(SIM_MACRO_OVERRIDES) do
        local path = {}
        for part in string.gmatch(k, "[^%.]+") do path[#path + 1] = part end
        local t = CFG
        for i = 1, #path - 1 do
            local c = {}
            if type(t[path[i]]) == "table" then for a, b in pairs(t[path[i]]) do c[a] = b end end
            t[path[i]] = c
            t = c
        end
        t[path[#path]] = v
    end
end
-- macro_controller.lua  ─  LINE_BOT: build the line as fast as it can scale (COR)
--
-- RAID_BOT (2026-10-13): STANCE_BOT's macro with game plans.  Stances raid_open (initial), hold, raid_late; the switch hook
-- chains cap_switch (raid_late once the cap is 75% full) before strategy_hooks.game_plan (raid -> hold when behind and the
-- raids trade badly, back when ahead); income_mix tilts the hold comp from mass to quality with income.  line_transition's
-- CON_HOLD stops new air/T2 con orders while a ground raid is on the base (the air labs make Shurikens / Wasps).
--
-- One job: the commander places blueprints/general/line_com.lua (2 mex, winds, bot lab, first nano) without
-- walking, up to 3 con bots are added one at a time, and each builder works its own lane of the line
-- (bar_framework/line_crew.lua) until its 32 slots are done.  Nanos go in the nano column only when build
-- power is short.  No army, no grids, no transition: the [LN] log says when to add cons, how much the line
-- spends, and when metal / energy start to float (when a transition would pay).
--
-- Log lines (all "[LN]"): layout, con #N queued (reason, income, bank) / out, builder takes lane,
-- lane N DONE, FLOAT metal|energy onset, and a status row every 15 game-seconds.

local Spring = Spring

local spGetUnitPosition = Spring.GetUnitPosition
local spGetUnitDefID    = Spring.GetUnitDefID
local spGiveOrderToUnit = Spring.GiveOrderToUnit
local spGetMyTeamID     = Spring.GetMyTeamID
local spGetFactoryCommandsHold = Spring.GetFactoryCommands   -- (TileLabHold: an air con in an air-con lab's queue)

local CMD_GUARD = (CMD and CMD.GUARD) or 25
local CMD_STOP  = 0

local CH = VFS.Include("LuaUI/Widgets/bar_framework/wg_channels.lua")   -- typed WG access (bar_framework/wg_channels.lua)
local BC = VFS.Include("LuaUI/Widgets/bar_framework/bot_config.lua")   -- BC.Preset: named option groups for framework modules (bar_framework/presets/)

local START_FRAME = 15
local NET_SMOOTH  = 0.1


local BP_PLACER, LC, LT, BUILD_ORDER, GRID_BP, UPGRADE_BP, ECELL_BP
local FLD = nil      -- bar_framework/fields.lua (CFG.FIELDS: the spine + fields opening)
local CB, MS = nil, nil   -- bar_framework/con_broker.lua and metal_sink.lua (CFG.SINK only)
local HD = nil     -- bar_framework/home_defence.lua
local DC = nil     -- bar_framework/defense_crew.lua (LINE_CLICK_v16), nil if it failed to load
local CG = nil    -- bar_framework/commander_guard.lua (LINE_CLICK_v2), nil if it failed to load
local SPINE, SPINE_BPS = nil, {}     -- bar_framework/slot_spine.lua (STANCE_BOT: nano blocks + lab slots) and its blueprint
local GUARD_RUN = nil               -- GUARDS (2026-11-30): needs/guard_runner.lua -- the spine's anchors without the needs system
local STRAT, GS = nil, nil           -- bar_framework/strategy.lua (stance + hooks) and game_state.lua; published as WG.Strategy
local myTeamID, commanderID
local layout, distState, crew, trans
local startPending = false
local currentFrame = 0
local TS = {                 -- state, one table (Lua's local limit)
    pendingCons = {}, conBots = {}, conCount = 0, queuedCount = 0,
    conOrderOpen = false, lastConFrame = nil,
    cmdPhase = "starter", guardTarget = nil, guardFrame = 0,
    starterNanos = 0,
    smooth = {}, spent = 0,
    float = { metal = { since = nil, on = false, n = 0 }, energy = { since = nil, on = false, n = 0 } },
}

local function IsCommander(defID)
    local d = defID and UnitDefs[defID]
    if not d then return false end
    return d.customParams ~= nil
        and (d.customParams.iscommander ~= nil or d.customParams.is_commander ~= nil)
end

-- ERROR CONTAINMENT (2026-11-12, as unit_runtime's NET.Safe): BAR removes a widget whose callin raises, so one error in the line, the transition or the
-- strategy tick used to end the whole economy.  TS.Safe(tag, fn, ...) runs one step under pcall and logs "[LUAERR] m:ss macro/<tag> (#n): ..." (at most
-- once per 10 s per tag; match_summary.py prints these rows); TS.WrapCallins (end of Install) puts the same net round every callin.
TS.errF, TS.errN = {}, {}
-- SLOW STEPS (2026-12-24, user: "lagging a tiny bit near the end"): a step over TS.SLOW_MS is a frame the player sees; one [SLOW] row each, any game.
TS.SLOW_MS = 25
function TS.Safe(tag, fn, ...)
    local t0 = Spring.GetTimer and Spring.GetTimer()
    local ok, err = pcall(fn, ...)
    if t0 then
        local ms = 1000 * (Spring.DiffTimers(Spring.GetTimer(), t0) or 0)
        if ms >= TS.SLOW_MS then
            local sf = Spring.GetGameFrame()
            Spring.Echo(string.format("[SLOW] %d:%02d macro/%s %.0f ms", math.floor(sf / 1800), math.floor(sf / 30) % 60, tag, ms))
        end
    end
    if ok then return true end
    local f = Spring.GetGameFrame and Spring.GetGameFrame() or 0
    TS.errN[tag] = (TS.errN[tag] or 0) + 1
    if f - (TS.errF[tag] or -1e9) >= 300 then
        TS.errF[tag] = f
        Spring.Echo(string.format("[LUAERR] %d:%02d macro/%s (#%d): %s", math.floor(f / 1800), math.floor(f / 30) % 60, tag, TS.errN[tag], tostring(err)))
    end
    return false
end
function TS.WrapCallins(names)
    for _, name in ipairs(names) do
        local fn, tag = widget[name], "callin/" .. name
        if type(fn) == "function" then widget[name] = function(...) TS.Safe(tag, fn, ...) end end
    end
end

local function IsGroundCon(d)
    return d ~= nil and d.isBuilder and not d.canFly and not d.isFactory and d.speed and d.speed > 0
end

-- A con must be able to place a factory or a mex.  Without this the cheapest "builder" of the vehicle plant was the Trapper (cormlv,
-- 65 m, builds only mines) and the rez bot / spy in other labs: the line got a minelayer where its con bot should be.
local function BuildsEconomy(d)
    for _, o in ipairs(d.buildOptions or {}) do
        local od = UnitDefs[o]
        if od and (od.isFactory or (od.extractsMetal or 0) > 0) then return true end
    end
    return false
end

local function FindConBotDefID(labDefID)
    local d = UnitDefs[labDefID]
    if not d or not d.buildOptions then return nil end
    local best, bestCost = nil, math.huge
    for _, optID in ipairs(d.buildOptions) do
        local od = UnitDefs[optID]
        if IsGroundCon(od) and BuildsEconomy(od) and (od.metalCost or 999999) < bestCost then
            bestCost, best = od.metalCost or 999999, optID
        end
    end
    return best
end

local function Clock(frame)
    return string.format("%d:%02d", math.floor(frame / 1800), math.floor(frame / 30) % 60)
end

local function StopGuard()
    if TS.guardTarget and commanderID and spGetUnitDefID(commanderID) then
        spGiveOrderToUnit(commanderID, CMD_STOP, {}, {})
    end
    TS.guardTarget = nil
end

local function Guard(targetID)
    if TS.guardTarget == targetID then return end
    spGiveOrderToUnit(commanderID, CMD_GUARD, { targetID }, {})
    TS.guardTarget = targetID
end

-- ── Start ────────────────────────────────────────────────────────────────────

local function StartBuildOrder()
    local cx, _, cz = spGetUnitPosition(commanderID)
    if not cx then return end
    LC.ESTOR_SLOTS = CFG.ESTOR_SLOTS or 0
    LC.ESTOR_KMAX = CFG.ESTOR_KMAX
    LC.ROW_BOTH = CFG.ROW_BOTH
    LC.HELP_LANES = CFG.HELP_LANES
    LC.MOVE_ON = CFG.LANE_MOVE_ON and true or false
    LC.QUEUE2 = CFG.LINE_QUEUE2 and true or false
    LC.EXTEND = CFG.LANE_EXTEND and true or false
    if type(CFG.LANE_EXTEND) == "table" and CFG.LANE_EXTEND.COLS then LC.EXTEND_COLS = CFG.LANE_EXTEND.COLS end
    if BP_PLACER and BP_PLACER.NANO then BP_PLACER.NANO.LAB_REPAIR = CFG.NANO_LAB_REPAIR and true or false end
    if BP_PLACER then BP_PLACER.TEAM_BUILD = CFG.PLACER_TEAM_BUILD end
    LC.CON_HIGH = CFG.LINE_CONS_HIGH and true or false
    LC.WIND_RULE = CFG.LINE_WIND_RULE
    LC.WIND_TAU = CFG.LINE_WIND_TAU or LC.WIND_TAU
    LC.WIND_FLOAT = CFG.LINE_WIND_FLOAT or nil
    LC.WIND_SPILL = CFG.LINE_WIND_SPILL
    LC.WIND_E_BIAS = CFG.LINE_WIND_E_BIAS        -- { untilF, mult }: early energy demand counted mult times (tandem rule)
    LC.WIND_SPILL_STORE = CFG.LINE_WIND_SPILL_STORE
    LC.GROW, LC.ROW_CONS, LC.ROW_COLS, LC.ROW_MAX = CFG.SCALE_ROWS and true or false, CFG.ROW_CONS, CFG.ROW_COLS, CFG.ROW_MAX
    LC.BANDS = CFG.LINE_BANDS or nil       -- BANDS (CORE_v5_BANDS): the line's lanes run away from the enemy as bands (line_crew LC.BandsLayout)
    if LC.BANDS then LC.ROW_MAX = nil end  -- (bands grow to their own MAX_BANDS)
    LC.FAN = CFG.ROW_FAN and true or false
    LC.FAN_K0, LC.FAN_COLS, LC.FAN_ENEMY, LC.FAN_ENEMY_PEN = CFG.FAN_K0, CFG.FAN_COLS, CFG.FAN_ENEMY, CFG.FAN_ENEMY_PEN
    LC.SITE_K_LAST = CFG.SITE_K_LAST
    if (CFG.EXTRA_LANES or 0) > 0 then LC.AddLanes(CFG.EXTRA_LANES, CFG.LANE_CONS) end
    if (CFG.LINE_K_LAST or 15) ~= 15 then LC.SetLength(CFG.LINE_K_LAST) end
    LC.LANE_MAX_K = CFG.LANE_MAX_K
    LC.NANO_CAP = CFG.LINE_NANO_CAP
    if FLD then
        local mb = WG and WG.MetalBot
        layout = FLD.Layout(LC, cx, cz, (Game and Game.mapSizeX) or 8192, (Game and Game.mapSizeZ) or 8192, mb and mb.foeX, mb and mb.foeZ)
    end
    layout = layout or LC.Layout(cx, cz, (Game and Game.mapSizeX) or 8192, (Game and Game.mapSizeZ) or 8192, BUILD_ORDER)
    startPending = true
end

-- RAID_BOT: no new air/T2 constructors while a ground raid worth CON_HOLD_VALUE is live on the base (raid record from the
-- unit controller, the same 10 s freshness the lab controller uses); the air labs build Shurikens / Wasps instead.
local raidHold = {}
local function ConHold()
    local mb = WG and WG.MetalBot
    if mb and mb.airDeny then return true end
    local raid = mb and mb.raid
    if not raid then return false end
    local f = Spring.GetGameFrame()
    -- raid_response THREAT_HOME: only a threat near the eco (raid.home, scouts counted little) holds the cons, not Rovers anywhere on our half
    local v = raid.ground or 0
    if raid.home then v = math.min(v, raid.home) end
    local live = f - (raid.frame or -1e9) <= 300 and raid.channel == "ground" and v >= CFG.CON_HOLD_VALUE
    if live and CFG.CON_HOLD_S then
        if not raidHold.last or f - raidHold.last > 1800 then raidHold.from, raidHold.said = f, false end
        raidHold.last = f
        if f - raidHold.from >= CFG.CON_HOLD_S * 30 then
            if not raidHold.said then
                raidHold.said = true
                Spring.Echo(string.format("[LT] %d:%02d CON HOLD over: the raid (%.0f) has held the air cons for %d s, they are ordered again", math.floor(f / 1800), math.floor(f / 30) % 60, v, CFG.CON_HOLD_S))
            end
            return false
        end
    end
    return live
end

local function BeginBuildOrder()
    distState = BP_PLACER.NewDistributed(BUILD_ORDER, layout.anchorX, layout.anchorZ, layout.rot)
    BP_PLACER.EnableEscapeGuard(distState)
    BP_PLACER.AddBuilder(distState, commanderID)
    crew = LC.NewCrew{ BP = BP_PLACER, layout = layout,
                       onJobDone = function(j, state) if trans then LT.OnJobDone(trans, j, state) end end,
                       onJobStarted = function(j) if trans then LT.OnJobStarted(trans, j) end end,
                       onLaneDone = function(laneID, conID) if trans and LT.OnLaneDone then LT.OnLaneDone(trans, laneID, conID) end end }
    local ltOwn = {}
    for k, v in pairs(M.DEFAULTS.LT_CFG or {}) do ltOwn[k] = v end       -- the defaults first, the bot's own LT_CFG on top
    for k, v in pairs(CFG.LT_CFG or {}) do ltOwn[k] = v end
    if CFG.CON_HOLD_VALUE then ltOwn.CON_HOLD = ConHold end      -- nil value = no con hold (bots that never switch to a ground-raid answer)
    local ltArgs = { "line_transition" }
    for _, g in ipairs(CFG.LT_PRESETS) do ltArgs[#ltArgs + 1] = g end
    ltArgs[#ltArgs + 1] = ltOwn
    if FLD and layout.fields then crew.slotKind = FLD.SlotKind end      -- FIELDS: the nano rule on the field squares
    trans = LT.New{ BP = BP_PLACER, LC = LC, crew = crew, layout = layout, gridBP = GRID_BP, upgradeBP = UPGRADE_BP, ecellBP = ECELL_BP,
                    teamID = myTeamID, spine = SPINE, spineBPs = SPINE_BPS, WG = WG, fields = (FLD and layout.fields) and FLD or nil,
                    cfg = BC.Preset(unpack(ltArgs)), label = CFG.NAME }
    BP_PLACER.BALANCE_BP_U = CFG.NANO_U
    LC.WIND_U = CFG.WIND_U
    crew.reserved = (FLD and layout.fields) and {} or { [2] = true }       -- the nano lane is con #1's, whenever it is released from the starter (FIELDS: no nano lane)
    startPending = false
end

-- ── Resources ────────────────────────────────────────────────────────────────

local function Ema(key, v)
    local s = TS.smooth
    s[key] = s[key] and (s[key] + NET_SMOOTH * (v - s[key])) or v
    return s[key]
end

local function ReadResources()
    local _, m,  ms,  mp, mi, mx = pcall(Spring.GetTeamResources, myTeamID, "metal")
    local _, em, ems, ep, ei, ex = pcall(Spring.GetTeamResources, myTeamID, "energy")
    m, ms, mp, mi, mx = m or 0, ms or 1000, mp or 0, mi or 0, mx or 0
    em, ems, ep, ei, ex = em or 0, ems or 1000, ep or 0, ei or 0, ex or 0
    TS.spent = TS.spent + mx / 3            -- expense is per second; this runs every 10 frames
    return {
        metal = m, metalStorage = ms, energy = em, energyStorage = ems,
        metalIncome = mi, metalPull = mp, energyIncome = ei, energyPull = ep,
        metalIncomeS = Ema("mi", mi), metalPullS = Ema("mp", mp),
        energyIncomeS = Ema("ei", ei), energyPullS = Ema("ep", ep),
        metalExpense = mx, energyExpense = ex,
    }
end

-- "Floating": the bank sits above FLOAT_FRAC of storage for FLOAT_FRAMES.  Each onset is a hint that
-- the line can no longer use what it earns (a transition would pay).
local function CheckFloat(frame, res)
    for _, kind in ipairs({ "metal", "energy" }) do
        local f = TS.float[kind]
        local bank, store = res[kind], res[kind .. "Storage"]
        local over = store > 0 and bank / store >= CFG.FLOAT_FRAC
        if over then
            f.since = f.since or frame
            if not f.on and frame - f.since >= CFG.FLOAT_FRAMES then
                f.on, f.n = true, f.n + 1
                Spring.Echo(string.format(
                    "[LN] %s FLOAT %s onset #%d: bank %d / %d, income %.1f pull %.1f, cons %d, slots %d mex %d wind %d nano",
                    Clock(frame), kind, f.n, bank, store, res[kind .. "Income"], res[kind .. "Pull"],
                    #TS.conBots, crew.nMex, crew.nWind, crew.nNano))
            end
        else
            if f.on then Spring.Echo(string.format("[LN] %s FLOAT %s cleared", Clock(frame), kind)) end
            f.since, f.on = nil, false
        end
    end
end

local function LogStatus(frame, res)
    local t = LC.SampleBuilders(crew)
    local alive = 0
    for _, id in ipairs(TS.conBots) do if spGetUnitDefID(id) then alive = alive + 1 end end
    local starterBuilt = BP_PLACER.CountBuilt(distState, "mex") + BP_PLACER.CountBuilt(distState, "wind")
    Spring.Echo(string.format(
        "[LN] %s status: cons %d | metal inc %.1f pull %.1f bank %d (%.0f%%) | energy inc %.0f pull %.0f bank %d (%.0f%%) | spent~%d | nanos %d | %s | builders build/walk/idle %d/%d/%d (%s)",
        Clock(frame), alive, res.metalIncome, res.metalPull, res.metal, 100 * res.metal / math.max(res.metalStorage, 1),
        res.energyIncome, res.energyPull, res.energy, 100 * res.energy / math.max(res.energyStorage, 1),
        TS.spent, crew.nNano + TS.starterNanos, LC.LaneSummary(crew), t.build, t.walk, t.idle, LC.BuilderSummary(crew)))
    crew.samples = nil
end

-- ── Cons ─────────────────────────────────────────────────────────────────────

local function AliveCons()
    local n = 0
    for _, id in ipairs(TS.conBots) do if spGetUnitDefID(id) then n = n + 1 end end
    return n
end

local function FactoryBusy(fid)
    if not (fid and spGetUnitDefID(fid)) then return false end
    local cmds = Spring.GetFactoryCommands and Spring.GetFactoryCommands(fid, -1)
    return cmds ~= nil and #cmds > 0
end

-- Early defence (user 2026-10-26, from the _Opal_ game): the starter bot lab has Grunts ahead of its queue as soon as an enemy unit or a radar
-- blip is about, while the lab still stands.  Once per game.
local function EarlyGrunts(frame)
    if (CFG.EARLY_GRUNTS or 0) <= 0 or frame > CFG.EARLY_GRUNTS_BY or frame % 30 ~= 0 then return end
    local mb = WG and WG.MetalBot
    local intel = mb and mb.intel or {}
    local seenV = (intel.groundValue or 0) + (intel.airValue or 0)
    local seen = seenV > 0 or (mb and mb.threats and #mb.threats > 0)
    local hx, hz = mb and mb.homeX, mb and mb.homeZ
    if not hx and commanderID then hx, _, hz = spGetUnitPosition(commanderID) end
    if hx then
        -- enemy units / radar blips near the base, valued by their cost (a blip with no def counts EARLY_BLIP_VALUE)
        local ally, scanV = Spring.GetMyAllyTeamID(), 0
        for _, eid in ipairs(Spring.GetUnitsInCylinder(hx, hz, 2500) or {}) do
            if Spring.GetUnitAllyTeam(eid) ~= ally then
                local ed = spGetUnitDefID(eid)
                scanV = scanV + ((ed and UnitDefs[ed] and UnitDefs[ed].metalCost) or CFG.EARLY_BLIP_VALUE)
            end
        end
        if scanV > 0 then seen = true; seenV = math.max(seenV, scanV) end
    end
    if not seen then return end
    if trans then LT.NoteThreat(trans, frame) end      -- the vehicle lab makes Incisors first once it stands (line_transition VP_RUSH)
    local lab = TS.botLabID
    if not (lab and spGetUnitDefID(lab)) or Spring.GetUnitIsBeingBuilt(lab) then return end
    local gd = UnitDefNames and UnitDefNames[CFG.EARLY_GRUNT]
    if not gd then return end
    -- the vehicle plant stands: it makes Incisors from here (lab_rules' defender floor), no more Grunts
    local vp = trans and trans.vpID
    if vp and spGetUnitDefID(vp) and not Spring.GetUnitIsBeingBuilt(vp) then return end
    -- how many Grunts that is worth: EARLY_GRUNT_RATIO x the seen value, at least EARLY_GRUNTS, at most EARLY_GRUNTS_MAX; order the shortfall
    local cost = math.max(1, gd.metalCost or 55)
    local want = math.min(CFG.EARLY_GRUNTS_MAX, math.max(CFG.EARLY_GRUNTS, math.ceil(CFG.EARLY_GRUNT_RATIO * seenV / cost)))
    local alive = #(Spring.GetTeamUnitsByDefs and Spring.GetTeamUnitsByDefs(myTeamID, { gd.id }) or {})
    local have = alive + math.max(0, (TS.gruntsOrdered or 0) - (TS.gruntsFinished or 0))
    local need = want - have
    if need <= 0 then return end
    for _ = 1, need do LT.OrderCon(WG, lab, gd.id, frame, true) end
    TS.gruntsOrdered = (TS.gruntsOrdered or 0) + need
    Spring.Echo(string.format("[LN] %s enemy about (seen value %.0f): %d %s ordered ahead in the starter lab (want %d, have %d)",
        Clock(frame), seenV, need, CFG.EARLY_GRUNT, want, have))
end

-- DEMAND_GRUNTS (2026-12-15, user: "make sure the bot has the capability of hitting the human base line ... greed as much as we can but still make
-- enough army as needed based on what is scouted ... it needs to have the bp and labs in position to spend if needed"; eco_sim: until ~6:00 the
-- only army lab is the line's vehicle plant (150 BP, <= ~8 m/s of army) while the starter bot lab has the line nanos' build power by it):
-- until UNTIL, while area_defence says we are short -- the incoming enemy (THREATS OUTBOUND) x 1.2 over the army at home, plus the threats near
-- the eco the existing units do not cover -- the starter lab keeps ceil(MULT x short / Grunt cost) Grunts on order ahead of its cons (at most
-- MAX in flight).  As they come out the short falls and the orders stop.  nil = off.
-- ECO_WINDOW (2026-12-15, user, game t1g_42a at 7:30: "That is the perfect time to sneak out some eco.  We have one raid going, everything has
-- been defended and we have good information that there is not any enemy coming very soon ... It should build more bot cons in this spot ...
-- the second bot lab ... is starved ... just put the labs and nanos that assist them on high prio if the army does not need it"): from FROM
-- until income UNTIL_INCOME, while every threat on our side is covered by built units for HOLD_S (area_defence def.covered / coverS), no armed
-- enemies are heading our way past the army at home (def.incomingShort) and no enemy bombers / gunships are in our half (mb.airRaid), the con
-- labs (the starter bot lab, the CON_LAB2 lab) and every nano in reach of them build at HIGH builder priority -- they get the metal before the
-- army labs.  Back to low when the window shuts.  mb.ecoWindow = { on, since } for the share machine (signal eco_window).  [EW] rows.
--   { FROM = 5:00, HOLD_S = 10, UNTIL_INCOME = 1200, AIR = false }  (game t1g_43a: the air-raid test shut it 3 times in 8:40-11:40 with
--   the defence covered; area_defence's covered already counts bombers the AA cannot answer)
local BPR_EW = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")
local function EcoWindow(frame, res)
    local E = CFG.ECO_WINDOW
    if not E then return end
    BPR_EW.Tick(frame)
    if frame % 30 ~= 0 then return end
    local mb = WG and WG.MetalBot
    local def = mb and mb.defence
    local ar = mb and mb.airRaid
    local why
    if frame < (E.FROM or 5 * 60 * 30) then why = "early"
    elseif (res.metalIncome or 0) >= (E.UNTIL_INCOME or 1200) then why = "income"
    elseif not def or frame - (def.frame or -1e9) > 150 then why = "no defence"
    elseif not def.covered or (def.coverS or 0) < (E.HOLD_S or 10) then why = "threat not covered"
    elseif def.incomingShort then why = "enemies coming"
    elseif E.AIR and ar and (ar.n or 0) > 0 then why = "air raid" end    -- (AIR: shut on any bomber in our half; else area_defence's cover -- needUnits -- judges air)
    local on = why == nil
    TS.ew = TS.ew or { on = false, high = {} }
    local W = TS.ew
    if on ~= W.on then
        W.on, W.since = on, frame
        W.n = (W.n or 0) + (on and 1 or 0)
        Spring.Echo(string.format("[EW] %s eco window %s%s (income %.0f, cons out %d)", Clock(frame), on and "OPEN" or "shut", on and "" or (": " .. why),
            res.metalIncome or 0, TS.queuedCount or 0))
    end
    if mb then mb.ecoWindow = { on = on, since = W.since, frame = frame } end
    if on then W.onS = (W.onS or 0) + 1 end
    -- who should be high: the con labs and the nanos in reach of them
    local want = {}
    if on then
        for _, lab in ipairs({ TS.botLabID or false, (trans and trans.conLab2ID) or false }) do
            if lab and spGetUnitDefID(lab) then
                want[lab] = true
                local x, _, z = spGetUnitPosition(lab)
                if x then for _, n in ipairs(BP_PLACER.NanosInRange(x, z) or {}) do want[n] = true end end
            end
        end
    end
    -- ECO (user 2026-12-23: "Just put eco on high prio or something for more eco"): whoever builds a mex, a wind or a power plant while the window is open
    if on and E.ECO then
        for _, id in ipairs(Spring.GetTeamUnits(myTeamID) or {}) do
            local d = UnitDefs[spGetUnitDefID(id) or -1]
            local t = d and d.isBuilder and not d.isFactory and Spring.GetUnitIsBuilding(id)
            local u = t and UnitDefs[spGetUnitDefID(t) or -1]
            if u and not u.canMove and ((u.extractsMetal or 0) > 0 or (u.windGenerator or 0) > 0 or (u.energyMake or 0) >= 15) then want[id] = true end
        end
    end
    for id in pairs(W.high) do
        if not want[id] then
            W.high[id] = nil
            if spGetUnitDefID(id) then BPR_EW.SetLow(id) end
        end
    end
    for id in pairs(want) do
        if not W.high[id] then W.high[id] = true; BPR_EW.SetHigh(id, frame) end
    end
    if frame % 1800 == 0 then
        Spring.Echo(string.format("[EW] %s window open %d s in all (%d times); %d builders high now", Clock(frame), W.onS or 0, W.n or 0,
            (function() local k = 0; for _ in pairs(W.high) do k = k + 1 end; return k end)()))
    end
end

-- ENERGY_FIRST { ON, OFF, N } (2026-12-23, game n46: energy empty 40-87% of the time from 12:00 to 18:00, 5-10k metal banked, income 500 for eight minutes: with an empty
-- energy bank every builder is throttled alike, the fusions and wind that would end it too.  A fusion pays its 22k energy back in 26 s, a wind in ~10): under ON of the
-- energy storage every nano that builds a power plant goes HIGH, and up to N nanos in reach of an unfinished fusion go onto it; over OFF they are given back.
local EF_POWER, EF_NANO = {}, {}
local UQ_EF = VFS.Include("LuaUI/Widgets/bar_framework/unit_query.lua")
local function EnergyFirst(frame, res)
    local E = CFG.ENERGY_FIRST
    BPR_EW.Tick(frame)
    TS.ef = TS.ef or { on = false, high = {}, n = 0, s = 0, lent = {} }
    local W = TS.ef
    local store = res.energyStorage or 0
    if store <= 0 then return end
    local frac = (res.energy or 0) / store
    local on = frac < (W.on and (E.OFF or 0.35) or (E.ON or 0.1)) and frame >= (E.FROM or 5 * 60 * 30)
    if on ~= W.on then
        W.on, W.since = on, frame
        if on then W.n = W.n + 1 end
    end
    if on then W.s = W.s + 1 end
    local want, nHigh, big = {}, 0, {}
    local NANO = BP_PLACER.NANO
    if on then
        for _, id in ipairs(UQ_EF.snapshot(myTeamID).ids) do
            local defID = spGetUnitDefID(id)
            if defID then
                if EF_NANO[defID] == nil then
                    local d = UnitDefs[defID]
                    EF_NANO[defID] = d.isBuilder and not d.isFactory and (d.speed or 0) == 0
                    EF_POWER[defID] = (d.energyMake or 0) >= 100 and 2 or (((d.energyMake or 0) >= 15 or (d.windGenerator or 0) > 0) and not d.canMove and 1) or 0
                end
                if EF_POWER[defID] == 2 and Spring.GetUnitIsBeingBuilt(id) then big[#big + 1] = id
                elseif EF_NANO[defID] then
                    local t = Spring.GetUnitIsBuilding(id)
                    local td = t and spGetUnitDefID(t)
                    if td then
                        local u = UnitDefs[td]
                        if (u.energyMake or 0) >= 15 and not u.canMove or (u.windGenerator or 0) > 0 then want[id] = true; nHigh = nHigh + 1 end
                    end
                end
            end
        end
        if NANO and NANO.PRIO and NANO.PRIO.ENERGY then
            for _, f in ipairs(big) do
                local x, _, z = spGetUnitPosition(f)
                local k = 0
                for _, nid in ipairs(BP_PLACER.NanosInRange(x, z) or {}) do
                    if k >= (E.N or 20) then break end
                    if NANO.Assist(NANO.PRIO.ENERGY, nid, f) then k = k + 1; if not want[nid] then want[nid] = true; nHigh = nHigh + 1 end end
                end
            end
        end
    end
    for id in pairs(W.high) do
        if not want[id] then
            W.high[id] = nil
            if spGetUnitDefID(id) then BPR_EW.SetLow(id) end
        end
    end
    for id in pairs(want) do
        if not W.high[id] then W.high[id] = true; BPR_EW.SetHigh(id, frame) end
    end
    if W.on and frame - (W.logF or -1e9) >= 900 then
        W.logF = frame
        Spring.Echo(string.format("[EF] %s energy first: %.0f%% stored, %d nanos on power plants at HIGH, %d fusions going up; on %d s in all (%d times)", Clock(frame), 100 * frac, nHigh, #big, W.s, W.n))
    end
end

local function DemandGrunts(frame)
    local D = CFG.DEMAND_GRUNTS
    if not D or frame % 30 ~= 0 or frame > (D.UNTIL or 8 * 60 * 30) then return end
    local mb = WG and WG.MetalBot
    local def, cv = mb and mb.defence, mb and mb.cover
    if not def or frame - (def.frame or -1e9) > 150 then return end
    local short = math.max(0, (def.incomingV or 0) * 1.2 - (def.homeV or 0))
    if cv and frame - (cv.frame or -1e9) <= 150 then short = short + (cv.uncoveredNearValue or 0) end
    if short <= 0 then return end
    -- UNIT / PAUSE_CONS (2026-12-16, user: "I don't think you make grunts you would just pause con production and make army units.  Grunts need
    -- a much larger amount of e and that genrally binds and grunts are also just worse units"): the starter lab makes UNIT (CORE_v5_NEEDS: Thugs,
    -- 140 m / 1150 e against the Grunt's 43 / 820) and, while the shortfall stands, queues no new con (MaybeQueueNextCon reads TS.demandShortF)
    TS.demandShortF = frame
    if D.UNIT == false then                                           -- (UNIT = false: only the con pause; the army labs answer)
        if frame - (TS.dgLogF or -1e9) >= 300 then
            TS.dgLogF = frame
            Spring.Echo(string.format("[LN] %s DEMAND_GRUNTS: short %.0f (incoming %.0f, home %.0f): cons paused, the army labs answer", Clock(frame), short,
                def.incomingV or 0, def.homeV or 0))
        end
        return
    end
    local lab = TS.botLabID
    if not (lab and spGetUnitDefID(lab)) or Spring.GetUnitIsBeingBuilt(lab) then return end
    local gd = UnitDefNames and UnitDefNames[D.UNIT or CFG.EARLY_GRUNT]
    if not gd then return end
    local cost = math.max(1, gd.metalCost or 43)
    local want = math.min(D.MAX or 16, math.ceil((D.MULT or 1.0) * short / cost))
    local inflight
    if D.UNIT then
        inflight = 0                                                  -- (the lab's own queue: no finished counter for this unit)
        for _, c in ipairs(Spring.GetFactoryCommands and Spring.GetFactoryCommands(lab, -1) or {}) do if c.id == -gd.id then inflight = inflight + 1 end end
    else
        inflight = math.max(0, (TS.gruntsOrdered or 0) - (TS.gruntsFinished or 0))
    end
    local need = want - inflight
    if need <= 0 then return end
    for _ = 1, need do LT.OrderCon(WG, lab, gd.id, frame, true) end
    if not D.UNIT then TS.gruntsOrdered = (TS.gruntsOrdered or 0) + need end
    if frame - (TS.dgLogF or -1e9) >= 300 then
        TS.dgLogF = frame
        Spring.Echo(string.format("[LN] %s DEMAND_GRUNTS: short %.0f (incoming %.0f, home %.0f, uncovered near %.0f): %d %s ordered ahead in the starter lab (%d in flight)%s",
            Clock(frame), short, def.incomingV or 0, def.homeV or 0, cv and cv.uncoveredNearValue or 0, need, gd.name, inflight + need,
            D.PAUSE_CONS and "; cons paused" or ""))
    end
end

-- EARLY_SCOUTS: n scouts ahead in the starter lab once con #after is out (once).
local function EarlyScouts(frame)
    local E = CFG.EARLY_SCOUTS
    if not E or TS.earlyScoutsDone or frame % 30 ~= 0 then return end
    if TS.earlyScoutsNext then
        if frame < TS.earlyScoutsNext then return end              -- EVERY: the next batch is not due yet
    elseif (TS.conCount or 0) < (E.after or 4) then return end
    local lab = TS.botLabID
    local ud = UnitDefNames and UnitDefNames[E.unit or "corfav"]
    local last = E.batches and (TS.earlyScoutsBatch or 0) + 1 >= E.batches          -- (batches: at most this many in all)
    if E.every and not last and frame + E.every <= (E.till or 0) then TS.earlyScoutsNext = frame + E.every else TS.earlyScoutsDone = true end
    if not (lab and spGetUnitDefID(lab) and ud) then return end
    for _ = 1, (E.n or 2) do LT.OrderCon(WG, lab, ud.id, frame, true) end
    TS.earlyScoutsBatch = (TS.earlyScoutsBatch or 0) + 1
    Spring.Echo(string.format("[LN] %s early scouts: %d %s ahead in the starter lab (batch %d, con #%d out)", Clock(frame), E.n or 2, ud.name,
        TS.earlyScoutsBatch, TS.conCount or 0))
end

-- OPENING_PACK (see CFG).  Self-correcting: what is owed is LIST minus what was built and what stands in the queue, so a lost order is given again.
TS.MF = VFS.Include("LuaUI/Widgets/bar_framework/match_first.lua")
TS.BH = VFS.Include("LuaUI/Widgets/bar_framework/band_high.lua")
local function OpeningPack(frame)
    local P = CFG.OPENING_PACK
    local pk = TS.pack
    if not pk then
        pk = { built = 0, order = {}, ids = {}, mine = {}, sinceCon = 0 }
        for _, e in ipairs(P.LIST or {}) do
            local ud = UnitDefNames and UnitDefNames[e[1]]
            if ud then for _ = 1, e[2] do pk.order[#pk.order + 1] = ud.id end; pk.ids[ud.id] = true end
        end
        TS.pack = pk
    end
    -- LAB_FROM (nil = off; #333, a short pack is over at 2:50 and the next lab stood half paid): the lab after the pack not before this frame
    if pk.done and pk.labHold and frame >= P.LAB_FROM then
        pk.labHold = nil
        if trans then trans.packHold, trans.vpGo = nil, true end
    end
    if pk.done or frame % 30 ~= 0 then return end
    local lab = TS.botLabID
    local lost = TS.botLabSeen and not (lab and spGetUnitDefID(lab))
    if pk.built >= #pk.order or lost or frame > (P.WAIT_UNTIL or 1e12) then
        pk.done = frame
        pk.labHold = P.LAB_FROM and frame < P.LAB_FROM and not lost or nil
        if trans and not pk.labHold then trans.packHold, trans.vpGo = nil, true end
        Spring.Echo(string.format("[LN] %s opening pack over: %d of %d built%s; the air lab is next", Clock(frame), pk.built, #pk.order, lost and " (the lab is lost)" or ""))
        return
    end
    if trans then trans.packHold = true end
    -- NANOS = { N, UNIT }: the N nearest nanos build the pack's unit in the lab (user 2026-12-22: "The nanos can help"); UNIT = only while that type is made
    if P.NANOS and lab and frame - (pk.nanoF or -1e9) >= 30 then
        pk.nanoF = frame
        local cur = Spring.GetUnitIsBuilding(lab)
        local cd = cur and spGetUnitDefID(cur)
        if cd and pk.ids[cd] and (not P.NANOS.UNIT or (UnitDefs[cd] or {}).name == P.NANOS.UNIT) then
            local x, _, z = spGetUnitPosition(lab)
            local L = {}
            for _, n in ipairs(x and BP_PLACER.NanosInRange(x, z) or {}) do
                local nx, _, nz = spGetUnitPosition(n)
                if nx then L[#L + 1] = { id = n, d = (nx - x) ^ 2 + (nz - z) ^ 2 } end
            end
            table.sort(L, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.id < q.id end)
            for i = 1, math.min(P.NANOS.N or 1, #L) do
                if BP_PLACER.NANO.Assist(BP_PLACER.NANO.PRIO.DECOM + 0.1, L[i].id, cur) then pk.nanoN = (pk.nanoN or 0) + 1 end
            end
        end
    end
    if not lab or Spring.GetUnitIsBeingBuilt(lab) or (TS.conCount or 0) < (P.AFTER or 3) then return end
    if frame - (pk.orderF or -1e9) < 60 then return end               -- (an order takes a moment to show in the queue)
    local q = 0
    for _, c in ipairs(Spring.GetFactoryCommands and Spring.GetFactoryCommands(lab, -1) or {}) do if pk.ids[-c.id] then q = q + 1 end end
    if q < 2 and pk.order[pk.built + q + 1] then
        if not pk.from then pk.from = frame; Spring.Echo(string.format("[LN] %s opening pack starts (%d units, con #%d out)", Clock(frame), #pk.order, TS.conCount or 0)) end
        LT.OrderCon(WG, lab, pk.order[pk.built + q + 1], frame)
        pk.orderF = frame
    end
end
-- may the starter lab take a con now?  (the pack: one per PER_CON units)
function TS.PackLetsCon()
    local P, pk = CFG.OPENING_PACK, TS.pack
    return not (P and pk and pk.from and not pk.done) or TS.conFloat == 2 or pk.sinceCon >= (TS.conFloat and CFG.CON_FLOAT.PER or P.PER_CON or 4)
end
function TS.PackCreated(unitID, unitDefID, builderID)
    local pk = TS.pack
    if pk and not pk.done and builderID and builderID == TS.botLabID and pk.ids[unitDefID] then pk.mine[unitID] = true end
end
function TS.PackFinished(unitID)
    local pk = TS.pack
    if TS.packAirDef and spGetUnitDefID(unitID) == TS.packAirDef then
        TS.packAirN = TS.packAirN - 1
        Spring.Echo(string.format("[LN] %s opening %s out (%d to go)", Clock(currentFrame), UnitDefs[TS.packAirDef].name, TS.packAirN))
        local nx = TS.packAirN <= 0 and TS.packAirNext and table.remove(TS.packAirNext, 1)
        -- AIR.MORE = { UNIT, N } (user 2026-12-23: "we have seen the whole enemy base and know they don't have an air lab.  So we might want to mix in a few more shuriken than
        -- just the two"): after THEN, once, while no air lab and no fighter of theirs is known and LABS of their labs at least are
        local mo = TS.packAirN <= 0 and not nx and CFG.OPENING_PACK and CFG.OPENING_PACK.AIR and CFG.OPENING_PACK.AIR.MORE
        if mo and not TS.packAirMore then
            TS.packAirMore = true
            local em = WG and WG.MetalBot and WG.MetalBot.enemyModel
            local md = UnitDefNames[mo.UNIT or "corbw"]
            local go = md and em and (em.labs1 or 0) >= (mo.LABS or 1) and (em.airLabs or 0) == 0 and (em.fighters or 0) == 0
            Spring.Echo(string.format("[LN] %s more %s: %s (their labs known %d, air labs %d, fighters %.0f)", Clock(currentFrame), mo.UNIT or "corbw", go and tostring(mo.N or 4) or "no",
                em and em.labs1 or 0, em and em.airLabs or 0, em and em.fighters or 0))
            if go then
                local lbk = WG.LabBroker
                if lbk and lbk.lb and lbk.LB.Hold then lbk.LB.Hold(lbk.lb, TS.packAir, currentFrame + (mo.HOLD_S or 60) * 30) end
                for _ = 1, mo.N or 4 do LT.OrderCon(WG, TS.packAir, md.id, currentFrame, true) end
                nx = { n = mo.N or 4, def = md.id }
            end
        end
        if nx then
            TS.packAirN, TS.packAirDef = nx.n, nx.def
        elseif TS.packAirN <= 0 then
            local lbk = WG and WG.LabBroker
            if lbk and lbk.lb and lbk.LB.Release then lbk.LB.Release(lbk.lb, TS.packAir) end
            TS.packAirDef = nil
        end
        return
    end
    if not (pk and pk.mine[unitID]) then return end
    pk.mine[unitID] = nil
    pk.built, pk.sinceCon = pk.built + 1, pk.sinceCon + 1
    if pk.built % 2 == 0 or pk.built == #pk.order then
        Spring.Echo(string.format("[LN] %s opening pack: %d of %d built", Clock(currentFrame), pk.built, #pk.order))
    end
end
-- the first air lab stands: its bombers first
function TS.PackAirLab(labID, frame)
    local A = CFG.OPENING_PACK and CFG.OPENING_PACK.AIR
    local ud = A and UnitDefNames and UnitDefNames[A.UNIT or "corshad"]
    if not ud or TS.packAir then return end
    TS.packAir = labID
    for _ = 1, A.N or 2 do LT.OrderCon(WG, labID, ud.id, frame, true) end
    local lbk = WG and WG.LabBroker
    if lbk and lbk.lb and lbk.LB.Hold then lbk.LB.Hold(lbk.lb, labID, frame + (A.HOLD_S or 60) * 30) end
    TS.packAirN, TS.packAirDef = A.N or 2, ud.id
    -- AIR.THEN = { { UNIT, N }, ... } (user 2026-12-22: "make 2 [Shurikens] right after the first 2 bombers"): right behind them, in the same held queue
    local names = ""
    TS.packAirNext = {}
    for _, t in ipairs(A.THEN or {}) do
        local td = UnitDefNames[t.UNIT]
        if td then
            for _ = 1, t.N or 1 do LT.OrderCon(WG, labID, td.id, frame, true) end
            table.insert(TS.packAirNext, { n = t.N or 1, def = td.id })
            names = names .. string.format(", then %d %s", t.N or 1, td.name)
        end
    end
    Spring.Echo(string.format("[LN] %s first air lab %d: %d %s first%s", Clock(frame), labID, A.N or 2, ud.name, names))
end

-- STARTER_ARMY (see CFG): the band edges and the guards wanted for edge_guard.lua, the guards' orders, then a steady trickle for the army
local function StarterArmy(frame, res)
    local A = CFG.STARTER_ARMY
    if frame % 60 ~= 0 or (CFG.OPENING_PACK and not (TS.pack and TS.pack.done)) then return end
    local mb = WG and WG.MetalBot
    local ud = UnitDefNames and UnitDefNames[A.THEN_UNIT and mb and mb.shuriCover and (TS.saWant or 0) <= (mb.edgeHave or 0) and A.THEN_UNIT or A.UNIT or "corgator"]   -- THEN_UNIT: once the Shurikens cover (needs CONTEST.SHURI)
    if not (mb and ud and crew and crew.L.isBands) then return end
    local inc = res.metalIncome or 0
    local E = LC.BandEdges(crew)
    if E then E.frame = frame; mb.bandEdge = E end
    local want = 0
    for k, v in ipairs(A.GUARD_INC or {}) do if inc >= v then want = k end end
    TS.saWant = math.max(TS.saWant or 0, want)                        -- (an income dip does not drop a guard)
    if frame > (A.GUARD_UNTIL or 1e12) then TS.saWant = 0 end
    mb.edgeWant = { n = TS.saWant, frame = frame }
    local lab = TS.botLabID
    if not (lab and spGetUnitDefID(lab)) or Spring.GetUnitIsBeingBuilt(lab) then return end
    local q = 0
    for _, c in ipairs(Spring.GetFactoryCommands and Spring.GetFactoryCommands(lab, -1) or {}) do if c.id == -ud.id then q = q + 1 end end
    if q > 0 then TS.saOrderF = nil end
    local due = frame - (TS.saOrderF or -1e9) >= 150                  -- (an order takes a moment to show in the queue)
    if not due then return end
    local short = TS.saWant - (mb.edgeHave or 0) - q
    if short > 0 then
        for _ = 1, short do LT.OrderCon(WG, lab, ud.id, frame, true) end
        TS.saOrderF = frame
        Spring.Echo(string.format("[LN] %s starter lab: %d %s to guard the band edge (%d wanted, %d there, income %.0f)", Clock(frame), short, ud.name,
            TS.saWant, mb.edgeHave or 0, inc))
        return
    end
    if inc < (A.GO_INC or 150) then return end
    local cost = math.max(1, ud.metalCost or 120)
    TS.saBank = math.min(3 * cost, (TS.saBank or cost) + (A.SHARE or 0.15) * inc * 2)
    if q < 2 and TS.saBank >= cost then
        LT.OrderCon(WG, lab, ud.id, frame)
        TS.saBank, TS.saOrderF, TS.saN = TS.saBank - cost, frame, (TS.saN or 0) + 1
        if TS.saN % 5 == 1 then Spring.Echo(string.format("[LN] %s starter lab: %s #%d for the army (income %.0f)", Clock(frame), ud.name, TS.saN, inc)) end
    end
end

-- One con at a time.  Reason is logged: the thresholds are what the test is for.
-- BANDS AIR_CONS (user 2026-12-21: "Once the air lab is up in the spine you can move over to using air cons since they can place frames faster
-- and can move faster, you want to use bot cons unitl the air lab is up"): the line's cons come from the spine's T1 air lab once one stands.
local function LineConSource()
    local A = LC.BANDS and LC.BandCfg("AIR_CONS")
    local eating = trans and trans.t2dEating
    if A and CFG.LINE_CON_ANY and UnitDefNames then
        local d, ld = UnitDefNames[type(A) == "string" and A or "corca"], UnitDefNames.corap
        local best, bq
        local lbk, fr = WG and WG.LabBroker, Spring.GetGameFrame()
        for _, id in ipairs(d and ld and Spring.GetTeamUnitsByDefs(myTeamID, ld.id) or {}) do
            if not Spring.GetUnitIsBeingBuilt(id) and not (eating and eating[id]) and not (lbk and lbk.lb and lbk.LB.Held and lbk.LB.Held(lbk.lb, id, fr)) then
                local q = #(Spring.GetFactoryCommands and Spring.GetFactoryCommands(id, -1) or {})
                if not bq or q < bq or (q == bq and id < best) then best, bq = id, q end
            end
        end
        if best then return best, d.id, true end
        if TS.bandAirLab and spGetUnitDefID(TS.bandAirLab) then                         -- (all held for a moment: 60-75 s for the first Shurikens)
            if TS.conFloat and TS.botLabID and spGetUnitDefID(TS.botLabID) and not (eating and eating[TS.botLabID]) then return TS.botLabID, TS.conDefID, false end
            return nil
        end
        if eating and TS.botLabID and eating[TS.botLabID] then return nil end
    end
    if A and TS.bandAirLab and spGetUnitDefID(TS.bandAirLab) and not Spring.GetUnitIsBeingBuilt(TS.bandAirLab) then
        local d = UnitDefNames and UnitDefNames[type(A) == "string" and A or "corca"]
        if d then return TS.bandAirLab, d.id, true end
    end
    return TS.botLabID, TS.conDefID, false
end

-- BANDS BORROW { KEEP = 3 } (2026-12-23, game 012616: 10 band builders from 6:30 to 11:00 with lanes free and the con orders dropped after 90 s, while 12
-- of the spine's 22 ground cons stood idle): a lane without a con takes an idle spine con, one a second, as long as more than KEEP are idle
function TS.BandsBorrow(frame)
    local B = LC.BANDS and LC.BandCfg("BORROW")
    if not B or not (crew and crew.L.isBands and trans and trans.CB and trans.spineMod and trans.spineMod.PoolCount) or LC.CAP_FULL then return end
    if frame - (TS.bandBorrowF or -1e9) < 30 then return end
    TS.bandBorrowF = frame
    local maxU, cnt = Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(myTeamID), Spring.GetTeamUnitCount and Spring.GetTeamUnitCount(myTeamID)
    if maxU and cnt and cnt >= maxU * CFG.ROW_UNIT_FRAC then return end
    local P = trans.spineMod.PoolCount()
    if (P.idle or 0) - (P.waiting or 0) <= (B.KEEP or 3) then return end      -- (game n69: the last idle con lent five times while the spine's air labs had no builder: no air con to 9:25)
    if not LC.FreeConLane(crew) and not LC.GrowRow(crew) then return end
    local mex = UnitDefNames and UnitDefNames.cormex
    local uid = CB.TakeAny(trans.CB, "bands", { defID = mex and mex.id, kind = "ground" })
    if not uid then return end
    local x, _, z = spGetUnitPosition(uid)
    local lane = x and LC.NearestFreeLane(crew, x, z)
    if lane and LC.AddCon(crew, uid, lane) then
        TS.bandBorrowN = (TS.bandBorrowN or 0) + 1
        Spring.Echo(string.format("[BND] %s idle spine con %d takes lane %d (%d so far, %d idle)", Clock(frame), uid, lane, TS.bandBorrowN, P.idle))
    else
        CB.GiveBack(trans.CB, uid, "bands")
    end
end

function TS.SpineLend(frame)
    local L = CFG.SPINE_LEND
    if not L or frame % 15 ~= 0 or frame > (L.UNTIL or 8 * 60 * 30) or (TS.lentN or 0) >= (L.N or 3) or frame - (TS.lentF or -1e9) < 600 then return end
    if not (crew and trans and trans.CB and trans.spineMod and trans.spineMod.PoolCount and trans.spineMod.ConWanted and trans.spineMod.AdoptCon) then return end
    local P = trans.spineMod.PoolCount()
    local s = P.site
    if not s or P.idle > 0 or frame - s.since < (L.WAIT_S or 3) * 30 then return end
    local best, bd, n = nil, nil, 0
    for id, c in pairs(crew.cons) do
        local d = not c.cmdr and spGetUnitDefID(id)
        if d and not (UnitDefs[d] or {}).canFly then
            n = n + 1
            local can = c.phase ~= "suspended" and not c.curJob
            for wd in pairs(trans.spineMod.ConWanted()) do if not trans.BP.CanBuild(d, wd) then can = false end end
            local x, _, z = spGetUnitPosition(id)
            local v = can and x and math.sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2) + (c.phase == "build" and 200 or 0)      -- (one in the middle of a building: 200 further)
            if v and (not bd or v < bd or v == bd and id < best) then best, bd = id, v end
        end
    end
    if not best or n <= (L.KEEP or 3) then return end
    LC.Release(crew, best)
    CB.Release(trans.CB, best, true)
    CB.Claim(trans.CB, best, "spine")
    trans.spineMod.AdoptCon(best)
    TS.lentN, TS.lentF = (TS.lentN or 0) + 1, frame
    Spring.Echo(string.format("[BND] %s line con %d is lent to the spine: a lab job waited %d s for a builder, %d away (%d on the line, %d so far)", Clock(frame), best, math.floor((frame - s.since) / 30), math.floor(bd), n - 1, TS.lentN))
end

local function MaybeQueueNextCon(frame, res)
    TS.BandsBorrow(frame)
    TS.SpineLend(frame)
    if CFG.LINE_CON_ANY and TS.conOrderOpen and TS.lineConLab and TS.conOpenF and frame - TS.conOpenF > 30
       and (not spGetUnitDefID(TS.lineConLab) or (trans and trans.t2dEating and trans.t2dEating[TS.lineConLab])) and not next(TS.pendingCons) then
        Spring.Echo(string.format("[BND] %s the lab of the open con order is gone: ordered again", Clock(frame)))
        TS.conOrderOpen, TS.lineConLab = false, nil
        TS.lineAirPending = math.max(0, (TS.lineAirPending or 0) - 1)
    end
    if LC.BANDS and TS.conOrderOpen and TS.conOpenF and frame - TS.conOpenF > 90 * 30 then     -- (BANDS: a lost order -- the air lab died, the broker dropped it)
        TS.conOrderOpen = false
        TS.lineAirPending = math.max(0, (TS.lineAirPending or 0) - 1)
        Spring.Echo(string.format("[BND] %s the open con order is 90 s old: given up", Clock(frame)))
    end
    local CF = CFG.CON_FLOAT
    -- JUMP = seconds (2026-12-24, #266, the user's Blitz game: con #9 went to the back of the queue at 5:05, 16 Gators went first, it came out at 6:47 with 1.7k banked; one order open at a
    -- time, so the ahead rule below was shut until the order was given up at 90 s; 8 cons at 6:00 instead of 11-12): one waiting at the back goes to the front when the metal floats, or after that long
    if CF and CF.JUMP and TS.conOrderOpen and TS.conBack and TS.queuedCount > 3 and TS.conOpenF and frame < (CF.UNTIL or 7 * 60 * 30) and frame - TS.conOpenF >= 60
       and (res.metal >= (CF.BANK or 250) or frame - TS.conOpenF >= CF.JUMP * 30) then
        local lab, cd = TS.lineConLab, TS.conBack
        TS.conBack = nil
        local bid = lab and spGetUnitDefID(lab) and Spring.GetUnitIsBuilding(lab)
        if lab and spGetUnitDefID(lab) and not (bid and spGetUnitDefID(bid) == cd) then
            Spring.GiveOrderToUnit(lab, -cd, {}, { "right" })              -- (the one at the back)
            LT.OrderCon(WG, lab, cd, frame, true)
            local lbk = WG and WG.LabBroker
            if lbk and lbk.lb and lbk.LB.Hold then lbk.LB.Hold(lbk.lb, lab, frame + 20 * 30); TS.lineConHeld = lab end
            Spring.Echo(string.format("[LN] %s con #%d waited %d s at the back of the queue: to the front (bank %d)", Clock(frame), TS.queuedCount, math.floor((frame - TS.conOpenF) / 30), res.metal))
        end
    end
    if TS.conOrderOpen or not TS.lastConFrame or not TS.conDefID then return end
    TS.conFloat = CF and frame < (CF.UNTIL or 7 * 60 * 30) and res.metal >= (CF.BANK or 250) and TS.queuedCount >= 3
    -- MORE: with this much unspent the cons come back to back, no units between them (game lu1m: 435-579 in the bank 3:30-4:30, con #6 out at 4:40)
    if TS.conFloat and CF.MORE and res.metal >= CF.MORE then TS.conFloat = 2 end
    local conLab, conDef, conAir = LineConSource()
    if not (conLab and spGetUnitDefID(conLab)) then return end
    if conLab == TS.botLabID and not TS.PackLetsCon() then return end          -- OPENING_PACK
    if CFG.MATCH_FIRST and TS.MF.PauseCons(TS.queuedCount) then return end
    if TS.queuedCount >= CFG.MAX_CONS then return end
    -- DEMAND_GRUNTS PAUSE_CONS: no new con while a scouted shortfall is being answered (the lab makes army units instead)
    if CFG.DEMAND_GRUNTS and CFG.DEMAND_GRUNTS.PAUSE_CONS and frame - (TS.demandShortF or -1e9) <= 60 then return end
    if TS.lineEnded then         -- LINE_UNTIL: a con only while every ground con of the broker is busy
        local cb = trans and trans.CB
        if not cb or CB.NFree(cb, 1, nil, "ground") > 0 or CB.Count(cb, 1, nil, "ground") >= (CFG.LINE_UNTIL_MAX_CONS or 60) then return end
    elseif CFG.SCALE_ROWS and crew and TS.queuedCount >= 3 then
        if frame < (CFG.ROW_START_FRAME or 0) then return end
        -- the share governor (line_transition SHARE_GOV) has paused the eco pipeline: the army is starved of metal, so no new row con either
        if CFG.GOV_ROWS and trans and trans.ecoPaused then return end
        -- rows scale with the unit cap and the map: no con without a lane for it, none past ROW_UNIT_FRAC of the cap
        local maxU, cnt = Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(myTeamID), Spring.GetTeamUnitCount and Spring.GetTeamUnitCount(myTeamID)
        if maxU and cnt and cnt >= maxU * CFG.ROW_UNIT_FRAC then return end
        if not LC.FreeConLane(crew) and not LC.GrowRow(crew) then return end
    end
    local n = TS.queuedCount + 1                    -- the con about to be queued
    if FLD and crew and crew.L.fields and not FLD.WantCon(crew) and not TS.FieldsSpineShort() then return end   -- FIELDS: a con only for a field with room (or the spine)
    if FLD and crew and crew.L.fields and TS.FieldsCanBorrow() and not TS.FieldsSpineShort() then return end      -- FIELDS BORROW: an idle spine con first
    if CFG.CON_HOLD_VP and trans and n >= (CFG.CON_HOLD_VP_FROM or 4) then
        -- which vehicle lab is under way: the first (its nanos queued or its frame up), or VP2 (from VP2's earliest start: it waits for the bank)
        local which
        if trans.vpPhase ~= "done" and (trans.vpPhase == "lab" or trans.vpNanosPending ~= nil) then which = 1
        elseif trans.CFG.VP2 and trans.vpPhase == "done" and trans.vp2Phase ~= "done" and trans.vp2Phase ~= "off"
            and trans.vp2Earliest and frame >= math.max(trans.vp2Earliest, trans.CFG.VP2_MIN_FRAME or 0) then which = 2 end
        if which then
            TS.vpHold = TS.vpHold or {}
            local h = TS.vpHold[which]
            if not h then
                h = { from = frame }; TS.vpHold[which] = h
                Spring.Echo(string.format("[LN] %s con #%d held: vehicle lab %d is under way (CON_HOLD_VP)", Clock(frame), n, which))
            end
            if frame - h.from < (CFG.CON_HOLD_VP_MAX or 1800) then return end
        end
    end
    local HI = CFG.CON_HOLD_INC
    if HI and n >= HI.from and res.metalIncome < HI.inc + (HI.step or 0) * (n - HI.from) and res.metal < (HI.bank or math.huge) then return end
    local since = frame - TS.lastConFrame
    if since < (CFG.CON_GAP[n] or 0) then return end
    if n == 2 and CFG.CON2_AFTER_NANO and distState and BP_PLACER.CountBuilt(distState, "nano") < 1 then return end   -- CON2_AFTER_NANO
    -- BANDS con gate (line_crew LC.BandsSaturated): a new con only once every band con works with a nano (or the bank floats)
    if LC.BANDS and crew and crew.L.isBands and LC.BandCfg("CON_GATE_FROM") and n >= LC.BandCfg("CON_GATE_FROM")
       and res.metal < LC.BandCfg("CON_GATE_BANK") and frame < (LC.BandCfg("CON_GATE_UNTIL") or 1e12) then
        local ok, nb, short = LC.BandsSaturated(crew, LC.BandCfg("CON_GATE_NANOS"))
        if not ok and TS.bandGateN == n and frame - TS.bandGateF >= LC.BandCfg("CON_GATE_MAX_S") * 30 then
            ok = true
            Spring.Echo(string.format("[BND] %s con #%d let through after %ds (CON_GATE_MAX_S)", Clock(frame), n, LC.BandCfg("CON_GATE_MAX_S")))
            TS.bandGateN = nil
        end
        if not ok then
            if TS.bandGateN ~= n then
                TS.bandGateN, TS.bandGateF = n, frame
                Spring.Echo(string.format("[BND] %s con #%d held: %d of %d band cons have no nano in reach yet", Clock(frame), n, short, nb))
            end
            return
        end
        if TS.bandGateN == n then
            Spring.Echo(string.format("[BND] %s con #%d let through after %ds (every band con has a nano)", Clock(frame), n, math.floor((frame - TS.bandGateF) / 30)))
            TS.bandGateN = nil
        end
    end
    local span = CFG.CON_GAP_SPAN
    if span and n >= (span.from or 1) and n <= (span.to or 1e9) and since < (span.s or 0) * 30 then return end
    -- CON_ARMY_GATE (2026-11-30, user: "add some simple gates to how bot cons get made so it gets enough army value"; cons back to back gave
    -- 33 cons by 5:44 and a thin army, which close spawns punish): con #n (n > after) waits until the army is worth per_con x (n - after),
    -- but only while a lab that makes army stands (holding cons before that only banks metal) and before `till`.
    local G = CFG.CON_ARMY_GATE
    if G and n > (G.after or 0) and frame < (G.till or 1e12) and (G.pre_lab or (trans and trans.vpID and spGetUnitDefID(trans.vpID))) then
        local mb = WG and WG.MetalBot
        local av, needV = (mb and mb.armyValue) or 0, (G.per_con or 0) * (n - (G.after or 0))
        local floating = G.float and res.metalStorage and res.metalStorage > 0 and res.metal / res.metalStorage >= G.float
        if av < needV and not floating then          -- (G.float: a floating bank means the army cannot use the metal -- let the con through)
            if TS.armyGateN ~= n then
                TS.armyGateN = n
                Spring.Echo(string.format("[LN] %s con #%d held: army %d < %d (CON_ARMY_GATE)", Clock(frame), n, av, needV))
            end
            return
        end
    end
    local reason
    local need = CFG.CON_INCOME[n]
    if need and res.metalIncome >= need then reason = "income"
    elseif res.metal >= CFG.CON_BANK_TRIGGER then reason = "bank"
    elseif since >= CFG.CON_FALLBACK_FRAMES then reason = "timer" end
    if not reason then return end
    LT.OrderCon(WG, conLab, conDef, frame, conAir or TS.conFloat or nil)          -- (BANDS AIR_CONS: the spine's air lab, ahead of its queue)
    TS.conBack = not (conAir or TS.conFloat) and conDef or nil
    if conAir then TS.lineAirPending = (TS.lineAirPending or 0) + 1 end     -- (only the air cons the line ordered are the line's: the spine orders its own)
    TS.conOrderOpen, TS.conOpenF = true, frame
    if CFG.LINE_CON_ANY then
        TS.lineConLab = conLab
        local lbk = WG and WG.LabBroker
        if (conAir or TS.conFloat) and lbk and lbk.lb and lbk.LB.Hold then      -- (CON_FLOAT: else urgent Gators go in ahead of it, 45-100 s)
            lbk.LB.Hold(lbk.lb, conLab, frame + 20 * 30); TS.lineConHeld = conLab end
    end
    if TS.pack then TS.pack.sinceCon = 0 end
    TS.queuedCount = n
    Spring.Echo(string.format("[LN] %s con #%d queued (reason %s): income %.1f pull %.1f bank %d",
        Clock(frame), n, TS.conFloat and reason .. ", ahead: CON_FLOAT" or reason, res.metalIncome, res.metalPull, res.metal))
end

-- CON_LAB2 (line_transition/con_lab.lua): the second con lab queues line cons like the starter lab -- one open order at a time, the same
-- row / unit-cap gates, CON_GAP's 5 s from its own last con, the bank / income reason
local function MaybeQueueNextCon2(frame, res)
    local lab2 = trans and trans.conLab2ID
    if TS.con2OrderOpen and frame - (TS.con2OpenF or frame) > 60 * 30 then TS.con2OrderOpen = false end   -- (a lost order / a con killed half-built)
    if not lab2 or TS.con2OrderOpen or not TS.conDefID or not spGetUnitDefID(lab2) then return end
    if Spring.GetUnitIsBeingBuilt(lab2) then return end
    if TS.queuedCount >= CFG.MAX_CONS then return end
    if CFG.DEMAND_GRUNTS and CFG.DEMAND_GRUNTS.PAUSE_CONS and frame - (TS.demandShortF or -1e9) <= 60 then return end   -- (PAUSE_CONS)
    if CFG.SCALE_ROWS and crew then
        if CFG.GOV_ROWS and trans.ecoPaused then return end
        local maxU, cnt = Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(myTeamID), Spring.GetTeamUnitCount and Spring.GetTeamUnitCount(myTeamID)
        if maxU and cnt and cnt >= maxU * CFG.ROW_UNIT_FRAC then return end
        if LC.CAP_FULL then return end
        local x, _, z = spGetUnitPosition(lab2)
        if not (x and LC.NearestFreeLane(crew, x, z)) then return end     -- (grows the fan row nearest to this lab when none is free)
    end
    local since = frame - (TS.lastCon2Frame or 0)
    if since < 5 * 30 then return end
    local need = CFG.CON_INCOME[TS.queuedCount + 1]
    if not ((need and res.metalIncome >= need) or res.metal >= CFG.CON_BANK_TRIGGER or since >= CFG.CON_FALLBACK_FRAMES) then return end
    LT.OrderCon(WG, lab2, TS.conDefID, frame)
    TS.con2OrderOpen, TS.queuedCount = true, TS.queuedCount + 1
    TS.con2OpenF = frame
    Spring.Echo(string.format("[LN] %s con #%d queued in the con lab %d: income %.1f bank %d", Clock(frame), TS.queuedCount, lab2,
        res.metalIncome, res.metal))
end

-- The starter bot lab has made its 3 cons: reclaim it (its metal pays for the vehicle lab).  Waits until the air lab
-- is queued (so the metal is wanted) and the lab's queue is empty; nanos in reach do the work (NANO.PRIO.CLEAR).
local function ReclaimStarterLab(frame)
    if not CFG.RECLAIM_STARTER_LAB or TS.labReclaimDone or FLD then return end      -- (FIELDS: lab #1 is the spine's first lab)
    local lab = TS.botLabID
    if not (lab and spGetUnitDefID(lab)) then TS.labReclaimDone = TS.labReclaimStart ~= nil; return end
    if not TS.labReclaimStart then
        if TS.conOrderOpen or TS.queuedCount < CFG.MAX_CONS or FactoryBusy(lab) then return end
        if not (trans and (trans.labFrame or trans.CFG.AIR_LAB == false)) then return end           -- the air lab has not been queued yet (AIR_LAB = false: none comes)
    end
    local NANO = BP_PLACER.NANO
    if not NANO then return end
    if TS.labReclaimStart and frame % 30 ~= 0 then return end
    local x, _, z = spGetUnitPosition(lab)
    if not x then return end
    local used = 0
    for _, n in ipairs(BP_PLACER.NanosInRange(x, z) or {}) do
        if NANO.Reclaim(NANO.PRIO.CLEAR, n, lab) then used = used + 1 end
    end
    if used > 0 and not TS.labReclaimStart then
        TS.labReclaimStart = frame
        Spring.Echo(string.format("[LN] %s starter lab reclaim: %d nano(s) on it", Clock(frame), used))
    end
end

-- Does the starter blueprint hold a nano (con #1's first job)?  Openers without one send con #1 straight to its lane.
local function StarterHasNano()
    if TS.starterHasNano == nil then
        TS.starterHasNano = false
        for _, u in ipairs((BUILD_ORDER and BUILD_ORDER.layout) or {}) do
            if u.n and u.n:find("nanotc") then TS.starterHasNano = true end
        end
    end
    return TS.starterHasNano
end

-- Con #1 starts in the starter's queue (the commander cannot build its nano).  Once that nano stands it
-- takes the nano lane.
local function ReleaseCon1(frame)
    if TS.con1Released or not TS.con1ID then return end
    if not spGetUnitDefID(TS.con1ID) then
        TS.con1Released = true
        crew.reserved[2] = nil           -- con #1 died unreleased: the next con takes the nano lane
        return
    end
    if BP_PLACER.CountBuilt(distState, "nano") < 1 then return end
    if BP_PLACER.GetClaim(distState, TS.con1ID) ~= nil
       and frame - (TS.con1JoinFrame or frame) < CFG.CON1_RELEASE_WAIT then
        return
    end
    BP_PLACER.RemoveBuilder(distState, TS.con1ID)
    crew.reserved[2] = nil
    LC.AddCon(crew, TS.con1ID, 2, LC.LaneRoute(layout, 2))     -- round the west end of the starter, not past the commander
    TS.con1Released, TS.con1ReleaseFrame = true, frame
    TS.starterNanos = BP_PLACER.CountBuilt(distState, "nano")
end

-- ── FIELDS (bar_framework/fields.lua) ───────────────────────────────────────

-- A con out of lab #1: con #1 builds block 1's nanos for the spine; the others take a field that has no builder (the spine when none is free).
-- the spine has fewer of lab #1's cons alive than FIELDS SPINE_CONS (it has no lab of its own to make them until block 2's lab stands)
-- FIELDS: nanos standing anywhere (the spine's block nanos are not the crew's)
local function NanosStanding()
    local nd = UnitDefNames and UnitDefNames.cornanotc
    if not nd then return 0 end
    local n = 0
    for _, uid in ipairs(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), nd.id) or {}) do
        if not Spring.GetUnitIsBeingBuilt(uid) then n = n + 1 end
    end
    return n
end
function TS.FieldsSpineShort()
    local n = 0
    for _, id in ipairs(TS.fieldSpineCons or {}) do if spGetUnitDefID(id) and not (TS.fieldTakenBack and TS.fieldTakenBack[id]) then n = n + 1 end end
    if TS.fieldTakenBack and next(TS.fieldTakenBack) then          -- (SPINE_FIRST_NANOS took con #1 back: the spine waits for SPINE_AGAIN income)
        local K = FLD.CFG
        if not (K.SPINE_AGAIN and (TS.fieldIncome or 0) >= K.SPINE_AGAIN) then return false end
    end
    return n < (FLD.CFG.SPINE_CONS or 0)
end
local function FieldsToSpine(uid, why)
    local SPm = trans and trans.spineOn and trans.spineMod
    if not (SPm and SPm.AdoptCon and SPm.AdoptCon(uid)) then return false end
    if trans then LT.AdoptCon(trans, uid, "spine") end
    TS.fieldSpineCons = TS.fieldSpineCons or {}
    local have = false
    for _, id in ipairs(TS.fieldSpineCons) do if id == uid then have = true end end
    if not have then TS.fieldSpineCons[#TS.fieldSpineCons + 1] = uid end
    Spring.Echo(string.format("[FLD] %s con %d goes to the spine (%s)", Clock(currentFrame), uid, why))
    return true
end
-- STACK_CMDR_HELP_R: the commander's opening lane has nothing left in reach of where it stands -> it guards the nearest con that is building
-- something within that radius (it never walks off for work of its own); a con it guards that stops building or moves away is dropped
function TS.StackCmdrHelp(frame)
    -- (2026-12-20, real game: GUARD made the commander follow the con it helped -- 26-40% moving at 2:30-4:00, 50-80% after the hand-over.  It now
    -- never guards: with nothing of its own in reach it REPAIRs a frame already in its build reach, so it stays where it is like a 300-BP nano.)
    local R = FLD.CFG.STACK_CMDR_HELP_R
    if not (R and commanderID and spGetUnitDefID(commanderID)) then return end
    local static = TS.cmdPhase == "static"
    if not (static or (TS.cmdPhase == "lane" and not TS.stkOpenDone)) then return end
    local cx, _, cz = spGetUnitPosition(commanderID)
    if not cx then return end
    local c = crew.cons[commanderID]
    if c and not static then
        local mine = false
        for _, sl in ipairs(c.lane.slots) do
            if (sl.state == "free" or sl.state == "ordered" or sl.state == "building") and (sl.wx - cx) ^ 2 + (sl.wz - cz) ^ 2 <= 200 * 200 then mine = true; break end
        end
        if mine then
            if TS.stkCmdrHelping then TS.stkCmdrHelping = nil; LC.Resume(crew, commanderID) end
            return
        end
    end
    local cur = TS.stkCmdrHelping
    if cur and spGetUnitDefID(cur) and Spring.GetUnitIsBeingBuilt(cur) then return end           -- still on its frame
    local ud = UnitDefs[spGetUnitDefID(commanderID)]
    local reach = math.min(R, ((ud and ud.buildDistance) or 145) + 24)
    local best, bd
    for _, u in ipairs(Spring.GetUnitsInCylinder(cx, cz, reach + 40, myTeamID) or {}) do
        if Spring.GetUnitIsBeingBuilt(u) then
            local x, _, z = spGetUnitPosition(u)
            local d = x and ((x - cx) ^ 2 + (z - cz) ^ 2)
            if d and (not bd or d < bd) then best, bd = u, d end
        end
    end
    if best then
        if c and not TS.stkCmdrHelping then LC.Suspend(crew, commanderID) end
        spGiveOrderToUnit(commanderID, 40, { best }, {})          -- CMD.REPAIR: assist that frame, from here
        TS.stkCmdrHelping = best
    elseif TS.stkCmdrHelping then
        TS.stkCmdrHelping = nil
        if c then LC.Resume(crew, commanderID) end
    end
end
-- LINE_UNTIL: the line's cons (the commander stays on its lane) go to the con broker once, at the line's time (the block must be open)
function TS.LineUntilTick(frame)
    if not CFG.LINE_UNTIL or TS.lineEnded or frame < CFG.LINE_UNTIL then return end
    if not (crew and trans and trans.CB and trans.nc and not trans.nc.off) then return end
    TS.lineEnded = frame
    if CFG.LINE_UNTIL_GRADUAL then         -- each line con finishes its lane first (TS.LineDrain); new cons go to the broker
        Spring.Echo(string.format("[LN] %s LINE_UNTIL: the line ends -- new cons to the con broker, the line's cons as their lanes run out", Clock(frame)))
        return
    end
    local ids = {}
    for id, c in pairs(crew.cons) do if not c.cmdr then ids[#ids + 1] = id end end
    for _, id in ipairs(ids) do
        LC.Release(crew, id)
        CB.Release(trans.CB, id)              -- (claimed "line": now free for the block's jobs)
        LT.AdoptCon(trans, id, nil)
        Spring.GiveOrderToUnit(id, CMD_STOP, {}, {})
    end
    Spring.Echo(string.format("[LN] %s LINE_UNTIL: the line ends, %d cons to the con broker (the nano-column block's jobs)", Clock(frame), #ids))
end
-- LINE_UNTIL_GRADUAL: past the line's time a line con whose lane has nothing free left goes to the con broker (one a second); the commander stays
-- (2026-12-20, eco_sim: all 21 line cons released at once walked 84% of 5-6 min to the block)
function TS.LineDrain(frame)
    if not (CFG.LINE_UNTIL_GRADUAL and TS.lineEnded and crew and trans and trans.CB) then return end
    for id, c in pairs(crew.cons) do
        if not c.cmdr and c.phase ~= "build" and not c.curJob then
            local free = false
            for _, sl in ipairs(c.lane.slots) do if sl.state == "free" then free = true; break end end
            if not free then
                LC.Release(crew, id)
                CB.Release(trans.CB, id)
                LT.AdoptCon(trans, id, nil)
                Spring.GiveOrderToUnit(id, CMD_STOP, {}, {})
                TS.lineDrained = (TS.lineDrained or 0) + 1
                Spring.Echo(string.format("[LN] %s con %d: its lane is done -- to the con broker (%d so far)", Clock(frame), id, TS.lineDrained))
                return
            end
        end
    end
end
-- the opening's inefficiencies ([STK] walk rows): the commander's moving share and distance, the T1 ground cons' building / moving / idle shares
-- (15-frame samples; "moving" = over 0.5 elmo a frame)
function TS.StackSample(frame)
    local W0 = TS.stkW or { cm = 0, cn = 0, cd = 0, mv = 0, bd = 0, id = 0, n = 0 }
    TS.stkW = W0
    if commanderID and spGetUnitDefID(commanderID) then
        local x, _, z = spGetUnitPosition(commanderID)
        local vx, _, vz = Spring.GetUnitVelocity(commanderID)
        W0.cn = W0.cn + 1
        if math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2) > 0.5 then W0.cm = W0.cm + 1 end
        if TS.stkCX and x then W0.cd = W0.cd + math.sqrt((x - TS.stkCX) ^ 2 + (z - TS.stkCZ) ^ 2) end
        TS.stkCX, TS.stkCZ = x, z
    end
    TS.stkConDef = TS.stkConDef or {}
    for _, uid in ipairs(Spring.GetTeamUnits(myTeamID) or {}) do
        local d = spGetUnitDefID(uid)
        local isCon = d and TS.stkConDef[d]
        if d and isCon == nil then
            local ud = UnitDefs[d]
            isCon = (ud and ud.isBuilder and not ud.isFactory and (ud.speed or 0) > 0 and not ud.canFly and not (ud.customParams and ud.customParams.iscommander)) and true or false
            TS.stkConDef[d] = isCon
        end
        if isCon and not Spring.GetUnitIsBeingBuilt(uid) then
            local vx, _, vz = Spring.GetUnitVelocity(uid)
            W0.n = W0.n + 1
            if Spring.GetUnitIsBuilding(uid) then W0.bd = W0.bd + 1
            elseif math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2) > 0.5 then W0.mv = W0.mv + 1
            else W0.id = W0.id + 1 end
        end
    end
end
-- ECO_CUT.T1_ECO: is the T1 economy built (at most `frac` of the bands' cells still free; again not under twice that)
function TS.T1Full(frame, frac)
    if frame - (TS.t1fF or -1e9) < 60 then return TS.t1Full or false end
    TS.t1fF = frame
    local free, live = 0, 0
    for _, s in ipairs(crew and crew.L and crew.L.slots or {}) do
        if s.state == "free" then free = free + 1; live = live + 1
        elseif s.state == "mex" or s.state == "wind" or s.state == "ordered" or s.state == "building" then live = live + 1 end
    end
    local full = frame > 5 * 1800 and live > 0 and free / live < frac * (TS.t1Full and 2 or 1)
    if full ~= (TS.t1Full or false) then
        TS.t1Full = full
        Spring.Echo(string.format("[ECOCUT] %d:%02d T1 eco %s: %d of %d cells free", math.floor(frame / 1800), math.floor(frame / 30) % 60, full and "FULL, more to the army from here" or "not full any more", free, live))
    end
    return full
end
-- STACK_OPENING's end: at its frame, or when no opening square is left, every builder goes to the block's jobs and the cells / nano rows are
-- registered as the block's (an ordinary T1 "slots" block each, retrofitted later; a nano row with an opening nano is the block's built row)
function TS.StackOpeningEnd(frame)
    local O = crew.L.stackOpening
    local free = 0
    for _, sl in ipairs(crew.L.slots) do if sl.state == "free" or sl.state == "ordered" or sl.state == "building" then free = free + 1 end end
    if frame < O.untilF and free > 0 then return end
    local nc = trans and trans.nc
    if not (nc and nc.blocks and trans.CB) then return end
    TS.stkOpenDone = frame
    O.done = true
    local ids = {}
    for id in pairs(crew.cons) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        local c = crew.cons[id]
        local cmdr = c and c.cmdr
        LC.Release(crew, id)
        if cmdr and FLD.CFG.STACK_CMDR_STATIC then
            StopGuard()
            TS.cmdPhase, TS.stkCmdrHelping = "static", nil     -- STACK_CMDR_STATIC: it stays where it is and assists frames in its reach
        elseif cmdr then
            StopGuard()
            CB.Add(trans.CB, id, spGetUnitDefID(id))
            TS.cmdPhase = "block"
        else
            LT.AdoptCon(trans, id, nil)
            Spring.GiveOrderToUnit(id, CMD_STOP, {}, {})
        end
    end
    local nb, nm, nw = 0, 0, 0
    for _, lane in ipairs(crew.L.lanes) do
        for _, cell in ipairs(lane.stackCells or {}) do
            local cells = {}
            for _, sl in ipairs(lane.slots) do
                if sl.stackJ == cell.j and sl.stackR == cell.r and (sl.state == "mex" or sl.state == "wind") then
                    cells[sl.stackCell] = sl.state
                    if sl.state == "mex" then nm = nm + 1 else nw = nw + 1 end
                end
            end
            nc.blocks[cell.j .. ":" .. cell.r] = { j = cell.j, r = cell.r, kind = "slots", state = "t1done", cells = cells, fixed = true }
            nb = nb + 1
        end
    end
    local rows = 0
    for _, sp in ipairs(crew.L.nanos) do
        if sp.state == "nano" then
            local key = O.col .. ":" .. sp.stackQ
            if not nc.rows[key] then rows = rows + 1 end
            nc.rows[key] = "built"
        end
    end
    Spring.Echo(string.format("[STK] %s opening done (%s): %d cons + the commander to the block's jobs; %d cells (%d mex, %d wind), %d nanos in %d rows (%d free squares left)",
        Clock(frame), frame >= O.untilF and "its time" or "its cells are full", #ids - 1, nb, nm, nw, crew.nNano or 0, rows, free))
end
-- STACK commander boost (2026-12-20, user: "use com to boost out nanos to catch up"; the commander never helped the first nano): while a nano row of
-- the block is going up within FIELDS STACK_BOOST_R of the commander, the commander leaves its broker job and guards that row's builder (300 BP
-- on a 5300-build-time nano: 14 s with a con instead of 62); with no nano row going up it is a free con of the broker again
function TS.StackBoost(frame)
    local cb = trans and trans.CB
    if not (cb and commanderID and spGetUnitDefID(commanderID) and TS.cmdPhase == "block") then return end
    local R = FLD.CFG.STACK_BOOST_R or 0
    if R <= 0 then return end
    local cx, _, cz = spGetUnitPosition(commanderID)
    local best, bd
    for _, st in ipairs((trans.ncSessions and trans.ncSessions.nano) or {}) do
        local b = st.builderID
        if not st.done and b and b ~= commanderID and spGetUnitDefID(b) then
            local x, _, z = spGetUnitPosition(b)
            local d = x and cx and ((x - cx) ^ 2 + (z - cz) ^ 2)
            if d and d <= R * R and (not bd or d < bd) then best, bd = b, d end
        end
    end
    if best then
        if TS.stkBoost ~= best and (TS.stkBoost or CB.Seize(cb, commanderID, "stkboost")) then      -- (already held: just the new row)
            Guard(best)
            TS.stkBoost = best
            TS.stkBoostN = (TS.stkBoostN or 0) + 1
            Spring.Echo(string.format("[STK] %s commander boosts the nano row of con %d (%d)", Clock(frame), best, TS.stkBoostN))
        end
    elseif TS.stkBoost then
        StopGuard()
        CB.Release(cb, commanderID, true)
        TS.stkBoost = nil
    end
end
-- STACK milestones ([STK] rows): full T1 = no T1 build front can open a row (unit budget, map edge) and no T1 block is going up; full T2 = no T1
-- eco block is left to retrofit and none is being retrofitted.  Every 30 s also a status row.
function TS.StackMilestones(frame, res)
    local nc = trans and trans.nc
    if not (nc and nc.fronts and not nc.off) then return end
    local t1Open, t1Left, t2Left, retroOn = false, 0, 0, 0
    local cnt = { mex = 0, wind = 0, moho = 0, fusion = 0, nano = 0 }
    local budget = trans.CFG.NC_UNIT_FRAC * ((Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(myTeamID)) or 3000)
    local room = (nc.ecoUnits or 0) + (nc.added or 0) + 24 <= budget          -- (fronts.lua Startable: a build block needs 24 units of room)
    for _, f in ipairs(nc.fronts) do if f.kind == "build" and not f.done and room then t1Open = true end end
    for _, b in pairs(nc.blocks) do
        if b.state == "t1" then t1Left = t1Left + 1 end
        if b.kind ~= "conlab" and b.kind ~= "lab" and b.kind ~= "airlab" and b.kind ~= "rsv" and b.kind ~= "nursery" and b.kind ~= "estor" then
            if b.state == "t1done" or b.state == "redo" then t2Left = t2Left + 1 end
            if b.state == "retro" then retroOn = retroOn + 1 end
        end
    end
    for _, uid in ipairs(Spring.GetTeamUnits(myTeamID) or {}) do
        local d = UnitDefs[spGetUnitDefID(uid) or -1]
        local n = d and d.name
        if n and not Spring.GetUnitIsBeingBuilt(uid) then
            if n == "cormex" then cnt.mex = cnt.mex + 1 elseif n == "corwin" then cnt.wind = cnt.wind + 1
            elseif n == "cormoho" then cnt.moho = cnt.moho + 1 elseif n == "corfus" then cnt.fusion = cnt.fusion + 1
            elseif n == "cornanotc" then cnt.nano = cnt.nano + 1 end
        end
    end
    local inc = res and (res.metalIncomeS or res.metalIncome) or 0
    local what = string.format("%d mex, %d wind, %d moho, %d fusion, %d nano, income %.0f m/s, eco units %d of %d", cnt.mex, cnt.wind, cnt.moho,
        cnt.fusion, cnt.nano, inc, nc.ecoUnits or 0, math.floor(trans.CFG.NC_UNIT_FRAC * ((Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(myTeamID)) or 3000)))
    -- (by counts: at the unit cap blocks stay "going up" / "retrofitting" for good, so the front states never clear)
    local t1n, t2n = cnt.mex + cnt.wind, cnt.moho + cnt.fusion
    if not TS.stkBlockFull and (nc.ecoUnits or 0) >= 0.95 * budget then
        TS.stkBlockFull = frame
        Spring.Echo(string.format("[STK] %s BLOCK FULL (eco units at 95%% of the budget): %s", Clock(frame), what))
    end
    if t1n > (TS.stkT1Max or 0) then TS.stkT1Max, TS.stkT1MaxF, TS.stkT1MaxWhat = t1n, frame, what end
    if not TS.stkT1Peak and (TS.stkT1Max or 0) >= 100 and t1n < 0.9 * TS.stkT1Max then
        TS.stkT1Peak = TS.stkT1MaxF
        Spring.Echo(string.format("[STK] %s T1 PEAK was at %s: %s", Clock(frame), Clock(TS.stkT1MaxF), TS.stkT1MaxWhat))
    end
    if not TS.stkFullT2 and nc.t2 and t2n > 50 and t1n <= 0.02 * t2n then
        TS.stkFullT2 = frame
        Spring.Echo(string.format("[STK] %s FULL T2 (T1 eco under 2%% of T2): %s", Clock(frame), what))
    end
    -- [STKD] (2026-12-20, real games: 15-36 block sessions sat "going up" for minutes from ~7-8 min, eco_sim never): every 60 s, the block sessions
    -- older than 60 s -- the builder's position and first command, its next unbuilt item, how far, and whether the engine would place it there
    if frame % 1800 == 0 then
        TS.stkSesSeen = TS.stkSesSeen or {}
        local shown, old, cmdCount = 0, 0, {}
        for _, st in ipairs((trans.ncSessions and trans.ncSessions.build) or {}) do
            if not st.done then
                TS.stkSesSeen[st] = TS.stkSesSeen[st] or frame
                if frame - TS.stkSesSeen[st] >= 1800 then
                    old = old + 1
                    local b = st.builderID
                    local bx, bz
                    if b then local px, _, pz = spGetUnitPosition(b); bx, bz = px, pz end      -- (not `b and f()`: that keeps one return value)
                    local cmds = b and Spring.GetUnitCommands and Spring.GetUnitCommands(b, 1)
                    local c1 = cmds and cmds[1]
                    local cid = c1 and (c1.id or c1[1]) or "none"
                    cmdCount[tostring(cid)] = (cmdCount[tostring(cid)] or 0) + 1
                    local it, nb = nil, 0
                    for _, q in ipairs(st.queue or {}) do
                        if not q.built and q.status ~= "built" then nb = nb + 1; it = it or q end
                    end
                    if shown < 6 and it and bx then
                        shown = shown + 1
                        local d = math.sqrt((bx - it.wx) ^ 2 + (bz - it.wz) ^ 2)
                        local tb = Spring.TestBuildOrder(it.defID, it.wx, Spring.GetGroundHeight(it.wx, it.wz) or 0, it.wz, 0)
                        local vx, _, vz = Spring.GetUnitVelocity(b)
                        local onIt = {}
                        for _, u in ipairs(Spring.GetUnitsInCylinder(it.wx, it.wz, 40) or {}) do
                            local ud = UnitDefs[spGetUnitDefID(u) or -1]
                            onIt[#onIt + 1] = (ud and ud.name or "?") .. (Spring.GetUnitIsBeingBuilt(u) and "*" or "")
                        end
                        local ctgt = ""
                        if c1 and c1.params and c1.params[3] and (c1.id or 0) < 0 then
                            local cx, cz = c1.params[1], c1.params[3]
                            ctgt = string.format(" -> %s at (%d, %d) %d away, TestBuildOrder %s", (UnitDefs[-c1.id] or {}).name or "?", cx, cz,
                                math.sqrt((bx - cx) ^ 2 + (bz - cz) ^ 2), tostring(Spring.TestBuildOrder(-c1.id, cx, Spring.GetGroundHeight(cx, cz) or 0, cz, 0)))
                        end
                        cid = tostring(cid) .. ctgt .. " | on the next item: " .. (#onIt > 0 and table.concat(onIt, ",") or "nothing")
                        Spring.Echo(string.format("[STKD] %s session of con %d (%d s old): at (%d, %d) moving %.1f, first command %s; %d items left, next %s at (%d, %d) %d away, status %s, TestBuildOrder %s",
                            Clock(frame), b, (frame - TS.stkSesSeen[st]) / 30, bx, bz, math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2), tostring(cid), nb,
                            (UnitDefs[it.defID] or {}).name or "?", it.wx, it.wz, d, tostring(it.status), tostring(tb)))
                    end
                end
            end
        end
        if old > 0 then
            local parts = {}
            for k, v in pairs(cmdCount) do parts[#parts + 1] = k .. "x" .. v end
            table.sort(parts)
            Spring.Echo(string.format("[STKD] %s %d block sessions older than 60 s; their builders' first commands: %s", Clock(frame), old, table.concat(parts, " ")))
        end
    end
    if frame % 900 == 0 and TS.stkW then
        local W0 = TS.stkW
        Spring.Echo(string.format("[STK] %s walk: commander moving %d%% (%d elmos in 30 s); T1 ground cons building %d%%, moving %d%%, idle %d%%",
            Clock(frame), W0.cn > 0 and math.floor(100 * W0.cm / W0.cn) or 0, W0.cd, W0.n > 0 and math.floor(100 * W0.bd / W0.n) or 0,
            W0.n > 0 and math.floor(100 * W0.mv / W0.n) or 0, W0.n > 0 and math.floor(100 * W0.id / W0.n) or 0))
        TS.stkW = nil
    end
    if frame % 900 == 0 then
        Spring.Echo(string.format("[STK] %s status: %s; T1 fronts open %s, T1 blocks going up %d, T1 eco blocks left to retrofit %d (%d retrofitting), t2 %s",
            Clock(frame), what, tostring(t1Open), t1Left, t2Left, retroOn, tostring(nc.t2)))
    end
end
-- FIELDS BORROW: the spine has an idle con to lend (more than BORROW_KEEP idle)
function TS.FieldsCanBorrow()
    local SPm = FLD and FLD.CFG.BORROW and trans and trans.spineOn and trans.spineMod
    return (SPm and SPm.PoolCount and trans.CB and SPm.PoolCount().idle > (FLD.CFG.BORROW_KEEP or 0)) and true or false
end
function TS.FieldsCon(uid)
    if not TS.con1ID then TS.con1ID, TS.con1JoinFrame, TS.con1Released, TS.con1ReleaseFrame = uid, currentFrame, true, currentFrame end
    if crew.L.stack then      -- STACK: every con drives off lab #1's pad, then is a free con of the broker (FieldsTick)
        local x, _, z = spGetUnitPosition(uid)
        local ex, ez
        if x then ex, ez = FLD.ExitPoint(x, z) end
        if ex then spGiveOrderToUnit(uid, 10, { ex, Spring.GetGroundHeight(ex, ez) or 0, ez }, {}) end      -- CMD.MOVE
        TS.stackExits = TS.stackExits or {}
        TS.stackExits[uid] = currentFrame
        return
    end
    if TS.FieldsSpineShort() and trans and trans.spineOn then
        -- off the lab's pad first (the lab builds nothing while a unit stands on it), then to the spine (FieldsTick)
        local x, _, z = spGetUnitPosition(uid)
        local ex, ez
        if x then ex, ez = FLD.ExitPoint(x, z) end
        TS.fieldSpineCons = TS.fieldSpineCons or {}
        TS.fieldSpineCons[#TS.fieldSpineCons + 1] = uid          -- (counted now: the next con goes to a field)
        TS.fieldExits = TS.fieldExits or {}
        TS.fieldExits[uid] = currentFrame
        if ex then spGiveOrderToUnit(uid, 10, { ex, Spring.GetGroundHeight(ex, ez) or 0, ez }, {}) end      -- CMD.MOVE
        Spring.Echo(string.format("[FLD] %s con #%d (%d) drives off the lab's pad for the spine", Clock(currentFrame), TS.conCount, uid))
        return
    end
    local x, _, z = spGetUnitPosition(uid)
    local lane = FLD.PickField(crew, x, z)
    if lane and LC.AddCon(crew, uid, lane) then
        if trans then LT.AdoptCon(trans, uid, "line") end
        return
    end
    if FieldsToSpine(uid, "no field has room") then return end
    if LC.AddCon(crew, uid, lane or 1) and trans then LT.AdoptCon(trans, uid, "line") end     -- (no spine: a field after all)
end

-- Every 10 frames: the [FLD] status row; lab #1 let go (every field has its con / the army is short / RELEASE_AT); a con whose field is done
-- takes a field with no builder, else joins the spine.
function TS.FieldsTick(frame, res)
    if not (FLD and crew and crew.L.fields) then return end
    FLD.SetRes(res)
    if crew.L.stack then
        FLD.SetCB(trans and trans.CB, CB)
        for uid, f0 in pairs(TS.stackExits or {}) do
            local x, _, z = spGetUnitPosition(uid)
            local lx, _, lz = spGetUnitPosition(TS.botLabID or -1)
            if not x then TS.stackExits[uid] = nil
            elseif (lx and (x - lx) ^ 2 + (z - lz) ^ 2 >= 120 * 120) or frame - f0 >= 240 then
                TS.stackExits[uid] = nil
                if crew.L.stackOpening and not TS.stkOpenDone then
                    local lane = TS.stkNanoCon and 3 or 2                    -- con #1 is the nano-lane con, the rest work the con cells
                    if lane == 2 then TS.stkNanoCon = uid end
                    LC.AddCon(crew, uid, lane)
                    Spring.Echo(string.format("[STK] %s con %d starts the opening's %s", Clock(frame), uid, lane == 2 and "nano lane" or "con cells"))
                else
                    if trans then LT.AdoptCon(trans, uid, nil) end
                    Spring.Echo(string.format("[STK] %s con %d joins the block's jobs (%d cons)", Clock(frame), uid, TS.conCount or 0))
                end
            end
        end
        if frame % 30 == 0 then TS.StackMilestones(frame, res) end
        if frame % 30 == 0 and crew.L.stackOpening and not TS.stkOpenDone then TS.StackOpeningEnd(frame) end
        if frame % 15 == 0 then TS.StackBoost(frame) end
        if frame % 15 == 0 then TS.StackSample(frame) end
        if frame % 30 == 0 then TS.StackCmdrHelp(frame) end
        return
    end
    FLD.Status(crew, frame)
    if frame % 30 == 0 then FLD.Grow(crew, frame) end
    if frame % 15 == 0 then FLD.HelpFrames(crew, BP_PLACER.NANO, BP_PLACER.NanosInRange) end
    local K = FLD.CFG
    local lab = TS.botLabID
    TS.fieldsLabID = TS.fieldsLabID or lab
    if lab and not TS.fieldsReleased and spGetUnitDefID(lab) and not Spring.GetUnitIsBeingBuilt(lab) then
        local fieldCons = 0
        for _, c in pairs(crew.cons) do if not c.cmdr then fieldCons = fieldCons + 1 end end
        local why
        if not FLD.WantCon(crew) and not TS.FieldsSpineShort() and not TS.conOrderOpen and not FactoryBusy(lab) then why = "every field has its cons"
        elseif K.RELEASE_ON_DEMAND and CFG.DEMAND_GRUNTS and fieldCons >= (tonumber(K.RELEASE_ON_DEMAND) or 0)
               and frame - (TS.demandShortF or -1e9) <= 60 then why = "the army is short (DEMAND_GRUNTS)"
        elseif K.RELEASE_AT and frame >= K.RELEASE_AT then why = "RELEASE_AT" end
        if why then
            TS.fieldsReleased = frame
            TS.fieldsLabID = lab
            TS.botLabID = nil
            if trans then LT.FieldsHandOver(trans, lab, frame) end
            Spring.Echo(string.format("[FLD] %s lab #1 (%d) released to the army: %s (cons out %d, %d in the fields)", Clock(frame), lab, why,
                TS.conCount or 0, fieldCons))
        end
    end
    -- cons driving off lab #1's pad for the spine: they join it once 120 from the lab (or after 8 s)
    for uid, f0 in pairs(TS.fieldExits or {}) do
        local x, _, z = spGetUnitPosition(uid)
        local lx, _, lz = spGetUnitPosition(TS.fieldsLabID or lab or -1)
        local away = x and lx and ((x - lx) ^ 2 + (z - lz) ^ 2 >= 120 * 120)
        if not x then TS.fieldExits[uid] = nil
        elseif away or frame - f0 >= 240 then
            TS.fieldExits[uid] = nil
            FieldsToSpine(uid, away and "block nanos, off the pad" or "block nanos (pad timeout)")
        end
    end
    if frame % 30 ~= 0 then return end
    local SPm = trans and trans.spineOn and trans.spineMod
    TS.fieldIncome = res and (res.metalIncomeS or res.metalIncome) or TS.fieldIncome
    -- SPINE_FIRST_NANOS: con #1 has built the block's first nanos (with the commander): it takes the nearest field now
    if K.SPINE_FIRST_NANOS and not TS.fieldTakenBack and SPm and trans.CB and NanosStanding() >= K.SPINE_FIRST_NANOS then
        local c1 = TS.fieldSpineCons and TS.fieldSpineCons[1]
        if c1 and spGetUnitDefID(c1) then
            local x, _, z = spGetUnitPosition(c1)
            local lane = x and FLD.PickField(crew, x, z)
            local mexD = UnitDefNames and UnitDefNames.cormex
            local uid = lane and (CB.TakeAny(trans.CB, "fields", { defID = mexD and mexD.id, kind = "ground", near = { x, z }, allowBlock = true }))
            if uid then
                TS.fieldTakenBack = { [uid] = frame }
                if LC.AddCon(crew, uid, lane) then
                    TS.fieldBorrowed = TS.fieldBorrowed or {}
                    TS.fieldBorrowed[uid] = frame
                    Spring.Echo(string.format("[FLD] %s con %d leaves block 1 for field %d (%d nano(s) stand)", Clock(frame), uid, lane, NanosStanding()))
                else
                    CB.GiveBack(trans.CB, uid, "fields")
                end
            end
        end
    end
    -- FIELDS BORROW: a field with room takes a free spine con (one a second) before anything makes a new con
    if TS.FieldsCanBorrow() then
        local lane = FLD.PickField(crew)
        if lane then
            local first = LC.FirstFree(crew.L.lanes[lane])
            local mex = UnitDefNames and UnitDefNames.cormex
            local uid = first and (CB.TakeAny(trans.CB, "fields", { defID = mex and mex.id, kind = "ground", near = { first.wx, first.wz } }))
            if uid then
                local cx, _, cz = spGetUnitPosition(uid)
                lane = FLD.PickField(crew, cx, cz) or lane
                if LC.AddCon(crew, uid, lane) then
                    TS.fieldBorrowed = TS.fieldBorrowed or {}
                    TS.fieldBorrowed[uid] = frame
                    TS.fieldBorrowN = (TS.fieldBorrowN or 0) + 1
                    Spring.Echo(string.format("[FLD] %s borrows spine con %d for field %d (%d borrowed so far)", Clock(frame), uid, lane, TS.fieldBorrowN))
                else
                    CB.GiveBack(trans.CB, uid, "fields")
                end
            end
        end
    end
    for id, c in pairs(crew.cons) do
        if not c.cmdr and crew.lanesDone[c.lane.id] and c.phase ~= "suspended" and c.phase ~= "build" and not c.curJob then
            local cx, _, cz = spGetUnitPosition(id)
            local from = c.lane.id
            local to = FLD.PickField(crew, cx, cz, from)
            LC.Release(crew, id)
            if to and LC.AddCon(crew, id, to) then
                Spring.Echo(string.format("[FLD] %s con %d: field %d done, takes field %d", Clock(frame), id, from, to))
            elseif TS.fieldBorrowed and TS.fieldBorrowed[id] then         -- a borrowed spine con goes back to the pool it came from
                TS.fieldBorrowed[id] = nil
                CB.GiveBack(trans.CB, id, "fields")
                Spring.Echo(string.format("[FLD] %s con %d: field %d done, no field left -- back to the spine", Clock(frame), id, from))
            elseif SPm and SPm.AdoptCon and SPm.AdoptCon(id) then
                if trans then LT.AdoptCon(trans, id, "spine") end
                Spring.Echo(string.format("[FLD] %s con %d: field %d done, no field left -- it joins the spine", Clock(frame), id, from))
            end
            break           -- (one per tick: crew.cons changed)
        end
    end
end

-- ── Commander ────────────────────────────────────────────────────────────────

local function JoinLane(why)
    if FLD and crew and crew.L.stack and crew.L.stackOpening and not TS.stkOpenDone then      -- STACK_OPENING: the commander's cells first
        StopGuard()
        BP_PLACER.RemoveBuilder(distState, commanderID)
        LC.AddCommander(crew, commanderID)
        TS.cmdPhase = "lane"
        Spring.Echo(string.format("[STK] %s commander starts the opening's cells (%s)", Clock(currentFrame), why))
        return
    end
    if FLD and crew and crew.L.stack then
        StopGuard()
        BP_PLACER.RemoveBuilder(distState, commanderID)
        if trans and trans.CB then CB.Add(trans.CB, commanderID, spGetUnitDefID(commanderID)) end
        TS.cmdPhase = "block"
        Spring.Echo(string.format("[STK] %s commander joins the block's jobs (%s)", Clock(currentFrame), why))
        return
    end
    StopGuard()
    BP_PLACER.RemoveBuilder(distState, commanderID)
    LC.AddCommander(crew, commanderID)
    TS.cmdPhase = "lane"
    Spring.Echo(string.format("[LN] %s commander joins its lane (%s)", Clock(currentFrame), why))
end

-- Is con #1 placing a nano right now (the starter's, through the placer, or one from its lane)?
local function Con1BuildsNano()
    local id = TS.con1ID
    if not (id and spGetUnitDefID(id)) then return false end
    -- STACK_HELP_R (user 2026-12-20: "The com walks away from the second nano and then needs to walk all the way to it and then back"): only a nano
    -- this close to the commander counts
    local HR = FLD and crew and crew.L.stack and FLD.CFG.STACK_HELP_R
    if HR and commanderID then
        local c0 = crew.cons[id]
        local s0 = c0 and c0.target
        local cx, _, cz = spGetUnitPosition(commanderID)
        if not (s0 and cx and s0.cls == "nano" and (s0.wx - cx) ^ 2 + (s0.wz - cz) ^ 2 <= HR * HR) then return false end
    end
    if not TS.con1Released then
        local claim = BP_PLACER.GetClaim(distState, id)
        return claim ~= nil and claim.cls == "nano"
    end
    local c = crew.cons[id]
    if not c and FLD and crew.L.fields then          -- FIELDS: con #1 is the spine's (block 1's nanos): what is it building?
        local b = Spring.GetUnitIsBuilding(id)
        local nd = UnitDefNames and UnitDefNames.cornanotc
        return (b and nd and spGetUnitDefID(b) == nd.id) and true or false
    end
    local s = c and c.target
    return s ~= nil and s.cls == "nano" and (s.state == "ordered" or s.state == "building")
end

-- Is any starter item left that the commander is going to place?  A claim, the order the placer has already
-- queued behind it (shiftNext: that item is "reserved" and so invisible to HasClaimable, which used to send the
-- commander to its lane right after the lab and skip the winds), or any unfinished item it can build.
-- Latest-frame cap so one stuck item cannot hold it forever.
local STARTER_MAX_FRAMES = 4 * 60 * 30
local function CommanderHasStarterWork(frame, res)
    if frame > STARTER_MAX_FRAMES then return false end
    if BP_PLACER.GetClaim(distState, commanderID) ~= nil then return true end
    if distState.shiftNext and distState.shiftNext[commanderID] then return true end
    if BP_PLACER.HasClaimable(distState, commanderID, frame, res) then return true end
    local def = spGetUnitDefID(commanderID)
    for _, it in ipairs(distState.queue) do
        if it.act ~= "reclaim" and it.status ~= "built" and it.status ~= "skipped"
           and (it.reservedBy == commanderID or (not it.claimedBy and BP_PLACER.CanBuild(def, it.defID))) then
            return true
        end
    end
    return false
end

-- CMDR_ASSIST_LAB (opener study 2026-11-27): with cons on repeat and no nanos, build power binds from ~2:00 while metal and energy pile
-- up; the commander's 300 BP on the starter lab triples the con rate.  It leaves its lane (suspended, a half-built item is resumed later)
-- while both resources are in surplus against what the builders pull, and goes back when either is short.  True = the commander is assisting.
local function UpdateCommanderAssist(frame, res)
    local A = CFG.CMDR_ASSIST_LAB
    if not A or not crew then return false end
    local lab = TS.botLabID
    local labOk = lab and spGetUnitDefID(lab) and not Spring.GetUnitIsBeingBuilt(lab)
    local tau, minF = A.TAU or 60, (A.MIN_S or 10) * 30
    local rm = ((res.metalIncomeS or res.metalIncome) + res.metal / tau) / math.max(res.metalPullS or res.metalPull, 1)
    local re = ((res.energyIncomeS or res.energyIncome) + res.energy / tau) / math.max(res.energyPullS or res.energyPull, 1)
    local r = math.min(rm, re)
    -- the lab is making something (between two cons for under 3 s counts: the next one is queued within a tick or two)
    if FactoryBusy(lab) then TS.labBusyAt = frame end
    local making = TS.labBusyAt ~= nil and frame - TS.labBusyAt <= 90
    if TS.cmdPhase == "assist" then
        local why = (not labOk and "lab gone") or (frame >= (A.UNTIL or 1e12) and "time") or (not making and "no cons")
                    or (frame - TS.assistFrom >= minF and r < (A.OFF or 0.9) and string.format("short (m %.2f e %.2f)", rm, re))
        if not why then return true end
        StopGuard()
        LC.Resume(crew, commanderID)
        TS.cmdPhase, TS.assistTo = "lane", frame
        TS.assistS = (TS.assistS or 0) + (frame - TS.assistFrom) / 30
        Spring.Echo(string.format("[LN] %s commander back to its lane: %s (assisted %.0f s in all)", Clock(frame), why, TS.assistS))
        return false
    end
    if TS.cmdPhase ~= "lane" or not labOk or not making or frame >= (A.UNTIL or 1e12) then return false end
    if frame - (TS.assistTo or -1e12) < minF or r < (A.ON or 1.1) then return false end
    local c = crew.cons[commanderID]
    if not c or c.phase == "help" or c.phase == "suspended" then return false end
    LC.Suspend(crew, commanderID)
    StopGuard()
    Guard(lab)
    TS.cmdPhase, TS.assistFrom = "assist", frame
    Spring.Echo(string.format("[LN] %s commander assists the starter lab: surplus m %.2f e %.2f (bank %d / %d)", Clock(frame), rm, re, res.metal, res.energy))
    return true
end

-- The commander builds its own lane.  It only helps con #1 (guard) while con #1 is placing one of the first
-- NANOS_HELPED nanos, and goes back to its slots between items once they stand.
local function UpdateCommander(frame, res)
    if not commanderID or not spGetUnitDefID(commanderID) then commanderID = nil; return end
    if TS.cmdPhase == "starter" then
        if CommanderHasStarterWork(frame, res) then return end
        -- Starter placed.  If the bot lab is still on con #1, help it (guard the lab) before the lane.
        if CFG.CMDR_HELP_CON1 ~= false and not TS.con1ID and TS.botLabID and spGetUnitDefID(TS.botLabID) then
            StopGuard()
            Guard(TS.botLabID)
            TS.cmdPhase = "lab"
            Spring.Echo(string.format("[LN] %s starter placed, commander helps the lab with con #1", Clock(frame)))
            return
        end
        JoinLane("starter placed")
        return
    end
    if TS.cmdPhase == "lab" then
        if TS.con1ID or not (TS.botLabID and spGetUnitDefID(TS.botLabID)) then JoinLane("con #1 out") end
        return
    end
    if UpdateCommanderAssist(frame, res) then return end
    local c = crew.cons[commanderID]
    if not c then return end
    local nanos = (FLD and crew.L.fields) and NanosStanding() or (BP_PLACER.CountBuilt(distState, "nano") + crew.nNano)
    if CFG.CMDR_RADAR and not TS.cmdRadarQueued and nanos >= CFG.CMDR_RADAR_NANOS and c.phase ~= "help" then
        local rd = UnitDefNames and UnitDefNames[CFG.CMDR_RADAR]
        local cx, _, cz = spGetUnitPosition(commanderID)
        if rd and cx then
            -- the nearest free spot (rings of 8 around the commander, 120 .. 480 elmos out)
            local site
            for r = 120, 480, 90 do
                for k = 0, 7 do
                    local a = k * math.pi / 4
                    local x, z = BP_PLACER.SnapToBuildGrid(rd.id, cx + r * math.cos(a), cz + r * math.sin(a), 0)
                    if Spring.TestBuildOrder(rd.id, x, Spring.GetGroundHeight(x, z) or 0, z, 0) ~= 0 then site = { x = x, z = z }; break end
                end
                if site then break end
            end
            if site then
                LC.QueueJob(crew, commanderID, { name = rd.name, x = site.x, z = site.z, f = 0, tag = "cmdradar" })
                TS.cmdRadarQueued = true
                TS.cmdRadarF = frame                   -- (CMDR_RADAR_EVERY waits 60 s after this one)
                Spring.Echo(string.format("[LN] %s commander builds a %s (nanos %d)", Clock(frame), rd.name, nanos))
            end
        end
    end
    -- CMDR_RADAR_EVERY (2026-12-16, user: "we should have seen that raid earlier, have the comander make raders every few in the line so we get
    -- better covrage further up"): after the first radar, whenever the commander working its lane is more than DIST from every radar tower we
    -- have, it queues another one beside it (the nearest free spot, as the first one), at most MAX, one at a time.  { DIST = 1200, MAX = 6 }
    local RE = CFG.CMDR_RADAR_EVERY
    if RE and TS.cmdRadarQueued and c.phase ~= "help" and frame % 30 == 0 and (TS.cmdRadarN or 0) < (RE.MAX or 6)
       and frame - (TS.cmdRadarF or -1e9) >= 60 * 30 then
        local rd = UnitDefNames and UnitDefNames[CFG.CMDR_RADAR]
        local cx, _, cz = spGetUnitPosition(commanderID)
        if rd and cx then
            local nearest = 1e9
            for _, uid in ipairs(Spring.GetTeamUnitsByDefs(myTeamID, { rd.id }) or {}) do
                local x, _, z = spGetUnitPosition(uid)
                if x then nearest = math.min(nearest, math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)) end
            end
            if nearest > (RE.DIST or 1200) then
                local site
                for r = 120, 480, 90 do
                    for k = 0, 7 do
                        local a = k * math.pi / 4
                        local x, z = BP_PLACER.SnapToBuildGrid(rd.id, cx + r * math.cos(a), cz + r * math.sin(a), 0)
                        if Spring.TestBuildOrder(rd.id, x, Spring.GetGroundHeight(x, z) or 0, z, 0) ~= 0 then site = { x = x, z = z }; break end
                    end
                    if site then break end
                end
                if site then
                    LC.QueueJob(crew, commanderID, { name = rd.name, x = site.x, z = site.z, f = 0, tag = "cmdradar" })
                    TS.cmdRadarN, TS.cmdRadarF = (TS.cmdRadarN or 0) + 1, frame
                    Spring.Echo(string.format("[LN] %s commander builds line radar %d (nearest radar %.0f away)", Clock(frame), TS.cmdRadarN, nearest))
                end
            end
        end
    end
    if c.phase == "help" then
        if nanos >= CFG.NANOS_HELPED or not Con1BuildsNano() then
            StopGuard()
            c.phase, c.target = "idle", nil
            Spring.Echo(string.format("[LN] %s commander back to its lane (nanos %d)", Clock(frame), nanos))
        end
    elseif nanos < CFG.NANOS_HELPED and Con1BuildsNano() then
        -- The commander is nearly always mid-item (its crew starts the next one at once), so hold it: it
        -- finishes the item it is on, goes idle, and only then guards con #1.
        if c.phase == "idle" then
            c.hold = nil
            Guard(TS.con1ID)
            c.phase = "help"
            Spring.Echo(string.format("[LN] %s commander helps con #1 with a nano (nanos %d)", Clock(frame), nanos))
        else
            c.hold = true
        end
    else
        c.hold = nil
    end
end

-- LINE_CLICK_v2: once the commander is in its lane, commander_guard walks it away from armed enemies near it (the
-- crew is suspended meanwhile and takes it back when the area is quiet) and cloaks it whenever energy allows.
-- CMDR_HIDE: the hiding spot -- just outside the nano-column block's long side farthest from the enemy, within nano reach (nil until the block is placed)
local function CommanderHideSpot()
    if TS.hideX then return TS.hideX, TS.hideZ end
    if CFG.CMDR_HIDE_AT == "spine" then
        -- behind the spine's rearmost block (away from the enemy), within its nanos' reach; nil until a block stands
        local SP = (WG and WG.Spine) or SPINE
        local geo, blocks
        if SP and SP.Front then geo, blocks = SP.Front() end
        if not (geo and blocks and #blocks > 0) then return nil end
        local best, bu
        for _, b in ipairs(blocks) do
            local u = b.x * geo.dx + b.z * geo.dz
            if not bu or u < bu then best, bu = b, u end
        end
        local x, z = best.x - geo.dx * 260, best.z - geo.dz * 260
        local mx, mz = Game.mapSizeX or 12288, Game.mapSizeZ or 12288
        x, z = math.max(300, math.min(mx - 300, x)), math.max(300, math.min(mz - 300, z))
        TS.hideX, TS.hideZ = x, z
        Spring.Echo(string.format("[LN] commander hiding spot: behind the spine at (%d, %d)", x, z))
        return x, z
    end
    local nc = trans and trans.nc
    local L = nc and nc.L
    if not L then return nil end
    local mb = WG and WG.MetalBot or {}
    local fx, fz = mb.foeX, mb.foeZ
    -- the two long sides at the origin row (the fronts grow along a, so the ends are not free for long)
    local w, OFF = L.width, 56
    local cands = { { a = 0, c = -OFF }, { a = 0, c = w + OFF } }
    local best, bd
    for _, p in ipairs(cands) do
        local x, z = L.World(p.a, p.c)
        local mx, mz = Game.mapSizeX or 12288, Game.mapSizeZ or 12288
        if x > 300 and z > 300 and x < mx - 300 and z < mz - 300 then
            local d = fx and ((x - fx) ^ 2 + (z - fz) ^ 2) or 0
            if not bd or d > bd then best, bd = { x, z }, d end
        end
    end
    if not best then return nil end
    TS.hideX, TS.hideZ = best[1], best[2]
    return TS.hideX, TS.hideZ
end

local function UpdateCommanderSafety(frame, res)
    if not (CG and crew and commanderID and TS.cmdPhase == "lane") then return end
    if not (CFG.CMDR_EVADE or CFG.CMDR_CLOAK) then return end
    local mb = WG and WG.MetalBot or {}
    local retire = CFG.CMDR_RETIRE_FRAME and mb.homeX ~= nil
                   and (frame >= CFG.CMDR_RETIRE_FRAME or (crew.lanesDone and crew.lanesDone[1] ~= nil))
    local hx, hz
    if CFG.CMDR_HIDE and crew.lanesDone and crew.lanesDone[1] ~= nil then
        hx, hz = CommanderHideSpot()
        -- no block (nano cols off or no room): commander_guard's own spot behind the base; a block still being placed: wait (CMDR_TO_SPINE meanwhile)
        local ncOn = trans and trans.CFG and trans.CFG.NANO_COLS
        local noBlock = not ncOn or (trans.nc ~= nil and trans.nc.off == true)
        if CFG.CMDR_HIDE_AT == "spine" then noBlock = false end           -- (waits for the spine's first block instead)
        if hx or noBlock then retire = true end
    end
    local state = CG.Update(frame, commanderID, res, {
        retire = retire, homeX = mb.homeX, homeZ = mb.homeZ, foeX = mb.foeX, foeZ = mb.foeZ, safeX = hx, safeZ = hz,
        threats = CFG.CMDR_EVADE and mb.threats or nil, cloakAlways = CFG.CMDR_CLOAK })
    if state == "retired" and not TS.cmdRetired then
        TS.cmdRetired = frame
        LC.Release(crew, commanderID)          -- the line goes on without it
        TS.cmdEvading = nil
        Spring.Echo(string.format("[LN] %s commander leaves the line for its safe spot", Clock(frame)))
    end
    if not CFG.CMDR_EVADE or TS.cmdRetired or TS.cmdAtSpine then return end      -- (at the spine it is no longer the line's to suspend)
    if state == "evading" and not TS.cmdEvading then
        TS.cmdEvading = frame
        LC.Suspend(crew, commanderID)
    elseif state ~= "evading" and TS.cmdEvading then
        Spring.Echo(string.format("[LN] %s commander back to its lane after evading for %ds", Clock(frame),
            math.floor((frame - TS.cmdEvading) / 30)))
        TS.cmdEvading = nil
        LC.Resume(crew, commanderID)
    end
end

-- CMDR_TO_SPINE (user 2026-10-27: "move the commander to the spine after it finishes its part of the row, that is where we are trying to protect"): once the
-- commander's lane (lane 1) is done it leaves the line, walks to the spine's first block (a little behind its anchor) and guards the nearest spine lab, so its
-- 300 build power adds to the units and it stands where the garrison and the army are.  No evading from then on (it stays with the garrison).
-- VACUUM (user 2026-12-21: "have army units self d after being built so the cap does not get taken up ... I think there is a vacume eco test mode"):
-- METALBOT_VACUUM=<seconds> (env, or the harness's bar_framework/metalbot_vacuum.flag): every armed mobile non-builder of ours self-destructs that many
-- seconds after it finishes, so an eco test against INACTIVE_BOT keeps the unit cap for the eco (the commander never).  Off when unset.
local VACUUM_S
do
    local v = os and os.getenv and os.getenv("METALBOT_VACUUM") or nil
    if (not v or v == "") and VFS and VFS.FileExists and VFS.LoadFile then
        local okE, ex = pcall(VFS.FileExists, "LuaUI/Widgets/bar_framework/metalbot_vacuum.flag")
        if okE and ex then local okL, t = pcall(VFS.LoadFile, "LuaUI/Widgets/bar_framework/metalbot_vacuum.flag"); if okL then v = t end end
    end
    VACUUM_S = tonumber(v and v:match("%d+") or "")
end
local function VacuumWatch(unitID, unitDefID)
    if not VACUUM_S then return end
    local d = UnitDefs[unitDefID]
    if not d or d.isBuilder or not d.canMove or IsCommander(unitDefID) or not (d.weapons and #d.weapons > 0) then return end
    TS.vacQ = TS.vacQ or {}
    TS.vacQ[unitID] = currentFrame + VACUUM_S * 30
end
local function UpdateVacuum(frame)
    if not (VACUUM_S and TS.vacQ) then return end
    for id, f in pairs(TS.vacQ) do
        if frame >= f then
            TS.vacQ[id] = nil
            if spGetUnitDefID(id) then Spring.GiveOrderToUnit(id, CMD.SELFD, {}, {}); TS.vacN = (TS.vacN or 0) + 1 end
        end
    end
    if frame % 1800 == 0 and (TS.vacN or 0) > 0 then Spring.Echo(string.format("[BND] %s vacuum: %d army units self-destructed so far", Clock(frame), TS.vacN)) end
end

-- BANDS: the commander has left its band (line_crew crew.bandCmdrOut): it guards lab #1 (its 300 BP on the cons) until CMDR_TO_SPINE /
-- CMDR_HIDE take it to the spine (user: "it should eventually get taken over by a con and it can go guard a lab or something").
local function UpdateBandsCommander(frame)
    if not (crew and crew.bandCmdrOut and commanderID) or TS.bandCmdrGuard or TS.cmdAtSpine or TS.cmdRetired then return end
    if not (TS.botLabID and spGetUnitDefID(TS.botLabID)) then return end
    TS.bandCmdrGuard = frame
    Spring.GiveOrderToUnit(commanderID, 25, { TS.botLabID }, {})       -- CMD.GUARD
    Spring.Echo(string.format("[BND] %s commander guards lab #1", Clock(frame)))
end

local function UpdateCommanderToSpine(frame)
    if not (CFG.CMDR_TO_SPINE and crew and commanderID and SPINE and SPINE.Front and TS.cmdPhase == "lane") then return end
    if TS.cmdRetired then return end        -- CMDR_HIDE: commander_guard has it now
    if not (crew.lanesDone and crew.lanesDone[1] ~= nil) and not TS.cmdAtSpine then return end
    local geo, blocks = SPINE.Front()
    if not (geo and blocks and blocks[1]) then return end
    local b = blocks[1]
    local tx, tz = b.x - geo.dx * 150, b.z - geo.dz * 150
    local cx, _, cz = spGetUnitPosition(commanderID)
    if not cx then return end
    if not TS.cmdAtSpine then
        TS.cmdAtSpine = frame
        TS.cmdEvading = nil
        LC.Release(crew, commanderID)
        Spring.GiveOrderToUnit(commanderID, 10, { tx, Spring.GetGroundHeight(tx, tz) or 0, tz }, {})       -- CMD.MOVE
        Spring.Echo(string.format("[LN] %s commander's lane is done: it moves to the spine at (%d, %d)", Clock(frame), tx, tz))
        return
    end
    -- every 5 s: standing idle near the spine -> guard the nearest standing lab there (its build power helps the units)
    if frame % 150 ~= 0 then return end
    local cmds = Spring.GetUnitCommands(commanderID, 1)
    if cmds and #cmds > 0 then return end
    local best, bd
    for _, uid in ipairs(Spring.GetUnitsInCylinder(tx, tz, 700, myTeamID) or {}) do
        local ud = UnitDefs[spGetUnitDefID(uid) or -1]
        if ud and ud.isFactory and not Spring.GetUnitIsBeingBuilt(uid) then
            local ux, _, uz = spGetUnitPosition(uid)
            local d = (ux - tx) ^ 2 + (uz - tz) ^ 2
            if not bd or d < bd then best, bd = uid, d end
        end
    end
    if best then
        spGiveOrderToUnit(commanderID, CMD_GUARD, { best }, {})
    elseif (cx - tx) ^ 2 + (cz - tz) ^ 2 > 200 ^ 2 then
        Spring.GiveOrderToUnit(commanderID, 10, { tx, Spring.GetGroundHeight(tx, tz) or 0, tz }, {})
    end
end

-- ── Callbacks ────────────────────────────────────────────────────────────────

function widget:Initialize()
    local ok1, r1 = pcall(VFS.Include, "LuaUI/Widgets/blueprint_placer.lua")
    local sbp = CFG.STARTER_BP or "line_com"
    local ok2, r2 = pcall(VFS.Include, sbp:find("/") and ("LuaUI/Widgets/blueprints/" .. sbp .. ".lua") or ("LuaUI/Widgets/blueprints/general/" .. sbp .. ".lua"))
    local ok3, r3 = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/line_crew.lua")
    local ok4, r4 = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/line_transition.lua")
    local ok5, r5 = pcall(VFS.Include, "LuaUI/Widgets/blueprints/general/mex_grid_alab.lua")
    if not ok1 then Spring.Echo("[LN] ERROR loading blueprint_placer: " .. tostring(r1)); return end
    if not ok2 then Spring.Echo("[LN] ERROR loading line_com: " .. tostring(r2)); return end
    if not ok3 then Spring.Echo("[LN] ERROR loading line_crew: " .. tostring(r3)); return end
    if not ok4 then Spring.Echo("[LN] ERROR loading line_transition: " .. tostring(r4)); return end
    if not ok5 then Spring.Echo("[LN] ERROR loading mex_grid_alab: " .. tostring(r5)); return end
    BP_PLACER, BUILD_ORDER, LC, LT, GRID_BP = r1, r2, r3, r4, r5
    -- FIELDS (2026-12-20, user: "Trying to expand as fast as possible in t1"): the spine + fields opening (bar_framework/fields.lua): the
    -- commander's starter is lab #1 + the field squares nearest it, the fields are line_crew lanes, the spine a fixed lattice
    if CFG.FIELDS then
        local okF, rF = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/fields.lua")
        if okF and rF then
            FLD = rF
            if type(CFG.FIELDS) == "table" then BC.Apply("fields", FLD.CFG, CFG.FIELDS, CFG.NAME) end
            local sb = FLD.StarterBlueprint()
            if sb then BUILD_ORDER = sb else FLD = nil end
        end
        if not FLD then Spring.Echo("[FLD] ERROR loading fields.lua (" .. tostring(rF) .. "): the line opening instead") end
    end
    if CFG.PLACER_FOREIGN_IDLE then BP_PLACER.FOREIGN_IDLE = true end     -- (blueprint_placer FOREIGN_IDLE: a stock widget's guard / repair is not 'busy')
    local ok6, r6 = pcall(VFS.Include, "LuaUI/Widgets/blueprints/general/upgrade.lua")
    if ok6 then UPGRADE_BP = r6 else Spring.Echo("[LN] no upgrade blueprint; retrofits disabled") end
    local ok6b, r6b = pcall(VFS.Include, "LuaUI/Widgets/blueprints/general/energy_cell.lua")
    if ok6b then ECELL_BP = r6b else Spring.Echo("[LN] no energy_cell blueprint; energy cells disabled") end
    -- The spine (TILE_BOT's unit production).  If any of it fails to load the bot still plays, economy only.
    if CFG.SPINE then
        local okS, rS = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/slot_spine.lua")
        if okS and rS then
            local all = true
            for kind, file in pairs(rS.BLUEPRINT) do
                local okB, rB = pcall(VFS.Include, "LuaUI/Widgets/blueprints/general/" .. file .. ".lua")
                if okB and rB then SPINE_BPS[kind] = rB
                else all = false; Spring.Echo("[LN] ERROR loading spine blueprint " .. file .. ": " .. tostring(rB)) end
            end
            if all then SPINE = rS else Spring.Echo("[LN] spine disabled: blueprint missing") end
            if SPINE and CFG.SPINE_CFG then
                BC.Apply("slot_spine", SPINE.CFG, CFG.SPINE_CFG, CFG.NAME)
            end
        else
            Spring.Echo("[LN] ERROR loading spine: " .. tostring(rS))
        end
    end
    -- STANCE_BOT: the strategy.  The stance says what the spine's labs build and how the units are controlled; the
    -- hooks decide at run time how much of income goes to army (here the same rule v16's spine policies used).
    if SPINE then
        local okT, ST = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/strategy.lua")
        local okG, G  = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/game_state.lua")
        local okH, H  = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/strategy_hooks.lua")
        if okT and okG and okH and ST and G and H then
            GS = G
            -- MACHINE (state machines, machines/<name>.lua, edited in machine_editor.html): its stance machine replaces the switch chain
            -- below and its share machine replaces the share rule (a machine without one leaves that part as it is).  Falls back to
            -- the options below when the file does not load or fails its checks.
            local BUNDLE
            if CFG.MACHINE then
                local okF, FSMod = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/fsm.lua")
                local spec, err
                if okF and FSMod then spec, err = FSMod.Load(CFG.MACHINE) else err = FSMod end
                if spec then
                    local hookFac = { match_enemy = H.match_enemy, v16_share = H.v16_share }
                    local probs = FSMod.Validate(spec, { hookFactories = hookFac, stanceExists = function(n)
                        local okL, L = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/stance_loader.lua")
                        return okL and L and L.Load(n) ~= nil
                    end })
                    if #probs == 0 then
                        BUNDLE = FSMod.Bundle(spec, { hookFactories = hookFac, log = Spring.Echo })
                        Spring.Echo("[FSM] machine '" .. tostring(CFG.MACHINE) .. "' loaded (" .. (spec.stance_machine and "stance" or "-") .. (spec.share_machine and " + share" or "") .. ")")
                    else
                        for _, pr in ipairs(probs) do Spring.Echo("[FSM] ERROR " .. pr) end
                        Spring.Echo("[FSM] machine '" .. tostring(CFG.MACHINE) .. "' rejected; using the CFG switch options")
                    end
                else
                    Spring.Echo("[FSM] machine '" .. tostring(CFG.MACHINE) .. "' did not load: " .. tostring(err) .. "; using the CFG switch options")
                end
            end
            -- RAID_BOT: cap_switch first (once on it holds for the game), then the game plan
            local function StanceList()           -- the stances to load (a stance switched off with false is not loaded)
                local out = {}
                for _, n in ipairs({ CFG.STANCE, CFG.HOLD_STANCE, CFG.LATE_STANCE, CFG.INCOME_SWITCH and CFG.INCOME_SWITCH.to or false, CFG.INCOME_SWITCH2 and CFG.INCOME_SWITCH2.to or false,
                                     CFG.BURST_SWITCH and CFG.BURST_SWITCH.to or false, CFG.BURST_SWITCH and CFG.BURST_SWITCH.back or false }) do
                    if n then out[#out + 1] = n end
                end
                if BUNDLE and BUNDLE.stanceMachine then
                    out = {}
                    for _, n in ipairs(BUNDLE.StanceNames()) do out[#out + 1] = n end
                end
                for _, n in ipairs(CFG.MANUAL_STANCES or {}) do          -- MANUAL_STANCES: the buttons' choices (stance_panel.lua)
                    local dup = false
                    for _, m in ipairs(out) do if m == n then dup = true end end
                    if not dup then out[#out + 1] = n end
                end
                return out
            end
            local switches = {}
            if CFG.LATE_STANCE then
                switches[#switches + 1] = H.cap_switch{ late = CFG.LATE_STANCE, cap_frac = CFG.LATE_CAP_FRAC, minute = CFG.LATE_MINUTE }
            end
            if CFG.INCOME_SWITCH2 then                 -- before INCOME_SWITCH: once it holds it wins
                switches[#switches + 1] = H.income_switch(CFG.INCOME_SWITCH2)
            end
            if CFG.INCOME_SWITCH then
                switches[#switches + 1] = H.income_switch(CFG.INCOME_SWITCH)
            end
            if CFG.BURST_SWITCH then                   -- after the income switches (they win once they hold), before the game plan (it always names one)
                switches[#switches + 1] = H.burst_switch(CFG.BURST_SWITCH)
            end
            if CFG.HOLD_STANCE then
                local po = { raid = CFG.STANCE, hold = CFG.HOLD_STANCE }
                for k, v in pairs(CFG.PLAN or {}) do po[k] = v end
                switches[#switches + 1] = H.game_plan(po)
            end
            if BUNDLE and BUNDLE.stanceMachine then switches = { BUNDLE.switch } end
            if CFG.MANUAL_STANCES then
                -- a person picks the stance (stance_panel.lua writes WG.StanceRequest); no automatic switch runs
                switches = { function() local r = WG and WG.StanceRequest; if r and r ~= (STRAT and STRAT:Name()) then return r end end }
            end
            -- NEEDS (2026-11-26, bar_framework/needs.lua; user: "swapping from stances to a needs based system"): one doctrine stance (behaviours, plan,
            -- extras), the shares come from the needs each tick (strategy:SetSource); no stance switch, no weights hook.  The share machine still runs.
            local NEEDS, needsRaw
            if CFG.NEEDS then
                local okN, Nm = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/needs.lua")
                if okN and Nm then
                    NEEDS = Nm
                    NEEDS.SetWG(WG)
                    needsRaw = NEEDS.Doctrine(type(CFG.NEEDS) == "table" and CFG.NEEDS or {})
                    switches = {}
                else
                    Spring.Echo("[NEED] needs.lua failed to load: " .. tostring(Nm) .. "; using the stances")
                end
            end
            local swap = CFG.UNIT_SWAP
            if CFG.RESOLVE_UNITS then      -- types / roles / the other faction's names -> this faction's units (unit_types.lua)
                local okU, UTm = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/unit_types.lua")
                if okU and UTm then
                    swap = {}
                    for k, v in pairs(CFG.UNIT_SWAP or {}) do swap[k] = v end
                    swap._resolve = function(spec) return UTm.Expand(spec) end
                else
                    Spring.Echo("[UTYPE] unit_types.lua failed to load: " .. tostring(UTm) .. "; stance names used as written")
                end
            end
            STRAT = ST.New{
                swap = swap,               -- { corgator = "corraid" }: stance units built as another unit (stance_loader Prepare); _resolve: RESOLVE_UNITS
                stances = needsRaw and { needs = needsRaw } or StanceList(),
                initial = needsRaw and "needs" or (BUNDLE and BUNDLE.stanceMachine and BUNDLE.InitialStance()) or CFG.STANCE, capFilter = CFG.CAP_T1_FRAC or nil,
                maxShare = (not CFG.MANUAL_STANCES) and CFG.ARMY_SHARE_MAX or nil,
                -- MATCH: keep our army value up with the scouted enemy's (for games against people; two bots would chase
                -- each other's share, so bot-vs-bot tests set CFG.MATCH = false)
                hooks = { army_share = (function(base0)
                              -- a large air raid: the share goes to AIR_RUSH_SHARE while it lasts (the labs clear their queues for AA)
                              local base = base0
                              if CFG.AIR_RUSH_SHARE then
                                  base = function(state, strat)
                                      local ar = WG and WG.MetalBot and WG.MetalBot.airRaid
                                      if ar and ar.rush then return CFG.AIR_RUSH_SHARE end
                                      return base0(state, strat)
                                  end
                              end
                              if CFG.ARMY_SHARE_FIXED then local fx = CFG.ARMY_SHARE_FIXED; base = function() return fx end end
                              if CFG.ECO_CUT then
                                  local EC, b0 = CFG.ECO_CUT, base
                                  local maxS, cap = EC.MAX_S or 60, EC.SHARE or 0.45
                                  local left, lastF, spent = maxS, nil, false
                                  local ah, ahF = false, -1e9
                                  local incA                  -- our income, smoothed over ~30 s
                                  local beatF, beatN = nil, 0
                                  base = function(state, strat)
                                      local sh = b0(state, strat)
                                      local f = Spring.GetGameFrame()
                                      local dt = lastF and (f - lastF) / 30 or 0
                                      lastF = f
                                      if type(sh) ~= "number" then return sh end
                                      -- (match_first.lua GREED: the map is ours and units do not pay now)
                                      local mbG = WG and WG.MetalBot
                                      -- T1_ECO { SHARE, FULL, MIN, MAX } (user 2026-12-24: "have the cap keep army spending at 25% till full t1 ... T1 eco pays off, t2 takes 3x longer ... build t1 eco as fast as
                                      -- allowed but put more in army when in t2"): SHARE at most while over FULL of the bands' cells are free (a share over EC.SHARE = an attack still gets
                                      -- its MAX_S seconds); then MIN to MAX and none of the cuts below
                                      local T1 = EC.T1_ECO
                                      local full = T1 and TS.T1Full(f, T1.FULL or 0.25)
                                      if mbG then mbG.t1Full = full end
                                      if full then return math.max(T1.MIN or 0.5, math.min(sh, T1.MAX or 0.6)) end
                                      if mbG and mbG.greedNow then mbG.ecoBeat, mbG.greedBeat = true, true; return math.min(sh, mbG.greedNow) end
                                      if mbG and mbG.greedBeat then mbG.ecoBeat, mbG.greedBeat = nil, nil end
                                      local bank, store = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
                                      if bank and store and store > 0 and bank > (EC.FLOAT or 0.5) * store then return sh end     -- metal piles up: the army takes nothing from the eco
                                      -- AHEAD { K, MIN, VIEW, SHARE } (2026-12-23, game n18: army 48k v 15k at 14:00, 57% of the metal still into army, theirs 29%; income at 20:00
                                      -- 1089 v 2958): our army over K x the enemy ground army known (we know 35-60% of it, so K 3 is ~1.5 x the real one), at least MIN and with
                                      -- VIEW of their base seen in 3 min -> SHARE at most, no full cut.  Off again under 0.7 K.
                                      local AH = EC.AHEAD
                                      if AH then
                                          local mbA = WG and WG.MetalBot
                                          local em, v = mbA and mbA.enemyModel, mbA and mbA.enemyView
                                          local us, foe = mbA and mbA.armyValue or 0, em and (em.armyEst or em.cls and em.cls.army) or 1e9
                                          local k = (AH.K or 3) * (ah and 0.7 or 1)
                                          local now = us >= (AH.MIN or 25000) * (ah and 0.8 or 1) and us >= k * foe and (v and v.cov180 or 0) >= (AH.VIEW or 0.4) * (ah and 0.6 or 1)
                                          -- FOE_INC (nil = off; 2026-12-24, lk4: far ahead 12:50-17:30 at 25% army, 29% of the income against their 60% on the same income: 41k v 10k at 15:00 -> 44k v 36k at
                                          -- 17:00): an army lead over an enemy who can build it again in a minute is no lead; only when the income of their known mexes is under this part of ours
                                          local incNow = select(4, Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")) or 0
                                          incA = incA and incA + (incNow - incA) * math.min(1, dt / 30) or incNow
                                          if AH.FOE_INC and (not em or (em.inc or 1e9) > AH.FOE_INC * (ah and 1.25 or 1) * incA) then now = false end
                                          -- INC_MAX (nil = off; 2026-12-24, lu3m: 25% army from 14:03 with 996-2760 m/s against 474-707, 129k v 22k at 20:00 and the game not finished): from this income on the lead is spent
                                          if AH.INC_MAX and incA >= AH.INC_MAX * (ah and 1 or 0.9) then now = false end
                                          if now ~= ah and f - ahF >= 300 then
                                              ah, ahF = now, f
                                              Spring.Echo(string.format("[ECOCUT] %s %s: our army %.0f, theirs about %.0f, %.0f%% of their base in view, income %.0f v about %.0f", Clock(f), now and string.format("far ahead, army at most %.0f%%", 100 * (AH.SHARE or 0.25)) or "no longer far ahead", us, foe, 100 * (v and v.cov180 or 0), incA, em and em.inc or -1))
                                          end
                                          if ah then return math.min(sh, AH.SHARE or 0.25) end
                                      end
                                      -- BEAT { K, MIN, VIEW, AT, SHARE, S, REST_S, FROM_S, INC } (user 2026-12-23, #161: "There is nothing on the map trying to kill us and there are
                                      -- 4 banishers, you can full cut unit production for a beat"): while the share machine is in its eco window (it wants AT at most: every threat
                                      -- covered, nothing coming; the window shuts by itself), our army K x theirs and VIEW of their base seen -> SHARE for S seconds, then REST_S off
                                      local BT = EC.BEAT
                                      if BT then
                                          local mbA = WG and WG.MetalBot
                                          local em, v = mbA and mbA.enemyModel, mbA and mbA.enemyView
                                          local us, foe = mbA and mbA.armyValue or 0, em and (em.armyEst or em.cls and em.cls.army) or 1e9
                                          local inc = select(4, Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")) or 0
                                          local ok = sh <= (BT.AT or 0.3) and f >= (BT.FROM_S or 420) * 30 and inc < (BT.INC or 1200) and us >= (BT.MIN or 4000) and us >= (BT.K or 1.5) * foe
                                              and (v and v.cov180 or 0) >= (BT.VIEW or 0.4)
                                          if beatF and (not ok or f - beatF > (BT.S or 60) * 30) then
                                              Spring.Echo(string.format("[ECOCUT] %s the beat is over after %.0f s (%s): our army %.0f, theirs about %.0f", Clock(f), (f - beatF) / 30, ok and "its time" or "the window shut", us, foe))
                                              beatF, beatN = nil, f + (BT.REST_S or 60) * 30
                                          elseif not beatF and ok and f >= beatN then
                                              beatF = f
                                              Spring.Echo(string.format("[ECOCUT] %s a beat of eco only, army %.0f%%: our army %.0f, theirs about %.0f, income %.0f", Clock(f), 100 * (BT.SHARE or 0.05), us, foe, inc))
                                          end
                                          if mbA then mbA.ecoBeat = beatF and true or nil end       -- (lab_rules: the needs' own orders wait too)
                                          if beatF then return math.min(sh, BT.SHARE or 0.05) end
                                      end
                                      if sh > cap and not spent then
                                          left = left - dt
                                          if left > 0 then return sh end
                                          left, spent = 0, true
                                          Spring.Echo(string.format("[ECOCUT] %s %d s at more than %.0f%% army are used up: %.0f%% wanted, %.0f%% given until %d s are back",
                                              Clock(f), maxS, 100 * cap, 100 * sh, 100 * cap, maxS))
                                      else
                                          left = math.min(maxS, left + dt / (EC.REST or 3))
                                          if spent and left >= maxS then
                                              spent = false
                                              Spring.Echo(string.format("[ECOCUT] %s a full cut is allowed again (%.0f%% wanted)", Clock(f), 100 * sh))
                                          end
                                      end
                                      return math.min(sh, T1 and (T1.SHARE or 0.25) or cap)
                                  end
                              end
                              if not CFG.MANUAL_STANCES then return base end
                              -- a person sets the share (stance_panel.lua writes WG.ArmyShareRequest, 0..1; nil = automatic)
                              return function(state, strat)
                                  local r = WG and tonumber(WG.ArmyShareRequest)
                                  if r then return r end
                                  return base(state, strat)
                              end
                          end)((BUNDLE and BUNDLE.shareMachine) and BUNDLE.army_share or (CFG.MATCH and H.match_enemy or H.v16_share)(CFG.SHARE)),
                          switch = (#switches > 0) and H.chain_switch(switches) or nil,
                          weights = (not needsRaw) and H.income_mix(CFG.MIX) or nil },
            }
            if NEEDS and STRAT:Stance() then
                STRAT:SetSource(NEEDS); TS.NEEDS = NEEDS
                CH.Publish(WG, "Needs", NEEDS)
            end
            -- GUARDS (2026-11-30, user: "spine labs make pounders when enemy units are moving to attack them, add that to CORE_v5"): needs/guard.lua's
            -- anchors next to the stances (CORE_NEEDS has them inside the needs system); the unit side is unit_runtime ANCHORS.  nil = off.
            if CFG.GUARDS and not NEEDS then
                local okG, Gm = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/needs/guard_runner.lua")
                if okG and Gm then GUARD_RUN = Gm; GUARD_RUN.Init(type(CFG.GUARDS) == "table" and CFG.GUARDS or nil, WG)
                else Spring.Echo("[GUARD] guard_runner.lua failed to load: " .. tostring(Gm)) end
            end
            if STRAT:Stance() and CFG.SINK then
                for _, st in pairs(STRAT.stances) do
                    for _, e in ipairs(CFG.SINK_EXTRAS or {}) do
                        local ud = UnitDefNames[e.n]
                        if ud and not st.extraByDef[ud.id] then
                            local rec = { n = e.n, defID = ud.id, behaviors = e.behaviors, cfg = e.cfg }
                            st.extras[#st.extras + 1], st.extraByDef[ud.id] = rec, rec
                        end
                    end
                end
            end
            if STRAT:Stance() then
                STRAT:InstallSlotSpine(SPINE)
                CH.Publish(WG, "Strategy", STRAT)
                if CFG.MANUAL_STANCES and WG then WG.StanceChoices = CFG.MANUAL_STANCES end
            else
                STRAT = nil
                Spring.Echo("[STANCE] stance " .. tostring(CFG.STANCE) .. " did not load; the spine has no army")
            end
        else
            Spring.Echo("[STANCE] strategy modules failed to load: " .. tostring(ST) .. " " .. tostring(G) .. " " .. tostring(H))
        end
    end
    -- Labs the lab controller must leave alone: the air lab while it owes air cons, and the starter bot lab
    -- (it only makes the 3 cons, then is reclaimed).
    if WG then
        CH.Publish(WG, "TileLabHold", function(labID)
            if labID == nil then return false end
            if trans and trans.t2dEating and trans.t2dEating[labID] then return true end          -- (T2_DIRECT EAT: this lab is being reclaimed)
            if trans and trans.floodLabs and trans.floodLabs[labID] then return true end         -- (CONTAIN FLOOD: the side con's scout labs)
            if trans and trans.stratLab == labID then return true end                            -- (STRAT_BP: the pad's lab prints its play)
            if trans and labID == trans.airLabID and trans.airConsOrdered > 0 then return true end
            if trans and trans.nc and trans.nc.conLabHeld and labID == trans.nc.conLab then return true end     -- the nano-column block's T2 con lab (NC_CON_LAB)
            -- AIR_CON_LAB_HOLD (2026-12-15, user: "the idea is there is a lab that will always make air cons first"): ANY lab with an air
            -- constructor (T1 or T2) in its queue is held until it is built -- no fighter floor, raid answer or request goes ahead of it.  eco_sim:
            -- the T2 cons for the nano columns' retrofits sat behind a fighter put "ahead of queue" every ~20 s from 11:05 to 16:50 (they are
            -- ordered into any idle T2 air lab, NC_CON_LAB held only the oldest).  Read once per lab per frame.
            if CFG.AIR_CON_LAB_HOLD and spGetFactoryCommandsHold then
                local fr = Spring.GetGameFrame()
                local memo = TS.conHoldMemo
                if not memo or memo.f ~= fr then memo = { f = fr }; TS.conHoldMemo = memo end
                local v = memo[labID]
                if v == nil then
                    v = false
                    for _, q in ipairs(spGetFactoryCommandsHold(labID, -1) or {}) do
                        local d = q.id and q.id < 0 and UnitDefs[-q.id]
                        if d and d.isBuilder and d.canFly then v = true; break end
                    end
                    memo[labID] = v
                end
                -- (2026-12-15) a timeout: held 150 s in a row (a con it cannot finish: unit cap, a lost order) -> free for 60 s
                TS.conHoldSince = TS.conHoldSince or {}
                if v then
                    local since = TS.conHoldSince[labID]
                    if not since then TS.conHoldSince[labID] = fr; since = fr end
                    if fr - since < 150 * 30 then return true end
                    if fr - since >= 210 * 30 then TS.conHoldSince[labID] = fr; return true end
                    return false
                else
                    TS.conHoldSince[labID] = nil
                end
            end
            return labID == TS.botLabID or (trans ~= nil and labID == trans.conLab2ID)      -- (CON_LAB2: the second con lab is held too)
        end)
        -- user 2026-10-31: the starter bot lab makes rez bots between the cons (lab_rules "rez-starter"); conOpen = a con order is waiting in it
        CH.Publish(WG, "StarterLab", function() return TS.botLabID, TS.conOrderOpen == true end)
    end
    for _, u in ipairs(BUILD_ORDER.layout) do
        local ud = UnitDefNames[u.n]
        if ud and ud.isFactory and not TS.botLabName then TS.botLabName = u.n end
    end
    myTeamID = spGetMyTeamID()
    if CFG.CMDR_EVADE or CFG.CMDR_CLOAK then
        local okG, rG = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/commander_guard.lua")
        local okQ, rQ = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/unit_query.lua")
        if okG and rG and okQ and rQ then
            CG = rG
            CG.Init{ UQ = rQ, teamID = myTeamID, allyID = Spring.GetMyAllyTeamID and Spring.GetMyAllyTeamID() }
            if CFG.CMDR_DANGER_VALUE then CG.DANGER_VALUE = CFG.CMDR_DANGER_VALUE end
            if CFG.CMDR_FLEE_SMART then CG.FLEE_SMART = true end
            if CFG.CMDR_HURT_FRAC then CG.HURT_FRAC = CFG.CMDR_HURT_FRAC end      -- (commander_guard HURT_FRAC: hurt = evade any armed enemy)
            if CFG.CMDR_DGUN then CG.DGUN = CFG.CMDR_DGUN end                  -- (commander_guard DGUN: D-gun the best line)      -- (commander_guard FLEE_SMART: flee toward friends, near home)
            if CFG.CMDR_HIDE then CG.CLOAK_NEAR_R = CFG.CMDR_HIDE_CLOAK_R or 1400 end
            local cd = UnitDefNames and UnitDefNames["corcom"]
            if cd then
                Spring.Echo(string.format("[LN] corcom: speed %s hp %s canCloak %s cloakCost %s moving %s decloakDistance %s",
                    tostring(cd.speed), tostring(cd.health), tostring(cd.canCloak), tostring(cd.cloakCost),
                    tostring(cd.cloakCostMoving), tostring(cd.decloakDistance)))
            end
        else
            Spring.Echo("[LN] ERROR loading commander_guard / unit_query: " .. tostring(rG) .. " " .. tostring(rQ))
        end
    end
    if CFG.SINK then
        local okC, rC = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/con_broker.lua")
        if okC and rC then CB = rC else Spring.Echo("[SINK] ERROR loading con_broker: " .. tostring(rC)) end
        local okL, rL = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/metal_sink.lua")
        if okL and rL and CB then
            MS = rL
            MS.Init{ cfg = CFG, CB = CB, SPINE = function() return SPINE end, trans = function() return trans end,
                     teamID = myTeamID, Clock = Clock,
                     Capacity = function() local SP = (WG and WG.Spine) or SPINE; return SP and SP.SpendCapacity and (SP.SpendCapacity()) or nil end,   -- WG.Spine is the spine set once a second spine stands
                     BorrowCon = function(defID) return trans and trans.CB and (CB.TakeAny(trans.CB, "sinklab", { defID = defID, kind = "ground" })) or nil end,
                     GiveBackCon = function(uid) if trans and trans.CB then CB.GiveBack(trans.CB, uid, "sinklab") end end }
        else
            Spring.Echo("[SINK] ERROR loading metal_sink: " .. tostring(rL))
        end
    end
    if CFG.CAP_MODE then
        local okC, rC = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/cap_mode.lua")
        if okC and rC then
            TS.CAP = rC
            TS.CAP.Init{ cfg = type(CFG.CAP_MODE) == "table" and CFG.CAP_MODE or nil, teamID = myTeamID, trans = function() return trans end, Clock = Clock, WG = WG }
        else
            Spring.Echo("[CAP] ERROR loading cap_mode: " .. tostring(rC))
        end
    end
    if CFG.DEFENCE_INTERRUPTS then
        local okI, rI = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/defence_interrupts.lua")
        if okI and rI then
            TS.DI = rI
            TS.DI.Init{ cfg = type(CFG.DEFENCE_INTERRUPTS) == "table" and CFG.DEFENCE_INTERRUPTS or nil, teamID = myTeamID, WG = WG, Clock = Clock,
                        trans = function() return trans end }
        else
            Spring.Echo("[DINT] ERROR loading defence_interrupts: " .. tostring(rI))
        end
    end
    -- GLOBAL_LEDGER (2026-12-13): one snapshot of the banks, the float, the unit cap and every nano / lab (WG.GlobalLedger); while metal AND
    -- energy float the nano broker pauses no nano (bar_framework/global_ledger.lua)
    if CFG.GLOBAL_LEDGER and BP_PLACER and BP_PLACER.NANO then
        local okG, rG = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/global_ledger.lua")
        if okG and rG then
            TS.GL = rG
            rG.Install(WG, { team = myTeamID, NANO = BP_PLACER.NANO, cfg = type(CFG.GLOBAL_LEDGER) == "table" and CFG.GLOBAL_LEDGER or nil })
        else
            Spring.Echo("[GL] ERROR loading global_ledger: " .. tostring(rG))
        end
    end
    if CFG.HOME_DEFENCE then
        local okH, rH = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/home_defence.lua")
        local okQ2, rQ2 = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/unit_query.lua")
        if okH and rH and okQ2 and rQ2 and BP_PLACER and BP_PLACER.NANO then
            HD = rH
            HD.Init{ teamID = myTeamID, allyID = Spring.GetMyAllyTeamID and Spring.GetMyAllyTeamID(), NANO = BP_PLACER.NANO, UQ = rQ2, WG = WG,
                     cfg = type(CFG.HOME_DEFENCE) == "table" and CFG.HOME_DEFENCE or nil }
        else
            Spring.Echo("[HD] ERROR loading home_defence: " .. tostring(rH) .. " " .. tostring(rQ2))
        end
    end
    -- LINE_CLICK_v16: flak when bombers come, anti-nuke, silos (bar_framework/defense_crew.lua).
    local okD, rD = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/defense_crew.lua")
    if okD and rD then
        DC = rD
        -- cover / assist cons come from the con broker (trans exists only once the build order starts, so it is looked up per call)
        local function Pool() return trans and LT.ConPool(trans) end
        DC.Init{ teamID = myTeamID, WG = WG, pool = {
            Usable  = function(id) local p = Pool(); return not p or p.Usable(id) end,
            Seize   = function(id, owner) local p = Pool(); return not p or p.Seize(id, owner) end,
            Release = function(id) local p = Pool(); if p then p.Release(id) end end } }
        DC.BUILD_AA, DC.BUILD_ANTINUKE = false, false   -- loose flak / anti-nukes removed for now; anti-nukes are grid capstones
        -- NUKE (2026-12-23, user: "It it will get a full scout of the enemy base see there is no anti nuke and not build a nuke"; questions #113): one silo from
        -- INC m/s once VIEW of the enemy base was seen in the last 3 minutes and no anti-nuke is known (checked in NukeGate, every 60 frames)
        DC.SILO_INCOME, DC.SILO_SECOND = 1e12, 1e12     -- silos are grid capstones (line_transition SILO_GRIDS), not loose sites
    else
        Spring.Echo("[LN] ERROR loading defense_crew: " .. tostring(rD))
    end
    for _, uid in ipairs(Spring.GetTeamUnits(myTeamID) or {}) do
        if IsCommander(spGetUnitDefID(uid)) then commanderID = uid; break end
    end
    if commanderID then StartBuildOrder() end
end

function widget:UnitCreated(unitID, unitDefID, teamID, builderID)
    if not myTeamID then myTeamID = spGetMyTeamID() end
    if teamID ~= myTeamID then return end
    TS.PackCreated(unitID, unitDefID, builderID)
    if distState then BP_PLACER.OnUnitCreated(distState, unitID, unitDefID, builderID) end
    if crew then LC.OnUnitCreated(crew, unitID, unitDefID, builderID) end
    if MS then MS.OnCreated(unitID, unitDefID, builderID, currentFrame) end
    if TS.DI then TS.DI.OnCreated(unitID, unitDefID, builderID) end
    if trans then LT.OnUnitCreated(trans, unitID, unitDefID, builderID) end
    local d = UnitDefs[unitDefID]
    if not d then return end
    if d.isFactory then
        if trans and trans.labDefID == unitDefID and trans.phase == "lab" then return end   -- the transition's air lab
        -- Only the FIRST corlab is the starter lab.  After it is reclaimed the spine cell's corlab is a second one: it
        -- was taken for the starter lab, and its cons were counted as line cons.
        if not TS.botLabID and not TS.botLabSeen and d.name == TS.botLabName then
            TS.botLabID, TS.botLabSeen = unitID, true
        end
        return
    end
    if builderID and (builderID == TS.bandAirLab or (CFG.LINE_CON_ANY and builderID == TS.lineConLab)) and (TS.lineAirPending or 0) > 0 and UnitDefs[unitDefID]
       and UnitDefs[unitDefID].name == (type(LC.BandCfg and LC.BANDS and LC.BandCfg("AIR_CONS")) == "string" and LC.BandCfg("AIR_CONS") or "corca") then
        TS.lineAirPending = TS.lineAirPending - 1
        if TS.lineConHeld then
            local lbk = WG and WG.LabBroker
            if lbk and lbk.lb and lbk.LB.Release then lbk.LB.Release(lbk.lb, TS.lineConHeld) end
            TS.lineConHeld = nil
        end
        TS.pendingCons[unitID] = "air"                 -- BANDS AIR_CONS: a line con from the spine's air lab
    elseif builderID and builderID == TS.botLabID and unitDefID == TS.conDefID and not (trans and LT.RadarRingOwns(trans, unitID)) then   -- (a radar-ring con is not a line con)
        if TS.lineConHeld == builderID then
            local lbk = WG and WG.LabBroker
            if lbk and lbk.lb and lbk.LB.Release then lbk.LB.Release(lbk.lb, builderID) end
            TS.lineConHeld = nil
        end
        TS.pendingCons[unitID] = true
    elseif builderID and trans and builderID == trans.conLab2ID and unitDefID == TS.conDefID then
        TS.pendingCons[unitID] = "lab2"                -- CON_LAB2: a line con from the second con lab
    end
end

function widget:UnitFinished(unitID, unitDefID, teamID)
    if teamID == myTeamID and UnitDefNames and UnitDefNames[CFG.EARLY_GRUNT] and unitDefID == UnitDefNames[CFG.EARLY_GRUNT].id then
        TS.gruntsFinished = (TS.gruntsFinished or 0) + 1
    end
    if teamID ~= myTeamID then return end
    VacuumWatch(unitID, unitDefID)
    -- NUKE: the silo's own T2 con (needs.lua "silocon"; games n4 / n5: "no constructor can build corsilo" from 8:02 to 12:54, 8:22 to 13:16): no line, no spine, only defense_crew's
    if TS.NK and TS.NK.open and UnitDefs[unitDefID].name == "coracv" and not (TS.NK.con and Spring.GetUnitDefID(TS.NK.con)) then
        TS.NK.con = unitID
        if DC then DC.OWN_CON = unitID end
        if trans and trans.CB and LT.ReserveCon then LT.ReserveCon(trans, unitID) end
        Spring.Echo(string.format("[REACT] %s T2 con %d is the silo's", Clock(Spring.GetGameFrame()), unitID))
        return
    end
    TS.PackFinished(unitID)
    TS.MF.Finished(CFG.MATCH_FIRST, unitID, unitDefID)
    if LC.BANDS and LC.BandCfg("AIR_CONS") and not (TS.bandAirLab and spGetUnitDefID(TS.bandAirLab)) and UnitDefs[unitDefID]
       and UnitDefs[unitDefID].name == "corap" then
        TS.bandAirLab = unitID
        TS.PackAirLab(unitID, currentFrame)
        Spring.Echo(string.format("[BND] %s air lab %d stands: the line's cons are air cons from now on (AIR_CONS)", Clock(currentFrame), unitID))
    end
    if MS then MS.OnFinished(unitID, currentFrame) end
    if TS.DI then TS.DI.OnFinished(unitID) end
    if IsCommander(unitDefID) and not commanderID then
        commanderID = unitID
        StartBuildOrder()
    end
    if unitID == TS.botLabID then
        if CFG.STARTER_LAB_HIGH then                       -- re-sent 1 s later: BAR's stock Builder Priority widget sets new builders low (build_priority.lua)
            local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
            spGiveOrderToUnit(unitID, (gc and gc.PRIORITY) or 34571, { 1 }, {})
            TS.labHighAt = currentFrame + 30
        end
        TS.conDefID = FindConBotDefID(unitDefID)
        if FLD and trans and layout and layout.fields and layout.stack then trans.fieldsLab = unitID      -- STACK: lab #1 is the block's con lab
        elseif FLD and trans and layout and layout.fields then LT.FieldsLabUp(trans, unitID) end      -- FIELDS: lab #1 stands -- the spine's first block opens on it
        if TS.conDefID then
            LT.OrderCon(WG, TS.botLabID, TS.conDefID, currentFrame)       -- through the lab broker when the bot has one
            TS.conOrderOpen, TS.queuedCount = true, 1
            local cd = UnitDefs[TS.conDefID]
            Spring.Echo(string.format("[LN] %s lab finished, con #1 queued (%s, buildDistance %s, cost %s)",
                Clock(currentFrame), cd.name, tostring(cd.buildDistance), tostring(cd.metalCost)))
        end
    end
    if TS.pendingCons[unitID] then
        local fromLab2 = TS.pendingCons[unitID] == "lab2"
        local fromAir = TS.pendingCons[unitID] == "air"
        TS.pendingCons[unitID] = nil
        TS.conCount = TS.conCount + 1
        if trans then trans.lineConCount = TS.conCount end          -- (CON_LAB2 waits for this many)
        TS.conBots[#TS.conBots + 1] = unitID
        if fromLab2 then TS.con2OrderOpen, TS.lastCon2Frame = false, currentFrame
        else TS.conOrderOpen, TS.lastConFrame = false, currentFrame end
        -- SPINE_FROM_LINE: this con goes to the spine instead of a lane
        local SFL, toSpine = CFG.SPINE_FROM_LINE, false
        local SPm = trans and trans.spineOn and trans.spineMod
        if SFL and crew and TS.con1ID and SPm and SPm.AdoptCon and (not SPm.IsOpen or SPm.IsOpen()) and (SFL.air or not fromAir) then   -- (an air con stays on the bands)   -- (only to an OPEN spine: cons given before stood idle)
            local from, n = SFL.from or 5, TS.conCount
            -- (from_open, 2026-12-22: counted from the first con after the spine opened -- a late spine found cons #5, #8, #11 long gone to lanes: 0 spine
            -- cons 5:47-7:17 at 140-365 m/s, game 20261222_155440)
            if SFL.from_open then TS.sflBase = TS.sflBase or (n - 1); n = n - TS.sflBase end
            toSpine = n >= from and (n - from) % (SFL.every or 3) == 0 and (TS.spineFromLine or 0) < (SFL.max or 4)
        end
        local NFL, toNc = CFG.NC_FROM_LINE, false
        if NFL and not toSpine and not fromAir and crew and TS.con1ID and trans and trans.nc and not trans.nc.off then
            local from, n = NFL.from or 4, TS.conCount
            toNc = n >= from and (n - from) % (NFL.every or 3) == 0 and (TS.ncFromLine or 0) < (NFL.max or 3)
        end
        if TS.lineEnded and trans then
            LT.AdoptCon(trans, unitID, nil)          -- LINE_UNTIL: past the line's time every new con is a free con of the broker
            Spring.Echo(string.format("[LN] %s con #%d to the con broker (LINE_UNTIL)", Clock(currentFrame), TS.conCount or 0))
        elseif FLD and crew and crew.L.fields then
            TS.FieldsCon(unitID)                     -- FIELDS: con #1 to the spine (block 1's nanos), the others to a field
        else
        if trans then LT.AdoptCon(trans, unitID, (toSpine and "spine") or (not toNc and "line") or nil) end      -- the line's cons are the line's: not for defense_crew or the jobs
        if not TS.con1ID and crew and not StarterHasNano() then
            -- a starter with no nano (CMDR_HELP_CON1 openers): con #1 goes straight to the nano lane
            TS.con1ID, TS.con1JoinFrame = unitID, currentFrame
            crew.reserved[2] = nil
            LC.AddCon(crew, unitID, 2, LC.LaneRoute(layout, 2))
            TS.con1Released, TS.con1ReleaseFrame = true, currentFrame
        elseif not TS.con1ID then
            TS.con1ID, TS.con1JoinFrame = unitID, currentFrame
            BP_PLACER.AddBuilder(distState, unitID)           -- builds the starter's nano
        elseif toNc then
            TS.ncFromLine = (TS.ncFromLine or 0) + 1
            Spring.Echo(string.format("[LN] %s con #%d is left free for the nano columns (NC_FROM_LINE %d of %d)", Clock(currentFrame), TS.conCount,
                TS.ncFromLine, NFL.max or 3))
        elseif toSpine and SPm.AdoptCon(unitID) then
            TS.spineFromLine = (TS.spineFromLine or 0) + 1
            Spring.Echo(string.format("[LN] %s con #%d goes to the spine (SPINE_FROM_LINE %d of %d)", Clock(currentFrame), TS.conCount,
                TS.spineFromLine, SFL.max or 4))
        elseif crew then
            LC.AddCon(crew, unitID)
            -- CON_LAB2 (2026-12-15, user: "is there a way to check how many cons it makes and how much walk time it saves by being closer to where
            -- the new lines start"): a con from the con lab -- its walk to its lane's first stop vs the walk from the starter lab to the same stop
            if fromLab2 and crew.cons[unitID] and crew.cons[unitID].lane then
                local st = crew.cons[unitID].lane.stops and crew.cons[unitID].lane.stops[1]
                local lx, _, lz = spGetUnitPosition(trans.conLab2ID or -1)
                local sx, _, sz = spGetUnitPosition(TS.botLabID or -1)
                local cd = UnitDefs[unitDefID]
                local sp = (cd and cd.speed) or 50
                if st and lx and sx then
                    local d2 = math.sqrt((st.wx - lx) ^ 2 + (st.wz - lz) ^ 2)
                    local d1 = math.sqrt((st.wx - sx) ^ 2 + (st.wz - sz) ^ 2)
                    local saved = (d1 - d2) / math.max(1, sp)
                    TS.lab2Cons, TS.lab2Saved = (TS.lab2Cons or 0) + 1, (TS.lab2Saved or 0) + saved
                    Spring.Echo(string.format("[LN] %s con lab con #%d: lane %d's start %d away (from the starter lab %d): walk saved %.0f s -- %d cons, %.0f s saved in all",
                        Clock(currentFrame), TS.conCount, crew.cons[unitID].lane.id, d2, d1, saved, TS.lab2Cons, TS.lab2Saved))
                end
            end
        end
        end   -- (not FIELDS)
        Spring.Echo(string.format("[LN] %s con #%d out (%d)", Clock(currentFrame), TS.conCount, unitID))
    end
    local x, _, z = spGetUnitPosition(unitID)
    if distState then BP_PLACER.OnUnitFinished(distState, unitID, unitDefID, x, z) end
    if crew then LC.OnUnitFinished(crew, unitID, unitDefID) end
    if trans then LT.OnUnitFinished(trans, unitID, unitDefID, x, z) end
end

function widget:UnitFromFactory(unitID, unitDefID, teamID, factID)
    if teamID == myTeamID and trans then LT.OnUnitFromFactory(trans, unitID, unitDefID, factID) end
end

function widget:UnitDestroyed(unitID, unitDefID, teamID, attackerID, attackerDefID)
    if TS.NEEDS and TS.NEEDS.CFG.TRADE then          -- (either side's: what our T1 raiders kill and lose)
        local at = attackerID and Spring.GetUnitTeam(attackerID)
        if attackerID or teamID == myTeamID then
            TS.NEEDS.Destroyed(unitDefID, teamID == myTeamID, attackerDefID or (attackerID and Spring.GetUnitDefID(attackerID)), at == myTeamID, currentFrame)
        end
    end
    if teamID ~= myTeamID then return end
    if TS.AD then TS.AD.Lost(unitDefID, attackerID and Spring.GetUnitTeam(attackerID) == myTeamID, currentFrame) end
    if MS then MS.OnDestroyed(unitID, attackerID, attackerDefID, currentFrame) end
    if TS.DI then TS.DI.OnDestroyed(unitID, attackerID) end
    if distState then BP_PLACER.OnUnitDestroyed(distState, unitID) end
    if crew then LC.OnUnitDestroyed(crew, unitID, attackerID) end
    if trans then LT.OnUnitDestroyed(trans, unitID, CFG.SINK and attackerID or nil) end   -- the killer reaches the spine only with the sink on (as DRAGON_ECO)
    TS.pendingCons[unitID] = nil
    if unitID == commanderID then commanderID = nil end
    if unitID == TS.botLabID then TS.botLabID = nil end
    if unitID == TS.guardTarget then TS.guardTarget = nil end
end

function widget:GameFrame(frame)
    currentFrame = frame
    if not myTeamID or not BP_PLACER then return end
    if startPending and frame >= START_FRAME then BeginBuildOrder() end
    if (CFG.PING_NAME_FRAME or 0) > 0 and frame >= CFG.PING_NAME_FRAME and not TS.namePinged then
        TS.namePinged = true
        local px, py, pz
        if commanderID then px, py, pz = spGetUnitPosition(commanderID) end     -- (an `and` chain would keep only px)
        -- the harness publishes the bot's folder (WG.MetalBotFolder, bot_testing.patch_team): two copies of one bot (CORE_v4 vs the frozen
        -- CORE_v4_proxy) share a NAME, so the folder is what tells them apart (user 2026-11-09)
        local folder = WG and WG.MetalBotFolder
        local label = (folder and folder ~= CFG.NAME) and (tostring(folder) .. " (" .. tostring(CFG.NAME) .. ")") or tostring(folder or CFG.NAME)
        label = label .. " - team " .. tostring(myTeamID)
        if px and pz and Spring.MarkerAddPoint then Spring.MarkerAddPoint(px, py, pz, label) end
        Spring.Echo("[NAME] team " .. tostring(myTeamID) .. " is " .. label)
    end
    -- TICK_PHASE (2026-11-22, KPF 20): the macro's 10-frame tick runs this many frames after the unit controller's (which plans on frame % 30 == 0, and
    -- the labs on % 60), so the three widgets' planning and orders do not all land on one frame.  Everything below sees the frame shifted back by the
    -- phase, so its own `frame % 30 == 0` steps keep their spacing.
    local phase = CFG.TICK_PHASE or 0
    if phase > 0 then
        if frame < phase then return end
        frame = frame - phase
    end
    if not distState or frame % 10 ~= 0 then return end

    local S = TS.Safe       -- every subsystem step runs under pcall (ERROR CONTAINMENT above): one failing does not stop the rest
    local res = ReadResources()
    if TS.labHighAt and frame >= TS.labHighAt then
        TS.labHighAt = nil
        local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
        if TS.botLabID and spGetUnitDefID(TS.botLabID) then spGiveOrderToUnit(TS.botLabID, (gc and gc.PRIORITY) or 34571, { 1 }, {}) end
    end
    S("next_con", MaybeQueueNextCon, frame, res)
    if trans and trans.conLab2ID then S("next_con2", MaybeQueueNextCon2, frame, res) end
    S("starter_lab", ReclaimStarterLab, frame)
    S("early_grunts", EarlyGrunts, frame)
    if CFG.DEMAND_GRUNTS then S("demand_grunts", DemandGrunts, frame) end
    if CFG.ENERGY_FIRST and frame - (TS.efF or -1e9) >= 30 then TS.efF = frame; S("energy_first", EnergyFirst, frame, res) end
    if CFG.ECO_WINDOW then S("eco_window", EcoWindow, frame, res) end
    if CFG.EARLY_SCOUTS then S("early_scouts", EarlyScouts, frame) end
    if CFG.OPENING_PACK then S("opening_pack", OpeningPack, frame) end
    if CFG.MATCH_FIRST then S("match_first", TS.MF.Tick, CFG.MATCH_FIRST, frame, { WG = WG, BP = BP_PLACER, teamID = myTeamID, income = res.metalIncomeS or res.metalIncome, packDone = not CFG.OPENING_PACK or (TS.pack and TS.pack.done) }) end
    if CFG.BAND_HIGH then S("band_high", TS.BH.Tick, CFG.BAND_HIGH, frame, { WG = WG, crew = crew, army = TS.MF.High }) end
    if CFG.STARTER_ARMY then S("starter_army", StarterArmy, frame, res) end
    S("con1", ReleaseCon1, frame)
    if TS.cmdEvading == nil then S("commander", UpdateCommander, frame, res) end
    if frame % 30 == 0 and LC.BANDS then S("commander_bands", UpdateBandsCommander, frame) end
    if frame % 30 == 0 and VACUUM_S then S("vacuum", UpdateVacuum, frame) end
    if frame % 30 == 0 then S("commander_spine", UpdateCommanderToSpine, frame) end
    if frame % 30 == 0 and (not TS.cmdAtSpine or CFG.CMDR_HIDE) then S("commander_safety", UpdateCommanderSafety, frame, res) end
    if CFG.CMDR_DGUN and CG and commanderID then S("commander_dgun", CG.DGunTick, frame, commanderID) end
    LC.PAUSED = (CFG.GOV_LINE and trans and trans.ecoPaused) and true or false
    S("line_crew", LC.Update, crew, frame, res)
    if FLD then S("fields", TS.FieldsTick, frame, res) end
    if CFG.LINE_UNTIL and frame % 30 == 0 then S("lineuntil", TS.LineUntilTick, frame); S("linedrain", TS.LineDrain, frame) end
    S("float", CheckFloat, frame, res)
    if TS.GL then S("global_ledger", TS.GL.Tick, frame) end
    if BP_PLACER.NANO and BP_PLACER.NANO.Sweep then S("nano_sweep", BP_PLACER.NANO.Sweep) end
    if HD then S("home_defence", HD.Update, frame) end
    if STRAT and frame % 30 == 0 then
        S("strategy", function()
            STRAT:Tick(frame, GS.Collect(frame, { team = myTeamID, Spine = SPINE, MB = WG and WG.MetalBot }))
            if GUARD_RUN and frame >= (CFG.DEFENCE_FROM or 0) then GUARD_RUN.Tick(frame, STRAT.slotSpine) end   -- GUARDS: the spine's anchors
            -- the labs are rushing units out (an urgent raid on us, or a large air raid): the spine's nanos go to the labs at high priority
            if SPINE and SPINE.SetRush then
                local mb = WG and WG.MetalBot
                SPINE.SetRush(mb ~= nil and (mb.urgency == "rush" or (mb.airRaid ~= nil and mb.airRaid.rush == true)))
            end
        end)
    end
    S("line_transition", LT.Update, trans, frame, res)
    if MS then S("sink", MS.Update, frame, res) end
    if TS.CAP then S("cap_mode", TS.CAP.Update, frame) end
    if TS.DI and frame >= (CFG.DEFENCE_FROM or 0) then S("defence_interrupts", TS.DI.Update, frame, res) end
    if CFG.AIR_DENY then
        if not TS.AD then TS.AD = VFS.Include("LuaUI/Widgets/bar_framework/air_deny.lua"); TS.AD.Init(CFG.AIR_DENY) end
        TS.AD.Update(frame, myTeamID, WG and WG.MetalBot)
    end
    if DC and CFG.T2_RADAR then DC.RADAR2 = CFG.T2_RADAR end
    if DC and CFG.FRONT_T2 then DC.FRONT_T2 = CFG.FRONT_T2 end
    if DC and CFG.NUKE and frame % 60 == 0 then
        -- open once the picture (VIEW of their base seen in 3 min, no anti-nuke known) has held CLEAR_S; shut again when an anti-nuke is seen
        local N, mb = CFG.NUKE, WG and WG.MetalBot
        local em = mb and mb.enemyModel
        local NK = TS.NK or {}
        TS.NK = NK
        if N.NANOS and not DC.NANO_SITE then DC.NANO_SITE = { N = N.NANOS, BP = BP_PLACER } end      -- (NUKE.NANOS: the silo goes up among the nanos, by them)
        if em and em.antiNuke == 0 and (em.view or 0) >= (N.VIEW or 0.6) then NK.since = NK.since or frame; NK.seenF = frame
        elseif em and (em.antiNuke > 0 or frame - (NK.seenF or -1e9) > 180 * 30) then NK.since = nil end
        local open = NK.since ~= nil and frame - NK.since >= (N.CLEAR_S or 45) * 30
        DC.SILO_INCOME, DC.SILO_SECOND = open and (N.INC or 600) or 1e12, open and (mb.nukesFired or 0) > 0 and (N.INC2 or 1500) or 1e12     -- (a second silo only once the first has fired: n6 paid for two in 16 s, neither fired)
        -- EACH (n8 / n9: a missile every 3 min a silo, 25-85k killed for the silo's 7.7k): after the first launch one silo per EACH m/s of income (60 s mean: a lab
        -- being eaten reads as 1000+ m/s for a second, which paid for n6's second silo), MAX at most
        if N.EACH then
            local inc = res.metalIncome or 0
            NK.inc = NK.inc and NK.inc + (inc - NK.inc) * (1 / 30) or inc
            DC.SILO_WANT = (not open or (mb.nukesBlocked or 0) > 0) and 0 or (mb.nukesFired or 0) > 0 and math.max(1, math.min(N.MAX or 3, math.floor(NK.inc / N.EACH))) or NK.inc >= (N.INC or 600) and 1 or 0
        end
        if open ~= NK.open then
            NK.open = open
            if mb then mb.nukeOpen = open or nil end
            Spring.Echo(string.format("[REACT] %s nuke silo %s: %.0f%% of their base seen in 3 min, %d anti-nukes known (from %.0f m/s)", Clock(frame),
                open and "allowed" or "not allowed", 100 * (em and em.view or 0), em and em.antiNuke or 0, N.INC or 600))
        end
    end
    if DC then S("defense_crew", DC.Update, frame, WG and WG.MetalBot) end
    if frame % CFG.LOG_EVERY == 0 then
        S("status", function()
            LogStatus(frame, res)
            Spring.Echo("[LT] " .. Clock(frame) .. " " .. LT.Status(trans))
        end)
    end
    if not distState.done then S("build_order", BP_PLACER.Update, distState, frame, res) end
end
-- the outer net: whatever a callin still raises (the Unit* bookkeeping, the steps above that are not wrapped) is logged, not fatal
TS.WrapCallins({ "GameFrame", "UnitCreated", "UnitFinished", "UnitFromFactory", "UnitDestroyed" })
end

return M
