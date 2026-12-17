# Learning how BAR is played: the method

The project's aim (user 2026-12-16): **learn as much as possible about the mechanics of Beyond All Reason and how RTS is played** -- with
curiosity and no urgency.  The bots are how ideas get tested; a stronger bot follows from understanding, it is not the target.

This folder holds what is learned:

| File | What it holds |
|---|---|
| `README.md` | this method |
| `principles.md` | how the game is played: each principle with its evidence and where it came from |
| `concepts.md` | abstractions that generalise (combat width, reinforcement horizon, ...): definition, measure, limits, status |
| `questions.md` | open questions and hypotheses, with a status; the user's points are queued here first |
| `studies/<date>_<topic>.md` | one study per point, in the eight parts below |

`knowledge/game_mechanics.md` stays the reference for engine / unit facts (ranges, costs, build power, reclaim rates).

## When the user gives a list

The user often gives many observations at once.  Do not answer them as a batch of fixes.

1. Write each point into `questions.md` as its own entry (status `queued`), in the user's words.
2. Take ONE.  Study it (below).  Tell the user what was found, then take the next.
3. Several points can share a cause; say so when the study shows it, rather than assuming it up front.

## The study: eight parts

Write `studies/<date>_<topic>.md` with these headings (part 7 only when it fits).  Each part says where its facts came from (a log row, a tracker field, a replay frame,
the code, the arena).

1. **The point.**  The user's words, verbatim.  The game (result path / replay), the game time, which side.
2. **Game state.**  At that moment, from both sides:
   - *macro*: income, metal / energy bank, army value and composition, tech, build power, who is ahead (phi), map control, what each side has
     scouted, where the fight is in the game's phases (`knowledge/bots/game_phases_t1.md`);
   - *micro*: the units involved, their positions, weapon ranges, speeds, orders, terrain / wrecks, who can see whom.
3. **What happened.**  What our units did, second by second if needed, and what the bot believed -- its log rows ([CK] raid groups,
   [CONTEST] Brutes, [RETREAT], [DEF] / [COV] defence, [FS] fighters, [NEED] production, [FSM] share).
4. **Why it is not optimal.**  The mechanism, twice:
   - in game terms -- the BAR mechanic or tactical fact (e.g. lasers will not fire through friendly units; a group seen 30 s ago may be
     anywhere now; reclaim pays the side that holds the field);
   - in bot terms -- the code path that produced the behaviour, read and checked (not guessed from the symptom).
5. **What more optimal looks like.**  The objective at that moment, and the principle a strong player follows.  Evidence: the user's own
   replays (rebuilt with `replay_logs.py`), the user's explanation, an arena test, or a measured comparison.  If it is not known, say so and
   add a question.
6. **What this teaches about the game.**  The general lesson -- add or update a principle in `principles.md` (with this study as its source)
   and add the new open questions to `questions.md`.
7. **Abstraction (if appropriate).**  Is the finding an instance of something general -- an idea that would hold for Arm and Cortex, T1 to T3,
   any unit, ideally any part of the game?  If so, name it and write it into `concepts.md`: a definition that does not name units, why it
   matters, how it shows, how to measure it, where it might break, status `candidate`.  Aim for the abstraction that covers the most situations;
   a bad one is fine to propose -- the user reviews them, and a rejected concept is kept with its reason.  (user 2026-12-16: "Part of the learning
   is creating generalizations that we can use for any part of the game.")  Example: *combat width* -- fight over the largest front you can
   saturate; more units on a saturated front add bodies, not damage.
8. **Experiment (optional, last).**  Only now a change, framed as a test of the understanding: what is changed, what it is EXPECTED to do,
   how that will be measured -- then what actually happened.  A surprise is a finding, not a failure: write it down.

## Thinking between steps

- Write the expectation before running a tool, a replay or a game; compare after.
- Read the code path end to end before changing it (check names declared later in the file, Lua's 200-local / 60-upvalue limits, `and`
  dropping a second return value -- each of these broke something on 2026-12-16).
- Prefer the measurement that answers the question to the one that is easy to run.  A game result (win / loss) is a weak signal; the
  behaviour at the moment in question is the strong one.
- No gather / stage / wait steps in unit control unless the user asks for one (CLAUDE.md design rule).

## Tools: which one answers which part

| Part | Tool | Notes |
|---|---|---|
| 2 macro | the result's `tracker_timeline` (eco / army / combat / units rows), `match_summary.py`, `bot_score.py` (phi), `tempo.py`, `ledger_report.py` | rows every 30 s per team |
| 2 micro / 3 | `replay_logs.py <demo> --out <dir> --log-teams 0,1` (rebuilds both teams' tracker + bot logs) | one playback at a time (port clash) |
| 3 orders | `replay_logs.py ... --extra order_log.lua` then `order_report.py`; `replay_commands.mjs` for raw packets | how each side gives orders |
| 3 rez / reclaim | `replay_logs.py ... --extra rez_study_log.lua` ([RZ] rows: rez bots' jobs, resurrects, wreck metal by map third, the richest wreck field) | full view |
| 3 builds / kills / D-gun | `replay_logs.py ... --extra replay_study_log.lua` | full view |
| 3 heavy-unit micro | `unit_micro_log.lua` + `unit_micro_report.py` | engage range, pull-backs, repair |
| 4 activity | tracker `afk_frac` / `shoot_frac`, `fire_duty` + `fire_notgt` / `fire_blocked` / `fire_aim`; find_weakness `army_afk` | is the army doing anything |
| 5 micro claims | `combat_arena.py run --set ctl --ctl-a "<modes>" --vs ...` (real-engine fights; control modes and fire duty) | controlled tests of a fighting idea |
| 5 eco claims | `eco_sim.py run / compare` | economy without fighting |
| 4 / 5 a person's play | `replay_analysis.py <demo>` (both teams' engine stats) and the rebuilt logs of the user's own games | the user's replays are in BAR's demos folder, named in UTC |
| weaknesses | `find_weakness.py result.json` (printed after every game) | a flag is a tracked problem coming back |
