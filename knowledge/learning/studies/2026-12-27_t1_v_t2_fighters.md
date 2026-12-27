# T1 or T2 fighters, and Arm or Cortex? (#350, user 2026-12-27)

> "Can you do a few more tests of t2 vs t1 figs at higher numbers of equal meq. It is an age old question and I have always been on the t2 side ... I am more interested in how t1 vs t2 figs or a mix scale. I feel like it should be 100% t2 wins but I am not sure." And: "check arm vs cortex figs ... conventional wisdom says cortex figs are better."

**The user's decision (2026-12-27): T2 air once we can afford it; refined the same day: their ground AA decides, little = mostly T1, lots = T2, and always one T2 air lab (#353). What follows is only the duel; "T2 lets you play the map better and that is what matters."**

**Answer: in a straight fight at equal meq, T1 wins at every size from 20 to 300. One T2 is worth about 1.6 T1 and costs 2.34. Cortex is better, clearly at T2, a little at T1.**

520 arena fights, real engine, attack-move on both sides, loose (200 apart) and tight (90 apart), sides swapped.

## Why
| | Valiant (Cor T1) | Nighthawk (Cor T2) | Falcon (Arm T1) | Highwind (Arm T2) |
|---|---|---|---|---|
| health | 156 | 290 | 167 | 370 |
| damage, reload | 125, 0.9 s | 500, 1.0 s | 125, 0.9 s | 750, 1.4 s |
| range / speed | 680 / 298 | 690 / 379 | 680 / 289 | 740 / 358 |
| meq | 439 | 1,026 | 455 | 1,152 |

- A T2 missile kills any fighter in one hit; most of its damage is wasted on a T1 (500 on 156 health).
- A T1 needs 2 hits on a T1 and 3 on a T2. So a T2 kills 2.7x as fast and dies in one hit like the rest: worth sqrt(2.7) = 1.64 T1. The arena says 1.6.
- The price of a T2 in T1: metal 2.0, energy 1.8, build time 3.2, meq 2.34. More than 1.6 on every one.

## Size
| T1 v T2 at equal meq | T1 won | T1 left |
|---|---|---|
| 20 v 9 | 8 of 8 | 50% |
| 50 v 21 | 8 of 8 | 60% |
| 100 v 43 | 8 of 8 | 55% |
| 200 v 86 | 8 of 8 | 46% |
| 300 v 128 | 8 of 8 | 48% |

Expected about 70% left, it was about 50%: T2 does a little better than the sum. Break-even hardly moves with size: 300 T1 are even with about 170 T2 loose, 200 tight; 100 with about 60-67.
At equal METAL (2 to 1) T1 won all 32 as well.

## Mixes (equal meq, 100 and 300 T1 worth)
- Pure T1 beat every mix, by more the more T2 was in it: a quarter of the value in T2 12 of 16 (10% left), half 15 of 16 (20%), three quarters 16 of 16 (33%).
- Every mix beat pure T2 (47 of 48), the one with least T2 by the most. No sign that the two help each other.

## Stealth
Expected it to move the break-even to 1.8-2.0. WRONG: still about 1.6 (64 fights, a radar on each side, off to the side).
- It works: 1,200 out the T1 side saw 0 T2, the T2 side 80-88% of the T1.
- But every fighter sees aircraft at 950 (T2 1,100), more than its range. Head on, nobody gets a free shot.
- The first radar run is thrown away: the radars stood under the fight and saw the T2 themselves.

## Arm v Cortex (equal meq)
- T1: Valiant ahead in 46 of 60, 4-18% left. Same hits to kill; 3% cheaper and a bit faster. Nearly even.
- T2: Nighthawk ahead in 57 of 60, about 35% left. One hit kills on both sides, so the faster reload and the 12% lower price decide; the Highwind's health and range do not.
- T1 beats the Highwind by even more (56-74% left) than the Nighthawk (37-60%).

## Over ground AA (#351)

> "A flak truck 1 shots t1 figs but it takes 2 to kill a t2 fig. That is the difference between being able to fly over a flak truck and get a few shots off ... or instantly dying."

**True.** 1,092 fly-bys in the arena: straight past one AA unit at full speed; 10 = a pack over one / three of them. Seconds from entering its range.
| AA | range | T1 over the top | T2 over the top | T2 passing at 80% of its range | 10 T1 over 1 / 3: left | 10 T2 over 1 / 3: left |
|---|---|---|---|---|---|---|
| Fury (flak truck) | 800 | 1 hit, 0.8 s | 2 hits, 2.0 s | half live | 2.3 / 0.2 | 7.8 / 4.2 |
| Shredder (Arm flak truck) | 775 | 1 hit, 0.8 s | 2 hits, 1.4 s | 83% live | 2.7 / 0 | 7.2 / 3.3 |
| static flak | 850 | 1 hit, 0.7 s | 2 hits, 1.3 s | dies | 0.2 / 0 | 4.5 / 1.2 |
| Manticore | 1,300 | 1 hit, 1.9 s | 2 hits, 2.4 s | lives | 4.8 / 1.3 | 8.8 / 5.7 |
| Eradicator | 1,200 | 1 hit, 2.0 s | 2 hits, 2.1 s | dies | 4.8 / 1.8 | 7.5 / 4.3 |
| SAM | 950 | 2 hits, 1.5 s | 4 hits, 2.7 s | lives | 6.3 / 3.7 | 8.7 / 6.8 |
| Lasher | 700 | 2 hits, 3.7 s | lives, 59% health | lives | 9.0 / 7.3 | 10 / 10 |
| Trasher | 760 | 2 hits, 2.6 s | lives, 9% health | lives | 9.0 / 7.2 | 10 / 9.8 |
| Thistle | 765 | 2 hits, 3.0 s | lives, 33% health | lives | 9.0 / 8.0 | 10 / 8.8 |

- **How far in before it dies, one fighter v a Fury:** T1 about 240, T2 about 760. A fighter shoots 680-690, so to hit aircraft right over the truck it has to go about 110-120 in: a T2 has time to spare, a T1 has under half a second.
- A Highwind lives as long as a Nighthawk or a little less against flak (2 hits both), better against missiles.
- Straight flight, 6 passes a cell. The turn to get out is not in it.

Run: `knowledge/combat/figs_2026-12-27/aa.py`.

## What it does not show
- Head-on fights that both sides take. A T2 is 27% faster and unseen on radar: it can pick its fights, leave them, arrive first. Not tested, and the real case for T2.
- No AA, no micro, everybody present at the start. Unit cap: one for one a T2 is better.
- 4-6 fights a row: 0 or 100% is sure, 25-75% is a coin toss.

Run: `python knowledge/combat/figs_2026-12-27/scale.py run <equal|even|mix|radar|arm1|arm2|armx> <repeat> <out> [engines]`, `... report <out>`. Data beside it.
