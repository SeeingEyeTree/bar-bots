# Spine upgrades T1 -> T2 -> T3 (2026-12-21, question #64)

## The point (user, 2026-12-21, about CORE_v5_BANDS)
> "The spine does a good job of spending in t1 eco but when t2 eco starts to ramp it can't spend.  What needs to be worked on is unit cap of
> the army and actually scaling bp for t2 and t3 units ... it can be a new build of any phase, it can start only expanding by adding phase 3
> for example instead of keep adding on 1 and then upgrading them ... How you do a t2 upgrade is you add bp around the lab that exists, once
> all the bp is up you eat the other labs for metal and then add in the t2 lab ... So it is normal expand, add bp, then add lab.  Part of the
> issue is getting a con in the right spot, the easiest solution is to just make the right con there, there is a lab for it ... t1 air labs
> are going where the t2 lab should be; they go where a t1 vech or bot lab would go, they can fit ... You need to have an idea of 'ownership'
> for each nano since nanos overlap a lot.  You don't control them, just make sure there is enough bp for all the labs."

Follow-up: "~20 nanos per t2 lab, that is enough to build a tiger in under 4 seconds ... 89 around the t3 lab to build demons and Catapult in
a reasonable time ... The t2 lab that gets built is decided by strategy ... Just working on the mechanics of the upgrades right now.  For
testing you can just do eco sim and spine grids with different numbers of nanos per t2 t3 lab.  Just need to make sure every unit has a path
out, that the right con is in the right spot."

The drawing: `bots/fmp/blueprints/general/Upgrade_path.lua` (5 stages; the arrows in the user's picture are the doors -- the `f` values in the
file are the editor's defaults and do not match them).

## The drawing in lattice terms (pitch 336, u = the T1 labs' door direction, v across)
| stage | what stands | nanos |
|---|---|---|
| 1 | a PAIR: blocks (i, j) and (i+1, j), each a T1 lab + 4 corner nanos.  Row i's door opens into the 144 gap in front of it | 8 |
| 2 | PREP: 6 more nanos per block on its ring (corners + the 2 middles of every side but the door side): 10 per block.  T1 labs still work | 20 |
| 3 | EAT + T2: both T1 labs reclaimed by those nanos; the T2 lab (144) in the gap between the two blocks, its door sideways (across) | 20 |
| 4 | two T2 labs, one in each column's gap; blocks filled 4x4 (16), the lane between the pairs on row i filled (12), row i+1's lane open: the inner T2 lab's units go across into the crossing, then along that lane and out | ~76 |
| 5 | T3: both T2 labs eaten, the gantry (192) at the crossing, door +u into row i+1's open lane; the T2 gaps hold 2 columns of nanos | 89 |

Numbers (eco_sim unitdefs): a nano is 200 BP (230 m), a T2 lab 600 BP.  Tiger (correap) 16,000 BT: 20 nanos + lab = 4,600 BP -> 3.5 s.
Demon / Catapult 160,000 BT: 89 nanos + gantry 1,800 = 19,600 BP -> 8.2 s.  coravp 28,000 BT with 20 nanos + a con -> ~7 s; gantry 68,000 -> ~3.8 s.

## What the code does now (slot_spine GRID, spine_grid.lua)
- T2 lab in the SIDE lane between two blocks of a row, door +u (every lab's door is +u).  Placed FIRST; the two T1 labs beside it are eaten
  only once it stands (`T2_CLEARS`); nanos are added only after it shows it is under-used (`LAB_UTIL_GATE` feed).  The user's order is the reverse.
- `LabTier` uses a lab's LARGER side: the T1 air lab (corap 144 x 96) reads as 144 = "t2" and is put in a T2 lane.  It fits a T1 block's slot
  (the corner nanos leave a 96 gap on each side).  This is the "air labs where the T2 lab should go".
- `REACH_NANOS` (t1 8 / t2 32 / t3 60) counts the nanos in reach of a lab; a nano in reach of several labs counts for each (no ownership).
- **The spine is never asked for a T2 ground lab in BANDS** (eco_sim `spT2base`, 25 min `--no-vacuum`, seeds 1-2): from 12:31 the mass need's
  mix is `correap 50` (later `cordemon` too), but the shares stay `corgator 20%, corraid 80%, correap 0%`.  The CONTEST split (needs.lua,
  `RAID_UNIT`) moves the WHOLE raider category's share (which holds Tigers and Demons) to Incisors / Brutes.  0 coravp / coralab / corgant in
  either seed; the spine built only corvp / corap / corlab / coraap.  2,134 army units, the 3,000 cap full at ~18:00, then nothing is spent
  (bank 153k at 20:00, nanos 97% idle).  This is strategy, not the upgrade mechanics, but no upgrade can be tested until it is open.

Baseline income (median m/s): 8:00 380, 12:00 1444, 14:00 2103, 16:00 1376, 18:00 2282, then flat at the cap.

## Plan (all opt-in; BANDS keeps its order stream with the flags off)
1. **Test door to T2 units** (strategy side, opt-in `CONTEST.TIERS`): the contest split takes only the T1 raider levels' share; Tigers / Demons
   the mix asks for keep theirs, so the spine is asked for coravp / corgant.
2. **Geometry** (`spine_grid.lua`): rectangular footprints (corap 144 x 96); a door per lab (+u, or across for a gap lab); the GAP slot (row
   gap of a pair, kind "t2") as drawn; RING nanos (stage 2); DoorPaths from each lab's own door.  Checked by reproducing the 5 stages of the
   drawing and the door paths of each.
3. **Air labs in T1 slots** (`LabTier` by the smaller side; long side along u; 8 ring nanos in an air block).
4. **Ownership** (`spine_own.lua`, bookkeeping only): every spine nano is owned by one lab -- highest tier first, then the lab whose need is
   least met, among the labs it reaches.  A lab's `owned BP / target` is what PREP, FEED and "a second lab" read.  Targets: T1 = its block,
   T2 `N2` (20), T3 `N3` (89).
5. **The upgrade job** (per pair, when the plan wants a T2 lab of type X and no free T2 spot is fed):
   PREP (ring nanos to N2 owned, T1 labs keep working; one of the pair's T1 labs puts the con X needs at the head of its queue, the con waits
   at the gap) -> EAT (prep stands and the con is out: every nano in reach reclaims both T1 labs) -> LAB (the con places X; nanos assist).
   T3 the same: PREP (fill to N3) -> EAT (the T2 labs + the 4 inner corner nanos) -> the gantry by a T2 con one of the T2 labs made.
   A pair whose T1 labs the plan no longer needs (surplus) goes first.
6. **Any-phase growth**: when no pair can be upgraded, a NEW group opens at the wanted tier on empty cells: nanos first (to N2 / N3), then the
   lab, the con made by the nearest spine lab that makes it.
7. Measure, then the unit cap (the army's share of the 3,000 slots: T2 / T3 units carry ~5-30x the metal per slot of a Gator).

## Measures
- `[UPG]` rows per job: prep start, prep done (nanos owned), con out, labs eaten, lab done, first unit -- seconds between each.
- Per lab: owned BP / target, busy share, metal/s of units out.
- Run: army spend m/s against income at 14 / 18 / 22 / 25 min; units at the cap.
- Sweep (eco_sim `--no-vacuum`, BANDS, 25 min, seeds 1-2): N2 in {12, 20, 28, 36}, N3 in {60, 89, 120}; and when a second T2 lab beats more
  nanos on one (LAB_UTIL_GATE's UTIL).
- Paths: DoorPaths for every placement; the final layouts through `combat_arena/path_out.lua` in the engine.

## Expected (written before any run)
- Step 1 alone: coravp in the spine by ~13:00 (the mix asks for Tigers from 12:31), with the current order (lab first, nanos later):
  T2 lab build ~30-60 s on 8 corner nanos, Tigers at ~1 per 15 s until the feed catches up.
- With 2-6: an upgrade from prep start to the first Tiger in ~40-60 s (prep 12 nanos ~20-30 s with the corner nanos helping, eat ~2 s, lab ~7 s);
  each T2 lab at >= 80% busy from its first minute; army spend tracking income past 14:00 until the cap.
- The cap is reached later than 18:00 (fewer, dearer units) but is still where the spend stops until step 7.

## Built (2026-12-21, all opt-in; BANDS with the flags off: order stream identical, 55,538 orders, eco_sim seed 1, 14 min)
User: "Follow my drawing I think it works better to go into t3."
- `spine_grid.lua`: `CFG.RECT` (real footprints: corap 144 x 96), per-lab `face` + `hu` / `hv`, DoorPaths from each lab's own door, block
  `ring`, `gaps` (GAP slot, door across) and `gapfill`.  The drawing's stages from the model: 8 / 20 / 20 / 76 / 87 nanos (drawn: 8 / 20 / 20 /
  76 / 89), no clashes, every door out; filling both lanes in stage 4 boxes the inner T2 lab in (the door check refuses it).
- `spine_own.lua` (new): ownership, highest tier first, round robin inside a tier, spares to the nearest lab.  Bookkeeping only.
- `slot_spine.lua` GRID `UPGRADE` (+ `T2_NANOS` 20, `T3_NANOS` 89, `T1_NANOS`, `UPG_CON_WAIT_S`, `UPG_MAX` 2 / `UPG_MAX_FLOAT` 6, `FEED_S`,
  `UPG_LOG_S`): gap slots, lanes become roads / nanos, `LabTier` by the smaller side, the upgrade job (PREP ring -> con from the pair's lab
  at the head of its queue -> EAT -> the lab, door across), T3 jobs on the crossing (prep fills see the finished quad; nanos on the gantry's
  footprint are eaten), the feed to the owned target, nano blocks once a T2 / T3 lab is planned (no more BLOCK_LAB T1 labs then).  `[UPG]` rows.
  Found on the way: `GridFillLane` set `slot.fill` before building its "before" state, so no lane nano was ever queued (fixed under UPGRADE only).
- `needs.lua` `CONTEST.TIERS` (2 = the contest split takes only Gator / Brute levels).  `macro_runtime.lua`: eco_sim `--set macro.A.B.C=v` sets
  inside nested tables.  `ecosim` `PAD_EXIT` (opt-in, uncalibrated): a lab waits while its last unit drives off the pad.

## Results (eco_sim `--no-vacuum`, 25 min, seeds 1-2, medians)
- The jobs work: prep 22-130 s, con from the pair's corvp 15-25 s in, eat 1-10 s, lab 8-66 s; 28-170 s from a job's start to the lab
  standing (late jobs slower: their nano frames wait for cons).  A gantry stood at 22:48 and made Demons 18 s later.
- `CONTEST.TIERS` alone: Tigers get 50-62% of the shares from 14:00 (0% before); the spine then builds coravp / corgant.
- **The 3,000 cap is full at ~13:00 in every BANDS run** (cap mode ON at 85%), with or without UPGRADE: after that nothing is built.
  eco_sim armies never die, so part of this is the sim, but it is question #65.
- Army uncapped (`tiersU` old lanes vs `upgU2` UPGRADE), army m/s at 14 / 16 / 18 / 20 / 22 / 24 min: 877 / 1268 / 1566 / 1746 / 1789 / 1460
  against 589 / 760 / 969 / 1863 / 2938 / 2679.  UPGRADE is behind to 18:00 (fewer labs: the T1 labs are eaten, at most 2 jobs at once) and
  ahead from 20:00.  **Both float hard**: 116-178k banked at 18:00, 550k at 22:00 on 8.5k m/s income.  Lab count is the limit (42-77 labs),
  not build power (~1,000 nanos at 22:00).
- T2_NANOS sweep 12 / 20 / 28 / 36 (UPGRADE, PAD_EXIT, uncapped), army m/s at 24:00: 3504 / 2281 / 2972 / 4915.  **No signal**: the target
  changes the whole game (job length, lab count, which T2 labs), and the T2 air labs making Dragons dominate the lab-util rows.  A full game is
  not the bench for "how many nanos per lab".

## Pad estimate (model only, PAD_EXIT's rule: 0.5 s + (half the lab's depth + unit radius) / speed)
| Tiger (16k BT, 690 m), one T2 lab | 12 nanos | 20 | 28 | 36 |
|---|---|---|---|---|
| build s | 5.3 | 3.5 | 2.6 | 2.1 |
| cycle s (+1.9 s pad) | 7.3 | 5.4 | 4.5 | 4.0 |
| lab busy | 74% | 64% | 57% | 52% |
| m/s out | 95 | 128 | 153 | 173 |
Each 8 nanos past 12 adds less (+33, +25, +20 m/s); a second lab sharing the same nanos fills the pad time.  Demon on 89 nanos: 8.2 s + 3.0 s
pad = 73% busy.  The pad time itself is a guess: it has to be measured in the engine.

## Open
1. An engine bench for the pad: one / two T2 labs with 12-36 nanos in reach, Tigers back to back, units/min and nano idle (combat_arena-style).
2. Job throughput while floating (jobs wait on cons for their nano frames; the plan wants 30+ coraap at 22:00).
3. The unit cap (#65).

## How fast can the spine add build power? (user 2026-12-21: "the machinery needs to be there to add the bp ... you just have air cons add on bp
## to keep up with income, over as much area as needed.  Kind of like the t2 upgrades in the bands ... if you have enough e and m how fast can you scale bp")
Bench: eco_sim CORE_v5_BANDS_UPG, `--phys START_METAL=3000000 START_ENERGY=3000000 BASE_M_STORAGE=3000000 BASE_E_STORAGE=3000000 PAD_EXIT=true`,
`--no-vacuum --army-uncapped`, seed 1, 20 min.  Metal and energy never bind; what limits is the machinery.

| run | change | labs 10 / 12 / 16 / 20 min | nanos 12 / 16 / 20 | army m/s 12 / 16 / 20 | what bound |
|---|---|---|---|---|---|
| bench0 | as it was | 17 / 27 / 43 / 64 | 446 / 520 / 582 | 856 / 1590 / 1833 | 63-75% BP idle; labs ~4-5 a minute |
| bench1 | AIR_BUILD (broker air cons, PARALLEL 12, SIDE 16, MAX_FRAC 0.6) | same | same | same | the broker had no free air cons (line 21 / rez 30 held); spine cons 8 |
| bench2 | upgrade jobs: pairs with BP in reach first, several jobs per lab type | 21 / 31 / 47 / 51 | 499 / 582 / 656 | 1208 / 1868 / 867 | prep 190-330 s: "0 in reach", 12 nanos built by ~8 cons |
| **bench3** | **the spine's own air cons** (T1 air plants make them, 1 per 3 waiting frames, CONS_MAX 30) | 39 / 47 / 68 / 115 | 663 / 1196 / 1712 | 1370 / 1777 / 2977 (3862 / 6257 spend) | CONS_MAX 30 from 10:00 (107-232 frames waiting), air cons 38% travel; the 3,000 unit cap at ~18:00 |

bench3: 18 T2 vehicle labs and 3 gantries stood (jobs 50-276 s, prep 33-156 s, eat 1-10 s).  Spend 2.6x bench0 at 12:00, 2.9x at 16:00.

Normal game (eco_sim `--no-vacuum --army-uncapped --phys PAD_EXIT=true`, seeds 1-2), AIR_BUILD off -> on: labs at 16 / 20 / 22 min 38 / 66 / 54 ->
52 / 96 / 115, army m/s 775 / 1794 / 2333 -> 947 / 2585 / 3755, bank at 18 / 20 161k / 445k -> 101k / 149k, but income at 20:00 8013 -> 6826
(x0.85: the cons and metal go to the spine, not the eco).  Still a float from ~16 min.

Open: CONS_MAX 30 is reached from 10:00 (scale it with the waiting frames / income); the air cons' travel (38%: jobs spread over a wide
lattice); the unit cap (1,700 nanos at 20:00 in the bench); the eco loses income to the spine's growth.

### Air cons: closest job first, place-and-go, cap by income (user 2026-12-21: "make sure they prefer jobs closer to them ... Closest open jobs
### first, the air cons are also only there to place frames they can have the same skip that the band cons have"; "check how much metal is
### being spent not how much is being made")
- `blueprint_placer.lua`: `state.noOpening` (nearest item first from item 1) and `state.placeGo = n` (a flying builder leaves a placed frame to
  the nanos once n reach it per frame already left to them nearby -- the bands' PLACE_NANOS rule).  Both off unless set.
- `slot_spine` AIR_BUILD: `UPG.AirAssign` (every 2 s: each free spine air con to the session whose open frame is nearest; one whose session has
  nothing left to place is freed), `PLACE_NANOS` 3, cap `min(CONS_MAX 100, income / CONS_PER_INCOME 75, waiting frames / FRAMES_PER_CON 5)`.

Metal SPENT (m/s; the number that matters):
| | 8 | 10 | 12 | 14 | 16 | 18 | 20 | 22 |
|---|---|---|---|---|---|---|---|---|
| bench0 (before) | 782 | 957 | 1135 | 1397 | 1792 | 2123 | 3207 | - |
| bench3 (own air cons) | 1086 | 2049 | 3862 | 4578 | 6257 | 4564 | 3622 | - |
| **bench5 (+ closest job, place-and-go, tuned cap)** | 1479 | 3317 | **5115** | 3641 | 4896 | 4340 | 4326 | - |
| normal game, AIR_BUILD off (`upgNoAB`) | | 500 | 947 | 1845 | 2905 | 4236 | 4642 | 3607 |
| normal game, now (`upgAB3`) | | 472 | 890 | 1760 | 2673 | 3774 | 5154 | 6275 |

- Bench5: idle BP 20-23% at 8-12 min (44-49% before).  From ~13 min the spend stops rising although BP goes 153k -> 397k (12 -> 18 min)
  and 42-58% of it is idle: the cap-mode is on at 15:24 (2,556 / 3,000 units; 1,730 nanos at 18:00) and the labs (47-95, mostly T1) cannot
  turn more BP into units.  BP is no longer the limit there; the labs' unit tier and the unit cap are.
- Normal game: from 20:00 the spend is +11% / +74% (20 / 22 min) over AIR_BUILD off; 14-18 min it is 4-11% lower (the eco side's cons and
  metal go into the spine first).
- Cost: eco_sim wall time 94 s -> 150 s on the bench (AirAssign, PickGap's Avail per gap, ownership over 1,700 nanos).  To measure
  (speed_bench.py) before a real game.

## Dragons, per-unit nano targets, final checks (2026-12-21)
User: "I have been making dragons since I think they are the fastest unit that can have good combat power.  How fast can the spine spend on
dragons?"; "T2 con turrets can't be used, they are not normal games"; "For t3 you might want to add the lab after 50% of the nanos are up".

Metal per 1,000 build time (what one unit of BP spends): Pounder 71, Brute 60, Incisor 52, Tiger 43, **Dragon 42.5** (5,100 m in ONE unit slot,
14.1 E/M, flies: ~1.6 s pad), Shiva 42.5, Tzar 41, Demon 37.5, Catapult 31, Nighthawk 14.  A Dragon spends as fast per BP as a Tiger and holds
22x a Brute's metal per slot.

- `NEEDS.MASS_ONLY` / `MASS_ONLY_FROM` (test option): the whole mass share to one unit from a frame.
- `GRID.UNIT_S` { t2 = 4, t3 = 8 } (`LAB_NANOS_MAX` 200): a T2 / T3 lab's nano target builds its main comp unit in that many seconds (Tiger 20,
  Dragon 150, Demon ~100) -- only while the bank holds `UNIT_S_FLOAT_S` 30 s of income and `FEED_CAP_LEFT` 450 unit slots are left; else the
  tier's base (20 / 89).  PREP is always the base (the lab goes up fast); the feed adds the rest, now also from the neighbouring lab-less blocks.
- `GRID.T3_EARLY` 0.5: a gantry job eats and places once half its nanos stand.

Dragons only from 8:00 (`MASS_ONLY=corcrwh`), metal spent m/s at 14 / 16 / 18 / 20 min:
| | 14 | 16 | 18 | 20 / 22 |
|---|---|---|---|---|
| bench (3M banked), flat 20 nanos per lab | 4526 | 6967 | 8120 | 8081 |
| bench, per-unit targets (last) | 5262 | 9611 | **10900** | 8674 |
| normal game, flat 20 | 1418 | 2502 | 3416 | 5622 (22) |
| normal game, per-unit targets (last) | 1418 | 2510 | 3372 | 6118 (22) |
The bench limit with 20 nanos: 37 T2 air labs busy 90%, a Dragon every 26 s each (~196 m/s a lab).  Ungated per-unit targets filled the unit
cap with 2,024 nanos (labs 9% busy) and starved new jobs in the normal game; gated as above they help the bench and leave the normal game
unchanged.  Mixed army (no MASS_ONLY), normal game: unchanged (6,338 vs 6,275 at 22:00).

### Latency (eco_sim, `MASS_ONLY` from the minute, 2 seeds)
- **T2** (Tigers wanted at 10:00): jobs start at once; T2 vehicle labs stand 10:26-11:06 (26-66 s); the **first Tiger at 11:01 / 11:13
  (61-73 s from the want)** -- the labs' first units were a radar / a Savior (other lab rules first).
- **T3** (Demons wanted at 12:00): gantry jobs at 12:05-12:06; gantries stand 13:41 / 13:52 (95-107 s from the job); the **first Demon at
  14:05 / 14:09 (125-129 s from the want)**.

### Stress and lag
- `stress_recovery.py` (BANDS_UPG, seed 1): 8 spine nanos killed at 10:00 -> back in 2 min; all 59 T1 cons killed -> 28 by 11:00, 71 by
  14:00; 2 labs killed at 12:00 -> the lab count keeps rising.  0 sim errors.
- Real games (mirror + vacuum, `--profile`, run side by side): order latency median 3-5 frames, worst 28-31; no desync, no Lua failure.
  Game speed median 2.2-2.6x (earlier mirrors side by side: 6.0x): more units, labs, builders and orders to simulate.
- eco_sim bot Lua time, 22 min, seed 1: 72 s (AIR_BUILD off) -> ~110-120 s (on).  The new steps themselves are ~1.3 s (`[UPG] cpu` row:
  ownership 0.3 s, AirAssign 0.03 s); the spine's growth / lab planning door searches +~10 s; the rest is every module handling +42% orders
  and +32% unit scans.  `UPG.Avail` reads a nano bucket grid; job searches run at most every 5 s per lab type and may start several jobs.
- Fixed on the way: `area_defence.lua` REBALANCE indexed a `false` entry (4-18 contained errors a mirror game, also in a NEEDS game
  before this work).

Still open: the unit cap (1,700-2,000 nanos in the bench), the eco's income while the spine grows, a real game that reaches T3.
