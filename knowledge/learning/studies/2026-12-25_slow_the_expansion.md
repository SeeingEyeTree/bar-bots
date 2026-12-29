# "I know how to slow down enemy expand and play the map" (user 2026-12-25)
The user (CORE_v5_HUMAN, v5's own macro) against `CORE_v5_BANDS_UPG`, 14:46, replay `2026-12-26_04-12-43-085`; compared with v5 alone against the same bot (one game, ba1). Recorders: `data_2026-12-25_expand/`.

| | User | v5 alone |
|---|---|---|
| Enemy buildings killed to 5:00 (unfinished) | 17 (14) | 3 (2) |
| Enemy buildings killed to 11:00 | 33 | 5 |
| Enemy metal/s at 8:00 / 10:00 | 187 / 276 | 303 / 419 |
| Own metal/s at 8:00 / 10:00 | 309 / 455 | 229 / 432 |
| Constructors lost, whole game: ours / theirs | 4 / 78 (to 14:00) | - |

## 3:00-5:00: the same few units, used differently
- **User:** four scouts by the way round the middle, past the front, to the edge where the enemy is BUILDING next (9100-9300, 6500-6800). Two stay there about 55 s (3:24-4:20) and kill each mex as it is started: 13 buildings and
  2 constructors for 4 scouts' time. One goes on behind the base. Three Gators come on two ways (8100,5700 -> 9200,5500 and 8300,6600), arrive 4:06-4:12, take over from the scouts, then move along the edge (9400,7200 -> 9400,7800).
- **v5:** its scouts arrive just as early (2:57-3:10) but die one by one at a Grunt, the commander, a Grunt and a nano (3:11, 3:13, 3:25, 4:10). Its two Gators drive straight down the middle, stop at 8600,6100 at 4:36 and circle there; they
  kill two Gators and not one building.
- **What it is:** a half-built mex has little health and the constructor has paid the walk. Killing it costs the enemy the mex, the time and the con's trip.

## Later
- 12:00-14:00 the user held 3.3-5.5 separate places on the far side at once (v5 1.0-1.6), and killed 63 buildings and 33 constructors in 12:00-14:00.
- v5's body stood under Shurikens with no answer 33 s in ba1 (34 -> 23, 22 -> 20 units) and 69 s in ba2 against Blitz (8:05-10:16: 21 -> 17, 15 -> 7, 29 -> 24, 24 -> 17); v5 lost both games (#284).

One game each: the kills are facts, the income gap has other causes too.

## For the bot (#294)
1. A scout's post is where the enemy builds NEXT (its last started / unfinished buildings), not its base. It shoots what is unfinished and constructors, and leaves for the next such place when armed units or a nano come in range.
2. The first Gators go round to that place, not down the middle, and move along the edge.
3. Measure: enemy buildings killed to 5:00 (v5 3, user 17).

## What the user added, and what the recordings say
"Part of it was just leading the enemies units around that let the bot gread harder": partly.  (**Wrong reading, corrected below: most of those units held the middle.**)  7:00-9:00 the user had 18-23 units on their side (v5 7) with ~70% of their army within 1,500 of them; but their army stayed by its own base
about as much against v5, and we lost about as many buildings (11, v5 9 to 11:00).  The first cause is the early kills: the user killed nothing from 5:00 to 9:00 and the income gap still grew.  Then 3-5 places at once from 11:00.

## Done: scouts (`scout_post.lua`, early_pair `TOUR.POST`, on in VECH)
Enemy buildings / constructors killed (`data_2026-12-25_expand/kills_by_minute.py`, from the game log, no playback), 12-minute games, one each:

| | v UPG to 5:00 | to 8:00 | v Blitz to 5:00 | to 8:00 | scouts reclaimed to 8:00 (UPG, Blitz) |
|---|---|---|---|---|---|
| Before (2 games each) | 3/0, 7/1 | 5/0, 7/1 | 6/2, 8/1 | 15/2, 8/1 | - |
| Posts, squad still chased | 0/0 | 0/0 | 13/1 | 39/7 | - |
| Posts before the squad's fight | 8/1 | 9/1 | 15/5 | 25/6 | 3, 4 |
| + round the outside to the next edge | 5/1 | 6/1 | 18/5 | 18/5 | 6, 3 |
| + nanos in the dodge | 14/1 | 14/1 | 17/3 | 30/4 | 0, 1 |

Not solved: against UPG nothing is killed from 5:00 to 8:00 in any version.  Part of the kills to 5:00 are the Gators', who lean to where the scouts are at work.

## Correction: 7:00-9:00 was the middle, not raids (user 2026-12-25)
"I was trying to get control of the reclaim and establish the position. If you can control the center you can attack the sides easier." / the raids: "I just lost track of them and did not keep them moving and they died."
"On their side" above means only: nearer to their base than to ours, so a unit just past the middle counted as a raider.  Split by place (`data_2026-12-25_expand/where.py`, average fighting ground units, ours / theirs in the middle third of the way):

| | User, middle | User, within 2,500 of their base | v5 (ba1), middle | v5, near their base |
|---|---|---|---|---|
| 7:00-8:00 | 11 / 4 | 5 | 14 / 12 | 5 |
| 8:00-9:00 | 26 / 6 | 8 | 25 / 31 | 2 |
| 9:00-10:00 | 33 / 11 | 6 | 50 / 13 | 6 |

As many of ours in the middle in both games; the user had it nearly to themself at 8:00-9:00, v5 shared it with 31 of theirs.  One game each.  So the next point is holding the middle and its wrecks, with raids down the sides from there, not "15-20 raiders".
User, same day, after DEFENCE_BOT: air constructors are needed to expand at the exponential rate, but very risky when behind on air.
