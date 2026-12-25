# Shared state (2026-12-25)

User: "go through the different systems and make sure they share state ... Everything is fighting single battles instead of together to accomplish
goals to progress the game ... the outline of what I want is already there it is just not being used."

## What was there
The enemy's side was shared (`enemy_intel`, `threat_map`). Ours was not: `WG.MetalBot` had per-system read-outs (`push`, `goal`, `bomb`, `defence`) that
almost nobody read, and no answer to "what of ours is near here?".

## What each system does now (unit_runtime `SHARED_STATE = true`)
| System | Publishes | Reads |
|---|---|---|
| click_army (raids) | `raid:<id>`: target, place, core value, arrival time | go / turn away / commit / escape / commander dive: core + own units within 2500 behind + friends and towers at the spot + strikes and groups arriving by then. Targets: leans to the goal and to our air strikes; two groups may share a target they only win together. Falls back under our towers |
| heavy_push | `push:<id>` | target cluster leans to the goal and air strikes |
| area_defence | `def:<threat>`, `def_air:<threat>` (Shurikens) | our towers cover up to 60% of a threat's need (fewer units pulled home); defenders go in when the air is on the threat; the line only pushes out on units, not on towers |
| bomb_run / air_wing | `bomb:<i>`, `wing` | points lean to the goal and to where the ground goes |
| raid_response, fighter_screen | `resp:<i>`, `screen` | - |
| goal_system | the goal: softest enemy commander / labs / eco, sticky | - |
| needs/guard | - | towers at the block count before it orders anchors |

`area_defence` still publishes `built` without the towers (and `static` beside it): `defence_interrupts` counts them itself.

## First guesses to tune (`shared_state.lua` CFG)
Air strike worth 0.7 of its value in a ground fight, towers x2.0 their cost, goal pull +30%, strike pull +50%, 12 s arrival window.

## Checked
- `SHARED_STATE` off: eco_sim order streams identical to before for CORE_v5, CORE_T1G, CORE_v5_NEEDS (12 min, seed 1).
- On: 0 Lua errors in eco_sim (14 min). `tests/test_shared_state.lua` replays the user's cases. **No real game yet** (needs BAR).

## Watch in the first real game
- `[OPS]` rows: is `changed:` non-zero, and do groups that went in because of it win (`[DTH]` RAID trade)?
- Everybody piling on one goal: lower `GOAL_W` / `PULL_W`. PUSH_AVOID is kept (raids still score targets near the push x0.5).
- `--server single` games change even with the option off: heavy_push's lab orders and PUSH_AVOID now work there.

## Not wired
Supreme's `spots/army/`, kidnap, spy_bomb, endgame, the support elements.
