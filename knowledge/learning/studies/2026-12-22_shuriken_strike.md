# Shurikens used to win a ground fight (2026-12-22, question #87)

## 1. The point (user)
> "make 2 right after the first 2 bombers and they can be used to stun a unit and then run away if there is no aa ... stun one enemy group and that gives the
> ground units enough of an advantage to kill them easily ... only when there is a decent picture of what is there"

> "you don't want them to go too far past the ground units.  There is no point stuning something the ground units can't kill and the wider you spread them the
> more likely it is they die to aa or figs.  You using them in one small area to win that fight.  As hit and run as possible."

## 2. The rule (`bar_framework/defence/stun_wing.lua` `STRIKE`; needs no raid at home)
| Condition | Value |
|---|---|
| Target within reach of one of our ground units | 400 |
| Our ground units there worth, of theirs | 0.5 x at least |
| Worth it: metal there, scouts not counted / ours at most | 100 / 3 x theirs |
| Shurikens | 1.25 x the number needed, never under 2 (2 = one tank or Grunt; two Grunts need 3) |
| In sight now, of the area round the target (radius 400) | 45% |
| No AA known within / no commander within / no fighter within | 1200 / 900 / 1500 |

- They line up 120 behind our ground units, go in, and leave the moment everything in reach is stunned.  Again after 4 s.
- Up to 4 fly 300 behind the early raid pack; from home a target is 40 s away.  A raid at home calls them back if they are enough for it.
- The pack counts a stunned enemy at 0.15 of its worth, so it turns on it (`early_pair.lua`).

## 3. Arena (`--set skirm`, control `wing`; both sides plain FIGHT; data `knowledge/combat/strike_2026-12-22/`)
Metal killed minus lost, +- standard error (h2, p2, p3, v1-v3; small rule changes between the runs):

| Ours | Against | Shurikens stay out | Hit and run | Fights each |
|---|---|---|---|---|
| 4 Gators + 8 Shurikens (enough for all 5) | 5 Gators | -330 +- 34, won 0 | **+136 +- 83, won 9** | 14 |
| 4 Gators + 6 (one short) | 5 Gators | -251 +- 22, won 1 | -181 +- 63, won 7 | 32 |
| 2 Gators + 4 | 3 Gators | -165, won 1 | +43, won 6 | 14 |
| 2 Gators + 4 | 5 Grunts | -83 +- 32, won 1 | +43 +- 58, won 4 | 8 |
| 4 Gators + 6 | 12 Grunts | +101 +- 94, won 3 | +344 +- 80, won 7 | 8 |

- **Enough for the whole group, or nothing much**: 8 against 5 Gators turns the fight; 6 shows no clear gain in 32 fights.
- Hit and run lost 0-0.3 Shurikens a fight.  Staying until they are dead was not told apart from it (8 fights each).
- The pair (q1, 5 fights each): 5 Rascals + 2 against one Gator win 3 of 5, without them 0 of 5.  Against 2 Gators they stay out, as they should.
- With one Thistle there: no strike in 10 fights.
- 1 Gator + 2 against 1 Gator: no strike in 8 fights, most likely too little in sight (a Gator sees 330).

**A trap in the first runs:** Shurikens that nobody ordered still shot whatever came near, so "stunned" seconds showed up although no strike had launched.  The
control now holds fire.

## 4. Limits
- The arena knows every enemy; a real fight has AA nobody has seen yet.
- Only the early pack is followed.  Later fights are helped only within 2000 of where the Shurikens wait.
- Same metal in more Gators was tried only once and against another control (3 Gators, no Shurikens): not compared.

## 5. Real game
CORE_v5_BANDS_VECH against CORE_v5_BANDS_UPG, one game each:

| Game | phi at 10:00 | Strikes | What it showed |
|---|---|---|---|
| 20261222_222727 | 38.3k v 53.6k, lost | 19, 3 hits | 14 at lone Rascals, several at the same one -> one strike a place, no scouts, MIN_V, MATE_MAX |
| 20261222_223044 | 38.8k v 29.4k, won | 0 | the pair waited at home for lone raiders that "need 4" -> only a raid they are enough for holds them |
| 20261222_223432 | 40.8k v 29.5k, won | 0 | they went along with the raid 5:43-6:57; no fight there they were enough for |

**No strike has won anything in a real game yet**; the wins are not from strikes.  By 5:43 most of the opening pack is dead, so there is little left to help.
