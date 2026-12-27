# A game played for map control: whose turn is it, and what to do when it is not (user, mirror v v5, 2026-12-26 17:32, replay `2026-12-27_01-32-45-371`)

The user played v5 (`CORE_v5_HUMAN`) against v5 with map control in mind, then explained it.  Quotes shortened.  "Checked" = against the replay and the user's order log (`playbot_20261226_173243`).

## 1. The user's account
| Time | Turn | In the user's words |
|---|---|---|
| ~3:30-3:57 | ends | "I killed 3 for 1, so it made early units and got no value with them ... I know I just took a good trade but I have nothing left so I must concede, my turn is over." |
| 3:57 | theirs | The one Gator left: "I was like I can repair it, but that is wrong, it should go to the enemy side of the map and be annoying ... I forgot about new units coming out." |
| 4:30 | mine | "I have units, I can start pushing and fighting for control since I have many more coming; I kill the one unit and then head right for the enemy side since that is the only place I can get value." Going "to the side, basically where the map says I can't go forward any more"; an air scout shows how many they are and where. |
| 5:30-5:50 | mine | "I see the whole enemy army and decide I can take and crush this fight, the enemy units are just a tiny bit too far away; they can join but not before I kill the unit right in front of me." |
| 6:11 | theirs | "I see the enemy Shuriken and that we have no figs, so I must concede, just run away.  When you concede you should split off a few units to go to open ground you are not allowed to go to, just to see if you can: there is nothing better for the units to be doing at that time.  I should have sent like 1 up." |
| 6:35 | theirs | "I really don't want to give up the reclaim for free, I should not go for it since I am not allowed to, but I really wanted it." |
| 7:30 | mine | "I see them in the middle of the map, that is very illegal, they are not allowed to be there, so I kick them out." |
| 7:54 | mine | "I have won the fight for the middle and don't need the top units there; I have the reinforcements and a decent fig count: it is time to look for a raid, my job in the middle is done.  You still need to send lots of units there to keep control, that is how control works, but you can split off a few that are already there." |
| 8:26 | mine | The raid goes ~30 s late: "if the game was close the window might have been closed". |
| 8:26 on | mine | "Sending this raid out weakens the middle but that does not matter, I have so much space to kite back to the base ... there is so much space before they can get to anything that matters, and I will be pulling some reinforcements with my raid so less will be going down mid." |
| 10:00 | over | "I just killed every expanding con and have control in the enemy base.  That little raid from 8:20 was able to turn a winning game into one that has no chance of recovery." |
| - | - | "I am a little annoyed that there are so many Banishers instead of assault units ... Banishers are a good safe choice." |

## 2. Checked (`turns.py`, `jobs.py`; maps in `data_2026-12-26_clock/maps/user_mirror2_*.png`)
| | tanks (metal) ours v theirs | cons | mexes | tanks killed since the row above | middle ours (-1..1) |
|---|---|---|---|---|---|
| 3:57 | 120 v 120 | 5 v 4 | 24 v 20 | 360 for 120 | +0.1 |
| 5:00 | 840 v 120 | 8 v 8 | 52 v 35 | 120 for 0 | +0.7 |
| 6:11 | 1,475 v 1,850 | 13 v 9 | 78 v 54 | 360 for 360 | +0.4 |
| 6:35 | 2,345 v 2,190 | 14 v 13 | 89 v 68 | 0 for 480 | -0.2 |
| 7:30 | 6,390 v 3,410 | 23 v 22 | 144 v 82 | 635 for 360 | +0.4 |
| 7:54 | 7,340 v 4,530 | 27 v 20 | 156 v 97 | 800 for 480 | +0.9 |
| 8:50 | 12,170 v 7,610 | 39 v 28 | 170 v 125 | 1,510 for 1,320 | +0.3 |
| 10:00 | 19,690 v 10,090 | 47 v 27 | 221 v 128 | 4,985 for 2,000 | +1.0 |

- **3 for 1 at 3:57, and their early units bought nothing: right.**  They had one tank from 3:57 to 5:00 while ours went from 1 to 7.
- **6:11, no fighters, their Shurikens up: right.**  9 Shurikens v 8, no fighters on either side.  The Incisors stood exactly on the edge of our ground.
- **6:35, the reclaim that was "not allowed": right.**  480 metal of tanks lost, none killed.
- **7:54, the middle is won, time for a raid: right.**  The middle was 90% ours, fighters 6 v 7.  First raid order at 7:47 (4 Incisors), called back 7:52; the big one at 8:19, sent again at 8:26.
- **The raid (15 Incisors + 1 Brute, 2,035 metal, 24% of our tanks):** within 700 of it died 13 construction units, 8 nanos, 57 wind and 6 mexes (6.8k metal) by 11:00.  **Mexes they finished per minute: 34, 23, then 3, 0, 0.**  The expansion stopped; that is what a raid is worth, not what it kills.
- **"It weakens the middle but there is so much space": right.**  The middle fell from +0.9 to +0.3 at 8:50, and three of their tanks came within 252 of a building of ours; it cost ~1,100 of eco by 10:00.  The middle was all ours again at 9:30-10:00.
- **Their tanks 500+ inside our ground with nobody of ours near: 4%** (v5 alone in five games: 19-48%).  The rule "never for free", played.

## 3. What the bot's maps would have said
- The control map agreed with the user at 6:11 and 7:54.
- **The raid map said "nothing open" from 7:30 to 8:50, for this very party.**  The party rule of `2026-12-26_map_control.md` 12 would never have sent it.  Not for lack of scouting (124 of 257 buildings known at 7:54).
- **ROOT CAUSE: it counts everything their 26 nanos make as going after the raid.**  That metal stood in the middle, held there by our main group.  Units of theirs that our army holds already counted for 0.3 (PIN); what the labs make did not.
- With `LABS` 0.3 (held down as units are, less if the rest of our army is weaker than theirs) and `KEEP` 2 (may be outnumbered 2:1 before it is shut, was 1.5): open 66 s at 7:54, 38 s at 8:09, 25 s at 8:27, 21 s at 8:39.  That is the user's window, "about 30 seconds later than I should".
- Over 190 recorded raids (`raid_open_good.py`): open at the start 25 -> 44; of these 68% -> 75% killed a con or more, of the shut ones 49% -> 45%.  Killed per metal sent 0.65 -> 0.57 for the open ones: more raids, each worth a little less.  The numbers were set on ONE raid, and the map still calls 30 of the user's 41 raids shut.
- Built as `MAPS.RAID = { LABS = 0.3, KEEP = 2 }`, `CORE_v5_MAPS` only.

## 4. What it teaches
1. **Turns.**  Mine when I have units and more are coming and nothing of theirs answers them; theirs when I have nothing left, or their Shurikens are up and I have no fighters.  A good trade can end my turn.
2. **Giving up the turn is not going home.**  One or two units go where they are not allowed, to see whether they may.  The bot has no such step: #323.
3. **The order of jobs:** win the middle, keep sending the new units there, take the raid out of those already there.
4. **Space is what pays for a raid:** the middle may weaken while the way from it to anything that matters is long.

## 5. One budget a side (user, 2026-12-26, after sections 1-4)
> "Give each side a budget.  They can send things to stop a raid but that pulls from their budget, so that makes the middle a little bit better, since it is getting less of the budget."

**On the user's raid** (`budget.py`, metal, the truth):
- before: all of ours / all of theirs 1.4-1.9.  If they ignore the raid, the rest of ours is still 1.0-1.3 x ALL of theirs (7:30-8:50).  If they take as much out as the raid is worth: 1.7-1.9 (8:00-8:50).
- They did take it out: near the middle group 5.9k of theirs at 9:00, 3.1k at 9:50; near the raid 4.5k, then 5.0k.
- **The rule in it: taking the same amount out of both sides helps the side that is ahead.**  An answer pays for them only when it costs them less than (theirs / ours) x the raid.  So: win the middle, then raid.

**In the raid map** (`ground_math` `M.R.BUDGET`): what can come after a raid is at most what they have and make by then, less what they need to hold the rest of our army (its strength / 1.2).  This replaces PIN and LABS.
- It showed a second fault: the map took all of their mex income to become tanks.  *measured*, 20 games, both sides: **0.30 of it from 7:00 on** (the medians of the minutes 0.25-0.33), 0.15-0.22 at 5:00-6:59.  My guess `LABS` 0.3 had been hiding that.

| 190 recorded raids | open at the start | of the user's 41 | open: a con or more / lost | shut: a con or more / lost | the user's raid open at 7:54, 8:09, 8:27, 8:39 |
|---|---|---|---|---|---|
| before | 25 | 3 | 68% / 46% | 49% / 67% | -, -, -, - |
| LABS 0.3, KEEP 2 (my patch) | 44 | 11 | 75% / 50% | 45% / 72% | 66, 38, 25, 21 s |
| budget 1.2, all income to tanks | 50 | 14 | 68% / 47% | 46% / 71% | 10 s, -, -, - |
| **budget 1.2, income 0.3 (built)** | 75 | 28 | 59% / 49% | 47% / 77% | 83, 70, 53, 86 s |

It tells who comes back (49% v 77% lost) better than who kills (59% v 47%; killed per metal sent the same, 0.52 v 0.51).

**In the control map: no gain** (`budget_control.py`, 250 fights with a raid out elsewhere, 24 games): taking the raid out of the raided side's labs calls the fight no better (AUC 0.60 -> 0.57, noise).  Within 40 s the units already there decide; the labs hardly matter, and units off chasing a raid are already too far away to count.  What the user means may only show over a minute or more; that is not tested.
Left alone there.  Built: `MAPS.RAID = { BUDGET = 1.2, PER_M = 0.77 }`, `CORE_v5_MAPS` only.
