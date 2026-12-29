# Where the user fights, and what comes next (#299) -- in progress

User: "I do consider reinforcements for my side and the enemy. If you attack where the bp and labs are there is going to be. Holding the middle is not a good statistic."
"I just know what the next step is and how to follow up."  Study first, no bot change.

**Data:** the user's nine full `play_bot` games (5 v Blitz, 2 v v5, 1 v UPG, 1 v DEFENCE_BOT), played back with `data_2026-12-26_fights/fightobs.lua`; six have the user's own orders ([HCL]).
Units on our side are a mix of the user's and the bot's.  `fights.py` cuts battles into rounds (deaths within 900 elmos and 20 s, 250+ metal); `look.py`, `predict.py`, `labs.py` read them.
Rounds after the enemy's ground army first falls under a third of ours (from 5:00 on) are left out.  438 rounds, 426 with army losses.

**Who loses less army in a round** (logistic, each game predicted from the other eight; AUC 0.5 = guessing, 1 = always right):

| what is counted | AUC |
|---|---|
| strength within 1200 at the start | 0.73 |
| + what each side can bring in 20 s | 0.79 |
| + in 30 s | 0.81 |

- At equal strength and equal arrivals, a fight further toward the enemy goes worse (effect -0.56 +- 0.22).  Labs being within 1500 adds nothing clear beyond that (+0.24 +- 0.19).
- Fights near their labs look GOOD in the raw table.  With killed buildings counted, that is mostly the buildings: count army losses and buildings apart.
- These are associations in games the user mostly won, not a test.  Arrivals are straight-line time at top speed for every ground unit; units still in the labs are not counted.

**Mistake made on the way:** linking neighbouring deaths chained over 70% of a game into one "fight" of 4-9 minutes.  Check group sizes before reading any result.

**Next:** the user explains moments the numbers get wrong; then the follow-up (where the units go after a round, what it opens); then the same rounds for v5 playing alone.

## The user on the moments: v UPG (replay `2026-12-26_04-12-43-085`)

| Time | What the user said | Checked |
|---|---|---|
| 8:46-8:48 | "I just wanted the metal"; "a mistake in theory staying there", 2-4k v 6k with Pounders, but close to reinforcements and to cons that "could have built many twin guards to win the reclaim and a position".  "You always want to make your enemy punish you since they can make mistakes" | 4.5k v 6.1k there, 1.6k of wrecks within 900 (2.7k by 9:15).  Whole armies 10.6k v 11.4k |
| same | the bot has "like 3.8k army value afk"; "it does not know it needs to contest" | 8:51-9:12: 3.6k of its 10.9k (20 Gators in two groups ~800 from the wrecks) stayed within 450 of where they stood, none of ours within 700 |
| 9:23 | Shurikens brought to win the reclaim: "I forgot how much AA was there"; maybe enough "if split well", 3 to each AA | 30 of 34 lost in 14 s to 5 Lashers, 2 Trashers, 1 Thistle.  They came in a string: 6 near at 9:16, 24 at 9:19.  By the bot's own table (2 a mobile T1 AA, 4 a tower, x 1.35) ~24 would do, if all arrive at once |
| 9:40 | the bot walked into 4 light towers without killing them; "if you walk into range of static without a plan the static can trade horrifyingly well" | 3 LLTs + 1 HLLT there, stood until 9:52-9:57.  Last hits 9:20-10:20: Banishers 1.5k, Gators 1.2k, the HLLT 0.5k (damage by the LLTs is not in this) |
| 11:50 | "the most open expansion we had seen near those units", far from the main fight and their labs, no units and no static seen; when they respond "I run the other direction pulling army value out of position" | 9 units, 1.8k: 13 buildings killed 11:24-13:12; 2.7k of theirs within 2,000 at 12:00, then the raid went 2,500 on down the edge |

**What the prediction lacked:** what there is to win (the wrecks), what we fall back on, and whether the enemy answers at all.  A fight that is bad on paper can be right while the enemy does not punish it.
**How a raid's place is picked:** open (seen, no units, no static) + near units we have there + far from their labs and main army.  How it leaves: away from the answer, further along the edge.

## Whose fight was it?  (correction, from the user on v Blitz `2026-12-25_22-26-37`)

"It looks like I was not doing anything"; "it looks like the bot was controlling the units you were talking about"; "not sure how much there is to learn from that blitz game".
The flag `ordered` in `fights.py` counted any order that ended near a place: at 9:54 the user had ordered 0 of the 6 ground units there.  `whose.py` asks instead whether one order went to half or more of
our ground units there.  Still a guess: it says "mine" at 12:56, where the user says it was the bot.  The AUC table above does not use the flag; the "you / bot" rows of `look.py` and `predict.py` do: ignore them.

| Game | user's orders to ground units | rounds that were the user's |
|---|---|---|
| Blitz 12-25_21-53 | 19 | 2 of 23 |
| Blitz 12-25_22-26 | 107 | 21 of 94 |
| Blitz 12-25_23-07 | 233, mostly 2:00-6:00 | 13 of 50 |
| v5 mirror 12-25_23-40 | 535 | 42 of 89 |
| UPG 12-26_04-12 | 383 | 26 of 52 |
| DEFENCE_BOT 12-26_04-57 | 585 | 2 of 5 (the "game is won" cut comes too early here) |
| CORE_T1G_NEEDS 12-26_05-51 | 455 | 10 of 17 (same) |

**Use for the user's choices:** the mirror, UPG, DEFENCE_BOT and NEEDS games, and the opening of 23-07.  The other two Blitz games are mostly the bot's.
v Blitz 11:02: the Shurikens "were going in and dying since we did not have air superiority so I was trying to pull them back and save them".  It lost because Blitz never went to T2 or T2 air.

## The Brutes in the mirror game, 12:51 (`2026-12-25_23-40-26-364`): the raid was good, its last leg a misclick

User: "I just lost track of the brutes ... I queued up a path for them to go out and then come back in"; "What they did in the game is exactly what not to do"; "it is right next to the enemy labs there is static defence and
they don't have any figs ready to cover them, and there should already have been units in that area chasing them".  On the map: "go down until enemy units stop chasing then go back in if figs are ready to cover".

Checked: 20 Brutes ran along the base's lower side 12:00-12:45 without losing one.  12:44.1-12:44.6: orders down and out (8320,8597 -> 9839,9058).  **12:45.9: one order to 9506,5222, through the base.**  12:51: 3 labs and
3 towers within 900, 12 of their tanks (19 by 12:54), none of our fighters within 1500.  12:57.7: the user pulls back with 13 left; 5 got out.

**The raid's loop (user's drawing):** in at a soft edge -> out, away from their labs, until the chasers stop -> wide round -> in again at another edge, further from the labs, once the fighters are there.
Conditions to go back in: nobody chasing, fighters ready, not by the labs, not where the last chasers still stand.
