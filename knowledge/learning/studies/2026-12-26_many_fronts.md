# Many fronts: how the user splits, joins and feeds them (#338, 2026-12-26)

**The point (user, on splitting the bot's front in two):** "I think splitting into many fronts is good, that is kind of how I think about it when I am playing, but you need to know when to bring them together, when to split them, how to allocate reinforcements to each front, when to give ground with one front and push with the other ... It is also not really 2 fronts, I think you could have 4 very easily. It needs to be very dynamic ... How many 'fronts' was I fighting on in the mirror game and how and when did I split them up or bring them together? That would not have all the rules but you need to start somewhere."

## How it was counted
A front = 3+ tanks standing together (each within 600 of the next), out past our 1,300 or with an enemy within 1,000, for 15 s or more. Tanks on their way out do not count. "v" = their tank strength within 1,500. "Yours" = the user's order log has an order to that group. Tools: `data_2026-12-26_clock/fronts_track.py`, `fronts_events.py`, `fronts_mirror.py`; picture `maps/fronts_mirror.png`.

## The mirror game (17:32, u_mir2)
6:00-13:00: one front 37% of the time, two 56%, three 7%, never four.

| Time | What | Strength, ours v theirs | Whose orders |
|---|---|---|---|
| 5:20 | **two from the start**: 6-7 Gators in the middle, 3 go for their eco | 1.9k v 2.5k; 0.9k v 3.1k | user |
| 6:00-6:15 | the 3 are lost at their eco | | user |
| 6:15-7:20 | **join**: the middle group falls back (67% of the way between the two bases -> 34%) and new tanks meet it | 1.9k v 4.2k | user |
| 7:30-8:20 | **one front** of 33-39 pushes from 31% to 60% | 12.5k v 5.0k -> 15.3k v 9.9k | user |
| 8:24 | **split 1**: 16 Gators (35%) go round the north | before 15.0k v 13.2k, the middle left with 9.7k v 13.5k | user |
| 8:30-9:36 | **the middle gives a little ground while the raid goes on**: the same tanks 57% -> 49%, about 450, and hold there 50 s | | user's last order 8:50 |
| 9:00-9:30 | the raid draws them: 13k of their 24k within reach of 5k of ours | middle 27k v 9k | raid user, middle v5 |
| 9:36-10:30 | **the middle pushes**: 46% -> 78%, fed by every new tank | 45k v 21k at 10:15 | middle v5 |
| 10:50 | **split 2**: 9 Brutes (13%) round the north; the first raid is down to 6 | before 41.5k v 35.9k | user |
| 11:24 | **join**: what is left of raid 1 joins raid 2 in their eco | | user |
| 12:12 | **split 3**: 14 Brutes (11%), raid 2 is nearly gone | before 78.7k v 27.8k | user |

- **New tanks:** 101 came while there were two or more fronts; 99% went to the middle. A raid was never fed: when one ran out, a new one was cut from the middle.
- **From 8:50 to 10:20 the log has no order of the user's to the middle.** v5 held and pushed again by itself; the user made 95 orders to the raid. So "give ground here, push there" was half v5.

## In the user's other games
- Side fronts the user ordered in 6 games: 11 split off a group that could be followed. Before the split ours / theirs was 1.4 in the median (0.5 to 5.4); a quarter of the group went (8-80%); early a third, later about a tenth.
- 10 joins: the small group came back when it was at half of what it faced (median 0.5), into a bigger one.
- **Four is real:** four or more fronts 44% of the time in the NEEDS game and 52% in the DEFENCE_BOT game, against 0% and 3% in the two mirrors. Some of those were v5's own groups. Our test bot, games 12-16: one or two 74-100% of the time, four at most 2%.

**Correction (same day):** the first version said the middle fell back to our base in 30 s. Wrong: "way out" was measured to our nearest building, and the new mexes in the middle count as buildings. Places are now measured between the two bases. The same definition decides what is "out front" (over 1,300 from 5+ buildings), so tanks beside an outpost can be missing from a front.

## The three raids (`maps/raid_paths_mirror.png`)
- All three went round the north. **The south was never open:** when each one left, no square beside their eco in the south could be reached before 1.5x its strength of their tanks (labs not counted); in the north 46, 99 and 99 squares were.
- Raid 1 (8:24, 16 tanks): along the north edge, round the back of their eco by 9:39, down it to 10:09. **At 10:24 it was out in the south with 6 left, and went back in**; 3 were left at 11:24.
- Raid 2 (10:48, 9 tanks) and raid 3 (12:09, 14 tanks) took the same way from a middle that by then stood at the corner of their eco: 15-30 s to the back instead of 60.

## The rules, after the user's answer
> "The default is to send to the middle since as units walk there they can be sent to any side the fastest ... 1-4 seem good. For 5 you can only make a new raid, you can't reinforce one: the units are too deep and should have enemies chasing them that you would need to go through. You make new raids in different spots pulling units out of the front. 6: you don't care about a raid after it's gotten its damage done; if the units can get out take that path but you don't reinforce it. The raid either tries to rejoin the main army or if there is a good target back in the eco it goes back in. Raids are 'reinforced' by creating a new attack with units that you have."

1. **Start as one while behind.** A small group at about half of what it faces goes back to the bigger one.
2. **Split when there is space** and a side is open (section below; was "when the big one is ahead"). A third of it early, a tenth when it is large.
3. **After a split the front may give a little ground** and holds until its new tanks are there: here 450 for 50 s.
4. **Then it pushes where the raid has pulled them away.**
5. **New tanks walk to the middle by default**, because from there they reach either side soonest. They are given a side on the way, not at the lab.
6. **A raid is never reinforced.** It is deep, with their tanks between it and us. More pressure = a NEW raid, cut from the front, at another spot that is open.
7. **A raid that has done its damage is spent.** Its tanks: a good target still in reach -> back in; else a way out that is open -> to the main army; else they go on killing. Nothing is sent for them.

Checked against the mirror: 5 yes (99% of new tanks to the middle); 6 yes (raids 1-3 only shrink); 7 yes (raid 1 at 10:24). "Another spot": no, all three north, for the south was shut.

Missing: how many fronts the ground needs at once (the front map says how many ways are open), two fronts that both hold, air.

## What map control is for: raiding (user, 2026-12-26, #339)
> "I left the middle to v5 since it no longer mattered ... You want map control to close down the map, so any path they take they get slowed down trying to reach your side, and you can see units coming very far out so you know how much extra needs to be sent to that side to keep it even.  There is not actually anything valuable there, the position is useless, it is only valuable because of what you can do with it.  It does not matter if they push 450 closer to the base, since there is so much in front of them they will not be able to push far enough ... I was only really looking at the raid and air since that was the only thing that mattered ... You are trading the space in the middle for space near the enemy base and that is what it is for.  You are just trying to get control near the enemy so you can stop their expand or kill eco."

**So the middle is time and warning, and it is spent.** The question for a raid is not "is the middle still ahead" but "if all of theirs pushed at our base now, would they get there too late and too weak".

**Tested** (`space_time.py`). T = seconds until their front group is at our 1,300 ring. Then: what each side has there by T + 10 s, ours WITHOUT the raid, with the tanks both really made by then.

| Split the user ordered | Middle left at (ours / theirs near it) | At our ring when they get there | T |
|---|---|---|---|
| mirror 8:36 | **0.7** | 2.2 | 24 s |
| mirror 10:57, 12:21 | 1.2, 2.2 | 4.5, 5.1 | 52, 58 s |
| UPG 9:33, 12:39 | **0.4**, 2.9 | 1.4, 3.9 | 28, 44 s |
| NEEDS 6:51, 7:57 | **0.8**, 2.1 | 1.3, 2.0 | 32, 71 s |
| NEEDS 12:09, 12:42 | 2.8, 5.0 | 8.8, 8.5 | 48, 53 s |
| DEF 9:36 | **0.5** | 10.1 | 138 s |
| BLZ3 5:33 | 1.7 | 1.1 | 26 s |

- **The middle was left behind in 4 of 11 (0.4 to 5.0, no rule in it). At our ring we were ahead in all 11 (1.1 to 10.1).**
- **The trade, mirror** (squares where we have more within 8 s): beside their eco (2,000) 7 at 8:30, 22 at 9:15, 35 at 9:45, 56 at 11:00; in the middle 27, 26, 30, 16.
- At 8:36 another 12.7k could have gone: the raid took 5.3k.

**The bot** (games 12-16 v Blitz). I expected it to hold back far more than it needs. **Wrong: it has nothing to spend.** Of its strength 0-26% could have left in nearly every minute (user v Blitz, one game: 30-57% at 7:00-9:59), and their front is 0-25 s from its ring (user v Blitz 14-31 s, the others 20-70 s). Its raids are not badly chosen first of all; it has not bought the space to raid from.

Limits: the tanks both sides made are known afterwards; strengths are added up, no air, no towers; five bot games against one of the user's v the same kind of bot.

**The raid rule from this:**
1. Space: with the raid gone, we are still 1.2x theirs at our ring when all of theirs get there. No space -> no raid; push the front out first, that is what it is for.
2. A side beside their eco that is open.
3. It goes for expanding cons and the eco's edge.
4. The middle may be pushed back meanwhile. It only has to keep that time.
5. New tanks go to the middle and are sent to a side by what is seen coming there, enough to keep it even.

## The raid rule in the test bot (#339), and why it hardly raided before

**What was wrong.** Bot games 12-16 had 2 raids in total, none in four of the five. The raid map counted everything their labs *could* make on the way as if it
already stood in our path, so no place was ever open (`raid_gate.py`: 0% of the moments looked at). Checked on 190 real raids (`raid_labs.py`):

| Raid map | Raids it calls open | Killed per metal, open v shut |
|---|---|---|
| labs counted (as it was) | 48 | 0.54 v 0.49: says nothing |
| labs not counted | 74 | 0.62 v 0.33; a con or more killed 70% v 40% |

**What is in `CORE_v5_MAPS` now.** A raid leaves when (1) with it gone we are still 1.2x at our 1,300 ring if they all push, and (2) a place at their eco is open.
Up to 3 out at once, at different places, 25 s apart, 16 units at most.  None is reinforced.  One that is cut off with something left to kill goes on killing.

**Expected of game 17 (v `CORE_T1G_BLITZ`, 12 min), written before it was run:**
- 3 to 8 raids, the first between 6:00 and 9:00 (games 12-16: 0 to 2 in a whole game);
- most of the "no raid" rows say "no space", not "nothing open", because their front stands 0-25 s from our ring;
- half the raids or more kill a con or a building; more of their eco dead by 12:00 than in games 12-16;
- no more of our own eco lost than in those games.  If more is lost, the space sum is too generous.

**What happened (one game; `raid_rule.py`, `raid_kills.py`, picture `maps/two_raids_game17.png`).** 5 raids, first at 6:08; three real ones (7:50 with 5, 8:42 with 12, 9:14 with 11).

| By 12:00 | Games 12-16 | Game 17 |
|---|---|---|
| Raids | 0, 0, 0, 1, 0 | 5 |
| Their eco lost (tracker) | 3,023 / 224 / 762 / 1,372 / 1,637 | 4,920 |
| Their buildings that fell beside our raiders | 0 in all five | ~4,700 (the 84 buildings; by position, so a rough number) |
| Their mex, 10:00 -> 11:00 | +27 to +67 | 0 (155 -> 155) |
| Our eco lost | 2,163 to 6,277 | 1,262 |

- Raiders lost: 22 tanks, 2,600 metal, about 1.8x back in buildings alone.  At 10:00 one raid was in their eco north and one south at the same time.
- **The game was not won by it.** We were a little behind in income before the raids and at 12:00 (399 v 443), army even (19.8k v 20.0k); phi has us ahead (70.5k v 61.7k), the old
  end score has them ahead (51.0k v 46.7k).  From 10:00 our army grew 3.3k, theirs 10.1k.
- Expectation: number of raids and first raid right; eco killed right; our own eco not worse: right.  **Wrong:** the "no raid" rows say "nothing open" 8 times, "no space" 5; after 7:30 it was always "nothing open".
- No con is credited to a raid: they killed mexes, wind and 2 nanos.
- **A bug the game showed:** a new raid had no raid map of its own until the next one was made, so with enemies near it was called off at once (raid 5, after 1 s).  Fixed (`ground_maps` `Hand`), not yet played.
