# Using the first Rascals and bombers well (2026-12-22)

The user: "The scouts need pretty high refrece rate ... Do 2 gators and 4 scouts vs 2 gators"; then, after watching: "I am still seeing scouts die to grunts
very early ... You need to have them check the enemy range and moveing out of the way faster ... We want to attack the weakest spots and limit expation ...
trim a little bit off"; on bombers: "never try and bomb units ... group them up as two ... stop micro".
Tools: `combat_arena.py --set skirm` (`combat_arena/skirm.lua`), `combat_arena/micro_trace.lua` + `micro_review.py`, `combat_arena/bomb_trace.lua`.
Raw rows: `knowledge/combat/rascal_2026-12-22/*.jsonl`.

## 1. Not dying in passing
- **What happened.** Three bot games (211459, 212023, 212612; the last crashed at 3:19, so its third death does not count): 3 of the 6 first Rascals dead by 3:30, after 0.4-1.6 s in the range of a Grunt they
  ran past at 72-190 (its range is 215).
- **Why.** `early_pair` left an enemy "weak" for a squad (value under 0.6 x 2 x 55 = 66; a Grunt is 55) off its danger map, decided at 2 Hz, and the order
  broker drops a move that changes by under 250.
- **Better.** `bar_framework/dodge.lua`: play 20 headings 2.4 s forward against enemies walking at the unit, take the one that stays out of range and still gets there.
- **Arena** (running back and forth past the enemy for 60 s; 3 runs each):
  | | 1 v 2 Grunts | 4 v 2 | 1 v 5 | 4 v 5 |
  |---|---|---|---|---|
  | straight past: runs wiped out, after | 3/3, 5 s | 3/3, 12 s | 3/3, 5 s | 3/3, 6 s |
  | dodge, 10 Hz: wiped out; passes made | 0/3; 5 | 0/3; 22 | 1/3; 3 | 0/3; 14 |
  | dodge, 5 Hz | 0/3; 5 | 0/3; 21 | 0/3; 4 | 0/3; 12 |
  | dodge, 2 Hz | 0/3; 4 | 0/3; 15 | 1/3; 3 | 1/3; 7 |
  - A goal on top of the enemy made the unit flip sides every decision (4 Rascals v 2 Gators / 5 Grunts: 6 of 6 runs wiped out in 10-17 s).  Holding on to the
    last heading (`HYST`) fixed it: 0 of 6 wiped out, 18 of 24 Rascals alive.
  The refresh rate matters for dodging; for shooting it showed no clear effect.

## 2. When they do fight
- **Flanking** (modrules `flankingBonus.defaultMode = 1`): 0.9x from the side already being shot from, up to 1.9x from the opposite one.
- 2 Gators + 4 Rascals v 2 Gators (16 fights each, metal ahead): Gator in first, Rascals to the far side +62 to +97; the bot's old ring +5.
- Rascals alone, going in together, to win every fight: 1 Grunt 4, 2 Grunts 8, 3 Grunts 12, 1 Gator 8, 2 Gators 16 -- losing 1, 3, 6, 2-3, ~7.
- The user's won fight (1 Gator + 4 Rascals v 2 Blitzes): 1.40x.  The same units lost all 5 the fight before at 1.17x, with the same 1.3 commands/s.
- **In real games the bot did not get this:** x0.90 and x1.07.  First guess (their friends cover the far side) was wrong: 0.04-0.24 other enemies covered it.
  They fought nearly alone: 20 of 27 dead Rascals had 2 or fewer friends within 400.  Hence section 1 and START = 1.5: pass by unless clearly stronger.

## 3. Bombers
- **The bomb line.** A Whirlwind drops 5 bombs of 112, 8 frames apart, over ~200 elmos, the middle of the line on the target: 257 damage to one building.
- **Stop micro** (from the user's replay 2026-12-23_05-30-25): the STOP arrived 11-23 frames after the first bomb and was held 19-31.  At 16 frames bombs 3, 4, 5 land on
  one spot.  It needs **hold fire**: on fire at will the idle bomber attacks again by itself within ~10 frames and never slows.
- Orders take ~25 frames in the bot's games, so the STOP goes out before the first bomb (it lets go at 66.6 x speed + 45 from the target).
- **Arena:** one pass on a nano (560 hp) 256 -> 369-416; two bombers kill it in one pass 4 of 4, without the stop 0 of 4 (510-513).
- **Rows, corrected:** the first arena runs (6 mexes / 7-10 winds a pass without a stop) started too close to reach cruise speed.  From 2,100 out (block of 12 mexes,
  first pass): no stop 0 killed in 7 of 7 runs; stop aimed at the target 0-2; aimed 80 past 2.9; 100 past ~3.2 (winds ~3.3).  Data
  `knowledge/combat/bomb_slow_2026-12-22/`.  The user's ~6 a pass is not reached.
- **Why they went home after the nano:** click_army picks one target a run, then waits 90 s (`BOMB_COOLDOWN`).  New: `bar_framework/bomb_pair.lua`.

## 4. Real games (VECH against BANDS_UPG, one each, phi at 10:00)
| Game | phi | Rascals dead by 6:00 | Enemy eco killed by 7:00 |
|---|---|---|---|
| 212023, before | 57.5k v 42.2k, won | - | 1,019 |
| 220646, dodge | 35.4k v 43.3k, lost | 15 | 1,188 |
| 221218, + holds its heading | 48.9k v 51.2k, lost | 15 | 685 |
| 221638, + units on their way to the pack dodge too, no fights over scouts | 38.7k v 27.7k, won | 8 | 449 |

- Early deaths to Grunts fell (one Rascal lost at 3:12 in 221218, five alive in their base until 5:23), but the pack still dies once it chooses a fight.
- **Bombers:** in every game both are lost right after their first or second pass, to Thistles near the target.  Open.

## 5. Moving round the base (question #89, `early_pair` `TOUR`)
Threes of fast units go round the outside of the known buildings in both directions, trim what is exposed, reverse when stuck.  First 20 ground units' position samples
within 3,500 of the enemy base (one game each): **before** 155 in front / 7 side / 5 back, 45-70 elmos a second from 5:00; **after** 104 / 66 / 51, 60-110.

## 6. Bombers (question #88)
They now pick the next target and the way out themselves, and weigh known AA.  Fixed on the way: both take the same route check (the second one always broke off), a nano gets
a run-up too, no STOP below cruise speed (it cancelled the drop), one scout per 2 min.  They still die after 1-3 passes to Thistles: about one nano and 1-3 mexes for 300 metal.
