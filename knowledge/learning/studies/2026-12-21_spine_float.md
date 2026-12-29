# The metal float from ~10 min (2026-12-21, question #66)

## The point (user, after two CORE_v5_BANDS_UPG mirror games)
> "Clearly the main thing that needs to be fixed is the metal float. Both sides were banking large amounts of metal that is the first thing
> that needs to be fixed"

Games: `game_results/20261221_181034_CORE_v5_BANDS_UPG_vs_CORE_v5_BANDS_UPG` (replay `2026-12-22_02-04-22-759`) and `..._180100_...`
(replay `2026-12-22_01-54-42-979`).  Both end ~15:00 on a commander kill.

## The game state
Team 0, mirror 2 (team 1 and mirror 1 look the same):

| min | income | pull | bank / storage | factories (busy) | BP at labs (useful) | all BP | nanos | lab util |
|---|---|---|---|---|---|---|---|---|
| 9 | 455 | 470 | 2.9k / 11.8k | 8 (6) | 7.4k (6.4k) | 19.7k | 68 | 0.29 |
| 10 | 719 | 603 | 6.2k / 19.4k | 12 (10) | 10.4k (8.6k) | 27.2k | 97 | 0.34 |
| 11 | 1002 | 770 | 20.4k / 24.1k | 12 (11) | 11.6k (8.4k) | 36.5k | 140 | 0.36 |
| 12 | 1300 | 981 | **30.8k / 31.0k** | 15 (14) | 13.3k (8.9k) | 51.5k | 209 | 0.35 |
| 13 | 1689 | 1150 | **40.6k / 40.7k** | 15 (14) | 12.7k (9.1k) | 60.2k | 260 | 0.34 |
| 14 | 2115 | 752 | **48.7k / 48.7k** | 14 (14) | 9.8k (7.2k) | 61.6k | 269 | 0.28 |

- Up to ~10:00 pull keeps up with income.  From 10:00 income doubles in ~3 min while pull stays at 750-1150.
- From 12:00 the bank sits at its storage cap: every metal past the spend is thrown away.
- Energy is not the limit: no energy stall, energy bank near full, energy pull = income.
- The labs are the limit:
  - 12-15 labs between 10 and 14 min;
  - about a third of their possible output (lab util 0.28-0.36);
  - 10-13k of ~60k build power at labs.
  - Most of the nanos are the bands' (eco); the spine had ~50 released at 10:27 ("nanos allowed 50, need 188").

## What the bot did (the spine's [SLOT] rows, team 0)
- From 11:00 the lattice opens a block every 6 s (the GRID float growth, FLOAT_GAP_S), "for a corlab / corvp (no free slot of its tier)".
- A plant is started in each new block within a second, before the block's own nanos stand (BANDS: LAB_MIN_NANOS 0, since 2026-12-15).
- Each plant is built by one con, with no nanos in reach (the new blocks are at the lattice's edge):
  - slot 36: building 11:04, stands 12:26 (82 s);
  - slot 38: 11:10 -> 12:33 (83 s);
  - slot 44: 11:28 -> 13:07 (99 s);
  - slot 48: 11:40 -> 13:16 (96 s).
- Lab jobs at once: 3 at 11:00, 10 at 12:00, 18 at 13:00, 29 at 14:00 ("wants 44 more corvp: jobs 29/123").
- Some standing plants are rebuilt minutes later (slot 48 stood 13:16, building again 13:23): lost to the enemy's raids.

## Why it is not optimal
- The rule "expand, add build power, then add the lab" (user, this session) is broken in the T1 growth itself.  A lab put up by one con
  (95 BP) takes 60 s of build alone, plus the walk.  The same lab with the block's 4 nanos (895 BP) standing takes ~6 s.
- Starting many jobs at once spreads the same few cons thinner: more metal sits half built (the tracker's `slow_builds`: 291 builds over 20 s
  in the vacuum game), and nothing finishes.
- The ~200 band nanos stand far from where the spine grows.  The eco's build power, idle once its frames are done, never reaches the army's labs
  (the STACK point, #49: dual-use build power).
- Not yet checked: what the band nanos do from ~12:00 (the tracker counts them busy: `nano_idle_bp` 0 all game).  eco_sim does not
  reproduce the 80-100 s plants (its plants take ~12 s): its cons do not walk the lattice and nothing raids them.

## What more optimal looks like
- Build power first, then the lab, also in T1 growth: a block's lab waits until the block's nanos stand.  Its nanos are chained to the build
  power already standing (CHAIN), so each goes up in seconds.
- Few jobs, each fully staffed: as many block / lab jobs as there are cons to build them fast (one con per job is the slow case).
- Grow where build power already stands: next to the band nanos while they are idle (the spine is the bands' metal sink), not at the far
  edge of the lattice.

## What this teaches
- The float is a **build-power-placement** problem, not a metal or energy problem.  ~60k BP stood, ~10k of it worked on labs.
- A strong player's rule is "concentrate, then expand": finish what is started with all the build power in reach before starting the next
  thing.  Many parallel half-built labs is the opposite.

## Next (an experiment, expectation first)
1. `LAB_MIN_NANOS` = the block's 4 (a block's lab waits for its nanos) + a cap on block / lab jobs per spine con.  Expected: labs stand
   in ~10 s instead of 80-100 s, ~2x the labs at 13:00, pull within 25% of income to 14:00.
2. The bands' idle nanos: where are they, what are they doing from 12:00 (replay / an order log).
