# game_sim: a stripped-down BAR that plays two bots against each other, fast

## Context
eco_sim (`ecosim/`, `eco_sim.py`) made eco work fast and repeatable: a 20-min game in ~29 s, and its direction has matched
real games. But it has no enemy, so the army/eco trade, the cause of today's dead end (Park off = x2.5 eco in the sim, with
no way to price the risk), can only be judged in real games: Windows only, slow, noisy, and not runnable from a cloud session.
Goal: a **full game sim**, two real bots (their unchanged widgets) on one map with fog, movement and fighting, that captures
the same *trends* as BAR (who wins a fight, how raids trade, what army an eco needs), not exact numbers. Built in bar-bots
on top of eco_sim, so the economy side stays calibrated and identical.

## What the cache question says (this machine: 504 MiB L3, 8 MiB L2 per core)
- Hot unit state, struct-of-arrays, ~64 B/unit (x, z, vx, vz, hp, def, team, target, reload timers, flags): the 3000-unit
  cap x 2 teams = 6000 x 64 B = **~0.4 MB**.
- Per-team LOS / radar grids at 32-elmo cells on a 12288 map: 384 x 384 x 2 B x 2 teams = **~0.6 MB**; passability, height ~0.3 MB.
- Unit-def / weapon tables ~0.2 MB; projectile ring buffer ~0.5 MB.
- **The whole hot simulation is ~2 MB: it fits in one core's L2, never mind L3.** Simulation will not be the bottleneck.
- **The bots' Lua is.** In eco_sim the bot callins are 23 s of a 29 s run. Two bots double that. So:
  the core is written for speed, but the budget goes into not slowing the bots (cheap API calls, the per-frame unit snapshot).
- Expected: a 20-min bot-vs-bot game in ~60-90 s on one core, 4 in parallel on this box: ~3-4 games/min, ~10x a real
  single-client game, and it runs in the cloud.

## Fidelity: what is modelled (phase 1) and what is not
Modelled, per unit def, from the engine's own UnitDefs / WeaponDefs:
- **Movement:** max speed, turn rate (coarse), air vs ground; ground units on a coarse passability grid (Full Metal Plate is
  flat: straight lines + grid A* only where blocked). Soft separation so blobs have a size (matters for splash and for
  how many guns reach). No physics, no collisions with buildings beyond footprints.
- **Weapons:** range, reload, burst, damage **per armour class** (BAR's damage tables: default / vtol / commander / ...),
  AoE + edge effectiveness, projectile speed, hitscan/beam vs ballistic vs missile, targets air / ground flags,
  min range, stockpile. **Hit model:** a shot at a moving target misses by (target speed x flight time) against the target's
  radius, plus the weapon's spray / accuracy, so raiders dodge artillery and slow units do not (the BAR trend that matters).
  Shots are delayed damage events (ring buffer), splash hits everything in radius.
- **HP, sight and radar ranges**, per-team LOS + radar grids (blips without type, the engine's seen-in-LOS rule), cloak off.
- **Deaths:** wrecks as features with the def's metal (reclaim / resurrect already exist in eco_sim's builder code).
- **Targeting:** the engine's default auto-target (nearest valid in range, keep target) plus every order the bots give
  (MOVE, FIGHT, ATTACK, PATROL, GUARD, REPAIR, RECLAIM, STOP, ONOFF, priority), as eco_sim's order layer already does.
Not modelled (phase 1): terrain LOS occlusion and hills, projectile physics, shields, EMP/stun, transports, nukes /
anti-nukes, commander D-gun. Each is a later opt-in if a calibration gap points at it.

## How it is written
- **Language:** a C core (`gamesim/core.c`, one file, ~3-4k lines, no dependencies) called from the existing runner through
  **LuaJIT FFI** (checked: lupa's LuaJIT has `ffi` and `package.loadlib`). C because the inner loops (6000 units x
  target search x every frame) are what LuaJIT-with-JIT-off cannot do fast, and FFI keeps the bots' API calls cheap.
  Built with `cc -O2` by `game_sim.py` on first use; Python/Lua stay the glue.
- **Data layout:** struct-of-arrays in C (`float x[N], z[N]...`), units by slot with a free list, a uniform spatial grid
  (256-elmo buckets) rebuilt incrementally for range / cylinder queries, everything iterated in slot order.
- **Determinism:** fixed iteration order, one integer RNG (Park-Miller, like `ecosim/runner.lua`'s), no threads inside a
  game, floats only in a fixed evaluation order, so a seed repeats exactly, as eco_sim does now.
- **Per frame (30/s):** orders -> movement -> every 3 frames target acquisition -> fire / reload -> projectile arrivals
  -> deaths -> every 15 frames LOS / radar grids. The economy and builders stay in `ecosim/world.lua`.
- **Two teams in one runner:** each bot's widgets get their own Lua environment, `Spring.*` and `WG`, as
  `single_client.py`'s shim does for the real engine: own team id, orders only to own units, enemies only through that
  team's LOS / radar (`GetUnitsInCylinder` with `ENEMY_UNITS`, positions of blips fuzzed like the engine).

## Files
- `gamesim/core.c`: units, movement, weapons, LOS, spatial grid.
- `gamesim/core.lua`: the FFI binding.
- `ecosim/world.lua` / `ecosim/spring_api.lua`: unit storage moves behind one interface, so combat units live in C.
  This is the riskiest refactor: every eco_sim order stream must stay byte-identical (`order_check.py`).
- `ecosim/runner.lua`: two-team mode, per-team environments.
- `game_sim.py`: `run --bot1 X --bot2 Y --seeds 1-8`, `sweep`, `compare`; writes the same `result.json` shape as
  `bot_testing.py`, so `bot_score.py` (phi), `match_summary.py`, `find_weakness.py` and `ledger_report.py` read it unchanged.
- `gamesim/defs_dump.lua`: a widget that dumps UnitDefs + WeaponDefs from the real engine, with BAR's tweaks applied, to
  `gamesim/defs.json`.

Reused:
- `ecosim/runner.lua` (sorted pairs, the `--set` overrides) and `ecosim/spring_api.lua`'s API surface.
- eco_sim's builder / extraction / stall physics.
- `metalbot_stats_tracker.lua` and the ledger logger, as extra widgets.
- `combat_arena/referee.lua`'s scenario list.

## Phases
0. **Defs + spike:**
   - Dump the defs with `defs_dump.lua` in one real game on the user's PC (exact values; the repo's unitdef files alone miss BAR's runtime tweaks).
   - A 200-line C prototype: 2 x 100 units duel, called from LuaJIT, timed. Go / no-go on speed.
1. **Combat core + arena calibration:**
   - Run `combat_arena`'s scenarios (duels over budgets and unit pairs) in the sim.
   - Compare with the **4,604 real-engine fights** in `knowledge/combat/arena_results.jsonl`: the winner, the survivors' cost, the fight time.
   - Fit at most 2-3 global factors (hit-model spread, splash efficiency).
   - Target: the same winner in >= 85% of the duels, the survivors' value within ~25%, and the right order of unit strength.
2. **Two-bot games:**
   - Two-team runner, fog, `game_sim.py run`.
   - Gates: eco_sim's numbers unchanged in vacuum mode (`order_check.py`); no Lua errors from CORE_v5 vs CORE_v4.
3. **Full-game calibration:**
   - Play the same pairings as recorded real games: CORE_v5 vs CORE_v4 / DEFENCE_BOT / CORE_ROWS_ECO, results in the user's logs.
   - Compare: winner on phi, army and eco value curves, lost value per minute, first-contact time, commander kills.
   - Target: the same winner in most pairings and the same direction for a change the real games measured.
4. **Use it:**
   - The ablation table (every major flag off, 8+ paired seeds, phi as the metric).
   - Re-run the Park question with an enemy present.

## Verification
- Phase 0: the prototype's speed (frames / s at 6000 units); `defs.json` spot-checked against known units (Pawn, Grunt, Pounder).
- Phase 1: a duel table, sim vs real, per unit pair; agreement % and per-pair error printed by `game_sim.py arena`.
- Phase 2: `python order_check.py check` identical; `python eco_sim.py run` numbers identical; 20 runs of one seed identical.
- Phase 3: a sim vs real report per pairing (phi curves on one chart), committed with the notes in `knowledge/game_sim.md`.

## Open item for the user
- Phase 0's defs dump needs one real game on the Windows PC; I'll write the widget and the command.
  If that's not possible, the fallback is parsing the unitdef files from the BAR GitHub repo, which is less exact.

## Phase 0 results (2026-12-13)
- **Speed prototype** (`gamesim/proto.c` + `gamesim/proto_bench.lua`): a C core called from lupa's LuaJIT through FFI,
  with the JIT off as eco_sim runs.
  - Worst case, 3000 vs 3000 units fighting for a whole game-minute (hp x1000 so nobody dies): **1.42 s per game-minute**
    (0.13 us per unit-frame), identical on a re-run.
  - Real fight (3000 vs 3000 T1 archetypes): 0.89 s for the minute.
  - A bot-style read of every unit's position every 3rd frame through FFI added ~2%.
- **What made it fast:** per-team buckets, so an enemy search never walks its own blob; ring search that stops early;
  re-target only when the target is gone or out of reach. The first version scanned every bucket in 3000 elmos: 22 s/min.
- **Build:** `cc -O2 -shared -fPIC -o gamesim/libproto.so gamesim/proto.c -lm`, then
  `lua.globals().LIB=...; N=3000; FRAMES=1800; HPX=1000` and execute `proto_bench.lua` in a `lupa.luajit21` runtime after `jit.off()`.
- **Defs dump** (`gamesim/defs_dump.lua`): a widget that writes one `[DEFS] {json}` row per arm / cor / leg unit, with
  weapons and per-armour damages as the running engine has them. Copy it to `LuaUI/Widgets` and play any game for a few
  seconds. Then `python gamesim/defs_extract.py <infolog.txt>` writes `gamesim/defs.json`. Not yet run (needs the Windows PC).

## Steps 0-2 results (2026-12-13, Windows PC)
- **Step 0 (determinism):** MetalBot's sorted `pairs`, JIT off, team selectors and `--set` into CFG are in `ecosim/runner.lua` /
  `spring_api.lua`. CORE_v5 seed 6 `--sink`, 20 min: 20 of 20 parallel runs identical. Order baselines:
  `python gamesim/order_check.py save | check` (4 scenarios, `ecosim/_dump/`, git-ignored; saved on this PC).
- **Step 1 (defs):** `gamesim/defs.json` = 475 units from BAR **test-32235** (the dump widget in a 1-min harness game: a scratch bot
  folder = INACTIVE_BOT's `idle.lua` + `defs_dump.lua`, since every `.lua` in a bot folder is loaded and BAR's own widgets are stubbed).
  The arena (2026-11-20) and eco_sim's `ecosim/unitdefs.lua` are **test-31620**: 68 units changed since (Pounder hp 1200 -> 1400,
  speed 58 -> 46, cost 400 -> 320; Tremor hp 3000 -> 5000; Shiva, Goliath, Punisher; both mohos' hp / cost). `defs_arena_overlay.json`
  (`python gamesim/defs_overlay.py`) puts the 31620 values back; `Defs("arena")` uses it. **eco_sim still runs on 31620 numbers.**
- **Step 2 (combat core):** `gamesim/core.c` (MSVC Build Tools 2026 via `gamesim/build.py`; ctypes binding + def loader
  `gamesim/core.py`). `python game_sim.py arena` replays every arena row with the referee's geometry: all 1971 level-1 duels in ~7 s.

| step | duels: winner agreement | strength Spearman | survivors median error |
|---|---|---|---|
| first pass (nearest target, perfect lead, no collisions) | 62.5% (200) | 0.38 | 0.19 |
| + engine lead error (predictSpeedMod U(0,2) mixed by predictBoost) | 68.0% | 0.33 | 0.16 |
| + planes extend past their target (bombers got runs) | 74.0% | - | 0.16 |
| + denser blobs, path collision with friends and foes | 78.3% | 0.74 | 0.12 |
| + muzzle / target heights on the shot path | 78.9% | 0.74 | 0.12 |
| + no firing through friends (user: "Grunts don't shoot if there is a grunt or other unit in front of them"), blocked units move forward / aside | **77.4%** | **0.69** | **0.12** |
| mixed armies (200, never tuned on) | 77.5% | - | 0.18 |

By kind (before the blocking rule): ground v ground 73.5%, air v ground 87%, air v air 94%. Fights the real engine won clearly
(winner kept > 60%) agree 88%; close ones ~60%. Fight times match (median sim/real 1.04).

**What the real fights showed** (from `--detail` and per-unit dps efficiency = damage dealt / (dps x mean alive x secs)):
- Slow shells miss moving targets (Tremor vs Levelers 2.3k damage, vs Rockos 88k): the engine's random lead.
- Damage counted by the referee is everything a side took: 40 Rockos vs 7 aircraft-only AA lost 22 of their own (their rockets
  hit friends that moved into the path). PATH_FF models that for shots in flight.
- Bombers need long passes (the release point is ~370 elmos ahead): they were at 5% of their dps before.
- `beamtime_damage_reduction_multiplier` = 1 / beam frames; spreading beam damage over beamtime made agreement worse (BEAM_SPREAD off).

**Fit:** `python game_sim.py fit` (coordinate descent on alternate rows, scored on the rest): no knob set beats the defaults on the
held-out half (77.6% -> 76.8%), so what is left is mechanism, not tuning.

**Open (target 85%):** most misses are ground fights where cannon units (Pounder, Shiva, Goliath, Thud, Garpike, Raider) beat big
beam / laser / missile units (Termite, Can, Sumo, Sok, Karganeth) and Starbursts in the real engine. Unmodelled candidates: turret
turn / aim time, real pathing round blockers, the crash damage of dying planes, `mygravity` on cannons (not in the dump),
Starburst flight. Level 2 (behaviours) and the eco / static scenarios are not compared yet.

## Step 3: two bots in one game (2026-12-13)
`python game_sim.py run --bot1 A --bot2 B --seeds 1-4 --minutes 20 [--set1 module.KEY=v] [--set2 ...] [--knob NAME=v]`
-> `gamesim/runs/<tag>/s<N>/{team0.log, team1.log, result.json}`. result.json is bot_testing's MatchResult (via
`bot_testing._parse_logs` on the two team logs), so `bot_score.py`, `match_summary.py`, `find_weakness.py` read it; plus a
`game_sim` block (timings, errors, per-team counters). `python gamesim/curves.py <result.json ...>` prints income / army / lost /
eco lost per team at 5-20 min for sim and real results side by side.
- **What runs:** each team gets every `.lua` of its bot folder (as the harness loads them) + the headless stats widget +
  `metalbot_stats_tracker.lua`, in its own environment (`Spring`, `WG`, `VFS`, globals). `ecosim/game_runner.lua`.
- **Who owns what:** `ecosim/world.lua` keeps the economy, builders, buildings, factories and transports (unchanged; guarded
  hooks `W.onNew / onKill / execCombat / onStateCmd / canLoad / isStunned`, nil in eco_sim). The core holds every unit: it moves
  the mobile non-builders (MOVE / FIGHT / PATROL / ATTACK unit or position / GUARD, fire and move states, SET_TARGET), fires
  every weapon (commanders and defences too), applies damage, EMP and death explosions, and keeps per-team LOS / air LOS / radar.
- **Fog:** single_client.py's shim rules, from the core's LOS (enemy only when seen; blip type only if seen in LOS and on radar
  since; blip positions off by up to 48; health etc. in LOS only; resources / commands own-team only).
- **Transports:** world.lua's load / unload; carried units are hidden in the core and move with the transport; cargo dies with
  its transport; an enemy can be lifted only while stunned (kidnap); mass check against transportMass.
- **EMP:** the engine rule (see core.c). Spy self-destruct = `spybombx` (180 radius, 20 s).
- **Not modelled:** wrecks / reclaim fields / resurrection, repair, shields, cloak, jammers, D-gun, nukes, terrain.
- **Gate:** `python gamesim/order_check.py check` identical after every world.lua change (4 eco_sim scenarios).
- **Speed:** a 20-min CORE_v5 v CORE_T1G game ~100 s alone, 4 in parallel ~140 s each; the bots' Lua is ~80% of it.

Bugs found by playing whole games (each fixed): bombers had no attack-ground (bomb_run's points are positions); hold fire
blocked commanded targets; STOP sent idle planes to the (0, 0) corner; the dying unit was gone during UnitDestroyed, so
bomb_run never credited a kill; ground weapons hit aircraft far too well (AIR_HIT 0.5, BADAIR_HIT 0.3 from the arena:
duels 78.3%, mixed 82.0%).

**First pairing, CORE_v5 v CORE_T1G (4 seeds, 20 min):** 1 v5 win, 2 T1G, 1 tie (real games 10 / 11 / 14 / 15: v5 won all).
v5's bomber waves now land (wave 4: 24 bombers killed 1.1k eco + 8.6k army) but mostly on the army they cross, not on eco
(real game 12: 29 bombers, 47.6k eco). Real ground-truth games of this pairing on the current BAR: `gamesim/real/`.

## Step 4: first calibration against real games (2026-12-13, BAR test-32235, close spawns, 20 min)
Real games played on this PC for ground truth (`gamesim/real/*.json`, `bot_testing.py --server single --save-result ...`).
`python gamesim/curves.py` compares the curves; the sim runs with `gamesim/unitdefs_current.lua` (today's BAR).

| pairing | real | sim (4 seeds) | match |
|---|---|---|---|
| CORE_v5 v CORE_T1G | 2 phi ties (252k / 230k, 339k / 328k) | v5 2 (one commander kill), T1G 2 | yes: close in both; income / army / losses in the same ranges |
| CORE_T1G v frozen/CORE_1121 | T1G 1 (445k / 197k), 1 tie | CORE_1121 4 | **no** |

(The November notes had CORE_v5 beating CORE_T1G and CORE_T1G beating CORE_1121 every game; on today's BAR the real games
are closer than that.)  Fog matches: LOS / radar / explored fractions and remembered enemy value at 5 / 10 / 15 min are in the
real games' ranges.

**Where the second pairing parts:** armies at 8:00 are 20-35% bigger in the sim than in the real games, for every bot (eco_sim's
known optimism, ~1.3x), so early raids hit harder: CORE_T1G's eco lost by 12:00 is 3.7-11.4k in the sim vs 0.1-5.1k real, and its
income falls behind (10:00: 194-322 vs 438-470 real; 20:00: 381-805 vs 1438-3008).  Next: calibrate eco_sim's build pace on the
real games' [SNAP] / tracker rows (`eco_sim.py calibrate`), then re-run both pairings; then more pairings (DEFENCE_BOT,
CORE_ROWS_ECO are archived: freeze or restore them first).
