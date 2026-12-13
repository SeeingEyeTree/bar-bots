# game_sim handoff: read this and continue

You are continuing work on **game_sim**: a stripped-down BAR that plays two bots against each other, fast.
It is built on eco_sim (`ecosim/`, `eco_sim.py`).
- **Plan and phase 0 results:** `knowledge/game_sim.md`. Read it first.
- **Branch:** `claude/game-sim-1797184688` in `SeeingEyeTree/bar-bots`. Keep working there; push when a step is done.
- **Machine:** this file assumes the session now runs on the user's Windows PC, with BAR installed
  (`C:\Users\malco\AppData\Local\Programs\Beyond-All-Reason\data`, `bot_testing.BAR_DATA_DIR`).

## Why (the user's words, 2026-12-13)
> "I think a more unified sim could be made. Just a stripped down version of bar meant to run as fast as possible. Units have
> a lot of extra things but all you would really need is the weapon speed and HP, and vision range. It would not be perfect
> but hopefully close. ... eco sim has been really helpful since games can be run so much faster and it always seems to get
> the right direction at least, it just needs to capture the same trends."

What prompted it:
- eco_sim has no enemy, so it cannot judge army versus eco.
- Example (the MetalBot repo, branch `claude/blissful-darwin-7dy2kk`, `knowledge/bots/core_v5_2026-12-12.md`, "Nano control"
  section): turning off nano parking gives x2.5
  eco in eco_sim, and nothing could say whether that loses the game.
- Real games are slow, noisy, and Windows-only.
- **The bar for success is the same trends as BAR**, not exact numbers.

## Status
- Phase 0 is done and pushed (commit 6e7e4ae):
  - **Speed prototype:** `gamesim/proto.c` + `gamesim/proto_bench.lua`, a C core through LuaJIT FFI, 1.42 s per game-minute at
    3000 vs 3000 units, deterministic.
  - **Defs dump widget:** `gamesim/defs_dump.lua` + `gamesim/defs_extract.py`.
  - The prototype is not the real core: one weapon, no orders.
- **2026-12-13 (Windows PC session): steps 0 and 1 done, step 2 at 77% winner agreement** (target 85%). Results, what the real fights
  showed and the open list: `knowledge/game_sim.md`, "Steps 0-2 results".  Run it: `python game_sim.py arena [--detail] [--unit X]`,
  `python game_sim.py fit`.  Knobs (`--knob NAME=v`) are the G_* enum in `gamesim/core.c`; defaults in `knob0`.
- **Step 3 done (same day):** `python game_sim.py run --bot1 A --bot2 B --seeds 1-4 --minutes 20`; transports and EMP modelled
  (user: "EMP and transports are the only thing that I would say matter"; FMP only).  knowledge/game_sim.md "Step 3".
- **Now: step 4.** Real games of a pairing on this PC (`bot_testing.py --server single --save-result gamesim/real/<x>.json`),
  compared with `python gamesim/curves.py`.  First pairing CORE_v5 v CORE_T1G does not match yet (sim 1-2-1, real v5 won).

## Step 0: port eco_sim's determinism fixes from MetalBot (game_sim depends on them)
bar-bots' `ecosim/` does not have them: its runner has no sorted `pairs` and no `jit.off()`.

Where they are: the MetalBot repo (`C:\Users\malco\OneDrive\Documents\GitHub\MetalBot`), branch
`claude/blissful-darwin-7dy2kk`, commits **b10175c** and **78624af**.
- **Look at them:** `git show b10175c -- ecosim/` and `git show 78624af -- ecosim/`. Notes: MetalBot's `knowledge/eco_sim.md`,
  "Determinism".
- bar-bots' `ecosim/` has diverged, so `git apply` fails: port by hand.

The three pieces:
1. **`ecosim/runner.lua`:**
   - A `pairs` wrapper that walks every table in a fixed sorted order (numbers, then strings, then a stable key for
     tables / functions).
   - `ECOSIM_PAIRS_SHUFFLE` / `_SITE` / `ECOSIM_PAIRS_STATS` test switches, `ECOSIM_STATE_DUMP`, and the `EnvOn()` helper
     ("" and "0" mean off).
   - `jit.off()` unless `ECOSIM_JIT` is set.
   - Before: the per-process string-hash seed, address-hashed keys and JIT float bits made one seed land anywhere in 1.7k-2.5k
     income at 20:00.
2. **`ecosim/spring_api.lua`:** `GetUnitsInCylinder` / `InRectangle` must honour `MY_UNITS` -2, `ALLY_UNITS` -3 and
   `ENEMY_UNITS` -4 (`u.ally ~= myTeam`). Before, every negative value meant all units, so flak trucks targeted our own aircraft.
   **game_sim's fog depends on this.**
3. **`ecosim/runner.lua`:** after the widgets initialize, `--set` overrides for modules that never went through BC.Apply are
   written into `modules[m].CFG`.

Check:
- 20 runs of `python eco_sim.py run --bot bots/fmp/candidates/CORE_v5 --seed 6 --minutes 20 --sink` must give identical numbers.
- Then save an order baseline for step 3: run with `ECOSIM_ORDER_DUMP=<file>` for 4 bots / seeds and keep the files.
- MetalBot's `order_check.py` does this; copy it over if it fits bar-bots' layout.

## Step 1: dump the engine's unit + weapon defs (needs BAR, so do it first on this PC)
1. Copy `gamesim\defs_dump.lua` to `C:\Users\malco\AppData\Local\Programs\Beyond-All-Reason\data\LuaUI\Widgets\`.
2. Run any short game that loads widgets. The easiest is a harness game: it shadows the widget folder, so check that this
   widget survives `shadow_bar_widgets`.
   - Harness game: `python bot_testing.py --bot1 INACTIVE_BOT --bot2 INACTIVE_BOT --server single --end-minutes 1`.
   - Otherwise a normal skirmish from the BAR launcher, a few seconds is enough. The widget dumps at the first game frame and
     removes itself.
3. `python gamesim\defs_extract.py "C:\Users\malco\AppData\Local\Programs\Beyond-All-Reason\data\infolog.txt"`
   - It must print `N units -> gamesim\defs.json`. If it says "incomplete dump", the infolog was overwritten or cut: use the
     match's own infolog (the harness prints its write dir).
4. Spot-check `defs.json` against known units:
   - `corak` (Grunt), `armpw` (Pawn), `cormart` (Pounder), `corstorm` (Rocko): health, speed, weapon range, reload, damages.
   - Cross-check with `knowledge/combat/unit_stats.json`: the arena's per-unit `[ARD]` rows (hp, range, dps_g / dps_a, aoe,
     vel, acc, sight, speed) for 60 units. `dps` must agree with damage(default) x salvo / reload within a few %.
5. Commit `gamesim/defs.json` (or a compact version if it is huge) and push.

## Step 2: phase 1, the real combat core and arena calibration
Write `gamesim/core.c`, grown from `proto.c`; keep its layout: struct-of-arrays, per-team bucket grid, ring search,
slot-order loops, one Park-Miller RNG.
- **Defs:** load from `defs.json` through a small Lua / Python loader into C tables:
  - per unit: hp, speed, turnRate, radius, sight / airSight / radar, canFly + cruiseAltitude, armorType;
  - per weapon: range, reload, salvoSize / salvoDelay, damages[armour], areaOfEffect, edgeEffectiveness, projectilespeed,
    type, sprayAngle / accuracy / movingAccuracy, onlyTargets / badTargets (air vs surface), stockpile.
- **Weapons:** up to ~4 per unit, each with its own reload and target.
  - Damage by the target's armour class, splash with edge falloff: dmg x (1 - d/aoe x (1 - edge)).
  - Hit model: projectiles are delayed impacts. Aim at the target's position, with the engine's lead only for weapons that lead.
    A moving target is missed by its speed x flight time against its radius; add spray.
  - Hitscan / beam: impact the same frame.
  - Air targets only for weapons that can hit air.
- **Movement:** max speed, turn rate (simple heading limit), soft separation between our own units (a blob takes space),
  air ignores terrain. FMP is flat: straight lines.
- **Orders, the subset the bots use:** MOVE, FIGHT (move and engage on the way), ATTACK unit / ground, PATROL, STOP,
  SET_TARGET, GUARD; firestate / movestate defaults.
- **Deaths** leave a wreck feature (the corpse def's metal); eco_sim's builder code reclaims / resurrects them.
- **Calibration harness:** `game_sim.py arena`.
  - Reads `combat_arena.py`'s scenarios (`scenarios()`, same budgets and pairs) and runs each in the core.
  - Level 1 = FIGHT at the enemy. Level 2 needs behaviours, so skip it until step 3.
  - Compare with `knowledge/combat/arena_results.jsonl`: rows with `kind` duel / mixed / eco / static and `level`;
    `a` / `b` sides carry units, alive, cost0 / cost1, hpcost1, dmg_dealt, secs (format in `combat_arena/referee.lua`'s
    header). There are ~1970 level-1 duels.
  - Report: winner agreement, the survivors' cost (`cost1` + `hpcost1`) error, fight time, per unit pair, and the order of unit
    strength (`knowledge/combat/unit_strength.json`).
  - Fit at most 2-3 global factors (spread multiplier, splash efficiency, separation spacing).
  - **Target:** the same winner in >= 85% of level-1 duels, survivors' value within ~25%, the same strength ranking.
- Log the results table in `knowledge/game_sim.md`.

## Step 3: phase 2, two bots in one game
- **Combat units in C.** `ecosim/world.lua` keeps the economy and builders. Combat units' position / hp / orders / weapons
  live in the C core, behind the `Spring.*` calls `ecosim/spring_api.lua` already serves (GetUnitPosition / Health /
  Velocity / Commands / UnitsInCylinder / UnitsInRectangle, GiveOrderToUnit, UnitDestroyed / UnitDamaged / UnitEnteredLos
  callins).
- **Two teams.** `ecosim/runner.lua` gets two teams: per team its own widget environment, `WG` and `Spring` (own team id,
  orders only to own units, enemies only through that team's LOS / radar grid; radar blips by the engine's seen-in-LOS rule).
  `single_client.py`'s docstring describes the real-engine shim this mirrors.
- **Keep:** the sorted-pairs wrapper, JIT off (`ECOSIM_JIT` unset), `--set` overrides.
- **Gate:** eco_sim's vacuum games must not change.
  - The step-0 `ECOSIM_ORDER_DUMP` baselines must be byte-identical after the refactor.
  - `python eco_sim.py run --bot bots/fmp/candidates/CORE_v5 --seed 6 --minutes 20 --sink` must give the same numbers.
  - 20 runs of one seed identical.
- **New entry point:** `game_sim.py run --bot1 A --bot2 B --seeds 1-8 --minutes 20`. It writes the same `result.json` shape as
  `bot_testing.py` (tracker rows from `metalbot_stats_tracker.lua` loaded as a widget per team), so `bot_score.py` (phi, the
  winner), `match_summary.py`, `find_weakness.py` and `ledger_report.py` work unchanged.

## Step 4: phase 3, full-game calibration, then use it
- **Calibrate.** Play pairings that already have real-game results in this repo's notes and logs (CORE_v5 vs CORE_v4,
  DEFENCE_BOT, CORE_ROWS_ECO). Real games can be run on this PC (`bot_testing.py --server single`) to add more.
  - Compare per pairing: the winner on phi, army and eco value curves, value lost per minute, first contact, commander kills.
  - **Target:** the same winner in most pairings, and the same direction for a change the real games measured.
- **Use it:**
  - **Ablation table:** every major opt-in system off, one at a time, 8+ paired seeds, phi as the metric.
  - **The parking question:** re-run "nano parking off" with an enemy present.

## Rules from this work (keep them)
- **Testing:** paired seeds, 8 or more, never one seed. In eco_sim one seed swings 1.9k-2.8k income under order shuffles.
- **Order of work:** run "turn it off" controls before building on top of a system.
- **New behaviour is opt-in, default off;** a flag that is off must give identical orders.
- **Determinism:** the sim must repeat exactly. `pairs` order, the JIT and address-based keys each broke this once
  (`knowledge/eco_sim.md`, "Determinism").
- **Commits** end with the session's Co-Authored-By / Claude-Session lines. No model ids in commits or files.
