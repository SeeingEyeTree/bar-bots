# Lines hit from the side, concaves, and what "exposure" is made of

A follow-up to `2026-12-16_combat_width.md`, same arena, same day.  Data: `knowledge/combat/combat_width_2026-12-16/` (`g_vsline2`, `g_cc`
side-on and concave vs a line; `g_vsblob`, `g_vsblob2` concave vs a blob; `g_exp` / `b_exp2` / `w_exp` shot stats; `g_hold*` / `b_hold`
hold-fire tests).  Units 38 Incisors or 40 Brutes or 45 corwolv a side, equal value, open ground.

## 1. The points (user 2026-12-16)
- "Lines are generally good but there is one risk to them.  If you have your units in a line and the enemy engages in a perpendicular line then
  it can go poorly since the units are not grouped facing the enemy.  Do a few checks with how lines engage."
- "Also look into concaves.  I think concaves fighting into the enemy is good to get the most of your units shooting and less of theirs."
- "What is the exposure suggestion?  Is it dodging and avoiding aoe?"

## 2. New arena tools (referee options of `spread_line`, all opt-in)
`turn=90` (a held line whose long axis points at the enemy -- the enemy meets its end), `react=s` (after first contact it pivots to face the
enemy, s seconds later), `concave=<span degrees>` (each row bent into an arc, ends toward the enemy), `near=1` (an advancing line that closes on
our nearest unit -- the line-shaped opponent; `combat_arena.py --ctl-b`), `holdfire` (a side that never shoots).  Shot stats per side hit:
hits, full hits (>= half the shooter's shell damage; smaller = splash), damage that counted (overkill removed).  Widgets get no attacker /
weapon / projectile in UnitDamaged, so shells are classed by size; this does not work for beams (their damage comes in small ticks).

## 3. Expected (written before the runs)
Side-on: a held line that never turns loses badly; a 2 s pivot loses less, 5 s more; facing lines about even.  Concave vs a blob: beats a
straight line, more of ours in range, theirs the same.  Concave vs a line: our ends wrap theirs -- more of ours, fewer of theirs firing.

## 4. Results

### Lines hit from the side (Incisors vs an advancing 2-deep line; 3 fights each)
| our line | wins | kept ours / theirs | in range ours / theirs |
|---|---|---|---|
| held, facing | 2 | 0.12 / 0.08 | 0.60 / 0.64 |
| moving, facing | 2 | 0.11 / 0.03 | 0.69 / 0.66 |
| held, side-on, never turns | **0** | **0.00 / 0.44** | 0.31 / 0.46 |
| side-on, pivots 2 s after contact | 1 | 0.05 / 0.11 | 0.52 / 0.52 |
| side-on, pivots 5 s after contact | 1 | 0.03 / 0.09 | 0.52 / 0.54 |
The user's risk is real: a line caught side-on and left there loses the fight outright (half our units ever in range against 0.46 of
theirs).  A line that turns to face recovers to about even -- and 2 s vs 5 s made no difference here.  *Caveat:* "contact" fires when the first
of our units has an enemy in range, which for a column pointing at the enemy is early (the enemy still has to close), so the pivot was mostly
done before the main contact.  A real flank -- an enemy that appears already in range on the side -- is untested.

### Concaves
- **vs a blob** (6 fights each, two runs): moving straight line kept 0.62-0.63; concave 90 deg 0.67-0.71; concave 180 deg 0.61-0.65.  The 180 deg
  concave put more of ours in range (0.69-0.71 vs 0.51-0.52) and more firing (active 0.42-0.43 vs 0.32), but **not fewer of theirs** (0.72-0.74
  vs 0.74-0.77): a round blob's whole edge faces the arc.  Held: concave 180 0.39-0.49 vs straight 0.47-0.49.  A small gain at most.
- **vs an advancing line** (8 fights each, two runs): moving lines all won 4-5 of 5, concave or not (0.25-0.28 kept).  Held: concave 180 won
  8 of 8, straight 3 of 8, concave 90 2 of 8.  *Caveat:* the advancing line steers at our nearest unit, which for a concave is a horn -- it may
  have faced one horn while the other flanked it.  That is either an artefact of my opponent or the real way a concave baits an attacker; not
  separated yet.
- **So:** the concave's gain is real but modest next to the gains of "not a blob" (0.13 -> 0.62) and "facing the enemy" (0.00 -> ~even).  The
  user's "more of yours, less of theirs" holds for the first half against a blob; the second half was not seen.

### What "exposure" is made of (damage a side takes, split three ways)
| | landed shells per enemy firing sample (misses) | units hit per landed shell (splash) | own damage per enemy hp killed (friendly fire) |
|---|---|---|---|
| Brute blob | 0.415 | 1.59 | 0 |
| Brute line, held, gap 70 | 0.337 | 1.41 | -- |
| Brute line, held, gap 40 (dense) | 0.388 | 1.59 | -- |
| Brute line, moving | **0.245** | 1.42 | -- |
| artillery blob | 0.048 | 2.50 | -- |
| artillery line, held, spaced | 0.029 | 2.37-2.49 | -- |
| artillery 1-deep line, moving | **0.011** | 2.15 | -- |
| Incisor blob (FIGHT, with or without focus; also the raid-style move_through) | (beams: not classed) | | **0.55-0.79** -- 5-25 of 38 lost to themselves |
| Incisor dense 6-deep block | | | 0.08-0.11 |
| Incisor spaced line (1-2 or 6 deep, gap 55) | | | 0.01-0.03 |
- **Misses are the biggest part for shells.**  Against Brutes, a spaced held line got hit by 0.81x the shells a blob did (a miss in a blob
  lands on a neighbour), a moving line by 0.59x.  Against artillery: held spaced 0.6x, a moving thin line **0.23x**.  This revises the first
  study's "motion did not help against Brute shells": by the better measure it does (0.245 vs 0.337 landed per enemy shot).
- **Splash is the smaller part.**  A Brute shell landing on a blob hits 1.59 units (splash ~10% of the damage); on a spaced line 1.25-1.42.
  Artillery shells hit 2.1-2.8 units whatever the spacing (area 56 against a gap of 75: a shell between two units hits both); spacing at 40
  made no difference to the count.
- **Friendly fire is the hidden part, and it is huge for beams.**  An Incisor blob killing a target that NEVER shoots back (hold fire)
  did 0.55-0.79 damage to itself per enemy hp it killed and lost 5-25 of its 38 units.  It was the same with focus fire, without it, with the
  raid-style move-through control, and against hold-fire Brutes (whose deaths harm nothing: a Brute blob in the same test took 0) -- so it is
  the Incisors' own beams, not death explosions.  Spaced lines: 0.01-0.03.  This is also why an Incisor blob in the earlier fights "took 1.4x
  the damage the enemy could deal".  Why the beams hit friends when the engine mostly refuses blocked shots: a guess -- a beam lasts several
  frames and units move into it.
- **Overkill** (damage beyond a unit's remaining hp) was 4-7% for Incisors and Brutes and 13-17% for artillery, whatever the formation.

## 5. What it teaches (principles.md, *Fighting*)
- A line has a facing; its width only counts toward the enemy.  Caught side-on and left there, it loses outright; turning to face recovers it.
- A concave helps a little (more of ours in range); facing and not piling up matter much more.
- Exposure = misses + splash + friendly fire.  Spread units make the enemy miss (and a miss in a pile lands on a neighbour); moving makes slow
  shells miss more; splash adds a little; and some weapons shoot their own side in a pile.
- **For the bot (to check in a real game, not yet):** Incisor raid groups that bunch up are probably killing themselves -- the arena says an
  Incisor blob loses a third of its own hp to itself even against a target that does not shoot back.  This may be part of the low fire rate /
  poor trades in real fights (questions.md #3).  First thing to measure: damage our units take when no enemy is within range of them.

## 6. Abstraction
- *Combat width* gets a facing clause: the frontage that counts is the one facing the enemy; a line turned away has the width of its end.
- *Exposure per shot* is decomposed (misses / splash / friendly fire) and revised in `concepts.md`.

## 7. Limits
3-5 fights per variant; one unit type per side; the opponents are referee scripts (a FIGHT blob, an advancing line that steers at our nearest
unit); open ground, no wrecks; shot classing by damage size (two shells landing together on one unit look like one; beams are not classed).
Nothing in the bot was changed.
