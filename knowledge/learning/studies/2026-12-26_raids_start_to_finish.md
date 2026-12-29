# Raids from start to finish, and keeping track of theirs (#303)

User: raids are the most important, then what comes next after a fight, and unit tracking: "in the games where I was controlling the early game the enemy bots were not able to get any raids off really but when left to its
own devices it was taking damage and getting slowed down by raids for no reason."  Information and a plan only.

**Data:** five games with the user on the army (mirror, UPG, NEEDS, DEFENCE_BOT, the third Blitz game), five of v5 alone (3 v UPG, 2 v Blitz).  Different opponents and versions: read the size of a gap, not its decimals.
Scripts: `data_2026-12-26_fights/raids.py` (a raid = under half of a side's ground metal within 700 of an enemy building; over after 15 s away or dead), `tracked.py`.

## 1. Their raids on us
| buildings lost with an enemy fighter near, all five games | by 7:00 | 7:00-10:00 |
|---|---|---|
| the user playing | **3** (150 metal, one game) | 68 |
| v5 alone | **25** (2,440 metal, three games) | 94 |

The user's point holds for the early game.  After 7:00 many of these are forward towers in the main fights.
**Not explained yet:** 3:00-7:00 an enemy unit on our half was in sight of ours about as often with the user as with v5 (28-73% v 34-63%), and our nearest tank was not nearer.  So it is not simply "sees them more".

## 2. Our raids of 400+ metal (three Gators or more), 5:30-12:00
| | raids | killed | alive at the end |
|---|---|---|---|
| the user, 5 games | 18, in every game (3-5) | 230 buildings, 56 builders | 11 of 18 |
| v5 v UPG, 3 games | **1** | 7 buildings, 13 builders | 1 |
| v5 v Blitz, 2 games | 6 | 149 buildings, 29 builders | 6 |

- The opening raids (3:00-5:30) are alike: v5 pd1 15 buildings, the user v UPG 15, v NEEDS 25.  After them v5 v UPG sends **single scouts**: pd1, 12 raids after 5:30-10:00, nothing killed, 11 dead or lost.
- Where the user goes in: under 800 metal of their tanks within 1200 in 11 of 18, no lab within 1500 in 9 of 18.
- What it draws: often 2,000-5,000 metal of tanks for a raid of 400-1,800.
(Kills are counted for every raid within 600 of them, so two raids side by side count them twice.)

## 3. What comes next (83 won rounds the user ordered, before 13:00)
30 s later 62% are 300+ further forward, 19% back.  Next order after 4 s (median).  Within 60 s something dies near them in 98%, a building in 54%.
After a lost or even round: 48% forward, 34% back.  v5: not measured (its recordings have no deaths of units).

## Not known
What the user watches early (the camera is recorded, not read yet).  v5 after a won fight.  Which openings were seen and left.
