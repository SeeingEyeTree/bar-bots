# Where does a front saturate? (combat width, questions.md #9)

An arena study, not a game moment: it tests the user's abstraction (`concepts.md`, *combat width*) directly.  Data:
`knowledge/combat/combat_width_2026-12-16/` (`gator2` / `brute` / `wolv`.jsonl, the variant lists, `summarize.py` prints the tables).  Re-run:
`python combat_arena.py run --set ctl --units corgator --vs corgator --ctl-a "$(cat .../variants_gator2.txt)" --budgets 12000 --repeat 3 --cell 3500 --gap 1500 --fight-s 90`
(Brutes / corwolv: budget 24000, cell 4000).

## 1. The point
User 2026-12-16: "There are too many units fighting in one area and it is saturated so adding more to the pile does not help.  You want to
fight over the largest saturated combat width."  Related: "Brutes shoot over each other"; "max 4 deep".

## 2. State of the evidence before this study
- **Earlier arena runs** (`fire2` / `fire4`, Incisors `corgator` vs Incisors on plain FIGHT + focus, equal value): a 1-2 deep line beat an equal
  blob 18 of 18 times, keeping 37-75% of its value; depth 2 kept the most.
- **Corrections.**  `principles.md` said "~50-100 Incisors a side"; the fights were **19 and 38** a side.  And:
- **A bug (found here).**  The referee's fire counters (`c.fire`) were made once per arena *cell* and never reset, so every fight's
  `fire_duty` / `fire_notgt` / ... included all the earlier fights in that cell (`fire_all` grew 1,335 -> 14,675 across one cell's fights).
  Fixed 2026-12-16 (reset at fight start).  Wins and value kept were never affected; the earlier fire-rate numbers (blob ~0.55, line ~0.69) were
  blends and are replaced by the clean ones below.
- **A confound.**  `spread_line` re-places the line at 0.9 x range from the *enemy centre* every 0.5 s, so as the enemy advances the line steps
  back -- it kites.  This study adds `fixed=1` (a line that holds where it stands; the enemy walks in) to separate the two.
- **What fire duty cannot show.**  `fire_duty` counts only units with an enemy in range.  A back-row unit that reaches nothing is not counted --
  and it is exactly the "body, not damage" the concept is about.  New measure: **active share** = firing samples / samples of EVERY armed unit,
  overall and per row (referee `fire_all`, `active`, `fire_rows`).

## 3. Mechanics that should set the saturating depth (unit defs, before the runs)
| unit | weapon | range | radius | |
|---|---|---|---|---|
| corgator (Incisor) | BeamLaser (straight, instant) | 230 | 19 | short range, cannot fire through friends |
| corraid (Brute) | Cannon (vel 7.5/frame, AoE 24) | 350 | 25 | longer range |
| corwolv (artillery) | Cannon, high arc (AoE 56) | 710 | 28 | long range, slow shell |

Two limits on how many rows fire: **reach** (row k stands k x spacing behind the front: rows in reach ~ 1 + (range - front distance) / spacing)
and **lanes** (a straight-fire weapon behind a friend has no clear shot; an arcing one does).

## 4. Experiment: the depth sweep
Side a: N units in a line 1 / 2 / 3 / 4 / 6 deep (frontage = N / depth x spacing) that follows the enemy, plus a blob baseline (`fight_st`) and
held lines (`fixed=1`, and a dense held block).  Side b: the same unit, same value, plain FIGHT + focus fire (a blob).  3 fights each.
Incisors 38 a side (spacing 55), Brutes 40 (70), corwolv 45 (75).

**Expected (written before):** Incisor rows 1 / 2 / 3+ active ~0.6 / 0.4 / <0.2, best depth 2; Brute rows 1-3 fire, best depth 3-4, less blocked
than the Incisor; artillery: every row fires, depth hardly matters.  If narrow lines still win clearly, the win is the kite, not the width.

### Results
Value kept (a / b), wins of 3, active share per row (front = 1) / share of the row's samples with an enemy in range:

| | Incisor | | Brute | | Artillery | |
|---|---|---|---|---|---|---|
| blob vs blob | 0.13 / 0.03, 2 | | 0.10 / 0.02, 2 | | 0.02 / 0.07, 1 | |
| 1 deep | 0.42, 3 | in range 0.33 | 0.50, 3 | in range 0.49 | **0.68, 3** | in range 0.50 |
| 2 deep | **0.62, 3** | .43 .26 | **0.63, 3** | .55 .42 | 0.36, 3 | .29 .29 |
| 3 deep | **0.62, 3** | .52 .32 .17 | 0.61, 3 | .59 .53 .43 | 0.14, 1 | all ~.22 |
| 4 deep | 0.44, 3 | .58 .40 .19 .05 | 0.45, 3 | .62 .58 .47 .26 | 0.04, 1 | all ~.24 |
| 6 deep | 0.26, 3 | .63 .42 .24 .07 .04 .01 | 0.21, 2 | .69 .67 .52 .31 .10 .05 | 0.02, 1 | all ~.21 |
| 6 deep, held | 0.35, 3 | .51 .42 .32 .18 .09 .06 | **0.00 / 0.42, 0** | rows 4-6 in range .27 .07 .03 | 0.58, 3 | .54 .50 .50 .52 .46 .21 |
| 6 deep, held, dense | 0.16, 2 (gap 30) | | 0.00 / 0.30, 0 (gap 40: more rows reach) | | -- | |
| 1 / 2 deep, held | 0.38 / 0.46, 3 / 3 | | -- | | -- | |

Fire duty (in range only) and why not: Incisor blob 0.58 with "no target" 0.22; Incisor 6-deep line "no target" 0.40; **Brute blob 0.88 with
"no target" 0.00**; artillery blob 0.87.  Damage a unit takes per enemy firing sample: Incisor blob 65, lines 27-35; Brute blob 43, lines 24-28;
artillery blob 13, moving lines 3-9, held block 8.  Artillery fire duty: moving lines 0.25-0.40 (mostly "aiming"), held block 0.66, blob 0.87.

## 5. What the results say
- **Reach and lanes both cap the depth, and which one depends on the weapon -- as expected.**
  - Incisor: rows 2-3 are in range 0.52-0.85 of the time but fire far less; their loss shows up as "no target" (the engine does not pick a
    target it has no clear shot at -- a guess at the mechanism, consistent with "blocked" staying at 0.04-0.08).  Rows 4+ are out of reach.
    About 2-3 rows fire.
  - Brute: every row in range fires (active ~0.75 x in range); the cap is reach: rows 1-3 fire, row 4 partly, 5-6 out of range.  A Brute blob
    is never blocked (0.00): **Brutes do shoot over each other** (user's point, now measured).
  - Artillery: every row up to 6 is in range and fires alike: depth is not its limit.
- **Width is capped by the enemy's width.**  A 1-deep Incisor line 2 km wide had only a third of its samples in range -- the ends reached
  nothing -- and kept 0.42 against 0.62 at 2-3 deep.  "The largest width you can saturate" is bounded by the front you are fighting: wider
  than the enemy's front plus reach adds nothing.
- **The win over the blob is width, not the kite** -- for Incisors.  Held Incisor lines won every fight too (2 deep held 0.46, 6 deep held
  0.35).  The kite adds something (2 deep: 0.62 moving vs 0.46 held).
- **Surprise 1: the held 6-deep Brute block lost all three fights.**  Its back rows could not reach (active 0.35), while the Brute blob, which
  is never blocked, wrapped a 490-wide front and fired 2.3x as often.  The held Incisor block won because the Incisor blob blocks itself.
  The same shape wins or loses depending on whether the *enemy* can use its depth.
- **Surprise 2: spacing reduces the damage taken per enemy shot, separately from width.**  Lines took 0.4-0.6x the damage per enemy shot that a
  blob took (splash and misses land on a neighbour in a blob).  The dense held block (same shape, units almost touching) did about as badly as
  the blob (Incisor 0.16 vs spaced 0.35 kept).
- **Surprise 3: for artillery, moving dodges and costs fire at once.**  Moving lines took 3-9 damage per enemy shell (blob 13) -- slow, high
  shells miss moving units -- but fired 0.25-0.40 against 0.66 standing (mostly "aiming": it re-aims after every move).  The 1-deep moving line
  (widest, so each unit only slides) won 3/3 keeping 0.68; deeper moving lines lost; the held block won 3/3 keeping 0.58.  For Brutes, motion
  did not change the damage per shot (24-28 moving vs 29 held): a short, flat shot is hard to dodge.  My Brute dodging guess was wrong.
  **Revised later the same day** (`2026-12-16_facing_concave_exposure.md`): with a better measure (shells landed per enemy shot) moving does
  make Brute shells miss more -- 0.245 vs 0.337 held.  The coarse measure here hid it.

### What more optimal looks like (for these units, ~40 a side, equal value, open ground)
- Short-range direct fire (Incisor-like): 2-3 deep, spaced, no wider than the enemy's front.  Never a blob.
- Medium-range weapons that fire over friends (Brute-like): 2-3 deep spaced lines win; a blob is not a disaster *for them* (0.88 duty) but
  takes 1.6x the damage per shot; a narrow deep block loses to a wider enemy.  The user's "max 4 deep" is close; the data says 3.
- Artillery: depth free; stand still to fire, but do not stand in a pile; a thin line that only slides (or hold and shuffle) is best.

## 6. What it teaches
Added to `principles.md` (*Fighting*): the guns-on-the-contact-front rule, the depth by weapon, the width cap, spacing vs damage per shot, and
moving vs artillery.  New questions (`questions.md` #10-12): does the depth hold against a *line* (both sides spread)?  How should a line be
spaced against splash?  Does a shuffling held line give artillery both the dodge and the fire?

## 7. Abstraction
`concepts.md`: *combat width* revised (the guns that bear on the contact front; three caps -- reach, lanes, the enemy's front) and a new
candidate, *exposure per shot* (density and motion set how much each enemy shot is worth).

## 8. Limits of this test
3 fights per variant; one opponent behaviour (a FIGHT blob with focus fire); same unit both sides; flat ground, no wrecks, no reinforcements,
no rez; the line is placed by an oracle that knows the enemy centre.  Nothing in the bot was changed.  An experiment for later: contest
lines at MAX_DEPTH 3 instead of 4 (`bar_framework/contest.lua`), measured with the tracker's active share in a real game.
