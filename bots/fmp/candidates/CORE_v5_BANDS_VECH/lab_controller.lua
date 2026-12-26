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
-- lab_controller.lua -- CORE: the configuration-driven bot (2026-10-16).
-- The lab rules are bar_framework/lab_rules.lua (RAID_BOT's, unchanged); the overrides below are the only difference from it.
-- An empty table is RAID_BOT.  Tunables and tables you can override: the header of lab_rules.lua (M.TUNABLES).

function widget:GetInfo()
    return {
        name    = "Lab Controller",
        desc    = "CORE: queue-based lab manager (bar_framework/lab_rules.lua)",
        author  = "",
        date    = "2026",
        license = "GNU GPL, v3 or later",
        layer   = 0,
        enabled = true
    }
end

local LAB = VFS.Include("LuaUI/Widgets/bar_framework/lab_rules.lua")

LAB.Install(widget, WG, {
    -- T1G: the only COMBAT units any lab may build (lab_broker UNIT_ALLOW; cons, scouts without guns, transports, rez bots always pass).  Rascals
    -- (corfav) are the ground scouts.
    -- (2026-11-24: armflash = the Blitz the Cortex vehicle plant builds with tweakdefs/corvp_blitz.lua; it is the cheap / floor unit too)
    MIX_SWAP = { corgator = "corraid" },   -- user 2026-12-23: "Once the t2 lab is up the t1 labs make brutes"
    UNIT_BAN = { corlevlr = true },   -- user 2026-12-23: "Don't make pounders just turn that off for now"
    VCHEAP_UNIT = "corgator",   -- (Incisors again 2026-11-24 later; "armflash" with the Blitz tweakdef)
    -- CORE_v5_NEEDS: no UNIT_ALLOW (user 2026-11-30: "have no restrictions on units")
    -- PUSH (user 2026-11-25: "a pounder attack ... added in slowly so the fast units can keep raiding ... as the spine gets closer to the enemy try and force
    -- a pounder wall"): Pounders / Thugs at 6% of the army value, up to 25% as the spine's front lab nears the enemy (heavy_push.lua runs them)
    -- (2026-12-14, user: "only make [Pounders] to defend": PUSH off)  PUSH_OFF = nil and { MAX_UNITS = 30,   --[[ user 2026-11-30: at most 30 push Pounders (anchors still join) ]] UNITS = { "corlevlr" }, SHARE_MIN = 0.06, SHARE_MAX = 0.25, FAR = 0.75, NEAR = 0.4, FROM = 6 * 60 * 30, NEAR_K = 0.5 },   -- (NEAR_K: the labs nearest the front build them first)
    OFFSHOOT_ORDERS_ONLY = true,  -- 2026-12-15 (user: "make as few units from [the offshoots] as you can ... the spine that expands towards the enemy should be spending most of the metal"): offshoot labs build only lab_orders requests (guards / located needs)
    AIR_CONS_FIRST = true,        -- 2026-12-15 (user: "there is a lab that will always make air cons first"): no raid / floor / lift request goes ahead of owed air cons (t1g_7: 18 ordered, 0 built)
    SPINE_CON_PRIO = 143,         -- package A (2026-12-14, from CORE_T1G_NEEDS): the spine con ahead of the scouts (scout-first 142)
    REZ_ORDERS = "normal",       -- package C: no rez lab; the rez room is a lab-order request to any lab
    REZ_OVERFLOW = 0,                 -- (user 2026-11-25, "a rez bot shortage": every T1 bot lab -- the spine's too -- puts a rez bot ahead whenever the rez lab's queue is full; else Thugs)
    REZ_START_FRAME = 8 * 60 * 30,    -- rez floor (user 2026-10-25): the line's T1 bot lab (REZ_LAB) makes rez bots from 8:00 ...
    REZ_BASE = 4, REZ_MAX = 100,      -- ... keeping at least 4 alive (more with the army).  2026-10-25 eco_sim (6 seeds): 3:00 / 8 cost 13% income at 10:00
    TICK_PHASE = 41,                  -- 2026-11-22 (KPF 20): the lab tick runs 41 frames after frame % 60 == 0, off the unit / macro planning frames
    REZ_KEEP = 3,                     -- user 2026-12-24 (#204): this many rez bots always, from the moment a bot lab stands (what lies open to them at one moment is no measure: 375 metal at 7:00)
    REZ_FLOOR_PAYS = 2,               -- 2026-11-22 (KPF 16): a floor rez bot only while there is 2x its cost of wreck metal to reclaim per bot
    -- user 2026-10-31: above the floor, rez bots follow the work (rez_broker Demand: wreck metal + missing army hp), up to 100, at most one per 8 m/s
    -- of income, from the starter bot lab too (between its cons) and before 8:00 when there is reclaim near the base (REZ_DEMAND, REZ_INCOME_PER_BOT)
    AIR_SCOUTS_EARLY = 0,         -- user 2026-10-27: the air lab comes at 5:30, so the first scouts are six GROUND scouts (corfav) from the vehicle plant (unit_controller MECH.FIND_SCOUTS = 6)
    SCOUTS_FIRST_ONCE = true, SCOUTS_FIRST = 3,             -- user 2026-10-27: the first six units out of the vehicle plant are ground scouts (inserted at the head of its queue)
    ARMY_QUEUE_MIN = 3,           -- user 2026-10-27: every army lab keeps units queued (nanos waited for the next order between units); 3 deep from 2026-11-22 (user: so it can always start the next unit at once)
    SPINE_CON_FIRST = true,       -- the spine's first ground con goes ahead of the defence picks
    AIR_BUDGET = { UNITS = { corbw = true, corveng = true, corfink = true }, FRAC = 0.15, CAP = 9000, FREE = 0.7 },   -- VECH 2026-12-24: small air may use this share of the energy income (games air1, air1n, air2)
    WAR_BUDGET = { FROM = 480, FLOOR_S = 40 },   -- VECH 2026-12-23 (game c1): static guns, silos and the plays' units come out of the army share too
    BUDGET_FREE_BANK = 800,       -- a metal bank over 800 lifts the army budget (labs were idle with a 2k bank)
    AA_STANDING = 0, AA_STANDING_FRAME = 5 * 60 * 30,   -- T1G: no standing Lashers (fighters are the AA).  CORE_v4: 3   -- user 2026-10-30: three ground AA at home from 5:00 (all labs were uncovered at 8:00); army groups opt in to AA through unit_controller SUPPORT
    SCOUT_LAB_DEPTH = 2,          -- SCOUT WING: each scout lab keeps two scouts queued while the wing is short (lab_rules "scout-lab")
    FIGHTER_MAX = 1000,           -- 2026-11-22 (user: "a cap can be detrimental"): the fighter target follows the enemy air (was 40 x the T1 fighter)
    AIR_PRESSURE_FIGHTERS = 6,    -- user 2026-10-31: 6 more fighters while enemy air-to-ground units are near a raid group (mb.raidAir, click_army AirPressure; DEFENCE_BOT's air)
    -- user 2026-11-01 (the "spine API"): support elements are ordered through bar_framework/lab_orders.lua at the high tier (ahead of the stance loop, paused while a raid
    -- group is at the spine) instead of group-support / support-rush; PENDING_FIRST: an "ahead" want is not asked for a pick while its lab's pending gate is shut
    SUPPORT_ORDERS = true, PENDING_FIRST = true,
    -- user 2026-11-08: air on demand.  A T1 air lab joins the spine (after the first two vehicle plants) once the fighter / Shuriken floor has been short for 20 s;
    -- Shurikens / Wasps also answer covered ground threats (cover_defence pushes them out, which is not a raid), as DEFENCE_BOT did
    SPINE_AIR_LAB = true, COVER_AIR_RAID = true,
    SPINE_AIR_LABS = { PER = 2500, MAX = 6 },
    SHURI_MAX = 35, SHURI_STEP = 8, AA_VALUE_RATIO = 1.5,   -- 2026-12-15 (user: "increces the amount that gets invested into air somewhat. Just a little bit" -- instead of the offshoots): Shuriken floor 25 -> 35 (+6 -> +8 per 3 min), fighters 1.0 -> 1.25 x the enemy air   -- 2026-12-15 (t1g_31b: fighter target 150-320, 3-23 fighters, one T1 air lab; 116 Whirlwinds killed the commander): T1 air labs to the unmet fighter value
    SINK = true,     -- T1GA: the sink labs make Dragons (the macro's SINK).  T1G: no Dragon sink.  CORE_v4: true     -- sink labs make only the sink unit (a Dragon); the macro controller's SINK / SINK_UNIT must match
    DECOY_FROM_SPINE = false,  -- user 2026-11-04: decoys come only from the sink's own decoy labs (metal_sink SINK_DECOY_LABS, lab_rules "decoy-lab")
    AIR_AA_GATE = { MIN = 2000, RATIO = 1.0, STATIC_W = 0.25, AIR2_FREE = true },   --[[ 2026-12-25 (#297): the mass T2 air (needs AIR2) decides about Wasps itself: v DEFENCE_BOT the gate held them 9:02-16:40, four T2 air labs idle and T3 waiting for them ]]   -- user 2026-10-29 (BM_akumar6 game: 24% of metal into Shurikens / Wasps that died to flak + Hawks): none while the enemy AA is large
})
