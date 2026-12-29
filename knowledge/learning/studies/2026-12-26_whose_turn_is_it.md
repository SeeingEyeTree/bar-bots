# Whose turn is it: time, and the air on the clock (#304)

User: "it does not know how to play the map ... I was always able to make big leads just by knowing what fights to take where to take them and when the door was wide open for a raid."  "When is it our turn to use our units to get
damage done, how do they get in there, how do we play the map, how do we follow up."  Study only; nothing was changed in a bot.  Plan: `knowledge/plans/raid_system_2026-12-26.md`.

**Data:** 12 recorded games, read-only: seven with the user on the army (mirror, UPG, NEEDS, DEFENCE_BOT, three Blitz), five of v5 alone (3 v UPG, 2 v Blitz).  The orders in the user games are the user's and the bot's mixed.
Scripts and their output: `data_2026-12-26_clock/` (`games.py` says where the recordings are and how to make them again).

## 1. The idea: time
For any place: who can be there, with how much, in how many seconds, each unit at its own speed.  In 20 s:

| Gator (85) | Shuriken (270) | their Lasher / Trasher (52) |
|---|---|---|
| 1,700 | 5,400: nearly any fight on the map | 1,050 |

- Ground units are where they are.  The air is wherever we want it: one pool to spend on the fight where it changes the result.
- Their AA cannot follow: while a Shuriken flies 3,000 a Lasher drives ~580.  To the air it is a fixed map with thick and thin places.

User: "A 2.5k vs 5k ground position can very quickly be turned into a ground win.  If they build aa you just go around it, or kill it.  They either need to spread the ground aa over 3x the area ... or they bring all the ground aa into
one area that will leave a gap some where."

## 2. Which fights are won (`rounds.py`)
218 rounds before the game was decided.  Guess who loses less metal, each game predicted from the others (0.5 = coin flip):

| tanks there now | + arrivals in 20 s | + Shurikens near | + Shurikens beyond their AA | + fighters near |
|---|---|---|---|---|
| 0.67 | 0.70 | 0.76 | **0.81** | 0.71 |

| ground (20 s) ours / theirs | 4+ more Shurikens | neither | 4+ fewer |
|---|---|---|---|
| 0.35-0.7 | 2 of 4 | 25% of 58 | 0% of 23 |
| 0.7-1.43 | **83% of 30** | 48% of 128 | **10% of 30** |
| over 1.43 | 94% of 36 | 65% of 84 | 2 of 4 |

The user's 2.5k v 5k is the 0.35-0.7 row: 4 rounds, so the games do not settle it.  The arena has to.

## 3. When a place is open to a raid (`raid_answer.py`, `raids_that_died.py`)
- 122 raids of 2+ tanks: they answered about as fast as they physically could (median 3 s sooner than the estimate, quartiles -7 to +5, n 90).  So "how long until they could be here" is a fair guess of when they will be.
- That time alone says little about whether a raid pays (0.60).  Under 8 s: 0.20 metal killed per metal sent; 30-98 s: 0.28.  (Corrected: buildings that stood 15 s.  With frames placed again under fire it was 0.31 and 0.52; the other numbers of this section likewise.)
- **A raid may die** (user: "it can be worth it if it dies afterwards ... as long as the raid can slow down expand on the enemy side for its value").  Of the raids that all died, 12 of 15 at 3:00-5:30 had killed a con or more metal than was
  sent; 8 of 26 at 5:30-8:00; 12 of 47 after.  A con at 4:00 costs them ~2,450 metal by 8:00 (#280).

## 4. The user's orders (`orders.py`)
238 decisions, 183 with an enemy tank within 1,100.  They go in at 11-13% when under 0.8 with 20 s of arrivals, 20% at even, 33-41% above 1.2.  "Ahead now but behind in 20 s": in 8 of 47.  "Away" includes the small steps back of micro.

## 5. After a won fight (`after_win.py`), 9:00-12:00
| | something of theirs dies within 60 s | nearest building after 60 s |
|---|---|---|
| user games | 46% of 13 (61% with frames under 15 s old) | 646 |
| v5 alone | 10% of 10 | 3,043 |

**Part of this is the lead, not the choice:** with ours / theirs over 1.5 it is 50% of 10 against 1 of 4.  At 6:00-9:00 both do little (3 of 14, 0 of 16).

## 6. What closes a game (`rounds.py`)
Share of their eco killed in the next minute:

| army | fighters under 1x | 1-2.5x | 2.5x+ |
|---|---|---|---|
| 1.5-3x theirs | 5% (n 10) | 7% (n 17) | **24%** (n 19) |
| 3x+ | n 1 | n 2 | 49% (n 9) |

User: "I was only able to close out the games really once I got air control since it prevents the enemy from bringing overwhelming metal to a fight and you can."  NEEDS game: 3-4x the army from 10:00, their eco fell from 14:00, at 39
fighters to 2.  At even army a fighter lead did nothing (0.7%, n 4).

## 7. Where v5 differs in code
- `gator_group.lua` fights when `ours >= need x START`; `need` is what is in sight.  It asks neither who arrives nor whether our Shurikens could.
- `stun_wing.lua` picks its own strikes, at most 3,500 away; the ground may join one (`JOIN_STRIKE`).  Nobody picks one fight for both.
- v5 has 18-40% of its Shurikens within 1,500 of its biggest fight, and none in 23-55% of the looks (`shurikens_at_fight.py`, 4 games).  The user games were not better by this count (4-44%): it is a gap, not what sets the user apart.

## How far to trust this
- Links, not causes: Shurikens may be sent to fights that already go well; late minutes have more fighters and more army.  The arena tests the first.
- Small numbers in sections 5 and 6; full view, not what a side could see.  Step 1 of the plan checks how much is left under fog.
- First tables were wrong and are not used: mexes counted as guns (every base looked shut); decided games counted as fights (tanks came out worse than a coin flip, 0.36).

## The user's answers
**UPG 9:48:** a free test (`2026-12-26_free_tests.md`).

**NEEDS 7:18, 4 Gators in at 0.4.**  "I am sending the gators forward to kill the stunned enemy units."  "For min 7-8 in that game I am just trying to prevent any enemy units from getting near the base."
- The 3-4 enemy Gators there stood still from 7:09 to 7:21-7:24 (stunned by our Shurikens); one died, the user: "poorly controlled the shuriken and ground units".  No building was lost before 8:31.
- The nearby enemies "don't matter": if they come to the fight they are not on their way to the base, "a few extra seconds to make enough units and that is all it takes for a raid to get no damage vs some"; our Gators are as fast and can leave.
- What the clock missed: **stunned units count for nothing now** (it counted them in full); **what the fight is for**: here seconds for the base, not a win; whether we can leave.

**NEEDS 10:35, 22 Brutes, 4.1.**  "Target rich environment, really anything is good at this point ... I just trim eco since it is safe and makes it harder to throw a game."  The best but risky ones: the commander, the labs.
- It was called odd only because it led away from the five nearest tanks.  A fault of that label, not of the order: it led to 56 mexes and 70 wind; 48 of their buildings fell on the whole map from 10:34 to 11:06, 26 of them had stood 15 s.
- The clock, from what they could see then: a squad of 5 finds 2 of 23 places open, 10 find 7, **22 find 22**.  The one still shut is the dearest (9222,6233, beside their commander and labs).  So `Doors` must ask with the group that would go.

**Mirror 11:22, 24 Brutes, 2.9.**  "It is a labelling mistake, I was just heading to the enemy eco."  Risky, the scouting there was thin, but: their air to ground was in the middle and the user had fighter control; "nothing can chase medium tanks very
well, they can always just turn around"; same speed, and one trades well going back.
- 11:39: "It missed the timing window to catch my units and now I have free rein.  Its units move at the same speed as mine but mine are ahead of it.  The only way to stop them is to cut them off", and from the labs there is no way to the back of the base
  that does not go all the way round.  "If you get to a spot can you just keep running and do some damage on the way."
- Recording, 11:33-12:45: the group moved at 51-73/s all the time; ahead of it within 1,500 almost nothing (0-600), beside or behind 5,600-8,500, the nearest 300-580 away.  29 tanks in, 20 left; 73 buildings gone within 700 of them, 51 of them had stood 15 s (4,700 metal).
- General form: *caught or cut off*, `free_run.py`, `2026-12-26_clock_paper_arena.md` section 5.

**Raid targets.**  "I might not have always picked the best target, I was just taking the closest units that I saw a path for."  So agreeing with the user's target is no proof of a good pick, and "nearest" scoring as well as the clock there is what one would expect.
