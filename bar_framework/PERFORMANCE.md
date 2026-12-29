# Performance rules for bar_framework (read before adding a module or a feature)

The bot runs in BAR's **Lua 5.1 interpreter** (not LuaJIT), inside the game's frame budget, next to the simulation.

**Why these rules exist.** On 2026-11-25 the unit controller cost **11 ms per sim frame at 15:00** in a real 3,400-unit game. It had
frames up to 400 ms and made 1.1 GB of garbage a minute. The causes were never one big algorithm; each was a small habit repeated
in a dozen modules:
- a linear scan inside a loop;
- a list rebuilt by every caller;
- a planner re-run 4 times a second;
- a table per unit per tick.

Fixing them took the cost to 2.7 ms with the same decisions (`knowledge/tracking_log.md` #7). These rules exist so the next feature
does not bring them back.

## 1. Measure first, and on the right thing

- **The benchmark:** `python speed_bench.py run <demo> --out runs_speed/<tag> --digest`, then `python speed_bench.py report
  runs_speed/<base> runs_speed/<tag>`. It replays a real game in BAR with your code: cost per game-minute, MB allocated, frames over
  16/33/50 ms, and order digests (were the decisions the same?). The demo is named in the script's docstring.
- **eco_sim does not measure this cost.** It runs LuaJIT with no enemy, every engine call there is a table read, and every
  enemy-scaled path is idle. Use it for order checks (two `eco_sim.py run`s with `ECOSIM_ORDER_DUMP=<file>`, diffed), not timing.
- **The profiler:** `[UPROF]` rows list every `NET.Safe` tag with seconds, call count and worst call. `METALBOT_LUAPROF=1` turns it
  on (eco_sim, and `bot_testing.py` games); `speed_bench` turns it on itself.
  - A new subsystem gets its own tag (`S("my_thing", fn, frame)` in `unit_runtime`'s GameFrame).
  - Inside a big module, time its steps with `WG.MetalBotProf` (`area_defence`'s `ad/...` tags, click_army's `ca/...`).
- **Budget** (unit controller, ~300 army units, ~3,000 units on the map):
  - **≤ 2-3 ms per frame** on average;
  - **no single frame over 16 ms**;
  - **< 50 MB of garbage per game-minute**.

  A new feature that adds more than ~0.3 ms per frame at that size needs a reason.

## 2. Use the shared data; never re-derive it

Before writing a loop over units or enemy records, check this list. If what you need is close, **add it to the shared service**,
not a private copy in your module.

| Need | Use | Cost |
|---|---|---|
| Our units, their defs | `UQ.snapshot(team)` (`ids`, `defOf`, `byDef`), `UQ.units_of`, `UQ.structures` | one walk per frame, shared |
| All visible enemies | `UQ.enemies(team, ally)` | one `GetAllUnits` walk per frame |
| Armed enemy records | `EI.ArmedRecords()` | rebuilt once per `EI.Version()` |
| Enemy factories | `EI.FactoryRecords()` | per version |
| Raid targets (eco / factories / builders) | `EI.EcoRecords()`; `EI.RaidTargets(frame)` builds fresh copies | per version |
| Threat at a point | `EI.ThreatAt(frame, x, z, ch)` (armed list only); `safe_route`'s grid (`ThreatAt`, O(1)) when `SAFE_ROUTE` is on | O(armed) / O(1) |
| Enemy unit groups | `EI.Groups(frame, r, maxAge)` (not cached: call it once per tick and pass the result on) | O(n · seeds) |
| Live threat contacts | `TM.Contacts()` | hash, updated on scans and hits |
| Cross-widget state | `WG.MetalBot.*`, `WG_CHANNELS.md` | |

- **The rule from `unit_query.lua` still stands:** no new `Spring.GetTeamUnits` loop for "count / find my units".
- **Read-only.** Shared lists and their records are read-only. If you need to mark something (`t.picked = frame`), copy the one
  record you keep (click_army's `CopyTarget`); never write into the shared one.

## 3. Complexity: no nested scans over units, records or buildings

**The pattern that cost the most:** `for each candidate / bomber / group / target do  <walk every enemy record> end`.
- Enemy records include every building, and BAR bases have hundreds of winds.
- 800 candidates × 2,500 records is 2 million iterations in one call.

**Before writing a search or a loop over units / buildings (2026-12-24, tracking #133: three searches broke these rules and froze late games for 0.3-1.3 s):**
- **Work out the count at late-game size** and put it in the comment: 3,000 units, 1,000+ known enemy buildings, 900 planned cells, 50 scout squads, 80 posted operations. Loops inside loops multiply; over ~20,000 steps in one frame is
  too many in BAR's Lua. A helper that is reused for more units than it was written for gets a new count.
- **Ask what the largest value of every input is.** A search radius taken from "our longest range" is 72,000 once a nuke silo stands; a bank as a share of storage means 2 s for energy and 30 s for metal.
- **"Is this point in one of these circles":** `zone_index.lua`, never a walk over the list.
- **Best of many candidates with a costly check:** score all cheaply, sort, check from the best down, stop at the first that cannot win.
- **After the first long game:** `grep "\[SLOW\]"` (every step over 25 ms logs one, both controllers).

**If a feature seems to need O(n²) or O(n × m) per tick:**
1. **Bucket grid.** Put the points in cells of the query radius, keyed by integer (`math.floor(x / R) * 65536 + math.floor(z / R)`),
   and look at the 3×3 cells around the query. Examples: `bomb_run.PointsNow`, click_army `EnemyArmyCluster` / `SteerValueNear`.
2. **Value fields.** A grid of summed value per cell, rebuilt once per `EI.Version()`, answers "how much is near here" in O(1)
   (`safe_route`'s threat grid).
3. **Subset first.** Iterate only the records that can matter: armed, factories, eco (section 2).
4. **Top-K.** Rank with a cheap score, then run the expensive check (`DefenceInTime`, path checks) on the best K only
   (`FlankTarget`'s `MAX_EVAL`, plus a heap instead of a full sort).
5. **Once per tick, shared.** If several groups need the same derived thing, compute it once per tick (or per version) and pass it
   on. A cache keyed on `frame` does **not** help when the callers run on different frames (`SPREAD_STRIDE` staggers the groups).

**If none of these fit, push back on the feature.** Ask whether a cheaper rule gets most of the result:
- per group, not per unit;
- every 2 s, not every frame;
- the nearest 10, not all.

A feature that is O(n²) in units is a bug at 3,000 units, even if it is fine in a 10-minute test.

## 4. Frequency: run things as rarely as their inputs change

- **Planners run at 1-2 Hz.** Unit-level micro (kites, focus fire) gets its own short period on the behaviour host, not by re-running
  a whole planner. unit_runtime `FAST_REPLAN = false` (CORE_v5) holds the fight re-planning to 2 Hz.
- **Key a cache on what its inputs depend on:**
  - enemy records → `EI.Version()`;
  - own unit list → the snapshot;
  - time-dependent weights (`MobileWeight` fading with age) → the frame.

  Mixing these up gives wrong answers (stale) or no caching at all.
- **Spread the load.** Do not pile new 1 Hz work onto frame 0, where every planner already runs: pick an offset (`frame % 30 == 7`).
- **Long loops** (scoring every target, walking every building) can run over several frames with a cursor.
- **Callins that fire per event must stay O(1).** `UnitDamaged` fires ~100k times a game (124k in a 20-minute game). That means:
  - no scans;
  - no `Spring.Echo`;
  - no table per hit when updating an existing one will do.

## 5. Engine calls and allocation

- **Engine calls.** Every `Spring.*` call crosses from Lua into the engine.
  - Fetch a unit's position once per tick and pass it on; `scout_plan` / `scout_net` `Observe` take `xs`, `zs`.
  - Pass the selector to area queries: `GetUnitsInCylinder(x, z, r, Spring.ENEMY_UNITS)`. Do not filter allegiance in Lua.
  - A 2,500-radius cylinder on our own team near home returns every wind turbine.
  - Put cheap rejects before expensive checks (spy_bomb `Crush`: `Stunned` first).
- **No allocation in hot loops:**
  - no `{x, y, z}` / `{}` / closures per unit per tick;
  - reuse arrays (clear the tail with `for i = #t, n + 1, -1 do t[i] = nil end`);
  - pool records (click_army's focus-fire pool);
  - hoist sort comparators out of loops.
- **Keys are numbers, never strings built per call.** A string key (`x .. ":" .. z`) allocates every time. Memoize a string you must
  build: `MM.SectorKey` does.
- **Prefer a heap or partial selection to `table.sort`** when only the best few are used.

## 6. Logging

- **Every new debug row goes on a `bar_framework/log.lua` channel:**
  `local LOG_X = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("X")`, and `if LOG_X then Spring.Echo(string.format(...)) end`.
  - Check the channel **before** formatting.
  - Put a new debug channel in `log.lua`'s `DEFAULT_OFF` unless a tool reads it.
- **Rows a tool parses stay on.** Say which tool reads them, next to the row.
- **No per-event rows** (per hit, per order, per unit per tick). Count events and write a summary row once a minute.
- **Repeats.** A row that repeats while a decision flip-flops is folded (click_army `[CK]` `FOLD`).
- `python log_volume.py <log>` shows what fills a log. A 20-minute team log should stay under ~2 MB.

## 7. Refactoring without changing decisions

- **The checks:**
  - The eco_sim order dump: run the live bots before and after with `ECOSIM_ORDER_DUMP=<file>` (the sim then uses a fixed `pairs`
    order) and diff the files. This is the strict test. (`order_check.py`, which wrapped it, was removed 2026-11-30.)
  - `speed_bench.py --digest` on the real replay: evidence, not proof. Its digests drift between identical runs from about minute
    14, and any change in how much the Lua allocates can move them. Some code iterates `pairs()` over tables keyed by tables, and
    that order follows memory addresses. A run that matches a baseline run up to a minute decided identically up to it; a later
    difference with no other sign is usually this drift.
- **Floating-point sums depend on order.** When you replace a scan with a subset or a grid, keep the original iteration order:
  - per-version subsets are built in `pairs(seen)` order;
  - grid neighbours are sorted by index before summing.

  That keeps results bit-identical.
- **Ties.** Squared-distance comparisons pick the same winner as `sqrt` comparisons except on near-ties. Check with the digest.
- **Run the suites:** `python tests/run_tests.py --all`, `python tests/check_lua_unbound.py bar_framework`.

## Checklist for a new module or feature

- [ ] Does it loop over units or records? Use the shared data (section 2), never a fresh `GetTeamUnits` / `pairs(EI.Records())` walk.
- [ ] Any loop inside a loop over units, records or targets? Use a grid / field / subset / top-K (section 3), or push back.
- [ ] How often does it run, and does its input change that often? Pick the period and the cache key (section 4).
- [ ] Does it touch a per-event callin? It must stay O(1).
- [ ] Is it tagged in the profiler, and measured with `speed_bench.py` before and after?
- [ ] Are its log rows on a channel, off by default, with no per-event rows?
