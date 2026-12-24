# Gators used for what they are good at: raiding (2026-12-21, questions #72-74)

## 1. The point (user, after game 20261221_231125, MASS vs UPG)
> "Contest is taking to many units I would say.  I the bots are only really fighting in one spot ... I think it lost just because it was
> fighting brutes with gators, and hade very bad value effeicany.  What really needs to be found out is what units are good at and using them in
> the right situation.  The tools system that I set up but never filled out or used.  Gators can be good at raiding since if they keep moving
> there are not any ground units that can fight that can catch up to them.  They can drive by the eco ... There was a raid at 9 min that I think
> could have gotten a lot more damge done with better control.  When picking a spot to give a move command to you need to consider where the
> enemy buildings are since you cannot move on top of them.  You need to always keep moving away from what ever units are chaseing since if you
> do that they can never catch up with ground units only air ... You can make ~2 times as many gators as brutes and they are faster so as long as
> they keep moving away and drive past brutes they can only be stoped by air and they can kill a resonale amount of shuriken on their own ...
> It only defends what it must, but it breaks of as many units as it can to raid."

## 2. The mechanics
| | speed | range | hp | dps (ground / air) | metal |
|---|---|---|---|---|---|
| Gator `corgator` | **85** | 230 (beam, instant) | 820 | 94 / 17.5 | 120 |
| Brute `corraid` | 72 | 350 | 2000 | 81 / 15 | 235 |
| Pounder `corlevlr` | (slower) | 315 | | | |
| Tiger `correap` | 69 | 410 | 5300 | 150 / 0 | 690 |
- A Gator outruns every ground unit that fights it (Brute 72, Tiger 69): a pack that keeps moving away cannot be caught on the ground.  Its beam
  fires while it moves, so it can shoot what it drives past.  Same speed as another Gator: a Gator-vs-Gator chase does not close.
- What can stop it: air (Shurikens -- the Gator has 17.5 anti-air dps, so a pack kills some), statics it drives into, being cornered (map
  edge, buildings -- a MOVE onto a building ends short of it).

## 3. What happened (game 20261221_231125, the 9:00 raid; `[CK]` / `[COV]` rows)
- **Team 1 (UPG) group #5**, 29 Gators, ~3.9k: 9:06 DIVE at team 0's base -> 9:10 sweeps 1 eco -> 9:22 "sweep paused: enemy army 1251 in sight
  -- the army first" and focus fire on the army -> 9:24 "does NOT commit" -> 9:28 COMMIT on a nano -> 9:31 "army covers all the eco" ->
  9:51 spent (0 of 29 left after 161 s).  Whole raid side by 9:51: 40 kills worth 4.3k for 50 units (6.7k).
- **Team 0 (MASS)**: 74 raid launches and **1 kill** by 10:30.  Its groups were 1-2 Gators, "spent" within 0-4 s: area defence (`[COV]` covers,
  "1 unit for a threat worth 30", "25-35 units INTERCEPT") took every new Gator first, so nothing went out to raid.
- **Why that is not optimal (code):** click_army's raid group has `SWEEP_PLUS ARMY_FIRST` -- an enemy army in sight worth >= 0.3 x the group stops
  the sweep and the group fights it (Gators against Brutes: 0.5x the hp per metal, shorter range).  The group masses / holds / commits on
  defence-in-time checks -- it stands still.  Its MOVE points are not checked against buildings.  And area defence takes Gators before the raid
  groups do.

## 4. What more optimal looks like (the user's rules)
- Always moving.  Away from whatever chases (ground can never catch a Gator that keeps going).  Drive past eco and shoot it on the way; never
  stop to fight an army.  Move points never on a building.  Defend only what must be defended; every other Gator raids.  ~2 Gators per Brute.

## 5. The change (experiment)
`bar_framework/gator_pack.lua` (unit_runtime `GATOR_PACK`), test bot `candidates/CORE_v5_BANDS_GATOR` (= BANDS_UPG + GATOR_PACK + contest
`RAID_FRAC` 0.5, `FIELD_RAID` 0.5):
- a finished Gator is reserved for a pack (not click_army, not area defence) unless `mb.defence` is short right now; it joins the nearest pack
  or starts one -- no gathering;
- 2 Hz per pack: 16 directions 450 ahead; drop points on a building / off the map / not passable; score = eco near the point + pull toward the
  target cluster - danger in reach of the point - (toward the chasers x their value / ours); MOVE there spread across the direction; each
  Gator SET_TARGETs the softest eco / con in its range (cons first);
- chasers worth < 0.4 x the pack are prey (not run from); air is ignored;
- target: the best eco cell (500 elmo grid: value / distance, cells in reach of more than the pack's value left out); none known: the enemy base.

## 6. Expectation (before the game: GATOR slot 0 vs UPG, 14 min)
- `[PACK]` rows: packs out from ~5:00, chasers > 0 followed by "-> away"; packs live minutes, not seconds.
- More enemy eco killed by Gators than UPG's raid groups (UPG 9:51: 4.3k for 6.7k lost); value lost per value killed better than 1.5.
- Risk: the pack takes Gators area defence needed (DEF_SHORT only holds back NEW Gators); home raids may hurt more.

## 7. Results (real games, GATOR slot 0 vs UPG, 14 min; both lost)
| game | packs | eco killed by our Gators | enemy Gators' eco kills on us | result |
|---|---|---|---|---|
| 20261221_235010 (first version) | 1 pack; from 10:00 none ("margin 0.00": every Gator to the defence) | 1.8k | 37k (11-13 min) | lost on phi; income 1271 vs 680 at 14:00 |
| 2nd (replay `2026-12-22_07-53-36-678`) | 12 packs 5:00-11:30 | **5.7k (8-10 min)** | **50.8k (11-12 min)** | commander killed ~12-13 min |

First version, found in the game / eco_sim and fixed:
- margin rule -> `shortV` (area_defence now publishes the value its threats still need; the pack leaves at most that much per 30 s).
- the pack stalled mid-map 3 min in front of the contest (only a 450-ahead look) -> a route over a 500-elmo danger grid (Dijkstra, binary heap).
- Brutes counted as prey -> slower chasers are always run from.
- the pack's centre dragged home by joiners (eco_sim: ~17 elmo/s) -> join within 1500, the core within 800 of the median, stragglers split off.

Second game -- what the packs did (`[PACK]` rows, infolog):
- They now reach the enemy base (x 8000-9000 at 8:29-10:27, "eco near 21-42") but die there: pack #4 lost 10 of 11, #5 12, #6 16, #7 19.
  The chasers there are mostly fast ("slow 0"): enemy Gators, same speed -- running away does not shake them, and the packs are small.
- 12 packs of 1-26, rarely together: new Gators start their own packs far behind (JOIN_R 1500), packs merge only within 500.
- From 11:00 no pack: UPG's raid (its click_army groups, 50k of our eco at 11-12) kept `shortV` up and every new Gator went to the defence.
- RAID_FRAC 0.5 made fewer Brutes; not separated from the pack's effect.

Open, for the user's tips: how to deal with same-speed chasers (enemy Gators); whether small packs should merge on the way (no gathering);
when to turn for home to defend; why UPG's click_army raid at 11:00 did 50k when its 9:00 raid did 4k.

## 8. The user's notes on replay 2026-12-22_07-53-36-678 (2026-12-22, with two drawings)
- 7:54: a group that does mostly what it should; a few units stall for a second.
- 8:29: the wrong target -- "you always want to attack the flanks".  Drawing 1: from our side, a wide curve south round the enemy base to its
  south flank.  Drawing 2: "Bad" = straight into the lab blocks; "Good" = round the outside of the base, down to the exposed eco below.
- "The groups should also have one rascle with it so it has longer vission range.  We get a scout and see that the eco is completly exsposed,
  but the units dive into where the enemy unit production is and we could have easily guessed that is was there."
- "You want to attack as many diffrent places where the enemy is not, and where it would be hard for them to get to.  You want to go around as
  much as possible and pull units to chase you.  You run on the edge untill you dive past kind of."
- ~9:10: better, "but it should angle a little further out to pull the enemy units chasing it further away".
- 9:30 (top): "looking very good but then it gets triped up on pathing and turns around you want to keep moving in genrally the same direction
  so that chacing units can't catuch up and you spend less time turning sinc that slows the unit down."
- "You are trying to pull them appart by attacking all sides at once since you have more units and keep them chaseing with your faster speed."

Changes (gator_pack):
- target: eco within PROD_R 1500 of an enemy lab x0.15; x min(3, distance to the nearest lab / 1500) -- hard to get to; a target within 1800 of
  another pack's target x0.3 -- all sides at once;
- route: a cell within 1500 of an enemy lab costs up to +6 -- round the outside, the dive only at the end;
- momentum: + 1.2 x keeping the last heading (turning back scores -1.2);
- chased: + 1.5 x pointing away from the enemy labs' centre -- pull the chasers out;
- each unit's spread point is checked against buildings too (only the centre point was: a unit ordered onto a building stops short -- a
  guess at the 7:54 stall);
- one Rascal per pack (a free corfav within 3000, not a shadow / post), 300 ahead of the pack's move point.

## 9. Done in click_army instead (2026-12-22)
User: "Are you building entirly new raiding logic.  I think that some of those things should already be part of the code" -- they were.  The
bot already runs click_army's FLANK_DIVE + LAB_AVOID (flank, dive at eco far from labs), GROUP_SCOUT (a Rascal, user 2026-11-24), ECO_SWEEP +
NO_FIGHT / NO_ATTACK (move only, shoot on the way), TIME_DEF (defence in time, NEAR_OTHER: pull them apart), JOIN_SAFE (no staging).
gator_pack.lua duplicated them; removed (user: "Yes get rid of gator_pack.lua").  Kept: area_defence `shortV` (published, not read yet),
eco_sim `--vac-s`.
New in click_army: `MOMENTUM` { TURN_DEG_S = 45, MIN_D = 200, CLEAR_R = 70 } (user: "Add the momentum for sure that is very important") -- a fast
attack group's heading turns at most 45 deg/s; every MOVE of its units is rotated about the core by what is left of the turn; the point is moved
off a building.  `[CK] group #N momentum: ...` at the group's end.
CORE_v5_BANDS_GATOR now: MOMENTUM, SWEEP_PLUS ARMY_FIRST 99 (never stop a sweep for an army), TIME_DEF HOLD_LOW false (no massing), raiders 50%.
Open: area defence still takes new Gators first (game 231125: MASS's groups were 1-2 units) -- not changed in this run.
