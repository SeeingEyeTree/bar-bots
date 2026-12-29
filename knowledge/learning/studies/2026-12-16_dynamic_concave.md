# A dynamic concave: applying what the arena taught

Follow-up to the combat width, facing / concave / exposure, and stagger / cadence studies (all 2026-12-16).  Arena mode `dyn_concave`
(`combat_arena/referee.lua`, `DynConcave`; reinforcements `ApplyReserve`).

## 1. The point (user 2026-12-16)
"Can you work on some good dynamic concave logic, parts of the line that can move forward do, parts that can't kite back a little bit, and in a
real game would get the reinforcing units.  I want to do one more round in combat sim with concave and then start looking at testing these
things in the bot.  I think good concaves keeping as many of our units shooting as we can is what we want, as well as some logic to kite back
into a better formation if it drops and re-engage with a good angle.  Just try to apply things learned."

## 2. What was applied (each from a measured result)
| lesson | where it came from | in the mode |
|---|---|---|
| width = the enemy's front; wider is wasted | combat width, cap 3 | row 0 follows the enemy's front edge; horns wrap its ends (<= 120 deg); fewer units -> the middle only |
| depth by reach: the back row must reach | combat width, cap 1 | 2 rows, a 3rd only when the hull is full; the front stands off so the back row is in reach (range - gap - 20) |
| face the enemy | facing study | the frame turns with the enemy (smoothed, so it does not spin) |
| spacing; no stagger | exposure, stagger | gap 55 / 70, no offset rows |
| push a lead, give ground where weak | user | segments of 5: our hp vs theirs nearby, >= 1.6 steps in, <= 0.7 steps back out of their reach, 30 a tick |
| no crossing, no jitter | contest.lua wings bug; cadence study | slots matched in lateral order; MOVE only when the slot moved > 25 |
| reinforcements to where they are needed | user | late units take the back slots of the weakest segments |
| re-form instead of fighting a bad shape, briefly | user; no-gather rule (<= 5 s) | few of ours in range while theirs are, or the shape broken, for 2 s -> stand off out of reach, re-form, <= 5 s, 10 s apart |

## 3. Expected (written before the batch)
- vs a blob (Incisors): at least as good as the best fixed shape so far (concave 90 deg, kept 0.67-0.71) -- about 0.70; more of ours in range
  than a straight line (0.70+ vs 0.52).  Push / kite on vs off: on keeps a little more (the weak segments give ground instead of dying).
- With 30% held back and released 8 s after contact: the straight line loses more of its edge than the dynamic one, because the dynamic one puts
  the late units where the fight is worst; both keep less than with everyone at once.
- vs an advancing line: about like the moving lines (won 4-5 of 5, kept 0.25-0.28), maybe better (the horns wrap its ends).
- Brutes: about like the 3-deep line (0.56-0.62).
- Reforms: rare (0-1 a fight); if they fire often, the trigger is wrong.

## 4. Results
Data `knowledge/combat/combat_width_2026-12-16/dc_*.jsonl` (`sum5.py` prints the tables); 4 fights per variant, one batch each (seed 5), so
compare inside a table -- this batch's baselines came out lower than earlier runs (straight line 0.52 here, 0.62 before).

| Incisors vs blob | wins | kept ours / theirs | in range ours / theirs | rows active |
|---|---|---|---|---|
| **dynamic concave** | 4 | **0.68** / 0 | 0.59 / 0.59 | .58 .33 .09 |
| dynamic, push / kite off | 4 | 0.66 / 0 | 0.67 / 0.74 | .54 .36 .22 |
| fixed concave 90 deg | 4 | 0.55 / 0 | 0.68 / 0.72 | .50 .35 |
| straight line | 4 | 0.52 / 0 | 0.59 / 0.75 | .45 .27 |
| dynamic, 30% arrive late (8 s after contact) | 4 | 0.59 / 0 | 0.52 / 0.62 | |
| straight, 30% arrive late | 4 | 0.51 / 0 | 0.51 / 0.75 | |

| Incisors vs an advancing line | wins | kept |
|---|---|---|
| **dynamic concave** | 4 | **0.36** / 0 |
| straight line (moving) | 3 | 0.14 / 0.04 |
| dynamic, 30% late | 2 | 0.10 / 0.14 |

| Brutes vs blob | wins | kept | rows active |
|---|---|---|---|
| **dynamic concave** | 4 | **0.82** / 0 | .60 .49 .04 |
| dynamic, 30% late | 4 | 0.79 / 0 | |
| straight 3 deep | 4 | 0.62 / 0 | .61 .60 .45 |

- **The dynamic concave was the best shape in every set** -- Incisors vs a blob 0.68 (fixed concave 0.55, straight 0.52), vs a line 0.36 (straight
  0.14), Brutes 0.82 (straight 3-deep 0.62).  The replays (below) show the same: Incisors 0.68-0.71 vs line 0.55; Brutes 0.75-0.87 vs 0.63.
- **What did it -- the shape, not the push / kite.**  Push / kite off kept 0.66 vs 0.68 on: no clear difference.  The gain over a fixed concave
  looks like it comes from matching the enemy's front and taking ground only where the enemy is (against a blob the enemy's in-range share fell
  to 0.59 from 0.72-0.75 -- the first time any shape lowered the enemy's share: the user's "less of theirs").
- **Reinforcements:** with 30% arriving 8 s after contact, the dynamic concave kept 0.59 vs 0.51 straight (vs a blob), but against the line it
  did worse than with everyone at once (0.10 vs 0.36, 2 of 4).  A late 30% is just a smaller army at the start; the weakest-segment fill did not
  make up for it against a line.  Not understood yet.
- **Reforms:** Incisors 0.2 a fight; Brutes 1.8-3 (4 in one replay fight).  For Brutes that is probably too often -- the trigger (few of ours
  in range while theirs are) may fire because Brutes outrange the moment of contact.  The fights with reforms still won; whether they helped
  is not measured (a variant with reform off is the test).
- **Push / kite counts** are segment-ticks per tick: on average ~0.7 segments pushing and ~1.5 kiting at once -- the line was mostly giving
  ground at the ends and pressing in the middle, or the reverse; the replays show which.

## 5. Replays (saved; also copied to `replays/`, git-ignored)
- Incisors: `replays/arena_dyn_concave_incisors_2026-12-16.sdfz` (BAR demos `2026-12-17_03-34-41-514_...`).  Fights 0:03 on, our side team 0:
  dynamic (3644,3644) kept 0.71; dynamic + 30% late (8644,3644) 0.68; straight line (3644,8644) 0.55; blob (8644,8644) lost.
- Brutes: `replays/arena_dyn_concave_brutes_2026-12-16.sdfz` (`2026-12-17_03-35-07-941_...`): dynamic (3394,3394) kept 0.87, 1 reform;
  dynamic + 30% late (8894,3394) 0.75, 4 reforms; straight 3-deep (3394,8894) 0.63; blob (8894,8894) lost.
- Friendly fire (earlier): `replays/arena_friendly_fire_2026-12-16.sdfz`.

## 6. Toward the bot
The shape is the part worth carrying over: front-following row 0, horns, depth by reach, spacing, lateral slot order, deadband.  Cost: per group
per tick O(enemy units) for the front profile + O(slots) -- linear; the segment strength check is O(segments x enemies) and would use the
threat grid in the bot.  `bar_framework/contest.lua` (lines + wings) is the place it would replace.  Open before that: the Brute reform rate,
and whether push / kite earns its keep.

## 7. Follow-up: dives, spacing by the enemy's splash, other units (user 2026-12-16)
"One concern is how it would do vs Blitz or gators just diving.  With the formation so spread out it leaves space for enemy units to run into it
and get flanking damage.  I also think it does not need to be spread out vs gators or Flash as much since they have no to very little aoe.  Have it
check the majority weapon type of the enemy ... see if smaller spacing helps vs enemies with little to no aoe and if larger spacing helps vs units
with aoe (Brutes, Stouts, Tigers) ... try Tigers and Stouts at the very least."

New option `autogap=k`: spacing = 2 x our radius + k x the enemy's MEDIAN splash radius (at least 12 clear).  k = 1.5: vs Incisor beams (5.5)
~50, vs Brutes (24) 74-86, vs Tigers (32) ~100.  Dives: the opponent mode `move_through` (every unit drives 600 past our centre, firing).

**Expected (before the runs):**
- Spacing vs little splash (Incisors): tighter (40) about as good as or better than 55-75 -- nothing to spread from, and a tighter front puts
  more guns on a narrow enemy; but friendly fire grows when units touch (the dense block did 0.08-0.11 self-damage), so too tight costs.
- Spacing vs splash (Brutes, Tigers): wider (75-95) better than 40-55, up to the point where the front is wider than the enemy.
- Dives: the user is probably right that a spread concave lets divers inside and they get side shots; a tighter gap and the blob suffer less
  from that, but the blob loses anyway on fire.  Expect the dynamic concave still to win vs a dive, by less than vs a blob that stands.
- Tigers / Stouts as our side: the dynamic concave beats the straight line and the blob, as with Incisors and Brutes.

**Results, v1 logic** (data `sp_g`, `sp_b`, `dv_g`, `dv_b`, `un_tiger`, `un_stout`.jsonl; 3 fights each; NOTE these ran with the v1 reform
trigger, which fired 2-7 times a fight -- worst for Incisors vs Brutes -- so the numbers mix spacing with that bug):

| ours vs enemy (enemy's splash radius) | 40-50 | 55 | 70-75 | 86-100 |
|---|---|---|---|---|
| Incisors vs Incisors (5.5) | **0.72** | 0.67 | 0.51 | 0.39 |
| Brutes vs Brutes (24) | **0.88** | -- | 0.86 | 0.72-0.78 |
| Brutes vs Tigers (32) | 0.74 | -- | 0.77 | 0.63-0.77 |
| Tigers vs Tigers (32) | -- | -- | 0.36 | **0.48** |
| Stouts vs Stouts | -- | -- | 0.77 | 0.77 |
| Incisors vs Brutes (24) | 0.17-0.43 | 0.13 | 0.23 | 0.46 (all poor, 4-7 reforms a fight) |

| dives (the enemy drives 600 past our centre) | dynamic | straight line | blob |
|---|---|---|---|
| Incisors vs diving Blitz | 0.68-0.75 | 0.64 | **0.73** |
| Incisors vs diving Incisors | 0.67-0.78 | 0.54 | 0.21 |
| Brutes vs diving Blitz | 0.81-0.92 | -- | 0.72 |
| Brutes vs diving Incisors | 0.87 | -- | 0.54 |

| other units as ours (vs the same unit) | dynamic | straight line | blob |
|---|---|---|---|
| Tigers | 0.36-0.48 | 0.30 | 0.09 |
| Stouts | 0.77 | 0.58 | 0.07 |

- **Vs little splash, tighter is better** (user right): Incisors vs Incisors 0.72 at 40-50, 0.39 at 95.
- **Vs splash, wider is NOT simply better** (user and I both expected it): Brutes vs Brutes did best at 50 (0.88) and worst at 86-95; vs Tigers
  50-95 about the same.  Only Tigers vs Tigers liked wide (0.48 at 100 vs 0.36 at 70).  The first studies already said splash is the small part
  of exposure (a Brute shell hits 1.59 units in a blob, 1.25-1.42 in a line); a wider line costs width / reach (combat width cap 3) more than it
  saves.  Why Tigers differ is a guess: bigger, slower fights, and their own shells' splash on their own front (friendly splash) -- untested.
- **Dives:** the concave held against diving Incisors (0.67-0.78 vs blob 0.21), and Brutes held against both.  **Against diving Blitz the blob did
  as well as the concave** (0.73 vs 0.68-0.75): the user's worry is right for a fast, short-range diver -- the formation's edge disappears
  (the Blitz has to come to us; once inside, a blob has as many guns on it).  The concave did not lose to it either.
- **Tigers and Stouts:** the dynamic concave beat the straight line and the blob for both.
- `autogap` (k = 1.5 x median splash): right vs low splash (50), too wide vs Brutes (86), right-ish vs Tigers (100).  As a rule it is not right
  yet; the data say spacing ~2 x radius + 10-20 for most T1 matchups, wider for big T2 tanks.

**v2 (strength-based odds, dive, reform fix) and the threshold checks** (data `v2_*`, `v3_*`, `v4_*`, `v5_*`; 3-5 fights each; directional only --
user: "Don't worry too much about tuning combat sim, it is only directional, a real game is much different"):
- Reform fix worked: no more running from a straggler (reforms only when out-gunned in range and not ahead overall).
- Dive threshold (hp x dps, 5 fights each): at 2 x Brutes 0.56 / Incisors 0.63 / Stouts 0.67; at 3 x 0.64 / 0.75 / 0.66; off 0.66 / 0.69 / 0.68.
  2 x is only ~1.4 x the units -- too early.  Default now 3.
- Segment push vs kite (no dive): Brutes 0.61 (push 1.6 / kite 0.7) / 0.68 (3 / 1.0) / **0.84** (no push / kite below 1.3); Incisors 0.76 / 0.66 /
  0.78.  With the dive at 3: vs a blob 0.62 / 0.75 / **0.83**.  **In an even fight, giving ground beat pressing in**: the enemy that walks into our
  standoff pays.  This is why v1 (which kited a lot, by a bug) did well for Brutes.  Defaults now: no segment push, kite below 1.3, dive at 3 x.
- **Against an enemy that holds still, every setting stalled** (timeouts at 120 s, ~0.2 kept each side).  Attacking a held position is not
  solved -- in the arena all opponents but this one came to us.  Real games have both.
- A bug of mine on the way: a comment put in front of a statement on the same line disabled the dive for the v4 batch (caught from the
  `dives 0` count; v4 is still a valid push / kite comparison with no dive).
