# Would the clock have picked right?  On paper and in the arena (#304, #306, step 2)

Plan: `knowledge/plans/raid_system_2026-12-26.md`.  No bot changes.  Scripts: `data_2026-12-26_clock/paper.py`, `paper_report.py`; arena `combat_arena.py run --set stun --units ...` (SWING in `combat_arena/stun.lua`).

## Expected (written before any result was looked at)
| Check | Expectation | Pass |
|---|---|---|
| Fights called under fog, with the air (full view was 0.81) | 0.77-0.80 | 0.78 |
| Same, ground only (full view 0.70) | 0.67-0.70 | 0.70 without air |
| The user's raid target among the clock's first 3 places | 8-11 of 18; most of it from "near and not outgunned" | 10 of 18, and clearly above picking at random or simply the nearest |
| Small parties: the clock knows which will kill something | 0.65-0.70 | - |
| While they answer a small party, more is open for the rest of the army | a small rise, may be noise (they send ~9% of their army) | - |
| Arena, 2.5k v 5k ground, no Shurikens | never won, ~20-25% of theirs killed | - |
| 0 AA: Shurikens needed to turn it | ~20 (the stun rule for all 24 tanks says 30; our tanks take part of the fire) | - |
| Each AA unit | +2 to 3 Shurikens | - |
| Added 2026-12-26 after the user's words on mirror 11:22, before running: "can it keep running" (can anything CUT IT OFF) against "can they reach this spot", over all raids | Keeping units alive: 0.65+ against ~0.60.  Paying: a little better too | better than the spot question |

## 1. Verdict
**Corrected the same day, see section 6:** without the self-destructs at the end of v5's test games the fight call is 0.81; "better than the nearest 59%" was no evidence, 72% of the clock's places lay beside labs or the commander.

**The fight half passes, the raid-target half does not** (as set beforehand).  All 12 games, played back again with only what each side could see (stun included); full output `paper_report.txt`.
| Check | Result | Pass? |
|---|---|---|
| Fights called under fog, with the air | **0.80** (0.73-0.87 depending on the games in it); full view 0.81 | yes, 0.78 |
| Ground only | 0.72 | yes, 0.70 |
| User side's raid target in the first 3 | 11 of 21 (52%); the nearest known place also 11, at random 7.2 | **no**: 10 of 18 was asked (56%), and simply the nearest known place does as well |

## 2. Fights (`paper.py`, `paper_report.py`)
- 218 rounds seen from both sides, each game predicted from the others.  Says under 0.2: won 8%; 0.4-0.6: 53%; over 0.8: 81%.
- One number from the arena (section 4) with nothing fitted to the games does as well: 0.79 (0.75 without the air).  That is the one to use.
- User side 0.83, v5 alone 0.71 (54 rounds).  Of v5's 18 lost rounds it would have warned (under 0.5) of 11.
- Knowing who is stunned lifts "there now" from 0.67 to 0.69, the whole call hardly (+0.003, on 11 games).  At NEEDS 7:18 it is everything: ours / theirs 13 for the next 3-5 s, then 0.7 (`stun_moment.py`).
- **Not tested by the games:** being behind on the ground and lifted by the air.  By the arena rule it did not happen once in 78 rounds where a side was under 0.7.  Only the arena speaks for it.
- The place of the fight is where units died, known only afterwards.  Their ground is believed ~14% too low (true / believed 1.16).

## 3. Raid targets
- The first count was 2 of 18, with the target taken as the first building the raid came near (a forward tower, on the way).  Changed AFTER seeing that to: the middle of the standing buildings it killed, else the place it entered.  So the 11 is a second try.  (On the 18 raids of the five games of step 1: 9.)
- **The clock is short of sight, not only of judgement:** of 222 buildings those raids killed it knew 46.  A person goes where eco must be.
- The user: "I might not have always picked the best target, I was just taking the closest units that I saw a path for."  So agreeing with them is a weak yardstick.
- By the TRUE positions, 133 raids of both sides, eco killed per second per 1,000 metal: the clock's place 5.5, where they went 4.0, the nearest 3.4, the richest 4.2, the best there was 8.1.  Against the nearest: better 59%, worse 9%.
  Judged by the same formula that picks, so it shows that the fog costs little, not that the formula is right.
- Small parties (56): the clock's seconds at the place say which kill something, 0.75.  Under 3 s: 16% of 18; over 12 s: 52% of 23.
- **Does an answer open something elsewhere?  Not shown.**  What is open for the rest of the army rises after a party goes in, but no more when they send 800+ metal (n 31) than when they send little (n 25).
- The user's "in / away" orders were not scored: "away" was wrong both times the user explained one (NEEDS 10:35, mirror 11:22).

## 4. Arena: 2.5k of ground against 5k (`knowledge/combat/swing_2026-12-26/`, 320 fights)
11 Incisors + 5 Brutes against 22 + 10, Lashers in place of Incisors; plain FIGHT on both sides; Shurikens by the user's rule (AA first, shots counted).

| Shurikens | 0 AA | 2 AA | 4 AA | 6 AA |
|---|---|---|---|---|
| 0 | 0% won | 0% | 0% | 0% |
| 5 | 16% | 0% | 0% | 0% |
| 7-8 | 66% | 50% | 0% | 0% |
| 10 | 100% | 100% | 0% | 0% |
| 12 | - | 66% | 66% | 33% |
| 15 | 100% | 100% | 100% | 75% |
| 20-40 | 100% | 100% | 100% | 100% |

- 4-6 fights a cell, so 10 at 100% beside 12 at 66% is noise.  Without Shurikens 3.3k and 4.0k also lost every fight to 5k.
- **Rule:** with our ground in the fight each Shuriken beyond ~1.3 per AA unit is worth ~300 metal of tanks (it costs 58 metal, 1,300 energy).  The clock's need (2.5 per AA + 1.1 per tank + 4 = 39 for the 0 AA case) is for Shurikens ALONE.
- Expected ~20 with 0 AA and +2-3 per AA; it is ~6-10 and +1.3.
- Too few is still wasted: 8 into 4-6 AA all died and changed nothing.
- First is better than together: with 30 v 4 AA, 68% of our ground left when they go in at 1,500 apart, 47% at 700 or 400.
- 2.5k v 7.5k: 20+ without AA were ahead in 3 of 4 (stopped at 90 s); with 6 AA even 40 were ahead in only 1 of 4.
- Not in it: fighters, their Shurikens, micro, spread-out AA towers.

## 5. Can they catch a group that keeps moving? (`free_run.py`, 117 raids, full view)
| raids that kept moving (60%+ of top speed) | n | lost in 30 s |
|---|---|---|
| half or more of the ways to run are free | 31 | **31%** |
| fewer | 59 | 52% |

- Those that mostly stood lost 66-89%, but there are only 8 of them, and units also stand because they are already fighting.
- **Expected better than "how long at this spot", and it is not:** 0.64 against 0.68 for losing under a fifth (n 90); over a whole raid neither says who lives (0.51, 0.52), because most raids go on until they die.
- So it says how to behave once in (keep moving, away from what can cut you off), not yet where to go.

## 6. What it got wrong, one by one (user: "can you give me examples of what it gets wrong"; `wrong.py`, `recheck.py`)
User on the yardstick: "I might have missed some big opening just because I can only really look at 2-3 places at once while microing the air."  "Some of the later raids I only did because I know my side is winning."  So the user's target is dropped as the measure.

**Mistakes of the clock**
| When | It said | True |
|---|---|---|
| BLZ2 5:28, 1 Gator | go to 8982,5848 (12k eco), open 60 s | the middle of the base, 3 labs within 900, commander 921 away.  By ground it said 8 s; it took all 9 of our Shurikens as coming along |
| UPG 9:13, the 3 Gators | 8392,6188, open 60 s | 9 labs within 900, commander 665 away.  The user went to 9151,7659, open 17 s, and killed 436 metal of standing eco |
| UPG 8:57 fight | we are 2.0x ahead | their ground was 20.0k, not 11.0k; AA 5, not 2.  Lost 1,293 for 668 |
| Mirror 9:42 fight | 2.0x ahead | 20.2k, not 13.4k |
| v5 v UPG 9:48 | 2.85x ahead | an even trade (882 for 822): it counted all 30.9k of ours that COULD come in 20 s; 7.0k was there |
- 72% of its first places are within 900 of a lab or the commander (129 raids; the user and bots went there in 42%).  A commander weighs 0 and a lab is only "eco" to it.
- Side 0: 24 of 47 places were called open only because of the Shurikens; by the ground alone 10 of those were open 12 s, against 20 of the other 23.  It never asks whether the Shurikens would really go with 3 Gators.

**Mistakes of my scoring, not of the clock**
- Mirror 11:51: said 1.7x ahead, scored "lost" (1,413 for 668 in units), in the middle of the user's run that cut 4,700 metal of eco.
- v5 12:00: "lost 18k while ahead" is the end of the test game: every unit self-destructs at 12:00 in all five v5 games.  Those 7 rounds are out: 0.794 -> **0.812**, ground only 0.760; clear results only (1.5x) 0.847; user side 0.85; v5 alone 0.79, where the air adds nothing (0.79 without it): v5 does not bring it.

**Trying the obvious repair** (no place within 900 of a known lab or their commander; ground alone must hold it), on the same games, so a hint and not a proof:
- It has a place in 88 of 129; truly open 12 s or more in 87% (before 63%, nearest 36%, where they went 71%).  In 23% there was a lab or the commander we did not know of.
- With places beside labs / commander worth 0: careful 3.3, where they went 1.5, clock before 1.4, nearest 0.5.  Against the nearest better 45%, worse 2%; against where they went better 41%, worse 18%.

**Not tracked at all:** who is winning; what a fight is for; eco not yet seen (it knew 46 of 222 buildings killed); production; walls and ways round; what can cut us off; health and micro.
- Who is winning: the whole-army ratio adds nothing to calling a single fight (0.794 -> 0.783).  That is not the user's point, which is what one can AFFORD when ahead; not tested.

## 7. The user on labs, splitting and UPG 12:28 (maps: `data_2026-12-26_clock/maps/`, `map_picture.py`)
> "That is where all of their units come from and they are adding units to the field every second.  That is why all my raids went around the bp."  "Bp is the most valuable thing but it is also the hardest to kill since every second it knows you are
> trying to kill it, assuming good play it will build exactly what is needed."  "You may have 4k av but if you are pushing into labs the labs are adding 100 m/s."
> "I need to judge how many to split off for the raid: enough that can be a real threat and kill things, but if I take too many from the main mid fight it will collapse ... then you lose the reclaim.  You have to do it when you are allowed to."

- **Labs as a source** (`labs_push.py`, 422 calls).  Fights within 1,000 of an enemy lab: in the next 20 s their side gains 40% of what it had there; the clock gave 45%, 37% were won.  At 1,000-1,800 it is the other way (39%, 48%), and adding what
  the labs really made does not improve the calls overall (0.806 v 0.812).  So: true close in, small in the average fight.  Ground army made at 12:00: 86-385 metal/s a side.
- **UPG 12:28 was a real opening and the user took it**: the clock's place is the top end of their eco column; the 13 Brutes went there round the top, far from the labs, next to nothing within 1,000 until 12:45, arrived ~13:25.  The clock drew the straight way, 1,000 nearer to the labs.
  They killed little of what stood there by 14:03 (~390 metal within 700), 7 of 13 left; meanwhile the middle won.
- **The other two "openings" were none.**  Blitz 2 7:07: ten tanks, nearly all there was in front, while four enemy groups were on their way to our base on both sides.  Blitz 3 10:25: the whole main army, through their line and past their labs.
  The clock asks neither whether the group is free to go nor what the way passes.
- **Spare in the middle, UPG 12:28** (metal): ours 36.5k in all, theirs 18.8k in all.  Without the 13 Brutes ~33.6k, 1.8x everything they had.

**What the raid question has to become** (proposal, not agreed): 1. may they go: what is left still holds the main fight and the base, against all that can come and what the labs add; 2. is there a way round that keeps clear of labs and nanos; 3. is there enough
eco at the end of it for the time it is open; 4. enough units to kill it and no more; 5. the further ahead, the more may be risked.
