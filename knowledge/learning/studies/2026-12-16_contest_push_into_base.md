# The Brute contest group pushed into the enemy base and never recovered (t1g_48i)

Game: CORE_v5_NEEDS (team 0) vs CORE_T1G, 20 min, close spawns.  Result `game_results/20261216_155918_CORE_v5_NEEDS_vs_CORE_T1G/result.json`,
replay `2026-12-16_23-48-15-262_Full Metal Plate 1.7_2026.09.03.sdfz` (BAR demos folder, UTC name).  Lost: by 20:00 our side had no army and no eco (eco lost 175k).
This study was written after the fact as the first example of the method; the experiment in part 7 has not been run yet.

## 1. The point
Not a point the user raised -- it came out of reading why 48i was lost so badly right after three commander kills in a row.  The user's related
notes: "the brutes mainly want to create and fight over reclaim fields"; "do this until 2x local advantage and then push further until critical
mass is lost".

## 2. Game state (7:39-11:39)
- **Macro.**  Income about level: 8:00 225 vs 239, 10:00 384 vs 438.  Army ours / theirs: 8:00 11.8k / 4.4k, 10:00 14.5k / 15.9k, 12:00 20.8k /
  34.6k.  The contest started at 6:48 (window rule: defended 20 s, one raid out).  Our comp at 8:00: 33 Brutes, 26 Incisors; theirs 21 Incisors,
  17 Rascals, 11 Shurikens.  (tracker rows)
- **Micro.**  The contest group at 7:39: 17 Brutes (4.3k), "push" state, target a building group at (9129,5990) -- the centre of the enemy base;
  "enemy near 0".  At 8:39: 33 units, enemy near 2.5k.  At 9:39-10:39: fighting an army in the middle at ~(6800,5950).  ([CONTEST] summary rows)

## 3. What happened
- 7:39-8:39 the group walked at the enemy base with nothing near it.  9:00-11:00 it fought their army (which had come together) and lost 28.2k
  for 16.8k killed ([DTH] CONTEST row at 11:00).  From 11:39 to the end it was in "fall" with 1-11 units.
- New Brutes did not rebuild it: born next to our eco, they were borrowed by area_defence (COVER held 46-125 units 12:00-20:00, and traded
  187k lost for 137k killed).
- Their army passed ours at 10:00 and attacked our base for the rest of the game: our buildings lost 298k ([DTH] "none:static").

## 4. Why it is not optimal
- **Game terms.**  A group that walks into the enemy base meets the enemy's whole army plus its static defences -- everything there can reinforce
  in seconds.  "Nothing near it" at the start of the walk says nothing about what will be near it on arrival.
- **Bot terms.**  `contest.lua` judged a target by the threat AT the spot right now (`GroundThreat` / `EI.ThreatAt`) and entered "push" when the
  local enemy near the group was under half its value -- 0 enemies near counts as an advantage.  With no target that passed, the fallback was
  the enemy start position.  click_army's raid groups already avoid this with a defence-in-time estimate (`DefenceInTime`: every known enemy
  that can reach the spot before the group finishes); the contest group did not use one.  Separately, defence/army.lua's pool takes any unclaimed
  combat unit near the eco, so new Brutes were borrowed before the contest module claimed them.

## 5. What more optimal looks like
- The contest group's job is to create and hold reclaim by fighting where it can win -- the middle, the enemy's forward units, an exposed
  expansion -- and grow (rez + reinforcements) until it can take more.  It goes into the base when it beats what can defend the base in time,
  not when the road there is empty.  (user's principle: fight, pull back, fight again; push at 2x local; stop when critical mass is lost)
- Evidence: the raid groups' behaviour after defence-in-time + seen-only turn-backs (t1g_48e / 48f / 48g: commander kills, AFK 0.04-0.18).

## 6. What this teaches
- "Local advantage" must include who can arrive before the fight is over, not only who is there now (principle added under *Using the army*).
- A group's fallback when nothing passes should be a holding position that keeps it in the game (near the middle), not the enemy start.
- New questions: how big must a contest group be before it should leave the middle?  Should the base be defended by Incisors only?

## 7. Abstraction
- *Reinforcement horizon* (`concepts.md`, candidate): a local advantage counts everything that can arrive before the fight is decided, not what
  stands there now.

## 8. Experiment (not run yet)
- **Change** (uncommitted, 2026-12-16): contest targets need the group's value >= 1.2x the defence in time (`DefenceAt`: units seen in the last
  30 s that can close to range within the travel time + 15 s, statics x2); the current target is re-checked every 3 s and dropped if it fails;
  the fallback holds 0.45 of the way; area_defence `SKIP_EXCLUDED` leaves the contest units alone.
- **Expected:** no contest push into the enemy base before the group beats the base's defence in time; the group stays in the middle and grows
  through 8-12 min; [CONTEST] "target ... dropped" rows when the enemy army converges; COVER holds no Brutes.
- **Measure:** the [CONTEST] rows and summaries, the [DTH] CONTEST trade, the contest unit count over time, COVER's composition.
- **Result:** -- (to fill in after the game)
