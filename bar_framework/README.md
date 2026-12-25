# bar_framework

Shared Lua modules for Beyond All Reason bots (Spring / Recoil widgets). Split out of MetalBot on 2026-11-22 (its git history came
along) so several bots can use one framework.

**Before adding a module or a feature, read [PERFORMANCE.md](PERFORMANCE.md):**
- use the shared data (snapshot, EI subsets), never a fresh walk over units or records;
- no nested scans over units or records;
- planners at 1-2 Hz, O(1) per-event callins;
- debug log rows on a `log.lua` channel;
- measure with `speed_bench.py`.

## Where it lives
- **In the bar-bots repo** (2026-12-09): a plain folder again, `bar_framework/` at the repo root, shared by every bot family under
  `bots/`.  It was the bar-framework repo mounted as a submodule (2026-11-22 .. 12-09); its history came back in with `git subtree add`.
  - The folder name matters: modules load each other as `VFS.Include("LuaUI/Widgets/bar_framework/<name>.lua")`.
  - `deploy.ps1` copies this folder into BAR's `LuaUI/Widgets/`, and the test harness copies it into each match.
- **Pinning.** A bot that must not change with the framework is frozen (`freeze_bot.py`: its own copy under `bots/fmp/frozen/<NAME>/`).
- **What the bot family supplies.** Some modules read the bot's own data from the widget folder (in the repo under `bots/fmp/`,
  `repo_layout.py`):
  - `LuaUI/Widgets/stances/` (stance_loader), `machines/` (fsm), `tools/` (tool_loader);
  - a few files in `blueprints/general/` (energy_cell, mex_grid_alab, proxy_labs, t3_lab, upgrade).
- **Generated file.** `combat_strength_coef.lua` is written by the bot repo's `combat_fit.py`.


Shared modules the bot controllers load with `VFS.Include("LuaUI/Widgets/bar_framework/<name>.lua")`
(`deploy.ps1` copies them into BAR's widget folder). Module defaults are LINE_CLICK_v16's settings; a bot overrides a
default only when it wants to differ (pass `cfg = {...}` to `Init`/`LT.New`; the "pre-v16 ... pinned" overrides in
`candidates/LINE_CLICK` etc. show how). Modules with no user left were moved to `archive/framework/`.

**Used by LINE_CLICK_v16** (and so by v17 / LINE_BOMB):

| Group | Module | Job |
|---|---|---|
| Economy | `line_crew` | the line: slots of mex/wind/nano from the commander outward |
| | `con_broker` | every air con (T1 and T2) has one owner; jobs (grid, retrofit, silo, energy cell, consolidation, second lab, line nano rebuild, nano crew, helpers) register `AddJob{prio, tier, want, start, sessions, produce}` and the broker hands out cons by priority / nearest, keeps the reserve + T2 hold, preempts helper jobs, runs the placer sessions and frees the builder when one ends; `defense_crew` seizes cons through `pool`. Con orders to labs go through `lab_broker` (`WG.LabBroker`). Header of the file shows how to add a job. Test: `tests/test_con_broker.lua` |
| | `line_transition` (+ `line_transition/*.lua`) | the sequencer (air lab, vehicle lab, spine host) over one module per job: `grid_core` / `grid_interrupts` / `grid_helpers` / `grid_retrofit` / `grid_recovery`, `energy` (push, consolidation, fusion helpers), `nano_crew`, `silo`, `line_recovery`, `second_lab`, `t2bot_lab`, `rez_lab` (a reserved T1 bot lab on the line for the rez floor, `REZ_LAB`, 2026-10-25), `spam_lab` (a T1 bot lab + 4 nanos for the army groups' spam element, `SPAM_LAB`, 2026-10-30), `scout_lab` (an air lab + a vehicle lab past a lane's end that make only scouts for the scout wing, rebuilt when killed, `SCOUT_LAB`, 2026-10-30), `radar_ring` (two T1 bot cons at ~5:00 build radar towers round the base and rebuild lost ones; `LT.RadarRingOwns` keeps them off the line, `RADAR_RING`, 2026-10-31), `line_decoy`, `radar_posts`, `spine_cons`, `con_orders`, `nano_cols/` (`layout`, `fronts`, `nanos`, `ferry`: the nano-column block that replaces the mex grids with `NANO_COLS`, 2026-10-30, `knowledge/bots/nano_cols_2026-10-30.md`); each registers its con_broker job under a section |
| | `spend_governor` | army-share governor (used by `line_transition`) |
| | `defense_crew` | flak / anti-nuke / silos the grids do not build themselves |
| Army | `slot_spine` (+ `spine_grid`, `spine_geom`) | the spine: nano blocks + lab slots on a lattice that grows toward the fight (`GRID`); `spine_geom` = its orientation helpers (kept from the old cell `spine.lua`, removed 2026-11-30) |
| | `follow_path` | early_pair `FOLLOW`: 4 of the group's Gators to eco / nanos nobody covers, by a way nothing known reaches; back to the group after |
| | `open_way` | the cheapest way from a place to everywhere, round the known enemy (one Dijkstra on a 320 grid); gator_group `WAY`, follow_path |
| | `gator_group` | early_pair `GROUP`: the opening's Gators as one group at the weakest edge of the enemy base; backs off, regroups, moves on when a place is defended |
| | `match_first` | Army before the T2 lab: matches the scouted army, the unit mix (`MIX`, `VS`), the T2 lab's army under a share cap (`T2_ARMY`) |
| | `band_high` | macro_runtime `BAND_HIGH`: the band nanos at HIGH build priority unless we are outmatched |
| | `click_army` | human-style attack groups going for enemy build power / eco / commander |
| | `army_groups` + `support/` | (2026-10-30) the army as **group records** (one per click_army attack group, kind `raid` / `slow`, plus the `stage`) and the **support elements** each kind opts into, each a fixed size ("enough", not a stance share): `aa` (flak truck / Lasher behind the group), `spam` (Grunts from the spam lab ahead of it), `rez` (adopted rez bots: repair / reclaim for that group, a rez_broker job), `antinuke` (a Savior with it once an enemy silo is seen), `jammer` (coreter over it), `scout` (a scout_net run over its target every N s), `arty` (2026-11-01: 5 Quakers per group from an income, flown out by `air_lift`, a line abreast that FIGHTs forward behind the group's screen; click_army `ESCORT` / `RESERVE` / `AA_PACE`). unit_runtime option `SUPPORT = { raid = {...}, slow = {...}, stage = {...} }`, a stance's `plan.group_support` replaces it; units are owned with army_broker roles `SUP_*`; the labs build to `WG.MetalBot.support` (lab_rules `group-support`, `spam-lab`; `SUPPORT_FROM_BUDGET` charges them to the army share); `[SUP]` rows. A new element = one file in `support/` + its name in `army_groups.ELEMENTS`. Notes: `knowledge/bots/support_elements_2026-10-30.md` |
| | `army_broker` | single owner of orders to combat units (`NO_FIGHT`: these unit types get MOVE for every FIGHT; unit_runtime `NO_FIGHT_UNITS`) |
| | `war_state` | (2026-12-25) the state every fighting system shares: forces by place, static cover, the operations board, one objective. **A new fighting system posts to it and asks it** (`tests/check_war_state.py`). unit_runtime `WAR`; `[WAR]` rows. Notes: `knowledge/bots/war_state_2026-12-25.md` |
| | `finish` | (2026-12-24, `FINISH`) their army is nearly gone: every group gets its own place in their base (`mb.finish.For`) |
| | `siege` | (2026-12-24, `SIEGE`) Negotiators beside our forward guns, on the labs and nanos in their range |
| | `line_transition/forward_pattern` | (2026-12-24, `FORWARD_CREW.PATTERN`) the forward cons at their post: rows of Twin Guards and walls that grow, when to go back |
| | `wg_bind` | (2026-12-24) the modules' shared `WG` is the widget's own: first call of every runtime's Install, logged |
| | `metal_sink` | the metal sink (was dragon_lab): sink spots in front of the spine, the lab for the sink unit, decoy room, energy ratio; DRAGON_ECO: T2 air labs that make Dragons (site, con-broker job, helpers, `WG.DragonLab(s)`). Tests: `tests/test_dragon_lab.lua` |
| | `unit_clock` | per-unit command frequency: tiers 0.5 / 1 / 2 Hz (scouts and quiet guards / normal / raiding or enemy near) and a per-unit phase, so orders spread over the second; used by `army_broker` (`SetClock`, `Flush`, `UpdateClock`); RAID_BOT only |
| | `idle_value` | (2026-10-29) is the army doing anything: a unit not within 15 s of a comparable amount of enemy value is idle and its worth decays (80 s); unit_runtime publishes it (signals `army_idle_frac` / `army_value_eff` / `army_wasted`, `[IDLE]` rows), ledger_logger logs it (`[LED] spend` `army_idle=` `wasted=`) |
| | `air_transport` | (2026-10-29) move one unit with an air transport: `AT.Move` (LOAD_UNITS + queued UNLOAD_UNIT), `AT.Update` follows it to done / failed, `AT.CanCarry` from mass / size; used by the nano-col ferry and `air_lift`; engine test `tests/engine/transport_test.py` |
| | `air_lift` | (2026-11-01) slow units by air: a pool of T1 transports (all but the ferry's) carries a unit to where its owner asks (`LIFT.Request`), the drop steps back out of enemy AA, more transports through `WG.LabOrders`; unit_runtime `AIR_LIFT`; clients: the arty and aa support elements; `[LIFT]` rows |
| | `transport_broker` | (2026-11-22, KPF 30) the one owner of every air transport, shared through `WG.TransportBroker` by the macro and unit widgets: `Claim(owner, tid, prio)` / `Release` / `Sync(owner, list)` / `Take(owner, opts)` / `Free()`, and `Carry(uid, x, z, prio, key)` (the air lift's job queue). Owners: nano-col ferry + crews (`nano_cols`, 50), `sink_lift` (40), `air_lift` (10); a higher prio takes a transport over. `[TB]` rows. A new transport user claims through it |
| | `lab_orders` | (2026-11-01) the "spine API": systems request units by tier (`high` 147 = just under the air rush, paused while a raid group is at the spine; `normal` 60) on top of the stance loop; per-lab best pick, books from the real queues (not picks), budget charged when a unit starts, `Wanted()` -> `slot_spine.SetRequired` plans a lab for a unit only the spine could make; lab_rules `SUPPORT_ORDERS` (replaces `group-support` / `support-rush`); `[LO]` rows |
| | `lab_broker` | single owner of factory queue orders: a bot registers WANTS (priority, mode empty / ahead / topup / tail, `pick(lab)`), the broker does the queue read, tail order, insert-ahead with its pending gate, grace and depth fill, and logs `[LB]` orders per want; used by RAID_BOT's `lab_controller` (test `tests/test_lab_broker.lua`) |
| | `raid_response` | what the army does when enemies are behind the line: intruder groups, who answers (up to NEED_MULT x their value), intercept / stun / Wasp split, release as raiders die (cfg `KEEP_MULT`), publishes `mb.raid` / `mb.airLosses`; RAID_BOT and STANCE_BOT (`tests/test_raid_response.lua`) |
| | `area_defence` + `defence/` | (2026-11-08, unit_runtime `AREA_DEFENCE`, CORE_v4) one owner for defending the areas we have built.  `defence/areas.lua`: declared areas (main = labs, eco and static builders within 4k of the spawn; `AD.Declare` for proxy bases), distance / cone queries and an approach map of where threats came from.  `defence/threats.lua`: the threat model (from the old cover_defence), area-aware.  `defence/checklist.lua`: ground raids, heavy ground, air-to-ground, nukes, long range (what is short and who answers).  Squads, filled cheapest first per threat: `defence/wall.lua` (Pounders from the stance + Tzars on the front, in front of the eco; floor + pressure want; surplus Pounders reclaimed by nanos through `WG.DefenceReclaim` / `home_defence`), `defence/air.lua` (Shurikens, Wasps; `defence/air_micro.lua` = the stun / Wasp split and AIR_PACK, shared with raid_response; opt-in `WING`: `defence/stun_wing.lua` = the Shurikens as one force, `[WING]` rows), `defence/army.lua` (borrowed army, line / cut / chase, handed back), `defence/build.lua` (construction stub).  Publishes `mb.cover` and `mb.defence` (signals `def_*`); raid_response `GROUND_EXTERNAL` leaves ground raids to it.  `[DEF]` rows, `knowledge/bots/area_defence_2026-11-08.md` |
| | `edge_guard` | (2026-12-22, unit_runtime `EDGE_GUARD`, CORE_v5_BANDS_VECH) 1-4 Gators at the outermost band nanos; macro_runtime `STARTER_ARMY` orders them from the starter lab |
| | `dodge` | (2026-12-22) steers a fast unit round enemy weapon ranges; pure, used by early_pair `DODGE` and the arena |
| | `bomb_micro` | (2026-12-22) one bomber, one pass: run-up, ATTACK, stop micro timed to the order lag |
| | `bomb_pair` | (2026-12-22, unit_runtime `BOMB_PAIR`, CORE_v5_BANDS_VECH) T1 bombers in twos on nanos / mex and wind rows, always on hold fire, in by the least-AA route (Dijkstra), always a pass, a new target after each |
| | `holders` | (2026-12-22, unit_runtime `HOLDERS`) Mammoths in threes on lanes hold ground as far forward as local value allows, flown by `air_lift` (`WALK` / `AVOID_R` / `DROP_R`) |
| | `air_deny` | (2026-12-23, macro `AIR_DENY`) air cons shot down in a row -> no new ones, fighters first, the kind a standing air lab makes (`mb.airDeny`; lab_rules `deny-air` clears that lab for them; band_t2 waits too); `[DENY]` rows |
| | `line_transition/strat_bp` | (2026-12-23, `STRAT_BP`, `PLAYS`) a pad of nanos that makes one play every 2:30: the unit, bomber wave or eco with the best score for what the enemy has. `[SBP]` rows, questions #144, #148 |
| | `line_transition/eco_ferry` | (2026-12-23) the eco play: T2 cons and T1 transports that carry idle nanos to the T2 areas (transports = nanos / 2). `[ECF]` rows, #149 |
| | `line_transition/forward_crew` | (2026-12-23, `FORWARD_CREW`) three cons that go toward the enemy with radars, LLTs and lab frames, then hold a post with Twin Guards and teeth. `[FWD]` rows, #147 |
| | `bomb_wave` | (2026-12-23, unit_runtime `BOMB_WAVE`) Hailstorms in a row over the enemy's energy, from the side with the least AA. `[BW]` rows |
| | `bomb_next` | (2026-12-24, `BOMB_WAVE` option `NEXT`) a bomber that has dropped picks the best target it can be over when loaded again |
| | `bomb_opp` | (2026-12-24, option `OPP` of `BOMB_PAIR` / `BOMB_WAVE`) bombs on the way: drops on buildings straight ahead when loaded again before its own target. `[BO]` rows |
| | `defence/sent` | (2026-12-24, `area_defence` `CATCH`, `early_pair` `GUARD.CATCH`) can this unit get that raid in range; what those sent achieved. `[SENT]` rows |
| | `lab_rules` `WAR_BUDGET` | (2026-12-23) static guns, silos and the pad's units are paid out of the army share too. `[WARB]` rows, #151 |
| | `line_transition/t2_direct` | (2026-12-22, LT `T2_DIRECT`) the first T2 labs beside the band nanos, not through the spine; `EAT` reclaims the T1 labs beside them, `FOR` gives the T1 bot lab its own spot by the T2 lab's kept place; `WHEN` adds a further lab once units are short while metal is banked, `REDO` rebuilds a lost one; `[T2D]` rows `LATE` = due at a lower income from a set time; `FIRST` = the lab and its nanos at high priority until that unit is out; `UNLESS` = skipped if one stands; `REDO` = due again that many seconds after a loss |
| | `line_transition/contain` | (2026-12-22, LT `CONTAIN`) a Trapper forward: dragon's teeth on one side of the enemy base, one arm each (a second Trapper builds the other arm), gaps blown for our own units (the radar con is `radar_ring` FORWARD); `SIDES`: instead, a wall outside each side of the bands, a Trapper each, the first units to go at the unit cap; `[CTN]` rows |
| | `bot_config` + `presets/` | `BC.Preset("<module>", "GROUP", ...)` merges named option groups (`presets/<module>.lua`); `BC.Apply` merges a bot's overrides into a module's defaults, logs `[CFG] <module> (<bot>): N changed -- ...` and warns about options that are not in the defaults (`tests/test_bot_config.lua`) |
| | `air_wing` | standing air wing (fighters, bombers) |
| | `rez_crew`, `endgame`, `commander_guard` | rez/reclaim bots, "find and kill the last commander", commander evasion |
| Intel | `enemy_intel`, `scout_lanes`, `scout_net` | remembered enemy info (`EI.Groups` = the enemy's unit groups with value, range and last sighting); scouting before and after contact (`scout_lanes`: FIND, then `scout_net`); `scout_net` = CORE's scouting after the `scout_lanes` FIND phase: requests (the `WG.ScoutNet` API), sacrifice runs at stale enemy groups, scout/radar watch posts just outside a group's guns, one perimeter ring, a sweep; tests `test_scout_net.lua`, `test_scout_net_bot.lua`; `scout_wing` (2026-10-30, unit_runtime `SCOUT_WING`) = the one owner of the scout labs' units: air scouts orbit just outside the enemy's buildings, then our base, the rest sweep stale map cells (and where enemy groups were last seen); ground scouts hold posts past our radar cover; publishes `WG.MetalBot.scoutWing` (want / have), `[SW]` rows, `knowledge/bots/scout_wing_2026-10-30.md` |
| | `scout_wave` | Air scouts flown abreast over the enemy base to the far side, again and again; publishes `mb.enemyView` (share of their base seen).  unit_runtime `SCOUT_WAVE` |
| | `enemy_model` | Where the enemy's metal is and what the new metal goes into, from enemy_intel; publishes `mb.enemyModel`; no orders.  unit_runtime `ENEMY_MODEL` `VANISH`: an enemy last seen on ground we now see, and gone, is written off |
| | `skirmish` | Units that outrange what they meet (Banishers, Demons): forward as far as the odds allow, the nearest enemy kept at the edge of range.  unit_runtime `SKIRMISH` |
| | `shot_share` | A target each for units with a slow heavy missile (Banishers), so no more missiles fly at a tank than kill it.  Used by `skirmish` with `SHARE = true` Related: click_army `BIG` = big raid groups of one heavy unit (Tigers), never borrowed by the defence, with flak (`SUPPORT.big`) and fighters over them (fighter_screen `COVER`); rez_broker `FLOAT` = reclaim wrecks, resurrect only while metal floats |
| | `threat_map`, `threat_log` | where we are threatened (and a log for `threat_map_viz`) |
| | `map_model`, `unit_query` | map geometry relative to our base; unit classification. `unit_query` also holds the **per-frame snapshot** (C5): `snapshot(team)` walks `GetTeamUnits` once per game frame and everyone shares it (`ids`, `defOf`, `byDef`; `units_of`, `count_of`, `structures`, `enemies`, `get_by_role`); kept on `WG.UQSnap`, and ended early when the unit count changes. Add a new "count / find my units" need here, not another `GetTeamUnits` loop |
| | `value_weights` | what a unit is WORTH when it dies (2026-10-25), for the fight ledger: army = cost, eco = cost + 60 s of income, build power = 3 x cost + 60 s of throughput, commander 25k; every number in `M.CFG`. `Value(defID, progress)` -> value, category. Test: `tests/test_value_weights.lua` |
| | `combat_strength` | combat strength from unit STATS (2026-11-20; report only): effective dps by target domain (hit chance from projectile flight time vs target speed, aoe, paralyse) x hp, a range / closing term, Lanchester square law; coefficients fitted to engine fights by `combat_arena.py` + `combat_fit.py` (`combat_strength_coef.lua`, generated). `Index(defID, dom)` (1.0 = median unit, per metal), `Worth(defID)` (metal-like), `Army(list)`, `Predict(A, B, level)` -> y, sa, sb. Logged by `death_ledger` (`[DTHS]`) and the tracker's army row (`cs_g` / `cs_a`). Notes: `knowledge/bots/combat_strength_2026-11-20.md` |
| | `tool_loader`, `goal_system` | **tools** (2026-11-22): `tools/*.lua` = units + behaviours + notes (targets, budget, pros / cons, good / bad vs links), `tools/tags.lua` = enemy situations; `tool_loader.All` / `Tags` / `Comp(tool, budget)`. `goal_system` is a STUB (unit_runtime `GOALS`, logs only): enemy ROIs (commander, labs, eco, reclaim fields) with their defence, scored against the tools -> `[GOAL]` rows + `WG.MetalBot.goal`. Edit tools in `tool_editor.html`, test them in `combat_arena.py --set tools / counters`. Notes: `knowledge/bots/goal_system_2026-11-22.md` |
| | `build_tree` | **who can build what** (C1), cached per defID: `Options` / `CanBuild`, the one definition of `IsGroundCon` / `IsAirCon` / `IsNano` / `Tier`, `LabsFor` / `CheapestLab`, `Placers` / `NeedsAir`, `ConsMadeBy` / `ConMadeBy`, `EnablerLab` / `Prereq`. `blueprint_placer.CanBuild`, `slot_spine`, `metal_sink`, `line_transition` and both lab controllers use it. Test: `tests/test_build_tree.lua` |
| | `roles` | **unit roles per faction** (C4): `Roles.Get("decoy")` -> `cordecom`, ... Cortex filled, Armada an empty table (missing entries fall back to the Cortex name with a log row). `tests/check_role_names.py` fails on a new unit-name literal in `bar_framework/` (baseline `tests/role_name_baseline.json`; `--save` after a deliberate blueprint literal). Test: `tests/test_roles.lua` |
| | `unit_types` (+ generated `unit_types_data`) | **order by type, role or name for any faction** (2026-12-10): `UT.Expand("t1_light_raiders")` -> this faction's members of that type; a role -> roles.lua's unit; another faction's unit -> its nearest counterpart; a **special** unit (no direct equivalent: Shuriken, Banshee, Pounder ...) -> nothing, so it is skipped. `UT.Resolve(spec, labDefID)` = the first the lab can build. Data from `python unit_types.py export` (k-means types + KNN counterparts over the unit defs, curated in `unit_types_editor.html`); scope T1 mobile, T2 air and land, T3. Used through macro_runtime `RESOLVE_UNITS` (off by default; stance_loader `swap._resolve`). Notes: `knowledge/bots/unit_types_2026-12-10.md` |
| | `spots/` (`runtime`, `planner`, `tasks`, `logistics`, `opener`, `labs`, `reclaim`, `map_spots`, `catalog`, `report`) | **a spot-map team economy** (2026-12-10, the Supreme bot `bots/supreme/`). `planner` scores every free builder x every eco option by horizon value per builder-second (income, capacity, assist and lab-assist options; metal / energy priced by shortage); `tasks` owns builder orders, `logistics` owns transports (fly builders, nanos follow the work), `opener` = the user's fixed opening, `[SUP]` rows read by `supreme_report.py`. Spots from the game rules params. Notes: `knowledge/bots/supreme_2026-12-10.md` |
| | `spots/opener_groups`, `spots/army/` (`army`, `intel`, `model`, `production`, `gunships`, `ticks`, `front`, `drop`, `air`) | **the army on the spots eco** (2026-12-11, BANSHEE_DROP; runtime `OPENER` / `army`). The user's spawn-group opening; a strike model (every air-capable weapon, commanders' D-gun included: expected damage / losses of a gunship strike, bail on measured dps); Banshee / Roughneck squads, Ticks on exposed targets, Centurion lanes with walking commanders and forward labs, the Abductor commander drop, fighters and the scout. Its units are tasks-reserved, its labs `S.labHold`; `S.armyReserveM` for the planner. `[ARMY]` rows read by `army_report.py`. Notes: `knowledge/bots/banshee_drop_2026-12-11.md` |
| | `eco_ledger` | **spend / energy / unit cap** (C3): `Saturated` / `Surplus` (spine saturation, one threshold table), `EnergyTarget` (EP_RATIO override, else the registered consumers' blend), `CapLeft` / `CapSlack`, `DecoyDemand`. Consumers register on `WG.EcoLedger` (`slot_spine` capacity, the sink's energy per metal). Test: `tests/test_eco_ledger.lua` |
| | `global_ledger` | **the global ledger** (2026-12-13, macro_runtime `GLOBAL_LEDGER`): once a second the banks, the float (metal >= 50% of storage or 15 s of income, energy >= 50%, with hysteresis), the unit cap and every nano / lab of ours (building / idle / paused, by nano-broker mode) on `WG.GlobalLedger`, `[GL]` rows each minute. While both banks float the nano broker pauses nothing (`NANO.SetHoldOff`: a park stays claimed but ON). |
| | `con_broker` pools | **ground cons through the broker** (C2): `CB.AddPool` / `CB.TakeAny` / `CB.GiveBack` / `CB.RemoveJob`. `slot_spine` registers its ground cons as pool `spine-ground` (`PoolTake` / `PoolGive` / `PoolCount`); the sink and the line decoy labs borrow through `TakeAny`, only the borrower can give a con back, a resident comes back as a resident, and `CB.Status` lists who holds what |

**Used by shared files rather than a bot:** `escape_guard` (the RAIDER_BOT fixtures), `nano_broker` (by `blueprint_placer.lua`).

**Strategy framework (2026-10-12, not wired into a bot yet):** `behavior_host` + `behaviors/` (plug-and-play unit control, see
`behaviors/README.md`), `slot_spine` (nano blocks + lab slots, labs chosen from the comp; replaces `spine` for new bots), `strategy` (stances + run-time hooks for share, stance switch and unit weights), `game_state` (the one state
table the hooks read), `stance_loader` (stance files, value-deficit pick with weights). Tests: `test_behavior_host`, `test_strategy`.

**Config-driven controllers (2026-10-16):** `macro_runtime.lua` and `lab_rules.lua` are RAID_BOT's macro and lab controllers moved into the
framework, unchanged except that the numbers and tables are overridable. A bot's controller is the widget's `GetInfo` plus
`MACRO.Install(widget, WG, { ...overrides... })` / `LAB.Install(widget, WG, { ... })` (`WG` is passed in because an included file does not see
the widget's own `WG`; `false` switches a stance off, `nil` means "absent"; an unknown key logs `[CFG] ... (typo?)`). The keys are `M.DEFAULTS` in
`macro_runtime.lua` and `M.TUNABLES` / `M.TABLE_OPTIONS` in `lab_rules.lua`. `candidates/CORE` is the first such bot; `python order_check.py check
--only CORE` proves it plays exactly like RAID_BOT (93,168 orders identical, eco_sim seed 2). Still inline and not configurable: Cortex unit names in
the lab rules (knowledge/plans/tasks_2026-10-16.md C4) and the strategy wiring's RAID_BOT shape (cap_switch -> game_plan chain, income_mix weights).
DRAGON_ECO's extras (income_switch, metal sink, line-con hand-over) and STANCE_ECO2's older lab controller are not covered yet.

**Metal sink in CORE (opt-in):** `SINK = true` in both `MACRO.Install` and `LAB.Install` (see `candidates/CORE_SINK`) adds `metal_sink.lua` (sink labs, decoy commanders, Dragons via `SINK_EXTRAS` injected into every stance). Default is off and CORE stays order-identical to RAID_BOT (`order_check.py check --only CORE`). Limits: decoys come only from the spine's T2 bot labs; CORE has no perimeter guard, so `dragon_defend` gets no intruders; RAID's `EP_RATIO=15` overrides the sink's energy ratio.

**DRAGON_ECO (2026-10-14):** options that default off, so other bots are unchanged:
- **`strategy_hooks.income_switch`:** take a stance once smoothed metal income holds a threshold for `hold_s` (one-way).
- **`slot_spine`:** `RECLAIM_UNNEEDED` clears a lab the plan dropped (slot or adopted) once a lab for the new comp stands; `Front()` gives the spine's facing and block anchors.
- **`defense_crew`:** `COVER_FIXED_ONLY` (every cover point gets a static corfmd, no Saviors), `COVER_REPLACE_MEX` (the corfmd replaces the nearest grid mex).
- **`line_transition`:** `T.noConLabs[labID]` keeps a lab out of the T2 con orders (the Dragon lab); `LT.OnUnitDestroyed(T, id, attackerID)` passes the killer on to the spine.
- **`slot_spine`:** `REBUILD_NANOS` (+ `REBUILD_DELAY`, `REBUILD_SAFE_R`, `env.Safe(x, z, r)`): a nano an enemy destroyed is queued again at its spot once nothing threatens it. Labs were always rebuilt (the planner refills a freed slot); nanos and storages of a finished block were not.
- **Stances:** `plan = { army = "perimeter" }` (unit controller: the perimeter planner instead of click_army / slow_front) and `extras = { {n, behaviors, cfg} }` (units the stance does not build through the spine but whose behaviours it assigns: the Dragons). `strategy:BehaviorsFor` reads them.
- **Behaviours:** `dragon_raid` (waves of `wave`; target the commander, else build power, else anti-air, else the closest eco) and `dragon_defend` (waiting Dragons fight intruders inside the perimeter, else gather at the Dragon lab). Test: `tests/test_dragon_behaviors.lua`.

**RAID_BOT (2026-10-13, game review):** options that default off, so other bots are unchanged:
- **`click_army`:**
  - `EARLY_LAUNCH` / `LAUNCH_RATIO_EARLY` / `BLIND_LAUNCH` / `MIN_GROUP_UNITS`: small groups leave early, and a group needs at least 3 units.
  - `LAB_EXIT_R/W`: fresh units at an enemy lab do not steer the legs.
  - `ENGAGE`: COMMIT to build power next to a group, or ESCAPE to the line front, when surrounded or losing.
  - `HOLE_FIND`: approach from the least defended point on a ring round the target, and scout the unseen points.
  - `SetMode("hold")`, `TradeSummary`.
  - `FIGHTER_POST`: fighters wait behind the front, out of enemy AA (`M.FighterPost`, also air_wing's `station` hook).
  - `SCOUT_ROUTE`: scout requests follow the route and look at the target.
- **`strategy_hooks`:**
  - `game_plan`: raid → hold when behind and the raids trade badly.
  - `chain_switch`.
  - `income_mix`: tilts units tagged `mass` / `quality` by income.
- **Stances:** `plan` (`Strategy:Plan()`) and per-unit `tag`.
- **`game_state`:** `armyRatio`, `trade`, `airSuperior`.
- **`line_transition`:**
  - `CON_HOLD` stops air/T2 con orders during a ground raid.
  - `GRID_RECOVER` rebuilds grids whose mex spots stay empty.
  - `SECOND_AIR_LAB` builds a second T1 air lab on the finished line.
- **`behaviors/range_kite`** (see `behaviors/README.md`).
- Tests: `test_raid_army`, `test_raid_plan`, `test_con_hold`, `test_grid_recover`, `test_raid_bot`.

**LINE_BOMB only:** `phase_plan`, `bomb_run`, `lab_recycler` (LINE_BOMB's lab controller also uses `stance_loader`).

Deploy list: `deploy.ps1`. Tests: `tests/` (see `tests/LUA_TESTING.md`).

Cross-widget state (`WG.*`): see `WG_CHANNELS.md`.

**Maneuver defence on CORE (2026-10-16):** the stance's `plan.army` picks the army module in CORE's unit controller: `raid` / `hold` = click_army (unchanged), `maneuver` = `maneuver_defence.lua` (units that carry the `shadow` behaviour stay with the behaviour host). `macro_runtime` takes `INCOME_SWITCH = {to =, income =, hold_s =}` (a T1 stance to a T2 one) and `HOLD_STANCE` / `LATE_STANCE = false` to switch those off. `candidates/DEFENCE_BOT` is CORE plus that config: stances `standard_t1_defence` (Brutes, Pounder backstop, Rascal shadows) and `standard_t2_defence` (Tigers + Tzars). Tests: `test_maneuver_defence.lua`, `test_defence_bot.lua`, `test_shadow.lua`. A stance change that involves the maneuver plan (into it, out of it, or T1 -> T2 defence) RELEASES the ground army: CORE's `StanceHandover` forgets every ground combat unit, blob unit and shadow in every controller and registers it again like a new unit, so the new stance's plan and behaviours take it (`[UnitCtrl] ... units released to the ... plan` row; a Rascal that stops shadowing becomes a scout). Other stance changes (raid_open -> hold ...) are unchanged. The T2 stance builds no Rascals, so shadows are replaced only while T1 plants make them.

**Radar for the maneuver plan (2026-10-16):** `line_transition/radar_posts.lua` (con_broker job `radar`, option `RADAR_POSTS`, on by default but inert without blobs) has a free air con build a `corrad` 200 elmos behind each blob post that has no radar within 900 (the unit controller publishes the posts as `WG.MetalBot.blobs`). Radar dots (contacts with no unit type) count 60 each in `maneuver_defence` (`BLIP_VALUE`; two dots make a group worth meeting, one does not; flying dots are skipped), and a `shadow` with nothing in sight goes to look at the nearest ground dot (`ctx.BlipsNear`, mode `investigate`). Shadows now keep the enemy at 85% of their sight (`edge`).

**CORE_HUMAN / manual control (2026-10-25):** `macro_runtime` option `MANUAL_STANCES = { names }` loads those stances, replaces the automatic switch chain with one that applies `WG.StanceRequest`, wraps `army_share` so `WG.ArmyShareRequest` overrides it, and publishes `WG.StanceChoices`; `stance_panel.lua` (repo root, a general widget) draws the buttons. `lab_rules` option `SHURI_LIFT_ALWAYS` keeps the Shuriken floor ahead of the air lab's owed cons all game (no unit controller means no raid signal to lift the hold). `build_tree.ConsMadeBy` and `macro_runtime.FindConBotDefID` only count a ground builder that can place a factory or a mex (`BT.PlacesEconomy`): the Trapper (`cormlv`, mines only) was picked as the vehicle plant's con. Notes: `knowledge/bots/core_human_2026-10-25.md`.

**Ledgers (2026-10-25):** `ledger_logger.lua` (repo root, a general widget like the stats tracker) logs `[LED]` spend / fight / value / scout rows; `ledger_report.py` reads them. `knowledge/ledgers.md`.

**Removed 2026-11-30 (the simplification pass; `knowledge/sessions/simplify_2026-11-30.md`):** the proxy base (`proxy_base`, `proxy/`, `lrpc_fire`,
`kill_confirm`, `edge_route`, sink_lift's convoys), the maneuver / perimeter army (`maneuver_defence`, `perimeter_guard`, the raid squad and sections),
`cover_defence` (raid_response `COVER`), the second spine (`spine2`, `spine_set`), the old cell spine (`spine.lua`; its geometry is `spine_geom`),
`slow_front`, `line_fight`, `raid_group`, `scout_plan`, `recon_plan`, `scout_rings`, `eco_planner`, `resource_utils`.  No live bot (CORE_T1G family,
CORE_v5) used them; bots that did are in `archive/candidates/` or frozen with their own framework copy (`freeze_bot.py`, `frozen/`).
