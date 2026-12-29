# A raid is a path to value (2026-12-26, #309 #310, after the user on UPG 12:28)

## 1. The user's words
> "Look at it with a lens of path finding, that is literally what we are doing.  What is an allowed path to get near an eco target."
> "You can push into nanos and labs, you just need to know how strong your group is: 8 blocks of labs with a small group will be hard, but with a big group and 1 block you can push.  Just need to know what fights can be taken."
> "Can the units make progress here: is having 10 brutes in a fight going to change anything in the next 10 seconds?  If not you can have them skip that fight and send the next wave of reinforcements there, since they will slowly get attritioned.
> It is find places for units to get value."  "2 scouts can be a threat if left unchecked, they can kill cons."
> (the 13 Brutes) "There was enough left over to protect the Banishers and they were really not doing anything to progress the game there: they can't push into the enemy labs, they would just die, and the Banishers were slowly chipping away."
> "Once I split them off I don't think I would ever send them back to the middle unless they were just 5 seconds away."
> "Being on a path to the enemy eco that is further from the labs is a more valuable map position and you can take it for free: either the enemy sends a response and then you don't need the units in the middle, or they don't and they take eco damage and get slowed down."
> "I would never send units in a very valuable position to a still good one but worse."  "Take what is free."

## 2. What that changes
| My version | The user's |
|---|---|
| a straight line to a place | an **allowed path**: every step is somewhere this group is not beaten |
| labs are forbidden | labs are a **price**: what stands there + what they add while we are there, against this group |
| can the middle spare them? | do they **change anything** there in the next 10 s?  If not they are free to go |
| enough units to be a threat | any size; the size only decides which paths are allowed |
| is the raid worth it (kills)? | the **position** is worth it: near eco, away from labs.  An answer takes units from the middle, no answer costs them eco |
| free again every time | never back to a worse position, unless seconds away |

## 3. Expected, written before measuring
Test games: the user's games this work has not used (12-22 to 12-25).  All numbers of the method are set on the old games first.
1. The user's groups that leave the main army go along allowed paths: at least 70% of their way is open to the group by the clock (under fog), more than along the straight line to the same end.
2. The groups the user takes out change little in the fight they leave: the forecast for it moves by under 10 points in most cases.
3. A path to a place near eco predicts what the group achieves better than the straight-line clock did (that was no better than "nearest": 11 of 21).
4. An answer leaves the middle: when a group stands on an open way to eco, their strength at the main fight falls against the time before, more than when no group is out.
If 1 or 3 fail, the paths are not the reason the user's raids work, or the clock's picture of who can be where is too poor for them.

## 4. The method, fixed on the first 12 games (`paths.py`, `paths_report.py`, `spare.py`, `path_picture.py`)
- **When a place shuts**: the second at which more than 1.5 x the group's strength of theirs can be there: known units at their own speed, known towers, and labs.  A nano beside a lab makes ~7 strength a second (6.5-8 from 7:00 on, correlation 0.88): 40 nanos = a Brute every ~2.1 s.
  *Corrected by the user* (I had written 8 s, with the Tiger's strength for a Brute's): that is what they made ON AVERAGE.  What they CAN make: 40 x 200 build power / 3,900 = **a Brute every 0.49 s**, ~31 strength a nano a second, for ~480 metal/s and ~4,900 energy/s.
  UPG at 12:30 had 48 nanos beside labs: up to ~580 metal/s of Brutes, and made ~220.  So the measured 7 is the ordinary rate; when they are pushed it can rise up to 4 x, as far as metal and energy reach.
- **Allowed path**: every step is reached before it shuts.  Among those the **quiet way**: the fewest of them can be there by then.
- **Held units count 0.3**: one of theirs that our other units hold in a fight cannot leave without giving that fight up (the user's "then you don't need the units in the middle").  With all of theirs free to come nearly nothing is allowed, and the user's own ways were 36% open.
- UPG 12:28 (map: `maps/path_u_UPG_12-28.png`): the quiet way goes over the top, away from the labs, as the user did; the old clock went straight past them.

**First 12 games** (settings were chosen on these, so no proof): after the user's splits what stayed was still even or better in 92% (13 splits), at ordinary moments with the same share gone 71%, after v5's own splits 40% (5).
The forecast moved by under 10 points in only 38%: expectation 2 is wrong as I wrote it, the groups did count in the fight, but the fight could spare them.
Ways: 7 trips of the user that left an army, strength that could meet them 1.26 x theirs, straight 1.10, quiet 0.93: no sign that they took quieter ways than straight, whatever 12:28 looks like.  "Did well" by seconds open there: AUC 0.66, the straight clock 0.66.

**Fixed before the new games were opened** (six: two v Blitz, a mirror, v MetalBot, two v a person): A. what stays is even or better in 80%+ of the user's splits, and more often than at ordinary moments; B. the user's way is less exposed than straight (I doubt it);
C. seconds open by allowed path tells good trips from bad at 0.62+, and better than the straight clock (I doubt the second half); D. more of theirs near our army after a split than otherwise would speak against "the answer leaves the middle".
Added before the new games were opened, after that correction: the same checks with NANO = 31 (labs at full build power) beside NANO = 7.  Expected: too strict as a constant, since no side can pay for all its nanos all the time.

## 5. The small party in the south, UPG 10:54-14:15 (the user: "I think it can show the 'secondary' damage that a raid group can get")
Map: `maps/south_party_u_UPG.png` (`south_party.py`).  Nine units, 6 Incisors and 3 Brutes = 1,425 metal, steered by the user all the way.
- 11:55-12:06 at the bottom end of their eco column: 6 buildings (469 metal), and 4 air constructors died there (460; ~17 of our fighters were over them, so perhaps theirs).  **14 Incisors came out of the lab area for it**; their Incisors in the middle fell from 37 (11:39) to 19 (12:09).  Four of ours died there.
- 12:09 the five left run south, away from everything, ten behind them.  At 12:24 the user queues the way round the corner and up the far side; **at 12:26, two seconds later, the 13 Brutes are sent round the top**.
- 12:27-13:06 eight of the chasers die with only the five near: Brutes shoot 350, Incisors 230, and one that follows comes into range alone.  Three Brutes lost.  The other two go back to the middle, away ~90 s.
- 13:42 two left, nobody behind; 14:11 they kill a nano behind the labs (230) and die beside 17 Brutes that were coming back that way.
- **The count:** ours 1,425 metal.  Theirs 12 Incisors (1,440), eco 699, air constructors 460 = up to 2,600.  In the same three minutes the middle went from 10.7k against 15.0k to 26.2k against 5.6k.  How much of that is the party's doing cannot be told from one game; the middle also had the Banishers and our labs.
- **What my measures saw:** `raids.py` ends this raid at 12:15 (15 s away from any building = over): killed 869, the most drawn ~2,350.  The two minutes of chase after it and the 8 Incisors that died in it count nowhere.
  A raid's count must go on as long as someone follows it, and count the followers it kills.

**Metal in these notes was too high for Brutes:** `raids.py` `cost()` takes the engine's mass (334) for the metal cost (235).  UPG 12:28 in real metal: ~32k against ~17k, not 36.5k against 18.8k; the ratio (1.9) stands.  Not changed yet: the raid thresholds were set with it.

## 6. The new games, and what they can and cannot say
Six games recorded, no sync errors.  **They are not what I took them for:** "n_mirror" is the user playing the Blitz side against v5; and no order log was installed yet, so the user's groups cannot be told from those v5 ran for them.  Christmas balls and Armada constructors / aircraft counted as tanks: lists in `raids.py` extended, no setting changed.
| Check (fixed before) | First 12 | New 6 | Verdict |
|---|---|---|---|
| A. what stays is even or better (ordinary moments) | 92% (71%) | 55% (70%) | **failed** on all groups of the side; whose they were is unknown |
| B. way less exposed than straight | 1.26 v 1.10 | 1.45 v 1.62 | 7 trips each, opposite signs: nothing shown |
| C. seconds open tells good trips from bad | 0.66 (straight clock 0.66) | 0.78 (0.76) | holds, but the path adds nothing to the straight clock |
| D. theirs near our army after a split | x1.31 (x1.04) | x1.03 (x1.00) | no sign that answers empty the middle on average |
Labs at full build power (31 a nano) instead of 7: no better (0.78).
With the five order logs of the first games (`whose_split.py`): 9 splits by the user, the rest stayed even or better in **9 of 9**; v5's own 1 of 2.

## 7. The map of allowed ground
> "I think the thing is the flood fill map of where we are allowed to fight.  I really like the look of it ... that map looked pretty accurate to me." (user)

Maps: `maps/path_*.png` (`path_gallery.py`).  Test (`green_test.py`): groups that had nothing near them, walked 500+ and met something; colour of the ground they reached, from what their side knew when they set out; loss of the group in the next 30 s.
- **Groups on their own** (others of theirs nearby under 30% of them), both sets, 104: green (40 s+) lost **17%**, under 40 s **~40%**.  Same direction in both sets (numbers: `green_old.txt`, `green_new.txt`).
- It says "you will not be destroyed there", not "you will win": killed per metal lost is not reliably better on green.
- First version of the test counted every group; next to the main army dark ground is no worse, because **the map judges the group alone and our other units are not on it**.  Found after seeing the result, so the version for lone groups needs new games to be sure.
**Faults to see in the pictures:** NEEDS 10:35 and Blitz 10:25: a big group makes nearly everything green, even eight blocks of labs (labs at the average rate, held units at 0.3); the units going round our side (Blitz 7:07) do not show as a reason to stay; mirror 11:22: the user's way ran down the far side through ground the map calls dark, and worked.

### The user's verdict on the six maps, and the next ones (`path_gallery2.py`)
- NEEDS 10:35: "the correct amount of green, in that game at that point the enemy had nothing anywhere".  So a big group may be green nearly everywhere; **my "too green" was wrong there**.  _Opal_: right.
- Mirror 11:22: "you would need to regenerate the green when the units are down there, the game state has changed".  Done for 11:42, 12:00, 12:12 (`path_u_mirror_*.png`): the green goes with the group.  At 11:42 the far side is open down to the bottom corner; at 12:12, with the group at the
  bottom, the bottom right is open and the top is shutting behind it.  The ground they ran over was dark at 11:22 and open when they got there.  **The map is for now; it must be made again every few seconds, and "dark" for a place 60 s away means "not known to be safe", not "no".**
- UPG 11:36, "more of the map should be green ... the main army is allowed to fight over most of the map": the map was for the nine white units.  For the main army (43 units) it is 98% green, for the best of all groups 99%.
- Blitz 3 10:25, "a little optimistic, but Blitz are not very good fighting units": ours 16.6k metal v 8.9k, 2.5 x in strength, 62 Shurikens v 11; theirs 40 Blitzes, 11 Brutes, 6 Pounders.  Green is mostly right.
- Still open: straight through eight blocks of labs is green for the UPG main army (53 s to the far side); in the game that middle took until ~14:00.  Labs at what they can make when pushed is the next change.

## 8. Assault units only
> "At 11:36 I would say you can't fight the enemy labs, but it is because of unit type: Banishers can't dive into enemy positions, they are not assault units ... you want to go for the eco on the sides since you can fight there."
> "If it was all medium tanks you might be able to.  The Banishers opened up the very big lead, that is good, they just are only ever allowed to fight at the edges.  Different unit types have different places they are allowed to be.  Let's just worry about assault units for right now."

- The map now counts only units that can dive (Brute, Tiger, Incisor, Blitz; **my list, not the user's**).  Banishers, Lashers and Pounders stay on it as units that hold the enemy.  At UPG 11:36 the Banishers were most of the main army's strength (55k with them, 19k without): they were what made the labs green.
- Labs within 1,300 of their nanos count at what they can make when pushed: all known mex metal into tanks, at most 31 strength a nano (`PUSH`).  UPG 12:00: 138 mexes = ~330 metal/s = ~850 strength a second, ~2 x the average; metal is the limit, not nanos.
  (Ordinary minutes put 0.2-0.33 of the mex metal into ground army, the best 10 s about half.)
- **Expected**: UPG labs dark, sides green, NEEDS still mostly green.  **Seen** (`maps/assault_*.png`, `path_gallery3.py`): UPG 11:36 labs dark, both sides open, the clock's place the top end of their eco column by the way round the top: where the user sent the Brutes at 12:26.  NEEDS 89% (was 94%), _Opal_ 85% with their base dark,
  Blitz 3 70% (was 98%): their whole base dark for the 15 tanks alone.
- **Measured** (`green_assault.txt`, tanks on their own that met something, loss in 30 s): first games green 20%, other ground ~40% (51 cases); **new games green 39%, other ground ~43% (31 cases): no difference to speak of.**  The pushed labs hardly change it: few of these meetings are near labs.
  So the pictures agree with the user, the numbers for tanks alone do not carry it yet.  More games with assault groups are needed.

## 9. What green means: who has army value left when the smoke clears
> "The green area is not about what is 'safer'.  It is more: if both sides commit to fighting in this area, who has army value left when the smoke clears.  The units will die, and they will die at about the same trade level if not a little worse, but it is about the continuous reinforcement, who has army value at the end."
> "They can run from units ... it is can you hold that position if you want to.  Units will trade about the same no matter what."

So sections 7 and 8 tested the wrong thing (share of the group lost in 30 s).  What they did show fits the user: metal killed for each metal lost did not follow the colour (0.88 dark, 0.42 between, 0.88 green; "came out ahead" AUC 0.46).

**The map again** (`hold.py`): for every place, all of ours that can be there within H seconds, each at its own speed, and what our labs send, less all of theirs and what theirs send, metal for metal.  Held = the balance never falls below zero after we get there.  Units that cannot dive count only 800+ from their labs.  Nobody is "held" elsewhere: both sides commit.
**Expected, before running:** (1) killed per metal lost is about the same on green and dark; (2) the balance tells who has more army value at the place 60 s later, in fights where both sides lost something, better than who is there now; (3) it holds on the new games with the settings of the old ones.

**Result** (`hold_old.txt`, `hold_new.txt`; fights where 400+ metal died in the next 60 s; maps `maps/hold_*.png`)
| Colour when it starts, from what our side knew | Killed per metal lost, middle fight: first / new games | We have more army there 60 s later: first (413) / new (214) |
|---|---|---|
| theirs ahead 1.5x+ | 1.01 / 0.83 | 23% / 34% |
| about even | 1.02 / 0.96 | 40% / 45% |
| ours ahead 1.5x+ | 0.96 / 1.04 | **75% / 60%** |
1. **Right: the trade is about the same on every colour**, as the user said.  Who still has army there is what changes.
2. Partly: under fog it ranks the first games as well (AUC 0.744) as knowing exactly who stands there now (0.747), the new games worse (0.639 against 0.766).  Where the two disagree the map is right in 45% and 37%: **it is no better than looking at who is there.**  It says what happens if both commit everything; in a game most of it stays elsewhere.
3. Same direction on the new games, clearly weaker.
**In the pictures:** NEEDS 10:35: ours ahead on 76% of the map and about even inside their labs, "attack anywhere".  UPG 11:36: our half green, the labs red, both sides of the labs grey: the edge where Banishers work.  Blitz 3: 17k v 9k, but red from their line on.
**Two maps, two questions.**  In the mirror their back eco is red at 11:42 (-5k if both commit): nobody could hold it, and the user did not: they ran through it.  *Hold* (this map) says where the army may commit; *reach* (sections 7-8) where a group can go, do damage and be gone.  If the enemy does commit to the raid, the middle is what it pays with.

## 10. How far ahead: 20 seconds
> "60 s is a little bit of a high time horizon, 30 seconds is more reasonable and even that is a little bit high, 20 seems like the right number to me.  Think about it with the exponential eco of BAR: in 60 seconds the eco could have almost doubled, that is a very different game state."
> "There need to be different maps for 'map control' and for raids."

**Expected, before running:** with 20 s the map tells who has army there 20 s later better than 60 s ahead does for 60 s, on old and new games; and it beats "who we know is there now" (same radius, same fog), which is the fair comparison I had not made.

**A second question, asked after the first results:** 20 s from now, or 20 s from when we get there?  (`hold_new_fights.py`: fights that start 21 s later, judged 21 s into them.)
**Expected, before running "20 s from our arrival"** (arrival = the first 300 metal of ours there): for fights still to come about as good as 40 s from now (0.85 / 0.84), for fights already going the same as 20 s from now, because there we have arrived.

**How much a game changes meanwhile** (`grow.py`, middle of the recorded games; "almost doubled" is right for the army early on, less for the metal income)
| Game time | Mex metal after 20 / 30 / 60 s | Army after 20 / 30 / 60 s |
|---|---|---|
| 5-8 min | x1.13 / 1.19 / 1.38 | x1.26 / 1.43 / **1.78** |
| 8-11 min | x1.06 / 1.09 / 1.22 | x1.14 / 1.21 / 1.44 |
| 11-13 min | x1.07 / 1.09 / 1.15 | x1.10 / 1.16 / 1.29 |

**Fights already going** (`control_old.txt`, `control_new.txt`; first 302 / new 157 fights, judged after 20 s; the map ranks who has more army left, 0.5 = coin flip)
| Looking ahead | First / new games |
|---|---|
| 20 s | **0.84 / 0.77** |
| 30 s | 0.81 / 0.75 |
| 60 s | 0.76 / 0.69 |
| only who we know is there now | 0.85 / 0.85 |
- More army left after 20 s: theirs ahead 19% / 19%, even 47% / 43%, ours ahead **90% / 85%**.  (60 s map judged after 60 s: 23 / 40 / 75% and 34 / 45 / 60%.)
- First expectation right.  Judged after 30 s, 20 s is still first; judged after 60 s, the 60 s map is better on the first games and equal on the new ones.  So 20 s is not better at seeing a minute ahead: less can be known that far.
- **Second expectation wrong:** for a fight already going, looking at who is there is as good or better.  The map adds nothing there.

**Fights still to come** (`hold_new_fights.txt`; 130 / 80 fights that start 21 s later, judged 21 s into them)
| Looking ahead | First / new games |
|---|---|
| 20 s from now | 0.53 / 0.60 |
| 40 s from now | **0.85 / 0.84** |
| 60 s from now | 0.89 / 0.82 |
| **20 s from our arrival** | 0.78 / 0.80 |
| only who we know is near it now | 0.55 / 0.52 |
| the whole armies | 0.62 / 0.52 |
- This is where the map earns its place: who is near says nothing yet, the map does.
- **The 20 s must count from when we get there, not from now.**  "20 s from arrival" is the same as 20 s from now where we already fight (0.84 / 0.77), and far better where we do not.  It falls short of the 0.85 / 0.84 I expected: arrival is counted from the first 300 metal, which can be there before the enemy is.
- Limit: the places are the ones where a fight did start; the map did not have to find them.  I added this check after seeing the first results.

**Two maps for the same moment** (`hold_picture.py`, `maps/two_*.png`): *control* = who has army left 20 s after we get there; *raid* = one of our groups gets there and has 3 s or more before it is outgunned.
- Mirror 11:42: most of their back eco is even or theirs on the control map (-4k in the middle of it), open on the raid map.  That is the difference the user made: run through it, do not stay.
- UPG 11:36: control ends at the front of their labs; the raid map is shut over the labs and the eco behind them, open at the southern end of their eco line, where the small party went.
- Blitz 3: shut on both from their line on.
- The raid map takes the best of all our groups, so the main body opens ground too.  A map per raid group is smaller.

**In game** (`spectator_phi/gui_ground_maps.lua`): both maps on the ground of a replay, swap with a button; raid for the selected units alone.  The user on the maps above: back eco in the mirror and the top of the UPG line look right, "pretty good".
**Gaps seen while building it, none measured:** (1) no air: Shurikens and fighters are on neither map, though they moved the fight test most (0.70 -> 0.81); (2) control counts the whole army for every place at once, so green in two places does not mean both; (3) nothing says what a place is worth; (4) nothing says what they do to us meanwhile.
