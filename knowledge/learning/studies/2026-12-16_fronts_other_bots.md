# Contest fronts against other bots and spawns (questions.md #24-26)

User 2026-12-16: "It pretty cleanly turned an army value lead into a win I would say.  Test different spawns and bots, and check for gaps."
Bot: CORE_v5_NEEDS with contest FRONTS + the two fixes after fronts game 2 (contact only from 8% of the front's value; the commander override).

| game | opponent | spawns | our slot |
|---|---|---|---|
| 3 | CORE_T1G_BLITZ (Blitz divers; tweakdefs/corvp_blitz.lua) | close (3058,6431 / 9230,5857) | 0 |
| 4 | frozen CORE_1121 | corners (2816,1904 / 9472,10384) | 0 |
| 5 | CORE_v5 (stance reference) | close | 1 |
| 6 | CORE_T1G_CLOAK | corners | 1 |

**Expected (before):** fronts open from ~10-12 min whenever the Brute group has a surplus; flank fronts go around and hit eco (their income
falls once a flank front arrives); no front re-forms round a lone unit (state changes far fewer than 76); a commander override row if their
commander is seen near a front.  Gaps to look for: a flank front that meets their army anyway (corner spawns: longer flanks), Blitz dives into
the spread concave (the arena said a blob does as well as a concave against diving Blitz), fronts that close for "no target" and leave units
idle, the slot-1 side (mirrored geometry).
**Measure:** result / phi / weakness flags; [CONTEST] rows (fronts opened / closed / around / commander, state changes); [DTH] CONTEST trade;
both teams' metal income per minute.

Version: all four games run with contact from 15% of the front's value (user: "10 gators is trivial if there are 50+ brutes") and the
attrition / reinforcement / field budget (questions.md #27).  (A first launch of games 3-4 died after 12 s: PowerShell Start-Job children
are killed with the tool's session; relaunched from bash.)

## Results
- **Game 3 vs CORE_T1G_BLITZ** (`game_results/20261216_220252_...`): won on phi (income 1738 vs 1023 at 20:00) -- but **not a test of the
  fronts**: from 8:42 the contest module errored every tick (`contest.lua:824`, my bug: `local x, z, f, uid = EI.Commander and EI.Commander()` --
  `a and f()` keeps only the first value, so the commander override read a nil frame).  Contest trade 3k / 6k.  Rerun as game 3b.
- **Game 4 vs frozen CORE_1121, corner spawns** (`game_results/20261216_220516_...`): won on phi (56k vs 22k at 10:00) but CORE_1121's
  income ran away at the end (4184 vs 2445 m/s at 20:00), and **the contest traded 185k lost for 76k killed** (14-20 min).  CORE_1121 turtled:
  its army stayed home (forward share 0-0.15, 97% in one group, 54k at 16:00).  Fronts 2 (9:16) and 3 (11:11) were opened on eco inside its
  base (defence in time 3.6k / 5.3k when opened -- the home army not yet seen) and **never re-checked**: they walked into the home army.  The
  fronts were also strung out (26-47 of 50-80 units in the core at 10-13 min: long corner-to-corner walks).
  Fix: flank fronts re-check their target's defence in time every 3 s (like front 1) -- dropped and re-picked, or merged.
- **Bugs of the same kind found by searching for the pattern** (all `local a, b = X and f()`): `contest.lua` (commander), `click_army.lua:3342`
  (HOLD_FWD's engage-a-weak-foe -- the `click_army.lua:563 / 1340` errors seen in every game since it was added today; the rule never ran),
  `rez_crew.lua:133` (a hurt rez bot's "heal at home" fallback had no z).  All three fixed.
- **Game 3b vs CORE_T1G_BLITZ** (rerun, no errors; `game_results/20261216_221855_...`): won on phi (income 4808 vs 2984 at 20:00), but phi
  trailed at 10:00 (14.7k vs 23k) and the contest traded only 1.3 (260k / 336k) -- the arena said a spread concave loses its edge against
  fast divers (Blitz), and this fits.  Front 2 opened at 12:37 (flow OK: reinforced 13k/min vs losing 9.3k/min) on eco at their base centre and
  fought on a 10-14k wreck field.  Attrition and reinforcement were both high all game (losing 9-18k/min, reinforced 13-28k/min).
- **Game 5 vs CORE_v5, our bot in slot 1** (`game_results/20261216_221820_...`): **won by commander kill (~19:40).**  Fronts 2 (13:32) and 3
  (17:17) opened only once reinforcements covered the losses; **the commander override fired** from 17:33 ("front 3 goes for the commander:
  42k vs defence in time 3.1k") and fronts 1 and 3 chased the fleeing commander across its base.  CORE_v5's income collapsed (548 vs 2268 at
  18:00).  Contest 328k lost / 590k killed (1.8).
- **Still a gap:** 85-104 state changes per game (the 3 s minimum stops the fast flips; a front still changes state every ~10 s).
- **Game 4b vs frozen CORE_1121, corner spawns** (with the flank re-check; `game_results/20261216_222426_...`): **won by commander kill
  (~13:30)** -- front 2 (opened 11:27 on eco at their corner) went for the commander at 13:17 ("20k vs defence in time 6k").  Contest 18.6k lost /
  40.5k killed (game 4 without the re-check: 185k / 76k).
- **Game 6 vs CORE_T1G_CLOAK, corner spawns, our bot in slot 1** (`game_results/20261216_223515_...`): won on phi (45k vs 28k at 10:00) but
  their income outgrew ours by the end (3345 vs 2000).  **Front churn:** 8 fronts opened, most closed "no target" 1-60 s later, each taking
  half of front 1 (11-61k) on a walk and back.  Cause: opened at 1.5x the defence in time, dropped under the same 1.5x by an estimate that jumps
  as the moving front reveals more (front 3: 2.2x at 10:53, 1.28x at 10:54).  Fix: drop only under 1.1x, and not in the first 20 s.  Rerun 6b.

## Gaps found (so far)
1. `a and f()` keeping one return value -- three places (fixed).  A search for the pattern belongs in the checks (`tests/check_lua_unbound.py`
   does not see it).
2. Flank fronts measured their target once (fixed: re-check, with hysteresis and a grace period).
3. Open / drop on the same threshold -> churn (fixed: 1.5x open, 1.1x drop, 20 s grace).
4. State changes every ~10 s (45-104 per game): not fixed.  A per-front state machine on a noisy ratio; a longer minimum or a smoothed ratio.
5. Blitz divers: the spread fronts traded only 1.3 (the arena predicted it); no rule yet for tightening against fast short-range divers.
6. The enemy's eco still outgrows ours late on corner spawns in some games (game 6, and game 4 before the fix).  User: "Corner spawns have less
   flanks so there is less combat width."
7. Rez bots idle (user).  Simple fix 2026-12-16: the contest's area resurrect went round a fixed point behind the group; with no wreck in it
   the command ended at once and was not re-given -- the bots stood.  Now each rez bot gets an area resurrect on a different wreck cell near
   the main front (best metal / distance), re-given as the cells change.  Not yet seen in a game.

Replays kept for the user's review (2026-12-16): `replays/2026-12-17_06-19-27-440_...` (game 6: front churn, corner spawns, our bot slot 1)
and game 6b's (corners, with the churn fix).  Game 4's replay was deleted by mistake (`replay_cleanup.py keep` deletes everything not named in
that one call; I called it once per replay).

## Polish round (user 2026-12-17: "Work on 4, 6, 7, 9, 11 ... keep the scope small")
- **#7 (lone unit stops a front):** checked in games 3b / 5 / 6b -- the only contact against enemies < 300 was the first lone Brute at 5-7 min
  (a real fight at that size).  Fixed.
- **#6 (front 1 starves after a split):** games 5 and 6b fine; game 3b not (front 2 opened at 12:37; at 13:47 front 1 had 6.1k vs a need of
  12.8k, losing 5.9k/min with 3.8k/min coming in).  Added RECALL: front 1 under 0.8 x its need and losing faster than reinforced -> the quiet
  flank front merges back.
- **#4 (Brutes as defenders / over-chasing; user: "the contest units are only pulled in to defend as a last resort ... make sure area defense
  can get what it needs"):** fronts no longer count enemies behind them (nearer our home by 300) and never target an army cell behind the
  front, unless area defence's margin is under 0.5 (LAST_RESORT); the "advance on the nearest army" fallback (my own, from the fronts games)
  could pick a raid inside our base -- now only cells ahead.  Needs: while area defence is short (margin < 1) and 20 s after, the Incisor part
  of the contest split goes from 20% to 50% (DEF_FRAC) -- the defenders get built.
- **#9 (state changes every ~10 s):** contact reads a smoothed enemy value (moving average, ~2-3 s); minimum time in a state 5 s (was 3).
- **#11 (Blitz divers):** against enemies faster than the front (value-weighted speed > 1.15x ours) there is no "give" (kiting a faster unit
  only gives it free shots) and the concave is tighter (gap 40).
**Expected (games vs CORE_T1G and CORE_T1G_BLITZ, close spawns):** state changes < 30 a game; no front target behind it; [NEED] "defence
short" rows when raids hit and the Incisor share up then; a "recalled to feed front 1" row only when front 1 starves; vs Blitz a better
contest trade than 1.3 and no give state against Blitz.

**Results of the polish round:**
- **vs CORE_T1G_BLITZ** (`game_results/20261217_005737_...`, replay `2026-12-17_08-51-43-582_...`): **won by commander kill (~16:00)**; contest
  83k lost / 179k killed (**2.2**, was 1.3 in game 3b); no "give" state at all against the Blitz; state changes 37; fronts 2-3 opened at
  14:06 / 14:11; front 1 went for the commander from 13:15 and chased it across its base; their income 449 -> 54 (14:00 -> 16:00).
  "[NEED] defence short" twice (8:05, 9:38), Incisors to 50% for ~35-40 s each.
- **vs CORE_T1G** (`game_results/20261217_101749_...`): **no valid result** -- the game took 9.4 h of wall clock (the PC probably slept) and
  stopped at 18:50 game time (winner by unit-count fallback).  Up to 18:50: phi led at 10:00 (37k vs 20k) but T1G's income ran away (1147 vs 651
  at 14:00, 3555 vs 1800 at 18:00); state changes 32; contest 129k / 251k (1.9); **no front opened** -- front 1 never had a surplus: from 12:00
  its need (1.8x the 8-10k of enemy in front of it + 45 s of losses at 6-17k/min) was 13-43k against 8-19k of its own; it fell 71 -> 33 Brutes
  12:00-13:00.  The rules did what they say -- there was no lead to split.  (Not the reclaim-field rule, which I first suspected.)  Our eco
  was low this game (651 at 14:00 vs 902 in fronts game 2): the late eco race (questions.md #4), another system.
- No "recalled to feed front 1" rows (front 1 never starved after a split in these two games).

**Commander override fix** (user 2026-12-17: "I don't think it keeps the units in range to shoot the commander and does not step forward enough
... it should not take 3 minutes to kill a commander"; the Blitz game: commander <-> advance every ~10 s from 13:15 to ~16:00).  Cause: the arc
went round enemy intel's LAST commander position (up to 10 s old) at 0.8 x range; a moving commander was soon elsewhere.  Fix: the live position
while in sight, led 1.5 s by its velocity; the arc 40 inside our range (Brutes 310 -- the base commander's laser reaches 300, its D-gun 262, it
moves at 37.5 vs the Brutes' 72, 3700 hp); keep chasing for 20 s after losing sight.

**vs CORE_T1G rerun** (`game_results/20261217_103406_...`, replay `2026-12-17_18-22-47-281_...`): **draw on end score** (a normal finish this
time); phi led at 10:00 (39.6k vs 15.4k); income level at 20:00 (3841 vs 3681, ours ahead from 16:00); contest 215k / 282k (1.3); front 2
opened 10:02, closed 12:12 (no target); state changes 45; "defence short" 3 times.  The commander was never near a front (override not
exercised) -- the Blitz game is rerun to test it.

**Commander override, measured** (games vs CORE_T1G_BLITZ, 2026-12-17):
- 18:34 replay (live-position fix only): during the override (10:11-10:24) **no Brute within 350 of the commander**, 2-6 within 600 --
  `brute_study_log.lua` K rows (commander distance, added for this).  Killed at 13:20 by one of our Blitz raiders, not the contest.
- 10:50 game (override logs its own distance): 18:30-19:40, 144-199 units "going for" a commander inside its base at 3-5x its defence in
  time, **median 1900-2200 away for 70 s**, 0-5 within 350: the arc slots were behind the escort (7-9k in contact) and nothing fought through.
- Fix "step forward": while the median distance is over range + 200 and enemies are in contact, the front presses through (the dive concave on
  escort + commander, focus fire); within reach, the arc 40 inside range; enter at 1.5x its defence, stay while >= 1.0x.
- **18:51 game: the front went for the commander at 18:27 (163 units, median 1372 away), 6 within 350 at 18:32, and a Brute killed it at
  18:37 -- 10 s from the override to the kill** (was ~3 min, not by the contest).  Replay `2026-12-17_18-51-05-686_...`.

## Closing out a lead (user 2026-12-17, the CORE_T1G draw `20261217_103406`)
User: "very close to winning from 10-12 but it could not close out.  It had control of the reclaim field and was right at the door and had a huge
army value lead but by 13 it lost the reclaim field and its commanding position."  Seen by the user: the first Brute wave stunned (fine: the
air cleared the Shurikens, and Shurikens cost them eco / units); **Pounders made by every lab at once** -> a gap in reinforcements ("a constant
stream of Brutes ... and a trickle of Pounders; every Pounder is army that takes longer to reach the fight"); **over-investment in raids**
("many gators ... it does not matter next to 15k+ metal that is contested").
- **Throw detector** (`find_weakness.py` `throw`): phi every minute; our phi >= 2x theirs at some minute (user: "I mean 2x"), then back under
  1.1x, or still on 5 min later with the lead not grown.  On the draw: 2.27x at 9:00, peak 2.59x at 11:00, 1.04x at 14:00 -> flagged.  Not
  flagged: fronts game 2 (lead grew to 99x, commander kill), 48i (peak 1.92x).
- **Found:** all 183 Pounder orders were guard anchors (`needs/guard.lua`: `lo-need:guard:<n> corlevlr in corvp (ahead of queue)`) -- up to
  3 labs per threat, several threats -> every vehicle plant paused its Brutes for Pounders.  And my DEF_FRAC stopgap was on for most of
  9:00-10:50 (margin 0.77-0.89 counted as "short"): Incisors at 50% of the split.
- **Changes:** guard anchors from one lab at a time in total (TOTAL_LABS 1, GUARD_LABS 1, MAX_ANCHORS 4); DEF_FRAC only when area defence's
  margin < 0.5; the contest publishes its main front's wreck field and the standing raider share drops 20% -> 5% while it is >= 8k
  (`[NEED] reclaim field ... raiders to 5%`).
- **Expected:** Pounders spread out (anchor orders from one lab at a time); more Brutes, fewer Incisors while the field is big; the contest
  holds the field past 12-13 min; no throw flag (or a later / smaller one).

**Result** (`game_results/20261217_112025_...`, replay `2026-12-17_19-16-01-270_...`): **won by commander kill (16:03)**; phi 50.6k vs 12.9k
at 10:00; their income 1005 -> 448 (14:00 -> 16:00); **no throw flag**.
- **Pounder anchor orders: 9** (was 183) -- spread out.  Raider share 5% while the main front stood on >= 8k of wrecks (11:24-12:35,
  13:11-14:14): Brutes 95% of the split.  "Defence short" 3 times (margins 0.42 / 0.10 / 0.48).
- **Still a gap -- the commander override when the commander runs home:** 14:33-16:03 three fronts "went for" it, mostly to its LAST SEEN
  position, median 1800-2400 away, never within 350; it was killed by an Incisor raider.  They closed at ~25 elmo/s (front 1, 15:27-15:47:
  2272 -> 1795) against a Brute speed of 72 and a commander speed of 37.5 -- a guess: pathing through the buildings of its base, or the arc
  re-forming each tick; the replay (14:33-16:03) shows which.  With the commander out of sight the fronts chase a stale point until the 20 s
  window ends.

## How the contest units perform now (user 2026-12-17: "Check how the contest units perform in the actual games and see if there are any clear
gaps left.  Are we shooting as much as we can and completing the objectives?")
Game `20261217_112025` vs CORE_T1G (commander kill 16:03), rebuilt with `brute_study_log.lua` + `ttv_log.lua`
(`knowledge/combat/brute_study_2026-12-16/final_win_bs_ttv.txt`), against the earlier games (12-15 min):

| | old loss | old win | fronts game 1 | this win |
|---|---|---|---|---|
| Brute forward share | 0.33-0.47 | 0.49-0.54 | 0.41-0.47 | **0.66-0.89** (1.09 at 16:00: in their base) |
| firing / in range | 0.02-0.26 / 0.07-0.53 | 0.13-0.24 / 0.44-0.61 | 0.22-0.27 / 0.42-0.53 | 0.11-0.23 / 0.22-0.45 |
| idle | to 0.12 | ~0.01 | ~0.02 | 0.01 |
| friends within 100 | 9-14 | 9-12 | 4-5.5 | **2.1-3.8** |
| stuck | 1-5% | 4-9% | 1-2% | 0-2% |

- **Objectives:** 3 fronts opened (one dropped after 23 s as its target's defence doubled, one finished its eco target at 15:23 and moved
  on, one went for their base eco); front 1 never needed a recall; the lead held (no throw flag); their income halved 14-16 min; the
  commander died at 16:03 (to a raider -- the fronts' chase is the gap below).  Contest trade 2.2 overall, 3.3 in 14-16 min.  Brutes' median
  time to first shot 69 s, kill credit 3.5x their cost.
- **Shooting:** in range the army fires ~50-60% of the time (tracker fire_duty 0.49-0.62).  Blocked shots are gone (0-3%: spacing works).
  The loss is **"aiming"** -- a target, a clear shot, not reloading: 23-35% of in-range time (the arena's Brutes: 11-24%).  Guess, not
  checked: the Brute's slow turret (~45 deg/s) re-aiming after each focus-fire target switch, constant re-orders while moving, and a cannon
  waiting for a firing solution on a moving target.  Test: arena Brutes, sticky focus vs switching and moving vs holding lines, on aim share.
- **Gaps left:** (1) aim share (above); (2) the commander chase when it runs home (closes at ~25 elmo/s, chases a stale last-seen point);
  (3) rez bots (later); (4) contact-state changes ~45 a game (tolerable).  Beyond those the contest does what it is meant to: it pushes as far
  as it is allowed, spreads, splits into fronts on a lead and closes games.
