# Staggered rows, and how often to re-order a formation

Follow-up to `2026-12-16_combat_width.md` and `2026-12-16_facing_concave_exposure.md`.  Arena, same set-up.

## 1. The points (user 2026-12-16)
- "One thing to try with line/concave is having the further back rows offset by the spacing.  So the first row is -55 0 55 say the row behind
  it is at -27.5, 27.5, 82.5.  Just putting them in a jagged pattern instead of right behind each other to use the gap between units."
- "re-issuing MOVE to its slots every 0.5 s, seems wrong to me: the unit will constantly be moving in spot and changing directions when you
  generally want to pick a direction and not move very far off that path in one step."
- (After watching the friendly-fire replay) "the units somehow managed to die without the enemy even shooting them.  The gains from exposure
  can largely be gained from just good formations / general rules."

## 2. What the referee did until now
`spread_line` gives every unit a MOVE to its slot every 15 frames (0.5 s).  The slot is computed from the enemy centre, so it shifts whenever
the enemy moves.  Nothing measured how the units actually moved.  New: motion stats per unit every 0.5 s (moving share; *reversals* = a step
turned more than 90 deg from the previous one; path length), the count of line orders, and `deadband=d` (re-order only when the slot has moved
more than d from the last order).  `stagger=1` (odd rows shifted half a gap) existed but was never tested.

## 3. Expected (written before the runs)
- **Stagger.**  Incisors (straight beams, lanes matter): rows 2-3 fire more (row 2 active ~0.26 -> 0.35+), "no target" falls, value kept
  rises a little, and the gain grows with depth (3 deep > 2 deep).  Brutes (fire over friends): little change.
- **Re-ordering every 0.5 s.**  The user is probably right: units near their slot get a new point a few elmos away each time and turn to it,
  so many small steps reverse (I guess 20-40% of moving steps).  A deadband cuts the orders and the reversals.  Its effect on the fight is less
  clear: less turning may raise fire duty a little, but part of the "moving line dodges Brute shells" result (0.245 landed per enemy shot vs
  0.337 held) may BE this jitter -- if so, the deadband line gets hit more.

## 4. Results
Data: `knowledge/combat/combat_width_2026-12-16/st_g.jsonl`, `st_g2.jsonl` (Incisors, 38 a side, vs a blob), `st_b.jsonl` (Brutes, 40);
`sum4.py` there prints the tables.  3 fights per variant per run.

### Stagger
| Incisors vs blob | kept, plain | kept, staggered | rows active plain | rows active staggered |
|---|---|---|---|---|
| 2 deep, gap 55 | 0.61 | 0.62 | .42 .26 | .42 .25 |
| 3 deep, gap 55 (two runs, 6 fights) | 0.57 / 0.58 | 0.66 / 0.61 | .52 .33 .18 / .49 .30 .13 | .52 .30 .11 / .53 .31 .10 |
| 2 deep, gap 80 | 0.55 | 0.54 | .30 .20 | .31 .18 |
| 3 deep, gap 80 | 0.54 | 0.50 | .46 .30 .07 | .47 .29 .11 |
| Brutes 3 deep, gap 70 | 0.56 | 0.59 | .62 .56 .36 | .61 .54 .45 |
- **The lane idea did not show for Incisors.**  Staggered back rows did not fire more -- not at 55 apart (17 elmos clear between two 38-wide
  Incisors) and not at 80 (42 clear).  3 deep at 55 kept a little more staggered (0.61-0.66 vs 0.57-0.58), but not through the back rows
  firing, so if it is real it is something else (a guess: a shot that misses a front unit flies on into a gap instead of into the unit behind).
- **Brutes:** row 3 fired more staggered (0.45 vs 0.36) and kept about the same.  They fire over friends, so lanes should matter least for them;
  this may be noise or the extra reach of a half-gap sideways shift.
- **Why don't staggered Incisor back rows fire?**  Not known.  Candidates: the engine's friendly-fire check is wider than the gap (BAR's
  avoid-friendly test allows for aim error); at any angle off straight ahead the line of fire crosses a front unit anyway; or the back rows are
  short of reach more than of lanes (row 2 was in range only ~0.5-0.6 of the time in the first study).  A test that separates them: one unit
  behind a two-unit gate of known width, firing at a fixed target, with the gate width swept.
- **Wider spacing cost more than stagger gained:** gap 80 kept 0.50-0.55 against 0.57-0.66 at 55 -- the line got wider than the enemy
  (combat width's third cap).

### Re-ordering every 0.5 s
| | moving share | reversals (> 90 deg) per moving step | line orders per unit-minute | mean speed when moving (top) | kept |
|---|---|---|---|---|---|
| Incisor blob (FIGHT) | 0.55 | 0.07 | -- | 53 (85) | 0.14 |
| Incisor line 2 deep, re-order every 0.5 s | 0.93 | 0.01 | 119 | 48 | 0.61 |
| same, deadband 40 | 0.92 | 0.01 | 52 | 48 | 0.61 |
| Brute blob (FIGHT) | 0.26 | 0.10 | -- | 39 (72) | 0.01 |
| Brute line 3 deep, every 0.5 s | 0.86 | 0.03 | 120 | 39 | 0.56 |
| same, deadband 40 | 0.82 | 0.04 | 30 | 39 | 0.50 |
- **At the 0.5 s scale the units are not turning back and forth:** 1-4% of moving steps reverse (the blob, 7-10%).  They move ~90% of the
  time at about half their top speed: the slot keeps moving because the enemy keeps moving.
- **A deadband cut the orders by 55-75% and changed little:** Incisors the same; Brutes kept a little less (0.48-0.50 vs 0.56-0.59) and were
  hit a little more (0.30 vs 0.28 shells landed per enemy shot) -- a weak hint that the constant re-ordering helps them dodge.
- **What this cannot see:** a hull swinging inside half a second.  The user's point -- pick a direction, do not jitter around a slot -- is not
  refuted, only not seen at this resolution.  Next: sample a subset of units every 2-3 frames (heading and speed), and try a "leg" order
  (MOVE to the slot plus where the slot is heading, ~2 s ahead) against slot-chasing.

## 5. What it teaches
- A staggered second row is not the free lane it looks like for straight-fire weapons at normal spacing; the measured gain is small and its
  cause unclear.  *measured* (no effect on back-row fire).
- Re-ordering a moving formation every 0.5 s did not make units dither at the scale measured; half the orders can be dropped with little
  effect, which matters for CPU at 300 units a side.  *measured*.
- Unknowns go to questions.md (#17 the gate test, #18 leg orders and fine-grained motion).
