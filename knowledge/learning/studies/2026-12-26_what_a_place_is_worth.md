# What a place is worth, and the first ground bot (2026-12-26, #315 #316, after the user watched the maps in game)

## 1. The user's words
> "The control and raid maps look correct."  "I think it works."
> 9:36, third Blitz game: "the raid map sees a good path that I missed, that is correct.  I just handed the units back to the bot and did not see it, the bot just sends them at the labs and the window closes."
> 5:57: "You need to be able to be opportunistic ... strictly speaking they should have gone to the middle, but if I kept them moving they could have been very annoying.  It is a style choice whether or not to send those units to the middle or to try and get a small raid; middle is safer."
> Early the raid map floods: "they don't know where the enemy spawned ... with everything known it makes sense."  Blitz control more ground because they are fast; "the bot just does not know how to use them".
> "Let's do 3, nothing shows what a place is worth, and then just do a ground implementation in a bot."  Air is a big gap, left for later.

## 2. What the bot did at 9:36 (`[EP]` rows of that game)
9:36 "body dive (37 units worth 353): 8 buildings at 8304,5796, theirs known there 170".  That is at their labs.  9:46 the first die, 9:50 "13 armed in sight worth 110", losing one after another.
**Root cause:** `gator_group.lua` weighs a place by who is known there NOW.  Who can be there when the group arrives, and what the labs add on the way, is in no sum.  The raid map is exactly that sum.

## 3. Worth
What dies there while it is open: each building at the project's own price (`value_weights.lua`, the user 2026-10-25: cost + 60 s of income; build power 3 x cost + its throughput), all within 700 of the place, at most what the group can kill in the seconds the place is open to it.  Ranked by that per second spent: the way there + the killing + 10 s.
**Expected, before measuring:** (1) among open ground near known eco, the places the user's raids went to rank high by this (middle rank in the best third), on the old and on the new games; (2) higher than by nearest first, and than by the plain eco price without build power; (3) v5's own raids rank lower than the user's; (4) at 9:36 the best place for the 37 is not the one at the labs.

### The user, while the first measurement ran
> "I would say the best raid targets are always just the edges of where the enemy eco is.  That is where they are going to be building more and generally the softest target."

Two reasons in one: soft (far from the labs and the army) and it stops the next buildings (the cons are there).  Worth by price knows neither: it pulls toward the middle, where the most stands.  **So the edge is tested as its own order against worth, not mixed in by a guess.**
**Expected:** the user's raids go to the outer third of their eco clearly more often than chance (over half of them), and "edge, soonest first" ranks their choices better than worth a second does.

## 4. What the paper says
- **The edge rule holds** (`edges.py`, eco and build power only; first run with towers and radars counted too: nearly the same): 84% of the user's 25 raids went to the outermost third by "widest open side" (chance 33%), 60% to the third furthest from a lab.  All 104 raids of both sides: 70% and 40%.  Part of that is geometry: whoever comes from outside meets an edge first.  The user's edge raids lost 35% of their units, those further in 80% (only 4 raids).  Edge raids did NOT kill more in 60 s; they are cheap, not rich.
- **Worth alone does not explain a choice** (`worth.py`): of the raids that went to open ground (8 of the user's 41) nearest-first ranks the place they took as well as worth a second does (0.08 v 0.09).  Expectation (2) failed.
- **So a place is:** the outer 40% of their buildings, in 500 cells, not within 700 of a lab, open at least 8 s when the group gets there; ranked by what dies a second spent.  `ground_math.lua` `Edges` / `Places`.
- **Where raids really went v that list** (`places_test.py`): with places beside labs allowed, the first choice was right 3 of 3 (user) and 12 of 16 (others) when they went to a listed place; without them none of the user's 3 and 6 of the others' 22 went to one (with something open).  People do raid beside labs.  Left out all the same: the user calls labs the worst target, and v5 loses its groups there.
- **9:36 of the third Blitz game** (`body_doors.py`): from 9:12 to 10:06 the choice is the cluster on the far right, 53 s away and open 20-24 s on arrival: the user's own line.
- **Doors are rare for a middling group:** open 3 of 22 looks v UPG (5:00-12:00), 3 of 13 v Blitz (9:00-13:00).  What the body does when nothing is open is most of the game.

## 5. The bot: `CORE_v5_MAPS`
VECH + `gator_group` `MAPS` (off by default).  Only the Incisor / Brute body, ground only.
1. **A door is open:** go there by the timed way; leave when it shuts; take the next one at once.
2. **None open:** no target on ground the control map gives to them; if none is left, to the ground of ours that is furthest forward (green), always moving on as it grows.
3. Unchanged: fights in sight, their commander and FINISH, Banishers, air, the reinforcement line.
**Expected in one 20-minute game v `CORE_T1G_BLITZ`, before running it:** (a) no error, no slowdown to speak of; (b) the body goes through a door for 1-4 minutes of the 20; (c) no body dies at their labs while something else was open; (d) more of their buildings and cons killed at the edges than v5 usually gets; (e) I do NOT expect a clear win from this alone; risk: "front" stands the body alone at the edge of ground that is only ours if everybody comes.

## 6. Two games v `CORE_T1G_BLITZ` (20 minutes; run as `CORE_v5_BANDS_MAPS`, renamed the same day at the user's word)
| | army 12:00 | army 16:00 | their eco + build power killed by 20:00 | end |
|---|---|---|---|---|
| Game 1 (`154844`) | 26k v 19k | 58k v 15k | 31k | 101k v 38k army, their income 3.6k v our 2.4k |
| Game 2 (`155158`), after the fixes | 30k v 9k | 57k v 5k | 147k | nothing of theirs left |

- **Game 1 found three faults of the first version:** lone buildings in mid-map (by the look of it gun towers) counted as "edge of their eco" (15:00-18:30 went into them); 27 units sent at a wind turbine behind their base, on ground nobody could reach in 60 s; the same place named anew every 5 s.  Fixed: eco and build power only, targets only on ground that is ours, one name.
- **Not a proof:** one game with the fixes; last night VECH beat the same bot in 8 of 10 twelve-minute games.  Game 2 was mostly won by FINISH (from 10:30), not by the raid map.
- Expected v seen: (a) no errors, yes; (b) 1-4 minutes through a door: under 20 s in game 2, about 2 minutes in game 1, much of it at towers; (c) held; (d) (e) cannot be told from this.
- **Game 1 is the lesson for what comes next:** four to one in army at 16:00 and it bought 31k.  Holding ground was not turned into anything.
