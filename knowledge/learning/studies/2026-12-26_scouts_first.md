# Scouts first: see them leave their base (#333, 2026-12-26)

**The point (user, 2026-12-26):** "the macro of the bot is very greedy at the start, it tries to only make units if it needs to and it decides that based on if any units are coming.  I think that is good, we just need to see the units
further out ... instead of making 4 scouts and 2 gators we just open with more scouts ... We just want to see the enemy units move out from their base, and I think with enough scouts and them staying alive just at the edge that gives us
all the information needed ... only make gators at least early if we see we need them."  And: defenders stay between the raid and the base, and defend 1,300 outside it, not inside (next step).

## 1. What the bot did (games 8-12, `see_far.py`, `scout_deaths.py`)
- Opening: 4 scouts, 5 Gators (600 metal), 2 scouts, seen anything or not.  3-4 scouts alive to 6:00, 12-19 by 8:00.
- All of them stood at the newest building to shoot at it (#294), so nobody watched the ways out.
- Raiders that arrived 6:00-8:00, first seen before they were within 1,300 of our eco (median): 45, **14, 18**, 39, 51 s (games 8-12); a trip takes 42-60 s.
- A scout lives 99-165 s (median).  42 deaths before 9:00: 17 to Blitz, 14 to Shurikens (after 7:30), 5 to nanos, 6 others.
- A scout sees 600, a Blitz 350: it can watch one without being seen.

## 2. The change (options off by default; on in `CORE_v5_MAPS`)
- `OPENING_PACK` 10 scouts, no Gators.  `early_pair` `TOUR.WATCH` (`scout_watch.lua`): stations 550 outside their outermost buildings, 1,000 apart, our side first; back off from tanks before they see it.
- `match_first` `MIX.SEE`: 10 scouts kept alive; no tanks while ours are worth 1.2x theirs known (until the T2 lab).

**Expected (one 12-minute game v CORE_T1G_BLITZ):** 8+ scouts alive at 4:00-7:00; raiders of 6:00-8:00 first seen 40+ s before arriving (median) and not later than 25 s for the worst quarter; no tanks before theirs are seen (~4:30),
as many as now by 7:00; more metal made by 5:00.  Risk: fewer of their mexes killed early (the posts killed 14-17 buildings to 5:00), and the first tanks come late.

## 3. Game 13 (won on phi; 12 minutes)
- The list stuck at 6 of 10 scouts from 3:21 to 5:59 (the lab only made cons), and the tank rule waited for the list: **no tank before 6:12**, theirs 5 by 5:00 and 21 by 6:00.
- Scouts alive 3, 5, 5, 7, 10, 10 at 3-8:00; raiders of 6:00-8:00 first seen 45 s before, at 4,422 out (worst quarter 4,019; game 12: 51 s, 4,101, 3,635).  6 of 12 scouts died to nanos.
- Fixes: list of 6 (then `SEE` fills up to 10), watchers keep out of nano reach, `OPENING_PACK.LAB_FROM` 5:00 (a short list started the second lab at 2:50: income at 6:00 94 -> 87 in eco_sim; with the hold 94 -> 122, 6 seeds).

## 4. Defenders stay on the inside (`FLANK.INSIDE`, #332)
The pack stands between where the raid will be in 4 s and our base, at 0.8 of its distance (at most 1,300 out), and moves along with it; only who is nearly in range fights until the raid is at our buildings.
**Expected (game 15, 12 minutes, with the fixes above):** 10 scouts by ~4:30; first tanks within ~20 s of theirs being known (~4:45); income at 7:00 above game 12's 218; raids of 1,500+ have 45%+ of our nearby strength in gun range
(median 48% before, 26% in the bad one) and none costs over 1,000 metal.

## 5. Game 14 (list of 6, nanos avoided; WITHOUT `LAB_FROM` and `INSIDE`; lost on phi, 12 minutes)
- **Seeing:** 7, 10, 10, 9, 12 scouts at 4-8:00; median life 234 s (99-165 before); raiders of 6:00-8:00 first seen **60 s** before (worst quarter 4,089 out).  Best of games 8-14.
- **Tanks:** 0 at 5:00, 14 at 6:00 (theirs 6 and 18; game 13: 0 and 0).
- **Economy:** income 131 at 7:00 against 218-225 in games 12 and 13.  The air lab came at 3:34 instead of ~5:13, then 10 Shurikens at once: what `LAB_FROM` is for, as eco_sim had said.
- **Raid at 8:00:** 30 raiders, three quarters of an army (7,900 of 13,300), 38% of ours nearby in range, 1,800 metal lost.

## 6. Game 15 (all of sections 3-4; won on phi, 69k v 50k; 12 minutes)
| Expected | Happened |
|---|---|
| 10 scouts by ~4:30 | 5 at 4:00, 7 at 5:00, 10 at 6-8:00 |
| tanks ~20 s after theirs are known | 2 by 5:00, 9 by 6:00 (theirs 8, 21) |
| income at 7:00 over 218 | 204 (109 at 5:00, the best yet; 721 at 12:00 v 542) |
| no raid over 1,000 metal | **no**: 8:57, 24 raiders, 1,900 metal |
| 45%+ in range in raids of 1,500+ | 10, 46, 81% |

**Where their raiders die** (`how_far_out.py`, those that came within 1,300 of our eco, 6:00-11:50):
- bot games 8-15: 95-181 from our buildings (median), 47-73% of them got to the buildings; game 15 (INSIDE on) 160 and 69%: **no change**.
- user: BLZ3 930, NEEDS 801, UPG 2,038, second mirror 2,628, and 0-7% got to the buildings; BLZ1 196 and BLZ2 97 (62 and 84%) as in the bot's.

**Root cause** (`when_answered.py`): the raids are seen 20-40 s before, 2,500-3,800 out, and nobody turns toward them until they are 1,000-1,300 from the buildings (8:57: 7 of 24 seen at 40 s, 0 of ours coming until 0 s).
`flank_guard` counts a raider only within RING, or RING_S = 12 s from it.  Now `RING_S` 30, `MEM_S` 45; `LAB_FROM` 5:00 -> 4:21 (the air lab stood at 6:03 instead of 5:19).

**Expected (game 16, 12 minutes):** raiders die 400+ from our buildings (median), under 45% get to them; ours turn toward a raid 20+ s before it is at the ring; no raid over 1,000 metal; the front is not called back more (under 40% of it, home raids 0%).

## 7. Game 16 (raids answered from 30 s out; LOST on phi, 52k v 67k; 12 minutes)
| Expected | Happened |
|---|---|
| raiders die 400+ out, under 45% get to the buildings | **yes**: 442, 39% (138 died, 62 in games 14 and 15) |
| ours turn 20+ s before the ring | partly (8:33: 3,332 of 10,103 at 20 s) |
| no raid over 1,000 metal | **no**: 7:33 cost 3,032 |
| the front is not called back more | **no**, the reason we lost: 193 answers at 6:00-10:59 (games 12 and 15: 36, 48), 132 of them to 1-3 raiders |

**Front share** (`front_share.py`, tanks over 1,300 from our eco): 22% at 9:00 and 10:00, 0% at 11:00; games 12-15 38-58% and 40-64%.  Their army grew to 50k at 10:00 (29-38k before): nobody held it.
**The user keeps half forward from 6:00** (BLZ3 52, 47%; NEEDS 61, 52% at 6:00 and 7:00), the bot 0-42%: raids run into units on their way to the front, 800+ out.  A lead for later.
**Change:** `BIG` 4 (the early answer only for 4+ raiders) and `RATIO` 1.5 (was 2; the user's own number).
**Expected (game 17, 12 minutes):** 60-100 answers; front share 40%+ at 9:00 and 10:00; raiders die 250+ out, under 55% get to the buildings.
