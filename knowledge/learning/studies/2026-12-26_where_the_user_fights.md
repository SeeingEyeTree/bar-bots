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
