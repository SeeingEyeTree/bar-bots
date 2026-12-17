# CLAUDE.md history, moved out 2026-12-16 (word for word)

These were the "Main bot and test settings" entries of CLAUDE.md (lines 7-455 on 2026-12-16): dated notes on which bot was current and what
each session tuned.  CLAUDE.md now holds purpose, method, current state and standing rules only (user 2026-12-16: "put a note to not put
session logs in claude.md there is a diffrent spot for it and you don't want to cluter it up too much").  The earlier move: claude_md_history_2026-10-14.md.

## Main bot and test settings

**2026-12-15: work happens in `candidates/CORE_v5_NEEDS` from now on** (user: "swap to a needs based one ... I want to work in that system from
now on"). It is CORE_v5 with production by NEED (`NEEDS` + machine `needs_share`; no bombing, no needs heavy push, no unit restrictions) plus
every 2026-12-14/15 change (3-way merged from CORE_v5): early Grunt raiders (`EARLY_PAIR`), always-on line cons, line-con LLTs (`LINE_LLT`),
area-defence intercept, spine packages A + C, no Pounder push, defence from 8:00 (`DEFENCE_FROM`, needs `GUARD.FROM`).  Hand-play it as
`CORE_v5_NEEDS_HUMAN`.  `deploy.ps1` / `eco_sim.py` still default to CORE_v5 (stance-based, kept as the reference).  The pass-by-pass notes:
`knowledge/plans/core_v5_complete_2026-12-14.md`.

**2026-11-26: `candidates/CORE_v5` is the main bot** (user: "This can be promoted as CORE v5 it is pretty good"). It is CORE_T1G_AIR: CORE_T1G's
raid opener, a T1 bomber timing attack, an eco burst, then T2 air (entry below; `knowledge/bots/core_t1g_air_2026-11-26.md`).
- It won 7 games in a row: vs CORE_T1G, vs CORE_T1G_CLOAK, and vs the previous CORE_v5 (now frozen as `candidates/CORE_v5_1125`).
- `deploy.ps1` and `eco_sim.py` default to it; `CORE_v5_HUMAN` is regenerated from it.
- The entries below for CORE_v4 / CORE_T1G are history.

**2026-12-10: `bots/supreme/candidates/SUPREME` -- the first Supreme Isthmus team bot (8 commanders, eco only).** Notes: `knowledge/bots/supreme_2026-12-10.md`.
- **The game:** `bot_testing.py --bot1 bots/supreme/candidates/SUPREME --bot2 INACTIVE_BOT --server single --per-side 8 --end-minutes 10`
  (with `METALBOT_DEATHMODE=neverend`); read it with `python supreme_report.py`.
- **Spawns:** `python supreme_spawns.py` writes the bot's `spawns.json` + `spawns.png` from map rules: front x3 (one Cortex), front_rez, geo_sea,
  beach_sea, back, pond. Team mode reads `spawns.json` (`single_client.team_spawns`: StartPosType 3, `side` per team). Map data:
  `map_spots.py --terrain`.
- **The bot:** `bar_framework/spots/`. User: "Give it all the tools and let it find the best way to spend all the metal as fast as possible".
  - `planner.lua` scores every (free builder, eco option) pair by horizon value per builder-second; no build order. Options: income,
    capacity (nano, T2 lab), assist, lab-assist.
  - The user's opening (`opener.lua`) is the only scripted part.
  - Transports fly cons and nanos (`logistics.lua`).
- **Results:** best 36 of 39 land mexes T2 at 10:00 (games 7-8); none reached 39/39; geos never built. Commander drop / Centurions: next session.

**2026-12-13: `candidates/CORE_v5_WASP` -- Wasp strike squads + flak-truck escort (test bot; notes `knowledge/bots/wasp_flak_2026-12-13.md`).**
- CORE_v5 + machine `wasp_flak` (T2 at 300 m/s from any stance) + stance `t2_wasp_flak` + unit_runtime `WASP_STRIKE` (`bar_framework/wasp_strike.lua`:
  the Supreme gunship strike code hosted for Wasps; flak trucks follow the biggest squad).
- Real game 2 vs CORE_v5: won on phi; Wasps 223 made / 198 lost, strikes planned blind (`pred_dmg 0`) and aborted; flak trucks never reached
  a fight (63 made, 0 lost). T2 labs busy 90-99% but fed 14-44%. Spine `LAB_UTIL_GATE` `GUARD_FEED` (new) and `TRANSITION` now only the first 2.

**2026-12-13: the spine's T2 / T3 transition + the global ledger (CORE_v5; branch `spine-ledger`, uncommitted).** Notes:
`knowledge/bots/spine_transition_2026-12-13.md`, tracking_log #19.
- **Global ledger** (`bar_framework/global_ledger.lua`, macro_runtime `GLOBAL_LEDGER`): banks, float, unit cap, every nano / lab on
  `WG.GlobalLedger`, `[GL]` rows. While metal AND energy float the nano broker pauses no nano (`NANO.SetHoldOff`): paused nano time in a
  double float 9.6% -> 0.1% (NEEDS, eco_sim).
- **T2 transition test:** eco_sim patch `ecosim/patches/force_burst.lua` forcing CORE_v5 into `t1ga_t2air` at 16:25 (`--army-uncapped`; recipe in the notes). Lifted chain
  nanos were set down inside the T2 lanes and blocked their labs for good; now they land on the block's own nano spots and a lane eats a stray.
  `LAB_UTIL_GATE` `FULL_BUSY` / `TRANSITION` (first 2 labs of a type ungated) / `PARALLEL`. T2 air plants by 24:00 3 -> 14, T2 air output 361 -> 616 m/s, income +7%.
- **Lanes:** the radar ring keeps off the lattice; the lane ground test checks both footprints; `GRID.EAT_BLOCKERS = 200` (cheap buildings of
  ours on a wanted lane are eaten).
- **T3:** the gantry and its enabler T2 lab waited on each other (held con not counted; lanes kept free for a gantry nothing could place).
  Forced `t3_late` test (`ecosim/patches/force_stances.lua`, a copy with T3 units allowed): gantries by 24:00 0 -> 6.5, T3 output 0 -> 561 m/s.

**2026-11-30: `candidates/CORE_v5_NEEDS` -- CORE_v5 ordering its units through the needs system (set-up only; work continues in a new session).**
- User: "all this is doing is changing the API that you use to order units from the spine."  CORE_v5's config with `NEEDS` + machine
  `needs_share` instead of the `t1_air` stances; everything else is v5's (opener, heavy push, anchors, fighter screen, sink ...).
- One part at a time: **no bombing** (`NEEDS.PORTFOLIO.BOMB = false`, unit `BOMB_RUN = false`); **no unit restrictions** (no `UNIT_ALLOW`);
  **Pounders from v5's lab `PUSH` want only**, owned by heavy_push (`PORTFOLIO.HEAVY = false`); the guard as v5's `GUARDS` ran it
  (`NEEDS.GUARD = { ECO = false, AIR = false }`).  New opt-in options: portfolio `HEAVY` / `BOMB`, needs `GUARD` as a table.
- eco_sim seed 1 (20 min, no vacuum): 0 Lua errors; mass Incisors -> Brutes (met ~13:30) -> Reapers by 18:00; 30 Pounders; no
  Whirlwinds from the needs (the endgame's `hunt-bomber` still makes a few when nothing is found, as in v5).  Not yet in a real game.
- Open for that session: the opener (user: change it a little), the Dragons (v5's `SINK` and the needs ladder's dragon class can both
  build them late), the bombing back in as its own part.

**2026-12-11: `bots/supreme/candidates/LICHE_RUSH` -- 2 Liches from 8 commanders, solars only, no mexes: the 2nd Liche at 2:54 game time**
(user's guess 3.8 min). Scripted widget: T1 air plant -> air con -> eat the air plant -> T2 air plant, ~35 solars on a diamond lattice in reach
of the commanders (armsolar blocks only |dx| + |dz| < 80 once a frame is down), commanders pulled onto the plant only as the energy bank nears
its cap, then ~16 solars eaten back for metal while the 2nd Liche builds. Model: `LICHE_RUSH/liche_model.py`. **`LICHE_RUSH_MEX`** (`MEXES = 3`, ring beside a mex
trio): 2:47 / 2:48; 1-3 commanders spawned on other trios (remote: mexes + their own solars) tied or lost (2:48 / 2:54 / 3:16). **`LICHE_HUMAN`**: the same as a card of
simple rules a person can follow (fixed groups, triggers on the metal / energy bars): 2:52 twice. **`LICHE_RUSH_6`**
(`--per-side 6`, one Liche, 3 mexes, 25 solars): 2:28 / 2:29. 4 commanders (`--per-side 4`): **`LICHE_RUSH_4`** one Liche with 1 commander
spawned on a second trio, 3:43 (a ring of 4: 3:55; metal binds); **`ABDUCT_RUSH_4`** 2 Abductors (`PRODUCT = "armdfly"`), ring of 4: 2:36-2:42. **Team mode (`single_client.py`):**
the merge runs with the game paused (0 game frames; it was ~13 s of commanders standing still), and `startmetalstorage` / `startenergystorage`
= 500 N + 500 so the leader keeps the side's whole start bank (it kept ~4.5k of 8k before; SUPREME's earlier games ran with both).
Notes: `knowledge/bots/liche_rush_2026-12-11.md`, tracking_log #17.

**2026-12-11 (later): `bots/supreme/candidates/LICHE_HUNT` -- the Liche rush that tries to WIN the 8 v 8, tested vs 8 BARb** (`--bot2 AI:BARb
--per-side 8 --server single`; the harness now runs a native AI side in team mode: N BARb teams, not merged, on the map's starts, the game
ends when all their commanders die). 2 Liches hunt labs (value points as bomb_run's, chained drops, on-the-way drops, STOP + 0.5 s + attack
to line up the reload, never the same non-commander target), Roughneck squads clear bases (AA first, then cons / nanos / labs /
commanders, MOVE / ATTACK only), Highwinds escort and hunt aircraft, Oracles scout, scaling to a 2nd T2 plant. Best: 7 of 8 commanders by
7:33 (game 30), 5 by 7:24 (game 32); single games swing. Liche order drill: `python tests/engine/liche_test.py`. All copies of the shared
widget: edit LICHE_RUSH, then `python bots/supreme/candidates/sync_liche.py`. Notes: `knowledge/bots/liche_rush_2026-12-11.md`.

**2026-12-11 (latest): `bots/supreme/candidates/BANSHEE_DROP` -- the user's own Supreme game as a bot (SUPREME's eco + a new army).**
- **The reference:** the user's replay `2026-12-11_19-36-00-936` (all 8 BARb commanders dead by 8:42), read with `replay_study_log.lua`
  (`replay_logs.py <demo> --out <dir> --log-teams "" --extra replay_study_log.lua`). The user asked for "some kind of model based on the hp".
- **Opening:** `spots/opener_groups.lua` (runtime `OPENER`).
  - The AIR group of 3 builds the air plant and guards it: 16 Banshees, a scout after the 4th.
  - The FRONT pair builds a bot lab: Ticks, rez, a con for 2 nanos, Centurions flown forward, eco cons one slot in 2.
  - POST: mexes + LLTs. The rest are the planner's.
- **The army:** `spots/army/` (runtime `army = {}`; army.lua lists the modules). Its units are reserved and its labs held, so the eco leaves
  them; `S.armyReserveM` keeps metal for its labs.
  - **model.lua:** every weapon that hits air, commanders and their D-gun included. It gives the expected damage / losses of a strike; plans
    are accepted on losses <= 0.5 and value >= 2x cost; bail on measured dps.
  - **gunships:** Banshee and Roughneck squads. **ticks:** exposed targets only.
  - **front:** 2 lanes; Centurions push on a combat_strength win; commanders follow, repair, radar, forward bot labs.
  - **drop:** the Abductor commander drop with D-gun, lift, next base, bail. **air:** fighters and the scout.
- **Games 1-4** (one each, 0 Lua errors):
  - Banshees reached 45 kills for 14 lost (the replay 35 / 18).
  - 4 drops in game 4.
  - Only 0-1 enemy commanders by 10:00 (Roughnecks abort, Centurions die to commanders), and income ~60-80 m/s against the replay's 163 at 6:00.
- **Round 2 (games 5-10; user: "it afks units way too much ... always trying to be fighting from 30 seconds in"; "never build a energy
  converter"):**
  - Ticks on the enemy mex spots from the start; Banshees hunt when no strike passes; Centurions `ALWAYS_FIGHT` (step back only to a
    commander's range edge); planner `NO_KINDS` (no converters).
  - Strikes and hunts are flown only on paths clear of known commanders; fighters first once enemy air is seen.
  - Units now move like the user's: Ticks / Banshees in the enemy half at 0:40 / 0:45 (the replay 0:40 / 0:45; game 4: 2:10 / 2:21).
  - Results swing: Banshees 3-83 kills per game. Their losses happen between strikes, to enemy fighters (game 9 playback).
- **Round 3 (games 11-15):** the Centurions FIGHT toward the enemy start positions (lanes), not the nearest enemy; Pawn chasers hunt
  intruders (capped at 2 + the live Centurions); `[ARMY] ledger` rows (kills / losses by class each minute).
  - Eco killed by 5:00: 1.2-5.1k (the user 7.5k).
  - Our eco lost by 10:00: 8-23k (the user 3.1k), nearly all after 7:00.
  - The front lab is starved of metal.
- **Rounds 4-6 (the first 5 minutes; 6-minute games):**
  - No T2 bot lab (`NO_KINDS lab2`), fewer cons / rez bots, remote commanders on solars + mexes, helpers take a mex first, Banshees in one
    group with energy targets early, idle fixes (rez, Ticks, transports parked at the front lab, walking commanders).
  - Kills by 5:00: 5.8-7.5k (the user ~10.2k); mexes 10 by 1:00 (the user 11).
  - Measure idle / firing per unit-second with `replay_study_log.lua` `ST` rows.
  - Open: Banshees fire 0-5% in the first 3 min (the user 4-29%).
- **Report:** `python army_report.py` (milestones vs the replay, strikes predicted vs taken, bails, drops, losses by killer, the ledger).
- **Notes:** `knowledge/bots/banshee_drop_2026-12-11.md`; tracking_log #18.

**2026-11-30: the simplification pass -- live bots, frozen bots, dead code out.** Notes: `knowledge/sessions/simplify_2026-11-30.md`.
- **Live bots (`candidates/`):** CORE_T1G and its variants (BLITZ, HUMAN, CLOAK, NEEDS), CORE_v5 (= CORE_T1G_AIR) and CORE_v5_HUMAN. The
  framework only has to serve these; 50 older bots went to `archive/candidates/` (user: "I don't care too much about old bots").
- **Frozen bots (`frozen/<NAME>/`, `python freeze_bot.py <bot> [--name N]`):** the controllers plus their OWN copy of bar_framework, stances,
  machines, tools and blueprints (paths rewritten to `LuaUI/Widgets/frozen/<NAME>/...`), so framework changes never touch them. Run them
  like any bot (`--bot2 frozen/CORE_v5_1125`, `eco_sim.py run --bot frozen/...`, `deploy.ps1 -Bot frozen\...`). Frozen: CORE_NEEDS (kept as
  a reference), CORE_1121, CORE_v5_1125. To change a frozen bot, freeze a new one. `.ignore` keeps `frozen/` out of searches.
- **Removed from the framework** (no live bot used them; ~9.2k lines, 63.3k -> 55.4k): the proxy base, LRPC fire and its sink-lift convoys,
  the maneuver / perimeter army (with the raid squad / sections and RAID_CARRY, which only acted inside it), cover_defence, the second spine, the
  old cell spine (`spine_geom.lua` keeps its 3 geometry helpers), slow_front, line_fight, raid_group, scout_plan, recon_plan, scout_rings,
  eco_planner, resource_utils. Each batch: identical eco_sim order streams for the live bots (5 games) and the test suites.
- **`order_check.py` is gone** (user: "a waste of time"); the eco_sim order dump it wrapped is still there (`ECOSIM_ORDER_DUMP=<file>`).

**2026-11-30: the heavy push (CORE_v5).** heavy_push.lua options, all on in CORE_v5 (`HEAVY_PUSH`):
- **One group** that new Pounders widen (`ONE_GROUP`), launched with its support ready (`LAUNCH`: 3 Pounders + 6 rez bots + Lashers, or 75 s).
- **Orders:** MOVE through empty ground, FIGHT near threat or the target (`MOVE_CLEAR`).
- **Targets:** the nearest group of enemy buildings, biased to labs and the commander (`TARGET = "cluster"`, `CMD_BIAS`).
- **Support:** Lashers 1 per 3 (`AA`); rez bots as focused jobs, 72 clear of the Pounders, escort 1 per 2 Pounders (`REZ`).
- **Supply:** forward bot labs from the spine (`LABS_PER` -> `slot_spine.SetLabMin`); no Thug share (`UNIT_SWAP = { corthud = false }`).
- **Elsewhere:** raids avoid the push (click_army `PUSH_AVOID`); anchors in CORE_v5 (macro `GUARDS`).
- **Measure:** `[PUSH] health` rows (tracking_log #16).
- **Harness:** real games default to close spawns (both at the front of their boxes).
- **Notes:** `knowledge/bots/heavy_push_2026-11-30.md`.

**2026-10-31: `candidates/CORE_v4` is the main bot and beats CORE_ROWS_ECO** (2 of 2 at default spawns, 4 of 4 at close spawns; commits 7ddbf57, 7f31a42). It is CORE_ROWS_ECO's ARMY (machine `rows_eco_legacy`, `legacy/` stances, ROWS's unit settings; no support elements, no spam lab) on CORE_v4's economy (nano-column block), plus: **cover defence** (`bar_framework/cover_defence.lua`, raid_response `COVER`: every enemy ground group on our side, radar dots included, gets defenders worth 1.2x it on a line in front of the eco it can reach, pushed out / cutting it off / chasing it; **MOVE orders only** -- FIGHT and ATTACK let raiders walk past; no raid launches while a threat is uncovered), the **radar ring** (`line_transition/radar_ring.lua`, `RADAR_RING`: 2 bot cons at ~5:50 build 6 radar towers round the base) and the **scout wing** (`scout_wing.lua`; ground posts past radar cover). Measure eco loss as FINISHED buildings lost (state_dump snapshot diffs; the tracker's `lost_*eco*` was fixed 2026-10-31); `[IDLE]` is not "standing still". Notes: `knowledge/bots/cover_defence_2026-10-31.md`, `knowledge/bots/scout_wing_2026-10-30.md`.

**2026-10-31 (air, same day): CORE_v4 answers enemy air.** `click_army` `AIR_PRESSURE` (`mb.raidAir`, signal `raid_air`) = enemy air-to-ground units (`EI.AirGroundNear`) near a raid group; while it is on, the `aa` support element (unit_controller `SUPPORT`, `when_air`) builds 12 Lashers / 6 flak trucks per raid group, the next raid group waits for half of them (`launchGate`, 150 s at most), `AIR_PRESSURE_FIGHTERS` and `NC_T2_LAB_AIR_EXTRA` add fighters and T2 air labs. The labs are forced to build what a held group waits on (`support-rush`, `mb.supportHold`; the stall fixes are not yet seen in a real game). Fighters wait forward (`FIGHTER_IDLE_FRAC` 0.5, `FIGHTER_POST_BACK` 1500, `FIGHTER_RESPOND`). A nano-col lab block now holds TWO T2 air labs (`NC_T2_LABS_MAX` counts labs, `NC_T2_LAB_FLOAT_S`). Notes: `knowledge/bots/air_support_2026-10-31.md`.

**2026-11-01/02: CORE_v4 support groups, lab-order API, air lift.**
- **Machine.** `machines/v4_rows_raid.lua` is raid stances only, plus eco bursts (share 0.25 for 90 s while `home_quiet_s` >= 45: no raid on our side worth 20% x income x 20 s that our defence has not matched).
- **Support elements.**
  - `stop`: 2 Tzars per raid group from 300 m/s. Density SET_TARGET (low hp bias, sticky, focus fire). Pool Tzars go to the groups with the most enemies near them.
  - `arty`: the Quaker version, kept.
  - `t1stop`: up to 3 home groups of 12 Pounders on base sectors, from raid pressure, paid for from 5% of income.
- **Control.** click_army `ESCORT` / `RESERVE` / `AA_PACE`: the slow units set the pace; fast units chase a goal that leads them (army_broker `spec.eps`, since the engine's ctrl-move speed cap is not open to widgets). A group makes one advance / step-back decision for the screen, the support and the AA.
- **Lab orders.** `bar_framework/lab_orders.lua` (`WG.LabOrders`, lab_rules `SUPPORT_ORDERS`): request tiers high 147 / normal 60; `Wanted()` → `slot_spine.SetRequired` plans the T2 plant early.
- **Air lift.** `bar_framework/air_lift.lua`: light + heavy transports; the whole route is checked against remembered fighters; transports in flight re-route.
- **Results.** Beats CORE_ROWS_ECO (4 of 4 on phi); DEFENCE_BOT is 0 won, 1 drawn, the rest lost.
- **Notes.** `knowledge/bots/arty_support_2026-11-01.md`; the user's notes for next steps (value windows, the DEFENCE_BOT plan, conditions from game state): `knowledge/plans/support_and_windows_2026-11-02.md`.

**2026-11-08: area defence (CORE_v4).** unit_runtime `AREA_DEFENCE` (`bar_framework/area_defence.lua` + `bar_framework/defence/`) is one owner for defending declared areas. Main area = labs, eco and nanos within 4k of the spawn; `AD.Declare` adds proxy bases later.
- **Threats** come from cover_defence's model. A **checklist** tracks ground raids, heavy ground, air-to-ground, nukes and long range.
- **Squads:**
  - **Wall:** small walls of 3 Pounders spread over the front and flanks, in front of the eco, at most 2 per threat, no Tzars, MOVE only.
  - **Borrowed army:** handed back after.
  - **Air** (all Shurikens and Wasps): a last resort, only for raids within 1.5k of the eco, closest to the base first.
  - **Construction:** a stub that logs what it would build.
- **Replaces** `RAID_RESPONSE.COVER` and army_groups' home records in CORE_v4. raid_response `GROUND_EXTERNAL` answers air raids only.
- **Pounders** come from the stance: `legacy/raid_start_wall` / `raid_brutes_wall`, 1 per 12 Incisors / 10 Brutes. Over the walls' want they are reclaimed by nanos (`WG.DefenceReclaim` → `home_defence`).
- **Signals** `def_margin` / `def_need_units` / `def_covered` / `def_cover_s` measure built cover, with no new production counted. `machines/v4_defence.lua` uses them for **defended eco bursts** (share 0 for 20 s while the units we have cover the raid).
- **Proxy base** (proof of concept, macro_runtime `PROXY`, `bar_framework/proxy_base.lua`): when the raids trade badly, an air con builds a vehicle plant 4k from the enemy's build power near a map edge; the sink's lift flies 4 nanos in; area_defence declares it an area. CORE_v4 forces it at 8:00 for the test (`FORCE_FRAME`).
- `v4_rows_raid` and the old stances are unchanged for `CORE_v4_022f31f`. Notes: `knowledge/bots/area_defence_2026-11-08.md`.

**2026-11-08 (later): proxy base, second version (CORE_v4).** `proxy_base.lua` states: **beachhead** (unit_runtime `PROXY_ARMY`: click_army `M.Retask` takes 2 raid groups to clear and hold the spot, new units reinforce them to 6k) -> **con** (the air con waits at the convoy rally point; sink_lift `CONVOY` flies 8 nanos in one wave, air_wing `ESCORT`) -> **hold** (`proxy/crew.lua`: the air con + 4 T1 cons build nanos, Twin Guards, Thistles, a T2 lab, then T2 cons build Scorpions / Persecutors and a Basilisk block with 15 nanos; lab_rules `proxy-lab` makes Pounders / Tzars, never the stance's units; the proxy has first call on metal). `lrpc_fire.lua` + `kill_confirm.lua` (unit_runtime `LRPC`): Basilisks shoot shields > build power > fusions > labs; kills out of sight are confirmed by the wreck (features are always visible) or the radar dot vanishing without `UnitLeftRadar` -- there is no direct engine call. **BAR's `unit_auto_repair_idle_builders` gives idle builders orders in real games** (not in eco_sim): never detect an idle con by an empty queue. Game 2 vs CORE_v4_022f31f: win on phi, the proxy held 11:08-20:11. Round 3 (same day): Castro -> lab -> radar, Shroud / T2 radar; the convoy flies round the map's edge (`edge_route.lua`) and carries a **ground con from the spine** that builds the lab (`GROUND_CON`; the air con is only the fallback); main walls never make Tzars; proxy builders at HIGH priority; a bot lab of home-leashed rez bots (rez_broker `home` job); more raid groups whenever the proxy is short; one Basilisk at a time, the other T2 cons build a static grid toward the enemy. Game 4 (30 min): won by commander kill at 27:50, the proxy stood 11:53 to the end, 6 Basilisks, no kill confirmed by wreck yet (targets marked "probably dead"). Notes: `knowledge/bots/proxy_base_2026-11-08.md`.

**2026-11-09: proxy ramp, synced landing, cap mode (CORE_v4).**
- **Proxy crew roles:**
  - static build groups (3 T2 + 8 T1 cons on one item at a time; Scorpions -> Persecutor / Bulwark, AA, radar cover, grid nanos);
  - Basilisks round the T3 blocks' nanos;
  - Calamity blocks (2 nano squares + 2 Calamity squares) after 15 Basilisks and 20:00;
  - up to 3 T3 labs (`blueprints/general/t3_lab.lua`) making Behemoths that move on the enemy;
  - a T1 air lab whose scouts fly to where the guns fire.
- **Ground cons only.** Half the proxy nanos are HIGH priority.
- **Landing:** groups wait at a stage on the edge, GO when the convoy is at its rally point, then everything lands at once.
- **`cap_mode.lua`:** at 90% of the cap, T1 eco is reclaimed, fighters / Wasps / Shurikens / T1 army are self-destructed, labs build only Dragons / scouts / Demons / Behemoths / cons, and everything attacks.
- **Spine:** T3 labs are placed by T2 air cons (no T2 bot lab).
- **Games:** all won; game 11's enemy commander was killed by a proxy Behemoth.
- **Notes:** `knowledge/bots/proxy_base_2026-11-08.md` (round 4).

**2026-11-09 (later): the proxy base made stable; `candidates/CORE_v4_proxy` = CORE_v4 frozen here** (the 3 controller files, like `CORE_v4_022f31f`: the config is pinned, the shared `bar_framework` is not).
- **Labs:**
  - **Proxy labs** come from the user's blueprint `blueprints/general/proxy_labs.lua`: a column of T2 vehicle, air and bot labs with 14 nanos round it, turned to the T1 lab's facing and snapped to the 16-elmo grid.
  - **Keeping the spots clear:** every placement path skips the blueprint's spots. A yard sweep moves our units off them, and the proxy line, flak trucks and lifted nanos stay out (`WG.ProxyBase.keepOut`).
  - **Fallback:** a lab spot that can't be built on falls back to a row beside the T1 lab.
- **Static:**
  - **Slots:** the static is a grid of slots filled one row at a time.
  - **Hot spots:** static lost twice in one place means pull back and build a Persecutor there; no Scorpions while a spot is hot.
  - **Mix:** 5 Scorpions, then Persecutor / Bulwark. AA is 1 per 3 ground defences, rising to 1 per ground defence while air kills the crew.
  - **Perimeter group:** a ring round everything the proxy has or plans (T3 blocks and Calamity blocks planned ahead within 2400).
- **T3 labs:** their exit lanes are 3000 long.
- **Landing:** 3 ground cons ride in the convoy; the labs make them if the spine has none.
- **Air at the proxy:**
  - **Fighter guard:** all the escort's fighters stay at the proxy on fixed posts round a 700 ring (at least 20). The guard asks the labs for replacements.
  - **Flak:** the proxy T2 lab makes flak trucks while air is killing its cons.
- **Games:** vs CORE_v4_022f31f, 5 spawn layouts (standard, close, swapped corners, left / right, top / bottom), all won; the proxy always went on a map edge about 4k from the enemy's build power. **Vs DEFENCE_BOT: 4 of 4 won** (games 18-21; before this it was never beaten).
- **Notes:** `knowledge/bots/proxy_base_2026-11-08.md` (rounds 5-8).

**2026-11-09 (later): safe routes, screen dives, Demon-only T3 (CORE_v4; all opt-in, the frozen opponent `candidates/CORE_v4_proxy` keeps `v4_defence`).** `bar_framework/safe_route.lua` (unit_runtime `SAFE_ROUTE`): A* over a threat grid (remembered enemies, fading mobile sightings, radar dots, our deaths) relative to the mover's strength; click_army marches and the broker's far MOVE / FIGHT orders (`ARMY.SetRouter`) head for the next corner. click_army `ESCORT_DIVE`: a light front splits half the screen off as a MOVE-only raid group and lets the Tzars MOVE through (`arty.lua PUSH`); `SCREEN_SKIP` keeps Demons out of screens. Machine `v4_demons` -> stance `legacy/t3_demons` (Demons only, AA when air is near, no Tzars; `plan.line` marches them abreast) with behaviour `demon_press` (ground range -- the Demon's `maxWeaponRange` 700 is its AA weapon, which made range_kite hesitant -- predicted enemy spot, every 4 frames via behaviour host `cfg.period`). Game vs CORE_v4_proxy: won on phi (1.34M vs 0.81M), Demons 318 killed : 89 lost; the dive never fired (no escort formed). Notes: `knowledge/bots/routes_demons_2026-11-09.md`.

**2026-11-19/20: unit-control loop (CORE_v4, uncommitted).** `bar_framework/death_ledger.lua` (always on, logging only): `[DTH]` value lost / killed per army_broker role each minute, `[DTHL]` per army loss (role, unit, value, x, z, killer); bot_testing keeps `[DTH]` in `bot_echo`. Kept on in CORE_v4 (opt-in elsewhere): `CLICK_ARMY.HURT_STAY_DEEP` + `RETREAT_DEEP` (hurt units deep on the enemy side fight on), `AREA_DEFENCE.THREATS.FORT_R` (a threat next to enemy armed static is held off out of its reach -- the borrowed army had lost 30-60k charging the enemy proxy), `CLICK_ARMY.SLOW_MEMORY` (slow enemy units stay in the threat picture 60 s, also round targets), `FOCUS_FIRE`, `STATIC_W` 2, `SCOUT_WING.FLEE_R` / `AA_MEMORY`. Tried and off: `ARMY.GROUP_NEAR_R`, `EVADE_ALLY`, `RETREAT_AWAY`. Vs `candidates/CORE_v4_base` (CORE_v4's controllers at the start): 25W 14L 9D in 48 games. **A 4-game set is ~2x noisy** (a renamed copy of the baseline scored 0.63 vs DEFENCE_BOT where the baseline had scored 1.17): judge on the ledger's role trade and 8+ pooled games. Notes: `knowledge/bots/unit_control_2026-11-19.md`.

**2026-11-20: combat arena + combat strength (report only; uncommitted).**
- **The arena.** `combat_arena.py` + `combat_arena/referee.lua` run thousands of fights in one single-client game:
  - 5000-elmo cells with 2000-elmo gaps;
  - units given with `/give`, removed with select + `/remove` (no wreck);
  - wrecks reclaimed by spawned air cons until each cell is clean;
  - neverend, commanders removed at frame 10, power plants in the gap;
  - L1 = plain FIGHT, L2 = range_kite / demon_press + focus fire;
  - duels, mixed, eco-defence and static scenarios.
- **The model.** `combat_fit.py` fits a Lanchester model (effective dps x hp, hit / aoe / range terms). `bar_framework/combat_strength.lua` is the same model in Lua.
- **Where it is logged.** `[DTHS]` rows, the tracker's `cs_g` / `cs_a`, bot_score `army_strength` (not in phi).
- **First run** (4,547 fights): stats beat flat metal value at picking winners everywhere (e.g. mixed 0.74 vs 0.58). The fitted extra terms do not yet beat a raw sqrt(dps x hp).
- **Behaviour effect:** L2 helps ranged units (Sokolov, Banisher, Mortar, Lasher) and hurts Thud / Wolverine / Leveler / Can.
- **Notes + next steps:** `knowledge/bots/combat_strength_2026-11-20.md`.

**2026-11-21: review of 5 games vs people (3 won, 2 lost) -> ranked change list, nothing implemented yet.** `knowledge/sessions/human_games_2026-11-21.md`. Tier 1: proxy off, one big army instead of a stream, a 15% eco floor in the share machine, the line growing in 3 directions, raids that trade badly switching plan, and a reactive goal layer. The goal layer needs the systems to share more state first: the eco side, unit ownership and per-group state are private today, and the state machine can only set stance and share. **Judge eco vs people on metal SPENT (`metalUsed`), not produced.** `knowledge/game_mechanics.md` updated (commander cloak costs, radar 2100, wind chain explosions, spy / rolling-bomb stats).

**2026-11-22: tools + a goal-system stub (the goal system will largely replace the stances; uncommitted).**
- **Tools.** A tool (`tools/<name>.lua`, format in `tools/README.md`) is units + behaviours + notes:
  - targets: commander / labs / eco / reclaim / army / home;
  - a budget min / max;
  - unit shares of the tool's spend;
  - pros / cons;
  - good_vs / bad_vs links (`tool:` / `unit:` / `tag:`, each with a note).
- **Tags** (`tools/tags.lua`) are enemy situations (no_aa, fighters, ...), each with a test `when(F, me)` that scales with our income
  and an arena set-up. Cortex only for now. 6 seed tools, made from the stances, are first guesses.
- **Editing:** `tool_editor.html` (the stance editor's unit picker); `python tool_index.py` refreshes its data and checks the tools.
- **Arena:** `python combat_arena.py run --set tools` (every tool vs every tool) and `--set counters` (each tool vs its own good / bad
  vs links). Level 3 runs each tool's behaviours. Results go to `knowledge/combat/tool_results.jsonl`, and
  `python tool_index.py --report` prints the matrix, the claim verdicts and which behaviours acted.
- **Goal stub:** `bar_framework/goal_system.lua` (unit_runtime `GOALS`, on in CORE_v4) LOGS ONLY. It ranks enemy ROIs (commander,
  labs, eco, reclaim fields >= 10 s of income) by value over defence, scores the tools against them, and writes `[GOAL]` rows and
  `WG.MetalBot.goal`.
- **Notes + next steps:** `knowledge/bots/goal_system_2026-11-22.md`.

**2026-11-23: KIDNAP_BOT, spy bots, crush, unit value (CORE_v4 gets crush + kidnap, no spies).**
- **`candidates/KIDNAP_BOT`** = CORE_v4 + `bar_framework/kidnap.lua` (transport pool that lifts stunned enemies to a jail 600 out; rez bots reclaim
  them in the transport; Shuriken strikes built but OFF) + `bar_framework/spy_bomb.lua` (cloaked corspy EMP bombs: radius 180 / stun 20 s from an
  engine test, `tests/engine/spy_radius_test.py`; dive in when our army is near, blow walking in, army PUSH). 8 games vs CORE_v4, all lost on phi:
  the spies win their fights but cost too much (a spy = 2.5 Pounders); user: "probably just not worth it".
- **CORE_v4 keeps:** `SPY_BOMB = { SPIES = false }` = **CRUSH** only (every stunned enemy with our army near gets 2-6 units MOVEd in round it:
  flanking, full laser damage, no escape) and `KIDNAP = { STRIKES = false, TRANS_N = 4 }` (picks up stunned enemies near home), both from 300 m/s.
- **Eco lesson:** kidnap asking for 8 transports from minute 1 took the air lab from the nano block's air cons (income 357 vs 456 at 10:00 in
  eco_sim); now gated at 300 m/s. Lane air labs (`LANE_AIR_LAB`) are off.
- **Unit value (`bar_framework/unit_value.lua`, user's model):** a unit's worth = what it takes to make one per second (mexes for its metal,
  winds for its energy, nanos for its build time), with the mex / wind / nano prices solved together (eigenvector; the base rebuilds itself in
  LAMBDA ~75 s): 1 metal = 13.6 energy = 20.7 build time. Pounder 560, spy 1389, nano 721 (old metal + E/70: 257, 279, 276). Used by spy_bomb,
  kidnap and the death ledger's `[DTH]` (not comparable with older `[DTH]` numbers); other decisions still use E/70.

**2026-11-23: the FORWARD SPINE + defence interrupts (CORE_v4, uncommitted).**
- **The spine** (`slot_spine` GRID, `bar_framework/spine_grid.lua`): small blocks (a T1 lab + 4 nanos, `blueprints/general/ForwardBlock.lua`) on a 336 lattice. It grows toward the fight / the enemy's build power, fast while metal floats, with idle line cons helping. T2 labs swap into the 144 lanes (their T1 neighbours are reclaimed and filled with nanos), gantries into the crossings. A BFS keeps every ground lab's door open: the engine test `python combat_arena/path_out.py` passes. `PARK_FRONT` parks the nanos furthest from where units are needed.
- **Interrupts:** `bar_framework/defence_interrupts.lua` (macro `DEFENCE_INTERRUPTS`): standby cons drop Twin Guards / Viper pop-ups / AA at the spine and the nano columns only when the units cannot hold a raid (area_defence publishes `mb.defence.list`). At most 2 per builder, and cleared once the threat is gone.
- **Areas:** the spine and the nano columns are area_defence areas (`SPINE_AREA` / `NC_AREA`). `FAR_AIR` swaps 2 spine labs to air labs for a raid on the nano columns that the ground cannot reach in time.
- **Sink:** beside the nano columns, off the lattice.
- **Army spend vs the baseline:** `python army_baseline.py ecosim/runs/<tag>` compares with the slimegirl3 baseline (user 2026-11-23: the bot must spend that much on army all game). It is short at 6-8 and 14-16 min (the T3 stance switch).
- **Facing:** `blueprint_editor.html`'s facings are fixed (0 = south).
- **Notes:** `knowledge/bots/forward_spine_2026-11-23.md`.

**2026-11-23/25: CORE_T1G, the T1-only goal bot (the T1 phase is done; user 2026-11-25: "did the challenge and made the bot much better").**
- **The challenge:** beat `candidates/CORE_1121` (the CORE that played the 2026-11-21 human games) with T1 units only. Won every game since the
  fast start; also won vs DRAGON_ECO (commander 9:56), CORE_ROWS_ECO (commander 12:28), LINE_CLICK_v16, RAID_BOT and the Blitz mirror.
- **The bot.**
  - `candidates/CORE_T1G` is CORE_v4's eco with a T1 army run by the goal system (`goal_system.lua` ACT, `machines/t1_goals.lua`, stances
    `t1g_*`).
  - Derivatives come from `python candidates/derive_t1g.py [--stances]` (edit CORE_T1G, not them):
    - `CORE_T1G_BLITZ`: Blitz (needs `METALBOT_TWEAKDEFS=tweakdefs/corvp_blitz.lua`);
    - `CORE_T1G_HUMAN`: `human_takeover.lua`, a person takes over any army unit by ordering it.
- **What made it win: TEMPO** (from the user's own game).
  - A fast start: the first group goes at 300 value, about 5:00.
  - No staging: `JOIN_SAFE` safe joins, and push-through when blocked.
  - Several squads at once: `MIN_GROUPS` 2, `MAX_GROUP_AV` 1500.
  - A scout ahead of each group (`GROUP_SCOUT`).
  - MOVE only: `NO_FIGHT` / `NO_ATTACK` / `SET_TARGET`.
  - Targets by defence in time (`TIME_DEF`) on the flanks (`FLANK_DIVE`, `NEAR_SCALE`).
  - A spine that keeps up (`GRID.SHORT_GROW`).
  - A Pounder push (`heavy_push.lua`, lab_rules `PUSH` front labs first, wall `HANDOFF`; KPF 47).
- **Air.**
  - Bombers: one-shot commander waves only (`BOMB_CMD_READY`, 33) and opportunistic drops (`OPPORTUNE`, not yet seen).
  - Shurikens: split over threats with keepers (`AIR_SPLIT`, `KEEP_R`).
- **Tools.**
  - `order_log.lua` + `order_report.py` (`replay_logs.py --extra order_log.lua`): order-level replay analysis, human vs bot.
  - `bot_testing.py` `METALBOT_TWEAKDEFS`.
  - `ecosim/spring_api.lua` now defines `Spring.*_UNITS`. CORE_v4's sim runs had 162 Lua errors from this; the `order_check` baseline for
    CORE_v4 is stale (needs `save`).
- **Open:** KPF 47 (heavy group control), KPF 48 (rez bots nearest-first + repair).
- **Notes:** `knowledge/sessions/t1_goals_2026-11-23.md`.

**2026-11-25: unit-controller speed refactor + log channels (CORE_v5).**
- **Measure:** `python speed_bench.py run <demo> --out runs_speed/<tag> [--digest] [--fn]` plays a fixed real-game replay in BAR (Lua 5.1)
  with the repo's code and the profiler on; `speed_bench.py report <dirs...>` gives unit-controller s per game-minute, MB allocated,
  frames over 16/33/50 ms, and `[ODIG]` order digests.
  - The digests have two reproducible branches from minute 14: a run that matches either one decided identically.
  - The benchmark demo is named in the script's docstring.
- **Profiler:** `[UPROF]` lists every tag with call counts; `ad/...` and `ca/...` are sub-tags. `METALBOT_LUAPROF=1` turns it on in eco_sim
  and in `bot_testing.py` games.
- **Stage 1** (identical orders: order_check plus the digests): min 13-18 55.9 → 32.3 s, minute 15 at 3.5 ms per frame.
  - enemy_intel: armed / factory / eco record subsets per version.
  - Grid clustering in bomb_run and click_army.
  - FlankTarget / BPTargets cached per EI version.
  - spy_bomb skips the spy pass when there are no spies.
  - area_defence's EdgeAt cache.
- **Stage 3:** unit_runtime `FAST_REPLAN = false` (on in CORE_v5) re-plans at 2 Hz in fights, not 4. One game vs CORE_T1G: won on phi.
- **Logs:** `bar_framework/log.lua` channels.
  - Off by default: TML, DEF, NC, AW, LIFT, SINK, LO, PUSH, AV, SPY, BEH, RKITE.
  - Turn them on with `bot_testing.py --log TML,DEF` or `METALBOT_LOG` (`threat_map_viz` needs TML).
  - `[CK]` folds its repeating rows. A real team log: 8.6 → 2.0 MB. `log_volume.py <log>` shows the volume per tag.
- **Notes:** `knowledge/tracking_log.md` #7, KPF 20; the plan (world model, scheduler) is in the user's plans folder (`the-unit-controller-is-jiggly-rossum.md`).

**2026-11-25: human takeover for any bot.** `python candidates/derive_human.py <bot folder> [--name N]` makes `<bot>_HUMAN` (three controllers wrapped with `bar_framework/human_takeover.lua`; refuses monolithic controllers such as DEFENCE_BOT's). In game: ordering a unit takes it, `/mine` `/mineall` take, `/bot` `/botall` give back, `/htauto on|off`, `/htstatus`; `human_panel.lua` (deployed) has the buttons and rings your units. A hand-over makes army_broker forget the unit's duty so a unit handed back is ordered afresh. Formation-drag orders (Lua) bypass auto-take: take first. `/mine` and TAKE SELECTED take any mobile unit (cons, rez bots too; con_broker lets go of a taken con), `/minecons` takes every con and rez bot; auto-take and `/mineall` stay army-only. **Always mine:** `/always` (selected types), `/always tiger`, `/always off tiger`, `/always clear`, `/always list`; or `derive_human.py --always tiger,corkarg` -- a flagged type is yours from the moment it is built. Not yet tried in a real game.

**2026-11-26/27: CORE_NEEDS -- production by NEED instead of stances (uncommitted).**
- **The bot.** `candidates/CORE_NEEDS` is CORE_v5's config with:
  - `NEEDS = { PLAN = ... }`;
  - machine `needs_share` (t1_air's share half only);
  - every lab in `LAB_CANDIDATES` and no `UNIT_ALLOW` (user: "remove any restrictions").
- **Needs.** `bar_framework/needs.lua` is strategy's pick source (`strategy:SetSource`); one doctrine stance carries the behaviours and
  plan fields. Units are added in `needs/categories.lua`.
  - **Mass** (`needs/mass.lua`): 500 raiders, COUNT first; quality is added one level at a time as the 120 s budget allows (Incisor ->
    Brute -> Tiger -> Demon). A missing lab's cost is paid once.
  - **Air:** fighters, then the goal's bomb wave.
  - **Guard** (`needs/guard.lua`): a threatened spine block gets anchors (Pounder / Sumo) from its labs at lab_orders' "urgent" tier.
    `defence/anchor.lua` (unit_runtime `ANCHORS`) holds them on MOVE posts.
  - **Eco:** build near if in time, else Shurikens.
  - **Overdraw** (`needs/urgent.lua`, user: high builder priority on the builders doing the job).
- **Spine** (slot_spine):
  - `GRID.REAL_OBSTACLES` / `SLOT_GROUND_TEST`: the door check sees the real buildings, after the spine grew into the starter line.
  - `KEEP_UNTIL_BUILT`: make before break.
  - `CON_PLAN` (`con_plan.lua`): the right con to any lab, from any of our labs, flown if far; `[CP]` rows.
- **defence_interrupts `AA_NAMES`:** an Eradicator when air flies at a spine grid.
- **Round 3 (2026-11-27):**
  - `LAB_UTIL_GATE`: nanos round the T2 / T3 labs before new labs (45% utilization).
  - Anchors MOVE at the threat and go to heavy_push the moment it is gone (no post).
  - Offshoots with `AIR_DROP` 4 nanos flown in.
  - Tracker `stuck_top`; stuck units fell 30-40 -> 5-7.
  - Game 3 vs CORE_T1G lost on eco (2.6k vs 4.6k).
- **Round 4 (2026-11-27): the flow of army spending** (`needs/portfolio.lua`).
  - Mass first (to Brutes); then the extra over the bombing run (escort, then >= 60 Whirlwinds by income), the heavy push (100 at the top
    tier, Pounder / Sumo / Shiva) and Dragons. The spine now does the sink's job (`SINK` off).
  - A ladder moves the caps; tags and results bias the split.
  - Game 5 vs CORE_T1G: won on phi (499k vs 242k); the heavy push killed 526k for 228k. Fixes after it: own-wave attribution, the pause
    hold, smoothed sizing, the float opens the lab gate.
- **Results.**
  - Game vs CORE_T1G: won on phi.
  - Game vs CORE_v5: lost to its bomber waves. User: test against pre-11-26 bots until the bombing response is worked on.
  - Options off: `order_check` identical for all 7 bots.
- **Notes:** `knowledge/bots/needs_2026-11-26.md`; tracking_log #9.

**2026-11-29: CORE_NEEDS macro clean-up, split into packages on branches** (base `needs-cleanup`; plan and briefs in
`knowledge/plans/needs_cleanup_2026-11-29.md`). P0 (done): the BUILD-TIME stat -- creation -> finished per category, over 20 s = slow
(user: "nothing should take more than 20 seconds to go up"): eco_sim `slow` per run, `compare` `slow_*` / `bt_*`, `report --slowest`;
tracker `[TRK] build`; find_weakness `slow_builds` (tracking_log #12). Baselines: `ecosim/runs/p0_base_10` / `p0_base_20`.
Package B (branch `needs-nanocols`): CORE_NEEDS LT_CFG `NC_CHAIN` (block nanos chained and helped from the first second at `PRIO.CHAIN`, a
park gate on new rows), `NC_GROUND` (ground cons first, step-back order, far ones flown), `LINE_DONE = "pool"` (lane-done line cons -> free
ground cons for the spine and the block), `NC_KEEP_OFF_SPINE`, `NC_MEASURE` + `nc_measure.py`. Block slow builds at 20 min 382 -> 185; spend
-3% at 10:00, +7% at 14:00 (`knowledge/bots/nanocols_chain_ground_2026-11-29.md`, tracking_log #13).

**2026-11-29: package C (branch `needs-labs`): no scout or rez labs in CORE_NEEDS.** Scouts and rez bots come from any lab through lab orders:
`SCOUT_WING.ORDERS` (`wing:air` / `wing:gnd`, claimed by `LO.Origin`) and lab_rules `REZ_ORDERS` (`rez:floor`). The radar ring takes its cons from any
lab (`RADAR_RING_ANY_LAB`). A request plans a lab only after `LO.FirstLabsReady()`, i.e. `WG.Spine.FirstLabsDone()` from package A. eco_sim: lab metal by
8:00 4.3k -> 2.9k, income at 20:00 2.7k -> 3.0k. Notes: `knowledge/bots/needs_labs_2026-11-29.md`.

**2026-11-29: package A, the spine starts on time (CORE_NEEDS, branch `needs-spine`).** slot_spine `GRID.CHAIN` (block nanos nearest-first to the standing nanos, the block in reach opens, 2 flown in if none reach) + `GRID.FIRST_LABS` (the first 2 spine labs are vehicle labs, counted from the spine's own labs, nothing else first) + `EARLY_BLOCKS 1`; line_transition `VP2 = false` + `SPINE_AT_VP`; lab_rules `SPINE_CON_PRIO`. eco_sim: block 1 6:08 -> 4:53, spine labs 8:02 / 8:30 -> 5:51 / 6:36, spine builds over 20 s 45% -> 14%; spend -2% at 10:00, -7% at 15:00 (12 seeds: the army gets lab capacity sooner). Measure: `spine_start_report.py`. Notes: `knowledge/bots/spine_start_2026-11-29.md`, tracking_log #13.

**2026-11-29: package D (opener), nothing adopted.** Cons back to back stay. The army baseline's 4-6 min SHORT (18 vs 40 m/s) is
the first vehicle lab finishing at 4:54 with ~500 BP behind it. Every con gap / hold that clears it costs 13-24% of the metal spent by 10:00. The
vehicle-lab opener (`line_com_vp` + `EARLY_SCOUTS`) lost the 8:00 window. New opt-in macro_runtime options: `CON_HOLD_VP`, `CON_GAP_SPAN`,
`EARLY_SCOUTS`. Notes: `knowledge/sessions/opener_pacing_2026-11-29.md`.

**2026-11-27: opener study -> CORE_NEEDS cons on repeat + tandem mex / wind (uncommitted).** From G4's replay (slimegirl3) and a standalone sim
of "1 wind, lab, cons on repeat"; checked in eco_sim on the real bot. CORE_NEEDS now queues starter-lab cons back to back (`CON_GAP` 0, no gates)
and the line picks mex / wind by supply over pull (`LINE_WIND_RULE = "tandem"`, line_crew `WIND_RULE`): metal spent 6:00 +10%, 10:00 +35%,
income at 20:00 2.75k vs 1.9k (6 seeds). The 1-wind-lab starter (`line_com_w1`), lab first and commander assist (`CMDR_ASSIST_LAB`) all LOST
in eco_sim (energy binds the first 1:30); kept as opt-in options. Fixed: the air lab was queued on an unclaimed site (tracking_log #11);
eco_sim prints `herr` (errors the bot's handlers caught). Notes: `knowledge/sessions/opener_2026-11-27.md`.

**2026-11-26: CORE_T1G_AIR, promoted to CORE_v5 -- raid opener, T1 bomber timing attack, eco burst, T2 air (won games 10-16).**
- **The bot:** now `candidates/CORE_v5` (built as `candidates/CORE_T1G_AIR`), machine `t1_air` v3, stances `t1ga_*`. Every step fires on game state:
  - Incisors -> Brutes;
  - a ramp moves the eco's share into Whirlwinds -- fighters first, until the air is open;
  - the first big wave ends -> eco burst: the T1 air plants are eaten;
  - caught up -> T2 air: Hailstorms / Wasps / Nighthawks from reserved nano-col lab spots.
- **Bombing:** the bank lands behind the base for at most 75 s; it goes at once when scouted; every fighter escorts; no turning back.
  Energy targets are weighted x3, and bombers drop on ground clumps on the way. Each wave logs a `wave N result` row.
- **Lab reclaim:** labs the plan drops are eaten in 3-6 s by the nanos (`FAST_CLEAR`); tracking_log #8 measures it as surplus lab-seconds.
- **Test opponent:** `candidates/CORE_T1G_CLOAK` (commander always cloaked).
- **New KPFs:** 50 (the nano block's builders are the raid-answering air plants: the main source of game-to-game spread) and 51 (the spine).
- **Notes:** `knowledge/bots/core_t1g_air_2026-11-26.md`. The SEAD arena test it grew from: `knowledge/combat/sead_2026-11-26.md`.

**2026-11-24/25: tempo measures (report only; no bot change).**
- **Card and bank:** `tempo.py` (printed by `match_summary.py`). Compare games side by side with
  `python tempo.py a.json:TEAM:LABEL ...`.
- **Unit ledger:** `unit_value_report.py <order_log infolog> --result <tracker result.json>`, for replays.
- **New tracker fields:**
  - `army` row: `fwd_contact_frac`, `army_speed`, `scout_n`;
  - `intel` row: `intruder_*`, `intruder_groups`, `fronts`, `defending_*`;
  - `combat` row: `lost_fwd_mv` / `lost_home_mv`, `kills_fwd_mv` / `kills_home_mv`, `lost_to_scouts_mv`.
- **Intruders** are armed mobile units only (no air scouts).
- **What separates:**
  - **the foe's free time** (no armed intruder it can SEE in its half) separates old -> new and the humans. The full-view audit:
    every side is present in the enemy half almost all the time; what differs is how close it gets (the same finding as contact);
  - fronts at once, the forward army's contact, and the kill split onto eco / build power separate humans from bots.
- **Notes:** `knowledge/sessions/tempo_2026-11-24.md`, tracking_log #5 / #6.
- **Fog fix:** `single_client.py`'s shim now takes each team's allyteam from `Spring.GetTeamInfo`. A lobby replay with swapped numbering
  (hum1) had every rebuilt tracker reading through the ENEMY's eyes.

**2026-10-30 (superseded 10-31 for the army: machine, stances, support): `candidates/CORE_v4` is the main CORE** (`deploy.ps1` and `eco_sim.py` default to it): CORE_ROWS_ECO + support elements + the nano-column block (`NANO_COLS`, instead of the mex grids; second spine off), run by the raid-only machine `machines/v4_raid.lua` (T1_raid -> T1_5_raid -> t2_raid -> t3_late; raid_response still answers raids at home; T1_5_raid / t2_raid / t3_late give every group spam + scout support elements). `candidates/CORE_v4_ECO` = CORE_v4 at 0% army (pure-eco tests). **Default spawns are now `2816,1904;9472,10384`** (~400 elmos further in, so the block's 3 columns fit; `ecosim/physics.lua` START matches). **A game vs INACTIVE_BOT defaults to** `--server single`, 20 min, a replay and `METALBOT_DEATHMODE=neverend` (the army killed the idle commander at 11:50 otherwise; the match now quits cleanly after the score). `candidates/CORE_ROWS_ECO` is the OLD eco-rows baseline restored from commit d4f046a (grids, second spine, no support), with its machine `machines/rows_eco_legacy.lua`; it and RAID_BOT use stances from `stances/legacy/` (the user dropped them from the main list). The harness now copies `machines/` and `stances/` (recursively) into each match. Notes: `knowledge/bots/nano_cols_2026-10-30.md`.

**2026-10-28: `candidates/CORE_ROWS_ECO` is the main CORE** (user, after a game where it beat him: it out-spent him 1.2x at 10:00 and 2.1x at 20:00); `deploy.ps1` and `eco_sim.py` default to it. New strategies are variants of it (config only, as for CORE). `candidates/CORE` stays as the older baseline (`order_check.py` still runs it). What it adds over CORE: rows that scale with cons (`SCALE_ROWS`), the air lab gated on income (`AIR_LAB_INCOME` 110 m/s from 5:00) or a float, a second spine behind the line started by line cons that finish a lane (`SECOND_SPINE`, `line_transition/spine2.lua`, `spine_set.lua`), `BLOCK_LAB_NANOS` 4 (a lab in a block per 4 nanos), `GUARD_NANOS` false (spine nanos never guard a lab, only park), and the `rows_default` machine (its `t1_push` node uses `raid_start`). `METALBOT_STARTPOS=close` = close positions. 2026-10-26: `candidates/CORE` was the baseline (README.md explains it and how to swap strategies). The v16 notes below are history.

**`candidates/LINE_CLICK_v16/` is the main bot** (user, 2026-10-12: v16 is the best version; future work builds off it).
It is LINE_CLICK + the v12-v16 changes: forward-core/flanking army, grid expansion fixes, energy push, resource-pressure grids,
energy cells, capstone silos + anti-nuke, rez bots, depth scouts. Its design notes are in `knowledge/bots/v16_2026-10-09.md`
(economy bench: `knowledge/eco_scaling_2026-10-09.md`). **Every flag v16 turned on is now the framework default**, so the
controllers pass no overrides; `candidates/LINE_CLICK` (the older main bot, a regression opponent), `LINE_HUMAN`, `ECO_BENCH`
and `ARMY_BENCH` pin their old behaviour explicitly (a "pre-v16 ... pinned" comment next to the override).
`candidates/LINE_CLICK_v17` (paintkid-game fixes) and `candidates/LINE_BOMB` (stance system + T1 bomber rush) derive from v16
and are untested/in progress; `candidates/RUSH_SPAM` is a deliberately dumb eco-spam opponent. Open ideas: `experiment_ideas.md`.
**Retired 2026-10-12 (moved, not deleted -- see `archive/README.md`):** LINE_BOT, TILE_BOT, SPINE_BOT, MECH_BOT, DRAGON_BOT and every
older LINE_CLICK_vN / TILE_V2 candidate now live under `archive/bots/` and `archive/candidates/`. Earlier history (v12, v13d, v14):
`knowledge/sessions/overnight_2026-10-08.md`. Remaining top-level bots: `OK_BOT` (reference), `INACTIVE_BOT` (pure-eco opponent),
`RAIDER_BOT` / `GROUND_RAIDER_BOT` (exploiter fixtures for `find_bot_weakness`).
**Git:** work after v12 is on branch `bot-testing-v2` (`main` stops at v12).

**Measurement rules learned 2026-10-08:** grep a run for `Sync error` (`result["desync"]`) before trusting anything past
~10 game-min (the stats tracker's `RequestPath` desynced nearly every match until it was switched off); run 20-minute
mirror A/Bs on **TreeServer** (the main PC gives slot 0 a ~1.4-1.5x edge there, TreeServer ~1.0-1.1x) and always pair
slot orders; never `Stop-Process` spring-headless by name (other sessions run matches on this PC). Tools:
`series.py` (batch of matches), `match_summary.py`, `h2h_report.py`; `--bot2 AI:BARb` plays BAR's native AI (weak vs
LINE_CLICK: a regression check, not a strength measure); `ab_test.py --end-minutes/--keep`.

**Defaults changed 2026-10-12:** (1) **phi (bot_score.py v4) decides the end-of-match winner** (`winner_method` "phi"); it counts a side's economy only to the
extent it can be protected/spent (a side with <5% of the enemy's army keeps none). The legacy `army_mv + 60 x income` is still printed ("Legacy end score")
and kept in `draw_score`. `ab_test.py --metric` defaults to phi. See `knowledge/scoring.md` (v4). (2) **Start positions default to `2400,1904;9888,10384`** (2026-10-30: now `2816,1904;9472,10384`, see the top; **2026-11-30: real games default to `close` = `3058,6431;9230,5857`, both at the front of their start boxes (team 0 was 1932,6082, 1.1k short); the corner spawns are `far`; eco_sim keeps the corner spawns**)
(corner starts moved ~2.2 mex grids in); `METALBOT_STARTPOS="x0,z0;x1,z1"` overrides, `close` = close positions, the paintkid replay's spawns (~7.3k apart; the old name `paintkid` still works), `map` = the
map's own starts. (3) **Line rotation defaults to rot 3 (west half) / rot 1 (east half)** (`LC.FORCE_ROT` in line_crew.lua; the global `LC_FORCE_ROT = false`
before loading restores the old rule; tests for the old geometry set it).

**All testing uses a 3000 unit cap** (`maxunits=3000` in the harness's modoptions; BAR's default is
2000; changed from 5000 on 2026-10-09 because 5k made the late game too slow, per the user). The larger
cap makes a bigger economy worth building. Results from before this change were measured under the 2k
or 5k cap and are not directly comparable.

