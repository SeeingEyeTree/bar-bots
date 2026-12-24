# How many Shurikens stun a raid (2026-12-22, question #77)

## 1. The point (user)
> "gread as much as possible in t1, and fighting with mass air ... how many shuriken you need to stun diffret groups of units without losing too
> many ... Do up to 3.5k metal value, so ~30 blitz ... stune aa first then units and only come back to stuned units when everything is stuned."

Aim: scout the raid, then build enough Shurikens just before it arrives, instead of keeping an army.

## 2. Answer
| Per raider | Fewest that can work | Safe (x 1.25) |
|---|---|---|
| Tank or heavy bot (Blitz, Incisor, Brute, Thug, Stout) | 0.9 | 1.1 |
| Grunt or Pawn | 0.6 | 0.75 |
| Mobile AA (Whistler, Lasher, Crossbow, Trasher) | 2 | 2.5 |

- 30 Blitz: 27, safe 34.  20 Blitz + 3 Whistlers: 24, safe 30.  80 Grunts: 48, safe 60.  Brutes alone need fewer (10 for 10).
- A Shuriken costs 58 metal, 1,300 energy, 2,100 build time.  30 = 1,740 metal, 39,000 energy, 63,000 build time.
- **There is a cliff.**  Every raid fight of the study (sweep + mixed check, 1,248 fights), by Shurikens sent as a share of the 0.9 / 0.6 / 2 rule:

| Shurikens / rule | no AA: stunned (mean share) | lost | with AA: stunned | lost |
|---|---|---|---|---|
| 0.25-0.5 | 7% | 99% | 20% | 99% |
| 0.5-0.75 | 48% | 85% | 71% | 72% |
| 0.75-1 | 91% | 42% | 97% | 31% |
| 1-1.25 | 98% | 14% | 99% | 24% |
| 1.25-1.5 | 99% | 9% | 99% | 18% |

- Too few is worse than none: they all die and the raid goes on.  Enough of them lose almost nothing to a raid without AA.
- **AA costs ~1.8 Shurikens each**, almost whatever the number sent: they die on the way in, before the AA is stunned.
- 8+ AA in 3.4k is the bad case: 11-18 Shurikens lost at the number that works.

## 3. Method
- Arena `--set stun` (`combat_arena/stun.lua`), real engine; data, `need.py` (table per raid) and `rule.py` (table above) in `knowledge/combat/stun_2026-12-22/`.
- 30 raids of 1.1k-3.5k metal, 5-50 Shurikens, 4 fights each.  Stunned = mean share of living raiders stunned from 8 s after contact, for ~17 s.
- The rule was fitted on the sweep, then checked on 4 mixed raids it had not seen (96 fights with the raid driving on, 96 with it stopping to fight).
  At the first tested number at or above the rule, 97-99% were stunned with 4-8 lost, in both.

## 4. Control (24-40 Shurikens; `control1.jsonl`, `control2_fan.jsonl`)
| 25 Shurikens against | plain FIGHT | the bot's rule today | the user's rule, shots counted |
|---|---|---|---|
| 20 Blitz | 50% / 3.8 lost | 100% / 0.8 | 100% / 0.2 |
| 20 Blitz + 3 Whistlers | 33% / 22.8 | 81% / 10.0 | 99% / 7.0 |
| 16 Incisors + 3 Lashers | 43% / 25 | 91% / 12.2 | 100% / 9.2 |

- The user's rule = AA first with 2x the shots needed, then the units not stunned, then the stunned ones by time left; AA again at 2.5 s left.
- **Come in side by side** (line abreast, 45-70 apart, until 620 from the target): losses with AA 7.2 -> 3.7 (Blitz + 3 Whistlers), 18.3 -> 7.2
  (12 Incisors + 6 Lashers).  In a column the AA shoots them one at a time.
- Worse: everybody on the AA; backing off between shots.

## 5. What this does not show
- The raid does not dodge, spread, turn back or bring fighters.
- The controller sees everything and reads the exact stun state.  A real bot needs vision over the raid.
- All Shurikens start together.  Arriving in pieces is the left side of the cliff.
- Stunned is not dead: something has to kill the raid while it is held (nanos' guards, turrets, bombers).
- The bot's own air control was not changed.

## 6. Replays (git-ignored `replays/`; each lasts ~40 s, fights 0:03-0:37, one per map quarter)
- `shuriken_1_three_controls.sdfz`: 24 against 20 Blitz + 3 Whistlers.  User's rule at 2644,2644 (3 lost); today's bot rule at 9644,2644 (6 lost);
  plain FIGHT at 2644,9644 (23 lost).
- `shuriken_2_10_15_26_40.sdfz`: the cliff, against 20 Blitz + 4 Whistlers.  10 at 2644,2644 (10 lost); 15 at 9644,2644 (6); 26 at 2644,9644 (3);
  40 at 9644,9644 (5).
- `shuriken_3_four_raids.sdfz`: 32 against 30 Blitz at 2644,2644 (1 lost); 18 Incisors + 8 Lashers at 9644,2644 (14); 40 Pawns + 4 Crossbows at
  2644,9644 (11); 10 Brutes + 7 Lashers at 9644,9644 (10).

## 7. In the bot (`bar_framework/defence/stun_wing.lua`, on in CORE_v5_BANDS_VECH)
- Waits at home, out of the raid's reach, until there are enough; forms the line 1050 out; goes in; turns back below half of what is still awake.
- Arena, starting scattered over 1200 (`wing_final.jsonl`, 4 fights each):

| Raid | 12 | 24 | 34 |
|---|---|---|---|
| 20 Blitz | stays away, 0 lost | 98% held, 1.2 lost | 99%, 1.8 |
| 20 Blitz + 3 Whistlers | stays away, 0 | 99%, 5.0 | 100%, 3.2 |
| 12 Incisors + 4 Lashers | stays away, 0 | 99%, 7.5 | 100%, 5.8 |
| 8 Brutes + 3 Trashers | stays away, 0 | 100%, 5.2 | 100%, 4.2 |

- Real games: enemy fighters, not the raid's AA, kill them (77 of 80 in 20261222_182221).  The arena has no fighters.
- Guesses, not measured: T2 flak counts 4, units past 4 shots count shots / 4.
- Replay `shuriken_4_wing_vs_old_control.sdfz`.
