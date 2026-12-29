# Tanks that can shoot aircraft, and Wasps against a moving group (#352, 2026-12-27)

> **User:** "Mammoths and cans have passable aa vs t1 at least, do a few engine tests." "Test Jaguar, Turtle, Platypus, Razorback, Karganeth, Demon, and Banisher ... the units that have some aa but are not dedicated for it. The arm ones have it to deal with shuriken mostly."
> "You would need to do wasps as well and measure based on time to kill ... If you see the enemy units 3k out but you don't want to let them get within 1.3k you need enough wasp to kill them in 1.7k of the units' travel time."

Why it came up: I had just taken Mammoths and Cans out of the AA count. Right for Cans flown past, wrong for Mammoths.

## 1. Aircraft flying past
Left of 10 that fly straight over 3 of them (3-4 passes a cell; the Lasher is the yardstick):
| | T1 fighters | T2 fighters | Shurikens | Wasps | Counts as Lashers (T1 AA units) |
|---|---|---|---|---|---|
| Lasher | 7.2 | 10 | 5.8 | 10 | 1 |
| Jaguar | 7.0 | 10 | 7.3 | 10 | 1 |
| Platypus | 7.0 | 10 | 3.0 | 10 | 1 |
| Turtle | 9.7 | 10 | 9.0 | 10 | 0.25 |
| Banisher | 6.7 | 7.3 | 7.7 | 7.7 | 1 |
| Can | 10 | 10 | 9.5 | 10 | 0 (it reaches 275) |
| Mammoth | 8.0 | 10 | 2.0 | 9.5 | 1.5 |
| Razorback | 8.0 | 10 | 0.7 | 10 | 1.5 |
| Karganeth | 2.8 | 4.2 | 0.5 | 7.2 | 3 |
| Demon | 4.3 | 7.0 | 0.7 | 7.0 | 3 |

- **The user is right about both:** Mammoths are real AA against T1, and what the Arm tanks have works on Shurikens (Platypus, Razorback) and hardly on T2.
- T2 fighters may ignore all of them but the Karganeth, the Demon and the Banisher.
- Heavy Laser Tower: next to nothing (T1 fighters 10, Shurikens 9.2). Gators and Brutes: nothing (15 of them).

## 2. Shurikens to stun one
The old rule said 0.9 a tank. That holds for Gators and Brutes, not for these. Fewest that stun the whole group, each unit's own AA counted:
| Platypus | Jaguar | Can | Banisher | Turtle | Mammoth | Razorback | Karganeth | Demon |
|---|---|---|---|---|---|---|---|---|
| 2.5 | 2.5-3 | 4 | 4 | 8 | 10 | 10-11 | 11 | 13-15 |

3 fights a cell and wide steps in the number sent: right to about a quarter. With too few they all die, as before.

## 3. Wasps, by how far the group gets
Group and Wasps start 3,000 apart, the group drives at them and fires. 168 fights.

**All dead after: the flight + 6 s + health / (132 x Wasps).** AA with the group costs 3.25 x Furies^1.4 Wasps more. Off by 1.3 s on average. For "dead before 1,700" the rule was right in 52 of 56 cells; the other 4 needed fewer than it said.

Wasps needed before it is 1,300 from the base (Wasps at the base; seen at 3k tested, 2.5k and 4k by the rule):
| Group | Speed | Seen 2.5k out | **3k** | 4k |
|---|---|---|---|---|
| 20 Blitz | 101 | too late | **too late** | 16 |
| 8 Jaguars | 90 | too late | **30** | 10 |
| 10 Platypuses | 90 | too late | **39** | 13 |
| 15 Gators | 85 | too late | **27** | 8 |
| 12 Brutes | 72 | 110 | **28** | 11 |
| 10 Brutes + 2 Furies | 72 | 125 | **39** | 21 |
| 1 Razorback | 66 | 29 | **10** | 5 |
| 1 Demon | 63 | 38 | **16** | 8 |
| 4 Turtles | 54 | 24 | **12** | 6 |
| 5 Banishers | 54 | 19 | **12** | 8 |
| 1 Karganeth | 45 | 10 | **6** | 4 |
| 6 Cans | 38 | 18 | **11** | 6 |
| 2 Mammoths | 23 | 7 | **5** | 3 |

- **Seeing them 1,000 earlier is worth more than doubling the Wasps:** Brutes 28 -> 11, Gators 27 -> 8.
- **Speed decides, not health.** 2 Mammoths have 2.5x the health of 15 Gators and need a fifth of the Wasps.
- **Nothing from the base stops 20 Blitz seen at 3k.** 40 Wasps let 5 of 20 past 1,700. The Wasps have to be out in front, or something else has to meet the Blitz.
- The Shurikens' way is another: they stop it at once and something else kills it.

## 4. Into the maps
- `ground_math.lua`: `AAW` / `AA_ALSO` / `FURY` (table 1), `STUN` (table 2), `RUN` (section 3). At a tank group W = Wasps in time / needed before it can be 1,300 from our eco, with the seconds.
- **A fault found on the way:** anti-nukes and mines counted as AA (a weapon without a target list has every kind on it, also aircraft), and the Eradicator counted as one T1 unit. Fixed for the maps. The same reading is still in the bots' `air_cover.lua` and `stun_wing.lua` (rebuild list).

## 5. What it does not show
- Aircraft fly straight; tanks have nothing else to shoot at. In a fight a Mammoth may shoot at tanks instead.
- No fighters, no dodging, and the Wasps see everything. The Wasps fly at the group at once.
- Arm's other heavies are not tested; the map guesses their Shurikens from health.

Scripts and data: `knowledge/combat/figs_2026-12-27/` (`aa.py guns`, `wasp_run.py`, `stun_heavy_*.jsonl`); arena option `focus:raid=1,run=1` in `combat_arena/wasp.lua`. A few flights in which nothing spawned are left out.
