# The air map and the trust map (#340, #341, 2026-12-26)

**The point (user, on game 17):** the ground army knows nothing of the air army; "from our view it all looks fine but if you do front from all view it is very bad"; "let's just try and make the maps the best they can be for the rebuild. We need an air map before that can be done, and how much we can trust our map."

**The Air map was rebuilt on 2026-12-27: it shows fighters and lab time, not Shurikens. See "Air control is fighters and lab time" and "Air fights are fast" below; the "Air map" section is the old one, still used inside the control map.**

No bot uses either map yet. In BAR: the **Air** and **Trust** buttons of Ground Maps. Picture: `data_2026-12-26_clock/maps/air_trust_game17.png`.

## Game 17, 5:45 to 6:36: what was there, what we knew

- **Air:** we had 10 Shurikens and 2-4 fighters. They had no aircraft and no AA.
- **6:00:** the Air map says 10 Shurikens can be at each of their three groups within 20 s; 4 or 5 would stop each one alone. The bot did nothing with them.
- **6:12, control:** ground alone is about even in the middle. With the air counted, ours nearly up to their buildings.
- **6:18, trust:** 26% of their army in sight, 47% lost, 27% never seen (a guess).
- **South group:** lost 6 s, shown at 56%, and it was there.
- **North group:** lost 33 s. The purple area holds it, but only at about 10% a place, spread over a quarter of the map. **A weak answer:** the map says "somewhere north", not where, and 10% is under the 35% needed to mark the other maps.
- **Front:** at 6:12 and 6:18 it said shut, also with unseen raids counted. At 6:36 the south was open, because our front had gone north. So the trust map did not fix this case; the front moving off its place did the harm.

## Air map

- A Shuriken stops about one tank; each T1 AA unit within 900 costs 2.5 Shurikens; more fighters on their side cut what gets through. "Needed" has a quarter to spare.
- Each square counts the air that can be there in 20 s. A Shuriken that gets through counts as 200 metal in the control map.

| 1,763 fights (880 not used for tuning) | Ground alone | With air |
|---|---|---|
| who loses less (0.5 = coin flip) | 0.69 | 0.79-0.83 |
| who has more army left | 0.84 | 0.87-0.88 |

- Ground about even: we had more left in 62% when our air was worth 1k+ more, 44% when equal, 20% when theirs was.
- The air we *know* of tells nearly as much as the true air.

## Trust map

- Unseen tanks drive on, may turn, tend toward our base, and are wiped from any square we can see. Purple = chance that a raid (about 1,000 strength) hides within 700.
- **How much of their army is seen (36 games):** the user 41-75%, the bots 34-53%. An earlier 20-35% was a bug in my reader.

| Says | 3% | 7% | 14% | 27% | 42% | 60% | 87% |
|---|---|---|---|---|---|---|---|
| Is (the bot's own code) | 5% | 9% | 18% | 32% | 48% | 61% | 79% |

- Ranks places with a hidden raid above places without: 0.98. On our own half 0.99; "where we last saw them" 0.80.
- **"How long since we looked here" is worse than a coin flip (0.2-0.4).** The places not looked at longest are corners nobody goes to.
- **One lost tank, chance it is in the 10 best squares:** 84% after 9 s, 65% after 15 s, 36% after 30 s, 25% after 60 s. After half a minute only looking again helps.
- About half of the lost tanks went on outward; 12-20% went home.

**Front with unseen raids counted (468 moments):** "safe" when it was not 13% -> 9%; false alarms 4% -> 8% (marks at 35%).

## The user on the trust map

"The purple is where I would look", first the part nearest to what we care about: a group that goes forward takes a valuable spot, one that goes back loses map control. So look at chance x what it would cost us there, not chance alone (#342).

## Later air: the user's mirror (2026-12-25 23:40)

`maps/air_mirror_1312_1445_1627.png`. Both sides have T2 fighters and AA.
- 16:27: at their main group the map said 45 Shurikens there, 86 needed. In the 15 s from 16:30 the user lost 40 Shurikens for 1. The true need was 185: we knew of 39 of their 57 AA.
- One moment, not a test. Scripts: `air_games.py` (aircraft by type), `air_fights.py` (when aircraft died).

## Confidence for the air (#346, 2026-12-27, the same mirror)

**The point (user):** "Make sure there is some kind of confidence for the air as well." At 14:22 the bot's view said it could contest the air; "that would never happen". The trick: count the fighters when you see them, take off what you killed, see how many were added by the next look. "Only add that if it does not make things worse."

**What the map got wrong at 14:21:** the bot knew of 32 of 53 fighters, 4 of 33 Shurikens, 19 of 46 AA.

**The counting trick, 36 games (half not used for the numbers), average miss:**
| | Seen in the last 60 s (before) | Never forget | + what they add |
|---|---|---|---|
| fighters | 2.2 | 2.0 | **1.9** (under half the truth 8% -> 4%) |
| Shurikens | 2.2 | **2.0** | 2.4 |
| AA | 4.7 | 4.2 | **2.8**, fitted (under half the truth 26% -> 8%) |

- Put into the colours it only moves the mistakes: wrongly "ours" 3.0% -> 2.2%, wrongly "theirs" 1.4% -> 2.2%. So the colours stay on what is known (now for 5 minutes, not 60 s) and the guess is the confidence.
- **At most** = known, a little more, and what they added since (`air_count.lua`). True in 86-87%.
- **Purple line** = at that most the square would change colour. Squares called ours: wrong 1.2% when sure, 24% when not (23% of them are unsure).
- At 14:21 "at most" was still short (12 Shurikens of 33, 40 fighters of 53), but the area is marked unsure. A scout for a count is still the real answer.
- Picture: `maps/air_unsure_mirror.png`.

**7:53, "is it the labs?"** No. The map counts no labs. Blue is where our *Shurikens* can work, not who owns the air: 11 v 4 there; 4 fighters v 7 cut our 11 to about 7. The panel now says "our Shurikens".

**Would labs help?** 623 fighter fights, the share each side loses (0.5 = coin flip): fighters that can be there 0.76, AA at the place 0.61, both 0.86, air labs 0.47. **Wrong question, corrected below:** this asks who wins a fight already going on.
- More AA of theirs under the fight: 2.0 fighters lost for 1, though the side had 4.4x the fighters. More AA of ours: 0.5 for 1.

**9:25, fighters go in without control (#347).** Checked, 9:15-10:15: 15 fighters lost there for 7 fighters and 6 Shurikens; the raid killed 16 buildings (5 nanos, 4 mexes) and had 8 of 10 tanks at 10:00. So the question for fighters is "can they kill what would stop the raid, long enough", not "is it ours".

**6:38, the bot's ground control:** two squares too far forward from its own view, as the user said: it saw 1 fighter of 4 and not the tanks behind.

Scripts: `air_count.py`, `air_known_map.py`, `air_sure.py`, `air_who_wins.py`, `air_who_wins2.py`.

## Air control is fighters and lab time (#348, 2026-12-27)

**The point (user):** "Air control is not really can Shurikens attack this spot, it is: if I spend lab time on Shurikens instead of figs, will I still be able to protect them, or will my figs be able to kill any air to ground in that area if I need them to. ... It is more about fig count and rate, the atg is just what you do with a won air." The old map had it backwards. Picture: `maps/air_control_mirror.png`.

**Fighters decide what lives.** Air-to-ground within 1,500 of the enemy, no AA there (36 games), dead within 15 s:
| Our fighters / theirs (10 s away) | under 0.5 | 0.5-0.8 | even | 1.2-2 | over 2 |
|---|---|---|---|---|---|
| dead | 45% | 30% | 25% | 22% | 10% |

**Labs count, near and soon.** Told who dies within 45 s (games not used for the choice, 0.5 = coin flip): old Shuriken map 0.70 (15 s, all games), fighters in 20 s 0.73, + 4.1 fighters a minute for each air lab over the next 20 s less the flight 0.76. Looking 60-90 s ahead is worse.

**Fighters turn over every minute.** A side has 8.6, adds 12.5, loses 10. The lead changes by what is added (0.71), not by what dies (0.11). Lab time is steady (this minute tells the next: 0.93); 42% of it goes to fighters, and that share is the choice.
- Expected and WRONG: last minute's fighters do not tell who has more a minute later. The mix changes each minute.

**The budget.** Free = the share of our lab time that can go to air-to-ground for a minute while we still match them if all theirs goes to fighters.
| Spent on air-to-ground | Minutes | Ahead in fighters 1 min later | Air-to-ground dead within 2 min |
|---|---|---|---|
| within the budget | 145 | 75% | 43% |
| up to .3 over | 107 | 57% | 54% |
| more | 251 | 35% | 71% |

Mostly the side that was ahead already. About even in fighters: 59% v 45% ahead later (39 and 145 minutes), air-to-ground dead 68% v 64%: hardly a difference.

**The map now:** blue / orange / grey = whose fighters, labs counted. Panel: fighters, labs, lab time free for Shurikens. The numbers at their groups are what a won air can do; green only where their fighters do not have the air. Ground AA is not in the colour.
- 14:21 from the bot's side is orange everywhere, like "Everything": the false "could contest" is gone.
- Confidence redone: "ours" is wrong 4% when sure, 37% when unsure. A side knows 2.3 of 4.1 air labs.
- A lab counts the same whatever nanos it has (user: "a good enough proxy").

## Air fights are fast: 6 s, not 20 (#349, 2026-12-27)

**The point (user):** "I would have the map track figs that can be there in 6 seconds not 20 ... air fights happen much faster than ground fights ... so you have less time in the budget." And: "shorten the map time even more for T2, they move at 379." 20 s of a Gator is 1,700 of ground: 5.7 s of a T1 fighter, 4.5 s of a T2 one. So every fighter counts from the same 1,700. Labs stay at 20 s: time banked before a fight. Picture: `maps/air_two_reaches_mirror.png`.

**Right about fights.** Who loses the smaller share of a fighter fight (about 270 fights a half, 0.5 = coin flip):
| Fighters counted within | 6 s later | 15 s later |
|---|---|---|
| 1,700 of flight | 0.80-0.82 | 0.84-0.90 |
| 20 s of flight (before) | 0.61-0.63 | 0.63-0.67 |

My first test (air-to-ground dead in 15 s) said a longer reach was better, 0.76 v 0.71. It was the wrong test: it lets fighters arrive that were not in the fight.

**But 6 s alone brings an old mistake back.** 14:21 from the bot's side: 6 fighters v 34, and half the map "ours". 16:27: 95 v 3 and their base "theirs". So both count. Air-to-ground near the enemy, dead within 15 s:
| | ours in 20 s | theirs in 20 s |
|---|---|---|
| ours now (6 s) | 10% | 44% |
| theirs now | 22% | 64% |

- **Colour = the mean of now and soon.** They disagree = grey, contested (the user on 7:54: "neither side has complete control so it is contested"). Dead within 15 s: blue 13%, grey 36%, orange 66%.
- Ours now, theirs in 20 s = room for a quick pass, not control.
- From what a side knows: "ours" is wrong 12% (15.5% before), 3% when sure, 41% when unsure; unsure squares 31% -> 25%.
- In the control map the near fighters are used: who has more left 0.86 -> 0.88 on the games not used for tuning.

**A T2 fighter counts as 1.8 T1 fighters.** Expected 2.6 (damage x health), WRONG.
- Arena, 296 fights: 20 T1 are even with 12 T2 flying loose, 14 in tight boxes; 10 T1 with 6-7. That is 1.4-1.7.
- Recorded fights: 1.6 to 2.6 fit alike. 1.8 is a middle, not a measurement.
- A T2 fighter costs 2x the metal and 3.2x the build time. In a straight fight that is no gain; what it buys is speed. Not tested: hit and run, or few places in the air.

**Wasps at their groups:** needed to kill it in 20 s = health / 1,670 + 3.25 x (AA in Furies)^1.4. Right in 33 of 36 arena raid cases, close in the other 3. Wasps take time to kill, Shurikens stop at once, so the two have their own numbers (S and W).
- Not checked in games: the enemy had Wasps in 68 of 572 moments. How many more they may have is not guessed.
- Wasps are not in the ground control map yet.

Scripts: `air_reach.py`, `air_reach2.py`, `air_two_reaches.py`, `air_t2_worth.py`, `air_count_wasps.py`, `wasp_need.py`; duels in `knowledge/combat/figs_2026-12-27/`.

## Ground AA is in the Air map (#351, 2026-12-27)

**The point (user):** "Air control is can you kill everything that would kill your air, so the first part is can you kill enough of the enemy figs, but then you need enough atg to kill/stun any enemy aa." And: make sure Wasps are in it.

**The rule now.**
- AA on the ground counts as fighters (one T1 unit = 1), unless the other side's Shurikens and Wasps can stop it (their two shares added). T2 AA counts half against T2 fighters (arena only; the recordings show no difference).
- AA we cannot stop: never blue. **Red** = our fighters hold it, but the AA there is too much.
- Rings = their AA away from a tank group, with Shurikens and Wasps there / needed.

**Is it true?** 5,914 groups of air-to-ground near the enemy, 36 games, dead within 15 s:
| | blue | grey | orange | red |
|---|---|---|---|---|
| fighters alone (before) | 13% | 36% | 66% | - |
| with ground AA | 13% | 41% | 71% | **83%** |

- With our fighters ahead: no AA 11%; AA there and not enough to stop it about 80%. Red is rare (127 aircraft of 18,234), so 83% is a rough number.
- "Just enough" still loses most of them (76% dead) but kills more AA. At twice what is needed 32%.
- Expected under 20% when enough: WRONG, that takes far more than "enough".
- Fighter fights: who loses less told 0.86 -> 0.91.
- **From what a side has scouted** (12 games, every minute 6:00-15:00): blue without a purple line is right in 98%, with one in 58%.
- **16:27 of the mirror:** the place where the user then lost 40 Shurikens for 1 is red: 45 there, 187 needed.
- Pictures: `maps/air_ground_aa_1627.png`, `maps/air_ground_aa_1421.png`. Scripts: `air_over_aa.py`, `air_widget_wrong.py`.
- Tanks with some AA, and Wasps by time: `2026-12-27_tanks_that_shoot_air.md`.

## What the Air map left out (#351, 2026-12-27; point 1 is built, see above)

1. **Ground AA under the fighters.** 402 fighter fights: who loses the smaller share is told 0.86 by the fighters near, **0.91** with AA (one T1 AA unit = about 1 fighter, a T2 one 5; games not used for the choice). About even in fighters: the side with 3+ more AA lost less in 39 of 44, with 3+ less in 0 of 7. Flak is far worse for T1 fighters: 10 over one Fury, 2 T1 or 8 T2 come out.
2. **Where a won air can be spent.** S and W stand only at their tank groups; the user's Wasps go for build power and eco where the AA is thin.
3. **What the labs can turn into.** T1 and T2 air labs count the same. For who holds the air that is fine (the user), but only T2 labs turn a won air into Wasps at once.
4. **T2 fighters are seen less:** 62% known, 41% seen in the last 15 s; T1 69% and 55%.
5. Wasps in the ground control map; bombers anywhere.

Script: `air_gaps.py`.

## Limits

- Bombers are not counted; Wasps only at the groups of the Air map. Worths come from the arena and T1 fights.
- "Never seen" is a guess from what is known.
- The scores use where their labs really are, and drop tanks that died unseen: a little kind to the map.
- Fight results are associations: air may go where it was already going well.

## What a rebuild can take from it

- Air: at which of their groups our air is enough, alone or with the ground nearby.
- Trust: where to send the scout when a group is lost (#342), within ~15 s while the area is still small.
- Front: what we give up when it leaves its place (#343).

## Checks

- Widget played in the engine to 9:00 of game 17: all maps, either side's view, no errors, worst step 8 ms.
- Scripts in `data_2026-12-26_clock/`: `air_map*.py`, `trust*.py`, `know.py`, `widget_shots.py` (the widget's own drawing as pictures, no engine, ~3 s).
