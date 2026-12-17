# What counts as value? (questions.md #33)

## 1. The point
User 2026-12-16: "Can you do a little bit of checking about what counts as value.  I think this is important but there are some nebulous things
that are important but not easy to quantify.  If you make a threat and it is answered that means you either forced the units and slowed the
enemy down a little bit or would need to make them anyway since the enemy made units so they could attack us.  There are many different ways a
unit can get value and it is something worth investigating and spending time on."  It came from the time-to-value measure (#28): "first shot
might not tell enough of the story ... you can shoot something but it could just be a scout"; "also do time to kill equal value or eco".

## 2. What the project counts today
| measure | what it values | blind to |
|---|---|---|
| `value_weights.lua` (the fight / death ledgers, phi's materiel, `ttv_log.lua`'s pay-back) | a DEAD unit: army = cost; eco = cost + 60 s of its income; build power = 3 x cost + 60 s of throughput; commander 25k; scouts / radar / mines = cost | everything that is not a kill; damage that does not kill; who did the damage (only the killing blow is credited) |
| phi (`bot_score.py`) | a STATE: materiel, eco, ability to act (the scarcest of metal / energy / build power), exposure, awareness | how the state came about; tempo; what the enemy was forced to do |
| `[LED] spend` | where our metal went (army / eco / bp / defence ...) and why it was not spent | what the enemy spent because of us |
| `[LED] scout` | warning time before enemy arrivals | the value of what we saw of them |
| tracker activity (`afk_frac`, `fire_duty`), `ttv_log.lua` | whether a unit fights at all, how soon | whether not fighting was still useful (deterrence) |

So: **value is counted only when something dies.**  A raid that ties up three times its value in defenders for five minutes and kills nothing
scores zero; so does an army that stands in the middle and keeps the enemy from expanding.

## 3. The ways a unit gets value (a first map)
| channel | what happens in the game | why it is value | a way to measure it | how hard |
|---|---|---|---|---|
| **Destruction** | kills army / eco / build power / the commander | removes their present and future | the ledgers (now); damage-weighted credit would be fairer than killing blows | done (biased) |
| **Forced response (tax)** | a threat makes them react: units turned toward it, a lab switched to answers, static defence built where we raided | their units / metal / attention spent on our schedule, not theirs | enemy value that moves toward our threat within N s of it appearing, x how long it stays; enemy static defence built near where we raided; for bot opponents, THEIR logs (their [CK] / [DEF] rows say what they answered) | medium |
| **Diversion** | units sent to answer us are not attacking elsewhere | their pressure elsewhere drops: combat width at the map scale | their army's spread / main share and pressure on our side while our raid is out vs not | medium |
| **Slowing** | their cons flee or stop building, labs pause, expansion stops near our units | their eco grows later | enemy builder idle / fleeing seconds near our units; their income curve vs a game without the raid | medium-hard |
| **Denial / deterrence** | they do not expand where our army stands; their raids turn back when they see us | value without a shot: "the threat is stronger than the execution" | enemy eco built inside our army's reach vs outside; enemy raid groups that turned back (bot opponents' [RETREAT] / avoid rows) | hard (counterfactual) |
| **Information** | scouts, radar, units on the edge seeing their army | better decisions: warnings, targets, avoiding bad fights | warning lead time ([LED] scout); share of our decisions made on fresh sightings; the value of targets found by scouts | hard |
| **Field control / reclaim** | the side holding the ground after a fight raises / reclaims the wrecks | kills turn into metal for the holder | metal resurrected / reclaimed by each side on each field (`rez_study_log.lua`) | medium (tool exists) |
| **Protection (tanking / screening)** | a unit absorbs fire or blocks a path so others live or work | the value it protected | damage taken while friends nearby fired; eco under our army's cover that survived | hard |
| **Tempo / time to value** | spending that turns into pressure soon makes them react on our schedule | the earlier, the more it compounds | `ttv_log.lua`: built -> reach / first shot / first kill / paid back | started |
| **Forcing over-investment** | they answer our cheap threat with more than it cost (2x defence vs 1x raid) | the ratio of their spend to ours | their response value / our threat value, per threat | medium (as forced response) |

The user's two examples fit two rows: "forced the units and slowed the enemy down" (forced response, slowing) and "would need to make them
anyway since the enemy made units so they could attack us" -- a threat that makes them build *defenders* instead of *attackers* (forced
response, diversion): the same metal that would have attacked us is now defending.

## 4. Where these could be read in the data we have
- **Bot opponents log their decisions.**  CORE_T1G, CORE_v5, CORE_1121 print [CK] / [DEF] / [COV] / [RETREAT] rows in `result["bot_echo"]["1"]`:
  every raid they answered, every group that turned back.  That is the forced-response and deterrence channel read straight from the enemy --
  something we cannot get from a person, and a good place to start.
- **Replays (full view)** give positions of both sides: responding value, eco built near our army, fleeing cons.
- **Counterfactuals** (the deterrence row) need comparisons: the same opening with and without a raid, in eco_sim (no fighting) or paired games.

## 5. Measurements in the two games at hand
**A. Forced response, read from the enemy's own logs** (fronts game 2 vs CORE_T1G, `game_results/20261216_210209_...`, `bot_echo["1"]`).
CORE_T1G's area defence logs each of our threats it covers (`[COV] cover #n after Ns (value V)`, or `never: gone after Ns`) and each
interception (`[INTERCEPT] n units vs m raiders`):

| min | threats covered (their value) | not covered | median delay to cover | interceptions (units sent) |
|---|---|---|---|---|
| 7 | 13 (3.2k) | 5 | 5 s | 1 (1) |
| 8 | 17 (5.8k) | 10 | 0 s | 6 (10) |
| 9 | 14 (11.1k) | 8 | 4 s | 10 (21) |
| 11 | 7 (6.0k) | 10 | 7 s | 8 (16) |
| 12 | 11 (22.5k) | 15 | 5 s | 10 (26) |
| 13 | 6 (40.2k) | 19 | 24 s | 12 (19) |
| 14 | 2 (6.1k) | 35 | 13 s | 12 (27) |
| 15 | 1 (21.1k) | 57 | **71 s** | 8 (28) |

After our flank fronts opened (10:40, 11:30), **their defence saturated**: covered threats fell from 11-17 a minute to 1-2, threats left
uncovered rose from 5-10 to 35-57 a minute, the delay grew from ~5 s to 13-71 s, and interceptions stayed at their ceiling (8-12 a minute).
That is the user's "force them to allocate units to as many locations as possible", measured from the enemy side -- and the minutes 14-16 are
when their income halved (876 -> 489 m/s).  This is value the kill ledgers do not see: our threats were worth something because the enemy could
no longer answer them.  (Caveat: "not covered" includes threats that left on their own; CORE_T1G's area_defence is our own framework's, so
the rows are the same code reading the game from the other side.)

**B. Time to value / pay-back by kills** (`ttv_log.lua`; data `knowledge/combat/ttv_2026-12-16/`; units that lived >= 60 s; last summary
row of each game).  Our side, corner game 6b (vs CORE_T1G_CLOAK) / close-spawn fronts game 2 (vs CORE_T1G):

| our units | n | first shot (median) | first kill | value killed / value spent | paid back by kills |
|---|---|---|---|---|---|
| Brute | 725 / 505 | **100 s / 56 s** | 139 / 79 s | **1.03 / 3.34** | 45% / 45% |
| Incisor | 1150 / 385 | 96 / 59 s | 122 / 74 s | 1.04 / 2.40 | 35% / 35% |
| Pounder | 13 / 12 | **182 / 87 s** | 200 / 91 s | 4.72 / 3.72 | 100% / 67% |
| fighters (corveng) | 145 / 74 | 50 / 58 s | 66 / 62 s | 0.57 / 0.28 | 19% / 12% |
| corbw (drones) | 81 / 30 | 42 / 37 s | never | 0 / 0 | 0 |
| whole army, value-weighted median first shot | | **97 s / 58 s** | | | |
| the enemy army, same | | 52 s / 32 s | | | |

- **Rush distance (user, #28-29):** on corner spawns our units take ~40 s longer to first shoot (Pounders ~95 s longer), and the value our
  Brutes and Incisors killed per value spent fell 2-3x.  The enemy defending at home shoots sooner in both.
- **The kill credit is biased -- a finding about the measure, not the game.**  Only the killing blow counts: high-damage cannons (Pounder,
  4.7x) collect kills other units softened; units whose value is not kills score zero (the drones -- if they stun rather than kill, as I
  believe, that is value in another channel; fighters keep air-to-ground units off our army).  "Value killed / spent" is a lower bound for
  most units and an overcount for heavy hitters.  Damage-share credit would need an attacker on every hit (widgets do not get one): a gadget
  or the engine's per-unit damage dealt stat would be the next step.
`ttv_log.lua` (time to value + pay-back by kills) on game 6b (corners, vs CORE_T1G_CLOAK) and fronts game 2 (close, vs CORE_T1G): how much
army value never shot, and never paid back by kills -- the part of the army whose value, if it had any, was in the other channels.

**C. Damage share from the engine's unit experience** (2026-12-17; user: "I think there is something that tracks damage share already but not
100%").  The engine raises a unit's experience with the damage it deals (killing blow or not), scaled by the target's power over its own.
`ttv_log.lua` now reads `Spring.GetUnitExperience` at death / at each summary (data `*_ttv_xp.txt`).  Per type, 10 x experience (median):

| our units | close (game 2) | corners (6b) | kill credit / cost (killing blows), close / corners |
|---|---|---|---|
| Brute | 0.19 | 0.22 | 3.34 / 1.03 |
| Incisor | 0.25 | 0.21 | 2.40 / 1.04 |
| Pounder | **0.51** | **1.71** | 3.72 / 4.72 |
| fighters | 0.19 | 0.37 | 0.28 / 0.57 |
| corbw | 0.02 | 0.04 | 0 / 0 |

- **The scale is not what I assumed:** summed per team, experience x cost is 4-11x below the kill-credit value, and the ratio differs between the
  games (10.9 / 3.9) -- the kill side counts eco and build power at 3x / +60 s, experience uses the engine's unit power.  So experience is a
  RELATIVE damage index within a game, not value; calibrating it (against the team's damage dealt) is still to do.
- **It still answers one question:** the Pounders did the most damage per unit of cost by this index too (0.5 close, 1.7 corners -- 3-8x the
  Brutes), so their kill credit is not only killing blows.  But only 12-13 were built and the median one first fired after 87 s (close) /
  182 s (corners): high value per unit once there, long time to value -- the user's point about rush distance, seen from both sides.
- Fighters score 2x higher by damage index than by kills (they hit air units that other things finish), corbw stays ~0 (its value, if any, is
  not damage).

## 6. What it teaches (so far)
- A unit's value is everything it makes the enemy do or not do, not only what it kills; the project measures only kills -- and even the kill
  measure is biased (killing blows).
- The forced-response channel is readable from a bot opponent's own logs, and it showed what the kill ledgers could not: from ~13 min the
  enemy's defence could no longer answer our threats (uncovered threats 5-10 -> 35-57 a minute, delay 5 -> 71 s) -- the moment their eco broke.
- Rush distance costs time to value: on corner spawns ~40 s more to first shot and 2-3x less killed per value spent.
- Next measures (#33): damage-share credit; responding value per threat from the enemy's logs (what they sent, not only that they covered);
  eco built inside / outside our army's reach (denial); our scouts' warning lead and targets found (information).

## 7. Abstraction
`concepts.md`: **Value channels** (candidate) -- the ways spending changes the game besides kills, with the forced-response ratio as the first
measurable one.
