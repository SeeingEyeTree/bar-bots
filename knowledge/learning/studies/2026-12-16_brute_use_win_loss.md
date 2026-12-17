# How the Brutes were used in a won and a lost game -- judged by what they did for winning

Games (CORE_v5_NEEDS team 0 vs CORE_T1G, 20 min, close spawns):
- WIN  `game_results/20261216_150037_CORE_v5_NEEDS_vs_CORE_T1G` (phi win), replay `2026-12-16_22-50-06-811_...`
- LOSS `game_results/20261216_144937_CORE_v5_NEEDS_vs_CORE_T1G` (phi loss), replay `2026-12-16_22-37-42-209_...`
Rebuilt with `replay_logs.py <demo> --out <dir> --log-teams "" --extra brute_study_log.lua` ([BS] rows: Brute activity, stuck episodes, wrecks).

## 1. The points (user 2026-12-16)
- "Check 1 game the bot won and how the brutes were used, one game it lost.  Just focus on the brute control for now ... that gives a good way to
  see how wrecks might pile up and the pathing problem.  You might need to redesign a little bit for how real fights go and with constant
  reinforcements to both sides not just starting units and then 1 fight."
- "For the design for real games I think look more at the main objective rather than just how well it trades.  Trading well can be a goal but
  that is to build an army lead and then push with.  How do you use contest units to win the game and how should they act at each step to get
  closer to winning the game."

## 2. The objective, step by step (written before reading the replays)
A game is won by killing the commander or by making the other side unable to keep up (eco, army).  The contest units -- the slow main group plus
its rez bots -- are the bot's way of turning fights into a lasting lead.  What "doing well" means changes with the step:

| step | game state | the contest group's objective | how to tell it is doing it |
|---|---|---|---|
| 0. before the window | raids out, home defended badly or not yet | none yet: do not exist (the units go to raids / defence) | -- |
| 1. the window opens | home covered, a raid on their side | **take the middle and hold it**: a forward position that keeps their army off our expansions and makes the fights happen where *we* keep the wrecks | where the group stands (forward share), whether our eco keeps growing behind it |
| 2. the contest | both sides reinforce all the time | **win the field, not the trade**: fight where it is favourable, but the side that holds the ground after a fight raises / reclaims the wrecks.  Giving ground gives them the wrecks.  Fights convert to metal: our rez / reclaim > theirs | wreck metal we raise or reclaim vs theirs; the group's size growing faster than theirs; the line held, not walking in and out |
| 3. a lead | our army clearly bigger (and their army committed / thinner) | **cash it in**: push to what loses them the game -- forward eco, then production, then the commander -- with the lead counted against what can defend in time (reinforcement horizon) | enemy eco / build power destroyed per minute of push; phi gap growing |
| 4. the lead is gone | critical mass lost | back to step 2 at the middle -- never collapse to the base, never walk into their base without the lead | where it falls back to; how fast it is fighting again |

Things the arena did not have and real games do: constant reinforcements to both sides (a fight never "ends"), wrecks (blocking and worth
metal), a map with objectives (eco, labs, the commander), and an enemy that sometimes holds.  So: the arena's "give ground in an even fight" is a
*micro* result; at the macro level giving ground also gives up the wreck field, which the arena did not count.

## 3. Questions for the two games
1. Where was the group (forward share) at each step, and what was it doing (moving / firing / idle / stuck)?
2. Did it hold the field?  How much time in burst vs regroup vs push, and what did the regroups cost (out of range, walking back)?
3. Did the lead get cashed in -- when did it push, at what, with what result?
4. Wrecks: how much metal piled up around the group, did it block movement (stuck episodes with wrecks nearby)?

## 4. Results
Data: `knowledge/combat/brute_study_2026-12-16/{win,loss}_bs.txt` ([BS] rows), `summarize.py` prints the per-minute table.  "Forward" = share of
the way from our start (0) to theirs (1).  Their army's forward is on the same axis (0 = our start).

| min | WIN: Brutes | fwd | moving / firing / in range | friends within 100 | their army (units, fwd) | LOSS: Brutes | fwd | moving / firing / in range | friends within 100 | their army |
|---|---|---|---|---|---|---|---|---|---|---|
| 9 | 43 | 0.38 | .89 / .20 / .40 | 2.7 | 56, 0.74 | 2 | 0.36 | .78 / .14 / .41 | 0.3 | 84, 0.77 |
| 11 | 98 | 0.41 | .90 / .19 / .39 | 6.4 | 72, 0.67 | 69 | 0.33 | .93 / .06 / .26 | 6.1 | 172, 0.70 |
| 13 | 239 | **0.54** | .86 / .24 / .61 | 11.1 | 72, 0.84 | 203 | **0.35** | .92 / **.02 / .07** | 14.4 | **323**, 0.63 |
| 15 | 241 | 0.52 | .80 / .22 / .53 | 11.5 | 92, 0.80 | 188 | 0.47 | .74 / .26 / .53 | 8.9 | 134, 0.72 |
| 17 | 191 | 0.49 | .80 / .22 / .46 | 9.1 | 100, 0.80 | 171 | 0.33 | .84 / .13 / .33 | 9.7 | **406**, 0.63 |
| 19 | 296 | 0.54 | .76 / .13 / .33 | 12.7 | 63, 0.90 | 270 | 0.24 | .74 / .14 / .24 | 8.3 | **541**, 0.54 |
Army value (tracker): WIN 12:00 45k vs 8k, 20:00 155k vs 10k.  LOSS 12:00 49k vs 26k, 14:00 82k vs 45k, 18:00 60k vs 85k, 20:00 88k vs 118k.

### Against the objectives (section 2)
- **Step 1, take the middle.**  WIN: yes -- the group was at 0.38-0.45 by 9-12 min and at the middle-and-beyond (0.49-0.54) from 13 min.
  LOSS: **no** -- 0.23-0.35 (our side) from 10 to 13 min, with its target (the enemy army at (6508,6046), ~0.56) ~1300 elmos ahead of it for
  four minutes (10:38-14:59).
- **Step 2, win the field.**  WIN: fights happened at the middle (4-18k of wreck metal within 900 of the group at 10-20 min), firing 0.19-0.27,
  in range 0.40-0.61.  LOSS: at 12-13 min **130-203 Brutes were moving 92% of the time and firing 2-11%** -- the burst (10 s) / regroup (5 s)
  cycle ran four times a minute from 11:00 to 14:00 and the line never got into range (in range 0.07 at 13 min).  A guess at the mechanism, to
  check: a 200-unit line cannot form in a 10 s burst, and the 350 step back of each regroup undoes what it gained.  Meanwhile their army sat at
  0.63-0.65 and grew from 172 to 323 units.  This is the arena's open problem -- **attacking an enemy that holds** -- in a real game.
- **Step 3, cash in the lead.**  WIN: the lead was large from ~12 min (army 45k vs 8k), but the group spent 12:40-16:35 on "target army" in the
  middle (63-100 enemy units) and only went for their buildings at 16:35; the game was won on score at 20:00, not by a kill.  **A 5:1 lead
  was not cashed in for ~4 minutes.**  LOSS: the lead at 12-14 min (49-82k vs 26-45k) was never used where it mattered; at 14:59 the group
  went for the enemy BASE (11433,6646) -- 15-16 min it lost a third of its units -- and from 17 min their 400-577 units pushed to 0.54.
- **Step 4, lead gone.**  LOSS: after the base attack the group fell back to 0.24-0.33 (our side) -- not destroyed, but behind 400+ enemy
  units with the clock and their eco on their side (their income ran away, questions.md #4).

### Density, wrecks, pathing
- **The Brute group is a blob in practice:** 6-14 friendly units within 100 elmos of each Brute from 11 min (the arena's spaced lines had ~2-4),
  while its overall spread is ~450-1100 with only 16-26% of the units within 600 of the centre in the win: several dense clumps, not lines.
- **Stuck** (a move order, < 30 elmos in 6 s, > 150 from the goal): 1-10% of samples; episodes 200-280 a minute at 14-19 min in the win.  At the
  moment of getting stuck there were 3-9 wrecks within 90 and **17-24 friends within 100** (win), 0-7.5 wrecks and 12-17 friends (loss).
  Wrecks pile up where the fights are (up to 18.6k metal, 171 wrecks within 900 of the group in the win at 14 min), but the crowd is the
  bigger factor: sticking happens in the packed clumps, and wrecks add to it on the field.  Spacing is the first fix for pathing too.

## 5. What it teaches
- **The Brutes traded well in both games; what decided the games was where the group stood and whether it used its lead.**  Trade is a means
  (user).  In the loss the group never took the middle and never fought the army that was growing in front of it; in the win it held the middle
  but took ~4 minutes to turn a 5:1 lead into an attack on what matters.
- **A standoff is not neutral.**  Two armies that do not fight let the better eco win the clock.  When the enemy holds and their eco is
  growing faster, waiting loses; the contest group has to either take the field or go elsewhere (raid, eco target).
- **Big groups behave differently from arena groups:** a 200-unit group cannot re-form a line every 15 s, and it packs into clumps where units
  get stuck (crowds first, wrecks second).
- New questions (#20-22).

## 6. Toward a redesign
The user corrected the first proposal (2026-12-16): "The way to attack an enemy that holds is to go around ... If you have 2x-3x army value keep
1.5x in front of where they are holding and send the rest to attack somewhere else.  This is part of combat width ... I don't like 'Hold, then
advance a front' -- you push as far up as the enemy will let you ... Holding implies slow, you almost never want to be slow."  Revised:
1. **Always pushing.**  The front advances as far as the enemy lets it, continuously -- no hold-then-advance, no timed burst / regroup.  Inside
   the front the dynamic-concave rules shape the fight (front-following, horns, depth by reach, spacing); a segment that is out-gunned gives a
   little ground, the rest keeps pressing.
2. **Fronts sized to win, not to pile.**  Each front gets what it needs to hold a lead there: ~1.5-2x the enemy value that can reach it in time
   (reinforcement horizon).  Above ~2x, the surplus (and new reinforcements) opens another front -- around the held position or at their eco.
   Either they pull units from the first front (it advances) or the new front meets no real opposition.
3. **A lead is cashed in by opening fronts** against their eco and production, not by chasing their army with everything.
4. **Never the base without the lead in time** (kept from the 48i study).
5. **Spacing for big groups:** ~2 x radius + 10-20 clear, a front as wide as theirs; slots moved off wrecks.
Raiding (the Incisor flank groups) is a separate study (user: "the raiding in this bot is really badly messed up but I want to learn about
raiding a different time"); for now the extra fronts come from the contest units themselves.

## 7. Experiment: FRONTS in a real game
**Change** (opt-in, CORE_v5_NEEDS config): `bar_framework/contest.lua` `FRONTS` -- the contest units are split into fronts (up to 3), each
sized ~1.8x the enemy that can fight it within ~15 s (front 1 keeps at least half); front 1's surplus over that, once >= 2.5k, opens a new
front at an enemy eco cell >= 1800 from the other fronts that the surplus beats 1.5x counting the defence in time.  Every front always moves:
it advances by legs toward its target, and in contact it takes the arena's concave (front-following, horns, back row in reach, 50 apart,
slots off wrecks): engage; press (>= 1.7x: close to 0.4 x range); give ground (< 0.9x: just outside their reach); fall (< 0.5x).  No timed
burst / regroup.  (Also live for the first time: the uncommitted DefenceAt / TARGET_ODDS / HOLD_FRAC changes of the 48i study.)

**Expected (before the game):**
- [CONTEST] "front 2 opened" once the Brute group is well past what its front needs (~10-13 min), aimed at enemy eco away from the main fight;
  a third front later if the lead grows.
- The main group never stops: no burst / regroup rows; forward share >= 0.45 from ~12 min (the loss: 0.23-0.35); firing >= 0.2 and in range
  >= 0.4 once it is in contact (the loss: 0.02-0.11 / 0.07-0.40 at 12-13 min).
- Less crowding: friends within 100 of a Brute ~3-6 (was 6-14), and fewer stuck units (was up to 10%).
- If it works, enemy eco losses rise from the minute front 2 opens.  Risk: the second front walks into their army (the defence-in-time check
  should stop that) or the split leaves front 1 short.
**Measure:** the [CONTEST] rows (fronts opened / closed, states, summaries), the rebuilt replay with `brute_study_log.lua` (forward share, firing,
in range, friends within 100, stuck), the tracker's army / eco rows, [DTH], phi.
**Result, game 1** (`game_results/20261216_205247_CORE_v5_NEEDS_vs_CORE_T1G`, replay `2026-12-17_04-42-44-434_...`): draw on phi; phi led
at 10:00 (30k vs 14k); T1G's income ran away again (3.5k vs 1.76k m/s at 20:00 -- questions.md #4).  CONTEST traded 400k lost / 562k killed.
- **Front 2 opened as designed** (10:07: an eco cell at (8272,4608), defence in time 3.8k, 22 units of front 1's 12k) -- **but it never went
  around**: from 12:32 both fronts reported the SAME enemy near (15.4k at 13:32, 14.2k at 14:32) and grew in lockstep.  The straight way to its
  target ran through the enemy army, and any fresh enemy within ENGAGE_R counted as its fight.  So it fought front 1's fight: two fronts on
  paper, one in the field.  What "go around" needs: a route that bends past the main fight, and a flank front that does not take on the main
  front's enemies.
- **engage <-> press flipped ~75 times** (thresholds 1.7 / 1.36 too close for a ratio that swings with every death and sighting).
- **Front 1 sat on the HOLD_FRAC point** ("hold (5786,6207)", 11:32-14:32) when no target passed TARGET_ODDS -- the "hold" the user does not want.
- Raid code: `click_army.lua:563` (Dist with a nil z) errored twice (9:03, 13:49) -- the raid study's, not this one's.

**Game 2 changes:** flank fronts drop enemies within ENGAGE_R of front 1's core from their own fight (they fight only what is in their way);
their advance aims at a waypoint 2000 beside front 1's fight (on the target's side) whenever the straight way passes within 1600 of it;
hysteresis press 1.7 / leave < 1.25, give < 0.9 / leave >= 1.15, and a state holds >= 3 s (not a fall); front 1 with no target passing advances
on the nearest enemy army cell (contact states decide how far) instead of the hold point.
**Expected:** "front 2 goes around" rows; front 2's enemy-near differs from front 1's; enemy eco losses near front 2's targets; far fewer
state flips (< 20).

Replay rows, game 1 (`knowledge/combat/brute_study_2026-12-16/fronts1_bs.txt`): the micro side worked -- Brutes at 0.41-0.47 of the way
(the old loss 0.23-0.35), firing 0.22-0.27 and in range 0.42-0.53 all game, **friends within 100 of a Brute 3.6-5.5 (was 6-14), stuck 1-2%
(was up to 10%)**.  Spacing removed the clumps and most of the sticking.  The macro side (fronts) failed as described above.

**Result, game 2** (`game_results/20261216_210209_CORE_v5_NEEDS_vs_CORE_T1G`, replay `replays/fronts_game2_cmdr_kill_2026-12-16.sdfz`):
**won by commander kill at 17:05.**  phi led all game (35k vs 17k at 10:00).
- Front 2 opened at 10:40 (eco at (11496,6070), 26 units) and front 3 at 11:30 (eco at (8528,8272), 24 units); both logged "goes around
  front 1's fight" waypoints from 11:01 on -- north and south of the main fight.  Front 3 destroyed its eco cell (15:17), took the next one at
  (11368,7438) (done 16:34) and merged back with 185 units (reinforcements had gone to the front most short of its need).
- **Their income fell from 876 m/s (14:00) to 489 (16:00) while ours rose 902 -> 1326** -- the opposite of the lost games, where their eco
  ran away after 12:00.  CONTEST traded 137k lost / 379k killed by 17:00 (game 1: 400k / 562k over 20 min).
- Not fixed: state changes still frequent (76 logged; the 3 s minimum stops the fast flips, not the frequency).  The raid-code error at
  click_army:563 again (6:10).
- One game: the mechanism behaved as intended and the outcome fits, but one game does not show it wins more often.

## 8. What the experiment teaches
- **Opening fronts works the way the user described:** with the surplus over ~1.8x of what the main fight needs sent around it to the eco,
  their eco was hit, their income halved, and the game ended in a commander kill.  A split that goes straight at its target walks into the
  same fight and is no split at all (game 1): going *around* is the part that matters.
- **Spacing in real games** cut crowding by 2-3x and stuck units by ~5x.
