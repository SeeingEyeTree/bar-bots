# How the user holds the air, and a raid the Shurikens watched (two games, 2026-12-25)

Games: the user with CORE_v5_HUMAN v CORE_T1G_BLITZ, replays `2026-12-25_21-53-09-361` (A) and `2026-12-25_22-26-37-514` (B). Compared with the bot alone v BLITZ
(we1, `2026-12-25_21-36-28-773`). Every aircraft each second: `air_study_log.lua` through `replay_logs.py --extra`.

## Fighters (question #272)
User: "I was able to have air control the whole game just because I know how to use figs"; B: "my focus was just better spent on micro the air in that game".

| | A, user | B, user | bot (we1) |
|---|---|---|---|
| enemy fighters shot down / own lost | 147 / 115 | 159 / 64 | 87 / 85 |
| fighters alive 10:00-13:59, ours / theirs | 33 / 8 | 13 / 10 | 22 / 7 |
| biggest group (700 across) 10:00-13:59 | 25 | 11 | 7 |

- **One ball.** In A 120 of 131 enemy fighters lost with ours near died outnumbered, in B 114 of 129. With equal numbers (B) the ball decides, not the count.
- **Move, not fight.** 67% of the engaged fighter-seconds in A were on a move order: they shoot in passing and stay together. The bot's peel off on their own attack orders.
- **Near home while small.** B: ~14 fighters at 0.14-0.25 of the way to the enemy base (orders ~2,000 from ours) until 16:20; over the enemy's base only with 35-45. A: near home to 11:00, forward with 26-31.
  Their fighters come over in ones and threes and meet the whole ball.
- **The bot's rule was the opposite:** ten posts round the base, hunts for air-to-ground only, enemy fighters never a target.

## Wasps
A: the pack went in at 14:00 with 14-19 Wasps and 16-26 fighters within 1,000; 14:00-15:59 nearly 300 buildings (wind, extractors, about 25 nanos), 18 Wasps lost all game.
B: raiders first (25 Brutes and 11 Blitzes killed 13:30-16:29, the pack 3-17 strong on our side), then 30+ at the nanos and the commander at 17:00: 21 nanos in the half minute; 14 of the 19 lost fell to the commander.

## The raid at 7:18 in B (question #274)
- **State:** ground army 4,208, 290 of it at home; 11 Shurikens. The bot had everything (the user was at 10x until 8:12).
- **What happened:** ~10 Blitzes and Gators came in at (3150, 7000) and went north through the eco: 8 nanos, 16 extractors, 21 wind turbines and an air lab lost 7:20-7:39.
  Just before, the Shurikens were out as three packs of 4, 4 and 5 against single units; "holding 4 at home: raid #14 (9 units) needs 8". By 7:28-7:33, 7-10 stood within 900 of the losses, idle.
- **Why:** stun_wing's fighter alarm. Any enemy fighter coming within 1,800 of the waiting Shurikens stops every launch and sends them to our AA; 2-3 fighters did that from 7:19 on. The next pack left at 7:42.
- **More optimal:** weigh the two losses. Three fighters kill a few Shurikens; the raid took the eco. In our own eco, with our AA and nanos round them, the Shurikens go.
- **Change:** `BRAVE = { R = 700, GO = 3, STAY = 2 }`: for a raid within 700 of the eco a pack goes with 3 Shurikens per enemy fighter near, and stays with 2.
- **Open:** three small packs out for one unit each while the big raid was on its way in; the ground army was forward.

## In the bot: `fighter_ball.lua` (fighter_screen `BALL`)
Expectation: biggest group 7 -> 15 or more, and more enemy fighters shot down per one lost.
| game | rule | shot down / lost | biggest group 10:00-13:59 |
|---|---|---|---|
| fb1 v BLITZ | first version | 178 / 229 | 11 |
| fb2 v BLITZ_FLAK | first version | 105 / 66 | 15 (won at 13:50) |
| fb3 v BLITZ | under 15: stays on our side | 156 / 154 (115 / 70 to 14:00, then 58 lost in one minute over their base) | not measured |
| fb4 v BLITZ | under 25: stays on our side (final) | 250 / 136 | not measured |
| fb5 v T1G_BLITZ | the same | 176 / ~98 to 17:59, then ~140 lost over their base with no enemy fighter left | not measured |

**Open:** the ball hangs over the enemy's AA with the Wasps when there is no fighter left to fight (fb5, 19:00-20:00).

