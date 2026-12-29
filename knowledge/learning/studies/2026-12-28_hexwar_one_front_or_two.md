# Hex war, first question: one strong front or two halves against a weak front? (2026-12-28)

**The question.** Both sides have 30 Incisors and the same eco. Theirs are 22 in the middle and a weak front of 8 on one side. Do we lose less eco as one lump or as two halves?
Tool: `hexwar/study_fronts.py` (small map, 60 turns = 3 minutes, 160 games a row, the weak front north and south in turn).

## Expected (written before running)
- **Two halves lose less eco.** `2026-12-26_front_control.md`: with a front of 3-6 times the raid (here 3.75) two halves shut the ground 60% of the time, one lump 40%.
- **But two halves do worse on phi against the 22:** each half is 15.
- Their weak front does more damage when it turns back in time than all in, because it lives longer.

## Result
| We start as | We play | Their weak front | Quarters we lose | They lose | Phi lead at the end |
|---|---|---|---|---|---|
| one lump | one front | turns back | 3.3 +- 0.6 | 6.0 +- 0.9 | +0.030 +- 0.013 |
| one lump | one front | all in, the 22 turn back | 18.1 +- 1.7 | 17.0 +- 1.7 | +0.001 +- 0.037 |
| one lump | two fronts | turns back | 7.8 +- 1.2 | 4.3 +- 0.9 | -0.038 +- 0.017 |
| one lump | two fronts | all in, the 22 turn back | 10.8 +- 1.1 | 14.7 +- 1.5 | +0.081 +- 0.027 |
| two halves | one front | turns back | 3.2 +- 0.7 | 6.7 +- 0.9 | +0.036 +- 0.013 |
| two halves | one front | all in, the 22 turn back | **2.4 +- 0.4** | 18.4 +- 1.6 | **+0.249 +- 0.020** |
| two halves | two fronts | turns back | 6.6 +- 0.9 | 3.2 +- 0.7 | -0.036 +- 0.011 |
| two halves | two fronts | all in, the 22 turn back | 4.0 +- 0.7 | 13.8 +- 1.3 | +0.170 +- 0.018 |

(A full growth tile = 4 quarters. When both their fronts went all in they lost clearly in every row: +0.24 to +0.58 for us.)

## Expected against seen
1. **Two halves lose less eco: half right.** *Standing* in two halves at the start does, if the weak front goes all in: 2.4 quarters against 18.1, and 4.0 against 10.8. Against one that turns back it makes no clear difference.
   *Playing on* as two fronts is wrong there: about twice the eco lost (6.6-7.8 against 3.2-3.3).
2. **Two fronts do worse on phi: right,** by about 0.07 against a front that turns back.
3. **A weak front that turns back does more damage: wrong.** All in it does more against one lump (18.1 against 3.3). But it pays for that: phi is even there, and clearly bad for them against two halves (+0.17, +0.25).

## A candidate, for the user to judge
**Stand apart, fight together:** spread out so every side is covered, then let both groups act as one front when something comes.

## Limits
- "Two fronts" here is my bot's way of playing two: both of equal strength, each choosing its own place, never joining. It also loses 14 : 32 to one front in full games. So this says that splitting *without a rule for joining* costs, not that many fronts are wrong.
- One map, one size of army, no fog, one unit, all at one speed. Nothing here is checked in BAR.
- Next: a rule for joining and splitting (`2026-12-26_many_fronts.md` has the user's), then the same table again.

## Run again with buildings in the way (same day)
New rule (user): a unit can stand on the edge of their growth, but cannot go on to the next tile until the edge one is dead. Same script, all else the same.

| We start as | We play | Their weak front | We lose | They lose | Phi lead at the end |
|---|---|---|---|---|---|
| one lump | one front | turns back | 2.8 +- 0.5 | 7.0 +- 1.0 | +0.051 +- 0.012 |
| one lump | one front | all in, the 22 turn back | 9.5 +- 0.5 | 18.6 +- 1.8 | +0.136 +- 0.027 |
| one lump | one front | both all in | 10.3 +- 0.6 | 44.3 +- 1.8 | +0.563 +- 0.027 |
| one lump | two fronts | turns back | 8.6 +- 1.2 | 3.9 +- 0.8 | -0.047 +- 0.016 |
| one lump | two fronts | all in, the 22 turn back | 9.6 +- 0.9 | 15.0 +- 1.6 | +0.104 +- 0.026 |
| one lump | two fronts | both all in | 10.9 +- 1.1 | 29.6 +- 1.8 | +0.327 +- 0.032 |
| two halves | one front | turns back | 2.7 +- 0.6 | 6.1 +- 1.0 | +0.030 +- 0.014 |
| two halves | one front | all in, the 22 turn back | 2.4 +- 0.4 | 20.0 +- 1.6 | +0.263 +- 0.021 |
| two halves | one front | both all in | 8.2 +- 1.2 | 47.6 +- 1.6 | +0.608 +- 0.024 |
| two halves | two fronts | turns back | 5.9 +- 0.8 | 3.5 +- 0.7 | -0.020 +- 0.012 |
| two halves | two fronts | all in, the 22 turn back | 3.7 +- 0.6 | 12.6 +- 1.3 | +0.160 +- 0.018 |
| two halves | two fronts | both all in | 5.4 +- 0.6 | 37.4 +- 1.7 | +0.495 +- 0.026 |

- **Weak front all in against one lump: about half the damage** (9.5 quarters against 18.1 before), and it now clearly loses on phi (+0.136 for us, was even).
- **The two main findings stay:** standing in two halves but playing as one front loses least (2.4), and playing as two fronts loses about twice as much against a weak front that turns back (5.9-8.6 against 2.7-2.8).
- So the first table overstated how much a weak front can do once it is inside.
