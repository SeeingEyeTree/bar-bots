# When do Tigers pay in mass? + the army's share of the unit cap (2026-12-21, questions #65, #67)

## 1. The point (user)
> "The problem with going t2 is that the units are worse cost for cost with some large asterisks.  You only really want to add on higher tech
> units for their utility or to get more combat power along the same combat width since they have extra range ... You need to pay for the extra
> bp the lab and the unit.  The unit is slower than t1 units ... less dps per cost ... Tech is the only way to add extra combat power to the same
> combat width but you pay a high price for it ... You only really start adding tigers in once you cannot realistically keep spending on brutes
> ... make as many brutes as you can to fight over as large an area as they are effective, and higher tech gets added in as utility ... For right
> now lets just work on the mass side of it, relatively smoothly adding in tigers instead of brutes ... finding the game state where the lab and
> bp are not to costly, and they would actually be helpful."

> (same session) "I think to much of the unit cap is going into eco.  There is not enough left over to spend it and have units on the field.
> You can try and rebalanc how much is give to eco based on how many unit slots are needed to spend it have 150 head room and then a unit living
> for ~200 seconds"

## 2. The numbers (ecosim/unitdefs.lua, knowledge/combat/unit_stats.json)
| | metal | energy | build time | metal / 1k BT | E / M | hp | dps | range | speed |
|---|---|---|---|---|---|---|---|---|---|
| Brute `corraid` | 235 | 2.4k | 3.9k | 60 | 10.2 | 2000 | 81 | 350 | 72 |
| Tiger `correap` | 690 | 10k | 16k | 43 | 14.5 | 5300 | 150 | 410 | 69 |
| T2 vehicle lab `coravp` | 2600 | 16k | 28k (BP 600) | | | | | | |
| nano `cornanotc` | 230 | 3.2k | 5.3k (BP 200) | | | | | | |

- **Per metal a Tiger is ~0.75 of a Brute** (sqrt(dps x hp) / metal: 1.29 vs 1.71; Lanchester square law, both sides fully engaged).
- **Per metal it also needs 1.4x the build power and 1.4x the energy** (43 vs 60 metal per 1k BT; 14.5 vs 10.2 E/M).  To spend 400 m/s:
  Brutes need ~6.7k BP, Tigers ~9.3k.
- **Per unit slot it is 2.2x a Brute** (sqrt) -- 4.9x on dps x hp.  The same spend needs a third of the slots (690 vs 235 metal a unit).
- **Per frontage**: dps 1.86x, and range 410 vs 350 lets ~1 more row bear at 70 spacing (combat-width study: Brute rows 1-3 fire, 4 partly).
- Speed 69 vs 72: slower, but only ~4%.
- **The fixed cost of the first Tiger lab** (the spine's upgrade path): the T2 lab (2.6k m, 16k E) + ~12 new ring nanos (2.8k m, 38k E) = ~5.4k
  metal, ~54k energy.  A staffed lab (600 + 20 x 200 BP) makes a Tiger every ~3.5 s = ~200 m/s; the fixed cost is ~27 s of its own output.

## 3. What the bot did (mirror games 2026-12-21, CORE_v5_BANDS_UPG)
- `[NEED]` rows: "flow: step 1, mass cap 2" all game.  **Mass never reached Tigers.**
- Code path: `needs/portfolio.lua` caps mass at q2 (Brutes) until ladder step 2.  Step 2 comes from 100 Sumos (the heavy push -- off in BANDS,
  `PORTFOLIO HEAVY = false`) or a float that holds 30 s (income >= 500, bank > 30 s of income).  The new spine spends what comes in (pull = income
  to ~14:00), so no float, so no step 2.  The other route, `CAP_UP_FRAC` 0.8 of the cap, arrives only at ~14-15 min.
- `needs/mass.lua` Solve itself already does the user's rule: all D missing raiders as the cheapest level first, the budget left over the 120 s
  horizon upgrades them a level at a time, a missing lab is paid once.  Uncapped, it would have asked for 10 Tigers at 12:31, 66 at 13:01,
  87 at 14:00 (game 201855) -- but it pays only the lab (2.8k), not the nanos, and enters a level as soon as the left-over covers the lab.
- The contest's units are Brutes + Pounders (`CONTEST UNITS`); a Tiger would not have joined the Brutes.  The standoff used the first core
  unit's range.
- The cap (game 184303, 14:00): 2,423 of 3,000 units = ~700 mex + ~650 energy + 324 nanos + 144 cons + **530 army**.  Eco takes ~78%.

## 4. Why it is not optimal
- The ladder cap was made for the old portfolio (Sumos first, then Tigers).  With the heavy push off, Tigers wait for a float the spine no longer
  makes.
- The army's slots are whatever eco leaves.  The army needs `HEAD + army m/s x LIFE / metal a unit` slots to keep its spend on the field
  (user: HEAD 150, LIFE ~200 s).  At 14:00 (850 m/s, ~230 m a unit): 150 + 850 x 200 / 230 = ~890.  Eco had 1,893 and was still growing toward
  the cap -- past ~2,100 the army cannot field what the eco pays for.
- Slot budget per m/s of income (14:00): eco ~0.9 slot, a Brute army ~0.7 (at 80% army share) -> a 3,000 cap tops out at ~1,750 m/s.  With
  Tigers the army needs ~0.23 slot per m/s -> ~2,500 m/s.  **The cap is where Tigers become useful even before the fronts saturate.**

## 5. What more optimal looks like (the rule tried)
- Eco gets `cap - army slot need`; no new eco past it, T1 eco culled 100 past it (`cap_mode ARMY_SLOTS`, need from `needs ARMY_SLOTS`).
  The test is `eco = units - army alive > cap - need`, so it does not move when army units die.
- The mass count asks for at most the free slots minus 150 (`MASS_CAP_ROOM`).  Near the cap the count stops growing and the same budget
  upgrades the mix -- Brutes -> Tigers -- smoothly as the room shrinks.
- Mass may reach Tigers without the ladder (`PORTFOLIO MASS_FREE_TOP = 3`); Demons still need the ladder.
- The Tiger level counts its lab AND its build power (`LAB_BP` 12 nanos) and enters only when the left-over buys >= 3x that (`LAB_PAY = 3`):
  ~18k of left-over over 120 s = Tigers worth ~150 m/s, about 3/4 of one staffed lab.  Its fixed cost is then <= 1/3 of the first two minutes'
  Tiger spend.
- Tigers join the contest fronts (`CONTEST UNITS + correap`); the standoff uses the shortest range in the front (`RANGE_MIN`).
- Test bot: `candidates/CORE_v5_BANDS_MASS` (= BANDS_UPG + these options).

## 6. Expectation (written before the runs)
eco_sim `--no-vacuum` (the army never dies, so the cap fills; real games lose units), 2 seeds, 22 min, MASS vs UPG:
- `[CAP] army slots` rows: eco stops at ~cap - 900 (~2,100) from ~14-16 min.  UPG fills the cap at ~18:00 and then cannot spend (#65).
- `[NEED]` rows: Tigers in the mix from ~13-15 min (as the free room shrinks under the mass count), first T2 vehicle lab ~60 s later, the Tiger
  share rising over 2-3 min, not in one jump.
- Metal spent at 20-22 min: MASS >= UPG (UPG stalls at the cap); income at 20:00 lower in MASS (eco held).  Spent before 14:00: about the same.
- What would prove the idea wrong: Tigers in from ~10 min (the room rule bites too early), or eco culled while the army has free slots.

## 7. Results (eco_sim, 2 seeds, 22 min)
`--no-vacuum` first (the army never dies): both bots fill the cap by ~20:00 (1,780 army units) and stop spending; not a test of the 200 s rule.
New eco_sim option `--vac-s 200` (the vacuum snippet's army life; default 45 s) -- then:

| run | army m/s, 12-22 min summed (2-min windows) | Tigers / T2 veh labs at 14, 16, 18, 20 min |
|---|---|---|
| UPG s1 / s2 | 5.5k / 5.6k | 0/0 5/2 45/7 94/0 -- 0/0 6/3 58/6 118/7 |
| MASS s1 / s2 | 5.5k / 7.1k | 5/2 38/2 67/3 124/8 -- 9/2 51/2 66/2 68/3 |
| MASS + `UPG_CON_NEAR` s1 / s2 | **6.4k / 7.3k (+17% / +30%)** | 4/2 43/2 84/3 155/8 -- 7/2 42/2 68/2 61/3 |

- **When Tigers came in:** wanted from 12:01 in both seeds -- not from the cap room, from the army rate jumping 280 -> 1,000 m/s at 12:00 (the share
  machine): B = 120 k over 120 s against 320 missing raiders x 280 = 90 k leaves ~30 k, above LAB_PAY x (lab + 12 nanos) = 18 k.  The mix went
  0 -> 24% -> 46% -> 58% Tigers over 12:01-14:01.  The bridge (make before break) kept the not-yet-built Tiger share on Brutes.
- **Two Tiger labs stood at ~12:50 and ~13:00, 21-46 s after their jobs** (the pair lab made the con); first Tigers ~14:00 (UPG: ~16:00, from a
  float ladder step).
- **The third T2 lab took 214-245 s.**  Two waits:
  1. a gap with no lab of its own waited for a pool con ("con from the pool", ready 142 s); air cons cannot place a T2 vehicle lab.  Fixed in the
     base spine: `GRID.UPG_CON_NEAR` (3000): such a job orders its con from the nearest spine lab that makes one (con 16 s after).
  2. BANDS' `LAB_UTIL_GATE` (no new lab of a type while one runs under 45%): the first two Tiger labs ran at 3-39% util, fed 11-49% of their
     nanos, for 3 minutes.  **Not yet understood** why a new T2 lab is so badly fed (UNIT_S feeds only while floating; the nanos in its reach also
     work the T1 labs).  Open.
- **Army slots:** eco stopped at 14:26-14:28 (eco ~2,000 of cap - need ~1,000) and fell to ~1,250-1,650 by 18-19 min as the army's need rose to
  1,300-1,600 (rate ~2,000 m/s x 200 s / ~300 m a unit).  The fixed 450-free backstop no longer decides it.  Income at 20:00: MASS 3.45-3.72 k
  vs UPG 3.91 k -- lower, as expected; army spend higher.
- **Against the expectation:** Tigers came on the army rate, not the cap (~12:00, not 13-15); the cap rule bit at ~14:30 (expected 14-16, right).
  The mass count passes its 500 target (1,250 raiders at 19:00, s2): the shares keep production at the army rate; the count only shapes the mix.
- Both bots still float 100-300 k from ~18:00 at 3-4 k m/s income: the spine's lab count, not this change.

## 8. Next
- Why a new T2 lab is fed 11-49% (the util gate then holds the next one).
- A real mirror game MASS vs UPG: do the Tigers fight with the Brutes (contest `RANGE_MIN`), any errors?
- Combat width as the second "helpful" signal (the fronts full of Brutes) -- not in this change; only the count, the horizon budget and the cap.

## 9. Real game: MASS (slot 0) vs UPG, game_results/20261221_231125_* (one game, not a measure)
- UPG won on a commander kill at ~17:45 (phi 18.9k vs 27.3k at 8:00 already behind at 14400).  No desync, no Lua errors.
- **The new rules hardly acted before the game was decided:**
  - army slots: eco stayed ~900-1,090 of its allowed 1,700-2,000 -- never bound (the real army dies far faster than the eco grows).
  - Tigers: wanted only from 15:01 (35 -> 141 in the mix), no T2 vehicle lab stood before the end.
- MASS was behind on the army from ~12:00 (150-250 armed units vs UPG 236-718) and lost 61k of eco to raids (48 fusions, 1,264 mexes,
  664 nanos; UPG ~10k).  Nothing in this change touches that before 15:00 except contest `RANGE_MIN`, which with Pounders in a front sets the
  Brutes' standoff to 315 instead of the first unit's range.  Not checked whether it mattered; slot 0 and mirror noise are as likely.
- Reading: in real games the cap is not where Tigers become useful yet -- the army dies too fast to fill it at 14-17 min; the trigger is the
  army budget over the horizon (as in eco_sim).
