# MetalBot -> bar-bots, and team games (2026-12-09)

User: "move off of a fork and make a general bot repo instead of metal bot and give each a folder", then "do the move ... also see if
you can set up a basic 8v8 / team game set up. It would just be getting 8 commanders in a game with one bot controlling all 8 of them."

## The move

New local repo `..\bar-bots`, a clone of MetalBot `needs-cleanup` (which contains all of `main`). MetalBot itself was not touched.

| Step | Commit |
|---|---|
| drop the `bar_framework` submodule | `Drop the bar_framework submodule ...` |
| `git subtree add --prefix=bar_framework` at ad5b837 (the pinned commit; framework history comes along) | `Fold bar-framework back in ...` |
| `bots/fmp/` (candidates, frozen, stances, machines, tools, blueprints), `bots/fixtures/` (OK / INACTIVE / RAIDER / GROUND_RAIDER), `archive/` dropped, the tools follow `repo_layout` | `Repo layout: ...` |

- **Deployed paths did not change.** A game still sees `LuaUI/Widgets/stances/...`, `blueprints/general/...`, `frozen/<NAME>/...`, so no bot or
  framework Lua changed.  `repo_layout.py` (`DEPLOY_MAP`, `resolve_bot`) and `repo_layout.lua` (`Rel`) say where each deployed folder lives.
- **Who reads it:** eco_sim (`ecosim/spring_api.lua` VFS, `eco_sim.py` bot path), `tests/spring_stub.lua` VFS and `run_tests.py` coverage,
  `bot_testing.py` (`copy_shared_deps`, `copy_frozen`, `--bot1/2`), `deploy.ps1` (new `-Dest` for a dry run), `freeze_bot.py`, `fsm_index.py`,
  `tool_index.py`, `blueprint_index.py`, `behavior_usage.py`, `speed_bench.py`, `agent_harness.py`, `tournament.py`, `eco_bench.py`,
  `eco_scaling.py`.  `candidates/derive_*.py` needed nothing: their root is now `bots/fmp/`, which has `candidates/`, `stances/`, `machines/`.
- **Old commands still work:** `candidates/CORE_v5`, `frozen/CORE_v5_1125`, `INACTIVE_BOT` and bare names (`CORE_v5`) all resolve.
- **Line endings:** the clone came out CRLF (global `core.autocrlf true`); bar-bots sets `core.autocrlf false` so its working tree is LF like
  MetalBot's (the index was LF all along).
- **Branches:** `main` = MetalBot `needs-cleanup` + the move.  MetalBot's other branches are kept as `archive/<name>` (needs-labs,
  needs-nanocols, needs-opener, needs-spine, framework-split, framework-submodule, support-groups-arty-tzar) and `metalbot-main`.
- **Copied, not tracked:** node_modules, stance_editor/, ecosim/_dump (72 MB calibration dumps), the test tracker history, .claude/settings.local.json.
- **Not brought over:** MetalBot's uncommitted `knowledge/plans/known_problems_and_features.md` change and the untracked `spectator_phi/`.

### Checks (all against MetalBot at f9c56da)

| Check | Result |
|---|---|
| eco_sim `ECOSIM_ORDER_DUMP`, 15 min seed 1: CORE_v5, CORE_T1G, _BLITZ, _CLOAK, _HUMAN, _NEEDS, CORE_v5_HUMAN, CORE_v5_NEEDS, frozen CORE_1121, CORE_NEEDS, CORE_v5_1125 | 11 of 11 byte-identical (18k-39k orders each); a rerun of the baseline was identical too, so the dumps are deterministic |
| `tests/run_tests.py --all` | 41 of 41 before and after (+ `test_repo_layout.py`) |
| deploy (dry run into a folder) for CORE_v5, frozen CORE_v5_1125, OK_BOT | same files, same content (MetalBot's tree had LF, the first bar-bots checkout CRLF; identical ignoring CR) |
| `freeze_bot.py candidates/CORE_v5` | identical output |
| fsm / tool / blueprint index | identical to MetalBot's regenerated output (the committed tool / blueprint indexes were stale in both) |
| single-client widget code (shim + CORE_v5 + tracker, 2 teams) | identical (md5 of everything `wrap()` writes) |
| real game, `--server single`, CORE_v5 vs frozen CORE_v5_1125, 8 min | ran clean (CORE_v5 180 m/s, CORE_v5_1125 242 m/s at 7:00) |

## Team games (`bot_testing.py --per-side N`)

The user's design: each side has N teams, and one bot takes all of its side's teams, so it plays as one player that starts with N commanders.

- **Script:** 2N teams, `StartPosType=0` (team t spawns on the map's start t), NullAI on every team, the host a spectator (as in single mode).
  Sides come from `maps/team_maps.json` (else t % 2); teams 0 and 1 are the two bots (the shim, log tags, trackers and stats already run them).
- **Engine probe** (16 teams; `team_probe.py` in the session scratchpad):
  - Spectator `Spring.ShareResources(leader, "units")` does nothing.
  - **What works:** the cheat command `/team d` (the host JOINS team d, 20-50 frames later), select d's units, `ShareResources(leader,
    "units")`, then metal / energy, next donor, `/spectator` at the end. godmode orders still work afterwards.
- **`single_client.MERGE_WIDGET`** does that for every donor: 294-534 frames for 8 v 8 (10-18 s game time), `[MERGE]` rows, then one row
  a minute with each side's commanders alive / moved off their spawn.
- **Two problems found in real games and fixed** (both only in team mode; the shim code sits in `-- [team mode]` blocks that are stripped
  otherwise, so the 2-team shim is byte-identical to before):
  1. While the host sits on a donor team the engine refuses LOS queries for the other allyteam ("Invalid allyTeam"): two stock widgets per
     team were REMOVED and tracker / bot rows errored. Now such a query reads as "not seen" (`SAFE_LOS`).
  2. Orders sent while the host was on a donor team were lost, and the opener waited on them all game (0-1 buildings in 8 minutes). Now the
     bot widgets wait for the merge (`WG.MB_TEAM_MERGED`; GameStart deferred, GameFrame / Update held), so they also start with all N commanders.
  (Tried and dropped: replaying a given unit as UnitCreated + UnitFinished. line_crew took every given commander as THE commander and
  re-laid the line 8 times.)
- **Result** (CORE_v5 mirror, Full Metal Plate, 8 v 8, 8 min): both sides build normally, income 141 / 153 m/s at 7:00 (a 1v1 CORE_v5 had
  180 in the check game). `[MERGE] 8:00 team 0 commanders alive 8, moved off spawn 1`: **the FMP bots use only their home commander; the other
  7 stand at their spawns.**
- **Supreme Isthmus** (the team-mode default map): the merge works the same, but CORE_v5's opener stalled at the home spawns (those games
  ran BEFORE the bots waited for the merge, so lost orders may be part of it; not rerun since).  Cause not found: it is NOT that a mex cannot
  be placed off a metal spot -- `TestBuildOrder` accepts a T1 mex 120 elmos off every Supreme spot (map_spots.py below).  An off-spot mex just
  extracts little.  Either way the FMP economy (mexes anywhere) is the wrong economy there.

## Map metal spots (`map_spots.py`, user: "maps have data built into them where you can build mexes")

BAR already computes them: its "API Resource Spot Finder" (common/upgets/api_resource_spot_finder.lua, a synced gadget + a widget) groups the
map's metal map -- or a map's own `mapconfig/map_metal_layout.lua` -- into spots.  Two ways to read them in game:
- **Game rules params** (set by the synced side "for AI"): `Spring.GetGameRulesParam("mex_count")`, then `mex_x<i>`, `mex_y<i>`, `mex_z<i>`,
  `mex_metal<i>` (the spot's worth: summed metal-map values).  `mex_count` = -1 on a metal map.  Any widget can read these, the shim included.
- **`WG.resource_spot_finder`** (widget side): `metalSpotsList`, `geoSpotsList` (geo spots only here), `isMetalMap`, `GetClosestMexSpot(x, z)`,
  `GetBuildingPositions`, `IsMexPositionValid`.  (In single-client games a bot sees the shim's per-team WG; use the game rules params there.)

`python map_spots.py "<map name>" ...` starts the map headless (~15 s) and writes `maps/spots/<map>.json`:

| Map | Mex spots | Worth (min / median / max) | Geo | Notes |
|---|---|---|---|---|
| Supreme Isthmus v2.1 | 90 (45 on each side, x > z / x < z) | 2298 / 2301 / 4305 | 4 | extractorRadius 90 |
| All That Glitters v2.2.3 | 152 | 1833 / 1837 / 3180 | 2 | 6144 x 10240, extractorRadius 50 |
| Full Metal Plate 1.7 | metal map (`isMetalMap` true, `mex_count` -1) | - | 0 | extractorRadius 24 |
- Per-team unit cap with 16 teams is ~1969 (`Game.maxUnits`), not the modoption's 3000.

## Open

1. **GitHub:** create the new repo (e.g. `SeeingEyeTree/bar-bots`, private if wanted) and push: `git remote add origin <url>`,
   `git push -u origin --all`. Not done: it is outward-facing. MetalBot's `origin` / `upstream` remotes were removed from bar-bots.
2. **TreeServer:** clone bar-bots there (no submodule step any more).
3. **Using N commanders:** the framework has one commander everywhere (`commander_guard`, the opener / `line_crew`'s commander lane, map_model's
   one home). First steps: the extra commanders as builders (assist or their own lane / spine block), then one opener per spawn.
4. **Per-family data roots:** every deployed data folder (stances, machines, tools, blueprints) is FMP's. A second family (normal-map 1v1,
   team games on Supreme) needs `DEPLOY_MAP` per family and the loaders reading a root from the bot's config.
5. **A spot-based economy** for normal maps (and Supreme): see the framework assessment in this session (layers 1-3 carry over, the line /
   nano-column economy does not).
