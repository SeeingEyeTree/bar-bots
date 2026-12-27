# knowledge

Game facts, what has been learned about how BAR is played, and how the bots are built. Dated session logs live in `sessions/`, not here.

## `learning/` -- what we are learning (read this after `game_mechanics.md`)
The project's aim is to learn how BAR / RTS is played (CLAUDE.md, "How we work: learning first").
| File | What |
|---|---|
| `learning/README.md` | the method: one point at a time, the eight-part study (with the abstraction step), which tool answers which part (`/study-point` walks it) |
| `learning/principles.md` | how the game is played -- each principle with its evidence (user / measured / observed / idea) and source |
| `learning/concepts.md` | abstractions that generalise across units, factions and tiers (combat width, reinforcement horizon) -- candidates for the user to review |
| `learning/questions.md` | open questions and hypotheses with a status; the user's points are queued here first |
| `learning/studies/` | one study per point, `<date>_<topic>.md` |

## Reference (top level)
| File | What |
|---|---|
| `game_mechanics.md` | BAR / Spring mechanics the bots rely on (read this first) |
| `bar_play/README.md` | how top human players actually play, measured from engine playback of 41 tournament 1v1s + 20 high-OS 8v8s (Gex data, `replay_study/`): openings, mex control, what predicts winners, fights, raids, T2, 8v8 seat roles, implications for MetalBot |
| `bar_play/unit_control.md` | how top players control the army, from the replays' order streams + estimated positions: MOVE not FIGHT, spacing and kiting at range, when to commit or leave (local force incl. towers), range matchups, army groups, raid routes and targets, 8v8 teammates; what perfect play looks like and the gaps in MetalBot |
| `economy_numbers.md` | measured mex / fusion / Dragon numbers |
| `unit_catalog.json` | every unit's stats (built by `extract_unit_catalog.py`) |
| `framework_api.md` | `bar_framework/` module API |
| `ledgers.md` | the spend / fight / scouting-lead ledgers (`ledger_logger.lua`, `ledger_report.py`) and what each kind of unit is worth (`value_weights.lua`) |
| `scoring.md` | the phi state-value score: why it is built this way, weights, validation log |
| `eco_sim.md` | the fast economy simulator (`eco_sim.py`): how it works, calibration, tuning log |
| `eco_scaling_2026-10-09.md` | the economy scaling bench (`eco_scaling.py`, ECO_BENCH) |
| `lessons_learned.md` | curated insights from agent runs (older entries predate the current harness; see its top) |

## Data
`replay_history.jsonl` (written by `replay_analysis.py`), `strategy_log.jsonl`, `raid_runs/`, `threat_logs/`.

## `bots/` -- how a bot is put together
Arena studies in `combat/`: `combat/sead_2026-11-26.md` (EMP + bomber SEAD vs a flak block: 12x wins with micro, plain FIGHT never; `--set sead`).

Design notes for the bots and framework pieces: **`game_phases_t1.md` (the user's T1 rules: early raid / defend, THE WINDOW -- "most things defended and at least one raid on the other side", ~7-8 min -- then raids with Incisors vs the Brute + rez-bot reclaim contest; the Mariposa rez study; fire rate)**, `supreme_2026-12-10.md` (SUPREME: Supreme Isthmus team bot, 8 commanders, a planner that searches the eco; spawns picked from the map), `unit_types_2026-12-10.md` (unit types + KNN counterparts across factions, order by type; unit_types_editor.html), `core_t1g_air_2026-11-26.md` (T1 raid opener -> T2 air all-in; NC_AIR_PREP, fighter_screen), `goal_system_2026-11-22.md` (tools + the goal-system stub, the arena's tool tests), `v16_2026-10-09.md` (the main bot), `dragon_eco_2026-10-14.md`,
`war_state_2026-12-25.md` (the state every fighting system shares), `scout_rings_2026-10-12.md`, `session_2026-10-12_stance_framework.md` (stances, behaviours, slot spine),
`session_2026-10-13_raid_bot.md` (RAID_BOT), `core_human_2026-10-25.md` (CORE_HUMAN: a person on the army, the logger fix, a read of a game, the Dragon / sink math, the rez lab).

## `plans/` -- open work
**`known_problems_and_features.md` -- the running checklist (2026-11-22 on): known problems, features to implement, things to verify, tooling issues.**
**`unit_control_rebuild.md` -- unit control rebuilt on the maps: what the user has decided so far (started 2026-12-27, nothing built).**
`engine_speed_2026-11-25.md` (what slows a headless game: memory-bound main thread, draw in headless; engine rebuild / draw patch / data layout / replay-fork ideas), `support_and_windows_2026-11-02.md`, `tasks_2026-10-16.md`, `plan_mediator_obs_stances_scenarios_2026-10-16.md`, `frontier_crew_todo.md`.
Fixes are logged in `../tracking_log.md` (problem -> root cause -> the measure that now catches it).

## `sessions/` -- dated logs (history, not reference)
Overnight runs, eco sessions, regression and variance notes, the CLAUDE.md history, the paintkid replay review.
Useful for "what was tried and why", but check the code before trusting a number.
