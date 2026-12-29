# The spine's T2 / T3 transition, and the global ledger (2026-12-13)

User: "Can you work on improving the spine. It does not transition to T2 or T3 very well. Add a global ledger and make sure no nanos are
paused while metal and e are floating. Just try to keep making the spine better."  Branch `spine-ledger`.

## The global ledger (`bar_framework/global_ledger.lua`, macro_runtime `GLOBAL_LEDGER`, on in CORE_v5)

- Once a second: both banks, a float state (metal >= 50% of storage or >= 15 s of income and 1500, off under 30% and 8 s; energy >= 50%, off
  under 30%), the unit cap, and every nano / lab of ours: building / idle / paused, and the nano broker's mode (park / guard / assist / reclaim /
  free). `WG.GlobalLedger`, `GL.Get`, `GL.Floating`. A `[GL]` row each minute, one when the double float starts / ends, per-game totals
  (`both_s`, `paused_float_ns`, `idle_float_ns`, `cap_full_s`, `waste_m`).
- **The rule:** while metal AND energy float, the nano broker pauses nothing (`NANO.SetHoldOff`). A park keeps its claim (nothing lower takes
  the nano) but the nano stays ON and auto-assists; when the float ends the parks still wanted are paused again. Lift parks (PRIO.LIFT < 0) stay.
- **Who paused during floats before:** the nano columns park to the army share and never looked at the banks (`nano_cols/nanos.lua`); the
  spine releases its nanos in its own "free run" (both >= 50%) only.
- **eco_sim** (CORE_v5_NEEDS, 4 seeds, 22 min): share of nano time paused while both banks float **9.6% -> 0.1%**; spend identical (that float
  is the unit cap: 3000 / 3000 from ~18:30, all labs idle, 310 nanos idle, 178k metal wasted by 21:00 -- see "open" below).
- In CORE_v5's normal runs the ledger changes nothing measurable (per-seed income identical with it off).

## The T2 transition test

CORE_v5 never reaches its T2 stance in eco_sim (no bomber wave ever ends there). The patch
`ecosim/patches/force_burst.lua` (a metatable on `WG.MetalBot` whose `bomb` field reports `bigWaves = 1` from 13:00, `FORCE_BURST_F` frames to move it) sends machine t1_air
ramp -> burst at 13:05 -> t1ga_t2air at 16:25. Run with `--no-vacuum --army-uncapped` (the army takes no cap slots: no fights in the sim, so
otherwise the cap binds by ~18:30).

What the spine did (baseline, 4 seeds): the plan asked for 14 coraap at 16:25 rising to 26-50; **3 T2 air plants stood by 24:00 (2 by 20:00)**.
Army output 18-24 min: Brutes 497 m/s, sink Dragons 227, Hailstorms 184, Pounders 59, Nighthawks 52, Wasps 41 -- T2 air ~26% of the output
for a comp that is 71% T2 air. The old tier's labs keep the spend because the new tier's labs do not come.

Causes, in order of size:
1. **Lanes poisoned by lifted nanos.** `GRID.CHAIN` flies 2 nanos in when nothing reaches a new block, and set them down at the block centre
   +-190 across the lattice -- inside the side lane next to it (lanes are 144 wide at +-168). A T2 lab in that lane then failed every try
   ("not built (placer item skipped after 11 s)", lane slots 27 / 33 for 8 minutes); `SLOT_GROUND_TEST` ignored the nano because it is the
   spine's own. (The same drop was used for LEAP lifts.) Likely the "wants 31 more coraap ... built none in 6 minutes" of KPF 51.
2. **One T2 lab at a time behind the util gate** (`LAB_UTIL_GATE`): a new one only when every standing one runs >= 45%; a lane lab busy
   84-94% tops out at ~50-55% "fed" (the nanos in reach), so the gate held for 5-7 minutes while blocks were filled one per 30 s.

Fixes (slot_spine):
- Lifted nanos are set down on the block's OWN nano spots (the last ones in its chain order), `LiftSpots`.
- A free lane whose footprint holds a stray spine nano (its centre on the footprint) has it eaten by the nanos in reach and rests 10 s
  (`[SLOT] grid: lane slot N ...: stray spine nano(s)` rows).
- `LAB_UTIL_GATE.FULL_BUSY = 0.8`: a lab busy that much counts as used up once feeding it found no room, or metal floats (`WG.GlobalLedger`).
- `LAB_UTIL_GATE.TRANSITION = { FRAC = 0.5, PARALLEL = 3 }`: while fewer than half the wanted labs of a T2 / T3 type stand, 3 go up at once and
  the util gate does not hold them (`[SLOT] transition: ...` rows). `PARALLEL` (default 1) for the normal case.

| run (4 seeds, forced T2 air) | T2 labs by 20 / 22 / 24 | T2 air out 20-22 / 22-24 m/s | income 22 / 24 |
|---|---|---|---|
| baseline | 2 / 2 / 3 | 294 / 361 | 2847 / 3333 |
| + FULL_BUSY | 2 / 4 / 4 | 297 / 388 | 2870 / 3295 |
| + TRANSITION | 4 / 5 / 7 | 355 / 425 | 2696 / 3156 |
| + lane fixes (all) | 6 / 9 / 12 | 359 / 471 | 2991 / 3529 |

CORE_v5 normal runs (20 min, 4 seeds): median income 20:00 1238 -> 1282, 16:00 836 -> 745 (means 798 -> 778); per-seed swings both ways,
noise-sized.

## Round 2 (same day): buildings in the lanes, and the gantry deadlock

**Lanes blocked by our own buildings.** Forced T2 air, seed 1: lane 33 still failed every T2 air plant. The blocker was a radar tower: the radar
ring (`line_transition/radar_ring.lua`) placed its towers by `TestBuildOrder` alone, at 6:19 inside what became lane 19 and at 13:59 at lane
33's edge. The lane ground test missed the second one: it shrank the lab's footprint by 8 and looked only at building centres.
- radar ring: no tower on the lattice or where it grows next (`OnLattice(x, z, 48, true)`);
- the lane ground test checks both footprints (lab half + building half);
- `GRID.EAT_BLOCKERS = 200` (CORE_v5): a lane wanted for a lab eats cheap buildings of ours on its footprint (radar, winds; never an extractor,
  a lab or a builder) and rests 10 s. Seen eating the radar and 6 line winds in lane 10.

| forced T2 air, 4 seeds | T2 labs by 20 / 22 / 24 | T2 air out 20-22 / 22-24 | income 22 / 24 |
|---|---|---|---|
| round 1 | 6 / 9 / 12 | 359 / 471 | 2991 / 3529 |
| + blockers | 9 / 11 / 14 | 477 / 616 | 3076 / 3582 |

CORE_v5 normal runs (20 min, 4 seeds, mean income): 14:00 586 -> 630, 16:00 798 -> 856, 18:00 1123 -> 1199, 20:00 1258 -> 1261.

**T3: the gantry deadlock.** Test: `ecosim/patches/force_stances.lua` (`FORCE_STANCES="t3_late@14"`, with
`--set 'macro.MANUAL_STANCES=["t1g_raid","t3_late"]'`) and a copy of CORE_v5 whose `UNIT_ALLOW` adds `cordemon` / `corjugg` (CORE_v5 itself may
not build T3 units; the copy lives in the git-ignored `ecosim/runs/_bots/`). The plan wanted 3 -> 29 gantries; **none stood in 10 minutes in 4 of 4
seeds**, and the job never started:
- `HasConSource(corgant)` did not count the con the spine already holds for gantry jobs (`HOLD_T3_CON`), so the gantry waited for its enabler
  (a T2 vehicle plant, whose con can place it);
- that enabler needs a lane, and while a gantry is wanted every lane next to a free crossing is kept free for it -- "block N opened for a coravp
  (no free slot of its tier)" every 20 s, for ever.
Fix: the held con counts as a source; lanes are kept free for a gantry only once something can place one.

| forced t3_late at 14:00, 4 seeds | gantries by 20 / 24 | T3 out 16-24 | army spend 16-24 | income 20 / 24 |
|---|---|---|---|---|
| before | 0 / 0 | 0 | 846 | 3869 / 5230 |
| after | 3 / 6.5 | 561 | 1236 | 3351 / 5218 |

(The 20:00 dip is the gantries and Demons taking the metal; by 24:00 income is even.) The earlier "gantries never stand" in CORE_v5_NEEDS
(capped runs) is the unit cap: `TestBuildOrder` fails with nothing on the footprint once 3000 units stand.

## Round 3: one real game, and the ledger's pause count

**Real game** (CORE_v5 vs CORE_T1G, `--server single`, 25 min; cut by the wall clock at 24:15; replay `2026-12-14_00-40-52-435`): CORE_v5 won on
phi (army 295k vs 127k at the end). CORE_v5 went raid -> fortify at 6:40 and stayed there, so the T2 switch was NOT exercised.
- **Both sides reached the 3000 unit cap by ~20:00** (CORE_v5 alive 3002 at 20:00). From then CORE_v5's labs stood idle (38 of 46 at 23:00)
  and the metal bank went 34k (20:00) -> 158k (21:00) -> 306k (23:00): the cap, not the spine, is what binds late. CORE_v5 runs without
  `CAP_MODE` and `CAP_T1_FRAC` (T1G: "T1 units are the whole army"), so nothing raises metal per cap slot. A strategy decision, left open.
- The double float started at 20:17 and the broker's park claims dropped to 0 then (the hold-off rule worked).
- **Ledger bug found:** the `[GL]` pause count read every nano as paused (504 of 504, 0 building): `Spring.GetUnitStates().active` is false
  for BAR's nano turrets whether they build or not. The count now uses the broker's own record (`NANO.IsPaused`) and checks building first.
  (The rule never used that field; only the count was wrong.)
- Gantry lane clearing: the crossing that costs the fewest needed labs first; no needed lab is cleared while the cap is full
  (`WG.GlobalLedger.cap`). No change in the uncapped T3 test (one needed-lab clear there in 4 seeds).

## Open (next)
- After the switch the T1 vehicle labs still out-produce the new tier (Brutes ~40%+ of output for a 19% share): the plan counts labs by share,
  but every standing lab builds on repeat, so output follows lab capacity. Options: cut the old tier's labs to their share sooner, or a
  per-lab budget.
- The spine's own nanos are short of its need at high income (forced T2: 280 for 685 at 21:37; T2 plants fed 4-50%), but the eco spends all
  its metal then and 80-130 nanos elsewhere stand idle: not the binding limit.
- A real game where CORE_v5 reaches t1ga_t2air, to see the T2 changes outside the sim.
- At the unit cap (army never dies in the sim) everything stops: a tech-up as the cap fills (more metal per cap slot) is the lever there.
