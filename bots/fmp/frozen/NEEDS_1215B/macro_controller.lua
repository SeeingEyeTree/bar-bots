-- CORE_v5_NEEDS (2026-11-30): CORE_v5 with production by NEED (NEEDS + machine needs_share) instead of the t1_air stances; no bombing, no unit
-- restrictions.  Everything else is CORE_v5's.  See the NEEDS comment below.
-- CORE_v5 (promoted 2026-11-26, user: "This can be promoted as CORE v5 it is pretty good"): CORE_T1G_AIR -- the T1 raid opener, a T1 bomber
-- timing attack, an eco burst, then T2 air (knowledge/bots/core_t1g_air_2026-11-26.md).  The previous CORE_v5 is frozen as CORE_v5_1125.
-- CORE_T1G_AIR v2 (2026-11-26, user after v1's 0-of-3: "using t1 bombers instead of t2 might be better ... 23k was just spent on t2 labs
-- ... give bombers a ramping function of the metal that would go to eco"): CORE_T1G's raiding opener (Incisors -> Brutes), then -- on game
-- state, machine t1_air -- the army share eases up and the extra goes to T1 bombers (Whirlwinds; stance t1ga_ramp, plan.bomber_ramp) from
-- the spine's T1 air plants; Shurikens answer raids.  The bombers bank landed behind the base at most 75 s and go at once when scouted; every
-- fighter escorts.  The spine grows round the base.  (v1, the T2 swap: machines/t1_air_t2.lua, stances t1ga_prep / air / air_hold.)
-- Notes: knowledge/bots/core_t1g_air_2026-11-26.md.  Changes from CORE_T1G are marked "T1GA".
-- CORE_T1G (2026-11-23): CORE_v4's economy with a T1-ONLY army run by the goal system (user: "try and beat the saved version of CORE that was
-- played in those games with just gators brutes fighters, shurikens, and pounders ... the biggest thing will be implementing the goal system well").
-- Opponent: candidates/CORE_1121.  Combat units: Incisor, Brute, Pounder, Valiant, Shuriken, Whirlwind (lab_rules UNIT_ALLOW); the eco may go T2.
-- The goal system (unit_runtime GOALS = { ACT = true }) picks the posture raid / fortify / bomb / mass, machines/t1_goals.lua maps it to the
-- t1g_* stances; bombers fly by the goal's bomb plan, the mass army by click_army's goal focus.  Notes: knowledge/sessions/t1_goals_2026-11-23.md.
-- Everything else is CORE_v4's config (copied 2026-11-23); the T1-scope changes are marked "T1G".
-- macro_controller.lua -- CORE_v4 (user 2026-10-30): CORE_ROWS_ECO's army (machine, stances, unit settings: "just use core rows stuff") and the scout wing, with the nano-column block instead of the mex grids
-- (line_transition/nano_cols, knowledge/bots/nano_cols_2026-10-30.md): NANO_COLS on.
-- Every other key is CORE_ROWS_ECO's; the block's options (ferry, recovery, T2 con lab, parking ...) are the framework defaults (LT.CFG NC_*).
-- (CORE_ROWS_ECO header follows)
-- Same bot as RAID_BOT (stances raid_open -> hold -> raid_late), with the macro and lab rules moved into the framework
-- (bar_framework/macro_runtime.lua, bar_framework/lab_rules.lua).  A bot is this config: change a key, not the code.
-- Keys and their defaults: the header and M.DEFAULTS of macro_runtime.lua.  unit_controller.lua is still RAID_BOT's, unchanged.

function widget:GetInfo()
    return {
        name    = "Macro Controller",
        desc    = "CORE_v4: the line, the nano-column block, the spine, CORE_ROWS_ECO's army, the scout wing (bar_framework/macro_runtime.lua)",
        author  = "",
        date    = "2026",
        license = "GNU GPL, v3 or later",
        layer   = 0,
        enabled = true
    }
end

local MACRO = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/macro_runtime.lua")

-- con #n (n >= 4) is queued ROW_GAP frames after the previous one came out, (and, with CON_FALLBACK_FRAMES, even with no money in the bank)
-- user 2026-11-23: a little more gap on the last few opening cons (#6-#12: 12 s, was 5 s) -- the extra mex cons cost the army value an all-in needs.
-- (eco_sim: 12 s for EVERY con from #6 on cut 20:00 income 5500 -> 4438; the rows keep adding cons all game, so only this window)
local ROW_GAP, ROW_INCOME = setmetatable({ [2] = 20 * 30, [3] = 20 * 30 }, { __index = function(_, n) return ((n >= 6 and n <= 12) and 12 or 5) * 30 end }), { [2] = 20, [3] = 30 }

MACRO.Install(widget, WG, {
    NAME        = "CORE_v5_NEEDS",
    GLOBAL_LEDGER = { FREE_ASSIST = true },   -- FREE_ASSIST (2026-12-15, t1g_27b: 96 free idle nanos with 81k banked). 2026-12-13 (user: "Add a global ledger and make sure no nanos are paused while metal and e are floating"): WG.GlobalLedger, [GL] rows (bar_framework/global_ledger.lua)
    -- ROWS THAT SCALE (user 2026-10-26): the 4 lanes as CORE, then a new row (two halves running east and west from the middle of the line, ROW_CONS cons on
    -- each) whenever a con has no lane -- on the side away from the enemy, until the map edge or ROW_UNIT_FRAC of the unit cap.  A con is ordered 5 s after the last one is out
    -- (a metal-bank gate only slowed the T1 phase in eco_sim; CON_BANK_TRIGGER / CON_FALLBACK_FRAMES are the knobs).  T1 phase only; no air lab, so no mex grids yet.
    SCALE_ROWS  = true, ROW_START_FRAME = 0, GOV_ROWS = false,   -- ROW_START_FRAME 0 (was 5:00; eco_sim 8 seeds 2026-10-27: army spent by 6:00 5.6k vs 5.8k, income at 8:00 169 vs 124, at 12:00 358 vs 297, bank 4:00-7:00 ~120 vs ~180 and ~1000 with the line nano cap) -- old note: no con past the first 3 before 5:00: the opening metal goes to the army (replay 2026-10-27: no army spend 4:00-5:00, then a raid at 5:30; eco_sim: army share of spend by 6:00 12% -> 21%, income at 12:00 937 -> 658, still above CORE 528)
    PLACER_TEAM_BUILD = 3,    -- 2026-12-15 (user: "Don't build a nano with one con have ~3 build the same one"; t1g_33a: 52 spine nanos over 45 s): a free builder in a distributed session helps a frame with < 3 builders before starting a new item
    NANO_LAB_REPAIR = true,   -- 2026-12-15 (user: "Don't do that [guard the lab] repaire units being built by the lab ... the nanos will do other things in the small down time"): nano_broker LAB_REPAIR
    LANE_MOVE_ON = true,   -- 2026-12-15 (user: "Insted of having line cons that finsh a lane have them start a new line"): a lane-done con takes the nearest free lane / grows a row; guards only when none is left
    CAP_MODE = { ECO_ONLY = true, ON_FRAC = 0.85, OFF_FRAC = 0.80, FREE = 450 },   -- 2026-12-15 (user: "Make sure you have the t1 mexs and wind self d when unit cap is a problem"): T1 mexes / winds reclaimed or self-d to keep 450 slots free from 85% of the cap; the line builds nothing new meanwhile
    HELP_LANES = true,   -- a con whose lane is done guards a builder on a lane still being built (real game 2026-10-27: 3 cons stood idle at the far end of their lanes from ~9:00)
     ROW_CONS = 3, ROW_BOTH = false, ROW_COLS = 32, ROW_UNIT_FRAC = 0.5, ROW_MAX = 3,   -- 3 grown rows on top of the 4 lanes; each is ONE lane (32 columns, east only), user 2026-10-26
     ROW_FAN = true, FAN_COLS = 32, LINE_K_LAST = 23,   -- 2026-12-15 (user: "extend the lengh of the lines so the cons have more time working ... extend the t1 eco phase"): back rows 16 -> 32 columns, the 4 main lanes 16 -> 24; eco_sim 4 seeds 10 / 12 / 14 / 16 / 20 min 442 / 728 / 1,442 / 3,040 / 4,324 -> 568 / 870 / 1,770 / 3,322 / 4,150 (side rows ROW_COLS 48: no effect)
       -- user 2026-11-21: rows grow 3 ways (3 side rows + 10 rows running back past the starter, nearest the lab first; line_crew LC.FAN)
    MAX_CONS    = 1e9,
    CON_GAP     = {}, CON_INCOME = ROW_INCOME, CON_BANK_TRIGGER = 150, CON_FALLBACK_FRAMES = 0,   -- 2026-12-14 (user: "turn on always on bot cons until we have enough for the lines ... part of this [the Grunts] is to buy time so we want to catch back up in eco"): a con is queued the moment the last one is out while a lane is free (SCALE_ROWS lane check); was ROW_GAP (20 s for #2-#3, 12 s for #6-#12, 5 s after) + income / bank / 5 s timer
    --   -- eco_sim (ecosim/sweeps/rows1.json, 6 seeds): a bank gate (100-600) is slower than a con every 5 s: income at 10:00 288 / 283 / 220 / 181 vs 358
    -- ROWS: lines that scale with cons (user 2026-10-27); everything else is CORE (state machine, Dragon sink).
    -- (scouts, AA and the raid-response floors of the lab rules still make their few units)
    -- ARMY_SHARE_FIXED (nil = off): the army share comes from CORE's state machine (MACHINE below, machines/core_default.lua), user 2026-10-27; a number pins it (0 = pure scaling)
    SINK        = true,             -- T1GA (user 2026-11-26: "make sure that the sink is on"): Dragon sink labs once the spine cannot spend the income.  T1G: false.  (T1G: no Dragon sink (a float goes into more T1 spine blocks: slot_spine GRID float growth).  CORE_v4: metal sink on (metal_sink.lua): extra labs make Dragons once the spine cannot spend the income
    SINK_UNIT   = "corcrwh",       -- the sink unit: a Dragon (the framework default, named here so it is visible)
    -- user 2026-10-26 (slimegirl game): nothing is known about the enemy at first, so the army share is 35% (SHARE.unscouted) and the units hold at home;
    -- once the enemy is located, game_plan's `scout` rule picks raid_open (weak enemy army) or stays on hold (strong), see strategy_hooks.game_plan
    -- CAP_MODE (user 2026-11-08, bar_framework/cap_mode.lua): at 90% of the cap T1 eco is reclaimed (self-destructed where no nano reaches) to keep 200
    -- slots free for Dragons and the proxy; the labs build only Dragons, air scouts, Demons, Behemoths and cons; the unit side culls fighters, Wasps,
    -- Shurikens and T1 army and sends everything else at the enemy.
    -- T1G: no CAP_MODE (it builds Dragons / Demons / Behemoths).  CORE_v4: CAP_MODE = {},
    DEFENCE_INTERRUPTS = { T2_INCOME = 1e9 }, DEFENCE_FROM = 8 * 60 * 30,   -- DEFENCE_FROM (2026-12-14): no Twin Guards / anchor Pounders before 8:00 (the offshoot labs)   -- T1G: Twin Guards only, never the T2 Viper pop-up.       -- user 2026-11-23: standby cons drop Twin Guards / Viper pop-ups / AA at the forward spine and the nano columns when the units cannot hold a raid (bar_framework/defence_interrupts.lua)
    EARLY_SCOUTS = { after = 3, unit = "corak", n = 2, every = 30 * 30, till = 4 * 60 * 30, batches = 2 },   -- (user 2026-12-14 later: "only make 4 grunts ... they cost too much early ... the bot was ~2k metal produced behind")   -- (user 2026-12-14: "make 2 grunts every ~30 seconds after the first 2 up to 4 min"; they go out as their own pairs, early_pair.lua)   -- 2026-12-14 (user: "make 2 grunts at the time I did ... they can get good value and scouting at the very least"): 2 Grunts ahead in the starter lab once con #3 is out (~2:26; the user's were out by 2:38)
    CON2_AFTER_NANO = true,
    AIR_CON_LAB_HOLD = true,    -- 2026-12-15 (user: "a lab that will always make air cons first"): a lab with an air con queued builds it before anything else
    NC_FROM_LINE = { from = 4, every = 3, max = 1 },   -- 2026-12-15: cons #4, #7, #10 (once the block is open) work the nano columns (with LT NC_EARLY)        -- 2026-12-15: con #2 only after the starter's first nano stands
    SPINE_FROM_LINE = { from = 5, every = 3, max = 4 },   -- 2026-12-15 (user: "pull some of the bot cons that are always built into the spine ... a few more early cons"): cons #5, #8, #11, #14 go to the spine
    -- (EARLY_GRUNTS back on 2026-12-15, user: "I think you turned off the reactive grunts don't do that": the framework default, 2 when an enemy is seen before 4:00)
    LINE_CONS_HIGH = true,         -- user 2026-11-08: the line's cons build at HIGH builder priority (first dibs on metal over the spine nanos)
    PLACER_FOREIGN_IDLE = false,   -- 2026-12-15: OFF -- it also overrode our own GUARD orders (cons assisting labs): line cons by 10:00 ~45 -> ~36 in the games after it (t1g_18a: placer sessions sat behind stock-widget REPAIR / GUARD orders; the air lab now gets its order directly)
    CMDR_FLEE_SMART = true,        -- 2026-12-15 (t1g_8 / 12a / 16a: the commander fled out of an overrun base into the open and died)
    CMDR_TO_SPINE = true,          -- user 2026-10-27: the commander moves to the spine once its part of the row is done
    TICK_PHASE = 3,                -- 2026-11-22 (KPF 20): the macro's 10-frame tick runs 3 frames after the unit controller's planning frames
    CMDR_HIDE = true, CMDR_HIDE_AT = "spine",   -- user 2026-11-23: the commander hides behind the spine (better defended than the nano columns' edge)              -- 2026-11-22 (KPF 10): once the nano-column block is placed the commander hides at its far edge (jammer + 2 AA, cloak when an enemy is near)
    CAP_T1_FRAC = false,           -- T1G: T1 units are the whole army (strategy.lua would drop them from the stances at 60% of the cap: eco_sim army spend -> 10 m/s from 14:00)
    ARMY_SHARE_MAX = 0.95,         -- T1GA: the air all-in runs at 0.95 (t1_air allin).  CORE_T1G: 0.8
             -- user 2026-10-29 (BM_akumar6 game: the share sat at 1.0 for 2.5 min and the income went flat): never more than 80% to the army, at least 20% eco
    -- 2026-11-08 (AREA_DEFENCE): v4_rows_raid with the wall stances (12 Incisors / 10 Brutes : 1 Pounder) and defended eco bursts (machines/v4_defence.lua)
    MACHINE    = "needs_share",    -- CORE_v5_NEEDS: production by need (bar_framework/needs.lua); the share machine only (t1_air's stances are gone)
    UNIT_SWAP  = { corthud = false, corlevlr = false, corshad = false },   -- corshad (2026-12-15): no Whirlwinds   -- 2026-12-14 (user: "way over making pounders ... only make them to defend"): no Pounder share in any stance; Pounders come only from GUARDS' anchors (a threatened spine block)
      -- 2026-11-30 (user: "Get rid of the thug share"): the stances' never-built Thug share is dropped; the push asks the spine for its own forward bot labs (heavy_push REZ LABS_PER)
    GUARDS     = true,             -- 2026-11-30 (user: "spine labs make pounders when enemy units are moving to attack them, add that to CORE_v5"): CORE_NEEDS' anchors (needs/guard_runner.lua; unit side: unit_controller ANCHORS)
    -- CORE_v5_NEEDS (2026-11-30, user: "all this is doing is changing the API that you use to order units from the spine"): the spine's units come
    -- from the needs (mass: count first, quality as the budget allows; the fighter floor; the guard needs) instead of the t1ga_* stances.  One
    -- part at a time: no bombing run (PORTFOLIO BOMB = false) and no needs heavy push (HEAVY = false: v5's lab PUSH want builds the Pounders,
    -- heavy_push owns them); the guard as v5's GUARDS had it (anchors only: no eco / air guards).  PLAN = the raid plan v5's stances had.
    NEEDS      = { PORTFOLIO = { HEAVY = false, BOMB = false }, GUARD = { ECO = false, AIR = false, FROM = 8 * 60 * 30 },   --[[ FROM (2026-12-14): no anchors before 8:00, as DEFENCE_FROM ]]
                   PLAN = { army = "raid", survive = false, support = "unless_raided", raid_groups = 5, batch = true, prod_s = 3 } },
          -- T1G: the goal system's posture -> t1g_* stances, never past T1.  CORE_v4: "v4_demons".      -- user 2026-11-09: v4_defence with T3 = Demons in a line (+ AA when air is near), no Tzar groups; also on the first lab that builds Demons.  Was "v4_defence".
    -- (v4_defence's history: user 2026-11-01: raid stances only (rows_eco_legacy without t1_hold / t2_hold; machines/v4_rows_raid.lua).  Was "rows_eco_legacy".)
    -- state machines (machines/core_default.lua, machine_editor.html): when to switch stance and army share; the options below are the fallback if it fails to load
    STANCE     = "t1g_raid",          -- opening game plan: hold until the enemy is located
    HOLD_STANCE = "t1g_fortify",          -- after bad trades while behind (strategy_hooks.game_plan)
    PLAN        = { raid = "t1g_raid", hold = "t1g_fortify", start_hold = true, scout = { min_stay = 1800 } },
    SHARE       = { unscouted = 0.35 },
    ESTOR_SLOTS = 2,               -- the last two slots of the commander row hold energy storage (line_crew)
    LATE_STANCE = "t1g_raid_brutes",     -- once the unit cap is filling (strategy_hooks.cap_switch)
    -- fast stance transitions (2026-10-16, slot_spine.lua): labs swapped in two waves, a resident T1 vehicle + T2 bot con per block,
    -- no nano parking near a swap, an idle lab becomes a T2 bot lab
    SINK_MAX    = 40,              -- 2026-10-25: 10 labs absorb ~4.3k m/s (10 x ~430) and the bank floated to 600k at 9.4k income; one lab with 32 decoys takes ~430 m/s
    SINK_PARALLEL = 5,             -- labs being placed at once (24+ are needed at 9-10k m/s)
    -- user 2026-11-04: the sink makes its own decoys and brings its own build power (eco_sim 2026-11-04, 30 min at 0 / 20 / 60% army: the line's 6 decoy labs made
    -- 40-50 decoys a minute where 100-120 were needed, 0.7-2.4M metal wasted; their exits got blocked in real games).  DECOY_LINE is off (LT_CFG below).
    --   SINK_DECOY_LABS: T2 bot labs at sink spots, placed by a T1 bot con flown there, 11 decoys of their own (~3.9k BP, a decoy every ~9 s)
    --   SINK_LIFT: nano-column nanos flown to the sink sites (16 per decoy lab, up to 32 per sink lab), given back as decoys arrive (bar_framework/sink_lift.lua)
    SINK_DECOY_LABS = true, SINK_LIFT = true,
    SINK_HELPERS = 1,              -- (was 6) the lifted nanos build the lab frames; 6 air-con helpers per frame took the block's cons (eco_sim 2026-11-04: mohos 813 vs 887 at 20:00)
    SINK_NURSERY = "rows",         -- user 2026-11-04: when the block's idle nanos run out, the nano fronts fill the rows the pattern skipped (and refill them once flown)
    SINK_FORECAST = true,          -- user 2026-11-04: the sink sizes itself for the surplus 150 s ahead (the eco's spending falling off, nano_cols/plan.lua forecast)
    SINK_CAP_RESERVE = 40,         -- no new decoys (and no nanos lifted) while fewer than 40 + 2 per sink lab unit-cap slots are free: the Dragons need them
    SINK_PITCH  = 512,             -- room for a lab's ring of lifted nanos between spots (was 384)
    SINK_ROW = 7, SINK_SPARE_ROWS = 6,   -- wider rows, and more spare ones (eco_sim 2026-11-04: "no free sink spot" at 25:56 with 25 labs; with the 512 pitch many spots fall off the map)
    -- the 4-6k opening (CORE_6K, user 2026-10-26): few nanos on the line and the spine until 7:00 -- the metal goes to the army.  CORE_6K's other half (GRIDS_OPENING 1 / MAX 2, no air-con reserve) is NOT used:
    -- in eco_sim it cut 20-min income from ~4.9k to ~0.9k for about the same army
    -- LINE_NANO_CAP removed 2026-10-27 (user): the line builds as many nanos as it can use -- they are the build power the eco scales with; eco_sim: with the cap the bank sat at ~1300 at 5:00, without ~400

    -- the air lab (and with it the mex grids) is built at 6:00 (best of 6/7/8/9/10:00 in eco_sim, ecosim/sweeps/rows4.json; 3 one-lane rows run dry ~8:30); the spine starts early so the army is not held back
    LT_CFG      = { SHARE_GOV = true, GOV_KEEP_GRIDS = true, NANO_CREW_PAUSE_SHARE = 0.5, GOV_AIR_LAB = true, SHARE_GOV_ALPHA_CAP = 0.6, SHARE_GOV_MIN_ALPHA = 0.5,   -- the share governor makes the machine's high shares (start 1.0, push 0.8, attack 1.0) bind, capped at 60% (eco_sim opening4.json: army 37% of spend by 6:00, 28% by 8:00, income at 20:00 3.7k vs 4.8k without it)
        -- air lab at 6:00 (user 2026-10-27: 4:00 / 5:00 / 5:30 ate too much metal and energy; eco_sim, 8 seeds, 20% army, income at 20:00: 2:30 6342, 3:00 6647, 3:30 6809, 4:00 7068, 4:30 6374, 5:00 5472, 6:00 4388; with no army 3:00-3:30 is best, 8.6-8.9k)
        -- user 2026-10-27 (replay): the lab was late and the bank floated -- from 5:00 it goes down as soon as the metal bank floats (AIR_LAB_FLOAT), 7:00 at the latest
        EARLIEST_FRAME = 150 * 60, LATEST_FRAME = 210 * 60, AIR_LAB_FLOAT = true, AIR_LAB_INCOME = 110, GOV_AIR_LAB_MAX = 600,   -- mirror 2026-10-27: the army share kept the bank ~0 until 7:15, so the bank test never passed; income 110 m/s is reached ~5:30; the governor may hold the lab 20 s at most
        NANO_COLS = true,      -- user 2026-10-30: the nano-column block replaces the mex grids (eco_sim: income doubling 1.71 min vs 2.52 for the grids)
        SPINE_EARLY = true,    -- the spine (and with it the labs' army want) starts when the vehicle plant has a site, not with the first grid: the army starts at 4:00, the air lab at 5:30.  (These four options sat inside the comment above until 2026-10-27 and were never applied.)
        NANO_FIRST = 2, GRID_REACH = true, GRID_REACH_WAIT = 1800,    -- a new grid opens only when a finished nano reaches one of its nano spots (replaces the bridge nano); after 60 s of waiting it opens anyway (eco_sim rows6.json: no wait limit 1722 m/s at 18:00, 60 s 2858, 20 s 2774, gate off 2890)
        GRID_BRIDGE = false,   -- every grid starts with 2 chained nanos; a grid out of reach of a nano gets a bridge nano from its neighbour first (user 2026-10-26)
         VP2 = true, SPINE_AT_VP = true, RAID_FOCUS = true, RAID_FOCUS_ARMY = { RATIO = 1.3, MIN = 300, MAX_S = 60, COOLDOWN_S = 45 },   --[[ 2026-12-15 (user: "'high prio' army if we see army that we can't match ... set [the line nanos] on a lab and high prio them"): every nano in reach of a ground army lab builds units at high priority while the scouted enemy ground army outweighs ours, or a raid is on the base ]]   --[[ VP2 back on (user 2026-12-14: "make sure that there are two vehicle labs in the line ... it was floating 2k metal partly because of that") ]] VP_NANO_ASSIST = false, VP_NANOS_FIRST = true, AIR_LAB_NANOS_FIRST = true, AIR_LAB_NANO_ASSIST = false, VP_WAIT_AIR_LAB = false, VP_DONE_FRAME = 4 * 60 * 30 + 15 * 30, GRID_FAST_INCOME = 1, LAB_NANOS_FIRST_GRID = true, GRID_START = { cap = 2, eco = 0, nanos = 2, wait = 30 * 30 }, T2BOT_LAB = false, DECOY_LINE = false, REZ_LAB = false,
         SCOUT_LAB = false, RADAR_RING_ANY_LAB = true, RADAR_RING = true, RADAR_RING_OFFSHOOTS = false, NC_RADAR = true, NC_BUILD_AFTER_NANOS = 3, T2BOT_INCOME = 400, NC_T2_LAB_INCOME = 450, NC_WIND_UNTIL_FUSION = 4,
         NC_T2_LABS_MAX = 16, NC_T2_LAB_AIR_EXTRA = 2, NC_T2_LAB_FLOAT_S = 45,
         NC_T1_AIR_LAB = 280,
         NC_WIND_ROWGAP = true,   -- user 2026-11-21: gaps between wind rows (blueprints/general/nc_wind_block_rowgap16.lua): costs a little eco, worth the resilience
         NC_LEAN = { BANK = 300, FLOAT_S = 6, MIN_NANOS = 0, NANO_SESSIONS = 2, SESSION_NANOS = 3, HIGH = true, PAYBACK_S = 120 }, NC_FERRY_NANOS = 4,   -- 2026-12-15 (user: "10k metal in bp for 1k metal in eco is ridiculous"): nanos only as needed, cons only where nanos reach
         AIR_CON_CAP = { n = 6, from = 300, per_income = 100, max = 16 },             -- (user: "You only need ~4 air cons"; eco_sim: 6 + 1 per 100 m/s over 300 doubled fastest, 20:00 2,862 m/s): T1 air cons alive + ordered
         CON_LAB2 = { AFTER = 20, NANOS = 2 },   -- 2026-12-15 (user: "build a nother bot lab with 2 nanos near it that makes more bot cons ... after ~20 cons"): line_transition/con_lab.lua
         NC_T2_LAB_FIGHTERS = false, NC_T2_CONS = false,   -- 2026-12-15 (user: "T2 nano cols you only make one t2 air lab and a few t2 cons at least at the start. There were two t2 air labs for no reason")
         NC_T2_ONLY = { LAB_INCOME = 300, AIR_NANOS = 6, LAB_NANOS = 8, RETRO_NANOS = 6, PAYBACK_S = 90, FLOAT_BANK = 1500, FLOAT_S = 20 },   -- nano plan (2026-12-15, user: "use the first few nanos for the air lab ... t2 lab in range of at least 8 nanos ... only add on more bp as need or if there is a float")   -- 2026-12-15 (user: "Experment with having the nano cols only do t2"): no T1 eco in the block,
                                              -- the line carries T1; eco_sim 4 seeds 10 / 14 / 20 min 490 / 1,029 / 2,766 -> 384 / 1,222 / 4,236
         NC_IDLE_ABORT_S = 90,    -- 2026-12-15 (t1g_9: a con sat on an unplaceable T2 lab site 10:30-20:00; no T2 all game)
         LINE_AIR_LAB_VIA_NC = { WAIT_UNTIL = 8 * 60 * 30 },   -- 2026-12-15 (user: "If you are going to make an air lab in the nano cols so quickly cut the one in the line")
         FIRST_AIR_CONS = 3,      -- 2026-12-15 (user: "force build ~3 air cons from the first air lab"): ahead of everything, past every cap
         NC_SLOTS = true,         -- 2026-12-15 (user: "slot based like the lines ... spread out the fusions"): mex / wind cells by need, one spread fusion per energy block
         NC_LAB_ONE_FIRST = true,   -- user 2026-11-21: one T2 air lab first, more when wanted (the 2nd one stalled the eco)
         -- 2026-11-22 (KPF 27, user: too many T2 labs): T2BOT_LAB off (the legacy line T2 bot lab; the spine makes its cons from its own labs), and a
         -- second+ T2 air lab only once every block lab is >= 50% utilized (NC_T2_LAB_NEED, user: "based on utilization ... remove the max";
         -- NC_T2_LABS_MAX / NC_T2_LAB_AIR_EXTRA / NC_T2_LAB_FLOAT_S below are ignored under it; knowledge/tracking_log.md #2)
         NC_T2_LAB_NEED = true,
         NC_LAB_FEED = { R = 400, UTIL = 0.9 },   -- 2026-11-22 (KPF 27, user): more air = more nanos round the lab (fill its N-col rows, never park them), not more labs
         NC_LEAP = false,         -- 2026-12-15: off (eco_sim vacuum, 4 seeds, with NC_SLOTS + FIRST_AIR_CONS: income 14:00 902 -> 1,162, 20:00 1,956 -> 2,858; the crews held the 3 first air cons idle till ~7:20)
         -- (was) NC_LEAP = { FRONTS = 4, MOST_FRAC = 0.75, CREW = 3, PULL_UNTIL = 8, TRANSPORTS = 3, TRANSPORTS_MAX = 8, HOP_AT = 0.5, FILL = { income = 300 } },   -- user 2026-11-21: watch the leapfrog crews in game (eco_sim: ahead to ~10:00, behind 12-20 min; nano_cols/crews.lua)
         -- 2026-12-14 (user: "check if there are just some generally good things that are missing ... one that forces the first few labs in the spine and one that brings the random rez bot and air labs in the line into the spine"): CORE_NEEDS packages A + C, as CORE_T1G_NEEDS runs them.
         --   A (spine on time): VP2 off + SPINE_AT_VP (the first block opens at the line's vehicle lab) and SPINE_CFG GRID FIRST_LABS / EARLY_BLOCKS below.
         --   C (no line labs for rez / scouts): REZ_LAB / SCOUT_LAB off -- rez bots and scouts are lab-order requests to any lab (lab REZ_ORDERS, unit SCOUT_WING ORDERS); the radar ring takes its cons from any lab.
         VP2_WAIT_MAX_S = 0, SPINE_DELAY_S = 0,
         NC_EARLY = { FROM = 3 * 60 * 30 + 30 * 30, GROUND = true, HANDOFF = true, AIR_CONS = 4 },   -- 2026-12-15 (user: "have the nano cols start with bot cons ... an air lab in the nano cols that makes air cons first ... handed over to the spine"): the block opens at 3:30, ground cons place it, its own air lab   -- 2026-12-15: the spine opens when the first line vehicle lab stands, not after VP2 (game: spine opened 5:57; its 4 SPINE_FROM_LINE cons from 3:21 had nothing to do)
         NC_KEEP_OFF_SPINE = { PAD = 200 },
         -- 2026-12-14 (user: "We are trying to optimize for always on cons ... use the line cons that we are investing so much into"; line_transition/line_guard.lua):
         LINE_LLT = false,  -- OFF 2026-12-15 (user: "turn off the llt intrurp in the lines for now I need to come up with better triger condtions"); was {}: "have the line cons build llt (guard) like a normal mex or wind if units are coming to attack them ... 6 cons build an llt"
         -- (LINE_POPUP off 2026-12-15, user: "Get rid of the impromptu lab from the line cons")   -- (CORE_T1G_NEEDS) the nano block keeps off the spine's lattice
         NC_PLAN = true, EP_RATIO = false,
         NC_LAB_RESERVE = { EVERY = 4, OFFSET = 2 },
         -- T1GA (t1ga_t2air, plan.air_prep): T2 air labs + fed nanos in the reserved spots for 60% of the income on the T2 air comp, energy >= 30 E/m
         NC_AIR_PREP = { SPEND_FRAC = 0.6, LAB_BP = 1500, E_RATIO = 30, MAX_LABS = 12, PARALLEL = 2, UNITS = { corhurc = 0.38, corvamp = 0.16, corape = 0.14, corawac = 0.03 } },   -- T1GA (user 2026-11-26): T2 air lab spots kept empty so every nano reaches one; labs only there, only when wanted
         -- (T1GA v1 had NC_AIR_PREP here: T2 air labs + fed nanos + an energy floor; v2 spends on T1 air plants from the spine instead)
         LANE_CON_TO_SPINE = 0,   --[[ 0 since 2026-12-15 (user: lane-done cons start a new line, the spine over-made cons: 22 at 7:10; eco_sim s1 6 of 10 went at 7:17-9:23).  Was 10: 2026-12-14 (user: "the bot can't be floating 11k metal 8 minutes into the game"; 7 spine blocks 8:00-10:31 while it wanted 140-180 nanos -- builders were the limit): up to 10 done line cons help the spine (was 3) ]]   -- user 2026-11-23: idle line cons (lane done) help the forward spine grow (slot_spine WantsBuilders)
         NC_UNIT_FRAC = 0.55 },        -- user 2026-11-08 ("it was building the nano col larger than the unit cap would allow"): the block's eco budget 70% -> 55% of the cap   -- user 2026-11-04: the block's mex / energy choice by look-ahead (nano_cols/plan.lua); the energy push uses the same target (no fixed 15)   -- user 2026-11-01: one T1 air lab in the block from 280 m/s: the air lift's transports (Quakers / flak trucks to their groups) and more fighters   -- user 2026-10-31: a lab block holds TWO T2 air labs; up to 10 labs, 2 more while enemy air is near a raid (raidAir), 1 more while the bank floats over 45 s of income.  T2 earlier (600 -> 400 / 450) but wind goes on until 4 fusions stand (user 2026-10-30: E stalled and metal floated; eco_sim 4 seeds: income at 18:00 2591 vs 2520, metal float at 16:00 11.5k vs 13k)
    --     -- NC_BUILD_AFTER_NANOS 3 (user 2026-10-30; eco_sim: first block 7:46 -> 7:01) -- SPAM_LAB (user 2026-10-30): a T1 bot lab + 4 nanos on the line that makes Grunts for the army groups' spam element (line_transition/spam_lab.lua; unit_controller SUPPORT)   -- REZ_LAB: a T1 bot lab on the line for the rez floor (line_transition/rez_lab.lua)        -- a T2 bot lab on the line's last slots at 600 m/s (t2bot_lab.lua): T2 bot cons for the blocks
    -- SCOUT_LAB (SCOUT WING, user 2026-10-30): an air lab (from 7:00) + a vehicle lab (at 250 m/s), 2 nanos each, past the end of lane 4, that make only scouts, rebuilt when killed (line_transition/scout_lab.lua; unit_controller SCOUT_WING)
    SPINE_CFG   = { COVER_FRAC = 0.99,   --[[ (user 2026-11-25: the spine must add bot labs for rez bots / Thugs; at 0.95 the 4% Thug share never got a lab) ]] CONS_MIN = 2, CONS_PER_INCOME = 150, CONS_MAX = 10, CON_SHORT_FIRST = true, EARLY_CONS_LABS = 3, EARLY_CONS_UNTIL = 8 * 60 * 30, CON_CAP = 0, CON_CAP_UNTIL = 8 * 60 * 30, NANO_SHARE_CAP = 0.8,   --[[ 2026-11-24 (game I1: 1 block / min, 60 spine nanos for a need of 242 at 17:40, the army got 20-25% of the spend): more cons, the 1-con cap ends at 6:00, nanos sized to 80% ]] NANO_BUILD_UTIL = 0, LAB_MIN_NANOS = 0,   --[[ 2026-12-15: a spine lab no longer waits for 2 standing nanos (game: 'lab corvp waits for nanos: 0 stand' 5:57-6:42) ]] CORE_NANOS = 2, GUARD_NANOS = false, BLOCK_LAB_NANOS = 4, RUSH_NANOS = false, RUSH_SHARE = 2, REBUILD_NANOS = true, FLOAT_MULT = 2.5, EARLY_CONS = 3, FIRST_LAB_NANOS = 0,   --[[ 2026-12-15 fast spine start (real games vs CORE_v5_1125, one each: first spine lab 9:15 -> 7:07, bank at 9:00 10.5k -> 1.9k, eco lost by 10:00 2.5k -> 0.8k): CON_CAP 0 (was 1 to 8:00), EARLY_CONS 3 (was 1), NANO_BUILD_UTIL 0 (was 0.45), FIRST_LAB_NANOS 0 (was 2) ]]   --[[ (no FIRST_VP: GRID.FIRST_LABS decides the first labs) ]] LAB_CANDIDATES = { "corlab", "corvp", "corap", "coraap", "coravp", "coralab", "corgant" }   --[[ user 2026-11-30: every lab ]]   --[[ T1GA: the T1 air plants for the bomber ramp, the T2 air plant for t1ga_t2air ]], RECLAIM_UNNEEDED = true, RECLAIM_DELAY = 0, FAST_CLEAR = true, RECLAIM_ON_STALL = true   --[[ T1GA (user 2026-11-26: "as soon as an air lab is not needed it should be eaten ... If you stall on m eat a lab"): unneeded labs are cleared at once by every nano in reach; surplus labs too while metal stalls ]], FRONT = 600, BLOCK_PITCH = 320, WAVE_SWAP = true, BLOCK_CONS = true, BLOCK_CON_UNITS = { "corcv" }, AIR_LABS = { coraap = true }, IDLE_LAB_T2 = true, BUILD_AHEAD = 0.5, NANO_UTIL_GATE = 0,
        -- user 2026-11-23: the FORWARD SPINE (slot_spine GRID): small blocks (a T1 lab + 4 nanos) on a lattice growing toward the fighting / the
        -- enemy's build power; T2 labs swap into the lanes, gantries into the crossings, nanos fill what the swaps empty (knowledge/bots/forward_spine_2026-11-23.md)
        GRID = { BLOCK_LAB = true, SWAP_NEAR_CON = true,   --[[ SWAP_NEAR_CON (2026-12-15): a lab job's far con is swapped for a nearer free one ]]   --[[ 2026-12-15 (user: "After the 4 nanos are built a lab should always be placed") ]] FIRST_LABS = { "corvp", "corvp" }, EARLY_BLOCKS = 1,   --[[ package A (2026-12-14): the first 2 spine labs are vehicle labs, nothing else first ]] OFFSHOOTS = false --[[ OFF 2026-12-15 (user: "Turn off the offshots ... I have not ever seen an offshot get value ... could better be served by just investing in more air"; they took the spine's nanos). Was { N = 2, AIR_DROP = 4, ROWS = 0, SIDE = 8 } ]],   --[[ user 2026-11-30: 2 offshoots, each ONE block deep along the base edge (ROWS 0), 4 nanos flown in per block; the main lattice pulls toward the enemy again (PULL removed: "the normal pull towards the enemy like default but it just tries to open up extra grids 1 layer deep around the base") ]] CHAIN = true,   --[[ user 2026-11-30: block nanos nearest-first to standing build power ]] SIDE = 6, SIDE_COST = 0, COLS = 2, LEAP = false, SHORT_GROW = { MARGIN = 4, FROM = 8 * 60 * 30, AHEAD = 1.5 }, PARALLEL = 4, FLOAT_CONS = 20, FLOAT_CONS_PER_INCOME = 75, SHORT_CONS = 4, CONS_PER_BLOCK = 3,   --[[ 2026-12-15 (user: "The spine is also way over making cons. There were 22 at 7:10"; t1g_31a 12 / 23 / 33 spine cons at 6:30 / 7:30 / 9:30, 12-21 idle): 20 only at ~1.4k m/s ]] FLOAT_FORCE_S = 20, STUCK_JOB_S = 240,   --[[ STUCK_JOB_S (t1g_21a: block jobs 4-8 min old held the growth) ]]   --[[ FLOAT_FORCE_S (2026-12-15, t1g_14a: 30-87k banked, 4-6 block jobs "still building") ]]   --[[ (2026-12-14: 6 / 12 tried for the float -- eco_sim 20:00 income 2270/2140 -> 1782/1455, 2 seeds; kept 4 / 8) ]] REAL_OBSTACLES = true, SLOT_GROUND_TEST = true, EAT_BLOCKERS = 200, LAB_UTIL_GATE = { UTIL = 0.45, AGE_S = 60, FEED_S = 30, FULL_BUSY = 0.8, TRANSITION = { FIRST = 2, PARALLEL = 2 } } }   --[[ user 2026-11-30: REAL_OBSTACLES, SLOT_GROUND_TEST, LAB_UTIL_GATE as CORE_T1G_NEEDS ]],   -- SHORT_GROW / HIGH (user 2026-11-24: "you just need way more nanos and labs"): short of the nanos the spend needs, the lattice grows as if floating (4 blocks at once, 8 cons); its labs and nanos at HIGH builder priority (the nano columns' focus nanos are HIGH)
          -- LEAP (user 2026-11-24): far from the fight (> 4k) the spine opens its next block 2 rows ahead, the first 3 with 2 nanos flown in
        -- (user 2026-11-23, game 3's T3 swap took 3 min with no units made: WAVE_SWAP on = every lab the new stance drops keeps making the old
        -- stance's units; corgant out of AIR_LABS = a T2 ground con from the spine's plants may place the gantry too, not only an air con)
        PARK_FRONT = true, KEEP_UNTIL_BUILT = true, FREE_ON = 0.35, FREE_OFF = 0.20 }   -- FREE_ON / OFF (2026-12-14, user: "the share should only park things if resources are limited"): no spine nano parking while both banks are >= 35% (was 50 / 30)   -- KEEP_UNTIL_BUILT (2026-12-14, from CORE_T1G_NEEDS): make before break -- a lab the plan drops stays until its replacement stands   -- (2026-11-30: CON_PLAN + NEAR_CONS tried and turned off again -- eco_sim, 2 seeds: income 16:00 780 vs 1008, fewer mexes; user: "keep CON_PLAN and NEAR_CONS off"),   -- user 2026-11-23: parked nanos are the ones furthest from where units are needed (a raid at home, else the front)
    -- SPINE_CFG (user 2026-11-08: "The bot lab that makes cons for the spine got blocked. Just remove it and use air cons for the t3 labs in the spine"): no T2
    -- bot lab in the spine's candidates and no T2 bot con as a block resident; the T3 lab is an AIR_LABS lab (a T2 air con places it, like the T2 air plant).
    -- SPINE_CFG (user 2026-10-27): GUARD_NANOS false = nanos in the spine are left alone (no guard of a lab), they are only parked to the army share; REBUILD_NANOS replaces nanos the enemy killed
    -- everything else: the defaults in macro_runtime.lua (RAID_BOT's values)
})
