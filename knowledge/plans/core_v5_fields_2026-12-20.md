# CORE_v5_FIELDS: the spine + four fields opening (2026-12-20)

**The point (user):** "I am not sure this is a good layout but I want to try it.  Trying to expand as fast as possible in t1."  The layout is the
user's drawing, `bots/fmp/blueprints/general/spine_fields_v1.lua`.  It follows the 2026-12-19 study, which found the starter line's nanos
over-built (`knowledge/learning/studies/2026-12-19_line_nano_efficiency.md`).  Question #40.

## The layout
- **Spine:** 2 rows x 4 blocks.  Each block is a corvp with 4 nanos at +-72, at a 384 pitch.  The spine axis (blueprint +x) points to the
  enemy and the lab doors face it.
- **Fields:** four fields of 64 squares on the flanks: 10 x 10 each, except one of 9 x 10.  They sit 96 clear of the blocks' nanos, with a
  128 road between the left and right fields.  The squares are numbered in column runs.
- **What goes in a square** (user decisions):
  - a nano when the next square would be in reach of fewer than 2 nanos ("keep slots you are building in range of at least 2 nanos");
  - otherwise mex or wind by need (`LC.WantWind`).
- **Timing:** the shape is fixed, the timing goes by need:
  - The commander opens with lab #1 (the user's build #2) plus a few squares.
  - Blocks open through slot_spine's growth rules.
  - Fields grow as cons drop frames.  A nano turret cannot start a building, so a con drops each frame and the nanos in range finish it.
- **Off:** no starter line, no lanes, no line nano row.

## Expectations (written before the first run; eco_sim vs CORE_v5_NEEDS, 12 min, seeds 1-2)
1. Lab #1 (a corvp) stands a few seconds later than NEEDS' corlab, because it costs more.
2. 5 builders by ~2:30.  By 6:00 there are more nanos per con than NEEDS has, and the idle BP is lower.
3. On the unit ledger, the field nanos are busier than the line nanos were (47-56% over 16 min).
4. The army lab comes earlier: lab #1 is released at ~2:30-3:00, against NEEDS' 4:15 vehicle lab, so army spend by 6:00 is higher.
   This mixes the layout with the timing; a run with `RELEASE_AT` 7650 separates them.
5. Income is lower until ~5-6 min, then doubles faster if the "nano BP is cheaper" idea holds.
6. There is a hard cap.  ~370 mex / wind squares give at most ~350-400 m/s, against NEEDS' ~528 at 10:00.  The fields should fill at
   ~9-12 min; when each field is done is logged.  Growth past that is a later pass.

## Passes
- 0: inert refactor (identical orders for NEEDS).
- 1: fields.lua + slot_spine fixed cells + the line_transition / macro hooks; eco_sim.
- 1b: release timing A/B; the radar ring without an air lab.
- 2: an air lab from the spine; more cons per field by need.
- 3: nano cols / T2 behind the fields; growth past the 8 blocks; nanos converging on defences; ferrying nanos.

## How it is built (pass 1)
- `bar_framework/fields.lua`.  Each field is a line_crew lane:
  - `lane.ordered`: the squares in the drawn order, at most `ORDER_WINDOW` past the first free one;
  - every square names its stop, on the next column of the run;
  - `crew.slotKind` = the nano rule (`F.SlotKind`, `F.Cover`).
  - The commander takes field A; con #1 goes to the spine (block 1's nanos); cons #2-#4 take fields B, C, D.
  - Lab #1 is held (`TileLabHold`, slot_spine `HostHold`) until every field has its con, then released to the army.
  - A con whose field is done takes a free field, or joins the spine.
- **slot_spine fixed lattice** (`env.GridLayout`): origin / axis / pitch 384 / cells in the drawn order.
  - Only the listed cells open.
  - Our own lab or nano standing on a spot is not a blocker (`ClaimStandingLab` takes lab #1 into block 1's slot).
  - `lanes = false`: no T2 lane / crossing slots, because the gaps are the drawing's roads.
  - New GRID option `FLOAT_MIN_INCOME`: the 1000-metal start opened all 8 blocks in 40 s.
- **line_transition** `fields` hooks: `LINE_BOX` = the layout, no line vehicle lab, `SpineGeo` / `GridLayout` from the fields, the spine opens on
  lab #1, `FieldsLabUp` / `FieldsHandOver`.
- **macro_runtime** `FIELDS` option.
- **Check:** with FIELDS off, CORE_v5_NEEDS gives the identical order stream (`ECOSIM_ORDER_DUMP`, seed 1, 12 min, 28,702 orders), and the
  touched test suites pass.

## Results (eco_sim, 12 min, seeds 1-2, medians; A = CORE_v5_NEEDS, B = CORE_v5_FIELDS)
Run 1 had NEEDS' spine `FIRST_LABS = {corvp, corap}`.  Run 2 had `FIRST_LABS` off, so a block's nanos come first, then its lab, as drawn.

| | 4:00 | 6:00 | 8:00 | 10:00 | 12:00 |
|---|---|---|---|---|---|
| income A | 39 | 117 | 298 | 587 | 803 |
| income B run 1 / run 2 | 24 / 17 | 61 / 29 | 149 / 89 | 237 / 180 | 307 / 263 |
| cons A | 10 | 38 | 60 | 97 | 109 |
| cons B run 1 / run 2 | 5 / 4 | 6 / 5 | 17 / 10 | 35 / 24 | 48 / 40 |
| idle BP % A | 5 | 5 | 16 | 37 | 41 |
| idle BP % B run 1 / run 2 | 15 / 3 | 32 / 16 | 26 / 27 | 41 / 34 | 52 / 44 |

Doubling time 6-12 min: A 2.58, B 3.85 (run 1) / 2.28 (run 2, from a much lower base).

**Unit ledger, B run 1, seed 1, whole game:**
- field nanos 42% busy: 45% "wait" (nothing in reach), 15% wind, 13% mex, 11% stall;
- spine nanos 55% busy.

**Field cons:** roughly a third of their sampled time walking, with walks of 375-460 between stops.  Most of field A's columns run the same way
(down, down, down, down …), so each one starts with a walk back to the top.

Against the expectations:
1. Lab #1 at 0:45: as expected.
2. 5 builders by 2:30 (yes), but far fewer cons than A afterwards (no).
3. Field nanos (42%) were **not** busier than the line nanos (47-56%).
4. The army lab came earlier (lab #1 released 3:08), but army spend by 6:00 was lower, because the income was lower.
5. Income lower to 6 min: yes.  The faster doubling showed only from a low base.
6. The cap was not reached.

**What this says.**
- The binding constraint is frame droppers, not build power.  A nano cannot start a building, so a field grows at its one con's placement
  rate, and the 3-4 nanos beside it wait for the next frame.  The line bot had 38 cons by 6:00 placing frames in parallel.
- The spine's con supply after the release is the spine's own target (CONS_MIN 2 ...), so nothing adds cons to the eco.
- With FIRST_LABS off the second lab waits for block 2's nanos.  It came at 7:00 against 2:36 in run 1, so the army side is starved too.
- Not understood yet: how much of the gap is the con count, how much the walk-back order of the drawn runs, and how much the release timing.
  These need separating before any tuning.

## Pass 2 (user: "The first lab should be a bot lab they are cheaper and the cons are cheeper, try and do the fixs need")
**Changes**
- **Lab #1 is a corlab** (`LAB1_NAME`): 470 m against 570 for the vehicle lab, and its con (corck) is 120 m against 145.  The corck builds
  faster but walks slower (34.5 against 51).
- **Cons by need**, `CONS_PER_FIELD`:
  - a field takes cons while it has room (`MIN_FREE` free squares per builder);
  - a new con goes to the field with the fewest builders;
  - several cons share a field's run, each placing its own frames (line_crew skips "guard the leader" on ordered lanes);
  - lab #1 keeps making cons while a field has room, like NEEDS' starter lab.
- **`SPINE_CONS`**: the spine gets a con whenever fewer than this many of lab #1's cons are alive.
- **`NANO_UM` / `NANO_BANK`**: the nano rule waits while metal is stalled.  Every field starting with 2 nanos (about 1.4k metal for 3 fields)
  stalled the opening at 21 m/s for 2 minutes.
- **`LINE_WIND_RULE = "tandem"`**: the bank-fraction rule built winds with the energy bank at 100% while metal stalled, because the stalled
  builders' energy pull reads high.
- **`GROW_BLOCKS`**: each field grows outward in blocks of its own size when it nears done.
- **`SPINE_GROW`**: the spine adds rows toward the enemy past the drawn 4 (slot_spine fixed lattice `grow`).
- **Run order:** `RUNS = "serpentine"` was tried.  It was not better than the drawn order in eco_sim (income 10:00 344 vs 362), so the drawn
  order stays.

**Results** (eco_sim, 12 min, seeds 1-2, medians, income m/s; NEEDS 39 / 117 / 298 / 587 / 803):

| FIELDS | 4:00 | 6:00 | 8:00 | 10:00 | 12:00 | cons 6:00 |
|---|---|---|---|---|---|---|
| 3 per field, bank-fraction rule | 23 | 84 | 192 | 319 | 427 | 15 |
| 3 per field, tandem | 29 | 95 | 203 | 346 | 477 | 17 |
| 5 per field, tandem | 26 | 85 | 237 | 439 | 637 | 22 |
| **8 per field, tandem** (the bot now) | 28 | 93 | 272 | 514 | 778 | 28 |

With 8 per field the 6-12 min doubling time is 2.47 min against NEEDS' 2.58, and army spend at 12:00 is 588 against 526, with 78 cons
against 109.

**Unit ledger, seed 1, 12 min:**
- field nanos 56% busy (pass 1: 42%), 83% at 6:00, "wait" again 30-42% from 8:00;
- spine nanos 81% (pass 1: 55%).

**Still behind:** the opening, 28 vs 39 m/s at 4:00 and 93 vs 117 at 6:00, with 185-211 metal unspent at 2:00.

## Real games (10 min, single server, vs CORE_T1G, close spawns)

| | income 10:00 | army 10:00 | phi 10:00 | result |
|---|---|---|---|---|
| game 1 (20261220_121802) | 166 vs 391 | 8.5k vs 11.3k | 11.5k vs 29.1k | lost |
| game 2, pad fix (20261220_122352) | **471 vs 336** | **23.1k vs 8.8k** | **47.4k vs 18.5k** | **won** |

**Game 1:**
- Con #2 took 111 s.  Con #1, handed to the spine on lab #1's pad, built block 1's nanos from there.  A factory starts its next unit
  only once the last one is off its pad (`game_mechanics.md` 2.5; eco_sim does not model it).
- The fix: a spine-bound con drives off the pad first (`FLD.ExitPoint`, a MOVE 190 past the door), then joins the spine.

**Game 2:**
- cons out at 1:33 / 1:58 / 2:21 / 3:22 (NEEDS' real game: 1:37 / 1:50 / 2:40 / 3:11);
- the fields grew outward from 7:18;
- lab #1 went to the army at 8:07 with 31 cons in the fields;
- 30 nano squares by 10:00;
- weakness flags: `slow_builds` (42 builds over 20 s), `build_mistakes` 1.9%, `nanos_idle` (3 minutes after 6:00).

**Against NEEDS** (both vs CORE_T1G; tracker `metal_inc_avg`):
- FIELDS game 2: 34 / 94 / 219 / 396 m/s at 4 / 6 / 8 / 10 min;
- NEEDS (20261217_112025): 56 / 144 / 267 / 485 m/s;
- phi at 10:00: NEEDS 50.6k vs 12.9k, FIELDS 47.4k vs 18.5k.

So FIELDS still trails NEEDS, most of all in the opening, as in eco_sim.  These are single games and not a verdict.

## Pass 3: T1 eco for longer, metal : energy : BP in ratio (user 2026-12-20)
**The point (user):** "See if you can find more improvments ... the main thing is you should be able to spend on t1 eco for longer", and
"You want to try and stay near the right energy metal bp ratio for the eco."

**What the 20-min eco_sim showed** (seed 1, `ecosim/runs/fld20`):
- The mex + wind spend is flat at ~5k per 2 min (~43 m/s) from 8 to 14 min, while income grows 350 -> 1090 m/s.  The eco share of the
  spend falls 59% -> 41% -> 29% -> 16%, and the army takes the rest.
- BP is over-built for the eco and in the wrong place:
  - 84 cons, but only 32 may be in the fields (`CONS_PER_FIELD` 8);
  - the cons are 60-73% idle from 10:00: the spine's float con target (`FLOAT_CONS_PER_INCOME` 75) plus 3 residents per block;
  - BP 32.6k at 12:00, 51% of it building, for 711 m/s;
  - of 53k metal of eco spend by 16:00, 29k went to BP (cons, nanos, labs) and 24k to mex + wind.
- Metal pull is about equal to income (no metal stall), and ~7% of the energy is wasted (400-900 e/s, 8-14 min).
- The fields stop: `GROW_BLOCKS` 2, so A and B are done by 14:00 and their cons join the spine.
- After 14:46 the 3000 unit cap: the sim's army never dies, so `[CAP]` reclaims T1 eco, and with no T2 path income falls to ~220.  This is a
  sim artefact in size (no losses), but T1 eco is many units: ~1.2k squares plus nanos.

**Reading:** a square adds one of the three: a mex adds metal, a wind energy, a nano (or a con) BP.  The fields are short of frame
droppers while the spine has idle ones, so the eco's BP is short where it is needed and over-built where it is not.

**Change 1** (fields `BORROW`, `CONS_PER_FIELD` 16, `GROW_BLOCKS` 8):
- A field with room borrows a free spine con through the con broker (`CB.TakeAny`, pool `spine-ground`), and gives it back when no field has
  room.
- The fields keep growing outward to the map edge.

**Expected** (eco_sim 20 min, seeds 1-2, against fld20):
- the mex + wind spend per 2 min rises with income instead of staying flat;
- con idle falls from ~65% to under 40% at 10-14 min;
- income at 12:00 rises from 844 to ~950;
- fewer new cons are made (the idle ones are used);
- the unit cap comes earlier, because there are more T1 squares.

**Results** (eco_sim, 20 min, seeds 1-2, median income in m/s at the minute mark; NEEDS 12:00 911, 14:00 1324):

| FIELDS | 8:00 | 10:00 | 12:00 | 14:00 |
|---|---|---|---|---|
| pass 2 (8 per field, 2 grow blocks) | 349 | 587 | 844 | 1084 |
| 16 per field, 8 grow blocks (borrowing never fired) | 407 | 751 | 1122 | 1393 |
| + 24 per field, borrow before a new con | 408 | 813 | 1223 | 1471 |
| **+ `LINE_WIND_SPILL` 0.95** (the bot now) | 510 | 906 | 1454 | 1673 |
| + `COVER_MIN` 1 | -- | 1005 | 1493 | 1654 |

- Con idle at 10-12 min: 60-67% -> 3-28%.  Energy wasted 2-3k -> ~250 e/s.
- The mex + wind spend per 2 min now rises with income (8.6k -> 18.7k at 10-12 min, was 9.4k flat).
- Lab #1 goes to the army at 10:08 (pass 2: 8:39 / 6:17).  Army spend by 6:00 is much lower, so the real game has to show whether that
  is safe.
- Borrowing is small: 9 borrows in seed 1.  Lab #1 still makes most cons while the fields want them.
- **The wind rule was the bigger lever.**
  - At 12:00 the tandem ratios were equal (metal 1.21, energy 1.20), so mex or wind was a coin flip.
  - But energy storage is 6.6k: surplus energy spills, while surplus metal banks, and the metal bank (10k / 60 s) counted as income.
  - A spilling resource is not the scarce one, so: no wind while the energy bank is over 95% and income is above pull.
- **BP in the fields** (unit ledger, seed 1):
  - field nanos 34 -> 68 from 9 to 12 min, with the busy-equivalent flat at ~19 and "wait" 33% -> 67%;
  - the nanos stay behind as the fields grow outward, and each new frontier needs its own 2;
  - `COVER_MIN` 1 cut the nano spend ~30% with about the same income: no clear difference, so the user's rule (2) stays.
  - Moving BP to the frontier (reclaiming the nanos left behind, or ferrying them) is the open question.
- **The unit cap ends T1 here.**  At 12:52, 85% of 3000 units: ~1.2k field squares + ~150 nanos + the sim's never-dying army.  `[CAP]`
  ECO_ONLY then reclaims T1 eco, and with no T2 path income falls to ~240.  T1 eco is unit-dense: 0.84 eco units per m/s (13:00: 1.45k eco units, 0.9k
  army, 0.13k cons).  That is the limit T2 (moho, fusion) lifts.  What a T1-only bot should do at the cap is not decided (the user's call).

**Real game 3** (`game_results/20261220_135939`, 12 min vs CORE_T1G, the pass-3 bot):
- Won on phi at the end (end score 65.6k vs 62.6k), but from far behind: phi at 6:00 1.1k vs 10.1k, because the army came late.
- Income (tracker `metal_inc_avg`) at 6 / 8 / 10 / 12 min: 99 / 330 / 423 / 525 m/s, against T1G's 112 / 216 / 389 / 735.  The sim had 151 /
  510 / 906 / 1454.
- Flags: `metal_float` (bank at 90%+ of storage in every snapshot after 8:00), `slow_builds` (115 builds over 20 s), `build_mistakes` 2.5%,
  `no_early_warning`.
- **Why the fields were slow:** the builders were walking.
  - 14 of 30 at 8:15, 33 of 49 at 9:45, 58 of 79 at 11:45.
  - In a field's status row, 10 cons of field B were all heading for stop 50, and 6 of field C for stop 27.
  - NextStop sent every builder of an ordered lane to the first free square's stop.  In the engine 10-20 cons crowd one point between
    buildings; eco_sim lets units overlap, so it never showed there.
- **Fix:** a builder takes the first free square whose stop no other builder of the field is heading for, within `ORDER_WINDOW` (line_crew
  NextStop, ordered lanes only).
  - eco_sim: about the same (12:00 1550 vs 1502), as expected, because the sim has no crowding.
  - The measure is the real game: builders walking after 8:00 should fall from 50-75% to under 35%.

**Real game 4** (`game_results/20261220_140335`, with the stop spread):
- A draw on phi (`phi_tied`; end score 44.4k vs 57.8k).
- Income at 6 / 8 / 10 / 12 min: 99 / 236 / 271 / 384, against T1G's 111 / 192 / 367 / 652.
- Builders still walking: 54 of 69 at 11:15, with field B's 18 cons all heading for stop 12 and field C's for stop 17.
- **The real cause:** a square behind the front that was lost (raids: 8 cons lost, 28 retreats) became "free" again, and the ordered window
  counts from the first free square.  So one lost square:
  - pulled the whole field back to it (the spread had nothing else free in the window to give);
  - blocked every square more than `ORDER_WINDOW` past it until it was rebuilt; with an enemy or a wreck on it, the field stood still.
- **Fix:** line_crew marks a square `lost` when something that stood (or was going up) on it is gone.  The ordered window counts from the
  front, the first free square never built.  A lost square is rebuilt by a builder in reach of it, or by one builder sent to its stop.
  The sim has no losses, so eco_sim is unchanged; the real game is the measure.

**Real game 5** (`game_results/20261220_140700`, with the front-anchored window):
- Income at 8 / 10 / 12 min: 206 / 445 / 707, against T1G's 192 / 335 / 602 (the best FIELDS real game yet).
- Lost on phi at the end (45.0k vs 55.1k; the end score was tied, 65.6k vs 64.7k).  phi at 6:00 was -268 vs 10.7k: no army.
- Builders still walking 54 of 75 at 11:15, with 82+ "did not reach stop in 20 s" rows.  Not understood yet.  Possible causes: the filled
  field blocks paths (squares at a 64 pitch; the field's buildings are 48 / 64 wide); the corck is slow (34.5).
- **User review (2026-12-20):** the opening breaks the basic rules of building.  Study `knowledge/learning/studies/2026-12-20_how_to_build_the_opening.md`
  (question #41): builders spread over 5 one-builder sites, lone 62-s nanos, the commander never helps con #1 (`Con1BuildsNano` looks in the
  field crew), and block 1's nanos have no eco in reach.  The baseline is CORE_v5_NEEDS, not beating CORE_T1G.

**Pass 4: the opening** (study `knowledge/learning/studies/2026-12-20_how_to_build_the_opening.md`, part 8).
- Options: `RUNS "near"`, `PICK "near"`, `NANO_HELP`, `FRAME_HELP 3`, `SPINE_FIRST_NANOS 1` / `SPINE_AGAIN 40`, the commander helping a spine
  con #1, `NANOS_HELPED 1`.
- eco_sim 3 / 4 / 5 / 6 min: 32 / 58 / 109 / 187 m/s (NEEDS 33 / 65 / 112 / 166).
- Real game 6 (`20261220_151241`): lost.  The eco was ahead at 6:00 (142 vs 110), but the army was ~0 against 3-8k at 6-8 min.  Commander
  killed at 10:06.
- **Where FIELDS stops (user):** the layout puts the BP out of the labs' reach, so it cannot turn to army by need.  The next bot, STACK,
  builds concentrated, dual-use BP: the nano columns from the start, doing every job (question #49).

## Next (not done)
- Cons by need per field: several cons per field, each taking its own column run.  Measure field-nano wait and income against cons per field.
- Run order: alternate the column runs (serpentine), or keep the drawing's order and measure the walking separately.
- Release timing: `RELEASE_AT` A/B.
