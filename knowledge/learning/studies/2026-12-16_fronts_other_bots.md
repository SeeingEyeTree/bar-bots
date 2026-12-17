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
