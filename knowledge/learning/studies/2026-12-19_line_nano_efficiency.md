# How busy are the starter line's nanos? (2026-12-19)

**The point (user):** "simplify the early game ... the starter line can be removed and just have the spine built from the start and improving
the line built by the cons.  Before doing anything can you check the efficiency of the nanos built in the starter line.  I think it is over
building bp."

## What the line nanos are
The nano row between lane 1 (commander) and lane 2 (con #1), `line_crew.lua` (spot j at b = (136 + 48 j, -56); 31 spots with `LINE_K_LAST 23`).
Only lane 2's con builds them, in `Decide`: when the line is **below a floor of one nano per 8 finished slots** (`LC.SLOTS_PER_NANO`), or when
neither resource is over 80% used (`NANO_U`).  With ~200 slots the floor alone asks for ~25 nanos, whatever they can reach.
Each nano costs 230 m + 3,200 E for 200 BP (range 400).

## Measured
eco_sim, CORE_v5_NEEDS, `--no-vacuum`, 16 min, seeds 1 and 2, with the new per-unit BP ledger (`ECOSIM_UNIT_LEDGER`, read with
`ecosim/unit_ledger.py`).  "busy" = BP-time building or reclaiming; "busy-eq" = how many always-busy nanos that work needed.

| min | line nanos | busy (s1 / s2) | busy-eq | what the BP went to |
|---|---|---|---|---|
| 3 | 6 | 95% / 84% | 3-4 | cons from the starter lab ~30-40%, more nanos ~30%, mex + wind ~25% |
| 4 | 10 | 83% / 88% | 7 | cons 36%, nanos 25%, mex + wind ~20% |
| 5 | 13 | 61% / 57% | 7 | **stall 38-40%** (metal short; the line cons are HIGH, nanos low), cons 33% |
| 6 | 17-18 | 68% / 64% | 9-10 | army 20-25%, stall 25-29%, nanos / cons |
| 8 | 30 | 61% / 62% | 16 | army 32%, **wait 31-33%** (nothing in reach) |
| 10 | 31 | 56% / 52% | 16-17 | army 47%, wait 33-41% |
| 11-13 | 31 | 21-60% | 7-18 | wait 34-66%, army 21-51% |
| all 16 min | | **47% / 56%** | | wait 30-35%, army 25-33%, stall 14-17%, **mex + wind 6%** |

The spine's and nano columns' nanos ("other") were 69% busy over the same games.
Of all the BP that went into the line's mexes and winds, the cons and the commander gave **76-83%**; the line nanos **16-20%**.

Real game 20261217_112025 (vs CORE_T1G): line nanos 1 / 6 / 13 / 28 / 30 at 2 / 4 / 6 / 10 / 12 min -- the same build-up as the sim.
`[GL]` (all nanos, no split): 6:00 17 nanos, 3 building; 9:00 49, 20; 10:00 64, 30.

## What this says
- **The first ~6-10 nanos earn their cost** (83-95% busy to 4:00; the 2026-11-27 eco_sim note: no line nanos to 6:00 = -30% spent by 4:00).
  But what they mostly do is **make cons from the starter lab and build more nanos**, not build the line's eco.
- **From ~5:00 the line has more build power than metal**: 25-40% of it stalls, while every new nano costs 230 m + 3,200 E at the time metal
  is scarcest.  From ~8:00 a third or more of it has nothing in reach.  The slot floor keeps adding nanos as slots finish, so the count follows
  the line's length, not the work in reach.
- Later the line nanos are a lab-assist pool (the army 25-50% is LINE_LABS / vehicle-lab units next to them; LINE_LABS was added because
  they sat idle).  That is the spine's job, and the spine's nanos were busier.
- So yes, the line over-builds BP: roughly half of 31 nanos (~3.5k metal, ~50k energy) is time doing nothing.  The line's eco itself is
  built by the walking cons; the nanos are a con-production and lab-assist resource placed in the wrong building.

## For the redesign (no change made yet)
- The starter lab's con output depends on that early BP: without the nano row, the first nanos should go to the lab that makes the line cons
  (or the spine's first block), or the con pace drops.
- Measure gap: the tracker's `nano_idle_bp` counts only nanos with an empty queue; BAR's stock widget gives idle nanos FIGHT, so it reads 0.
  The sim ledger is the only per-nano measure today.

Caveats: eco_sim has corner spawns, no enemy, is ~1.3x optimistic late; "stall" includes a frame already full.
