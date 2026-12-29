# Three units that did not belong there: free tests (#304, #305)

The user on UPG 9:48, where 3 Gators went in with 0.3 of what the enemy could bring:
> "I sent them more as a 'test' for the enemy.  I can lose those units for free and not care but they do demand some kind of response and if they respond poorly like they did you can get some value."
> "Every time you send 3 random units it gives the enemy a chance to make a mistake."  "Just think about what is 'free' based on eco and army spending."

## What happened (recording)
- 9:36-10:09: 7 wind, 3 mexes and 2 air cons died within 450 of them, and 4 fighting units after.  ~16 kills for 411 metal.  (User: 17.)  5 of the 10 buildings were frames a few seconds old, placed again under fire: ~900 metal, not the 1,120 first written.  They were last seen alive at 10:45, dead by 11:00.
- They stood at ~9,200,7,800 from 9:45 to 10:15, given back to the bot.  Within 1,000 of them at 10:00: 13 wind, 5 mexes; within 1,500: 10 cons.  User: "they should not have just been left there standing still" (#305).
- The enemy brought ~1,500-1,700 metal, 9-10% of its army.  Not enough to stop them quickly.

## What the enemy can answer with, and what each gives us (user)
| They send | We get |
|---|---|
| too much | an opening somewhere else |
| too little | free hits on eco |
| air | a count of their air |
| towers | a huge area to cover against 3 units; put ours together at the weak part |
| exactly enough | nothing, but it is hard to do every time |

## What is free: the price in seconds of army production
| UPG, the user's side | army built | 3 Gators (411 metal) cost |
|---|---|---|
| 4:00-5:00 | 2-5 metal/s | 80-200 s of army |
| 9:48 | ~145 metal/s | **3 s** |

User: "at 2k m/s who cares about losing 5k av if it could have done something ... but at the start of the game when you have 4 scouts and 2 gators and no new units coming for a few min ... you can't be losing things for free."

## Does it hold over 12 games? (`data_2026-12-26_clock/free_test.py`)
Parties to 800 metal from 7:00, both sides:

| their ground metal within 1,500 as it went in | n | killed something | killed per metal sent |
|---|---|---|---|
| less than the party | 10 | **70%** | 0.53 |
| 1-4 x | 22 | 50% | 0.30 |
| over 4 x | 25 | 16% | 0.19 |

(Corrected in step 2 of the clock plan: a building counts once it stood 15 s.  With the frames that bots place again and again under fire it was 90% / 54% / 24% and 0.71 / 0.49 / 0.30.  Frames killed do keep the place empty.)

- **It is not that small parties win trades.**  70% of their units die and 5% earn their metal back (14% with frames).  They are cheap (median 3.4 s of army for the first two rows) and they are answered: ~1,200 metal moved in, 2.3 x the party, 9% of the army; in a
  quarter of cases over 27%.
- **Where they go decides it:** where their army is not.  Beside the army it is a loss, however cheap.
- Early is different: at 3:00-5:30, 81% killed a con and half paid for themselves (81% with frames), but the price is a minute or more of army.
- Not measured: whether the pulled units left an opening that somebody used.  That is the larger half of the user's point.

## What this changes
- The clock's "outgunned in 20 s" is a reason not to send the ARMY.  It is no reason not to send 3 units that cost 3 s.  Judge the first by winning, the second by price and by what the enemy has to do.
- #279 judged small teams by buildings for units lost.  That was the wrong measure from ~8:00 on.  (The user's other reason, no air over them, stands.)
- A game is won by "3 random units that got some place they did not belong", as well as by the 40 Brutes: the party's answer is the news the main army should act on.
