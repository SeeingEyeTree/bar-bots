# Open questions and hypotheses

Status: `queued` (written down, not studied), `studying`, `answered` (link to the study / principle), `parked` (not now, and why).
The user's points go here first, one entry each, in their words; then they are studied one at a time (`README.md`).

## Queued (from the user's notes, 2026-12-16)

1. **Brute contest control.**  "you are kind of going in and out standing still and fight commanding is not it"; "fight a little pull back to
   let rezed units join max like 5 seconds then fight again ... until 2x local advantage and then push further until critical mass is lost";
   "max 4 deep".  `bar_framework/contest.lua` was written for this (bursts / regroup / push / fall, lines of 20 x 4 as wings).  Open: does it
   fight in bursts in practice; do wings help or split the group; how does it compare with the user's MOVE-only, always-moving contest?
   -- status `queued`.
2. **The contest group pushed into the enemy base and died (t1g_48i 7:39-11:00).**  See `studies/2026-12-16_contest_push_into_base.md`.
   Uncommitted change (not yet run): targets need 1.2x the defence in time, the current target is re-checked every 3 s, the fallback is to hold
   0.45 of the way, the defence no longer borrows contest units.  -- status `studying` (experiment not run).
3. **Why is the fire rate low in real fights?**  Bot 0.12-0.57 vs the user 0.48-0.77 (tracker `fire_duty`).  In the arena a blob of 100 fires
   ~0.55, a line ~0.69.  Is the in-game gap the formation, the target switching, the "aiming" share (0.12-0.37 in games vs ~0.12 in the arena),
   or set targets on things out of range?  -- `queued`.
4. **The late eco race.**  t1g_48b and 48h were lost after the bot led: T1G's income ran away from ~12:00 (14:00 794 vs 1316; 20:00 2.8k vs 5.8k)
   while our army was bigger but did not hit their eco.  What does T1G do at 12-16 min that we do not?  -- `queued`.
5. **The defence held every Incisor (t1g_48g 11:00: COVER 52, no raid group).**  How much of the army should defend, and from what?  -- `queued`.
6. **Raid hesitation at 7:30 (t1g_48f).**  A group turned toward the middle then back out to the flank -- it merged into another group.  Should
   merges only go to groups heading the same way?  -- `queued`.
7. **Commander kills.**  The pincer (two arcs, one unit per bearing) -- does it actually reduce D-gun losses and speed up kills?  Needs a game
   where a group gets to an open commander, or an arena scenario with a D-gunning commander.  -- `queued`.
8. **What does T1G do that wins the games it wins?**  Read its side of a lost game the same way as the user's replays.  -- `queued`.

9. **Where does a front saturate?**  (`concepts.md`, combat width)  Arena: the same units in 1 / 2 / 3 / 4 / 6 rows over a fixed frontage, and over
   wider / narrower frontages, for a direct-fire unit (Incisor, Brute) and an arcing one (artillery / missiles) -- fire duty, no-target share,
   damage.  Does the saturating depth depend on the weapon type as expected?  -- `answered` (`studies/2026-12-16_combat_width.md`:
   yes -- Incisor ~2-3 rows (lanes + reach), Brute ~3 (reach), artillery 6+; best 2-3 deep for Incisors and Brutes; plus three surprises).
10. **Combat width against a line.**  Every arena test so far was against a blob.  Both sides in lines: does the 2-3 deep result hold, and does
   the wider line still win?  -- `queued`.
11. **Spacing against splash.**  Spaced lines took 0.4-0.6x the damage per enemy shot a blob took.  How far apart is enough against a given
   area of effect, and when does spreading out start to cost (stretched, broken through)?  -- `queued`.
12. **Artillery: move or stand?**  Moving artillery dodged shells (3-9 damage per shell vs 13) but fired 0.25-0.40 vs 0.66 standing.  Does a held
   line that shuffles sideways between shots get both?  -- `queued`.
13. **Contest lines 3 deep instead of 4?**  `contest.lua` MAX_DEPTH 4; the arena says Brutes fire ~3 rows deep.  A real-game experiment with
   the tracker's fire measures, once question 1 / 2 are studied.  -- `queued`.
14. **Lines hit from the side** (user: "if the enemy engages in a perpendicular line then it can go poorly").  -- `answered` for a held Incisor
   line (`studies/2026-12-16_facing_concave_exposure.md`: left side-on it loses outright; turning to face brings it back to even).  Open: a real
   flank (enemy already in range on the side), and how fast a group must turn.
15. **Concaves** (user: "most of your units shooting and less of theirs").  -- `studying`: a modest gain (more of ours in range, not fewer of
   theirs vs a blob; held concave beat an advancing line 8/8 but that may be my opponent steering at a horn).  Next: an opponent that steers
   at our centre; Brutes.
16. **Do the bot's Incisor groups shoot themselves in real games?**  The arena says an Incisor blob loses a third of its own hp to its own beams
   even against a target that does not fire back.  Measure in a game: damage taken by our units with no enemy within range; compare raid
   groups that bunch with ones that spread.  Possibly part of #3 (low fire rate, poor trades).  -- `queued` (high interest).  The user watched the replay (2026-12-16): "the units somehow managed to die without the enemy even
   shooting them" -- confirmed by eye.
17. **Why don't staggered back rows fire?** (user's stagger idea, `studies/2026-12-16_stagger_and_move_cadence.md`)  Staggered Incisor back rows
   fired no more at 55 or 80 apart.  A gate test: one unit behind a gap of known width, a fixed target, sweep the width.  -- `queued`.
18. **How should a formation be re-ordered?** (user: "pick a direction and not move very far off that path in one step")  At 0.5 s resolution
   no dithering was seen and a deadband halved the orders with little effect.  Next: fine-grained motion on a subset, and "leg" orders
   (slot + where it is heading) vs slot-chasing.  -- `queued`.
19. **Dynamic concave** (user: "good dynamic concave logic ... kite back into a better formation if it drops and re-engage").  -- `studying`
   (`studies/2026-12-16_dynamic_concave.md`): the best shape in every arena set (Incisors 0.68 vs 0.52 straight; vs a line 0.36 vs 0.14; Brutes
   0.82 vs 0.62).  Open: push / kite showed no clear gain; Brutes reform 2-3 times a fight (too often?); late reinforcements vs a line did badly.
20. **Attacking an enemy that holds.**  Arena: every dynamic-concave setting stalled against a held line.  Real game (t1g 144937, 11-14 min): 130-203
   Brutes moving 92% of the time, firing 2-11%, ~1300 short of the enemy army they targeted, while it grew from 172 to 323 units.  What does a strong
   player do against a held position at parity?  -- `answered` by the user (2026-12-16): go around -- keep ~1.5x in front of where they hold,
   send the rest to open another front; past ~2x local lead, reinforcements open more combat width instead (principles.md, concepts.md fronts).
   Tested in the bot 2026-12-16 (contest FRONTS): game 1 the second front walked into the main fight (no go-around); game 2 with go-around
   waypoints: two flank fronts hit their eco, their income fell 876 -> 489, commander kill at 17:05 (`studies/2026-12-16_brute_use_win_loss.md` 7-8).
21. **Cashing in a lead.**  t1g 150037: a 5:1 army lead from ~12 min, but 4 minutes on "target army" in the middle before going for buildings.
   What should a lead go for first, and how fast?  -- `queued`.
22. **Density and sticking in big groups.**  6-14 friends within 100 of each Brute; stuck units had 12-24 friends and 0-9 wrecks within ~100.  How
   much of the sticking goes away with real spacing?  -- `answered` (fronts game 1: friends within 100 3.6-5.5 from 6-14, stuck 1-2% from up to 10%).
## Queued (user, after the fronts games, 2026-12-16)

23. **Rez bots idle** (user: "The rez bots were not used well.  They could have been rezing much earlier but they were standing there doing
   nothing.  I think they could have relatively safely been rezing.")  -- `queued` (user: "can be saved for later").  Also (user): the rez bots
   should report ~how fast they add full-hp units back and how much reclaim is left -- "if there is only 2k metal on the ground they can only
   provide so many reinforcements" -- so the fronts can count them as reinforcements.
24. **A front standing still with clear targets / pulling back with no enemy in sight** (fronts game 2, 14:00 and 14:54).  Found: a lone
   Incisor (136) within ENGAGE_R made a 70-100 unit front re-form a concave round it.  Fix tried: contact counts from a share of the front's value
   (IGNORE; 8% in games 3-4, 15% from game 5 -- user: "10 gators is trivial if there are 50+ brutes in the front"); below that the front keeps advancing and shoots what it passes.  -- `studying`.
25. **Do the fronts go for an exposed commander?** (user)  They did not (contest.lua had no commander rule).  Added: commander seen in 10 s
   within 2500 and the front >= 1.5x its defence in time -> an arc round it at 0.8 x range, every unit in range targets it.  -- `studying`.
26. **The fronts vs other bots and spawns** (user: "Do a few more games vs a bot that we have not spent a lot of time playing ... Test
   different spawns and bots, and check for gaps").  -- `studying`.
27. **Attrition vs reinforcement per front** (user, fronts game 2 11:14: a new front "almost completely abandons the first and it slowly dies out
   and loses critical mass, since it is not getting reinforcements ... first keep the fronts that do exist strong while tracking how fast they
   are attriting and send extra units past that to a new front ... always maintain a strong position there while the reclaim is still there").
   Found: front 1 went 13.6k -> 6.6k (front 2 took 7k at 10:40) -> 6.5k (front 3 took 6.4k at 11:30); the need was a snapshot (1.8x the enemy
   near) with no allowance for losses.  Added: per-front loss / gain rates over 60 s; need + 45 s of losses; a front on >= 3k of wrecks needs
   1.3x and gives up <= 10%; a new front only when reinforcements cover the losses.  -- `studying` (from game 5).

## Queued (user, after game 6b -- corner spawns vs CORE_T1G_CLOAK, 2026-12-16)

28. **Time to value** (user: "How long does it take to convert the army value we have into something useful ... Main thing to track is 'time
   to value' / time to pay off").  `ttv_log.lua` built; measured on game 6b (corners) vs fronts game 2 (close): first shot 97 vs 58 s
   (value-weighted).  -- `studying` (next: into the stats tracker so every game reports it).
29. **Pounders on long rush distances** (user: "How long did it take most pounders to shoot on average ... it would have been much better if
   the pounders were never made and all that metal was just put into eco or tech or just units that could get to a useful place in a reasonable
   amount of time").  -- `studying` (with #28).
30. **Brutes over-chasing as defenders** (user: "the brutes are not really for defending ... use gators to defend ... brutes should only defend if
   they are absolutely needed").  -- `queued`.
31. **Rez bots left behind the Brutes** (user: "you want to keep them with since they are looking to start a fight").  -- `queued` (rez study).
32. **Spawn toward the middle** (user: "always have the bot spawn in the middle of the map to reduce worst case rush distance").  -- `queued`
   (the harness fixes the start positions in tests; this is about choosing a start in a start box).
33. **What counts as value** (user: "there are some nebulous things that are important but not easy to quantify.  If you make a threat and it is
   answered that means you either forced the units and slowed the enemy down a little bit or would need to make them anyway ... There are many
   different ways a unit can get value").  -- `studying` (`studies/2026-12-16_what_counts_as_value.md`: a map of value channels; forced response
   measured from the enemy's logs; time to value / kill pay-back measured; the kill credit's bias).
34. **Spam to fit more power on a reclaim field** (user: "can we fit more power in the same area to win a reclaim field").  -- `answered` for the
   arena (`studies/2026-12-17_spam.md` section 8: no; more Brutes add more than the same value of spam, even 6 rows deep, with or without enemy
   focus fire).
35. **Where does the real-game saturation come from?**  The user sees extra Brutes stop helping past a point; the arena never reached that point
   by range alone (deep rows refill the front).  Candidates: wrecks / pathing (Brutes stuck behind the front), reinforcements arriving as a
   stream, enemy static defence.  Spam might path through a wreck field where Brutes cannot.  -- `queued`.
36. **How do you win a reclaim field?** (user: "The question is how to win a reclaim field ... when to add rez bots, when to add brutes, when
   to add pounders, if and when to add spam ... It is not how do we trade well ... how to reinforce based on state and how to control the units.
   Diving to try and kill or force enemy rez bots off the field might be worth it").  -- `studying` (`studies/2026-12-17_winning_a_reclaim_field.md`;
   a new arena kind `field`: income, reinforcements, persistent wrecks, rez bots; first answers in its section 8).
37. **Reclaim or resurrect?**  The arena's field contests favour reclaim (raised units at 5% hp), by less as the rush distance grows; the
   user's own games resurrect.  Which conditions flip it (rush distance, build power, repair, how long a raise survives at the front), and does
   the referee's rez control (steps back whenever in reach) unfairly cut long raises?  -- `queued`.
38. **When does the field contest stop paying** -- how much wreck metal is left before the army should go elsewhere (user, #24: "always maintain
   a strong position there while the reclaim is still there")?  The arena logs the wrecks left each 15 s; not studied yet.  -- `queued`.
39. **Is the starter line over-built?** (user 2026-12-19: "I think it is over building bp").  -- `answered` (`studies/2026-12-19_line_nano_efficiency.md`:
   yes; 31 line nanos 47-56% busy over 16 min, and they built only 16-20% of the line's eco; the first ~6-10 earn their cost).
40. **A spine + fields layout for the fastest T1 expansion** (user 2026-12-20, the drawing `blueprints/general/spine_fields_v1.lua`: "I am not
   sure this is a good layout but I want to try it.  Trying to expand as fast as possible in t1").  One con per field drops frames, squares are
   mex / wind / nano (a nano when the next square would be in reach of fewer than 2), the spine's labs are there from the start.  -- `experiment`
   (`knowledge/plans/core_v5_fields_2026-12-20.md`, bot `candidates/CORE_v5_FIELDS`; expectations written before the first run).  First
   eco_sim pass: far behind the line bot (income 6:00 29-61 vs 117 m/s); the limit is frame droppers (1 con per field, field nanos wait 45%),
   not build power.  Next: more cons per field by need?

## Queued (user, after the FIELDS games, 2026-12-20: "I think it is worth studying how to build things")
41. **How to build things: the FIELDS opening** (user: "You have the commander skip helping build the first two nanos, the second con walks to
   narina out side of range of the first few nanos that are getting built and builds a nano by itself.  At 3 min it is 55% behind on m/s.  It
   just breaks a lot of the princples for building things").  -- `answered` (`studies/2026-12-20_how_to_build_the_opening.md`: builders on 5 one-builder sites; the commander never helped con #1 (a code
   path bug); block 1's 4 nanos built before the metal / energy to use them -- fixing that brought 3-5 min income to NEEDS' level in eco_sim;
   finishing frames faster on its own did little while metal was short).
42. **Finish things before starting more** (user: "you want to build things as quickly as possible since you only get the value out of them
   once they are finshed if you have 3 33% done wind tunrbines that is the same cost as 1 that is done but they give you nothing").  -- `queued`
   (part of #41's principle).
43. **Build power is local** (user: "build power is not global it is a local recource it has a limited range it can move but when moving it you
   are losing build time since it is not working").  -- `queued` (part of #41).
44. **Spend it all** (user: "You genrally want to have all the metal/bp spent and not banking it since it does nothing in the bank").  -- `queued`.
45. **The baseline is CORE_v5_NEEDS** (user: "Have needs be the base line not T1 T1 is older and has worse early scaling").  -- standing rule:
   FIELDS is compared with NEEDS, not by beating CORE_T1G.
46. **The first nanos have no plan** (user: "They are around the bot lab bot no eco is being built around them").  -- `queued` (part of #41).
47. **What carried over from the nano cols, the line scaling and base building?** (user: "The points that I have needed to go over with the
   nano cols and the line scaling and just genral base building have not gone through").  -- `queued`: collect those points and check FIELDS
   against each.
48. **A field con can walk backwards along a column** (user: "For the feilds you can have one con walk backwords and it is in range of most of
   the slots where it would build").  -- `queued`.
49. **Dual-use, concentrated build power: STACK** (user 2026-12-20: "put everything in nano cols/ the clasice afus stack set up ... We are
   effectivly making the nano cols but giving it all of the jobs ... add a new tracking for empty space that can be reached by bp and has a
   con that could place something there.  Basicly How fast can it react to something").  A new bot `STACK`: the nano columns from the start,
   doing every job (eco and army labs) by need; a new measure of reaction capacity (empty buildable space in reach of standing BP, with a con
   able to place there).  -- `experiment` (plan to follow).
50. **STACK's opening: eco first, nanos to catch up** (user 2026-12-20, real game `20261220_172346`: "The commander walks in the opening when
   it is the only build power and it is not needed, does not help with the first nano.  It stalls on making some of its nanos, at the very
   start.  You don't really want to be staling you want just enough to make the things you are building.  It is kind of nanos then eco when
   they need t be happning at the same time and it should be eco first you just use com to boost out nanos to catch up.  At 3:45 we have 3
   nanos that we spent 700 metal on that could sort of not really have been 14 mexs more than doubling the count").  -- `answered` in eco_sim
   (`knowledge/plans/stack_2026-12-20.md`, "Opening clean-up" and "A fixed opening": a planned 4-minute opening on the block's cells, the line's
   nano-lane rule, level with NEEDS at 4:00 and ahead after); the real game is the check.
51. **BANDS: NEEDS' line turned into bands** (user 2026-12-20: "The starter line is basicly a stack it I would just want it rotated ... Keep the
   spine").  `CORE_v5_BANDS`, `knowledge/plans/bands_2026-12-20.md`: level with NEEDS to 6:00 and 23% ahead at 12:00 in eco_sim; the real game
   vs CORE_T1G won on phi, income 10-15% under NEEDS' last game.  -- `experiment`.
52. **Cons later in the bands' opening** (user 2026-12-21: "2 cons in 240 metal and that could be mexs ... add cons as the bands that you have are
   getting saturated").  The con gate (`LINE_BANDS.CON_GATE_*`) fixed the opening's slow builds (32-47 -> 10-17 by 6:00) but cost 17% at 8:00
   and 12:00 (eco_sim, 4 seeds).  Open: why a delay of only cons #2-#4 costs ~10% at 8:00, and whether a real game (walking costs more than in the
   sim) agrees.  -- `queued`.
53. **Bands: energy over-built at the start** (user 2026-12-21: "It also seems to over build energy at the start ... it has 30k wasted at 6:00").
   eco_sim `ewaste` 22-32k at 6:00 (the tandem wind rule kept adding winds into a full bank).  Energy storage cells (lanes 1 / 2, column 6) + the
   spill guard (`LINE_WIND_SPILL` 0.9 past 3000 storage): 2-8.5k.  -- `answered` in eco_sim (bands plan, "Energy and nano walk").
54. **Bands: walk a little to place a nano in range** (user 2026-12-21).  `NANO_WALK` 128: chained 8 of 14 -> 10 of 15 by 7:00; the unchained ones are
   the first nanos of far bands.  -- `answered` in eco_sim.
55. **Bands: concentrate the working bands** (user 2026-12-21: "You need to cover a large area to scale quickly but that is harder to defend you want
   bands working with max bp ~4 nanos so that they can easily defend themselves").  -- `queued` (asked what "max bp ~4 nanos" means).

## Queued (user, scouting and the enemy model, 2026-12-21)

The list of what scouting finds out, and how: `knowledge/learning/scouting_information.md`.
56. **The first wave of scouts dies instead of turning into shadows** (user: "When the first wave of scouts goes to find the enemy base when
   they find an enemy group they first get a rough size of it and then follow it, the first wave of scouts seem to just die insted of turning
   into shadows ... It is most of the way there just a tiny bit off").  From the code only: `EI.Groups` leaves out commanders and buildings and
   `shadow_net` needs armed value >= `MIN_V` 100, and the FIND sweep has no danger check.  Studied: `studies/2026-12-21_scouting.md` -- the first wave are the Grunts; Rascals become shadows at once and die as shadows (danger has no memory, standoff from one group only, far-away assignments).  -- `studying`.
57. **Does a shadow keep its group?** (user: "I think the shadows do a okish job of following an enemy group I just want to make sure it works").
   Measure: share of time each seen enemy group has a shadow on it, and shadow deaths.  First numbers in `studies/2026-12-21_scouting.md` (17 of 20 shadows died in two games).  -- `studying`.
58. **Rush distance as a number** (user: "close and far rush distances need to be played diffrently").  How does a strong player play each
   differently?  -- `queued`.
59. **The enemy model** (user: "If you know where every enemy group is it is easier to match them and know how many units to defend with and how
   many to attack with").  Every group located, sized and matched with one of ours; eco / labs / tech / radar range from walking round their base.
   -- `queued`.
60. **Air scouts fly into enemy fighters** (2026-12-21 games: 12 and 15 Finches lost to `corveng`, no reaction).  -- `queued`.
61. **Grunts look at one target** (2026-12-21 far games: the early pair lived to ~7:00 but raided the same mex again and again; no enemy lab
   known until 9:00).  Should they walk the base first (labs, eco), then raid?  -- `queued`.
62. **A measure for the army that left home** (2026-12-21: `army10` ~0.4 is mostly their home army; what matters for defend / attack numbers
   is the part that leaves, seen in time).  -- `queued`.
63. **Reading the whole game by feel** (user 2026-12-21: "When a person is playing the game you have a vauge idea of what is possible, how much
   damge you got done how many units you have seen how much recimae was gotten the transtion the enemy has made ect.  Just everything that has
   happend in the game to vibes your way to if your are winning or not.  I think that can only really be done with ML and I can't do that since I
   don't have enough data and it would way over fit on bots").  -- `parked` (no data for ML; for now: shadows tracking enemy groups that move out,
   enemy attack paths and ours).

## Queued (user, the spine at T2 / T3, 2026-12-21)

64. **The spine cannot spend once T2 eco ramps** (user, CORE_v5_BANDS: "it builds many t1 labs with enough 'dedicated' bp, but it does not
   upgrade to t2 well ... expand, add bp, then add lab ... make the right con there ... t1 air labs are going where the t2 lab should be ...
   an idea of 'ownership' for each nano"; drawing `blueprints/general/Upgrade_path.lua`).  Plan + first findings:
   `knowledge/plans/spine_upgrades_2026-12-21.md` (eco_sim: the contest split takes the Tigers' / Demons' share, so the spine is never asked
   for a T2 ground lab; corap read as a T2-lane lab).  -- `studying`.
65. **The army's share of the unit cap** (user: "unit cap of the army").  BANDS eco_sim: 2,134 army units, the 3,000 cap full at ~18:00, then
   no spend.  -- `queued` (after #64).
66. **The metal float from ~10 min** (user: "Clearly the main thing that needs to be fixed is the metal float").  Both mirror sides hit
   storage cap by 12:00; 12-15 labs at 1/3 output, ~10k of ~60k BP at labs; the spine opens a block every 6 s and starts a plant at once,
   built by one con (80-100 s each), 29 lab jobs at 14:00.  Study: `studies/2026-12-21_spine_float.md`.  -- `studying`.

## Queued (user, past T1 units and the unit cap, 2026-12-21)

67. **Tigers into mass: when do the lab and BP pay** (user: "You only really start adding tigers in once you cannot realistically keep spending
   on brutes ... finding the game state where the lab and bp are not to costly, and they would actually be helpful").  Study:
   `studies/2026-12-21_tigers_in_mass.md`; test bot `candidates/CORE_v5_BANDS_MASS`.  -- `studying`.
68. **The army's share of the cap as slots** (user: "to much of the unit cap is going into eco ... 150 head room and then a unit living for
   ~200 seconds").  First rule in the same study (cap_mode / needs `ARMY_SLOTS`).  -- `studying` (with #65).
69. **Higher tech as utility on the same combat width** (user: "Tech is the only way to add extra combat power to the same combat width").  Where
   in a contest line do longer-range units stand (Tigers in the back rows fire over the Brutes)?  -- `queued`.
70. **Fewer units, more fronts** (user: "if you are getting attacked in 4 different spots it is harder to split and defend").  What count does
   the army need to cover its fronts before quality pays?  -- `queued`.
71. **Payback time of a tech unit** (user: "slower than t1 units so it takes longer to get to the front ... less dps per cost so you need to keep
   it firing for longer before it pays off").  Measure: time to the front + time firing before its cost is traded.  -- `queued`.

## Queued (user, unit roles and Gator raids, 2026-12-21)

72. **Gators raid, always moving** (user: "always keep moving away from what ever units are chaseing ... they can never catch up with ground
   units only air"; the 9:00 raid in game 20261221_231125).  Study `studies/2026-12-21_gator_raids.md`; `bar_framework/gator_pack.lua`, test bot
   `candidates/CORE_v5_BANDS_GATOR`.  -- `studying`.
73. **The contest takes too many units; the bots fight in one spot** (user).  -- `queued`.
74. **What each unit is good at, and the tools system** (user: "What really needs to be found out is what units are good at and using them in the
   right situation.  The tools system that I set up but never filled out or used"; `bots/fmp/tools/`).  -- `queued`.

## Queued (user, early aggression, 2026-12-22)

76. **Open with a vehicle lab, air lab second, Rascals instead of Grunts** (user: "4 rascles and then the cons then a nother 4 rascles ... lets the
   second lab ... be an air lab").  Test bot `candidates/CORE_v5_BANDS_VECH` (BANDS_UPG + config).  eco_sim, 4 seeds, income at 8:00 / 10:00 / 14:00:
   UPG 412 / 618 / 2,074; VECH 349 / 611 / 1,932; VECH without the Rascals 424 / 602 / 1,986 -- the lab swap is free, the 8 Rascals are the cost;
   with a vehicle lab second instead of air 315 / 513 / 2,070.  Three games vs UPG (close spawns), all lost on phi; the last (final config) 183
   vs 263 m/s at 8:00.  The early Rascals killed at most one mex by 5:00: a Grunt or the commander near the target sends a squad away.
   Open: where should early Rascals go to get value (a con walking alone, the far side, ROAM as in NEEDS)?  -- `studying`.

    **#76, round 2** (user 2026-12-22: "it should be cons first ... does not need to build gators to defend at the very start ... gread more by building
    less labs ... if the next building that a con would place is out side of range of a nano it places a nano on the side ... Raise the nano budget some"):
    3 cons, 4 Rascals, cons, 4 Rascals; `DEMAND_GRUNTS` / `EARLY_GRUNTS` off; no second line vehicle lab; LINE_BANDS `COVER_MIN` 1 and `NANO_SHARE` 0.05.
    - Band cells started with no nano in reach by 10:00: VECH 0 of 465-673 in 4 real games, UPG 36-92 of 396-546.  Bands did run away; the
      status row now counts it.
    - `NANO_SHARE` 0.10 left 39 of 60 nanos idle at 8:00 in a real game (0.05: 17-29 of 53-79); eco_sim could not tell 0, 0.05 and 0.10 apart.
    - Income at 10:00 VECH / UPG, final settings or near: 877 / 455, 912 / 436, 471 / 399.  UPG still won all on phi: army 9.6k / 17.0k, 0.4k / 12.3k (tracking_log #26), 6.6k / 17.0k.
    - Build power alone does not stop the first Grunts: 20 eco units (808 metal) lost by 6:00 in the last game; Grunts made 19 of all 21 attributed kills.
    - Open: do the nanos reach the raiders at all (home_defence rows), or are the losses at the line's far end, outside NANO_R?  Is the thin army at
      8:00-10:00 the price of the greed, or labs that start too late for the income?
    **#76, round 3** (user 2026-12-22: "50% behind at 3:40 ... What matters most is building placment ... the first nano does not help the lab but
    makes eco and other nanos ... only really need 3 cons for a bit ... The air lab is also too early"): tracking_log #27, #28.
    - At ~1k invested a nano (230 m, 3,200 E) is almost five mexes that pay back in ~21 s each.  The first one goes where it reaches the most free
      cells, off the lab; the next waits for 35 m/s.  Con #4 waits for 35 m/s, the air lab for 120 m/s or 1.5k banked.
    - eco_sim income 3:40 / 5:00 / 8:00 (4 seeds): 54 / 122 / 499, UPG 53 / 104 / 439.  Real game 20261222_160431: 3:30 39 / 41, 6:00 142 / 131,
      8:00 591 / 282, 10:00 1,171 / 343; no eco lost by 6:00 (guard nano, lab repair).
    - UPG still won on phi, 37.1k / 22.9k: army at 10:00 13.6k / 3.4k, labs 19 / 5.
    - Open: how early can the spine open before it costs the eco (eco_sim: opening at 70 or 90 m/s cost 8:00 income 406 / 461 against 499), and why does
      the second spine vehicle lab stand only at 8:12 with 591 m/s coming in?
    **#76, round 4** (user 2026-12-22, with a drawing: "hard for it to get bp in the next band ... area for nanos only two nanos wide and having a frount
    nano so that it can chain faster"): LINE_BANDS `STRIP` 96 and `FRONT_NANO` = { N = 2, ROWS = 2, WALK = 200, INC = 35 }.
    - Why it works: a nano reaches 400 + the target's half footprint (24).  Strips 3 wide repeat every 464, 2 wide every 416, so a nano now helps build
      the nano in the same place one strip over.
    - eco_sim, 8 seeds, start of a new band to its first 15 finished cells, before -> after: band 3 74 -> 68 s, -3 82 -> 57, 4 120 -> 82, -4 89 -> 77.
      Two wide without front nanos was worse than before (4 seeds).  Holding the next band until the cons have nanos (`OPEN_NANOS` 1 / 2) cost
      income: 440 / 394 at 8:00 against 463 without.
    - Price in eco_sim: income at 8:00 517 -> 481 (sd 33-50), with army spend at 7:00 2.3k -> 3.6k.
    - Real game 20261222_161931: first win over UPG on phi, 54.4k / 23.8k; army at 10:00 12.7k / 9.0k, income 755 / 414, eco lost by 8:00 246 (2,713 in
      the game before).  One game.
    - Open: 3.6k eco and most of 28 cons lost 8:00-10:00 (enemy air from 7:30); army still only 0.1k at 6:00 against 2.1k.
    - T2 check of the 2-wide strips (user: "might be a tiny bit slower but it should be fine"): eco_sim, 4 seeds to 16:00, 3 wide / 2 wide: metal made 797k /
      737k, mohos 244 / 222, fusions 32 / 30.  Per area no slower (median 176 / 157 s, 11 own nanos at the start, 18 at the end).  Income flat from 14:00
      in both: the unit cap (~2,600 units), cap mode reclaims the T1 mexes.
    - Real game 20261222_164652 (18 min): 6,904 m/s at 18:00, 52 fusions + 232 mohos, UPG down to 20 units; second win in a row.
    - Open: 171k metal banked at 18:00.  The T2 pass started 5:40 but the first area finished at 11:49, and 8-26 T2 cons worked for 21-40 areas wanted: one
      T2 air lab (`MAX_LABS` 1, the user's choice) makes them all.

77. **Mass air as the early defence: how many Shurikens stun a raid?** (user 2026-12-22: "gread as much as possible in t1, and fighting with mass air
   ... how many shuriken does it take to stun X group of units without losing too many").  Answered in the arena
   (`studies/2026-12-22_shuriken_stun.md`): 0.9 per tank, 0.6 per Grunt / Pawn, 2 per mobile AA is the least that works; x 1.25 is safe; at 0.75 most die.
   Not in the bot yet.  -- `studied`.
   - Next (user): how much air wins a fight through AA, and with what micro?  -- `queued`.
   - Next: how early must a raid be seen to build the number (30 = 39k energy), and what kills it while it is stunned?  -- `queued`.

78. **The air force that lets us build as few units as possible** (user 2026-12-22: "we can bring anything very quickly to a fight and win it ... What
   needs to happen for it to work is the map gets locked down").  Three parts, in the user's words:
   - *Air to ground*: Shurikens, Wasps, Dragons, then bombers "if a bombing run looks possible".
     - Shurikens as one force: "they can never go in 1 at a time".  `defence/stun_wing.lua` (area_defence `AIR.WING`, on in CORE_v5_BANDS_VECH).  -- `studied`
   - *Fighters*: T1 then T2, go with the Shurikens to protect them.  -- T1 `studied` (#79), T2 `queued`: 77 of 80 Shurikens lost in game 20261222_182221 died to Valiants.
   - *Transports*: a Pounder (or several) dropped in front of a stunned raid's heading to kill it; flak trucks (Fury) to protect the air, not Lashers
     ("just make more figs"); Mammoths / Pounders to keep the flak alive; T2 bot cons / Twitchers as build power to lock a position down.  -- `queued`
   - *Locking down the map*: what does that take, and how is it measured?  -- `queued`

### #79 Fighters with the air-to-ground (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH
"Bring one air scout with the shuriken and make and bring fighters ... as soon as you see fighters comming towards the shuriken they should run away
... towards the closest ground aa we have, and have the figs ... fight command towards the enemy figs ... a floor of 1 fig per 4 shuriken ... a little
bit of aa in the base ... just Thistles".
- **Why there were no fighters** (game 20261222_182221): the target was there (339 value from 3:20, ~4,200 at 8:10) but the air labs got ~90 urgent
  Shuriken orders and 1 fighter order.  Two systems asked for Shurikens at the urgent tier (`defence:stun`, `need:eco:*`), above the fighter floor.
  77 of the 80 Shurikens lost were shot by Valiants, 30 of them at home.
- **Mechanic:** a Valiant shoots 680 and does 298/s; a Shuriken does 270 and has 83 hp.  Running away from ~1700 it takes ~38 s to be caught, so the
  running works if the fighters are seen early and there is AA to run to; at 700 it is too late.
- **Expected before the first game:** fighters >= 1 per 4 Shurikens at every minute from 7:00 (was 0); Shurikens lost to Valiants at least halved
  (was 77); most packs that run get over half home; 3-6 Thistles by 8:00 (~400 m).  Winning is not expected from this alone: UPG has 2-4x the labs.
- **Measured** (5 games vs UPG, 11 min, the version changing between them; won the last, lost four): Shurikens lost in a pack 5 / 0 / 0 / 4 / 8 a game
  (before: ~50 in packs and 30 at home).  At home still 0 / 0 / 30 / 25 / 0: the two bad ones are the games where the fighters ran out (0 at 10:00-11:00).
  Fighters per Shuriken 1:4 or better to 9:30 in four of five.  4-6 Thistles, 320-480 m.
- **What it taught.** (1) Fighters over a raid decide whether the Shurikens can work at all: the enemy answered with 17-83 fighters by 10:00 and
  45-60 Shurikens sat at home.  Past the ~24 that stun the biggest raid studied, another fighter is worth more than another Shuriken.  (2) An escort that
  chases far out against more fighters dies one by one (48-62 a game); outnumbered, it should fight over our AA.  (3) Air needs labs: 2-3 air labs
  could not make both.
- **Open.** Should a pack run from ONE fighter when it has 4-6 of its own with it (nearly every run was from the first one seen)?  Nothing kills what is
  stunned yet (the Pounder drop, #78).  61-66 escorts still lost in the game it won.  Metal floats at 9:00-10:00 with energy pull = income.

### #80 A few ground units with the air (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH
"making 1 gator that just defends the edge of the bp where it is going up would help ... air is the focuse but it still needs to make ground units, the
first lab should be makeing gators once the eco is going" / "just get rid of the commander d guning for right now" / "You might not need air labs".
- **Before** (game 20261222_185351): our first Gator was ordered at ~7:27; from 7:00 to 8:00 enemy Gators killed 32 of our things, nearly all eco.
  Nanos hold what is in their reach; the frames and cons just past it had nothing.  The commander D-gunned a lone raider four times at 6:15 inside our base.
- **Change.** `edge_guard.lua` + macro `STARTER_ARMY`: 1 Gator from 55 m/s (~4:00), 4 by 230 m/s, at the outermost nano on each side; from 150 m/s the first
  lab makes Gators at 8% of the income.  Commander D-gun off (VECH only).
- **Expected:** first Gator by 4:45, under 10 eco losses to Gators by 8:00, income within 5%.
- **Measured** (2 games vs UPG, one each at 15% and 8%): first guard 4:33 / 4:02; eco metal lost to enemies by 10:00 2,959 -> 0 / 0; cons lost 7 -> 0 / 0; phi
  60.8k / 55.9k (a draw), then 80.0k / 41.1k (won).  Game income at 10:00 757 -> 771 / 823.  eco_sim (no enemy, 2 seeds) says the cost is more than
  expected: 10:00 income 757 -> 656 at 8% (608 at 15%), 12:00 1322 -> 1298 (1165).
- **What it taught.** Build power defends only where it already reaches; the first one or two units belong just past it, and they pay for themselves.
- **Corrected by #81 (8 seeds):** the 4 guards cost ~3% of all metal by 10:00, not 14%; two seeds were too few.
- **Open.** A safe D-gun would need a check for our own buildings on its line.

### #81 What does early army cost the eco? (user 2026-12-22) -- `studied`; the user picks the floor
"How much does it cost to make units ... I can better decide what to put the floor at or how much to spend on army".
- **Method.** eco_sim, CORE_v5_BANDS_VECH, 8 seeds, to 10:00, no enemy: a Gator's metal + energy taken from the bank (`ecosim/army_price.py`); no build power.
- **A share of income 4:00-7:00** (army incl. the bot's own at 7:00 / 8:00 / 10:00; metal produced by 10:00): 0% 3.2k / 10.0k / 37.0k; 10% 5.9k / 10.7k /
  36.6k, -6%; 20% 7.8k / 11.8k / 32.5k, -16%; 30% 9.3k / 13.0k / 29.7k, -27%; 50% 11.8k / 13.8k / 26.3k, -40% (standard error 1-2%).
- **A batch:** 4 Gators at 4:00 -4% (2), at 5:00 -2% (2), at 6:00 or later ~0; 10 Gators at 5:00 -4% (2), at 6:00 or later ~0.
- **What it taught.** Early army is a loan from later army: past ~10% it buys less total army by 10:00.  The price falls fast between 4:00 and 6:00.
- **Where the bot is thin** (2 games): army at 6:00 464-684 against 1,130-1,564; level at 7:00, ahead at 8:00.

### #82 A small early timing: 16 Rascals, 4 Gators, 2 bombers (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH
"You want to make 6 rascles then the 4 gators then the next ten scouts ... Then drop the air lab and make 2 bombers ... as fast as you can without cutting
more than 25% eco"; "Make sure 3 cons are made before units".
- **What it is.** macro `OPENING_PACK` (units in order from the starter lab once con #3 is out, one con per `PER_CON` units, then the air lab, then its
  bombers with the lab held for them); early_pair `PLAN` (6 finders; 4 Gators with 10 Rascals just ahead of them); click_army `BOMBER_MIN` 2.
- **Expected** (eco_sim, 6 seeds): 16 Rascals 4:17, bombers 5:25, metal by 10:00 -13% at `PER_CON` 7.
- **Measured** (real games vs CORE_v5_BANDS_UPG; income against the mean of two games without the plan):
  | game | PER_CON | 6 Rascals | 4 Gators | all 20 | air lab | 2nd bomber | income 5:00 / 6:00 / 7:00 / 8:00 / 10:00 |
  |---|---|---|---|---|---|---|---|
  | 202756 | 7 | 3:02 | 4:13 | 4:48 | 5:41 | ~8:40 | -37 / -21 / -19 / -12 / -32% (before the fixes below) |
  | 203445 | 7 | 3:05 | 4:20 | 4:58 | 5:21 | 5:47 | -37 / -27 / -33 / -45 / -67% (lost) |
  | 203556 | 5 | 3:00 | 4:16 | 5:07 | 5:53 | 6:12 | -15 / -6 / -2 / +0 / -11% (ahead at the end) |
  | 204132 | 5 | 2:58 | 4:10 | 4:48 | 5:01 | 5:29 | -17 / -19 / -12 / -17 / -36% (behind at the end; also the nearest-con fix) |
- **Chosen: PER_CON 5.**  The sim was too kind to 7: real games had 4 cons at 5:00 and stayed short.  Single games; the income after 8:00 also depends on fights.
- **Damage done:** little.  No eco kills before 5:00 in 202756 and 204132; 120 and 43 metal of eco by 4:00 in 203445 and 203556.  The bombers killed 3 and 4
  things by 7:00 in 204132 and 203445.  The first Rascals now reach their base at 3:10-3:20 with 4-5 of 6 alive (before: 5 of 6 died on the way or at once).
- **What it taught.** A scout that stops to weigh a fight is not scouting: until the base is seen it should only run past.  The four Gators are the slow
  step (~70 s from one lab with no nano on it), not metal: the bank was 100-500 throughout.
- **Open.** A nano on the lab for the Gators would bring everything forward (the user asked that the first nano builds eco).  What should 16 Rascals do once
  their base is found: they still fight the Grunts they meet there two or three at a time.

### #83 Using the first Rascals well: dodge, trim, flank (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH
"The only time they should ever die to grunts or gatos is if they get cut off, or if they are trying to kill them ... attack the weakest spots and limit
expation".  `studies/2026-12-22_rascal_micro.md` 1-2; early_pair `DODGE`, `MICRO` (START 1.5, MEM, PASS_HOME), `ROAM`.
- **Open.** The flank bonus of the arena (and of the user's fight) is not there in real games yet.

### #84 The bot floats metal in real games (user 2026-12-22) -- `queued`, half diagnosed
- **Seen** (5 games, bank at 9:00 / 10:00 / 11:00): from 1.6k / 0.8k / 1.3k up to 2.8k / 8.0k / 12.1k and 2.1k / 3.4k / 20k; eco_sim ~1-1.5k / 2-2.3k / 1.5-4.3k.
- **Not the float rule:** in 211459 it switched on at 9:58, one nano moved to a lab, and the bank went on from 8.0k to 12.1k.
- **Likely:** the needs plan asks for ~470 Gators from 9-24 vehicle labs and has 0-1 (`[NEED] labs corvp 1/12`); 4 of 5 labs idle at 9:00, 7 of 9 at 11:00.
- **To decide with the user:** the plan is greed + mass air -- should that metal go to vehicle labs at all, or to more eco / air labs?

### #85 A lone Grunt on our half draws a crowd (user 2026-12-22) -- `studied` (part), on in CORE_v5_BANDS_VECH
"you send 1 gator if it dies great if not you only need to keep chasing it if there is expsoed things".
- **Seen** (212023): 2 edge Gators on one Grunt from 3:40, 4 Rascals on the same one at 4:35-4:55 on their way out.  (212612 showed 4 Gators + 7 Rascals at
  5:00, but early_pair had crashed there: the pack stood without orders.)
- **Done:** the pack passes enemies on our half (`PASS_HOME`); edge_guard `ONE_EACH` (as many guards as the enemy is worth) and `CHASE_R` 650.
- **Open:** after ~6:30 the army's own Gators still go in twos to fours; which planner sends them is not traced.

### #86 Bombers in twos, buildings only, stop micro (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH
`studies/2026-12-22_rascal_micro.md` 3; `bar_framework/bomb_micro.lua` + `bomb_pair.lua` (unit_runtime `BOMB_PAIR`).

### #87 Shurikens used a little offensively (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH
"stun one enemy group and that gives the ground units enough of an advantage to kill them easily"; "you don't want them to go too far past the ground units".
`studies/2026-12-22_shuriken_strike.md`; stun_wing `STRIKE`; 2 Shurikens right after the 2 bombers (`OPENING_PACK.AIR.THEN`).
- **Open:** no strike has won a real fight yet (3 games); following later armies than the opening pack; whether the same metal in Gators does as well.

### #88 Bombers: next target and way out planned, an air scout ahead, the stop micro in real games (user 2026-12-22) -- `studied`, still open: they die after 1-3 passes
"should always be looking for the next target and the path after they drop their bombs, after the 2 bombers make 1 air scout that goes just ahead of them to
find good bombing targets ... 2 bombers were needed to kill one area of mexs, with the micro each bomber could have killed ~ 6 mexs maybe".

### #89 The first ground units keep moving round the enemy base (user 2026-12-22) -- `studied`, on in CORE_v5_BANDS_VECH (`TOUR`)
"trim / prevent expansion ... keep enemy units busy.  The best way to do that is to keep moving and see as many different parts of the enemy base as it can ...
units just kind of hang out in front of the enemy base when they should be going to the back of it and sides ... move to the exposed parts, not linger".
(The user on the measure: damage efficiency, 157% v 57% in that game, "is not the most important stat and can be misleading".)

### #90 Tech very quickly: T2 air first (user 2026-12-22, answers #84) -- `studied` (`studies/2026-12-22_fast_tech.md`), eco cost after 10:00 open
"it should go t2 air faster that lets it make wasps that can kill ground units and t2 figs that are better in every way.  After t2 air it is t2 bots for
mammoths ... We can tech as long as we keep speed on the map.  I want to try teching very quickly."

### #91 Mammoths moved by the T2 transport (user 2026-12-22) -- built (`holders.lua`), little seen in games yet
"very good at holding an area but are very slow that can be mitgated by moving them with skyhoke the t2 transport".  Rules: more than 600 to go -> transport; it
must not be shot down: never over enemy units, drop early when enemy fighters approach; the Mammoth keeps walking toward its goal (it can be picked up moving).


### #92 A light contain: one Trapper goes forward with cameras and T1 walls (user 2026-12-22) -- built (`contain.lua`), see the study
> "I want to try adding a little bit of a contain, don't commit to and and don't let it stop units from pushing but having one con that just goes forward and
> makes walls, and radar can help I think.  Just make 1 con once the location of the enemy base is know that goes forward making radar along the way and tries
> to build t1 walls along one direction of the enemy base."

> "if units want to attack along a path that goes through the walls self d a gap in the walls" ... "I think you can put a 48 elmo gap between the walls and it
> still prevent pathing for enemy units" (tested: 48 stops nobody, 16 does) ... "Use a minelayer not a con to make the walls.  The trapper"

A Trapper cannot build a radar tower, so it leaves cameras (`coreyes`, sight only).  Open: should something else bring radar?

### #93 Gators only until the Shurikens cover, then Brutes (user 2026-12-22) -- done (`CONTEST.SHURI`)
> "Once shuriken are up in good number the bot can swap to brutes insted of gators.  It was staying on gators for too long, you just need them until shuriken
> can cover things."

### #94 Which units are AFK from 4:00 to 7:00 in CORE_v5_BANDS_VECH? -- queued (from the WEAKNESS FLAGS, 2026-12-22)
Tracker `afk_frac` is 0.36-0.52 between 5:00 and 7:30 in game 20261222_234601 (0.08-0.15 after 9:00).  The tracker does not say which units; bombers with no pass worth
its AA and the first Shurikens both wait at that time, but this is not checked.

### #95 Bombers must never bomb units: hold fire always (user 2026-12-23) -- done (`bomb_micro.lua` Hold)
> "A bomber was trying to bomb grunts it should not ever try and do that.  I think the problem is it is on fire at will for some reason always have it on hold fire."

### #96 Radar outside the base; the Trapper only walls, a con follows with radar (user 2026-12-23) -- done (`radar_ring.lua` FORWARD)
> "don't have the traper place camras, just have a con follow up and place radar some point later" ... "It does need better radar covrage, it is 7:50 and there is
> not a radar out side the base and we know where none of the enemy units are really."

### #97 Bombers too hesitant: least AA, not no AA (user 2026-12-23) -- done (`bomb_pair.lua` Routes)
> "They can go through aa you just want to take the path with the least of it, if they die and kill ~6 wind/mex that is worth and better than doing nothing 2 bombers
> are not worth anything later on in the game they might as well drop their bombs and get some damge rather than live and get nothing."

### #98 Offensive Shurikens: opportunistic target selection (user 2026-12-23) -- first version (`stun_wing.lua` STRIKE)
> "The offesive shuriken could use better target selection they need to be very opertunistic."

### #99 Wasps only once T2 fighters and Shurikens can stop a raid quickly (user 2026-12-23) -- done (`needs.lua` STUN_FLOOR, WASPS.SHURI)
> "wasps have less 'stoping power' it takes them longer to stop a raid group so they can just be unedr run if there are not enough you need enough figs and shuriken to
> be able to quickly stop enemy groups before you can start making wasps.  16 shurken can deal 9600 'damge' in the first volly 4 wasps deal 488.  You can only start
> making wasps when there is more time to respond to units and when you can make tons of them."

### #100 Do fighters protect Wasps? (user 2026-12-23) -- answered: no
> "Do fighters try to protect wasp"

No.  Fighters fly with the Shurikens (`stun_wing.lua` Escort, role STUN_ESC) or stand in the screen (`fighter_screen.lua`).  A Wasp is handed to a threat by
`defence/air.lua` and flies there alone, straight, with no look at enemy fighters.  Offered to the user: the Shurikens' escort rule for Wasps too.

### #101 T2 bots before T2 air; eat the T1 labs beside them (user 2026-12-23) -- built (`t2_direct.lua` EAT)
> "It does not make sense to go t2 air first if we are not going to make wasps.  Go t2 bots first and you can use t1 heavy trans to move them faster and just go t2 air
> when it is needed for the t2 pass on the bands and we have more eco to make wasps ... make sure you eat the t1 vech lab the bot lab blocks the exit and we would rather
> have bp on the t2 labs not the t1 vech lab there so just get rid of it.  The placement is good just get rid of the t1 labs so the bp can all be used for t2 units"

- T1 bot lab at 110 m/s -> its bot con -> T2 bot lab at 130 m/s -> T2 air lab at 350 m/s (220 / 350 / 600 give the same income in eco_sim).
- Once the T2 bot lab stands: the T1 bot lab, the first vehicle lab and the first T1 air lab beside it are eaten, the last two once another of their kind stands.
- The T1 heavy transport (190 metal) lifts a Mammoth: 1,200 elmos in 17.4 s, the Skyhook 12.0 s, on foot ~52 s (`tests/engine/transport_test.py`).

### #102 The T1 bot lab gets its own spot (user 2026-12-23) -- built (`t2_direct.lua` FOR / Beside)
> "You can have a dedicated spot for the t1 bot lab, it got placed in the nanos area and the unit got stuck one time.  Just give it its own location."

The spot was scored by nanos in reach only, so the nano strip between two bands won; mexes and winds wall that strip in.

### #103 The wall in one direction, a second Trapper for the other (user 2026-12-23) -- built (`contain.lua` Next / SECOND)
> "Have the traper make walls in one direction so it does not walk back and forth.  You would just add on a second traper latter to build walls in the other direction."

The teeth were ordered from the middle out, one left, one right: the walk grew with every tooth.  Now each Trapper has one arm and always takes the next place beyond
the furthest tooth.  The first goes toward the straight way between the bases; the second is ordered once 8 teeth stand, or that arm does.

- Army-less real game (20261223, 10 min): 5 teeth in a row from the middle outward, no walking back.  The second Trapper has not been seen: the first never got to 8.
- Real game 20261223_004728: chased off 16 times, 3 teeth, dead at 16:08.  2,000-3,900 from their base is still too far forward for a lone Trapper.

### #104 Every nano in range eats a lab that is being reclaimed (user 2026-12-23) -- built (`nano_broker.lua` EatAll, spine `CLEAR_ALL`)
> "nanos auto repaire damged things so one con was trying to reclaime the lab then the nanos would repaire it.  Have all the nano in range just eat the lab when
> reclaimeing it does not take very long."

Reclaim and auto-repair work on the same health.  The spine asked only its own nanos, once; band and line nanos in reach kept repairing.

### #105 Never stop scaling for more than a minute (user 2026-12-23) -- built (`macro_runtime.lua` ECO_CUT)
> "you almost never want to stop scaling since you likely don't have enough bp to fully use eco on army, it is better to lose some ground or take a little damge rather
> then stop scaling ... you need to deal with it while scaling.  I would say you can cut eco for a most a minute."

- Our bot had it too.  Game 20261223_002731 (lost): `attack` (80%) from 8:51 to 16:00 without a break.  Income 506 -> 623 -> 650 at 10 / 12 / 14 min; the enemy's 461 -> 716 -> 940.
- The metal was not even used: 8,020 in the bank at 11:00.
- The node leaves only when the defence covers the threat or nobody is near.  Under steady pressure neither happens.
- eco_sim with 80% wanted all game, 4 seeds, income at 12 / 14 / 16 min: 664 / 983 / 1250 without the limit, 734 / 1226 / 1720 with it.
- Real game 20261223_004728 with the limit: LOST outright near 19:00.  Income kept up (650 v 839 at 14:00, 1,076 v 957 at 16:00), but the enemy, at 80% army, built about twice
  our army a minute from 13:00 (41-59k v 11-24k) and had 89k v 33k at 16:00.  One game.  Open: how large may the enemy's army lead get before the limit gives way?
- The limit does not apply while the metal bank is over half full (added after that game).

### #106 Behind on army: static defence to slow the game (user 2026-12-23) -- queued ("Not really what I want to focus on right now")
> "The solution when behind is to slow the game down and make static defence or what ever will be most effective ... To do that right it would be working on the defence
> intrupt of the spine, it can be very hard to push into static defence and the way to do it right is slow, you would just by time and try and trade effectivly."

- This answers #105's open question: ECO_CUT stays as it is; the answer to a bigger army is the spine's defence interrupt.

### #107 A set number of bands from the unit cap (user 2026-12-23) -- built (`line_crew.lua` LINE_BANDS `CAP_FRAC`)
> "Have the bot decide how many bands it will make at the start of the game based on unit cap ... It would be better to have fewer bands so the base is smaller and
> easier to defend."

- Real games before it: 14 bands opened, the middle 4-5 had 80-147 buildings, the outer nine or ten 5-60.
- A full band is about 200 units (160 mex / wind + 40 nanos).  `CAP_FRAC` 0.4 of 3000 = 6 bands.
- eco_sim, all of #107-#110 on, 3 seeds, income at 12 / 14 / 16 / 18 min: 6 bands 952 / 1429 / 2119 / 2380; 8 bands 1053 / 1723 / 2223 / 2560; no limit 1236 / 2093 / 2013 / 2717.
- Without a limit the unit cap binds at 13:20 and income stands still for two minutes; with 6 it binds at ~17:00.  The price of 6 is the income at 12-14 min.

### #108 Walls along the sides of the bands, a Trapper each (user 2026-12-23) -- built (`contain.lua` SIDES)
> "have the traper make walls along the side of the bands so it is harder for raids to get in ... The walls will take up a lot of unit cap but that does not matter till it
> binds.  Just have walls be the first thing that goes.  Make a traper for each side, the wall is just a cheap way to slow the enemy down and give us more time to react."

- Replaces the forward wall (#92, #103).  350 outside the planned bands, from 100 in front of them back to the map edge, front end first: 63 teeth a side in eco_sim, complete at ~12:00.
- At 75% of the cap no new tooth, at 80% they self-destruct, the back ones first.  That is only 126 units: it buys about 35 s.

### #109 The spine grows along the front of the bands, two deep, then toward the enemy (user 2026-12-23) -- built (`slot_spine.lua` GRID `FRONT`)
> "have the spine grow in front of the bands insted of towards the enemy.  It only grows towards the enemy once it is two deep in front of the bands."

- eco_sim: 16 blocks fill columns -3 to 4 in two rows, the middle first; the 17th is the first in row 3.
- The rows follow the bands' direction, not the enemy's: with the corner spawns the old axis ran along the bands and the option did nothing.

### #110 More T1 fronts: two chained nanos, then a new front further down the same band (user 2026-12-23) -- built (`line_crew.lua` LINE_BANDS `FRONTS`)
> "You can have an air con build two nanos and then start its own band in the same line to get more bp surface area."

- eco_sim, 4 seeds, no band limit: 1759 -> 2008 at 14:00 (the 1759 has none of #107-#110).  With 6 bands on / off is within the noise (1380 / 1350); 1 or 3 lead nanos and
  a shorter gap also are.

**Real games with #107-#110 on** (v CORE_v5_BANDS_UPG).  012616: lost on phi, 448 m/s at 16:00, three band cons stuck and lanes without cons (tracking_log #47, #48).
013741, both fixed: won outright, 1079 v 473 m/s and 66k v 26k army at 16:00; five of the six bands had 100+ buildings at 16:00, the outermost on one side 20.  The walls stood (68 teeth a
side by 16:00-19:00 in 012616) and blew gaps for our own units.  NOT measured: whether they slow a raid.

## Overnight list (user 2026-12-23, going to bed: "keep running overnight"): reactive, and scouting well

> "How you win a game is by seeing where your enemy is putting their metal and preventing that from dealing damage to you and then seeing what openings they have to try
> and kill them ... It is about making the right unit for the job, knowing when you can get away with teaching and finding the weakest spot to attack the enemy while
> defending ... Adaptation and counter adaptation.  About getting the right tool for the job in the right spot."

### #111 Constant scout waves: a line of scouts flown across the map; track what the enemy spends on and where its metal is -- built
`scout_wave.lua` + `enemy_model.lua` ([WAVE], [EM] rows).  Why none flew at first: lab orders of tier "normal" for air scouts were never served in 13 minutes (the T1 air labs always had
something above them), which also means the scout wing had been getting no scouts.  Now tier "urgent", the only air scouting (picket and wing off), three abreast each minute.
Every wave dies (3 of 3) and still pays: one pass took what we know from 374 to 688 enemy units, base seen 12% -> 63%.
### #112 A scouted way into the enemy base with little AA -> bomb it ("I have seen plenty of times where the bot flies a scout very close to the enemy base and think it should try and bomb") -- built, does not pay after the first minutes
`needs.lua` BOMB_OPEN.  Game n3 (v CORE_T1G): 21 T1 bombers, 3,150 metal, killed ~1,500; 18 shot down between 12:35 and 14:10 by fighters the last scout pass had not shown.
Threshold cut from 900 to 300 of AA + fighters.  Open: bombers with an escort, or T2 bombers on one target.
### #113 A full scout of the enemy base shows no anti-nuke -> build a nuke -- built, the best trade measured so far
`macro_runtime` NUKE.  Game n3: allowed 6:16 (72% seen, no anti-nuke), silo ordered 11:00 at 600 m/s, up 11:36, fired 16:45 and 19:45.  Two missiles: 176k of buildings for 15.4k of
silos (missiles not counted).  We were behind on income (1,017 v 1,775 at 16:00); theirs fell 2,164 -> 1,293.  Our test bots never build an anti-nuke in time, a person will: this number is about
opponents who do not scout.  Now from 400 m/s.
**At the commander (2026-12-23).**  Read from the engine: a missile does 15,000 to a building and **3,000 to a commander** (3,700 hp), nothing left at 960 elmos.  Two on him win the
game, and he stands still for minutes (positions in n16, n18-n20 change by under 20 elmos for 6-8 min).  unit_runtime `NUKE_COM`: aim at his last sighting (90 s) when a quarter of the best
cluster's value stands there, always for the second one.  Being measured.
### #114 An endless stream of Brutes -> Demon / Mammoth ("it does not make a demon or mammoth to trade very effectively into them") -- answered by #115: Banishers first, Demons later
Mammoths lose to Brutes at equal metal in the arena, with or without Brutes in front.
### #115 What ground units beat medium tanks; Demons with rez bots behind them at the edge of range, "but you can't pay ~10k metal for the lab and 6k metal for the unit until there is the space for it" -- studied and built
`studies/2026-12-23_medium_tanks.md`, `skirmish.lua`, `needs.lua` SKIRMISH.  Real games: 11 Banishers killed 45.6k for 11k built (n2, v CORE_v5_BANDS_UPG); 18 killed 13.2k for 18k
(n3, v CORE_T1G, mostly Gators).  The enemy killed none in either game (one was hit by another Banisher).  Demons + rez bots only in the arena so far.
### #116 How to use air and transports well -- queued
### #117 When is it safe to tech -- queued
### #118 5 Mammoths with Brutes in front, "but they need to be pushing and getting value" -- queued
### #119 A Calamity eventually (denies a range of 6100); T2 radar at some point -- queued
### #120 How can the enemy circumvent us, and we them -- queued
### #121 Test v a few different bots (overfit less); once winning decisively, mirrors with small tweaks -- running
20-minute games of the night of 2026-12-23, one each, so a result says "not broken" and not "x % better".  Army value at the end, ours v theirs.
| game | opponent | result | what it showed |
|---|---|---|---|
| n6 | CORE_v5_NEEDS | lost 17:20 | raids starved the constructors (tracking_log #52) |
| n8 | CORE_v5_NEEDS | won outright before 18:00 | 18 band builders at 9:00 after that fix |
| n9 | CORE_v5_WASP | won on score, 179k v 55k | Banishers in one blob chased the nearest group: 0.25 net per metal |
| n10 | CORE_v5_WASP | won on score, 245k v 0.5k | in squads: 1.33 net, none lost; the commander still lived |
| n11 | mirror, Tzars v none | Tzar side, 144k v 88k | Banishers 1.82 v 0.88 net, 11k v 73k lost; both nukes hit nothing (hidden anti-nukes) |
| n12 | CORE_v5_BANDS_GATOR | won outright ~18:00 | |
| n13 | CORE_v5_WASP | won on score, 214k v 60k | 51k of our 137k army losses were our own splash |
| n14 | frozen NEEDS_1215 | won on score, 146k v 41k | income 1,158 v 2,414: ahead in army and falling behind in eco (#122) |
| n15 | mirror, SAFE_FIRE v none | the side without it, 148k v 18k | an unseen silo and its nuke decided it (tracking_log #54) |
| n16 | frozen NEEDS_1215 | won on score, 133k v 15k | income 1,732 with a T2 floor (#122) |
| n17 | CORE_T1G | **lost** on score, 59k v 73k | the T2 air lab's job vanished: no T2 eco all game (#56 of the log); scouts now reach the base (8 of 8) |
| n18 | CORE_v5_WASP | won on score, 97k v 37k | 55-100% of their base in view all game, but out-grown 1,089 v 2,958 (#57 of the log) |
| n19 | CORE_v5_WASP | **won outright ~16:05** | army 105k v 10k at 16:00, income 1,214 v 815; a nuke ~100 from the commander left him at half |
| n20 | CORE_T1G | won on score, 130k v 26k | the lost T2 job was given again at 8:38; two nukes killed 243k of buildings; 88k of our own units died to our own splash |
| n21 | mirror, ECO_CUT.AHEAD off v on | "on", 205k v 0 | **says nothing about the rule: it never fired.**  Two equal bots, and one lost everything: a single mirror decides nothing; from here a mirror question gets 4 games, both slots |
| n22 | mirror, current v BAN20 (`BASE_INC` 20, `PER_INC` 12, `MAX` 100: twice the Banishers) | BAN20, 106k v 93k | |
| n23 | the same, BAN20 in slot 0 | BAN20, 154k v 109k army, income 1,130 v 2,036 | 92 v 54 Banishers |
| n24 | the same, BAN20 in slot 1 | BAN20 | 73 Banishers kill 1.25 per metal, the other side's 22 kill 1.29: more of them, no worse each |
| n25 | the same, BAN20 in slot 0 | **current**, outright at ~16:00 | the loser had 6 Banishers: its spine never got its second T2 vehicle lab (tracking_log #60), nothing to do with the dial.  **BAN20 3-1 over both slots: adopted** |
| n26 | mirror, tracking_log #60's extra T2 vehicle lab on v off | on | it came at 18:14 |
| n27 | the same, on in slot 1 | off | came at 16:09; the first missile aimed at a commander: 10% health left (#61) |
| n28 | the same, on in slot 1 | off | came at 17:36 |
| n29 | the same, on in slot 0 | off | wanted at 11:54, stood at 15:23.  **On: 1-3 -- no sign that it helps** |
| n30 | CORE_T1G_BLITZ | won, 121k v 81k army, but income 944 v 2,330 | 41 air cons lost to a handful of fighters (tracking_log #62); one nuke 118k |
| n31 | CORE_v5_NEEDS (it in slot 0) | won, 148k v 53k army, income 1,434 v 1,388 | Banishers 2.7 per metal, one nuke 79k |
| n32 | CORE_T1G_CLOAK | won, 130k v 36k, income 1,032 v 3,647 | theirs outgrew us 3.5x while we killed the army |
| n33 | CORE_T1G_BLITZ | won, 126k v 24k, income 1,541 v 1,127 | a nuke on a 231k cluster |
| n34 | CORE_T1G_CLOAK | won, 77k v 65k, income 1,992 v 2,599; killed 216k for 29k | 73 air cons lost, bank full from 15:00 (tracking_log #63) |
| n35 | CORE_T1G_CLOAK | **lost**, 63k v 90k, income 3,489 v 3,783; killed 213k for 33k | 217k banked, too few labs (tracking_log #64) |
| n36 | CORE_T1G_BLITZ | won, 124k v 75k, income 1,216 v 1,478 | a nuke on a 260k cluster; the front stood at the middle of the map 14:00-18:00 (#125) |
| n37 | CORE_T1G_CLOAK | won, 115k v 67k, income 1,279 v 1,214 | two silos (15k) destroyed 234k |
| n38 | mirror, slot 0 with SK_STATE | slot 0 won, 142k v 47k |
| n39 | mirror, slot 1 with SK_STATE | slot 0 won, 134k v 75k army; income at 20:00 457 v 1,147 after the nukes |
| n40 | mirror, slot 0 with SK_STATE | slot 0 won by commander kill ~17:30 |
| n41 | mirror, slot 1 with SK_STATE | slot 0 won, 142k v 70k; income 1,769 v 641 |
| n42 | CORE_T1G_CLOAK (us in slot 0) | won, 92k v 19k; line air lab off |
| n43 | CORE_T1G_CLOAK (us in slot 1) | won by commander kill ~19:50, 171k v 0; killed 295k for 40k lost; first game with ~60 Tigers |
| n44 | CORE_T1G_BLITZ (us in slot 1) | won, 118k v 39k; behind in income from 14:00 (900 v 2,000), the nuke turned it.  (A first run was cut off by the PC sleeping.) |
| n45 | mirror, slot 0 with SK_TAKE (Banishers for Brutes) | slot 1 won, 117k v 37k: its nuke landed, the other was shot down.  SK_TAKE not adopted |
| n46 | CORE_T1G_BLITZ (us in slot 1), BAND_T2.FULL | won, 93k v 41k, but income 575 v 2,650 at 20:00: energy empty from 12:00 to 18:00 |
| n47 | CORE_T1G_CLOAK (us in slot 0), BAND_T2.FULL | won (wall clock ended it before 20:00), 94k v 37k at 18:00; income 1,807 at 18:00 against 634 in n42; first nuke 16:25; behind in army until 16:00, 52k metal banked at 18:00 (energy 6-9% full) |
| n48 | CORE_T1G_BLITZ (us in slot 1), + ENERGY_FIRST | won on points, 132k v 60k; income 2,278 at 20:00 against 575 in n46; energy still 5-10% full from 15:00 |
| n49 | CORE_T1G_CLOAK (us in slot 0), + E_DRY, WON / Tigers | LOST on points: army 90k v 64k at 20:00 but income 1,163 v 3,077.  First T2 area 14:03; one T2 vehicle lab blocked from 12:15 on; see #131 |
| n50 | CORE_T1G_CLOAK (us in slot 0, as n49), + SHARE, LATE, door fix | won on points 226k v 6k; income 4,129 v 490; but 256k banked, 15 of 20 labs idle, 60 Tigers did nothing (see #132) |
| n51 | CORE_T1G_BLITZ (us in slot 1), same | won on points 164k v 3k; income 2,732; Tigers in six groups from 13:31 killed 106k; Banishers 4.85 per metal; 3 silos killed 160k |
| n52 | CORE_T1G_CLOAK (us in slot 1), + VANISH, RICH | won on points 164k v 13k, income 2,265 v 1,156; known enemy army 13.5k v 13.2k real at 20:00, but our own counted as 40k of 164k, so "WON" came at 20:01 (tracking_log 72) |
| n53 | CORE_v5_NEEDS (us in slot 0), code as n52 | cut at 18:09 by the wall clock; won on phi, army 94k v 39k, but income 880 v 1,943: two cons lost at 5:02, the only T2 air lab killed by Gators at 11:55 and the next T2 con at 17:10, 0 T2 areas done against about 95 mohos of theirs (tracking_log 73) |
| n54 | CORE_T1G_CLOAK (us in slot 1), Tiger raids, reclaim rule; own army still undercounted | level: army 89k v 79k, income 934 v 1,080; 40 air cons shot down, band crew 20 -> 10 at 10:00, no Tiger group left, 18k of fusions into a full energy bank (tracking_log 74-76) |
| n55 | CORE_v5_NEEDS (us in slot 0), + own army counted right | won on points 203k v 84k, income 2,075 v 886 (n53, same matchup: 880 v 1,943); WON at 13:15; first lasting Tiger group 16:32, then at their commander from 16:45; Tigers only 0.49 per metal (141 built), Banishers 3.89 with 32.6k of our own shot (tracking_log 77) |
| n56 | CORE_T1G_CLOAK (us in slot 1), + REDO, fighters for their fighters, Tigers kept from the defence, REORDER | narrow win on points 138k v 124k: army 84k v 46k, income 904 v 1,306; ahead 3x on phi at 16:00 and not closed; 14 minutes of Tigers after single mexes (0.72 per metal), energy short with 5-21k metal banked 11:00-16:00 (tracking_log 76, 78); the one nuke did 81k, most of the damage to their eco; own Banishers 17k of ours |
| n57 | CORE_T1G_BLITZ (us in slot 0), + OWN only (old energy switch, old Tiger targets) | narrow win on points 163k v 153k: income 614 v 1,438 at 16:00, 920 v 2,260 at 18:00, then one nuke did 190k (24.7 per metal) and halved it.  688 Brutes from them 16:00-20:00; Banishers 2.0, Tzars 2.3, our Brutes 0.7.  One T2 area and 1-2 T2 cons from 9:00 to 16:00 (tracking_log 79) |
| n58 | CORE_T1G_CLOAK (us in slot 1, as n56), + BIG.CLUMP, energy switch fixed, OWN, 0.85 of the raiders' share to Tigers once WON | WON outright: a Tiger killed their commander at 16:51.  One group of 8-23 Tigers left at 13:39, straight at the base (7.6k in 100 s), eating buildings from 15:21 (their eco losses 4k -> 44k between 14:00 and 16:00), 4 Tigers lost to the enemy, 0.70 per metal (mostly eco).  Banishers 4.3, own units shot 5.9k (17k in n56, in 20 minutes with more Banishers) |
| n59 | CORE_v5_NEEDS (us in slot 1), code as n58 | LOST 15:23, commander killed by our own Banisher while 40 enemies stood round it; behind long before: income 245 at 10:00, 312 v 876 at 14:00.  176 enemy fighters built 9:00-13:00 against our 20, 25 T1 air cons shot down 9:00-12:00, 7 Thistles in the base (tracking_log 80, 81) |
| n60 | CORE_T1G_CLOAK (us in slot 0), code as n58 | about level: 142k v 164k on army + income, ours on phi; army 87k v 64k, income 912 v 1,662.  First Tiger group (peak 40) killed 42k of buildings and lost 36k down the middle; the silo took 304 s to build with 2 nanos on it, first missile 19:50 (tracking_log 82) |
| n61 | CORE_T1G_BLITZ (us in slot 0, as n57), + BIG.CLUMP, energy switch, FLOOR 250 / 125 | clear win on points 240k v 106k (n57: 163k v 153k): army 104k v 40k, income 2,268 v 1,112.  T2 cons 5 at 13:05 and 8 at 15:05 (n57: 1 and 3), income 1,083 v 621 at 15:00.  Theirs was still ahead until the nuke of 17:05 (2,425 v 1,322).  Tigers 1.07 per metal (0.73), 78k killed for 80k lost; 37k banked at 19:00 |
| n62 | CORE_v5_NEEDS (us in slot 1, as n59), + AA.LOSS, FLOOR, never on our commander | clear win on points 281k v 79k (n59: lost 15:23): army 85k v 18k, income 3,265 v 1,011; 14 Thistles, 7 air cons lost from 9:00 on (35 in n59; they also made fewer fighters early, 10 at 9:00 against 24); commander not killed, the big group massed for more at 19:00 with the enemy army at a quarter of ours (BIG.CLUMP.FINISH) |
| n63 | CORE_T1G_CLOAK (us in slot 0, as n60), + PROJECT silo, WAY | win on points 160k v 65k (n60: level): silo 52 s after its frame (n60: 304 s), missiles 16:25 and 19:25, the second hit 249k of buildings; before it 1,125 v 2,149 income.  Tigers 0.90; 23k of Brutes at 14:00-18:00 from seven eco needs that never counted the ones alive (tracking_log 83); 3 of the first 5 T2 cons shot down |
| n64 | CORE_T1G_BLITZ (us in slot 1), + FINISH; before ECO_ALIVE | clear win on points 227k v 93k: three silos 281k for 23k, army 100k v 51k, income 2,118 v 693 (1,151 v 1,896 before the first missile of 16:20).  WON called at 13:23 with 15k known and 25k real against our 32k; the Tiger group turned back in mid-map three times (0.85); 72k of Brutes at 0.68 |
| n65 | CORE_v5_NEEDS (us in slot 0, as n55), + FINISH, ECO_ALIVE; before UNSEEN | small win on points 167k v 149k (n55: 203k v 84k): army 98k v 57k, income 1,148 v 1,540.  Banishers 218k killed for 47k (4.64), Tigers 0.45 on 63k; WON at 13:15 with 13.8k known; T2 cons 4 from 11:51 to 17:09; silo up in 52 s but its missile, ready ~17:18, waited 110 s for a second one (tracking_log 85) |
| n66 | CORE_T1G_CLOAK (us in slot 1, as n58), + UNSEEN | clear win on points 278k v 28k: missiles 15:45 (100k of buildings in all; the first held ~50 s for a second) and 18:15; income 1,258 v 427 at 17:00 (597 v 565 at 13:00).  WON at 16:09 with 18.7k known / 26k about (13:15-13:23 in n64 / n65); Tigers 0.69, Banishers 2.89, Brutes 0.55 |
| n67 | CORE_v5_NEEDS (us in slot 0, as n65), + BORROW KEEP 0, more fronts, no missile wait | WON 18:58, commander killed by a Tiger.  Income 815 / 1,389 / 2,153 at 11 / 13 / 15:00 (n65: 315 / 400 / 578), theirs 306 / 490 / 743.  55k metal banked at 14:00, 199k at 19:00; one missile (34k) 180 s after its silo; Tigers 0.45 on 190k |
| n68 | CORE_T1G_BLITZ (us in slot 1, as n64), same bot as n67 | clear win on points 564k v 80k (n64: 227k v 93k).  Income 843 / 1,406 / 1,682 at 11 / 13 / 15:00 (n64: 556 / 575 / 856), theirs 508 / 728 / 1,196.  55k banked at 14:00, 98k at 17:00; one missile 187k; Tigers 0.43 on 206k; 299 Tigers did not end it |
| n70 | mirror: the n68 version in slot 0, us (+ T2_EARLY, GROUND) in slot 1 | win on points 349k v 128k, but not by the changes: no float and no air denial before 17:06, so neither ran.  Level to 16:20 (1,246 v 1,352), when both missiles flew in the same minute; theirs was stopped, ours cost them 188 of 357 mexes.  Brutes 0.08 on 75k and 0.04 on 69k; Banishers 1.38 / 1.60 against each other |
| n69 | CORE_T1G_CLOAK (us in slot 0, as n63), + T2_EARLY, GROUND | LOST on points 250k v 404k: income 400 / 774 / 829 v 570 / 877 / 1,416 at 11 / 13 / 15:00, 200 mexes v 470 at 15:00.  12 cons from 7:00 to 9:00 (n67: 19-39), first air con 9:25 (n67: 5:53), 4-10k banked from 7:00 to 11:00 (tracking_log 89).  Banishers 3.49, Tigers 0.66, Brutes 0.33; WON called at 10:57, taken back at 13:05; silo only at 16:56.  GROUND worked: 9 vehicle cons joined the T2 pass, 9 ground cons got stuck in areas and were reclaimed |
| n72 | CORE_T1G_CLOAK (us in slot 0), lending fix + TRADE | LOST at 13:34, a Gator killed our commander.  Income 1,337 v 580 and 28-41k metal banked, but our army was 9-13k v 23-27k: 4-6 labs all game against 9-21 (tracking_log 90).  First air con 6:08 |
| n71 | mirror: us (n69 changes, before the lending fix) in slot 0, the n68 version in slot 1 | LOST on points 65k v 356k.  Behind from 8:00 on (income 212 v 333, 16:00 1,743 v 861): the T2 air lab came 40 s early on a false income (tracking_log 91).  Both missiles flew at 15:25; we took more damage, having no anti-nuke at all (tracking_log 92) |
| n74 | mirror: us (n72 changes + INC_HOLD_S, PAR / BEHIND) in slot 0, the n68 version in slot 1 | clear win on points 315k v 74k; ahead on income from 6:00 and 1.6x at 13:00, before our missile hit at 14:30.  84 Tigers (58k) never fired: ordered from 16:50, out at 18:05, still ~1,300 short of the target at 20:00 (#136) |
| n73 | CORE_T1G_CLOAK (us in slot 0), same version | close: phi says us, the end score says them (126k v 147k).  Army 70k v 40k, income 939 v 1,776.  One T2 con at work from 11:17 to 17:17 (tracking_log 93); ground called won at 15:35, Tigers 0.85 on 40k, not enough to end it |
| n76 | CORE_T1G_BLITZ (us in slot 0), + ANTINUKE.PART, FIRST_KEEP | our clearest win so far, 479k v 2k.  Income 4,322 at 20:00; won ground called at 14:21, Tiger groups out at 15:17 / 16:27 / 18:38, their mexes 484 at 18:00 -> 6 at 20:00.  Tigers 1.05 on 129k, Banishers 2.98.  Our silo came only at 18:32 (tracking_log 94) |
| n75 | CORE_T1G_CLOAK (us in slot 0), same version | win on points 291k v 145k, decided by one missile at 18:40 (257k).  Before it they led on income (1,690 v 2,827 at 18:00) with twice our mexes; Banishers 2.69 on 62k held the ground.  Silo 14:56, six minutes after its con was ready |
| n78 | CORE_v5_NEEDS (us in slot 1), + CB.Reserve | WON at about 18:45 by killing the commander.  Income 2,604 v 615 at 18:00; ground called won at 11:23.  Banishers 4.44, Tigers 0.53 on 109k.  Silo ordered six times, never started (tracking_log 94) |
| n77 | CORE_T1G_CLOAK (us in slot 1), same version | WON at about 19:33 by killing the commander, the first CLOAK game we ended outright.  Income level (1,684 v 1,784 at 18:00), army 89k v 14k; Banishers 3.95, Tigers 0.75 on 101k.  Same silo fault; one Lua error in contest.lua at 19:23 (a missing position in `Dist`), it went on running |
| n80 | mirror: + WON.ECO, OWN_CON (slot 1) v the n78 version (slot 0) | LOST on points 251k v 323k.  WON.ECO never applied.  140k metal banked at the end with an empty energy bank (tracking_log 95); 31 Tzars (62k) killed 0.19 per metal |
| n82 | mirror: + GROW, WON.ECO, OWN_CON (slot 1) v the n78 version (slot 0) | clear win on points 332k v 177k.  Won called at 12:47 by income (914 v 283 known), the first use of WON.ECO; first Tiger group out at 14:02.  Banishers 0.95, Tigers 0.47 |
| n84 | mirror: + Tzar cap of 6 (slot 1) v the n82 version | LOST, 22k v 445k, commander dead at 19:55.  Behind on income from 6:00 (103 v 115; 239 v 366 at 9:00); their nuke at 14:39 hit 52k with our first two anti-nukes standing but not loaded: income 790 -> 564 by 16:00.  Tzars 0.37 (17 built: the cap is on how many stand, lost ones are replaced) |
| n86 | mirror: + STRAT_UNARMED (slot 1) v the n82 version | loss on points, 214k v 296k.  0 silo holds for us, 5 for them.  Their 50 Tigers (34.5k) lost 0 and killed 690: most of them waited at home and counted as army in the score.  Ours: 21 built, 0.06, in groups of 8-12 |
| n87 | mirror: + Tiger routing (slot 0) v the n86 version | narrow loss on points, 288k v 305k.  Routing not tested: our only Tiger group left at 19:44.  22 Tzars (44k) at 0.40; the winner had 2 Tzars and 70 Banishers at 1.85 |
| n88 | mirror: + Tiger routing (slot 1) v the n86 version | clear win, 398k v 168k; income 3,621 v 1,800.  Behind on income until our nuke at 14:30 on a 77k cluster (theirs 1,482 -> 793).  Tigers 0.81 on 70k (101 built, 18 lost in play), 56k killed, mostly buildings.  25 Tzars of theirs at 0.38 |
| n89 | mirror: + no Tzars (slot 0) v the n87 version | win 275k v 195k; income 3,041 v 1,730, even until 13:00.  Our Banishers 1.47, theirs 1.03 beside 17 Tzars at 0.51.  Tigers 0.80 on 66k (95 built).  The front held without Tzars.  40k banked at 20:00 |
| n90 | mirror: + no Tzars (slot 1) v the n87 version | narrow win on points, 319k v 299k; income 2,823 v 2,774.  118 Banishers at 0.70 (theirs 78 at 0.84), their 21 Tzars 0.23.  Tigers 0.12 on 57k: all routed, group #16 left at 17:44 and was still 2,500 from its target at 20:05 |
| n91 | mirror: + 20 s Tiger hold limit (slot 0) v the n90 version | clear win on points, 267k v 126k; income 2,529 v 975, ahead from 7:00 (227 v 142), before Tigers matter.  Longest Tiger hold 21 s (limit used at 13:48 and 18:34).  Tigers 0.46 v 0.43, 38 of 51 lost in play to Banishers; Banishers 0.77 v 1.43 |
| n92 | mirror: + 20 s Tiger hold limit (slot 1) v the n90 version | win on points, 329k v 272k; behind until 7:00 (149 v 205), income 3,620 v 2,772 at 20:00; our nuke at 14:30 on a 73k cluster.  Banishers 0.95 v 0.98.  Tigers 0.36, 37 of 43 lost in play to Banishers.  "Won" called at 15:41 on 23k estimated, about 46-59k real (#140) |
| n93b | mirror: + HOLD_ONCE (slot 0) v the n92 version (rerun of n93) | clear win on points, 300k v 52k; ahead on income from 7:00, their income 609 -> 377 between 15:00 and 16:00 after our nuke at 14:50.  Tigers 0.63 (32 built), 11 of 15 lost in play to Banishers.  Tzar-free on both sides |
| n94b | mirror: + HOLD_ONCE (slot 1) v the n92 version | LOST on points, 124k v 275k; income level to 9:00, then 656 v 373 at 11:00 and 2,277 v 977 at 20:00.  Too few Tigers of ours to judge the change (27 built, 0.03; theirs 89, 0.11).  The winner had no kill on our half for 330 s between 5:00 and 15:00, we 30 s: kills forward alone do not win, our eco stalled |
| n97 | mirror: + BUSY_S, labs from free constructors (slot 0) v the n96 version | loss on points, 195k v 237k; income within 20% most of the game.  No lab job was lost on either side, so the change is not shown to do anything; our third T2 vehicle lab still took 103 s (12:30 to 14:13) with 5-10k banked |
| p1 | CORE_T1G_CLOAK (us in slot 0), + PLAYS (no strategic BP) | WON at 19:01, a Tiger killed the commander.  Income 356 v 261 / 974 v 635 / 2,638 v 936 at 9 / 14 / 19:00, army 45k v 18k at 14:00.  121 Tigers 0.84 kills per metal, 17 Banishers 5.26, one nuke 75k.  Longest quiet spell 5:00-15:00: 30 s (theirs 90).  The plays themselves were small and late (715-940 metal, 61 s); plays 1 and 5 dropped |
| s1 | CORE_T1G_BLITZ (us in slot 0), + STRAT_BP, old play timing | win on points 321k v 123k, decided by one missile (238k).  Before it they were ahead: income 1,962 v 3,156 at 18:00.  Pad behind the base: 63 Tigers in plays 1-3.  200 Tigers 0.55 kills per metal, 87 of them lost to Brutes (they made 170k of Brutes); 36 Banishers 2.66.  Plays 1-5 dropped, longest quiet 5:00-15:00 180 s |
| s2 | CORE_T1G_CLOAK (us in slot 1), + STRAT_BP, new play timing | win on points 283k v 73k.  Pad put beside the base outside the walls: 14+ nanos and the lab lost at 11:04 after 2 Tigers, not back until 19:12.  165 Tigers 0.33, 36 Banishers 3.76, 3 missiles 111k.  Plays 2 and 3 left on time (23 and 28 raiders); 4 and 5 only 2-4 raiders.  Longest quiet 60 s (theirs 120) |
| s3 | CORE_T1G_CLOAK (us in slot 1, as s2), pad behind the base, still Tigers only | win on points 279k v 121k.  The pad was never attacked: 64 Tigers in plays 1-3, 27 in play 4.  232 Tigers 0.68, 36 Banishers 3.57, 3 missiles 123k.  Behind on income 14:00-17:00 (1,336 v 2,202 at 17:00; mexes 296 v 510 at 16-17:00), as in s1.  Plays small (470-960 metal until 17:06); longest quiet 120 s both |
| s4 | CORE_T1G_BLITZ (us in slot 0, as s1), pad with Banishers first, new play timing | win on points 256k v 135k.  Banishers and Tigers together killed 1.53 per metal (s1 0.99): 81 Banishers 2.07, 104 Tigers 0.92.  Army 74k v 37k at 15:00.  Economy weaker than s1's: 816 v 1,339 at 15:00, 950 v 1,859 at 16:00 (s1: 1,261 v 1,281 and 1,259 v 1,525); mexes 302 v 623.  One missile took 133k at 15:55.  Longest quiet 60 s (s1 180) |
| n95 | mirror: + "won" must last 60 s (slot 0) v the n94 version (n93 / n94 void: the PC slept 15:20-17:36) | win on points, 395k v 319k; income 3,609 v 3,121.  Won called at 17:11 (them: 13:55).  Our 168 Tigers left at 17:3x and later and killed 4.7k (0.04); their 58 killed 69k of buildings (1.72).  Banishers 1.22 v 0.75.  157k banked at 19:00 |
| n96 | mirror: + "won" must last 60 s (slot 1) v the n94 version | loss on points, 161k v 319k; behind on income from 6:00 (163 v 243 at 7:00).  Won called at 18:35 with a real lead of 0.84.  Banishers 1.06 v 1.67, Tigers 0.20 v 0.48 |
| n85 | mirror: the same, us in slot 0 | win 253k v 182k.  0 silo holds; longest finished Tiger hold 36 s; 44 Tigers 0.25, 30 of the 43 lost in play to Banishers |
| n83 | mirror: the same, us in slot 0 | win on phi only (score 189k v 198k; income 1,275 v 2,020).  40 Tigers built (27.6k), 0 killed, 0 lost before the end: they stood outside our base from 14:50 to 20:06, tracking_log #96.  Tzars 0.61 (7 built) |
| n81 | mirror: the same, us in slot 0 | WON at about 19:30 by killing the commander.  Income 3,984 v 890 at 19:00; Banishers 2.86, Tigers 0.25 on 110k.  In both games we led on income by 7:00 (210 v 114, 222 v 164), before GROW can act, so part of the margin is luck |
| n79 | mirror: the same, us in slot 0 | win on points 334k v 293k, also without WON.ECO.  89k banked.  Both n79 and n80 went to slot 0: no difference shown |
### #122 Ahead in army and out-grown (n14) -- a T2 floor and a spending rate for the skirmishers built, being measured
12:00-16:00, metal finished: we ~61% army, 16% eco (3 fusions, 5 mohos), 17% nanos; they ~45% fusions and mohos.  From 13:00 to 15:00 4-7k metal lay in the bank while ONE T2 area was at
work: the areas were counted from the metal nobody was spending, and the urgent orders spent it.  So the eco lacked orders, not only metal.
- **n16, same opponent, with both** (`BAND_T2.FLOOR` one area per 250 m/s from 400; `SKIRMISH.RATE` 0.2 of the income, 0.5 when their known army is worth more): won on score 133k v 15k army,
  income at 20:00 1,158 -> 1,732 (theirs 2,414 -> 1,286), 16 mohos by 16:00 (expected 25, had 8).  One game.
- **Wrong idea, dropped:** seven areas were open at 16:00, six short of nanos, none finished for 4 minutes, so "finish before you open the next" looked right.  eco_sim, 3 seeds, income at
  18:00: no limit 2,472; at most 3 / 2 / 1 short areas 1,795 / 1,862 / 996.  An under-staffed area still beats a closed one; the nanos come from elsewhere only when it is open.

### #123 What decides a mirror?  More mexes at 12:00; not the early raid losses (2026-12-23)
Ten VECH mirrors (n15, n21-n29), every tracker field, winner against loser.  With ~200 fields and 10 games many reach 8 of 10 by luck, so three were named first and then tried on 8 mirrors
outside that set (5 BANDS_UPG, 3 VECH):

| the winner had | in the ten | in the other eight |
|---|---|---|
| fewer eco buildings lost by 5:00 | 8 of 10 | 3 of 5 (3 equal) |
| fewer eco buildings lost to the enemy by 8:00 | 9 of 10 | 2 of 7 (1 equal) |
| more mexes at 12:00 | 9 of 10 | 6 of 8 |

So "raids before 8:00 decide it" was a pattern found by looking at enough fields; it is gone in new games.  The mexes at 12:00 hold up, but they may be the sign of a side already winning, not
the cause.  Open: what makes the count differ (205 v 259 on average) between two equal bots from 8:00 to 12:00.
- **First look at the cause:** from 8:00 to 12:00 five of nine losers finished no T2 mex at all (the winners there 7-15).  In n24, n26 and n28 the loser's T2 air lab was due 1-2 minutes later
  (it waits for 350 m/s); in n28 its first area then stood for four minutes with nothing in the bank.  The trigger itself does not matter: eco_sim, 6 seeds, income at 16:00 for
  220 / 280 / 350 / 430 m/s: 2,064 / 2,024 / 2,028 / 1,809.  So the loser is short of metal by then; what costs it that metal between 6:00 and 9:00 is still open.

### #124 Energy under 15% of storage for a third of the game: does it cost anything? (2026-12-23)
- **Seen:** from 10:00 on VECH has energy under 15% of storage in 20-80% of its 30-s rows, most other bots about 5%, often with metal piling up.
- **Tried (eco_sim, 4 seeds, which shows the same shortage, 37-55%):** 25% more energy margin in the T2 areas cut the stalled time by a third; metal spent by 18:00 stayed 3.29M v 3.27M, income the same.
  So in the simulator the shortage is not what limits us.  The simulator has no fights and no lost cons.  Not changed.
- **Answer (n46):** it does.  In the real game the shortage holds itself up: every builder is throttled, the power plants too (tracking_log #68).
- **Open:** n34 had full energy *and* a full bank; its limit was builders (tracking_log #63).
- **Why we need more energy than they do** (unit data, n36): energy per metal is 23 for a Banisher, 17 Tzar, 14.5 Tiger, 10 Brute, 9 Gator, 35-38 fighters.  Our whole economy ran at 16-20 energy
  per metal from 14:00, theirs (Brutes) at 11-14.  From 12:00 to 16:00 we built 14 fusions (50k) and 8 mohos (5k), they 5 and 70: their income went 702 -> 1,950, ours 585 -> 770.

### #125 The front stands still with three times their army beside it (2026-12-23, n36)
- **Seen:** 14:00-18:00 front 1 went press / engage / give at the middle of the map.  It weighed its own 10-17k of Brutes against 7-17k near it.  46 Banishers and Tzars (50k) stood with it; they
  count when it picks a target or goes for the commander, not in press or give, and they walk where the front walks.
- **Trial:** contest `FRONTS.SK_STATE` = 0.6 (that share of their worth counts).  Mirror n38 is the first game; one mirror proves nothing, four over both slots do.
- **Risk to watch:** Brutes pressed further than the Banishers' cover reaches; Brute losses per metal killed.
- **So far (n38-n40):** slot 0 won all three, twice with the rule and once without: no evidence for the rule yet.  n41 (slot 1 with the rule): slot 0 won again, 142k v 70k.  Four of four to the slot, two of four to the rule: SK_STATE stays off.  Banishers killed 1.2-1.4 per metal in n39, Brutes 0.07-0.10.

### #126 Slot 0 (west) wins every VECH mirror (n38-n41; n45 broke the run): why? (2026-12-23, n38-n41)
- **Seen:** four of four.  At 8:00 slot 0 has 18-31% more income (224-267 v 173-217 m/s) and slot 1 24-72% more army in three of four.  From 6:00 to 8:00 slot 0 finishes 55-62 mexes and 65-95 wind, slot 1 31-38 and 27-53.
  **All opponent games n33-n37 were played from slot 0, so those wins are partly the slot's.**
- **Ruled out:** placement (the opening orders are exact mirror images to 1:40, the layouts match apart from wind and nanos sitting 16 elmos over); cons walking (about equal); units and buildings lost before 8:00 (about equal).
- **Simulator, no enemy, 12 seeds a side:** level at 6:00, 315 +- 10 v 299 +- 6 at 8:00, 942 +- 16 v 851 +- 23 at 12:00.  So the code has a small bias of its own, too late for what the games show at 8:00.  The east's first T2 area
  gets 6.6 nanos of its own against 10.6 (and mostly starts one area further back), and has 1.5 mohos at 12:00 against 4.7.  Four seeds had said the same with far less certainty: use 12 for a 10% question.
- **Open:** what slot 1 does with its metal and builders between 6:00 and 8:00.  Until it is known, every comparison is played from both slots.
- **Against CORE_T1G_CLOAK the slot did not decide:** n43 from slot 1 was the clearest win of the night (income 323 v 176 at 8:00).  The advantage shows between equals only, on five games.

### #127 A nuke against Saviors (2026-12-23, n41): shot down although we knew they had four or five
- **Seen:** 17:30, aimed outside every known circle; a Savior had stood 490 from the spot since before 17:22.  The count was known, the place was not: they walk, and our sighting stays where it was made.
- **Engine:** coverage 1,750 for a Savior, 2,000 for a fixed one; all are interceptor type 1: they fire at missiles AIMED inside the circle, not at ones flying over it.
- **Timing:** the other side's first Savior stood at 12:44.  Our silo stands at 14:30-15:30 and the missile takes 3 more minutes, so against an opponent who answers with Saviors the nuke is late by five minutes; against the
  CORE_T1G family (none built) it decides games.
- **Idea, not built:** bombers on a known Savior first, the missile straight after.

## 128. Banishers win the ground but cannot win the game (user 2026-12-23, after watching a game) -- status: in progress

The user's points:
- With a large army lead the bot did not push the enemy base with only Banishers.  Not pushing was the right CONTROL choice (they would have died); the PRODUCTION was wrong.
- Banishers hold the ground and trade well, so they need less reinforcing: that frees metal.  The freed metal has to go into something that ends the game.
- Assault units are Tigers, Demons, Brutes.  Tzars are not assault units.
- Once the Banishers clearly win the ground: one big group of Tigers, attacking where the Banishers are NOT.
- Trading well also gives the space to tech, and to spend on the best way to get damage done.
- Banishers need something in front of them, or a critical mass.
- Banishers and Tzars only work against GROUPED units.  Forcing the enemy to split is good for us, but it is a risk: the user killed Banishers with medium tanks and Blitzes.  The bots do not know how to do that; a person does.

**What the games say.**  Of the recent wins only n43 ended in a commander kill, and it is the one with ~60 Tigers.  n44, n46, n47 and n48 had 40-100 Banishers, killed 169-202k of army by 18:00-20:00 and were won on points or time.

**What the bot did.**  needs.lua SKIRMISH wants Banishers by enemy army and income, up to 100, and never fewer because the ground is won.  No rule asked for an assault unit.

**Try 1 (first game n49).**  needs `SKIRMISH.WON`: army 2x the enemy ground army known (we know about half of it) with 12+ Banishers for 20 s -> Banishers capped at what holding takes, no new Tzars, Tigers by income (14-80).
heavy_push takes the Tigers in groups of 12+ to a cluster of buildings away from the Banisher front (`AVOID`), round the front (`FLANK`).  Expected: a first Tiger group out by ~15:00, more enemy eco destroyed 15:00-20:00 than in n47, our front holds.
**Result of try 1 (n49).**  The ground was called won at 16:01.  Tiger group of 11 left at 16:35, gone 18:27; group of 24 left at 19:02 and was still attacking with 21 at 20:00, when the game ended.
7 of the first 11 Tigers were killed by Tzars.  (The Tigers' 0.53 killed per metal in the unit table counts the 33 that self-destructed at the end, so it says little.)
11 is not the "big group" the user asked for, and it left too late to decide the game.  Next (from n52): the first group leaves at 20, or at 16 after a minute.


**Not covered yet.**  Something in front of the Banishers; grouped against split enemies; tech from the space won (Demons).

## 129. An urgent lab job waits behind the constructor's other jobs, or its constructor has a second owner (2026-12-23, n47) -- status: queued, causes found

- line_crew `QueueJob` puts an `urgent` job at the END of the list and does not break off a running job (eco_sim s2: the lab waited behind three nanos).
- An air con can be in the line's crew and in the spine's pool at once (eco_sim s1, con 1473): the spine overwrites its orders.
- n47: the extra T2 vehicle lab was lost four times between 16:26 and 19:48 (which of the two causes it was there is not known; the `[T2D] ... lost` row now says).

## 130. Banishers waste shots on a target that is already dead (user 2026-12-23, their replay of killing Banishers) -- status: fix built, first real games n50 / n51

The user: "they all locked on to the same target and over killed it ... You need to think about over kill with banishers so the shots don't get wasted."

**What the replay shows** (every Banisher missile followed to its target).
- Against Brutes, 6:04-6:44: all four Banishers fired at the same Brute in every volley.  10 of 18 missiles went at a Brute that the missiles already in the air would kill.
- Against Blitzes, 3:24-3:51: 10 missiles at 9 different targets, one wasted.  There the Banishers lost by distance: half the shots were fired under 354 range (they reach 800), and all three died.
  Fast tanks that close the distance and come from several sides beat a few Banishers even without wasted shots.

**The mechanic.**  A missile does 1,000 damage every 7.5 s and flies about a second.  Each unit picks its own target (the engine takes the nearest / best one), so units side by side pick the same one, and a Blitz (~730 hp) or a Brute (2,000 hp) dies to one or two.

**The fix.**  `bar_framework/shot_share.lua`: every loaded Banisher gets its own target, counting the missiles in the air and those just given.  Arena, share of the Banishers' value left, sharing against the engine's choice:

| enemy, in one group (2 runs) | 12k | 25k | 50k |
|---|---|---|---|
| Brutes | 0.33 -> 0.83 | 0.42 -> 1.00 | 0.42 -> 1.00 |
| Blitz | 0.17 -> 0.67 | 0.25 -> 0.58 | 0.42 -> 0.54 |
| Gators | 0.50 -> 1.00 | 0.67 -> 0.83 | 0.13 -> 0.58 |
| Tigers | 0.83 -> 1.00 | 0.50 -> 1.00 | 0.75 -> 0.96 |

**Not solved.**  Spread out, Blitzes still beat Banishers at 12k and 25k, and Gators at 12k and 50k (1 run).  Sharing removes the waste, not the need for something in front or enough of them.

## 131. Why n49's economy stood still (2026-12-23) -- status: fixes in, n50 / n51 running

- The T2 air lab was due by income only (350 m/s), which came at 10:44 (6:44-7:52 in the won games); its first constructor took 135 s because nothing helped it.  First T2 area 14:03 against 12:22.
- The T2 air lab was then placed 192 in front of the T2 vehicle lab's door: that lab could not let a unit out from ~12:15 to the end.  The place finder never looked at other labs' ways out.
- Five Saviors (6k metal) from a lab rule that still ran beside the need, which said 0.
- Fixes: due from 7:30 at 220 m/s (`LATE`); the first `coraca` gets the nanos in reach at high priority (`FIRST`); no lab in another lab's way out; the old Savior rule stands down.  eco_sim, 3 seeds: first T2 constructor 8:18-8:38.

## 132. A won game that is not finished (2026-12-23, n50) -- status: fixes in, n52 / n53 running

- At 18:00 the bot counted 41k of enemy army; they had 22k.  At 20:00 29k against 6k.  So "the ground is won" came at 19:51.
  The widget is told of an enemy's death only in its sight; Banishers kill at 800 range, often on radar only, and a dead tank stayed in memory for 5 minutes.
- From 18:00 the bank grew 44k -> 256k with 15 of 20 labs idle: the Banisher want was full, and the mass asked for Brutes only.
- What a person does: a radar dot that vanishes in the middle of your coverage is dead; a full bank with idle labs is an attack you have not started.
- Fixes: enemy_model `VANISH` (gone for 3 s from ground still covered 250 on every side = dead); needs WON `RICH` (metal piling up while not behind = assault units, up to 150); the first Tiger group is 20, or 16 after a minute.
- Expect: "WON" minutes earlier, known army near the true one, bank under ~30k, the enemy base destroyed or the commander dead before 20:00.

## 133. Tigers raid, they do not push (user 2026-12-23) -- status: built, first real games n54 / n55

The user: "Don't fight command the tigers don't have them use heavy push have them use raid logic. Make sure there is aa with them or figher covrage."

- What the logs showed (n50, n51): heavy_push and click_army both claimed the Tigers.  click_army launched groups of 1-3 that were "spent" a second later, because heavy_push had taken the units back.
- Now: heavy_push is off.  click_army `BIG`: Tigers raid in groups of their own (12, or 8 after 45 s; joiners on a safe way up to 40; up to 3 groups), with the raid logic's targets, turning away and commits.
- No FIGHT for them from anyone: army_broker `NO_FIGHT` turns it into MOVE (they shoot while they move).
- AA: 5 flak trucks per Tiger group (army_groups kind "big") and 6 fighters over it (fighter_screen `COVER`), unless known enemy AA there is over 600 metal.
- eco_sim (no enemy): first group of 12 out at 11:24, 6 fighters over it, first flak truck with it 21 s later.
- Look at: Tigers' kills per metal, `[CK] BIG` / `[SUP] big` / `[FS] COVER` rows, Tigers lost to air.

## 134. Reclaim wrecks unless metal floats (user 2026-12-23) -- status: built, first real games n54 / n55

The user: "have rez bots reclaim insted of rez if metal is not floatin ... It would be better to reclaim a t1 unit and make a t2 one. It can also help the eco run at max speed since there is more metal to spend."

- Why: a raised T1 tank is worth its T1 cost at the front; its metal back is part of a T2 unit or an extractor that pays for the rest of the game.  Raising is free metal only when metal is not what limits us.
- Now: rez_broker `FLOAT`: raise from a bank of 10 s of income (at least 1500) until under 4 s, else reclaim; the contest's rez bots ask the same rule.  Before: always raised past half way and with any bank.
- Found on the way: n50 had no rez bot all game with 7.8k of wrecks lying there.  The spine wanted a T1 bot lab from 8:18 and kept putting it behind other jobs.  Now T2_DIRECT places one from 400 m/s if none stands.
- Look at: `[RB] metal floats / is short` rows, wreck metal left on the ground, metal reclaimed, income at 12:00.

## 135. A big bombing run as a way to end the game (user 2026-12-23) -- status: queued, not urgent (the ground army comes first)

The user's points:
- Add logic that sees WHY a bombing run may be possible now; it is another good way to end a game.
- **One strategic thing at a time, as fast as we can.**  Only as many as we can afford: a nuke fast and on time is better than a nuke and a bombing run that are both late.
- Carpet bomb as much as they can.
- Come in from the side with the least AA, over the least build power (nanos).
- Target energy, and spread the bombers out.
- Scout how many fighters the enemy has, make more than that, and THEN make the bombers.
- The bombers come in as a rectangle, with just enough bombers tasked to each target.
- "There is some bombing logic in the repo but it is not great."

**What is there to build on.**
- `bomb_run.lua` (T1 run: clusters of eco, ~4 bombers a target area, fighters ahead), `bomb_pair.lua` + `bomb_micro.lua` (pairs, hold fire, stop micro, least-AA routes), `air_wing.lua`, `endgame.lua` (bombers at the commander).
- needs `BOMB_OPEN`: asks for bombers when little AA is known.  It does not look at fighters separately, does not plan a run, and runs beside the nuke, which breaks "one at a time".
- Known failure, game n3: 21 T1 bombers (3,150 metal) killed ~1,500; 18 were shot down, by fighters.  That is the user's "count their fighters, make more, then the bombers".
- `scout_wave` + `enemy_model` give the AA, fighters and energy buildings seen; the T2 bomber is `corhurc` (574, 1,520 hp).

**Order to study it in.**
1. One strategic project at a time: a single owner that picks nuke / bombing run / Tiger raid mass / Calamity by cost, time to finish and what the scouts saw, and holds the others back until it is done or ruled out.
2. The case for a run, as a log row first (no orders): their fighters, AA along the best way in, energy in reach, bombers needed, cost and time.
3. Fighters first: ours over theirs known by a margin, then the bombers.
4. The run: a rectangle from the side with the least AA and nanos, enough bombers for each energy target (its hp against the bombs of one pass) and no more, all dropping in one pass.
5. Arena: bombers needed per fusion / wind block, with and without AA; then a real game.

## 136. When is a game won enough to go for the kill? (2026-12-23, n74) -- status: queued

In n74 our army was 1.3x theirs at 15:00 and 1.9x at 17:00, so "the ground is WON" (2x) at 17:19 was right by its own rule, and the enemy estimate behind it was good (28-38k against a real 37-42k).
But our income was 3.6x theirs from 16:00 and they could not recover.  The Tigers need about 3 minutes from the first order to the enemy base, so a game decided at 15-16:00 was not finished by 20:00.
Idea: count an income lead (say 2x) with a smaller army lead (say 1.2x) as won too.  Risk: early on we see only about half of their income (n71 at 10:00: about 245 known, 552 real).
**#136, try 1.**  `WON.ECO = { K = 2.2, ARMY = 1.2, KEEP = 1.1 }`: an income 2.2x theirs known makes 1.2x their army enough.
How good the known income is (8 games, minutes 8-18): mostly 0.6-0.9 of the real one, at worst 0.46, at most 1.3 (n74 from 16:00, just after our missile).  Read back over those games, the rule changes only n74 (won about 16:00 instead of 17:19).
Test: mirrors n79 / n80 against the n78 version.  Expected: no difference where nobody gets 2.2x ahead; an earlier Tiger group where one side does.
**Result of try 1 (n79, n80).**  Untested: in a mirror nobody got 2.2x ahead in income.  It needs a game against a weaker economy.
**Try 1, first use (n82).**  Won by income at 12:47 with 1.5x their estimated army; the call was never taken back.  No sign of harm; one game.

## 137. How many Tzars are worth having? (2026-12-23) -- status: try 1 running (n83 / n84)

The user: "Tzars also only work vs grouped units."  Built and killed per metal, over the 14 sides of n73-n82 that made any:

| Tzars built | sides | killed per metal |
|---|---|---|
| 1-4 | 6 | 0.00, 1.44, 2.28, 2.69, 2.77, 5.24 |
| 8-10 | 2 | 0.31, 1.11 |
| 11-31 | 6 | 0.17, 0.23, 0.45, 0.45, 0.49, 0.71 |

The first few find a clump to hit; more of them do not find more clumps.  Not proven by this table: the bot orders more Tzars when the enemy has more Banishers, and those are harder games.
Range may add to it: a Banisher reaches 800, a Tzar 650.  The arena (tzar.jsonl) liked a 60 / 40 mix, but there both armies meet as clumps.
Try 1: `FRONT.MAX = 6` (was 20), alone, in mirrors from both sides against the n82 version.  Expected: Tzars above 1.0, and the freed metal in Banishers and Tigers; no harm to the front.
**Result of try 1 (n83, n84).**  Tzars 0.61 and 0.37, not above 1.0; one win on phi, one clear loss that has other causes.  Nothing shows the cap helps: taken out again.
MAX limits the number standing, not the number bought.  A better question for later: send the few Tzars only when a clump is in view.
**Pooled over n74-n87** (`unit_trades.py`, killed per metal built, 24 sides).  Sides with 8 or more Tzars (14): Tzars 0.43 on 484k metal, the Banishers beside them 1.28, better in all 14.  Sides with fewer (10): Tzars 1.28 on 64k, Banishers 1.79.
The same army in the same fight, so a harder game does not explain it.  The arena's 60 / 40 mix does not carry over: there both armies walk into each other; here a slow 650-range tank walks at an 800-range line.
Try 2 (n89 / n90): `FRONT = false`, no Tzars at all, against the n87 version.  Expected: 30-45k more for Banishers, their trade not lower; watch that the front does not break without something in front of them.
**Result of try 2 (n89, n90).**  Two wins, 275k v 195k and 319k v 299k; the front held both times.  The other side's Tzars: 0.51 and 0.23 again.  Banishers got 70k and 118k (theirs 64k and 78k), but their trade was only better in one of the two games
(1.47 v 1.03; 0.70 v 0.84), so "their trade not lower" did not hold in n90.  Kept: no Tzars.

## 138. The first anti-nuke is loaded about half a minute after the first nuke lands (2026-12-23) -- status: queued

n84: income 500 (ANTINUKE.PART's start) came late because we were behind; first Savior wanted 11:31, standing by 13:32, still not loaded when the nuke landed at 14:39 (first loaded missile 16:52).
In the six mirrors n79-n84 the first loaded anti-nuke came between 12:52 and 16:52, the first launch between 14:15 and 16:15.
The side that is behind is the one that gets its anti-nuke last, and a nuke on it decides the game.  Idea to study: tie the first Savior to the clock and to what THEY can afford, not to our income.


## 139. The Tigers walk up to the Banishers and turn round (2026-12-23) -- status: try 1 running (n87 / n88)

n85, Tiger group #15: from 15:42 to 18:06 it stood 830-1,380 in front of 10-29k of enemy army, turned away, picked another target behind the same army, came back.  Banishers did most of the killing (n81, n82, n85: 99 of the
145 Tigers lost in play) at a range of 800 against the Tiger's 410.  The enemy's Banishers held a strip from z 5,600 to 6,900 at 14:00-17:00; both sides of it were open.
Why: CLUMP sends the group straight at the cluster; LegPoint bends one leg of about 1k, and AVOID_ARMY only reacts to an army within 1,600.  `safe_route.lua` plans a whole trip round remembered armies, but this branch never asked it.
Principle: a short-ranged assault unit should meet a long-ranged line from the side or not at all; the way round has to be chosen at home, not at the edge of their range.
Try 1: `SAFE_ROUTE = { BIG_ONLY = true }`: only Tiger groups are routed, raiders are not (the user wants those to go in).  Expected: "goes round by" rows, fewer "steers AWAY" rows per group, a smaller share lost to Banishers, Tigers above 0.5.
Risk: a longer walk (+20-40%), and reinforcements still walk alone.
**Result of try 1 (n87, n88).**  n87 no test (one group, 19:44).  n88: three Tiger groups, all "goes round by" z 4,400-5,200 or 7,100-7,900; 7 of the 18 Tigers lost fell to Banishers (n85: 30 of 43); 0.81 against 0.06-0.48 in the other mirrors of today (n81-n87) that sent
Tigers out.  Kept.  Not proof: one game, and the nuke had already halved their economy two minutes before the first group left (16:50).  Turn-backs ("steers AWAY") of the Tiger groups: 29 in n85 (one group, straight), 0 in n88 (three groups, routed); the 67 rows of the whole side in n88 are the raiders'.
**n89 (routed, both sides had the option):** Tigers 0.80 again, 52k killed, but 33 of the 63 lost in play fell to Banishers, and groups #10 and #20 still held 75 s and 66 s for 27-84k of "defence in time".
That number counts every enemy unit that could walk there in time, also the ones our Banishers keep busy.
Try 2 (n91 / n92): `CLUMP.HOLD_S = 20, BOLD_S = 60`: after 20 s of holding a Tiger group goes and asks no odds for 60 s (it still steers away from an army it sees).  This is the user's 20 s rule.  Expected: no Tiger hold over ~23 s except for the
air gate; risk: a group walks into the whole army and dies, Tigers below 0.8.
**n90:** routed, and still 0.12.  Turn-backs: groups #14 and #15 10 and 16, #16 and #20 none (n88 0, n89 3 in all).  Group #16 took 2:20 for about 4.7k as the crow flies (a Tiger walks 69/s: 1:08), picked three targets, and
waited for its flak trucks at least from 18:00 to 18:20 (`AA_PACE`; 1-3 trucks 500-770 behind).  Going round works when the group gets there early (n88: 16:50, n89: 14:21); next to study: why the way takes so long
(the wait for the flak trucks is a waiting step too; target changes; joiners pulling the group's centre back; the detour itself).
Try 3 (n93 / n94, against the n92 version): `CLUMP.HOLD_ONCE`: a Tiger group that has set out takes no new hold.  Seen in n91, group #38, 15:15: at about x 8,000 it took a hold point at (5156,5973), walked back and set out again at 15:21.
Expected: no "MASSES" row of a Tiger group after its first "goes round / straight" row; groups reach their cluster sooner.  Risk: it stays near an army it cannot beat (AVOID_ARMY still steers it away).
Score note: army that never fights still counts in the end score, so a side that keeps its Tigers home can win on points.


## 140. "The ground is WON" is called when it is not (2026-12-23) -- status: try 1 queued (n95 / n96)

The call sends the metal from Banishers to Tigers and the Tigers out.  It asks for 2x the enemy army (1.2x with 2.2x the income).  26 calls in n74-n92 against the enemy's own tracker: the real lead was 1.25x at the median, under 1.2x in 10, under 1.0x in 5.
The estimate at those moments was 0.77 of the real army at the median, under 0.7 in 11.
Why: over all minutes the estimate is fair (known / 0.6: median 1.01, spread x1.4), but the call comes at the first moment it dips low enough: the first crossing of a noisy number picks out its worst errors.
What does not help: weighting by how much of their base we saw in the last 3 min, or mixing in our own army as a guess of theirs: first calls right in 7-10 of 15-21 sides either way.
What does: the lead must last.  Minute rows, lead 2.0, first call per side: one row: 16 sides called, 8 truly 1.5x ahead, 3 under 1.2x, at 13.8 min on average; two rows in a row: 10 called, 8 truly ahead, 1 under 1.2x, at 15.4 min.  (Chosen on the same
games it was measured on, so expect less.)
Principle: a decision taken the first time a noisy estimate passes a line is mostly taken on noise; ask that it stays past the line, not that the line is further off.
Try 1: `WON.HOLD_S` 20 -> 60, taking it back stays at 20 s (`LOSE_S`).  Expected: median real lead at the call 1.5x or more, fewer Tigers before 15:00, more Banishers.
**n95 (one side of try 1), against the expectation.**  Our call at 17:11 came on 42k estimated, 68k real: a real lead of 1.08, so a minute's wait did not stop a wrong call here.  The other side called at 13:55 with a real lead of 1.55 and its
Tigers were the best trade in the game.  Being right matters, and so does being early: Tigers that leave at 14:00-16:50 traded 0.25-1.72, those that left after 17:30 0.04-0.12 (n90, n95).
**Result of try 1: failed, taken out.**  One win, one loss; real lead at our two calls 1.08 and 0.84, not the 1.5x expected.  The fit on the 19 old games did not carry over.  Open: whether the call should wait for a lead at all, or send an early
group of Tigers round the army whenever the way round is open; the early groups were the ones that paid.

## 141. 157k metal in the bank at 19:00, energy full (2026-12-23, n95) -- status: queued

Income 2,400-3,400, spending 1,900-2,250 from 17:00 to 20:00, energy bank 38-97%: too few labs.  One T2 vehicle lab was ordered at 17:10 and stood at 19:18: two T1 vehicle cons in a row did not get there (the first stood still 493 from the spot for
40 s, the second had gone to another job).  The spine's own lab upgrades started at 18:35.  n96's other side shows the same: 52k at 19:00, 128k at 20:00.


## From the user, 2026-12-23 evening

- **#142 (studying) Constant pressure.** User: "After the first wave of rascles and gators the bot does almost nothing to pressure the enemy ... you don't want to let them spend 5.5k metal on tech for free ... something to try and annoy or get damage done every min 30 seconds ... Every 2:30 they should be forced to respond with something ... Work on having a new attack every 2:30."
  - *Found* (n93b, n96): the opening's harassment is over by 7:00-7:40; at 10:00 the west side's army is worth 9-13k with fwd_frac 0.00 and it stands about 1,000 elmos from base; click_army had 7 launches and 0 kills by 9:30.  `HOLD_COVER = "near"` holds every raid while one threat near the eco is uncovered: 16-40 of the 40 possible [COVER] rows between 5:00 and 15:00 over 7 games.  In a mirror both sides are held by the same rule, so mirrors hide it.
  - *Change*: early_pair `PLAYS` (on in VECH): from 5:00 every 2:30 a squad worth 10% of the metal made since the last one, out of raiders already at home, over alternating flanks, not held by the gate.
  - *Expected*: longest quiet spell between 5:00 and 15:00 under 150 s from both slots (before: up to 360 s), more eco killed before 12:00.  Risk: our own eco loses its cover.  Measure: kills on the enemy's half per 30 s (tracker `kills_fwd_mv`).  Games: b1, p1.
  - *Open*: plays of other kinds (bombers, transports, Shurikens) so that each one asks for a different answer; the 30 s nuisance.
- **#143 (testing) What an advantage is for.** User: one side gets 25% more eco, how fast can it win?  "Max out t1 eco since it pays back so fast and then match whatever the enemy is doing and then with the extra 25% you do something they can't match ... If they have 50k army and you have 62.5k army you can fight with 50k and have 12.5k that goes to a different spot and can't be answered."  Combat width: past a point more units in one place add nothing.  Tool: `bot_testing.py --eco1 1.25` (side_boost.py).  First game b1: the same bot on both sides.  *Expected*: the boosted side wins on points but not early, because nothing in the bot splits off a surplus.
  - **Result b1 (same bot both sides, west +25% income, 2:30 plays on).**  West killed the commander at 19:26 (a Banisher).  Expected: a win on points, not an early one.  One game.
    - Income west / east: 126 / 79 at 5:00, 478 / 280 at 9:00, **476 / 463 at 11:00, 765 / 747 at 14:00**, 1,419 / 588 at 17:00, 2,757 / 445 at 19:00.
    - The lead at 9:00 was larger than the boost itself and was gone at 11:00.  In that time it went into army: 31k v 16k at 11:00, 53k v 31k at 14:00.
    - "The ground is WON" was called at 8:45 (army 19.5k v about 5k).  The kill came more than ten minutes later.
    - So the extra 25% became more of the same army on the same front (forward share 0.36-0.52, once 0.09), not something the other side could not answer.  42k metal was in the bank at 19:00.
    - Open: did the eco lead go because army share rose, or because the other side was left alone to catch up?  Not checked.
- **#144 (queued) The tools system.** User on the silo bug (tracking_log 96): the bot judges fights by value, "not the actual unit type and how a fight might go ... it is fine but I want to work on the tools system eventually."
- **#145 (rule) Fewer mirrors.** User: "you are overfitting with mirror matches too much."  A change is tested against a different bot first (CLOAK, BLITZ, NEEDS); a mirror only for what needs equal sides, such as the boost test.
- **#146 (testing) Strategic build power.** User: "a bunch of nanos that are near each other so they can all reach and work on the same kind of thing ... some open space and a con of every type to make any lab": drop a T2 vehicle lab and print Tigers for 2.5 min, eat it, drop T2 air labs for a bombing run, eat them, drop a T3 lab for Demons.
  - **What it can do** (20 nanos, 4,600 metal): T2 lab 7 s, Tiger 3.5 s, Hailstorm 7.8 s, gantry 17 s, Demon 28 s.  Printing Tigers pulls ~200 metal/s and ~2,900 energy/s, so metal and energy limit a play, not build power.
  - **Built:** `line_transition/strat_bp.lua` (`STRAT_BP`, on in VECH): a pad with room for a gantry, 20 nanos on three sides, own constructors, the loop eat -> lab -> print.  Two plays so far: Tigers, and Demons from 1,500 metal/s.
  - **eco_sim (4 seeds, no fights):** pad at ~8:00, first lab stands 9:27-10:05, 15-20 Tigers in play 1, 27-30 in play 2 (106-117 s).  Swapping labs: old one eaten in 6-9 s, new one up 14-19 s after that.
  - **Cost:** income 518 v 574 at 10:00, 735 v 796 at 12:00, **1,110 v 1,451 at 14:00**.  That is the price of the Tigers as well as of the pad.
  - **Expected in the first real game (s1, v BLITZ):** the pad's lab stands by ~10:00-10:30, 40+ Tigers made there by ~14:30, income at 14:00 about a quarter lower than without it.
  - **s1 / s2, against the expectation.**  Lab at 10:45 and 10:40 (expected 10:00-10:30).  s1: 44 Tigers from the pad by 15:08 (expected 40+), income at 14:00 980.  s2: the pad died.
    - **Where it stands decides it.**  s1's was behind the base and never lost; s2's was beside it, outside the walls (z 4160, walls at z 4336) on the Gators' lane.  Now ground to the side costs double, nothing is rebuilt with an enemy within 1,100, and a lost pad moves.  eco_sim from both real starts (3 seeds each): always behind the base.
    - **It made the wrong unit.**  Tigers from 10:20 on, though the ground was called won only at 14:45 (s1) and 15:51 (s2); the user's rule is Banishers first, Tigers once they have won.  Now `FIRST`: Banishers (up to 40) until the ground is won, then Tigers.
    - **s1's call of 14:45 was wrong as well:** "by income 1164 v 478 known" when theirs was about 1,200.  Our Tigers count as army worth, so making them helps to call it won.  Belongs to #140.
    - Next: s3 (pad moved, v CLOAK slot 1), s4 (+ Banishers first, v BLITZ slot 0).  Expect in s4: fewer than 40 Tigers lost to Brutes by 18:00, army kills per metal above s1's.
  - Open: a bomber play, choosing the play from what the scouts saw, what the nanos do between plays, a T2 constructor arriving later.

## 147. Three cons 3k outside their base instead of two bombers (user 2026-12-23) -- status: built, first real game f1

The user: "The bombers can get some damage done but ... they are a decent size investment and then can just be ignored, 3 cons can start to establish map control and buy time ... place radar so that they are never more than 1600 elmos from the edge of radar ... 3 cons can make an llt in ~16 seconds and blitz move ~100 elmos/s so if they have radar that far out they can always make an llt in time ... drop lab frames around themselves to block a few shots and prevent units from moving closer ... If they get to 3k they just start making twin guards and walls on the shortest rush distance ... you don't want to invest too much into it."

- **The bombers.**  300 metal, out at 5:38-5:54.  s1: 429 metal killed in the whole game; p1 and s2: no kills listed.
- **The arithmetic.**  Radar sees 2,100, so 1,600 ahead means a radar at most 500 behind them.  A Blitz (101/s) takes 16 s for 1,600.  An LLT (2,500 build time) takes three vehicle cons (95 each) 9 s, three air cons (55 each) 15 s.  Three corcv cost 435 metal, a radar 60, an LLT 90.
- **The user's demo** (replay 2026-12-24_02-28-38, one player on both sides, energy for free): radars at x 4704, 5296, 5824 (every ~550); an LLT ordered at 281 s, lab frames from 291 s, four Blitzes on them at ~299 s; at x 6200-6400 Twin Guards, rows of teeth across the way, nanos behind.  Playback of how the fights went: not looked at yet.
- **Principle (to check).**  Seeing an attack early enough is worth as much as units: the defence is built only where and when it is needed.  A frame costs next to nothing and works at once.
- **Built:** `line_transition/forward_crew.lua` (`FORWARD_CREW`, on in VECH), the two bombers taken out of the opening.  Wall gaps for our own units as in contain.lua.
- **eco_sim (no enemies):** ordered 4:51-4:57, at the post 6:17-6:35, 4 Twin Guards and 25-29 of 33 teeth at ~10:15.
- **Expected in f1 (v BLITZ, slot 0):** at the post by ~7:30; every group seen 1,000+ away and the LLT finished before the first shot; groups of up to 4 beaten; a large group of Brutes kills them.  Failure looks like: LLTs started late, cons dead under 3 minutes, or an alarm that never ends so nothing is built.
- Open: ordering them earlier in the opening pack (groups are smallest then), whether to replace them, nanos at the post, a cap on what they may spend.


**#147, addition (2026-12-23): the user's demo and the first game (f1, v BLITZ, still running when this was written)**
- Demo replay (3 construction vehicles v 4 Blitzes, four fights): an LLT stands 8-9 s after it is ordered. Won with the LLT done 6 s before the first shot, and with 2 LLTs + lab frames dropped again
  as fast as they died (~14 frames, mostly air labs); lost the LLT once, with one LLT and small storage frames. No con was ever killed. Radars every ~550-650, post with 3 Twin Guards, teeth and nanos.
- f1: the crew never got out. Stopped from 6:15 on for every contact in 1,700 (lone Rascals, groups 50 s away), 14 LLTs and 76 frames, dead at 13:32 still 5,390 from their base, 2 radars.
- Changed after it: only what arrives within 18 s stops them, a known scout does not; one LLT per 220 metal that comes; air lab frames first; the lab makes nothing else until all three are out.
- Expectation for the next game: at the 3,000 post before 9:00 or dead trying; under 6 LLTs on the way; at least 4 radars.

## 148. More plays to choose from (user 2026-12-23) -- status: built, first real game pl1
"Lets add a few more options for 'plays' I think shiva and demons are good t3 units to make, bombers can also work. Just adding more things to chose from than just making tigers."
- Built: `strat_bp.lua` scores every play each 2:30. Ground units: what the arena says they leave over against the enemy's scouted mix, plus a bonus for units that can enter a base once the ground is won.
  Bombers: 1 - 2 x known AA and fighters / worth of the wave; needs 2,500 of energy buildings known. Minus the lab's price if it does not stand, minus 0.35 for the same play twice.
- `bomb_wave.lua`: Hailstorms (5 bombs x 333; ~900 on a fusion, so 6 for a fusion, 13 for an advanced one with 20% spare) form a line 2,400 out on the side with the least AA, then one pass, energy first;
  our fighters fly ahead. Fighters are made first, 1.3 x those scouted.
- Tzars left out (user: they do not work as assault units). Mammoths left out: arena -0.60 against Brutes at equal metal.
- Economy sim (3 seeds, no enemy to score): Tigers -> Shivas ~13:40-14:30 -> Demons ~15:20-17:00, taking turns; the pad's lab makes its own T2 con before (without it the first T3 play waited until 19:29).
- Expectation, first real game (v CLOAK): 4+ plays of 2+ kinds by 18:00; Shivas trade over 1.5 kills per metal against Brutes; if bombers are picked, the first wave kills at least one fusion or its worth in energy.


**f1, final (v BLITZ, slot 0):** ahead at 20:00 by phi. Strategic plays: 22 Banishers (2.28 kills per metal over all 91), 28 Tigers (176 in all, 0.40), then no Demons: the con holding the gantry order went
on with another job and the play was given up at 19:00. From 18:00 on spending fell behind income (1,388 of 3,612 metal a second) and the bank reached 184k. Fix: the order is sent again whenever the con does
anything else. The bank itself is #141.


## 149. Economy as a play (user 2026-12-23) -- status: studying
"Let making eco be a play, it can just transport the bp to upgrade t2 faster, making more eco can be a valid choice"

- What limits the upgrades, game f1: 14:03 7 areas at work with ~10 of 20 nanos each while 47 band nanos stood idle elsewhere; 15:03 10 areas, 143 nanos, 39 idle; 10 areas wanted and 6 cons at 14:03.
  From 17:03 no area left to start: there an economy play has nothing to do.
- Built: a play "eco" in `strat_bp.lua` (T2 air cons the areas miss, up to 8, from a T2 air lab at the pad) + `eco_ferry.lua` (4 T2 transports carry idle band nanos to the area that lacks the most; with metal
  banked and no idle one, the pad's own nanos). Score: cons missing / 6 + nanos to carry / 60, + 0.2 if they out-earn us, + 0.2 with metal banked, - 0.6 when the army is well behind.
- Sim, 3 seeds, eco chosen as often as possible v army plays only: giving the pad back after the cons were made: 18:00 2,692 v 2,865 (nothing gained). Holding the pad's army production for the whole 2:30:
  20:00 4,737 [4,693-4,822] v 4,313 [3,981-4,597]. So the gain is the metal not spent on the army at least as much as the nanos: only 18-21 were carried by 19:30, the sim has hardly any idle ones.
- Expectation, first real game (e1, v NEEDS): eco picked once or twice between 10:00 and 16:00, 20+ nanos carried, nanos per area at 15:00 above 16, income at 16:00 not under theirs.
- pl1 (bomber play, v CLOAK): 46 T2 fighters and 1 bomber in the first bomber play. "Fighters first" counted living ones and they died as fast as they came. Now counted once per play, 12 at most, and no
  bomber play if the fighters needed cost over 40% of it.
- User, same evening: "You might need more than 4 transports. Make enough to move the amount of nanos needed in 2 waves. So just nanos that need to be move devide 2". Built: transports = nanos to move / 2
  (nanos to move = what the areas lack, at most the idle ones + the pad's own when metal is banked). T1 transports (74 metal, against 370 for the T2 one; both lift a nano) from a T1 air lab dropped first.

**#147, addition 2 (user 2026-12-23):** "The cons can build llts forward. Either creep slightly forward building llts in range of existing ones or just stop trying to move forward and just make twin guards
and walls where they are at, sometimes you can't push further forward and just take the position you have."
- Evidence: pl1 reached 3,330 by 7:05, dead at 7:38; e1 (v NEEDS) stood at ~3,850 from 7:32 on, dead at 9:08; 8 and 11 LLTs, no Twin Guard and no wall in either.
- Built: CREEP (after the first alarm no step goes further than 280 past the foremost LLT, range 435, and the next one is built there) and HOLD (45 s without 250 of ground, 3 alarms, or a con lost: Twin
  Guards and teeth where they stand).
- Expectation (c1): a post by 8:00 wherever they are, 2+ Twin Guards by 9:30, at least one con alive at 10:00.

**#149, first real game (e1, v NEEDS, slot 0, before the T1 transports):** won on phi. 35 Banishers 5.31 kills per metal, 70 Tigers 0.40, one silo 6.45. Eco was never offered as a play. Income 515 -> 545 -> 711
at 12 / 14 / 16:00, theirs 660 -> 822 -> 1,112.
- Why: the number of T2 areas is held to income / 125, so 4 were wanted while 17-18 stood ready and no con counted as missing; and those 4 got so little metal that none was finished by 19:11.
- What it teaches: a shortage measured against a target that is itself cut down by the shortage never shows. The play has to be scored on what could be started, not on what is asked for.
- Changed: offered from 3 areas at work or ready on; for its 2:30 two more areas are opened and the areas' nanos get metal before the army labs. Sim (3 seeds, army plays only -> this): 16:00 1,734 -> 1,986,
  18:00 2,865 -> 3,405, 20:00 4,313 -> 4,899.
- Expectation (e3, same opponent and side): eco picked at least once by 14:00, a finished area by 14:00, income at 16:00 above 900 (e1: 711), and not lost for it: Banisher trades still above 2.

**#149, second real game (e2, v BLITZ, slot 0, transports = nanos / 2):** WON before 20:00 (game over ~18:23). Plays: bombers 9:52 (4 made, never flew: the wave wanted 6; now 4), eco 12:22, Shivas 14:52, Demons 17:22.
Eco: 11 nanos to move, 6 transports out 38 s in, 6 cons out 86 s in, 25 nanos carried by 18:22, 0 failed. Areas at work 4 -> 13 within 90 s. Income 1,192 at 12:00, 1,151 at 14:00, 1,407 at 16:00, 2,143 at 18:00
(BLITZ 587, 890, 1,511, 1,265). Silo 17.1 kills per metal, Banishers 2.25, 179 Tigers 0.75.

## 150. Slow T3 units arrive two minutes after they are made (2026-12-23, e2) -- status: queued
8 Shivas (15,200 metal) killed 470. First out 15:45 at the pad behind the base (x ~900), front at x ~6,200: 5,300 at 45 a second = 118 s; at 18:00 one was past x = 5,000. They were on their way, not stuck.
Flying them is not possible: `cantBeTransported` is set for the Shiva and the Demon (unit defs). A Tiger (mass 750) fits a T1 transport, a Banisher (1,000) a T2 one.
So a T3 play has to be chosen two minutes before it is needed, or its pad has to stand nearer the front. Cheap first step: the chooser takes the walk (distance to the front / speed) off a slow play's
worth when the ground is being lost now.

### #151 The army share is not what the war costs (2026-12-23, games c1, e1, pl1 against f1, e2) -- `testing`
- **Seen:** c1 (v CLOAK, won on phi only): income 342 -> 457 m/s from 12:00 to 16:00, theirs 521 -> 1,194. No upgrade area done before 19:00.
- **Why:** the share machine asked for 25-45% (ECO_CUT works), but only the labs' stance picks and support orders are paid out of it. The play (20% of
  income), the silo (7,700) and static guns (54 Twin Guards = 10,500 from 10:00 to 16:00) come on top: about 80% of the metal went to war.
- **Across games**, metal into finished eco 8:00-14:00: f1 192k, e2 157k (both v BLITZ), pl1 68k, c1 23k (v CLOAK), e1 39k (v NEEDS). Income at 16:00 follows it.
- **Change:** `WAR_BUDGET` (lab_rules, on in VECH): from 8:00 armed buildings, silos and the pad's units are charged to the same bucket, 40 s of debt at most.
  Needs' defence orders still pass it. Sim (no fights): no change, 4,763 v 4,899 at 20:00.
- **Expected in c2 (v CLOAK, same slot as c1):** finished eco 8:00-14:00 over 40k (c1 23k), income at 16:00 over 700 (c1 457), still no base loss. If the
  army breaks before 14:00 the charge is too strong.
- `$TEMP/spend.py <log> <slot>` prints the metal by class per 2 min.

### #149 addition (game e3, v NEEDS): eco play works, the game itself does not count
- Eco play at 11:10: 3 T2 cons in 67 s, areas at work 2 -> 8 by 13:56, income 691 -> 1,235 from 14:00 to 16:00 (expected over 900: met).
- **Void as a test of strength:** NEEDS' line_transition crashed at 7:15 (con_lab.lua called `ReleaseHelpers` above its `local function`: a nil global, there
  since the module was committed, only reached when a helper's job runs out). Fixed; e4 is the rematch.
### #147 addition 3 (game c1, v CLOAK): the crew lost two of three cons by 6:20, the last one held a post 3,796 out from 7:24 to 11:50 with 28 LLTs and no Twin Guard
- At the post the next gun is now a Twin Guard once one gun stands, under attack too. Expected: 2 or more Twin Guards at the post by 10:00 with a con alive.

### #152 What the enemy could have, not what was seen (2026-12-23, game e4: LOST to NEEDS, commander dead at 12:24) -- `testing`
- **State at 12:00:** income 820 v 576, army 9.9k v 26.8k, 13,156 metal banked, one T2 vehicle lab, no T1 ground lab left (eaten), 0% of their base seen.
- **What the bot believed:** 7.9k of enemy ground army. It chose eco at 10:24 (0.53 v 0.51 for Banishers) with about 7k of army against 13k, and asked for a second
  lab at 11:38; its army budget had been full and unspent since 10:54.
- **Why:** (1) known units go stale; known x 2 is right on average and 3-4 x too low when the base is out of view. (2) `groundLead` is 1 unless the ground is won, so
  the eco play's "not while behind" never applied. (3) the BEHIND rule for one more lab reads the same estimate, so it was quiet too.
- **Measured (110 games, 1,622 samples, 5-fold):** ln(real) = 3.54 + 0.73 ln(known) - 0.68 view. Error 0.29 against 0.38 for a constant factor. For e4 at 12:00: 24k (real 26.8k).
  Our own income or army as a guess for theirs added nothing; adding up their income and taking off our kills was worse (1.4 to 1.9 x too high, drifting).
- **Principle:** the less you see, the more you should assume. A strong player who has not scouted for two minutes plays as if an attack is on the way.
- **Changed:** `UNSEEN.FIT` in enemy_model (VECH), the eco play loses up to 0.75 as our army falls from 0.9 to 0.4 of theirs. `[EM]` rows show "army about".
- **Expected in e5 (same opponent and side):** `army about` within x1.5 of the real one at 10:00 and 12:00, a second coravp by 11:15 if we are behind, no eco play while
  under 0.7 of their army, alive at 14:00.

### #151 result (game c2, v CLOAK, slot 1): won on phi, both expectations met, cause not shown
- Finished eco 8:00-14:00 110k (c1 23k, expected over 40k); income at 16:00 898 (c1 457, expected over 700); 2,521 at 20:00 v 2,623. Army at 20:00 79k v 31k.
- The army bucket was nearly always full, so WAR_BUDGET held little back. The eco play at 10:20 is the likelier reason. One game each: not a measurement.
- Still open: 36,700 metal banked at 20:00; the crew died at 7:50, 3,430 from their base, all three within 4 s, with 6 LLTs and no Twin Guard.
- Bombers: 13 lost for nothing (tracking #104). Chosen at 12:50, over the target after 15:15: enemy air went from about 5k to 9k in between. **What it teaches:** a
  strike chosen on scouting is only as good as the scouting is young when it lands; the go check has to look again.

### #152 result (game e5, v NEEDS, slot 0): WON 19:14, a Tiger killed the commander; no module crashed on either side
- `army about` v real: 10:00 12.1 / 13.2, 12:00 15.4 / 19.0, 13:00 19.5 / 30.3, 14:00 39.1 / 46.7, 16:00 54.5 / 38.2, 18:00 28.9 / 23.5, 19:00 13.0 / 13.7 (k). Within x1.55 throughout.
- The extra lab was asked for at 11:14 because of it ("our army 9,680, theirs about 15,775"; e4: 11:38), but stood only at 13:38. Alive at 14:00: yes.
- Eco was taken at 12:24 at army x0.84. It made 0 of 8 cons in 140 s with 19k banked: not studied yet.
- Banishers 3.07, silo 10.15, Tigers 0.16 (158 made; they ended the game), 3 Demons came too late to fight.
### #153 Labs late because the con drives round our own base (game e5) -- `testing`
- **Seen:** 12-50k metal banked from 12:00 to 19:00; T2 vehicle labs stood 50-156 s after they were due.
- **Why:** the builder was the nearest in a straight line. Our bands and walls are in between: 1,436 away when asked, 1,806 after 40 s at full speed. Others stand still with the
  right order (boxed in, not checked). Jobs lost to "its con is elsewhere": f1 13, pl1 7, c2 2, e2 1.
- **Changed:** `PATHS = 6` on VECH's T2 lab entries: the six nearest are compared by the engine's path length, no way there = 120 s more.
- **Expected (e6, v NEEDS slot 1):** rows say "N to drive"; at most 2 lost jobs; the median lab stands within 40 s of being due.
- **Teaches:** a dense base is slower to build in. The same bands that shorten the nanos' reach lengthen every ground con's way; the user's corridors matter for cons as much as for tanks.
### #154 The eco play made 0 of 8 T2 cons in 140 s with 19k banked (game e5, 12:24) -- `queued`
- The pad's T2 air lab stood 120 s. Two of the cons it made (13:25, 13:59) were kept by the pad for its later T3 plays, and one of those had to be replaced, so none counted for the play.
- One con took ~33 s; 8 nanos + the lab should need ~12 s (22,000 build time, 1,900 build power). Not explained: energy, or the nanos working on something else.
- First look: what the pad's nanos were doing from 12:44 to 14:44, and energy per second there.

### #155 The game is set by the number of line builders at 8:00 (2026-12-23, game e6: LOST to NEEDS from slot 1, commander dead 15:28) -- `testing`
- **Ten games side by side** (same bot, small changes between them): line builders at 8:00 / mexes built by 8:00 / income at 10:00:
  e2 22 / 125 / 629, f1 21 / 132 / 476, c2 16 / 127 / 394, t1 20 / 126 / 393, e5 19 / 104 / 360, e1 16 / 111 / 342, e4 18 / 119 / 330, c1 10 / 98 / 315, pl1 15 / 108 / 285, e6 8 / 90 / 268.
  T2 labs came at about the same time in all of them. An air con costs 115 metal.
- **Why few in e6 and c1:** the air lab waits for the opening pack (stood 5:30 in e2, 6:16 in e6, 6:27 in c1); in a raid Shurikens go ahead of the cons in it (no con from 6:51 to 7:38);
  then it was eaten for T2 at 7:38 with 5 air cons out, the next con 8:09.
- **Changed:** `EAT_CONS = { N = 14, MAX_S = 120 }`: the air lab stays until 14 air cons live or 2 minutes after the T2 lab. Sim neutral (no raids there): 4,932 v 4,763 at 20:00.
- **Expected (e7, same opponent and side):** 14+ line builders at 8:00, income at 10:00 over 330.
- **Not changed:** Shurikens ahead of cons in a raid; the pack before the lab (both the user's order). **To ask the user:** start the air lab while the last raiders of the pack are building?
- **Principle:** early on, builders are the economy. Losing 90 seconds of 115-metal cons at 7:00 costs more than any later play brings back.
- `$TEMP/early2.py` prints this table.
### #152, second look (e6): the estimate said 75k at 14:00, real 72k; our army 29k. Knowing it did not help: the metal was not there.
### #149, an idea that failed: fewer upgrade areas at once
- t1 had 16 areas at work, 207 nanos short, 4 done from 15:00 to 17:00; fewer at once looked better. Sim, 3 seeds, income at 20:00: as now 4,763, half as many 4,480, six at most 2,566. Left as it is.
### #151 / #146 result (game t1, v BLITZ slot 1): won on phi, 128k v 5k of army at 20:00, not finished
- Ground called won 15:55, first Tiger group out 17:06, ring round their commander 19:49. Eco from 795 (14:00) to 2,386 (20:00), theirs 3,829 with 184k banked.
- The crew held a post from 11:38 to 20:15 with 3 cons and 4 Twin Guards: the first time it lasted. #147: 0 to 2 teeth, so the wall does not get built.

## Review of game e2 by the user (2026-12-23; replay 2026-12-24_03-47-01, CORE_v5_BANDS_VECH slot 0 v slot 1; 3 pictures) -- taken in this order
### #156 Walls and Trappers come before units -- `queued`
- User: "trappers are made before units ... nothing to protect them if the enemy made units and if they did not there is no point in building a wall. Move the timing back and do it with a con so later
  other things can be added to the wall ... at 5:45 there is 500 metal in the wall and trappers that could have been 4 gators ... Don't make it when you could have 30% more army value without it."
- Log: both Trappers ordered 2:08, out 2:11 / 2:40, first Rascal 3:04; 24 teeth by 5:50.
### #157 One job per place for the early cons -- `queued`
- User: "There are two different jobs that go out to make radar: one con gets made to make radar and one con goes forward to do the llt and twin guards. Only have 1 job." The side radar cons come after the
  3 creep cons, and only with enough Gators for what is seen. One con per direction, along the side of the base, nearest first (picture 2: a zigzag path up and one down, on towards their side).
### #158 Early Gators and scouts meet what comes at us -- `queued`
- User: "The first 4 gators, if we see enemy units coming to attack our base we should try and fight them instead of raiding, just use a few scouts to keep some stuff ... at 5:30 we see 2 brutes and 1 gator
  moving to our base but we just let them run past ... prevent enemy units from reaching our half." If they have 20 Blitz: Gators, not cons.
### #159 The creep crew's LLT work -- `queued`
- Skip the LLT when the enemy is gone (6:25: full radar cover, nobody there, still building). Drop it inside the reach of all three cons, nobody moves ("2.5 s of 15 is ~15%").
- Lab frames are only PLACED, never built (8:00); nothing there when it is placed (a unit stood on one); the LLT comes first (left at 70%, and unfinished ones take extra damage).
- A frame that is not in their way is left to decay (the metal comes back by itself). Ignore contacts our own units near can stop (9:35: start Twin Guards and walls).
### #160 Banishers turn their hull before they kite -- `queued`
- User: "once they are in range give them a move order to the side / back ... the chassis will rotate and they can kite back faster ... slow turn radius ... you move a tiny bit parallel to the enemy."
### #161 9:50, nothing threatens us: a full T1 eco play -- `queued`
- User: "cons for every t1 block and 4 nanos if we can ... 4 banishers, you can full cut unit production for a beat ... Take the play nanos and transport them to act as chains to do the parallel t1 building."
### #162 Siege as a play -- `queued`
- User (10:20, their labs and nanos close to a position we hold): ground cons there add a few nanos, a T2 ground con is flown to them; Scorpions (pop-up sabot battery) first so it is hard to overrun, then
  Arbiters / Negotiators at their buildings; at most ~2 Catalysts (2,250 range, a shot every 75 s). "Static is not free so you need to be holding a position that matters to the enemy." At 10:40 siege and eco are the only plays.
### #163 Flood the field -- `queued`
- User: "~2x the number of scouts out at 3:30." "I don't think it is flooding the field with units enough. Have the cons that make the walls slowly add vech labs and 1 nano per lab that just make scouts to give
  vision of the whole map and find any angles ... Just have a cheap unit attacking everywhere always" (picture 3: 3 labs along each side wall, each with its own ring path round the outside into their base). "Slowly add it on ... mindful of the cost."
### #164 Nanos are added while the bank is empty (game e7, LOST to NEEDS from slot 1) -- `queued`
- 8:00 to 13:00: bank ~50, ~110 nanos added (25k metal) by three owners that each count only their own (bands ~50, spine ~28, strategic pad up to 20); 71 nanos for 355 m/s at 10:00. Mohos built by 12:00: 2 (wins: 13 to 48).
- #155 result: 16 line builders at 8:00 (goal met), income 290 at 10:00 (goal 330 missed). Idea: one shared "metal short" signal that stops new nanos past a working minimum.
### Work on the review, 2026-12-23 evening (the reviewed game was v CORE_T1G_BLITZ, slot 0)
- **#156 `testing`** Trappers gone. CONTAIN `UNIT = "corcv"`, `ROUTE`, `WALL_AT = { S = 480, INC = 250 }`: one con per side, ordered after the creep crew and only while our ground army is worth the enemy's seen.
  Radars first, then the wall, then scout labs. Measured (r1 v e2): first Rascal 2:16 v 3:04, first Gator 3:36 v 4:29.
- **#157 `testing`** RADAR_RING off. Jobs left: the crew forward, one con per side (5 radars, 1,500 apart, zigzag of 700, toward their base; one place that made it flee twice ends the path).
- **#158 `testing`** Cause: early_pair `MICRO.PASS_HOME` made the pack ignore every enemy on our half ("the edge guards' job"; there was one guard). New `GUARD`: the nearest raiders, up to 2x what comes, meet it
  together; 4 fast ones stay in their base; too weak = they stay in front of it and fall back toward the base.
- **#159 `testing`** Cause of the built labs: a con that had placed a frame and had nothing to repair got no new order, so it built the lab on. Now it is stopped in UnitCreated. LLT inside the reach of all three;
  frames only on empty ground, at most two before the LLT stands; frames beside the way decay; an LLT under 50% is left when nobody comes; contacts our army near can stop are ignored; creep LLTs only within 10 s of a contact.
- **#160 `testing`** skirmish `TURN`: a Banisher in range with its hull toward the enemy moves 60 sideways. Expected: fewer lost per kill; not measured on its own yet (arena).
- **#163 `testing`** CONTAIN `FLOOD`: from 450 m/s, +120 for each that stands, one a minute, up to 3 labs a side with a nano; at most 5 Rascals alive a lab, 1.5% of the income each; lane = out past the wall, along the edge, into the tour.
- Game r1 (v NEEDS, slot 0) began before FLOOD and before this fix: the crew was held to 7:08 and died at 9:24, because `mb.armyValue` leaves the raiders out ("our army 0" at 4:54). ArmyMatches now counts the units.
- Next: #161 (T1 eco play), #162 (siege), #164 (nanos while the bank is empty).

### Results after the review changes (2026-12-23, games c3 / r1 / r2)
- c3 v CLOAK (before the changes): won on phi. r1 v NEEDS slot 0: won on phi at 20:00. r2 v BLITZ slot 0 (the reviewed pairing): their commander killed by a Tiger at 17:59. One game each: no change is shown to be the cause.
- #163: r2's first two scout labs (10:21, 12:53) were left as frames and rotted (13:42, 13:50, 0 scouts): the con's REPAIR order did not count as busy, so its radar round took it away.
  A lab begun is now finished first (contain.lua Work). First scouts in r2 came at 16:47. Not yet seen in a real game after the fix.
- #164 nano brake: built (`NANO_BRAKE`, band_t2.lua; mb.nanoHold), **left off**. r2 had a nano per ~4 m/s at 12:00 and 25-30% of the metal from 8:00 to 12:00 in nanos, but five settings in eco_sim
  (3 seeds) changed the income at 12:00 and 20:00 by less than the noise. Expected +10% at 12:00: wrong.
- #161 full T1 eco: `ECO_CUT.BEAT` (60 s of 5% army share inside the eco window, army >= 1.5 x theirs, 40% of their base seen; mb.ecoBeat holds the need orders the budget never refuses). On in VECH.
  In real games the army is already only 12-20% of the metal at 8-12 min, and units queued before the beat still finish, so a beat moves little. eco_sim 12:00: no difference; 14:00 higher, but two runs
  of the same bot differ by ~10% there. Also no difference in eco_sim at 12:00: denser fronts (28 -> 32 band fronts), T2 areas from 600 m/s instead of 250.
- **Open (#165):** what holds the T1 phase at one doubling per ~2.45 min (8 variants, all 2.38-2.50)? A T1 mex pays back in ~21 s, and 100+ band cells were free at 9:00 with ~28 builders placing ~3.6 cells a
  minute each. More builders did not help in the sim. Next: follow one builder for a minute (walk / wait / build / stalled) instead of another setting.

### Using the metal (user 2026-12-23: "We have enough metal just need to know how to use it to win the game ... only worry about [eco] if it stops scaling")
- Eco work (#161, #164, #165) is parked. `ECO_WINDOW.ECO` (mex / wind / fusion builders at high priority while no threat is open) is built and **off**: eco_sim, 3 seeds, 10:00 467 -> 430, 14:00 1,262 -> 1,086,
  ranges overlap at both: no gain shown.
- **#166 The army wins the fights and does not go in.** s1 (v NEEDS, slot 1) at 15:00: 61k army v about 30k; 10:00-16:00 they lost < 600 metal of eco. In r1, r2 and s1 their static defence was 0.2-1.7k,
  and our Banishers' (range 800) median stood 950-2,400 from their nearest building from 12:00 to 17:00.
  Cause: skirmish.lua sent the main group to the contest's main front; that front is the Brutes / Rascals (8k), which give way to 11-17k. The strongest group followed the weakest.
  Change: `SKIRMISH.PRESS`: the main group goes for the nearest enemy building and stands 0.85 of its range short, as far as the odds allow. **Expected:** median distance ~800, and enemy eco + nanos lost
  12:00-16:00 several times s1's. Game: press1.
- **#167** The Tigers (17-45k) stood 1,300-3,500 from their nearest building over the same minutes, split from the Banishers. Look after #166.
- **#162 siege, first finding.** Our posts are 4,700-5,100 from their base; nothing of theirs within 1,310 (Negotiator) before 16:00 in r2 / c3. `FORWARD_CREW.ADVANCE`: a held, quiet post (2 Twin Guards, 40 s, army
  1.5 x theirs, from 9:00) sends its crew on to a nearer one. Scorpions (corvipe, 730 m, range 730), Arbiter (corhrk, 600 m, 1,210), Negotiator (corvroc, 880 m, 1,310), Catalyst (cortron, 1,200 m, 2,250) come after that.

**#166, game press1 (2026-12-24, v CORE_v5_NEEDS, slot 1, PRESS + ADVANCE on): won outright at ~19:20, 0 Lua errors.**  The enemy lost 11.2k eco + 11.3k nanos in
14:00-16:00 and 8.5k + 21.6k in 16:00-18:00; income 2,151 v 688.  **Does not show that PRESS works: our silo killed most of it (38.7k + 34.5k).**  The Banishers' median
distance to the nearest enemy building was 1,570 at 16:00, 1,059 at 17:00, 1,110 at 18:00 (expected ~800, their range): they still step back from every enemy in range.
The Shivas came late and were ~7,700 away at 19:00.  ADVANCE walked the crew on at 11:00 and it was dead at 12:12.  No scout lab in the game (see #163).

**#163, scout labs, causes found in eco_sim (2026-12-24).**  (1) begun frames were abandoned for the radar round; (2) labs came after the whole round; (3) one con at low
builder priority in a metal stall took up to 4:30 for one lab; (4) side 2's wall is at the map's edge, so "outside the wall" was off the map and it never had a site.  Now:
labs before the far radars, the con on HIGH priority from the order until the lab stands, and at a map edge the lab goes inside the wall with its exit toward the enemy.
Sim (3 seeds, 16 min): 1.0 min per lab, first lab done 9:30-11:06, 4-5 labs standing by 16:00, 17-23 Rascals after 9:00 (before: 5 / 1 / 0 over the run to 16:00 in the older trace).

**Correction (2026-12-23): every "v BLITZ" game above was played without the Blitz tweakdef (tracking_log #105): the enemy was Brutes + Shurikens.**  First real one: blitz1.

### blitz1 (2026-12-23, first game against real Blitz, slot 0): DRAW, a thrown lead
- phi 2.57x at 10:00, tied at 20:00.  Enemy built 1,098 Blitz.  Our army 24k at 12:05 was 14k at 12:41; from 12:00 to 18:00 we lost ~90k of eco + nanos (mostly to Brutes).
- **#168 `queued`, the main one: metal was not spent.**  Bank 6.7k at 13:00, 28k at 14:00, 59k at 15:00, 85k at 16:00, still 77k at 20:00, at 1.5-1.8k m/s income, while 76-96 Banishers
  were wanted and 7-14 stood.  8-10 labs (3-5 T2), none idle, 17-19k lab BP: the labs' build power is the limit.  44-47k BP in all, so most nanos are out of a lab's reach.  Fits the user's
  "We have enough metal just need to know how to use it".
- **#163 flood:** did not happen.  Vehicle plants were killed at ~6:15 by the first Blitz / Incisor raid, so the side cons came at 7:14, not ~4:45.  Side 2's lab stood, made 5 Rascals, lost 13:50.
  Side 1's frame (ordered 9:02 and 10:03) never stood.  Both cons dead by 15:17, next ones 17:55.
- Shiva phase: on at 18:49, too late to matter.
- flood1 (no tweak: enemy without Blitz, slot 0): won on phi (army 136k v 62k).  Scout labs: 5 stood, Rascals mostly 12:00-19:00 (51); Shiva phase on 15:27.  The flood depends on the first raid not killing the labs (blitz1).

### User's review of blitz1 (21:54 game, 2026-12-23)
- **#169 `studying` Match production before the T2 lab.**  "At 5:50 we see almost all of their units, and we saw how fast they were adding more on for a decent bit, and we are making a T2 lab ... They have
  3.9k army value and we have 600 of mostly scouts and a t2 lab ... You can only put 2.6k metal into a lab and not army value if that metal is not needed in av soon ... if there are units we have known
  about for a minute or more and they show up at our base and we don't have anything to match them that is a mistake."  Rule asked for: "The fast t2 lab is good just do it after 5k in army so we can keep
  pressure up on the enemy side.  Just build a t1 lab where the t2 one goes until 5k has been spent on army then you can do the fast t2 and make banishers.  That will also mean there is something in front of them."
- **#170 `queued` Enemy in our base = assault units, not Banishers.**  "The banisher ends up friendly firing on our eco and I think that is the most damage we took."
- **#171 `queued` Keep the fighting on their side of the map**: a tech lead cannot be used once map control is gone.
- **#168 cause (found the same evening):** FIRST_LABS held every spine lab but one corvp from 6:20 to 15:00 while one con rebuilt that plant on one front slot (3552, 6032) and lost it each time.
- User again, same game: "We saw all of their units the whole way just did nothing about it."  Log: last pack scout 5:12, then 4 cons, next Incisor 5:50; their Blitz 14 at 5:00, 26 at 5:30, 36 at 6:00.  Then one Incisor per ~10 s = ~12 m/s of a 130 m/s income: one lab, few nanos on it.
- **#172 `building`** User 2026-12-23: "~12 banishers on the field is the number to swap over to t3. You can have 2 groups of 6 and that works pretty well I think. After that just mass shiva."
  Then: "Do 18 not 12" -> SHIVA.FROM_N = 18, three groups of 6 (GROUPS N 6, MAX 3).
- User, same game: "since the bot completely lost map control the spine never got up and it could not spend." (= #168)

### The "everything goes right" plan (user 2026-12-23, late)
- **#173 `testing`** "I want to start with a path assuming everything goes right. The bot does not really have a plan past 12 minutes I would say and has a weak mid game ... keep the fighting on the enemy side of
  the map as much as we can and tech as fast as we can ... just making gators after the first 4 scouts. 5 gators 2 scouts until we drop t2 lab at 7k spent into army ... Once the t2 lab is up the t1 labs make
  brutes. So it is brute and banisher."  Expectation: 7k by 6:30-7:00, T2 lab by ~7:45, most fighting before 10:00 on their half.
- **#174 `parked`** A critic (a score per play, from a rough projection corrected by game results) to choose between plays; the user: "Overfitting is unavoidable I think", the plan first.
- match2 (Blitz, spine fix + 18 Banishers + Tiger fill): won on phi, army 132k v 19k at 20:00, bank ~1k (match1: 165k), income 1.7k v 2.8k; T2 lab 8:38.
- **plan1 (Blitz, 2026-12-23, first game of #173), won on phi, not a kill.**  7k of army at 8:08 (expected 6:30-7:00), T2 lab 9:29 (expected 7:45).  Fighting on their half 5:30-6:20 only; from 10:00 all
  of our army on our half again (20:00: 111.7k ours at home, 0.2k forward).  Causes read from the log: (a) one T2 lab, 1 Banisher per 25 s, 10 by 14:00, no nano / builder priority; second T2 lab due 14:22;
  (b) ~90 Gators after the T2 lab from `rush-ground`; (c) a 7.7k silo at 10:00; (d) the raiders' guard turned back when the nearest Blitz went out of sight (5:47, 6:06) and six drove past 16 of ours.
  Changed: MIX.T2_ARMY, WHEN.INC 400, MIX_SWAP, NUKE.INC 900, GuardStep takes the nearest one in sight.  Games plan2 (Blitz) / plan2n (NEEDS).
- **plan2 (Blitz) and plan2n (NEEDS), 2026-12-23: both LOST on phi, one game each.**  Changed since plan1: the T2 lab's army has all nanos in reach at HIGH priority always, a second T2 vehicle lab at 400 income, T1 labs swap to Brutes.
  - Army share of the metal made, 8:00-12:00: plan1 (won) 27-30%, plan2 43-45%, plan2n 40-45%.  Income at 14:00: 785 / 399 / 380.  Theirs in plan2: 994.
  - plan2 floated 4-6k metal from 11:00 to 13:00 with 2k of 16k energy: a Banisher takes 23k energy, and the nanos that build winds / fusions were guarding the lab.  More priority did not give more Banishers (6 / 11 / 6 per 2 min).
  - Fits the user's 30% (message of 12-22) and "you almost never want to stop scaling".  Change: `T2_ARMY = { SHARE = 0.35, E_MIN, BANK_S }`, second T2 lab at 600, at most 15% of the Banishers at home (#175).  Expected in real games: 30-35% share, income at 14:00 over 600.
  - Not explained by this: the army leaves their half at about 9:00 in all three games, won or lost.  Gators die there (30-36 in 8:00-10:00) as Brutes take over, and the Brutes fight on our half.
- **#175 `queued`** Brutes and Banishers as ONE front on their side: the contest's front gave way at 5.7k against 20k wanted, Banishers in groups of 1-3 chase raiders on our half (skirmish HOME_*).

## The opening fight, 0:00-9:00: Gators, scouts and Shurikens as one group (user 2026-12-23, watching a replay with 3 images; test games run to 15:00)

Goal in the user's words: "I want to try and get a lead with just good shuriken gator and scout control in the opening."

- **#176 `queued`** Target choice: "The gators should join the things the scouts are activly killing to kill it faster ... avoide the commander at the start since there are not enough units to kill it ... There would only be one target since the army is so small. I think ... something in the code that tries to attack many sides but that does not apply when the army is very small."
  Added by the user the same day: "The early gators can only trim around the edges of the enemy base but try not to let them expand all that much. You want to find the least defended area and try and make them defend it."
- **#177 `queued`** One group: "We want our army to fight as one group since it is so smal and we want to fight slow ... only use scouts and 1 gator to do the small attack from multiple angles."  Scouts with the Gators flank when the Gators are contested.
- **#178 `queued`** Back off a little, stay on their side: "When we see they start making units we want to back off a tiny bit but still stay on their side of the map ... No diving into the enemy base with gators unless it is wide open.  Only the few scouts that get made should attack the enemy base."
- **#179 `queued`** Reinforcement line: "You pull units at the front of the reinforce line back if enemy units are engageing them.  You pull the frount units back to the reinforce to group them up."
- **#180 `queued`** Shurikens: with the main stream of Gators, not round the enemy base; stun "the furthest along one and move on just need to by time"; never too few ("I also saw shuriken go in without enough of them.  We know what the numbers are"); a few more than two when the scouted base has no air lab (seen whole at 5:25).
- **#181 `queued`** They run past us: "we go to attack their base on the side the commander is not on, and just defend with reinforce we don't want to chase to our side of the map ... If there is large oppostion turn around."
- **#182 `queued`** Units sent home that never arrive: "Don't pull units from the front that will never reach in time ... need to trust the base to be able to reinforce and defend it self sometimes.  Have a track for units that were sent to defend a raid but never got withen range."
- **#183 `testing`** Pounders: "never try and kill them with gators either use brutes range and speed advatage or only try and kill them when they are stuned by shuriken ... unless You have a lot more army and are well spread out to mimize the aoe ... don't just walk in range of them with out a good way to kill them."
  - Numbers: Pounder 1,400 hp, range 315, speed 40, splash 72.  Gator 230 / 85.  Brute 350 / 72.  Games plan2 + plan2n: their Pounders killed 30 Gators, 0 Pounders died to a Gator.
  - Behind it: a Pounder was a target like any other; the Brutes' "press" closed to 0.4 x range = 140, giving the range away; a strike at one Pounder sent 3 Shurikens and it takes 3 shots.
  - Change: `KEEP_OFF` (Gators, scouts), strike `PREF`, contest `AOE_STAND`, `MIX.VS` (Brutes before the T2 lab once Pounders are seen).  Expected: Gators killed by Pounders before 9:00 near 0.
- #176, #177, #178, #179, #181, #182 `testing` since 2026-12-23: `gator_group.lua` (early_pair GROUP), guard only who arrives in time, "[EP] guard sent" row.  #180 partly: 4 more Shurikens with no air lab known, FOLLOW 8.
- **#184 `testing`** Shivas: "make sure they are in range to use both wepons they have a missle and plasma cannons. Have them kite at range of the plasma cannon."  Skirmish took each unit's longest gun (900, the missile), so the plasma cannon (650) never fired at that distance.  Change: skirmish `ALL_GUNS`: back at 552, stand at 617-630.  Check: `[SKR] corshiva joins ... range 650`, `[DMG]` of the Shivas per metal.
- **Results of #176-#183, 2026-12-23/24 (one game each, to 15:00, phi).**
  - grp1 (one group) v Blitz: won.  65% of our army on their half at 8:00, 63% at 10:00 (plan2: none at 10:00); 25 Gators lost by 9:00 (34), 71 Blitz / 15 cons / 19 mexes / 38 winds killed (17 / 4 / 11 / 12).
  - grp1n v NEEDS: won.  53 Gators lost by 9:00, 42 of them to Pounders.
  - pnd1 (+ KEEP_OFF) v Blitz: LOST.  13 Gators to Pounders.  Not the Gators' doing: from 7:54 (7k reached) MixTick stopped the nanos' help to save for the T2 lab, metal went 2.4k -> 9.5k, Blitz killed labs and nanos at 8:39, T2 lab at 9:59.  Fixed: the push goes on while over 4 s of income is banked.
  - pnd1n v NEEDS: won.  17 Gators to Pounders (42).
  - Why KEEP_OFF did not reach 0: a Gator sees 330 and a Pounder shoots 315, so the first sight is already too late.  Principle: a rule about range needs eyes further out than the range.  Now: 2 Rascals (sight 600) 420 in front of the body, PAD 130, the circle grows 40/s while the Pounder is out of sight, a lone reinforcement keeps out even when the body is strong enough.
  - Guard (#182): 77 of 97 and 120 of 157 sent never fired.  Scouts were taken off their raids and the pick changed with the nearest raider.  Now: scouts only within 900, who is sent stays sent, only who arrives in time.
- **#185 `studying`** Bombers: "I like the one random bombers. It does not cost much when it hits and creates a new thing for the enemy to worry about [keep them]. It does look like the stop micro gets messed up at one angle though. Test it in combat sime with the bomber coming in from a bunch of diffrent directions to see how consistently it works."
- **#186 `queued`** Shurikens over-committed: "If shuriken stay to stun targets make sure to only have one shuriken left to stun a unit and the rest can move on. I saw 16 shurkien stuning 1 unit ... Just don't want to over commit things."
- **#187 `queued`** Eco stalled in T1: "Have the nanos in the bands be on high prio normally and only take them off high prio when the bot really needs to spend on army. It staled out on eco for no reason in on of the games."

- **#185 result `studied`, 2026-12-24** (`combat_arena/skirm.lua` control `bsweep`: one bomber in flight, random start 650-1900 out, random approach direction, the bot's own `bomb_micro`;
  "works" = 3+ of the 5 bombs within 45 of each other, that pile within 90 of the target).
  - Order delay ~8 frames, as in most real games: 183 of 184 passes work; every direction alike (one miss).  No bad angle found.
  - Order delay jumpy, 10-20 frames: 84% (111 of 132), and 79% in the first run (138 of 174).  Misses are the STOP taking effect 34+ frames after the first bomb.  Which directions looked worst changed from run to run.
  - 54 real passes in the saved logs: 10 had an order delay of 12 frames or more.  So a miss in a real game is most likely a delay spike; one bad angle in the replay may be chance (not proven: the replay pass was not traced).
  - Change: the STOP goes 4 frames earlier (`ARRIVE` 16 -> 12): 93% at the jumpy delay (117 of 126), 139 of 139 at the normal one, still 5 bombs a pass.  Not covered: being shot at, routes round AA.
- **#186 `testing`** The cause: once all were stunned (or one was awake) `stun_wing.lua` Wave dealt every spare Shuriken onto what was there.  Now `ONE_KEEPER`: 1 per stunned unit, need + 1 per awake one, the rest leave the
  pack and are free for the next group ("[WING] pack N: a stay on b units, c move on").  Not while enemy AA there is awake.
- **#187 `testing`** The cause: BAR sets every new builder to LOW, so in a metal stall the labs take it all.  New `band_high.lua` (`BAND_HIGH`): band nanos HIGH at rest, LOW only while `match_first` says outmatched.
  eco_sim, 6 seeds, no enemy: income at 8:00 241 -> 266, at 10:00 383 -> 481 (+25%).
- **Spread, 2026-12-24:** the same version twice v Blitz (vsa, vsb): both won; income at 10:00 640 / 298, T2 lab standing 9:59 / 8:16.  One game says nothing about a change under ~2x on income.
- **#176 / #178, 2026-12-24 `testing`** In vsa, vsb and spt1n the group stood 10-40 s "hold off" before one defended target: the pick looks at defenders within 1,100, the hold-off at 1,500, so the same target kept winning.
  Now `ELSE_S`: after 6 s there, all within 900 of it counts 0.1 x for 40 s ("[EP] body tries elsewhere").  Not in games hi1 / hi1n; first in the next ones.  Expected: less "hold off", more mexes and cons killed 5:00-9:00.
- **#175 studied, 2026-12-24 (game hi1 v Blitz, a DRAW on phi: 38.7k v 24.7k at 10:00, 3.6x ahead at 6:00).**  One reason our army is home from 9:00: at 8:29 the front (17 Brutes, 4.6k) stood near the middle with ~800
  of enemy near, and followed raiders worth 800-1200 back to our base; 31 Brutes were in our own base at 9:16.  It left for theirs at 9:24, 5.9 km away, and met 6.4k there at 10:39.  From 8:00 to 14:00 we lost ~20k of Brutes.
  - The rule "behind the front = the base's" (BEHIND_SLACK) measures from where the front stands NOW, so every chase moves the line back and the next raider is again not behind.
  - Change: `CHASE_MIN = 0.3` (contest): an enemy group on our half worth under 0.3 x the front is never its target.  Expected: at 8:30-10:00 the front goes for their buildings; more of our army on their half at 10:00 (hi1: 0.5k of 17k).
  - Risk: the base must hold 800-1200 raids with new units and guards.
  - Lead not used is lead lost: a chase of three tanks by thirty costs the minute in which thirty would have met nobody.
- **hi1n v NEEDS, 2026-12-24 (same version as hi1), won on phi (24.2k v 18.8k at 10:00).**  Gators killed by Pounders before 9:00: 1 (42 -> 17 -> 14 -> 1 over grp1n, pnd1n, spt1n, hi1n); 71 Gators killed for 34 lost by then.
  Income 10:00 / 14:00: 267 / 878 v 245 / 468.  The front spent 8:18-9:03 (10-19 Brutes) following "army" cells worth 55 metal on our half: the same fault as in hi1, so `CHASE_MIN` should act here too.
- **#188 `testing`** (user 2026-12-24, on the newest game: "it looks very good") "it way over chased though. You don't want to chase units that are faster then the unit chascing unless there are shuriken on the way to stun them at
  which point the unit can just go forward ... double check if units that respond to a defence every actually do anything. You want to send as little as needed to defend so you can attack as much as you can."
  - Code: `area_defence.lua` borrows the nearest units until their value matches, with no look at speed; each then runs at one enemy until the raid is gone.  Nothing recorded whether they ever fired.
  - New `defence/sent.lua` (`CATCH`): sent only if it can get the raid into range (it stands, their courses meet within 15 s, it is at the building first, or Shurikens are on it); one that cannot for 4 s goes back to the army.
    "[SENT]" row each minute: sent / never in range, split by what the rule would have said.
- **#189 `testing`** (user 2026-12-24) "It might have been contest logic not sure but make sure units try and move towards the enemy base as much as they can get away with."
  - Where front 1's strength was sent before 15:00 (value x time, five games before the fix): own half 65 / 51 / 48 / 7 / 33%, their half 5 / 43 / 23 / 59 / 60% (vsa, vsb, hi1, hi1n, spt1n).  So yes, often the contest.  `CHASE_MIN` (see #175) is the first change.
- **chase1 v Blitz, 2026-12-24 (`CHASE_MIN` + `ELSE_S`), won on phi: 46.4k v 17.9k at 10:00** (vsa 41.3 / 29.2, vsb 34.6 / 11.3, hi1 38.7 / 24.7 draw).  One game.  Front 1's strength at their half 53%, own half 36%; income 14:00 1,337 v 650.
  Gators held off 60 s before 9:00 (73 / 37 / 161 in the three before); "tries elsewhere" 11 times.  Guards (#188): 53 of 99 sent never in range, almost all after 8:00 (33 / 4 by then).  Now `GUARD.CATCH`: the same check as area defence.
  Still open: the lead peaked at 4.5x at 9:00 and was not closed out by 15:00.
- **#186 my bug, 2026-12-24:** in games hi1, hi1n, chase1, chase1n (and sent0 / sent1) `ONE_KEEPER` gave the stunned units no keeper while any enemy was awake: "3 stay on 11 units (10 stunned)", the raid woke, "too few left".
  Packs that gave up so: 9 of 19 and 6 of 19 in chase1n / chase1, against 0-1 in vsa / vsb / spt1n.  Fixed: every stunned unit always gets one, plus a reserve of 0.25 per enemy.  Lesson: a rule that frees units needs its floor tested first.
- **chase1n v NEEDS, 2026-12-24, LOST on phi** (28.8k v 20.7k ahead at 10:00).  8:08-8:20: Pounders killed 7 vehicle labs, 2 bot labs and an air lab (7.6k); 12:00-14:00 they built 38k of army, we 25k at 933 v 634 income (army 34% of our metal).
  The Shuriken bug above was live in it.  Enemy army lost 47k v our 24k from 8:00 on: we trade well and are outbuilt.
- **#190 `testing`** (user 2026-12-24, with a picture of game chase1 at 10:04) "Units got stuck in the t1 lab that is behind the t2 lab. Just reclaim that lab before making the t2 one. It was
  1.4k av and that was ~10% army value."  The opening lab stands at (3136, 6400) and faces the enemy; the T2 vehicle lab was put at (3256, 6440), across its door.  The spot search kept only the doors of
  labs it had built itself open, and the T2 lab's entry ate the T1 air lab but no vehicle lab.  Stuck units: 3 at 10:00, 14 at 11:30, 13 at 15:00.  Now (`t2_direct.lua` `CLEAR`): a T1 lab whose way out
  the T2 lab's place closes is eaten from the moment the place is chosen; every other lab built here keeps off the front of all our ground labs.  eco_sim, 6 seeds: 10:00 income 481 -> 479, no change.
- **#188 results, games sent0 / sent1 (Blitz, both won):** base defence was not the over-chaser.  Without the rule (sent0) it sent 2 units in 15 minutes, both got into range.  The chasing was the main front
  running after raids on our half (fixed: `CHASE_MIN`; value-weighted 1% of the front on our half in sent1, 65 / 51 / 48% before) and the Gator guards (16 of 59 never in range in sent0, 16 of 57 in sent1).
  With the rule on (sent1) 21 were sent and none got into range: the rule let them go and they still achieved nothing.  Not understood yet; `[SENT] one` rows now give each one's reason, distances and end.
- **#186 arena check of `ONE_KEEPER` (fixed version):** 12 / 20 Shurikens v 4-20 Blitzes or Gators, 4 fights a cell: held 97-99% v 98-99% when piled up, losses the same.  Cells of 12 v 16+ and 20 v 24 show 0%:
  the pack does not go in when it has too few, so they say nothing.
- **#191 `testing`** (user 2026-12-24) "For the bombing play I think t1 bombers are better than t2 ones. You get more t1 bombers and you are just trying to kill mexs and wind mostly and t1 bombers can do
  that just fine. Also need to play less for labs so can make more units."  "At least early."  Whirlwind 216 (metal, energy counted) v Hailstorm 574; health per cost 3.15 v 2.65, bomb damage per cost
  0.43 v 0.41; a cell of up to 6 winds / mexes takes one bomber of either, so the same metal hits 2.7x the cells.  The Hailstorm play in vsa / hi1 / chase1 / sent1: 7 asked for a time, 3 / 1 then 0 (lab lost)
  / 4 / 5 made; the two waves that flew killed 4 mexes and lost 5 of 8.  Now: `STRAT_BP` T1 air lab + 8-30 Whirlwinds + Thistles from 300 m/s, Hailstorms from 1,500; `bomb_wave.lua` takes the Whirlwinds the
  play makes (the lone early ones stay as they are), damage per pass from the weapon, mexes weigh 2.5x like energy.  **Expected:** 8+ bombers per play, 1-2 min earlier, 20+ winds / mexes a wave.
- **#192 `testing`** (user 2026-12-24) "Take a look at the contest logic again. Just do one good pass over it. I think it is messing somethings up, it is very close to winning it just loses the plot a little
  bit in the mid game."  Whole of `contest.lua` read against 9 games (vsa .. fix1n), front 1, 6:00-15:00:
  1. **It overcounts itself at the fight.**  The state (press / engage / give / fall) weighs every Brute within 2,200 of the front's middle: 91% of them.  Within 700 of it: 56%.  So "press at 1.7x" is near even
     where the shots fall, and the rest arrives in pieces.  Now `FRONTS.LOCAL`: both sides counted by who can shoot at the contact point within 6 s; the smaller ratio decides.
  2. **With no target it can take, it walks at the nearest enemy army, at any odds.**  57% of the time, trade 0.59 (kills by Brutes / Brutes lost; wreck fields 0.96, army targets 0.79, buildings 0.48 - the
     buildings killed are not in that number).  Now `FRONTS.LEAST`: the enemy eco with the best odds for its worth.
  3. **A fall banned targets wholesale:** each half second the target was banned for 90 s and the next one picked and banned too: 22, 13, 5 and 5 targets in 4 of 27 falls.  Now `BAN_ONCE`.
  Not changed: single Brutes ahead of the rest early (4% of Brute losses, though it looks bad), a second front opened once in 9 games (it needs 2,500 spare over 1.8x the enemy near it).
  fix1n (lost to NEEDS) was not lost by the front: 12-14:00 they built 67k of army to our 28k, income at 12:00 883 v 388.
  **Expected:** Brute trade up, fewer than 20% of the time on "front" targets, more of the fighting on their half; risk: "give" more often, a front that hangs back.
- **#193 `testing`** (user 2026-12-24) "Does your bombing logic have opertuiscit bombing. Ie if there is a decent target on the way it will try and drop bombs on that?"  The older `bomb_run.lua` had it, the two
  modules this bot uses (`bomb_pair`, `bomb_wave`) did not.  Now `bomb_opp.lua` in both: loaded, buildings worth 80+ nearly straight ahead, and reloaded again before the real target; the wave also on its
  way home.  `[BO]` rows.
- **#192 results, games con1n (NEEDS) / con1 (Blitz) with LOCAL, BAN_ONCE, LEAST: both lost.**  The fights got better (one game each): Brute trade on "front" targets 0.59 -> 1.34 / 1.07, con1 at 12-14:00 lost
  8.0k for 19.2k.  Expected < 20% of the time on "front" targets: 26% / 53%, so that part was not reached.  Both were outproduced: army built 12-14:00 35k v 50k (NEEDS), 24k v 48k (Blitz).
  **A fourth fault, from fix1 (lost, Blitz):** 11:19-14:19 the front (41-75 Brutes, 11-20k) stood in our own base with wreck fields there as its target.  Now `FRONTS.WRECK_FWD = 0.4`: a wreck field nearer our
  home than that is the rez bots'.  Played in wr1n / wr1.
- **The metal made by 8:00 says who wins** (12 games vsa .. con1, 15 minutes): 10 of 12 went to the side with more by then (chase1n was lost from ahead, sent0 won from behind).  In the last four, all lost, the enemy was 3-9k ahead at
  8:00.  Metal made counts reclaim, so a lost early fight is counted twice: our army lost and their income (fix1n: 23k of army lost by 10:00).  CORRECTED: no sign
  of a regression - fix1n / con1n / wr1n were against `CORE_T1G_NEEDS`, a stronger bot than the `CORE_v5_NEEDS` of the earlier NEEDS games; against Blitz sent0 W, sent1 W, fix1 L, con1 L, wr1 W.
- **#191 results, fix1 / con1n:** 5 and 4 of 30 Whirlwinds made in 140 s.  Cause: the pad's lab was only softly held; the "deny-air" rule cleared its queue the moment it stood and went on adding Valiants.  Now a
  printing pad's lab takes no other order (`mb.stratPrint`, lab_rules `strat-print`).  The one wave that left (con1n, 4 bombers, 14:11) was still forming up when the game ended, so no result yet.
- **wr1 (Blitz, won) / wr1n (CORE_T1G_NEEDS, lost), 2026-12-24**, all contest options, WRECK_FWD, the pad's lab reserved.
  - #191: 30 of 30 Whirlwinds made (4-5 before); 20 of 30 in wr1n, that lab was lost at 15:13.  First wave (wr1, off 14:44): 21 mexes and 10 winds killed (1.5k metal), about 21 bombers lost by 15:10
    (4.5k, energy counted), some of them in the end-of-game blast.  The enemy's income still went 844 -> 1,117 by 15:00.  52 s to form up.  Too late and too dear so far; no `[BO]` drop on the way yet.
  - #192: wr1 12-15:00 traded 10.4k for 33.6k.  But at 14:00 62 of its 73 Brutes were in our own quarter again, but this time on the way out:
    beaten back at 12:00 (11 Brutes left), rebuilt, targets on their side from 13:51, 51 past our quarter at 15:00; no wreck target near home.  Slow part: 13:06-13:51, 21-53 Brutes on targets of 123-539.
  - wr1n: 13.7k behind by 8:00 with 336 of enemy eco killed.  T1G_NEEDS has beaten us 3 of 3: its opening is the next thing to study.
- **wr2 (Blitz, won), same code as wr1:** 12-15:00+ traded 16.9k for 46.2k.  The front at 14:00: 47 Brutes in our half's outer quarter, 10 on theirs.
- **#194 `queued`** Why is `CORE_T1G_NEEDS` 3-14k of metal made ahead by 8:00 (fix1n, con1n, wr1n; all lost)?  Its opening is greedier: 4-6:00 it builds 86 / 74 mexes and winds (wr1n / con1n) to our 44 / 50, while we make
  15 / 11 Gators, 7 / 4 scouts and 6 Shurikens to its 4 / 11, 9 / 3 and 0.  Those killed 43 / 626 of eco by 6:00, 336 / 1,136 by 8:00.  Income without a fight is even to 4:00, then 125 v 84 at 5:30 (wr1n).
  So early pressure is an investment: it has to destroy, or keep from being built, about what it cost.  Against Blitz it does (0.8-1.2k by 6:00, wr1 / wr2, both won).  Choices: hit this bot's expansion
  harder, or make fewer Gators when the scouts see no army and we are not killing anything.  The second is the "make them respond or grow" rule; needs the user's view, the Gator opening is theirs.
- **wr2n (CORE_T1G_NEEDS, lost; 4 of 4 now), same code:** 4-6:00 eco buildings 75 v 45 again, 6.5k behind by 8:00.  Army built 12-14:00 42k v 72k.  Our Brutes were at home from 13:00 because 40-50k of enemy army
  stood on our half, not because of a target choice.
- **#191, second full wave (wr2n):** 30 of 30 made by 12:42, off 13:41, 22 winds and 19 mexes killed (1.9k), all 30 bombers lost by 14:15 (6.5k, energy counted).  Their income 1,236 -> 888 -> 847 for a minute, 1,712 at
  15:00 (reclaim included).  Two waves now: ~3 metal spent per metal killed.  First drop on the way seen (5 buildings, 228).  The minute between "all made" and "off" and the flight home lose the most time.
- **User review of game wr2n (2026-12-24, the "1:14 game", lost to CORE_T1G_NEEDS); "The timings are very thin and flipy but I want to try and find them, I think it is a good way to learn about principles."**
- **#195 `queued`** "At the start you only want to do the turn around to group up thing if you know there are enemy units coming ... Only group up for fights.  The 3 gators kill all of needs grunts but then head back when
  there is undefended eco that they could be killing.  At 4:24 we have a scout that sees no enemy units and the gators are going back, by the time they show up as a group there are enemy units again, there was
  ~20 seconds they could have been shooting enemy eco for free there, and we had all the information."
- **#196 `queued`** "4 gators also die to a pounder that they should not have really died to ... try to go around them with the units that are on the front."
- **#197 `queued`** (answers #194) "If you see pounders or any other slow unit or investment in static that mean you can cut unit production for a tiny bit ~30 seconds and focus on getting cons for eco and putting more metal
  into eco ... cut reinforce for a tiny bit to sneak out more eco if the enemy is investing in things that can't quickly create a threat."
- **#198 `queued`** "It is important to keep scouts with the first gators for the vission": Gator sight 330, Pounder range 315, so without a scout they cannot turn around in time.
- **#199 `queued`** "At 5:50 we have 6 shuriken on the front but they don't do anything to the pounders.  Pounders don't have the same kind of sudo aa that light tanks do.  There was nothing that hits up and the shuriken
  ran away."
- **#200 `working`** (user 2026-12-24) "Give the brutes to what ever raid logic you are using the contest that they have is really messing them up.  At 6:40 they are going after 3 enemy gators when they should be
  going to the other side of the map, to follow up, it has only really cause problems with the way I am trying to get the bot to play.  You can just give them mostly the same logic as gators."
- **#195-#199 studied on wr2n's log; all changes opt-in, on in CORE_v5_BANDS_VECH only, `testing`:**
  - #195 confirmed: their last Grunt died 4:16, the body turned back 4:18 with "theirs known there 0" and came on again 4:32; their next unit was built 4:37.  Cause: `gator_group.lua` sent any body under 4 Gators
    back to the next group, enemies or not.  Now `GROUP_FIGHT`: only while what is known near is not beaten 1.5x over.
  - #196: the scout saw the Pounder at 4:54 from 765 away (and died).  At 5:00 five Gators stood 345-384 from it with two enemy Gators beside it.  27 against 27: neither "fight" (1.2x) nor "back" (more than ours) was
    true, so they went on "holding off".  One stood on the same spot 5:00-5:03 although the no-go circle (445) should have walked it out; not understood, `TRACE` rows now give a lost Gator's last 5 s.
    Now `KEEP_CLEAR` (back in that case) and `SLOW_R` (a Pounder defends 700 round it, not 1,500, so the group goes to another side).
  - #197: the bot did the opposite.  An eco window opened 5:00 and was shut 5:08 by "enemies coming" (share 0.25 -> 0.8 until 6:31); 6:00-6:44 it was in MATCH against 2,857 known, a good part of it Pounders.  Now slow
    units on their half are not "incoming" (`OUTBOUND.SLOW`), do not count for MATCH while our side is covered, and each 440 more of slow units + towers known = 30 s without army orders + 2 cons (`MATCH_FIRST.SLOW`).
  - #198: the first spotter now comes before the scouts' own raids (`SPOT_ONE`).  In wr2n a spotter was there; it was not the cause of the four deaths.
  - #199: the strike asked for 9 Shurikens for two Pounders and had 5-6: every enemy near counted as if it shot back.  Now `STRIKE.NO_AA`: Pounders ask for the shots that stun one, plus one (4).
- **#200:** Brutes are lead units of the Gators' group now (PLAN squad with LEAD = "corraid"), out of `contest.lua`; Pounders are targets for them (range 350 v 315); 8 a target on a raid, 14 a row; the Banishers follow the
  group (`FRONT`).  The contest fixes of #192 no longer apply to Brutes.
- eco_sim, everything on v off: seeds 1-6 10:00 income 380 v 479, seeds 7-18 461 v 446: noise (one rule alone moved seeds 1-6 to 512).  **Six seeds cannot show a difference under ~20% for this bot.**
- **#201 (user 2026-12-24, `studying`): follow up a path the scouts proved open.**  "The scouts seem to be very good at finding paths that are complatly open but then nothing follows up on it ... at 8:50 4 gators are not
  really that much and they could follow the path the scouts took around the enemy and try and do damge to the eco ... you just don't want to lose too much army value so you can fight.  If there is a demonstrated path you
  can send a few units down it ... It only really takes a few units that go uncontested."  Not early (the army is needed); the size sent is a small part of the army.
  - #201 studied (wr2n 8:00-8:30): scouts trimmed cormex / corck at 9558,5237, 9624,6838, 9804,6326, 9784,5545, behind their base, while the body (23-30 units) was "hold off" / "tries elsewhere" at 9481,4962 and
    9251,4581.  The group knows WHERE scouts kill (SCOUT_K) but not the WAY they took, and only takes targets on the front edge.  Now `follow_path.lua` (early_pair FOLLOW): 4 Gators' worth, at most 20% of all lead
    units' worth out, over a trail a scout drove unhurt in the last 60 s with no known enemy reaching it.  Expected: first sent when there are ~20 Gators (7:00-8:00).
- **#196 cause of the Gator that stood still (br1n trace, 5:31):** the no-go circle only pushed straight out; a goal behind the Pounder = in, out, in on the circle's edge, facing it.  `KEEP_OFF.SLIDE`: round it.
- **#202 (found in br1n, `queued`): their Shurikens stun our Gators.**  35 of 260 lead units lost stood on one spot for their last 2 s or more, all but none before their first Shurikens (5:45).  No AA goes with the group.
- **#203 (user 2026-12-24, `studying`): kill whatever is exposed, and find a way round to it.**  "The early part is good and I would say it worked.  The needs bot was clearly destabilized and it was banking +8k metal just
  because it was not able to execute its plan easily ... we saw the two nanos that it dropped with air trans to start the spine but did not go kill them.  They were mostly exposed at the time.  The early army could have
  moved around the enemy and killed them.  You are just looking for anything exposed ... just look for whatever is easiest to kill and move units on a path that might get them there."
  - #203 studied (br1n): 7:00, 30 Gators; their nanos at 7510,7513 and 7657,7847 (2,200 away) had nothing armed within 900, the block at 11000,6200 one Lasher; the body went at one guarded mex near 9280,5050 for
    two minutes.  `TargetWeight` gave nanos 0 ("danger zones, not targets"), targets were ranked by straight-line distance and driven at straight, only the front edge counted.  Now `open_way.lua` (one Dijkstra round
    the known enemy), early_pair `NANOS`, gator_group `WAY`; `follow_path.lua` rewritten on it (over a scout's own trail nearly every way was refused: its last points are always near something).
- **#202 studied (fp2):** 103 of 269 lead units died stunned (`STUNNED` in the trace rows).  8:00: 24 fighters wanted, 1 alive; one air lab until 10:00, and Shurikens go before fighters in it while under 9 stand.
  Now fighter_screen `BODY`: an urgent request sized to their known air-to-ground, flown over the group.  Expected: 4-8 fighters at 8:00-9:00, stunned deaths under 20%.
- **#204 (user 2026-12-24, `studying`): rez bots before T2.**  "There was 3k metal reclaim that we could have gotten, our army units had control of the area but we left it there and the enemy got it ... That can be a 6k
  metal difference.  Rez bots are not too expensive and have lots of good uses."
- **#205 (user 2026-12-24, `experiment`): the bombers' second pass, their fighters and their scout.**  "The first pass was very good but then the bombers land and try and fly out of the enemy base to pass again, you
  just have to pick the best target that can be reached in the bomb cooldown.  Also bring all of the figs ... and you want a scout to be able to pick the best targets."
  - What happened: after the drop a bomber flew on 1,100 and stopped; it lands when idle, and the wave only ended when the LAST was done, so the first ones sat on the ground inside their base.  No snapshot of six games
    has a fighter within 1,500 of the wave (up to 22 alive): the screen flew at the wave's middle from wherever it was, after it had left, and the Shurikens' escort was not asked at all.
  - Found on the way: `local sx, sz = spPos(...)` took the bombers' HEIGHT for their z, so every quiet way round was planned from the top edge of the map: 0 of 30, 0 of 25, 2 of 30 in line after the fixed 60 s.
  - Mechanic: Whirlwind 6.0 s to reload at 234 a second: ~1,400 of flight.  A target inside the turning circle costs a full loop.  Arena (no AA): 6-7 drops a bomber in 60 s, 7.4 s between drops; with stop micro
    only 3.9 (a braked plane needs 13 s to come round).
  - Now `bomb_next.lua` (worth / time to be over it loaded, x the chance to live through the AA) and bomb_wave `NEXT`, `FIGS`, `EYES`, `WAY_S`.  Arena, 20 bombers + 14 fighters against 6 Thistles and 10 fighters:
    old 3 of 324 mexes / winds and no fighter killed, new 164 and 10; 0 against 1 bomber left.  Expected in games: drops >= 2 x the bombers that get there, fighters within 1,500 at the off.
- **#206 (user 2026-12-24, `experiment`): a radar in the lab's door, blown up beside the cons.**  "The radar thing killed 2 cons for no reason ... at ~6:35."  ow1n: frame 12073, the radar and both cons in one frame; built
  and blown at 6:16, 6:36 and 6:56 (a third con).  Two rules that did not know of each other: forward_crew wants a radar 500 on from the last one, which is the vehicle lab's door; t2_direct DoorWatch self-destructs what is
  in a door.  Now nobody of the crews builds in a lab's way out (`X.InLabWay`), and DoorWatch reclaims; it blows up nothing with ours within 200.
- **#207 (user 2026-12-24, done): no more self-destruction of walls.**  Taken out of contain.lua / forward_crew.lua: the gaps for our units, a given-up wall, the walls first at the unit cap.
- **#204 result:** rz1 (Blitz) won, bot lab at 6:02, 3 rez bots from 7:00; rz1n (NEEDS) lost.  Wreck metal seen went on growing past what 3 bots eat (5,266 seen in all at 11:16 of rz1): 3 may be too few from 10:00 on.
- **#202 result (failed expectation):** aa2: 1-2 fighters at 8:00-9:00, 34% stunned.  The labs, not the request, are the limit: aa2's forward labs stood 3-4 minutes with no nano in reach.
- **#201 result:** follow squads go out and come back alive but have killed nothing in ow1n, rz1, rz1n: most end within 20 s by "they came".
- **#208 (user 2026-12-24, `experiment`): a 10x army lead must end the game.**  "It has 15k av to 1.8k av and its units are on the other side of the map ... You need to find when to dive and go in or just that you can trim
  the edges more."  Game ow1n (2:20).
  - State: ground army 11.0k v 1.0k at 9:00, 21.3k v 1.0k at 10:00, 54.6k v 0.7k at 14:00.  Of their eco 22k (10:00) and 58k (12:00) had no tower within 700.  0.1k of our army was in range of any of it at 10:00.
  - Belief: right.  The bot knew 0.7k of army at 10:00.  This was a decision, not a scouting fault.
  - Decision: the group (`gator_group.lua`) spent 19 of the 240 s from 10:00 to 14:00 raiding.  (a) From 12:00 nearly every target was a `corca`: an air con, which Brutes cannot hit, and the target moved every few seconds;
    before that one ground con after the other.  (b) Labs and the commander weighed 0, more than 6 nanos round a place shut it at any odds, the commander's circle too.  (c) One Gator in sight put 80 units into "fight".
    bw1 (Blitz) the same: 53.6k v 13.0k at 14:00 and nothing of ours in range of their base from 5:00 to 15:00.
  - Now `gator_group` `CHASE` and `DIVE` (MIN 150 worth, K 3 x what is known at the place, stops for nobody worth under a sixth of it).  Expected: from the first dive on, seconds in "dive" > "to" + "fight", their eco
    lost by 12:00 at least doubled against ow1n / bw1, and games with a 5x lead ended by the commander's death before 15:00.  Risk: d-gun and nanos eat a dive begun too early.
- **#205 result (bw1n lost, bw1 won):** bw1n: 18 bombers and 5-7 fighters, all 18 shot down before their line (the launch check let them go ~1,000 metal of fighters short): now `FIGS.SHORT` waits and orders fighters.
  bw1: 22 of 27 in line after 47 s, 12 of 13 fighters with them, but only 12 drops in all before the last one died: under one a bomber, not the two expected.  The arena's AA was too kind.
- **#206 result (bw1n, bw1):** no radar in a lab's way, no con lost to a blast.  In bw1n one unit still sat on a pad from 12:42 to 15:02: each wind eaten freed its cell and was rebuilt; the cells are now closed while eating.
- **#208 result, first dive game (dv1n, NEEDS: lost, commander killed):** ten dives, none reached a building.  They began 2,000-6,000 away on "22-51 known there" and met 72-217.  A place's defence was counted within 900 of
  it only, so an army standing 1,500 off was nothing.  Now their moving units within 3,500 count too, less the further off (`DIVE.COME_R`).  A real lead was never there either: 12.1k v 6.6k at 9:00, 12.7k v 13.8k at 10:00.
- **#209 (from dv1n / bw1n / fp3n, `experiment`): why NEEDS out-produces us from 8:00.**  User: "it just needs to be able to match production".
  - State: metal finished 8:00-10:00, ours / theirs: dv1n 28.8k / 43.9k, bw1n 29.1k / 50.1k, fp3n 38.6k / 54.5k (all lost); ow1n 42.9k / 27.5k (won).  Of ours, army 45-47% in the three losses and 34% in the win; eco 16-27%
    and 32%.  Nanos at 9:00 in dv1n: 26 v 59.
  - Belief: the share machine stood in `prepare` / `attack` (80% to the army) for most of 8:00-10:00 in the losses.  `prepare` means "what heads our way outweighs the army at home", and "at home" is the free pool only.  Our plan
    has the whole army in front, between them and us, where it counted as nothing.
  - Not proof: being attacked also lowers eco, so part of the difference between the wins and the losses is the attack itself.
  - Now `area_defence` `INC_ARMY`: the whole ground army is weighed (x 1.5 still).  Expected: `prepare` 4:00-10:00 from ~185 s (dv1n) to under 90 s, eco's part of 6:00-10:00 from ~20% to ~28%, more nanos at 9:00.
    Risk: raiders that slip past the army find less at home.
- **#209 correction (dv2n, `[INC]` rows):** "our ground army 0" at 7:45 with ~5k of Gators on the field.  The raiders' module (`early_pair`) keeps its units out of `combatUnits`, so everything that asks "how big is our army" got the
  Banishers only.  One enemy unit worth 3 metal turning our way put the share at 80%.  Now `EARLY_PAIR.COUNT` lists them at the source.
- **#210 (user 2026-12-24, `experiment`): rez bots stay at home.**  "It also made rez bots but did not send them forward ... it can reclaim if we control the area or just repair damaged units on the front."
  - Checked: dv1n / dv1 from 7:00 to 9:00: 3 bots, all on `follow` with 0 groups, "0 wrecks" allowed of 1,107-4,200 metal seen.  Same cause as #209: a wreck past half way is allowed near our army, and our army was
    invisible; the groups they follow are click_army's only.
  - Now `REZ_BROKER.FRONT`: they follow the Gators' body, eat what lies behind its front with no enemy known within 1,000, mend moving raiders within 500.  Expected: `reclaim=` above 500 metal by 9:00, `healed` above 0 at 9:00.
- **#211 (user 2026-12-24, `experiment`): "It pull back army units when the enemy had zero army units ... still grouping up too much."**
  - Cause in the code: the body is the worth-most group, and every other one drives to it (`join`) with no look at what is there; a group in front of it drives home.
  - Now `GROUP.FREE`: in front, with nothing known that beats it, it kills the nearest thing within 3,000 or waits.  Measure: `[PULL]` rows (unit-seconds toward home, with nothing known within 2,000 / with something).
    Expected: `join` quiet near 0; what is left names the next cause.
- **#208 result, second dive game (dv2n, NEEDS: lost on score):** counting who can come moved the dives to the far side of their base ("11721,8189 ... 23 known, 7,171 away"), a march round it with 38-48 units while the armies were
  even (26.9k v 24.7k at 11:00).  None reached a building.  Now without 2 x their army (enemy model or what is known, the larger) only a place within 3,000 of way (`DIVE.LEAD`, `NEAR`): trim when even, go in when far ahead.
- **#208 result, the user's game against BARb (deployed 1c5b5ee, before `COUNT` / `FREE` / `LEAD`):** the first dive that ended a game.  On their commander from 8:23, 33-68 units worth 310-473 against 31-149 known there; BARb's
  commander dead at 9:50.  From 5:33 to 7:01 the group mostly held off (49-102 against 58-119 known).  The rez bots stayed home in it (0 wrecks allowed to 7:00 at least), as #210 says.
- **#212 (user 2026-12-24, `studying`): "How does the bot know where the enemy spawned."**  Harness games: `Spring.GetTeamStartPosition` of the enemy gives the exact point (`map_model` ResolveFoe, "start_pos").  The user's
  game: "start_box", the middle of the box.  Test games now run with `METALBOT_BLIND_START=1` (from dl1 on); all earlier ones had the point.  SEARCH starts all 4 scouts at the box's corner nearest slice 1, so how soon the
  base is found hangs on where it is.  Asked: one scout to each quarter, and blind by default.
- **#209 / #210 / #211 result (fr1, Blitz, 20:00: won, army 259.7k v 2.9k at the end):** metal made by 10:00 84.4k v 52.8k, by 12:00 163.8k v 95.0k (dv1, the same opponent before: 70.8k v 68.0k, 116.8k v 115.2k; one game each).
  The share machine was out of `prepare` / `attack` until 10:00 (before: ~120 of the 120 s from 8:00).  Rez bots: 476 metal in reach at 8:22, 703 at 12:22 -- on wrecks, but 1-3 of 4 evade at a time.  `[PULL]`: with nothing known
  near, `join` 0-5 unit-seconds a minute but for one minute (134 at 14:58); what goes home does so in `fight` / `back`, so it was the fear of known enemies, not the joining, by then.
- **#212 done:** the user: "Do have the first 4 scouts spread out ... corners of the map or the middle ... sweep until the enemy base is found."  `SEARCH.SPOTS`: middle, nearer corner, far corner, between; then unseen cells away
  from each other's.  `map_model` is blind by default.  Cost of honesty before that: dl1 (blind, all four to one corner) found the base at 4:16; with the point given ~3:00.  Expected now: before 3:30 wherever it is.
- **#213 (user 2026-12-24, `experiment`): one big group, and small teams at every angle.**  "It also does not know how to split off small groups of units to kill a thing ... split off 4 to go kill 1 llt ... 1 unit to go kill a
  mex with nothing around it ... you want to be 'attacking' from as many angles as you can even if it is just 1-4 units depending on how far along the game is."  And: group up "only if you are right about to lose a fight".
  - In the code: one body with one target; every other cluster's only job was to join it; FOLLOW was the only other thing, always 4, two squads at most, 4 x over whatever stood there.
  - Now `split_off.lua` (gator_group `SPLIT`): size by the place's guard, 35% of the units out (70% while the group must hold off), other angles count more; `regroup` only from a fight in sight it would lose.
  - First try (dl1 to 8:17): two teams, none got there: every enemy unit within 1,600 counted as a guard, and the way led through the front.  Now moving ones count less, those at the big group not at all, and ways go round.
  - Expected: 3+ teams out at once by 8:00, their eco lost by 10:00 above 5k (fr1 2.8k), metal lost by teams under what they kill.
  - **Result (dl1 Blitz, so1n NEEDS; 20:00, one game each): both lost on score, the splitting did next to nothing.**  dl1: 85 units sent, 0 buildings killed, 3 lost.  so1n: 104 sent, 2 buildings (100 metal), 11 lost (1,780 metal), no
    team before 8:01.  Scouts (#212): base found at 3:06, blind -- as fast as with the point given.
  - Why: (a) the home guard takes any unit that is not in the big group, so 9 of the first 23 teams were taken apart within seconds; (b) they left from home, 4,000-6,000 away, through the front; (c) a team that met more than it
    can take gave the place up for good, wherever it met it.  Now: teams are not the guard's, nobody further off than the big group is sent, and what is met on the way is gone round (3 tries).  Games: so2, so2n.
- **#214 (own, from user 2026-12-24 "it just needs to kill the enemy, with it", `experiment`): dives end while we are winning.**  45 dive ends in six games (fr1, fr1n, dv1, dv1n, dv2n, so1n): 29 at 1.5-1.8 to one in our favour
  (fr1n 12:11: 566 of ours against 323 known, at their base; 14:42: 618 against 484).  A dive needs 3 to one to start and was given up under 1.8, while a plain fight is taken at 1.2.  So the lead walked in, met the first real
  defence and walked out, over and over (fr1n: 13 times).
  - Principle: the odds asked for to START a commitment and to STAY in it are two numbers.  Leaving costs the walk, the shots taken on the way out and the pressure; it has to be worse than that to stay.
  - Now `DIVE.STAY` 0.4 (1.2 to one) for a dive under way.  Expected: fewer ends (13 -> under 6), their eco lost 10:00-14:00 up; risk: a lost army when the known enemy is well under what is there.
- **#213 second try (so2n, NEEDS): lost, commander killed at ~15:35; ground army 22.5k v 60k at 15:00.**  Teams now stay together (82 sent, 5 buildings worth 243 killed, 24 units worth 4,720 lost): still not worth it.  Every place known is
  refused or is the big group's own aim; before 8:00 one team only.
- **#215 (user 2026-12-24, fr1, `experiment`): fighters fly ahead of the bombers.**  "You want to move the figs on top of or around the bombers so they are protected ... it just lost bombers enroute for no reason."  fr1 12:24-12:54: 1-3 of 14-17
  fighters within 1,500 of the bombers; 30 set out, 18 left at the line.  Every fighter had the bombers' way and its own speed.  Now `FIGS.COVER`: each fighter on a bomber of its own, off only at enemy aircraft in sight near.
  Expected: over 80% of the bombers with a fighter within 600 while they form, under 4 of 30 lost before the line.
- **#216 (user, same message, `queued`): build power: move an idle nano by transport before building a new one.**  "It seemed to over build or not use its bp well ... You still need to add lots of bp to keep up with the eco scaling."  fr1's flags: nanos idle over 25% in
  10 minutes from 6:00.
- **#217 (user, same message, `queued`): too many T3 labs early (three kinds at once), and the first one far back.**  One at first, close to the front.
- **#218 (user, same message, `queued`): keep more T1 air labs (Shurikens against raids) or T2 air labs ready (Wasps).**  "It let raids get close to the base when there was really no reason it should have."
- **#219 (own, `open`, for the user): behind on the ground from 10:00 to 14:00 and still buying eco.**  Share of metal spent on ground army 10:00-14:00, us v them: lost so1n 40 / 44% v 59 / 61%, so2n 28 / 23% v 51 / 50%, dl1 28 / 23% v 45 / 43%; won fr1
  24 / 27% v 42 / 64% (twice their metal), fr1n 31 / 32% v 33 / 31%.  The share machine asked for 0.80 from 8:56 on (so2n); `ECO_CUT` (user 2026-12-23: cut eco for a minute at most) holds it at 0.45 after 60 s, whatever the armies are.
- **#220 (own, `queued`, belongs with #216 / #218): labs wanted, not standing.**  so2n 8:54-10:14: lab frames (corvp, corap) placed and gone again unshot about every 10 s, 14 in the two minutes from 8:00; the wanted ones waited 90-150 s with "builders 0".  At 9:15: 6 T1 air labs
  planned, 1 working.  Seen in won games too (fr1n 25 from 10:00 to 14:00, fr1 9), so it is waste, not shown to be why a game is lost.  Who places them: not found yet.
- **#221 (user 2026-12-24, so2n 5:46, `experiment`): the Shurikens beside two Pounders do nothing.**  "They could be stuning enemy units and letting us kill them for free ... they should not be going home."  Before 10:00 in eight games: 33 strikes,
  5 that stunned anything, 12 turned back for "AA".  The one at 5:46: a Thistle 1,100 from the Pounder (it shoots ~760); the rule was any AA known within 1,200, moving ones up to 3 minutes old.  Also 4 wanted for a Pounder that takes 3, a
  line formed first (up to 9 s), and home from the raid for the same Thistle.
  - Principle: a threat is a circle of its own size, now -- not one number for all, and not a memory.
  - Now `STRIKE.AA_NEAR` (off by default).  Expected: hits before 10:00 per game 0.6 -> 3+, few "home (AA)".  Risk: Shurikens lost to Lashers.
- **#222 (user, same message, `experiment`): labs too fast.**  Three vehicle labs by 6:13 at 110 m/s, two bot labs for three rez bots: t2_direct and the spine each order their own.  Now the spine asks whether t2_direct has one; t2_direct's
  second vehicle lab at 160 m/s (was 90).  Sim: 2 vehicle labs until 6:40-8:10, one bot lab.
- **#223 (user 2026-12-24, `experiment`): forward cons skip radar when our units see ahead.**  so2n: 5 radars in 2,100 elmos, 15 s each, each sees 2,100.  Now `FORWARD_CREW.EYES` and RADAR_STEP 1,200.  Sim at 8:00: 5,850 from their base (was ~6,600).
- **#213 result (so2, Blitz: won on score, 107k v 50k army at 19:00): small teams off (`TEAMS = 0`).**  125 units sent, 2 buildings (460 metal), 29 units (6,355 metal) lost.  Over dl1, so1n, so2n, so2: 396 sent, 9 buildings worth ~800, 67 lost.
  Not the user's idea that fails but the way there: each place known and unguarded lies behind their front, and a team is seen and caught on the way.  Next try: from the big group itself once it stands in their half, 1-2 units, short ways only.
- **#221 before the change, so2 too:** 2 strikes before 10:00, 0 hits; "too few" 186 times.  Scorecard: `/tmp/shur.py`.
- **#224 (user 2026-12-24, `experiment`): Shurikens stun, the ground units are slow to follow.**  "The ground units can't be kiting back when the air ones are going in ... Ground and air units need to be on the same page."  In the code: the Gator group's own sum
  (`gator_group`, need of the body) counted a stunned tank in full, so it stepped back from tanks that could not shoot; and nothing told it a strike was coming.  Overkill: each awake target got its shots (2 for a light tank, 3 Pounder, 4 Brute) + 1 spare.
  - Principle: a stun is a window; the killers have to be moving before it opens (a Gator needs 2-3 s for what a Shuriken flies in 1).
  - Now `WG.StunStrike` + `JOIN_STRIKE`: from 3 s before arrival the group goes at those enemies, a target per 5 units, keep-away circle down to the gun's own range; `SPARE = 0`.
  - Expected: enemies dead within 8 s of a stun up (`/tmp/shur.py` "killed"), `[EP] ground JOINS strike` rows for most strikes.  Risk: walking in when the stun fails.

### #225 More air early: a second air lab, a stream of Shurikens, fighters 1 per 5 (user 2026-12-24, on so2n/sw1) -- testing
User: "still a little bit too hesitent ... second air lab earlier ... not enough air lab time to make shuriken air cons and figs ... constant stream of shuirken after the constant stream of gators ... 1 fig for every 5".
- Found: the air lab uses 13-36% of the build power in its reach (sw2, sw2n, 5:30-10:00). A Shuriken is built in 1-2 s; the rest is the gap between units. More nanos on one lab do nothing, a second lab does.
- Found: strikes went in and home after 0.0 s (sw2 6:18, 8:18): inside, every awake tank counted against them, also those that cannot shoot up. One standing AA gun stopped a strike whatever their number.
- sw2n: 16 Shurikens lost, 8 of them to enemy fighters, 6 to Lashers; ours had no fighter before 6:45.
- Changed: T2_DIRECT corap at 80 m/s (FREE, KEEP; T1 air labs are not eaten any more), STUN_FLOOR from 4:45 (1 per 9 m/s, 30 at most), ESC_PER 0.2, fighters from 120 metal of enemy air on, AA_NEAR FIX_W / ENOUGH.
- eco_sim: the lab stands at 5:04-5:10 (real games before: 7:13-10:52). Cost: 5-10% less metal spent 7:00-10:00 (ar1 v sh3, 3 seeds).
- Expected in real games: more strikes and hits before 10:00 (was 3-7 strikes, 2-3 hits), fighters out by 6:00, fewer Shurikens lost to fighters.

### #226 The forward builders: high priority and a plan (user 2026-12-24) -- testing
User: "give the cons that walk forward high prio so they can actually build things ... thistles if we need more aa ... creep twin guards ... nanos on the front ... Taking control of the middle of the map ... t2 con ... closer radar and start adding in t2 defences".
- Found (sw2): 16 light towers begun, 7 left at 0-1%. No metal reached them, and two timers disagreed: begun if an enemy was seen in the last 10 s, left if none in the last 3 s.
- Found: the crew was ordered from the lab without nanos: 38 s a con.
- Changed: forward_crew PLAN (high priority for cons, their lab and the front nanos; first post at the middle; Twin Guard, nano, Thistles by enemy air, second Twin Guard, teeth; then ~550 further), defense_crew FRONT_T2 (T2 radar + Vipers at the post).
- Expected: the post at the middle by ~8:30 with 2 guns and a nano, still standing at 12:00.

### #227 Banishers never defend raids (user 2026-12-24) -- testing
User: "Don't use banishers to defend raids you want to on the frount lines as soon as possible, they are also not very good at it. The bot should be making enough brutes and gators that it can defend raids with them."
- Found: skirmish.lua sent at least 2 Banishers (HOME_MIN) to every group of 500+ metal on our half. es1n: some at home in 19 of 20 status rows, 2 of 4 at 11:32; so2n: 12 of 13; sw1 0 of 18.
- Why it is wrong: slow (they chase a raid that has left), 1,000 damage every 7.5 s at small fast tanks (overkill and misses), and the front gets its first group of 6 minutes later.
- The Gator / Brute group's guard (early_pair) already answers raids by need, with Brutes once the Gators are gone (50-110 Brutes, 0-2 Gators alive from 12:00).
- Changed: SKIRMISH HOME_N = 0.  Expected: 0 "to the army" in the [SKR] rows and our eco losses no higher than before.

#### #225, #226 first real game (air1, Blitz, 14:00): lost on score, 34.6k v 29.8k ground but 570 v 868 m/s
- The forward post worked: 6 Twin Guards, a nano, 2 Thistles near the middle from ~7:00, crew alive until 12:08.
- The air did not pay: 7 strikes, 1 hit by 10:00, and income 273 at 10:00 (sw1 470, es1n 429, sw2 276), energy income at 6:00 991 (sw1 1,387).
- Why no strikes 7:35-10:50: a raid "of 2 units needs 30-48" (every armed unit within 1,000 seen in 45 s, a T1 gun = 4), so all 15 waited at home and strikes stood still.  4 of 7 strikes went home for a commander within 900 (its laser reaches ~300).
- Changed: RAID_CAP 8 + AA for a raid, COM_R 450, ENOUGH 4; the second air lab at 100 m/s instead of 80, STUN_FLOOR 1 per 14 m/s.  Next: air2 / air2n (also #227).
- Principle: an answer sized by everything near the target is never big enough; size it by what must be stunned plus what can shoot back.

### #228 Big groups need a line, not a concave (user 2026-12-24) -- testing
User: "The concave logic you are using to get flaking damge works really well in the early game but does not scale well to when you have 25+ units. It breaks combat width princples ... fight in a line where everyone can shoot then have units pilling up at the back that can't do much."
- Measured (tracker fire_duty: share of units WITH an enemy in range that are firing; the ones at the back with none are not even in it): sw1 5:00 0.86, 7:00 0.49, 9:00 0.46, 10:00 0.33; es1n 0.92, 0.74, 0.41, 0.49.
- Code: early_pair FightStep sends every lead unit to 0.85 x its range from ONE target, on its own bearing.  Few units come from different bearings and stand round it; thirty from one side share a bearing and so a spot, and all shoot one unit.
- Changed: bar_framework/battle_line.lua from 16 lead units and 3 visible enemies on: columns along their front and round its ends, 1-3 rows all in range, each at its nearest enemy.  Below that the concave as before.
- Expected: arena, 30 v 30: active share up, less lost; 8 units: no gain.  Real games: fire_duty over 0.6 at 8:00-10:00.
- Concept: combat width (concepts.md): the shape that fits changes with the number: round it while everyone fits round it, along the front after.
- **Arena (line_2026-12-24/t1, 3 fights a side):** 30 units, pile -> line: Gators v Blitz duty 0.45 -> 0.66 and lost 2404 -> 2105; Gators v Brutes 0.58 -> 0.78, their loss 1002 -> 2813; Brutes v Brutes 0.72 -> 0.84, 0 of 3 won -> 3 of 3;
  Brutes v Blitz 0.53 -> 0.58, lost 1630 -> 1815 (the one that got no better).  8 units: no harm either.  On in VECH from 16 units.

### #229 The air lab that ate the economy (2026-12-24, air1 / air1n / air2) -- testing
- All three games with the early second air lab were behind on income: 274 / 377 / 203 m/s at 10:00 against 429 (es1n) and 470 (sw1).  Energy stalled 53-100% of 9:30-10:00, energy income 2.9-3.8k against 5.4-5.7k.
- What happened: the first air lab is kept for air cons (6:00-8:40 it makes nothing else); the second has no such duty, so every want of small air ends there: air2 one unit every ~4 s from 5:42.  A Shuriken is 58 metal but 1,300 energy: 27% of
  the energy income at 6:00-8:00 (sw1 14%).  Winds 8:00-10:00 27-57 v 111-115, air cons by 10:00 17-20 v 27-33 (air1 had 32).
- Principle: a unit's price is the resource you are short of.  By metal Shurikens are nearly free, by energy they are the dearest thing we make before fusions.
- Changed: lab_broker AIR_BUDGET (small air may use 15% of energy income, 9k saved up for a burst, no limit with the bank over 70%).
- Expected: stall under 0.3 at 10:00, income 400+, 25+ air cons.
- **ln2 (Blitz, 14:00: draw, ground 32.1k v 29.3k, 593 v 840 m/s) and ln2n (NEEDS: won, 41.9k v 16.0k, 693 v 321).**  #228 line: fire_duty 8:00-10:00 0.72 (ln2n), 0.54-0.65 (ln2) against 0.33-0.49 before.  #229 budget: no energy stall in ln2, 0.47-0.87
  at 9:00-10:00 in ln2n; income at 10:00 still 260-299.  32 Shurikens lost in ln2n.
- **The second cause, bigger than the air lab:** match_first PauseCons held the line at 6 builders for as long as we were outmatched: ln2 5:46-8:15, air2 6:08-7:25, ln2n 6:46-7:52; never in es1n / sw1 (20 builders at 8:00).  Those cons come from the
  AIR lab, which makes no ground unit: the pause gave the army nothing but their metal.  Changed: PAUSE_S = 45 for the whole game.  Expected (ln3, ln3n): 15+ builders at 8:00, 400+ at 10:00.
- Principle: a brake on growth needs an end of its own; one that waits for the enemy to stop being strong lasts as long as the enemy likes.
- **ln3 (Blitz: won, 44.0k v 18.0k, 797 v 703 m/s; 22 builders at 8:00, 390 at 10:00) and ln3n (NEEDS: draw, 27.6k v 31.8k, 671 v 610; 14 builders at 8:00, 270 at 10:00).**  Against Blitz as expected.  Against NEEDS the builders came back
  and the income did not: nanos 16-17 at 8:00-9:00 (es1n 32-42), 23 Shurikens and 6 scouts by 8:00 (es1n 9 Shurikens).  So builders were one cause, not the only one.
- Over the four line games: 2 won, 2 drawn; fire_duty 8:00-10:00 0.51-0.72 (before 0.33-0.49).

### #230 The stun nobody uses (2026-12-24) -- testing
- 89 strikes in 11 games (`packs.py`): 0.4-0.9 enemies stunned per Shuriken lost, and 0-5 enemy deaths a game within 8 s of a stun.  Guess tested and wrong: packs of 5+ hit 25%, 4 or fewer 39%; depth and the value of ours within 900 make little difference.
- Why: "our ground units are there" meant within 900, a Gator's 10 s drive; the stun is over by then.  JOIN_STRIKE sends them, too late.
- Principle: a stun is worth the guns already in range of the stunned, not the guns that could come.
- Changed: MATE_R 900 -> 450, MATE_K 0.2 -> 0.5 (only where our guns are in the fight).  Expected (ln4, ln4n): fewer strikes, 8+ kills within 8 s of a stun, fewer Shurikens lost.  If not: strikes off, Shurikens for raids only.
- **#230 result:** ln4 (Blitz: won 38.3k v 33.3k) 1 of 55 enemy deaths within 8 s of a stun, 3 Shurikens lost on strikes; ln4n (NEEDS: won 35.0k v 17.3k, 890 v 260 m/s, 403 m/s at 10:00) 10 of 82.  Together 11 of 137, the four games before
  8 of 318.  Better, mixed: kept, not settled.

### #231 A dive that never arrives (2026-12-24, ln4 10:20-12:23) -- testing
- 24.6k ground v 5.9k at 11:00; their base stood; 26k v 24k two minutes later.  53 units dived at 10 buildings 1,157 away (11:18), then at 21 buildings 4,845 away behind the base (11:39), then at a third place (11:53).
- Why: score = worth / (way + 1500), so 4,845 against 1,157 is only a factor 2.4; another cell takes over at 1.6x; and the body stops for a fight with anything over 1/6 of its worth, then stands at full range (since the line: in good order, but it stands).
- Also: at 10:46, 3 to 1 ahead, the army share was cut to 25% ("far ahead"), while they made 37 Brutes and 70 Blitz in two minutes.  Not changed yet: cutting is right only if the lead is being used.
- Principle: a lead is a rate, not a stock: they rebuild 10k a minute, so a lead not turned into dead labs within a minute or two is gone.
- Changed: DIVE HOLD 0.25 (stay with the place), FAR 2 (way counts squared), PASS 3.  Measure: `dives.py` (their buildings killed 9:00-14:00, metal): sw1 13.3k, ln4n 14.4k, ln2 8.1k, ln3 3.5k, ln4 1.2k, es1n 0.7k.  Expected ln5: over 8k.
- **ln5 (Blitz: won, 49.3k v 11.3k) and ln5n (NEEDS: won on phi, but 28.8k v 40.3k ground, 643 v 409 m/s, no dive at all).**  Their buildings killed 4.5k / 1.2k, not the 8k expected.  HOLD held the group to 59 buildings at 11,241 for 3.5 minutes and
  it never came: 119 units stood at 6,800-7,600.
- **Cause: a gather step nobody wrote as one.**  The next step was 900 on from the group's MEAN; Brutes stream in from home and are linked to it, so the mean stays in the middle and the front is ordered back.  40 that got into the base at 12:00 died alone.
- Principle: a stream has no centre; steer it by its head.
- Changed: LEAD_PART 0.33 (the step counts from the furthest third along the way), in `dive` and in `to`.  Expected (ln6): Brutes past x 8,400 within a minute of a dive, 8k+ of buildings killed by 14:00.
- #230 again: 1 of 80 and 1 of 75.  Since the change 13 of 292 enemy deaths within 8 s of a stun (before 8 of 318); 10 of them in one game.  Not what was asked for (8+ a game): next test is without strikes (Shurikens for raids only).
- **Correction: the "buildings killed" numbers above (dives.py) counted lab FRAMES at full price** (corvp / corap started and shot seconds later).  From the enemy tracker's own non-army losses, 9:00-14:00 (bk.py): sw1 11.4k, es1n 2.8k, ln2 5.3k, ln2n 4.6k,
  ln3 6.9k, ln3n 0.8k, ln4 4.7k, ln4n 7.7k, ln5 7.1k, ln5n 3.3k.
- **ln6n (NEEDS, LEAD_PART): won, ground 38.6k v 11.1k, 645 v 191 m/s; non-army losses 10.3k; two dives (11:45, 12:45), their income went DOWN 223 -> 191 after 12:00.**  Army trade about even (33.9k lost, 40.1k killed): the lead comes from production.
  Commander still alive.  Stuns: 0 of 102 enemy deaths, 24 Shurikens lost.
- **ln6 (Blitz, LEAD_PART): won, ground 54.5k v 45.4k, 898 v 604 m/s; non-army losses 11.5k.**  Both games pass the 8k expected.  Not passed: the front reaching the dive's target.  The 10:45 dive (31 units) was stopped at x 7,200-7,700 by Blitzes and called off at 11:25.
  17.1k v 7.3k at 10:00 became 33.4k v 34.7k at 13:00 (their income passed ours at 10:00-12:00) and at 14:00 our army stood on our own half.  Open: why a 2:1 army at 10:00 is only 31 units at the front (4.8k of 17k in the home quarter, 3.5k in the next).
- Stuns in ln6 + ln6n: 0 of 199 enemy deaths, 34 Shurikens lost.  With the 13 of 292 before: 13 of 491.

### #232 Are Shuriken strikes worth their price? (queued by #230, 2026-12-24)
- Test ns1 (Blitz) / ns1n (NEEDS): STRIKE off, STUN_FLOOR 30 -> 8 (raids still ask for what they need).  Before: 13 of 491 enemy deaths within 8 s of a stun, ~17 Shurikens lost a game before 10:00 (58 metal and 1,300 energy each).
- Expected if strikes are worth nothing: ground army and income at 10:00 equal or better (ln6 17.1k and 355 m/s, ln6n 13.2k and 289), fewer Shurikens lost, no more eco lost to raids (1.5k / 0 at 10:00).  If the ground army trades clearly worse to 10:00
  (ln6: 6.0k lost for 13.5k, ln6n 10.2k for 14.2k), the stuns did something the 8 s count does not see, and they come back.

### #233 Nano turrets eat an army that fights beside them (found in ln6, 2026-12-24)
- 11:30-12:30: 63 Brutes lost at x ~7,800 for ~41 Blitzes.  17 of them have a nano turret as killer and no nano died within 3 frames, so it is RECLAIM, not an explosion.  All games: 0-21 of 100-290 army units of ours a game; es1n: OUR nanos ate 91.
- Mechanic: reclaim takes buildTime / build power whatever the hp: Brute 3,900 / 200 = 19 s for one nano, 2 s for ten; Gator 11 s, Blitz 10 s, Banisher 150 s, Shiva 300 s.  Reach 400, more than a Brute's 350.  560 hp, 230 metal.  So a nest of nanos is the
  cheapest defence there is against T1, and near nothing against T2 / T3 units with a long build time (that is a reason to break bases with Banishers / Shivas, not Brutes).
- Raiders already keep out of nano circles and dives hit nanos first; the LINE (N >= 16) aimed at tanks only.  Changed: LINE.NANO = 4 guns per nano in range.
- Expected: `[EP] line: N of M shoot nanos` rows, and army units of ours eaten 21 -> under 10 in a Blitz game that reaches their base.
- **#232 result: strikes come BACK (ns1 Blitz, ns1n NEEDS; one game each).**  Without them: army trade to 10:00 5.7k lost for 9.1k (with: 6.0k for 13.5k) and 13.2k for 10.1k (with: 10.2k for 14.2k); enemy army deaths before 10:00 56 and 54 (with: 97 and 102); ground at 14:00
  33.8k v 36.3k and 31.0k v 40.3k, their non-army losses 3.9k and 1.1k (with: 11.5k and 10.3k).  Not noise-free (one game a side), but both games and every number point the same way, and the rule written before the run was this one.
- So "died within 8 s of a stun" is a bad measure of what they do.  Candidates for what it misses: the place it looks at is where the pack was SENT, not where it stunned; stunned units do not shoot (our side lives); the enemy's AA and attention go to them.  Judge air support by
  the ground trade with and without it.
- **#233 result (ln7 Blitz won 44.3k v 19.4k ground; ln7n NEEDS won 33.9k v 13.8k; one game each).**  Army units of ours eaten 21 -> 3 and 3 -> 1, but NOT shown to be the fix: at most 5 guns ever shot at nanos, the fights stood elsewhere.  Army deaths 134 for 442 and 112 for 357 (ln6: 150 for 351, ln6n 142 for 279).
  Their non-army losses only 6.5k and 3.1k (ln6 / ln6n 11.5k / 10.3k): a 2:1 army at 12:00-14:00 that does not go in.  Three dives each game, none broke the base: next question.

### #234 Brute and Banisher do not attack together (ln7 / ln7n, 2026-12-24)
- ln7 13:00: 77 Brutes (6.3k of them in the enemy's quarter), 12 Banishers (12.0k, 40% of the army) all on our half of the map.  They had one target from 10:25 to 13:37, an enemy nano turret pushed forward to (7039,6976), full hp in every look; their median stood 944-1,162 from it, range 800.
- Cause: skirmish.lua steps back from ANY armed ground enemy inside 0.85 x range: 1,452 steps back against 1,275 looks with one in range.  One Blitz (110 metal) turns 12k round; it is also twice as fast, so backing off gains nothing.
- Principle: kite what is your equal, walk over what is not.  The arena's "back off keeps 67-90%" was at EQUAL COST; it says nothing about 12k against one.
- Changed: WALK = 4 (enemies in range worth 4x less than the Banishers round it: no step back, on toward its place).
- Expected (ln8 / ln8n): median distance to their nearest building under 800 at 12:00-14:00, "walked on" rows, Banisher losses not above 1 in 4, non-army losses of theirs over 8k.
- **#234 result (ln8 Blitz won, ground 43.9k v 9.2k; ln8n NEEDS won, 34.4k v 23.6k; one game each).**  Median distance to their nearest building 688 / 786 (Blitz, 12:00 / 14:00) but 1,354 / 1,277 (NEEDS, 13:00 / 14:00); 1,233 and 426 looks walked on; no Banisher lost before 14:00 in either.  Army deaths 126 for 434 and
  187 for 296.  Their non-army losses 5.8k and 2.4k: NOT the 8k expected.  Half right: they come nearer against Blitz, not against NEEDS, and the bases still stand.  In ln8 at 13:00 five of eleven were on the first quarter of the way: new ones walk 100 s to the front.
- Next: 20:00 games, does a 4:1 lead at 14:00 end the game.

### #235 A won game that does not end (lk1w, WASP, 20:00, 2026-12-24)
- Won: ground 184.4k v 1.3k, their income 551 -> 189, but the commander outlived his army.  43k v 16k at 14:00, 73k v 10k at 17:00: the base took until 19:00.
- 18:37-20:08: 34-82 units "dived" at him, his hp read 100% at every look.  At 20:00 sixty Brutes stood 690-880 from him, all on one side: a queue behind him, not a ring.  He walks ~33 a second, a Brute 72.  They were put into rows of 14 at where he had been (the same place at 19:31 and 19:46) and
  turned to a line fight for every few Gators.
- Changed: DIVE.HUNT (8+ units within 1,500 of him: each straight at where he will be in 1.5 s, on its own bearing, 0.7 x its range short, shooting at nothing else).  Expected: `HUNT` rows with his hp falling, and a game that ends before 20:00.
- Open: 17:11-18:31 95-109 units worked on 1-2 lone buildings at 11,631,4,340 while ~290 stood elsewhere (HOLD keeps a place while a quarter of its worth stands: one lone fusion is all of it).  Nanos ate 54 of our 299 (18%).
- **lk1 (Blitz, 20:00): won on phi, not decisive.**  Ground 46k v 50k at 14:00, 63k v 105k at 18:00, 99k v 72k at 20:00; army units lost 445 for 2,419; their income 908 v our 655 at 14:00.  The same bot had them at 43.9k v 9.2k at 14:00 in ln8: the spread between two games is this large, so one pair proves little.
  The 9:00 fight was lost (22 units at x 7,900); no fault in the behaviour found.  That a 5:1 trade did not win ground: they make Blitzes as fast as we kill them, so only their nanos / labs end it.
- **#217 (first T3 lab far back), studied:** lk1 / lk1w: at x 1,056 / 1,040, 2,000 behind our start, 2 nanos in reach when placed; Shivas (45 a second) round the whole base, the first at the front ~19:45, 2:20 after it was made.  The place is scored on nanos in reach only, while 44 of our 140 nanos stood at x 3,600-4,000.
  Changed: T2_DIRECT option FWD = 4 (1,000 nearer to the middle of the map = 4 nanos).  Expected: the first corgant at x > 2,800, first Shiva at the front (x > 5,500) before 18:45.
- **lk3 (NEEDS): their COMMANDER killed at 14:35 by a Banisher, the first real end of a game of this round** (ground 46.8k v 5.2k at 14:00, their income falling 146 -> 114).  Not by HUNT (no row): by the Banishers walking on (#234).  He D-guns at 250, they shoot 800: the tool for him.
- **lk2w (WASP): won, 139.7k v 12.0k at 20:00, he lived; HUNT never ran.**  A dive at him asked for a body worth 250; it was worth 150-230 while the whole army was 60-140k.  Changed: COM_LEAD (army 3x theirs: a body of 120 will do, a sighting 90 s old will do, a building does not hold the dive) and
  skirmish COM (same lead: the first Banisher group goes for him).  Expected: `HUNT` / `first group at their commander` rows and him dead within 3 minutes of the first.
- #217: lk3's first T3 lab stood at x 3,344 (5 nanos in reach) instead of ~1,050; whether the Shivas came sooner is not seen (the game ended).
- **lk4w (WASP): their commander killed at 17:38 by HUNT** (91.1k v 0.6k ground at 17:00; in lk1w and lk2w he lived to 20:00).  Dives at him from 11:15 on; the first contact was 16:55, his hp 97% at 17:05 and 4% at 17:35: 40-69 units on him, 1-7 in range at a time (they queue behind him).
  15:48-16:13 up to 50 units stood on the place he had left: a sighting is now forgotten when 4 of ours stand within 400 of it and do not see him.

### #236 A lead over an enemy who can build it again is no lead (2026-12-24, lk4, status: testing)
- **State:** lk4 (Blitz): 40.8k v 10.0k army at 15:00, 43.5k v 36.0k at 17:00, on equal income (814 v 557, 1048 v 942).  We killed 238k for 77k in the whole game and only 0.2k of buildings 9:00-14:00.
- **What the bot did:** ECO_CUT AHEAD held the army at 25% from 12:50 to 17:30.  Made per minute 13:00-18:00: we 25-30% of the income, they 54-64%.  In lk4w the same rule was right: their income was 40-290 against our 550-1,278.
- **Principle:** the army lead counts in minutes of the enemy's production: 10k at 550 m/s and 60% army is half a minute.  Cut the army only when the enemy cannot rebuild it.
- **Change:** AHEAD `FOE_INC` 0.4 (income of their known mexes, [EM]; it read 540 v 557 real).  **Expected:** Blitz: army share of income 13-17:00 from 0.28 to 0.40+; WASP: the rule still comes on at ~12:00.

### #237 The army's budget lies unspent while the bands eat first (2026-12-24, lk5n, status: testing)
- **State:** lk5n (NEEDS): win on points, 271k killed for 104k, no building killed 9:00-14:00.  ECO_CUT allowed 45% from 13:18, the army got 16-28% of the income (theirs 64-76%).  Budget unspent: 7k at 13:52, 11.5k at 16:14, 29k at 17:14 (the full bucket, 20 s: more was lost).
- **Why:** metal stalled most of the time.  BAR feeds HIGH builders first: ~100 band nanos (BAND_HIGH, user: "only take them off high prio when the bot really needs to spend on army"), the labs and their nanos LOW: they had ~600 m/s of build power and got ~200.
- **Principle:** a share is not a decision until the build power behind it is served; a budget that is always full is a plan nobody carries out.
- **Change:** needs/urgent.lua `OWED`: over 10 s of unspent budget the labs on armed units and nanos on such units are HIGH too, until under 3 s; the bands stay HIGH.
- **Eco sim (3 seeds):** income at 14:00 1,098 [1007-1189] with, 1,146 [973-1255] without.  **Expected in a game:** army share of income 13-17:00 from 0.16-0.28 to ~0.40.
- **lk7n (NEEDS, FOE_INC + OWED):** 107k v 1.8k army at 20:00, their commander killed 19:54 by a Banisher (lk5n: 90k v 48k, alive).  Army share of income 11-14:00 0.34-0.46 (0.25-0.30 in lk5n); their buildings killed 9-14:00 4.5k (0.0k); our income at 14:00 727 (799).
  From 13:32 ECO_CUT AHEAD held the army at 16-30% again (their income 269 known v 676): right by its rule, and the end still took 6 minutes.
- **lk6 (Blitz, FOE_INC only): a DRAW.**  Army share 0.29-0.38 (theirs 0.44-0.65); 21k of our eco killed by Blitzes / Brutes 14-16:00.

### #238 One small T2 lab (2026-12-24, status: testing)
- **Fact (10:00-20:00, metal killed per metal lost, 5 games):** Banishers 5.0, 10.1, 18.3, 41.0, 13.5; Brutes 1.3, 0.9, 0.9, 1.1, 1.7.  The Brutes stand in front and take the shots, so the two are not independent.
- **State:** 3-8 Banishers at 13:00.  lk6: 400 build power helped the T2 vehicle lab 9:00-12:30, a Banisher every 47+ s; lk5n 1,600: one every 16-17 s (its full speed; the lab also makes radar vehicles, AA and cons).
- **Why:** NANOS = 16 only chooses the place.  The ring of nanos (t2_direct Ring) is built by the lab's OWN con; a lab built by a line con never got one.
- **Corrected on the way:** the tracker's `labs` row (0.11-0.22) is not the part of the build power used: it is measured against the fastest a lab can roll units out (metalbot_stats_tracker.lua, lab utilization).
- **Change:** T2_DIRECT `LINE_RING { N = 12 }` (line cons put the nanos, they guard the lab) and OWED `FIRST = { corban }` (that lab first in a stall).  **Expected:** 12+ Banishers at 13:00 against Blitz (3 in lk6, 10 in lk4).
- **lk8 (Blitz, FOE_INC + OWED + FIRST, no ring yet): an outright win, their commander dead before 18:00.**  56.8k v 7.3k army at 16:00, their buildings killed 9-14:00 30.9k (lk4 0.2k, lk6 1.8k).  One game; the Blitz games differ a lot from each other (their 9:00 army was 3.6k here, 5-9k in lk4 / lk6), so the early fights did part of it.
- **lk9 (Blitz, + LINE_RING): LOST on points** (41.7k v 54.9k at 20:00).  Our income 149 / 185 at 8 / 9:00 v 232 / 336; OWED was on from 4:10, the T2 lab took 107 s.  The other OWED games were normal there (37, 43 s), so the cause is not shown; OWED now starts with the first finished T2 lab (`AFTER`).
  13 nanos were in reach of the lab and 4-9 of them helped it (a Banisher every ~20 s): `LINE_RING.HELP` = 12 of the nanos in reach guard it while it builds a fighting unit.  Corhllt killed 37.3k for 2.5k lost.
- **lk10r (Rascal, + LINE_RING): an outright win at ~18:00**, 113k v 8.5k ground; 7 nanos put round the T2 lab by the line's cons; 23 Banishers at 15:00, 124k killed for 1k lost.
- **Blitz so far (20 min):** lk1 W points, lk4 W points, lk6 draw, lk8 W commander, lk9 L.  Not solved: decided by who wins the fights at 8-10:00.
- **lk12 (Blitz, the committed code 63c56bc): an outright win at ~17:30**, 40.7k v 10.0k ground at 13:00, 12 Banishers at 13:00 (expected 12+; 3 in lk6, 5 in lk8 / lk9), their non-army losses 24.1k 9-14:00.  Blitz's nanos ate 65 of our 228 dead: still open (#233).

### #239 What decides the Blitz games before 10:00? (2026-12-24, status: queued, a guess from 6 games)
- **Fact:** income at 10:00 us / them: wins by commander lk8 285 / 226, lk12 331 / 233; the others lk4 299 / 324, lk6 267 / 326, lk9 256 / 371, lk1 348 / 445.  Our own income does not separate them, THEIRS does.
- **Their constructors we killed by 9:00:** lk8 15 (+ 4.9k of eco), lk12 3; lk4 3, lk6 4, lk9 4, lk1 0.  **Their Brutes made 7:00-10:00:** lk8 10, lk12 7; lk4 29, lk6 10, lk9 37, lk1 20.
- **Guess, not shown:** a constructor killed early is worth far more than its metal (all it would have built); and the games where they go to Brutes early are the hard ones.  Six games, two wins: too few to call it.
- **To try:** early raiders and scouts take a constructor in reach before a wind or mex.  First look at what they shoot now when one is in reach.

### #240 Our big early lead stunned to death (2026-12-24, status: testing)
- **Game lk11 (Blitz, code 63c56bc; a points win, 105.7k v 69.1k at 20:00):** 9.9k v 1.6-2.9k army at 9:00 and nothing finished; 15.1k v 16.9k at 12:00.
- **State 9:00-11:00:** 24 of the 35 raiders lost in minute 9 and 34-35 of the 42 in minute 10 were STUNNED by their Shurikens (21-37 alive, 80 made 8-10:00) and then shot by a few Blitzes at point-blank.  In lk4 / lk6 / lk9
  part of the losses go the same way (8:00 10 of 25, 10:00 12 of 15, 10:00 11 of 41); where they hardly make Shurikens (lk8, lk7n) almost none do.
- **What the bot did:** fighters over the group (#202) are capped at 12, 4 free at 9:15 (12 alive), 12 at 9:45, 1 at 10:45; they die to enemy fighters as fast as they come.  No AA truck was with the raiders: the 3 made at 9:06 are the base's.
- **What kills aircraft (six Blitz games, ours; their air killed per one made):** flak truck corsent 4.1, AA truck cormist 3.2, light AA tower corrl 2.3, fighter 0.66.  Metal of air killed per metal made: cormist 1.2, corsent 0.5,
  fighter 0.5.  The trucks hardly ever die (10 of 37, all in one game).  Not a clean comparison: they stood at home, where the enemy comes to them, and fighters also buy vision and cover for our own Shurikens.
- **Change:** `fighter_screen` BODY `TRUCKS`: 2 AA trucks drive with the group from the first 100 metal of enemy air-to-ground known, +1 per 350, up to 8.  **Expected:** 2 there by ~8:30, stunned share of the 9-11:00 losses well under 77%.
  **Doubt:** speed 52 against the group's 72+: they may never catch up, or drive alone into their raiders.
- **ln13 (Blitz, TRUCKS): points win, 135.8k v 9.5k ground at 20:00**, income 2,221 / 1,763; 2-4 trucks within 700 of the group from 8:46 on.  Stunned: 1 of the 67 lost 9:00-11:00, but they had only 5-8 Shurikens alive then;
  18 of 79 at 12-14:00 (7-12 alive).  **ln13m (MASS): 7-8 of 8 trucks with the group late.**  Both games: cormist 28 made, 214 of their air killed (fighters 0.5 each).  They keep up; that they cut the stunning is not shown.

### #241 Raided at 8:00, the economy never grows again (2026-12-24, status: testing)
- **Game ln13m (MASS): LOST on points, 52.4k v 59.3k ground + 24k air.**  Our income 261 at 9:00 and 304 at 20:00; theirs 290 and 1,466.  Banishers traded 23 to 1 and kept us alive.  Their raid 8-10:00 killed 23 nanos, 17 mexes, 20 winds.
- **After it:** mexes 92 -> 105 and winds 133 -> 202 from 9:00 to 14:00 (lk12 143 -> 323, 210 -> 453); 3-5k metal in the bank unspent, energy stalled 40-87% of the time from 11:00.
- **Why:** 9 line builders at 10:00 (lk12: 27).  Air constructors alive 10 v 31.  Theirs shot 9 down 8-11:00, and new ones were refused: fighters-first (AIR_DENY) 70 s and 45 s, and for the rest CON_HOLD_VALUE: any ground raid worth
  800 near the eco stops new air constructors for as long as it lasts.  Hold rows: 13-15 in ln13m / lk11 / lk9, 1-5 in lk12 / lk7n / lk3 / ln13.  (Being raided also causes the rows: the count alone proves nothing.)
- **Principle (user, #219): cut eco for at most a minute.**  This hold had no end.  **Change:** `CON_HOLD_S` = 45: raids less than 60 s apart are one, its hold ends after 45 s.  **Expected:** 4+ air cons a minute 10-14:00 in a raided
  game (3, 2, 0, 3 here).
- **Seen, not studied:** "exploiter #5 .. #33" ordered 29 times in 10 s at one place (9:24-9:34); 15k metal went into T1 labs of the spine 10-12:00 while energy was short.
- **ln14m (MASS, CON_HOLD_S): points win, 77.5k v 28.8k ground at 20:00**, income 1,412 (304 in ln13m); no air con lost before 12:00.  They did not raid the base at 8-10:00 here and the cap fired once (12:30), so the change is
  NOT shown to be the cause.  Kept: it does no harm and is the user's one-minute rule.  **ln14c (CLOAK): their commander dead 17:00**, 54.3k v 5.1k, trucks there, not raided.

### #242 The only T2 lab blocked by a constructor nobody fed (2026-12-24, status: testing)
- **Fact:** the one T2 vehicle lab starts a T2 con at ~9:40.  In ln14m it sat there 85 s and in lk11 93 s, metal stalled 60-100% of that time; in ln13 and lk12 (less stalled) 20-30 s.  A Banisher was queued behind it both times: the next one
  came 11:22 and 12:08, against 10:14-10:33.  Radar trucks (15-20 s each, 2-3 of the first 7 units) sit in front of Banishers too.
- **Why:** #238's priority (OWED FIRST, nano HELP) only holds while the lab builds a FIGHTING unit; for a con the lab goes back to LOW and is fed last in a stall.
- **Principle:** in a lab that builds one thing at a time, whatever is in front of the unit you want is as urgent as that unit.
- **Change:** FIRST and HELP also for the T2 con and the radar truck.  **Expected:** T2 con to the next Banisher under 40 s, also when metal is short.
- **ln15 (Blitz): points win, 148.6k v 27.3k ground; ln15m (MASS): LOST, 39.3k v 95.2k.**  The change does what it says: ln15m T2 con 9:19, Banisher 9:30 (11 s), 9 Banishers started by 11:49; ln15 con 9:36, Banisher 10:13 (37 s).

### #220 closed: the vanishing lab frames are ours, on purpose (2026-12-24)
- `forward_crew.lua` FRAMES: the forward cons put corap / corvp / corlab frames down as cheap obstacles; they die or decay within 15 s (49 in ln13m, 6 in lk12).  My `spend.py` counted each at full price: "labs 26-36%" at 8-12:00 was
  mostly these.  Corrected; the lab shares quoted from it before today are too high.

### #243 Outmatched, and the vehicle labs half idle (2026-12-24, status: testing)
- **Game ln15m (MASS):** ground 4.1k v 6.6k at 7:00, 6.6k v 11.0k at 8:00, 8.4k v 16.6k at 9:00.  The bot knew (MATCH from 6:20).  Army got 23% of the metal made against the 40% it may have; 380-550 metal banked, hardly any metal stall 7:00-8:00;
  the vehicle labs at 0.22-0.57 of what their build power could do.
- **Why:** match_first's MIX keeps AHEAD + 1 = 3 Gators on order over ALL vehicle labs, whatever the gap is (the older branch ordered the whole gap).  With three labs that is one each and none waiting: a Gator takes ~2 s, orders go out
  every ~2 s, so each lab stands still between two.
- **Principle:** production is build power x the time it has something to build; a lab needs the next order before it ends the last one.
- **Change:** MIX `FILL` = 2 per vehicle lab while outmatched, before the T2 lab, and only while the army is under its 40%.  **Expected:** a third more vehicles in minute 7 when outmatched (41 in ln15m).
- **Both MASS losses (ln13m, ln15m) had them ahead at 7:00; the win (ln14m) had us ahead.**  They lose nothing early that we could point at: the first minutes against MASS are the next thing to study.
- **ln16n (NEEDS, FILL): their commander dead 16:39** (lk7n 19:54).  Vehicles made in minutes 6 / 7 / 8: 25 / 36 / 55 (other games 10-23 / 32-41 / 23-48); army at 80% of its allowance at 8:50.
- **ln16m (MASS, FILL): points win from behind**, 27.8k v 45.1k at 13:00, 76.8k v 30.0k at 20:00; 21 / 42 / 40 vehicles, 65% of the allowance at 9:20 (57% in ln15m).  They still made more (43 / 54 / 56), so the first minutes stay open.
  Banishers killed 175.8k for 7.0k lost: they turned it, not the Gators.
- **MASS tonight: L W L W** (ln13m, ln14m, ln15m, ln16m), code changed between games.  Seen in ln16m: 9 fusions started 12-14:00 while behind 28k v 45k; four (14.4k metal) were killed, with 100 winds.

### #244 The second vehicle lab waits for a builder (2026-12-24, status: testing)
- **Seen:** MASS opens with 3 vehicle labs by ~5:00 and no air lab until ~5:47: 4.7-6.4k of army made by 7:00, ours 2.6-3.9k (1 vehicle lab + 2 air labs).  Our second vehicle lab's frame went down at 5:12 / 5:21 in the two wins, 6:03 / 6:30 in the two losses.
- **Cause:** the spine orders it at 4:31-5:25 but has nobody to build it: the only vehicle lab makes Gators, no constructor, from ~4:12 to 5:30-5:50.  Wait over 11 games: 10-119 s, median 43.
- **Change (`SPINE_LEND`, macro_runtime; VECH only):** a spine lab job 3 s without a builder and no idle spine con -> the nearest ground line con builds it (more than 3 must be on the line, 3 loans at most, before 8:00); `BORROW` gives it a lane again.
- **Expected, written before the games:** wait under 15 s, second lab's frame at ~4:45-5:00, 20-30 s of one line con lost; more vehicles in minutes 6-8.
- **eco_sim (3 seeds):** seed 3: ordered 4:40, lent 4:44, an idle spine con has a lane again 4:52; income at 14:00 1,194 v 1,168 (no difference).  It also lends for the 6:02 air lab, from 1,200 away.  The sim has no raids, so its waits are short anyway.

### #245 A big lead drives round their base instead of into it (2026-12-24, status: testing)
- **Point:** lo1w (Wasp, code ca96d99): points win 153.1k v 43.9k, but 38.7k v 10.9k at 14:00 did not end it.  Same as the user's "how does it not win the game".
- **State:** 13:00-18:00 our army outside the home quarter grew 24k -> 69k and stood at x 4,900-7,700; almost nothing came within 900 of a lab or the commander (8,800, 6,300).  *Not* the cause: 25-30% of
  the army in our own quarter: that is new units being built or driving out (20k+ made a minute).
- **What it did:** the Gator / Brute group dived at the wind field behind their base (11,234, 5,749), round the whole base; the front unit died every few seconds and the rest drove on.
  The Banishers (9-20) stood before the near labs at (8,136, 5,832) by themselves.
- **Measured, ten games** (scratch `divepay.py`; "there" = buildings gone within 900 of the place, from the snapshots):
  | way to the place | dives | aimed at | gone there | Gators / Brutes lost |
  |---|---|---|---|---|
  | under 1,500 | 5 | 25.0k | 2.7k | 15.3k |
  | 1,500-2,500 | 5 | 12.9k | 2.9k | 29.1k |
  | 2,500-3,500 | 2 | 5.1k | 3.6k | 7.8k |
  | over 3,500 | 17 | 245.5k | 23.0k | 165.8k |
- **Why:** a place needs 3 to 1 of the group's own strength, and the Banishers standing next to it did not count: every near place failed, the far one passed.
- **Principle (candidate):** two arms that each judge a fight alone each find it too strong; strength is what can shoot *at that place*, whichever group it belongs to.
- **Change (gator_group DIVE, VECH only):** `MAXD` 3,000 (their commander excepted), `ALLY`: Banishers / Shivas / Tigers within 1,300 of the place or the body count.
- **Expected, written before the games:** no dive over 3,000; `guns there` above 0 in most dives after 12:00; more than half of what a dive aims at gone; more labs killed 12-16:00.  Risk: the group stays
  at the near edge and kills less eco.

### #246 The first spine cell is refused for a minute (2026-12-24, status: testing)
- **Seen:** lp1m (MASS): bank 501-521 from 4:00, the spine opens 4:49, both first cells "refused: threat", again 5:20, the second vehicle lab ordered 5:50, its frame 6:13.  Same in ln15m (4:24, 4:55; ordered 5:25).
  Two games of ten.  On our side at that moment: a handful of Grunts and scouts (score 179).
- **Cause:** VECH has `FIRST_THREAT_MIN` 1e9 since 2026-12-22 for exactly this, and it never worked: `mb.threats` publishes `g.score`, the intruder groups have no such field, and a missing score counts as a threat.
- **Fix:** unit_runtime publishes the group's ground / air metal as the score.  Only grid_recovery's ThreatNear reads it.
- **Expected:** no "refused: threat" before the second block; the second vehicle lab is ordered within a few seconds of "first block opens".
- **Lesson:** an option that names a field another module should publish needs one look at a real row; both checks (option known, module bound) passed for two days.
- **lo1r (RASCAL, ca96d99): weak points win** 75.2k v 69.6k ground, behind from 9:00 to 19:00 (8.4k v 13.3k; 22.1k v 53.0k at 16:00).  They put 40-70% of income into army, we 20-34%.  Banishers 16x, Brutes 1.6x (#219 stays the user's call).

### #247 The T2 air lab in a game we are losing (2026-12-24, status: testing)
- **lp1m (MASS, constructor loan): LOST**, commander dead ~16:30; 17.6k v 37.4k at 12:00.  Level to 9:00 (9.8k v 11.2k), then their income 322 / 405 / 518 v 239 / 281 / 328 (9 / 11 / 13:00) and
  85-107 vehicles a minute v 36-39.  MASS so far: L W L W L.  Banishers 13x, but only 3 by 11:00.
- **The loan (#244) itself:** lab job ordered 5:50, con lent 5:54, frame 6:13; next one 6:54 -> 6:58.  The order was the late part (#246).
- **What they buy that we do not** (five MASS games, by 6:00 17.7-18.8k of metal placed v 15.5-17.5k, incomes about level): 3 T1 labs v 1-2 + 2 air labs; 6-10:00 more mex / wind and nanos.
- **The T2 air lab (2.9k = 12 Brutes), twelve games:** army at that moment behind (lp1m, ln16m, ln15m, ln13m): first T2 con never / 149 s / 137 s / 7 min after; ahead (7 games): 45-60 s in five, 137 and 168 s in two.
  It came by the LATE rule (from 7:30 at 220 m/s instead of 350).
- **Principle:** an investment that pays back in minutes is only worth it if the minutes are there; behind, the same metal is the army that buys them.
- **Change (t2_direct `LATE.LEAD` 0.7, VECH only):** the LATE rule waits while our ground army is under 0.7 x their estimated one; 350 m/s still opens it.
- **Expected:** v MASS no coraap before ~10:30 when behind, 2-3k more army at 10-11:00; no change when ahead.
- **lq1m (MASS, #244 + #245 + #246, not yet #247): WON by game over at ~16:50**, 52.5k v 11.2k, from 7.7k v 11.3k at 9:00 and 8.8k v 16.0k at 10:00.  MASS: L W L W L W.
  #246: no refused cell, second lab ordered 4:43, con lent 4:47, stands 5:44 (6:53 in lp1m).  #245: six dives, all 552-1,910 away, 392-1,226 of guns there each time; in three of them 7.8k + 0.6k went for 5.0k aimed at
  (12 near dives before: 9.2k for 43k aimed at), Gators / Brutes lost 12.0k.  The T2 air lab came at ~9:00 while behind here too, so the win does not need #247.
- **lp1b (Blitz, #244 + #245): WON, commander dead after 18:39**, 114.1k v 1.7k at 18:00.  Thirteen dives measured, 8 of 13 within 2,000, all of them after 14:08.

### #248 The group does not count itself (2026-12-24, status: testing)
- **Point:** lp1b: 9.6k v 2.6k at 9:00, 14.6k v 4.6k at 10:00, first dive only at 14:08.
- **What it did 10:06-14:08:** 55-87 units went for one lone mex after another behind their base, gave each up as "defended (515 known, ours 209)", and stood off in between.
- **Cause:** "ours" counts units within 800 of the group's MIDDLE.  62 Brutes at 95% hp are worth ~700; it saw 215.  Counted share (median, 9:00 on, 30+ units):
  ln15 0.37, lp1m 0.38, lp1b 0.40, ln13 0.41, ln14c 0.46, lo1w 0.47, ln16m 0.58, ln14m 0.60, lq1m 0.67, lk11 0.72, ln15m 0.82, lo1r 0.86, ln16n 0.87, ln13m 0.98.  Low where we led most: the bigger
  the group the longer the chain, so a lead made it more timid.
- **Principle:** compare like with like: what they can bring to the place against what we can bring to the place.  What is in sight decides a fight, not where to go.
- **Change (gator_group `WHOLE_R` 1,400, VECH only):** the choice of a place (dive, target, hold off) counts every unit within 1,400 of the middle; a fight in sight stays at 800.
- **Expected:** first dive by ~10-11:00 when ahead 2x; "tries elsewhere" rows down by half; the commander killed before 15:00 v Blitz.  Risk: the front of the chain arrives alone and is beaten piecemeal
  (Brute ratio under 1.3 would show it; 1.6-1.7 now).
- **No result:** lr1w (WASP) and lr1m (MASS), both with #244-#247, were cut short at 10:26 and 6:20 of game time: the PC was in standby 08:56-10:29.  Only seen: #247 held the T2 air lab in lr1w from 8:10
  (4.9k v ~7.1k) to 9:32, when income reached 351; 14.4k v 7.4k ground at 10:00.

### #249 Metal in the bank and nobody to place it, 3:30-6:30 (2026-12-24, status: testing)
- **ls1m (MASS, all of #244-#248): LOST**, commander dead 14:56; 13.5k v 23.8k at 10:00, 22.0k v 42.0k at 13:00.  MASS: L W L W L W L.  Lost in the opening: income 90 v 126 at 6:00 and 180 v 285 at 8:00,
  15.5k v 27.4k of metal placed 6-8:00, next to no eco killed.  #248 says nothing here (always behind, no dive).
- **Builders alive** (us / them), scratch `open8.py`:
  | game | 3:00 | 4:30 | 5:30 | 6:30 | 8:00 | our bank at its highest, 3:30-6:30 |
  |---|---|---|---|---|---|---|
  | ls1m L | 3 / 5 | 5 / 8 | 6 / 11 | 11 / 15 | 18 / 28 | 795 |
  | lp1m L | 3 / 5 | 4 / 6 | 6 / 9 | 12 / 15 | 21 / 34 | 931 |
  | lq1m W | 3 / 5 | 4 / 5 | 5 / 12 | 14 / 22 | 31 / 33 | 576 |
- **Cause:** (1) one con per 5 units of the opening pack, bank or not; (2) once the first air lab stands (4:36-4:49) line cons may only come from it, and it is held 60-75 s and more for its first 11 aircraft:
  "all held for a moment" = no con ordered 4:19-5:59 in lq1m; (3) a con ordered in the vehicle lab waits behind urgent Gators (ordered 4:47, out 6:28 in lp1m).
- **Change (`CON_FLOAT` { BANK 250, PER 2 }, macro_runtime, VECH only):** the start stays at 3 cons (user); before 7:00, with 250 metal unspent, the vehicle lab makes the next con at once, reserved until it is started,
  also while the air labs are held.
- **eco_sim:** con #7 out 4:27 instead of 5:29 (seed 1); income at 8:00 237 v 232 (3 seeds, noise): the sim never floats as long as a real game does.
- **Expected v MASS:** 7+ cons at 5:00, bank under 400 from 4:00 to 6:30, income at 6:00 within 10% of theirs.  Cost: ~2 Gators later per con.

### #250 The forward cons: the pattern, no cap, and not walking into death (user 2026-12-24) -- `built, being tested`

- **User:** "They made all the twin guards very close to each other so they could all die to the same aoe and they blocked each others line of sight ... They can also add the pattern forward if it is
  safe ... they held the position well but stopped adding on things when they had plenty of time to, and they just walked into death for no reason"; "You can get rid of the 6 twin guard cap".
- **Cause (logs lq1m, lp1b, lo1w):** (1) `TWIN_MAX = 6`, and the move forward needs more than 3,400 to their base while the post already stood at ~3,000: from 11:52 to 18:18 only walls; (2) under attack a
  gun was placed 60 in front of where the CONS stood, not of the post: guns 16-32 apart, the crew ~400 past its own guns, all three dead there at 12:10-12:19; (3) nothing ever made them leave: the crew of
  lo1w rebuilt LLTs against an attack it could not hold and died at 9:18-9:28.
- **Change:** `line_transition/forward_pattern.lua` (`FORWARD_CREW.PATTERN`): rows 112 apart, guns 160 apart, every second row shifted by half, two walls ahead of each gun, all measured from the post; grows
  a row forward when that ground is safe, else wider; no building where an enemy can shoot; back 900 when what is near is worth 1.5 x ours; another crew (3 times) when the guns still stand.
- **Expected:** guns 100+ apart, guns still being added after 12:00, no con dead ahead of its guns.

### #251 Negotiators from the ground we hold (user 2026-12-24) -- `built, being tested`

- **User:** "no arbiters/Negotiator were ever made when there were building in range if they were standing near the static.  They could have killed some nanos and labs, to use the position we are holding".
- **Cause:** nothing asked for them: they are on the labs' blacklist and no system looked at what our guns' ground reaches.  A Negotiator shoots 1,310, a Twin Guard far less.
- **Change:** `bar_framework/siege.lua` (option `SIEGE`): the best spot beside our own guns, 3-6 Negotiators while 600+ of buildings (labs and nanos x 3) are in range and the ground is ours.
- **Expected:** a spot found once the post is within ~1,400 of their buildings; nanos and labs dead from it; few Negotiators lost.

### #252 One shared picture for every system that fights (user 2026-12-24) -- `built, being tested`

- **User:** "There is a system that is there to help share information between systems and do shared decision making.  That was part of the problems you were having before ... make sure that in the future when
  new things get added on they say what they are doing and there is a shared decision making process."
- **Change:** the branch's `war_state.lua` merged and on in VECH.  Announce themselves: Gators' group and packs, scouts / plays, Shurikens, Banishers, the Brutes' fronts, bomber pairs, the bomber wave,
  Wasps, the forward crew, the Negotiators, the Tigers (click_army).  Ask it: Gators (who is beside us; where the Shurikens go in), Shurikens and the bomber wave (where the ground goes in), Banishers and Brutes
  (guns and others beside them), the crew and the Negotiators (is this ground ours).  The rule is in CLAUDE.md and `tests/check_war_state.py` fails on a new module that breaks it.
- **Expected:** `together` in the [WAR] rows above 30% in the fights of the first 13 minutes; no fewer attacks.

### #253 Two Pounders ahead of the forward cons (user 2026-12-24) -- `built, being tested`

- **User:** "it would be good to make two pounders then the 3 cons.  The two pounders can protect the cons as they go forward and help get started.  Have the pounders walk forward before the cons since they
  are slower the cons can catch up while the pounders make space."
- **Numbers:** a Pounder walks 40, a construction vehicle 51 elmos a second; 220 metal each.  Built first in the same lab they get ~10-15 s of start.
- **Change:** `FORWARD_CREW.ESCORT` (orders them, the only Pounders the ban lets through) + `forward_guard.lua`: straight to where the post will be, then in front of the front guns, back with the crew when it goes back.
- **Expected:** the post begun without a con lost; fewer stops on the way; the first gun not later than 30 s after the post is reached.
- **Results so far:** lu1b (Blitz, before the escort): won 16:40, all 3 cons alive to the end, 13 guns 160 apart.  lu1m (MASS): lost at ~15:00 (22k v 32k of metal placed from 6:00 to 8:00); the crew went back 900 and
  was run down there -> it now keeps going back while it is followed.

### #254 Greed while the map is ours (user 2026-12-24) -- `built, being tested`

- **User:** "it needs to be better at finding spots to greed and knowing when making units can make progress.  I did not see many things that jumped out to me where it could have gotten damage done, but it was
  fighting on the enemy side so it would always have more time to rush units if needed.  Try adding a little bit more greed with the map control."
- **The mechanic:** the distance between their army and our base is time.  An army that stands on their side does two jobs: it keeps their units from coming, and it tells us when they do.  Units made while
  nothing can come and nothing can be broken into are metal that does not grow; the same metal in cons and mexes is back in about a minute.
- **What the bot did (lu1b, lu1m, lu2n):** unit orders paused only for slow enemy units (`SLOW`, 0-9 s in these games), the eco beat of the army share (`ECO_CUT.BEAT`, from 7:00) never fired in the three games;
  lu1m at 7:46 had 5.4k of army v 2.8k known and still put 7.4k more into army in a minute while its income was 229 v ~340.
- **Change:** `map_control.lua` (`mb.mapControl`: control, progress, greed; `[MC]` rows) and `MATCH_FIRST.GREED`: 40 s without unit orders and with 2 more cons, 20 s of units, repeated while it holds, until 14:00.
- **eco_sim (no enemy, so the most it can give):** income at 8:00 292 v 246 (4 seeds).
- **Expected v MASS:** 60-150 s of greed before 9:00, income at 8:00 at least 85% of theirs (was 75%), no raid that reaches the base in those seconds unmet.  If the army at 9:00 is under 0.6 x theirs it is too much.

### #255 Far ahead and not finishing: the lead went into more economy (2026-12-24, game lu3m v MASS) -- `built, to be tested`

- 129k of army v 22k at 20:00, income 2760 v 578, their base standing.  From 14:03 `ECO_CUT.AHEAD` held the army at 25% (19-33% real) while they put 60-70% of theirs into units: 21-27k a minute each side, a line that
  hardly moved.  Greed pays while the enemy cannot be broken; once the income is twice theirs and past ~1,000 the same rule gives the game away.
- **Change:** `AHEAD.INC_MAX = 1000`: above it the army share is the normal one (at most 45% for longer than a minute).
- **Also seen:** the Banishers stand in 3-4 groups of 6 at buildings of the middle (6100-7700), "together" 40-60%: with 60k more army they should be one line forward.  Look at it once the share is fixed.
- **Negotiators (#251):** six killed 41.0k metal without a loss from 12:11 on (air labs 19.5k, vehicle labs 9.7k, nanos 5.3k).  Confirmed.

### #256 A won game is not finished because every group works on the nearest building (2026-12-24, game lu4b v Blitz) -- `built, to be tested`

- Ground army 53k v 4k at 16:00 and 106k v 2k at 19:00, won only on points at 20:00.  Their income went on growing (1131 at 16:00, 1355 at 18:00): the metal was there, the units were not, so each minute left to them was a new army.
- **What the groups did:** Banisher groups go for the building nearest to them (the rim), the Gator / Brute body changed its place every 10-20 s by "worth / way squared", which also means near, and the groups behind it
  walked to the body first.  45k of 133k stood in our own quarter at 20:00.  Their base (labs' nanos, ~90 mexes, commander with 0-1 guards) had nothing in front of it.
- **Principle:** near targets are right while a way back matters.  Once nothing can punish a unit, what counts is how much build power and income falls per minute, so the groups should be spread over the whole base at once.
- **Change:** `finish.lua` (option `FINISH`, `[FIN]` rows): on at 4 x their estimated army and 15k of ground army; every group gets a place of its own by worth over the way, labs / nanos / commander first, straight from where it stands.
- **Expected:** v Blitz the game ends on their commander or with their income under 200 within 3 minutes of the first `[FIN]` row.  If groups die one by one at the base's guns K is too low.

### #257 T1 eco first, then army: 25% until the bands are full (user 2026-12-24) -- `built, to be tested`

- User: "Have the cap keep army spending at 25% till full t1.  T1 eco will almost always pay off ... t2 takes 3x longer ... build t1 eco as fast as allowed but put more in army when in t2."
- **Before:** the share was a matter of the clock and of threats; lu4b spent 25% of its metal on army at 6-8, 46% at 10-12, 41% at 12-14, while the T1 bands filled only at 13:06.
- **Change:** `ECO_CUT.T1_ECO`: 25% at most while over a quarter of the band cells are free (an attack that calls for more still gets its one minute), then 50-60% and none of the eco cuts; the opening's mix and the T2 labs'
  army follow the same two numbers.
- **eco_sim (no enemy):** income at 10:00 502 v 470, at 12:00 916 v 882, at 14:00 1368 v 1462 (4 seeds each, ranges overlap): no difference, since without an enemy the share is low anyway.
- **Expected in games:** army 20-30% of the metal at 8-12 (was 25-46%), bands full before 12:00.  Risk: the army at 10:00 against bots that spend 35-50% there; under 0.6 x theirs is too little.
- **First game (lu7m v MASS, 2026-12-24): lost on points at 20:00** (82.8k v 92.2k army, income 1217 v 1786).  The cap did not hold: army 40% of the metal at 8-10, 42% at 10-12, 46% at 12-14.  Orders outside the share
  (the opening's mix and matching are `budget = false`; the T2 labs' own build power) are not touched by it.  The bands were full only at 15:05, 7.1k of eco was lost between 8:00 and 10:00.  So this game says nothing yet
  about whether 25% is right; first the cap has to bind.

### #258 Build power in use falls to ~50% from 9:00 on: more nanos than the income can feed (user 2026-12-24) -- `studied, no change made yet`

- User: "At 11:15 we are at ~50% build power in use and have 30k in nanos ... where are the idle nanos and why are they being built."  Two replays read with a probe (each builder's `GetUnitCurrentBuildPower` every 10 s): lu5m v MASS,
  lu4b v Blitz.
- **Use:** nanos 70-85% until 8:00; at 11:00-13:00 42-48% v MASS and 63-75% v Blitz.  In whole nanos unused at 12:00: 60 of 108 and 24 of 101; at 13:00 80 of 138 and 38 of 131 (230 metal + 3200 energy each).
- **Not stranded:** they are unused everywhere at about the same rate (11:00 v MASS: 35-72% in almost every 600 x 600 cell), and only 5-18% (MASS) and 14-25% (Blitz) of them had no target at 11:00-14:00.  They share a metal bank of 0-70.  Carrying them does not
  help then: a nano added to a job only takes metal from another job.  Carrying helps for the 5-25% with nothing to do, and when T2 needs them where T1 is finished.
- **Two different shortages.**  v MASS 8:00-10:30: 5,000 metal banked with 7-18% energy.  Energy held everything up, the bank looked like "metal to spend", and more nanos were ordered (they cost 3200 energy each).  From 11:00: metal empty, energy
  81-97% full.
- **Who orders them (10:00-14:00, 93 v MASS / 116 v Blitz):** the T2 areas (20 of their own each, no look at the bank) 49 / 55, the lab spine 43 / 39, the bands' budget (it does look) 1 / 22.  About 6 in 10 were begun with the metal bank empty.
- **What they gave:** a new nano ran at 34-35% (MASS) and 50-52% (Blitz) in its first two minutes.  In 91-100% of the cases two nanos or more within 1500 were under 50%.
- **Reclaim** by our builders was 4-55 m/s of 430-930: not the main reason.
- **Metal per second one nano spends (200 BP, no stall):** wind 5.1, T1 mex 5.4, Shiva 6.3, Banisher 6.7, moho 8.5, nano 8.7, Incisor 10.4, Brute 12.1, fusion 12.2, labs 18-24.  T2 army needs twice the build power of Brutes; the T1 bands need the most.
- **Principle:** build power is worth its price only while a resource is left over that it can spend.  With both banks looked at (the scarcer one decides) the question "carry or build" comes third: first is anything short of build power, then is
  one in reach, then is one to carry.

**Results after #256-#258 (2026-12-24 evening):**
- #256 finish: lu8n v NEEDS won outright at ~12:30, 45 s after the first `[FIN]` row (20k v 4k).  lu6b v Blitz: on at 18:55 only (60k v an estimated 13.6k), 116.6k v 4.3k at 20:00 and not over.  One quick win, one too late to tell.
- #257 cap: the T1 labs' match orders sit outside the labs' budget and went on after the T2 lab stood, however much was spent (lu7m: ground army 29-37% of all metal by the opening's own count).  `MIX.SHARE_HOLD`: they stop while the
  army is over its part; outmatched they get 60 s more.  Being tested (lu9m, lu9w).
- Also seen in lu7m: after T1 was full the army wanted 50% and got 25-32% although the T2 labs had the nanos first.  The T2 labs' own speed was the limit there, not the share.
- Plays off in VECH (user 2026-12-24): `STRAT_BP` (the pad, its 20 nanos, the eco ferry with it) and unit_controller `PLAYS` (the timed raids).  The code stays.  eco_sim, 4 seeds, plays on -> off: 12:00 892 -> 964, 14:00 1414 -> 1402,
  16:00 2014 -> 2090: no difference.

### #259 After T1 is full the army's share is allowed but not spent (2026-12-24, lu9w v Wasp) -- `built, to be tested`

- Won outright at ~17:20 (77.8k v 10.1k at 16:00) with the cap binding: ground army 22-26% of the metal to 11:37, T1 full at 11:37 (15:05 the game before).
- Then 50-60% was allowed and 16-28% spent, 10-28k of budget unspent.  At 18 Banishers the Shiva phase stops the T2 vehicle labs' orders, but the first gantry stood at 15:42: 28-37 nanos per lab with nothing to build (this is also part of the idle
  build power of #258).  Tigers filled in only while metal was banked, and the economy never lets it bank.
- **Principle:** a switch to a new unit is over when the new lab works, not when it is decided; until then the old labs go on.
- **Change:** `SHIVA.FILL_OWED = 10`: Tigers too while T1 is full and over 10 s of the army's part is unspent.
- **Expected:** army 40-55% of the metal from T1 full on, T2 vehicle labs never idle for a minute.

### #260 Negotiator overkill: the waste is missiles at half-dead units, not two on one building (user 2026-12-24) -- `changed, result open`

- Probe on lu5m (v MASS, 11:55-14:26, before the change), 36 missiles of 1,700 damage, 8 s in the air, 15 s reload: 25 at units, 13 of those with under 150 health left; 7 of 36 at something already covered, three of them on one nano being built.
- **Change:** missiles in the air count (`FLY_S = 9`), and they fire only at buildings.
- lu9m (v MASS, with it): 29 shots, 7.8k killed for 11.4k lost, against 41.0k / 0 (lu3m) and 23.1k / 8.8k (lu5m).  Not shown to be the change: the spot was at x 5,500-6,000 with 1-11 buildings in range, and seven were overrun there at
  16:59-17:14.  They stood in front of a line that was falling back.  Open: they should leave when the line does, not when the enemy's worth passes ours.

**lu9m v MASS as a whole:** draw on points (127k v 63k army, income 1,735 v 2,848).  The cap held (ground army 32-37% after T1 full, 24-38% before).  Ground even at 11:00-13:00, ahead from 14:00, and the front still never passed the middle:
at 16:00-20:00 50-60% of our ground army stood in our own first two quarters while their income doubled ours.  The lead was not used (#256 needs 4 x; here it was 2-3 x).

### #261 User's game v BARb, 11k metal banked about 9:30 (user 2026-12-24: "What caused that") -- `cause found, not changed`

- Log: `barb1` (CORE_v5_HUMAN, 12:29 long, commander hunted at the end).  Bank 0.7k at 7:00, 5.1k at 8:00, 7.7k at 9:00, 9.5k at 10:00 (user: up to 11k), 0 at 11:00.  Income 277 / 496 / 677 / 660 at 7:00-10:00
  against 180-240 / 240-370 / 390-510 / 420-500 in our test games, which banked at most 2.2k.
- **1. The army orders were off for 195 of 235 s, 6:26-10:21.**  match_first SLOW (30 s when they build slow units or towers) and GREED (40 s while the map is ours) ran back to back: BARb makes both and never pressed.
  Neither looks at the bank.  By 9:21 the army had 8% of the metal made (cap 25%), 15.4k of its part unspent: more than the whole bank.
- **2. The economy could not take the rest.**  26 band builders from 8:00 on while income went 496 -> 677; 38-56 nanos idle (GL rows) with energy full until about 9:00 -- nothing in reach to build.
- **3. T2 came late for that bank.**  First T2 vehicle lab due 8:14 at 6.3k banked, stood 8:50; five more T2 labs asked for 9:21-9:33.
- **4. From 9:22 energy was the limit** (0.7-2.8k of 17-25k until about 10:30): the T2 orders all came at once, so the last 2-3k of the bank waited for energy, until the first fusions.
- **What better looks like:** greed means more eco, not a bank.  A pause of army orders that the economy cannot use is waste.  Candidate: PAUSE / GREED only while the bank is under some 5 s of income (as `S.push` for the T2 lab already does),
  and the T2 lab due from the bank, not only at 7k of army spent.
- **User's answer (2026-12-24):** "The greed was good, it just needs to be able to spend": the greed rules stay; a mex gets a higher bar while metal floats, and the eco choice weighs each bank by its own income.

### #262 First T2 con built a mex, not a fusion, at 9:16 with 15 s of metal and 2 s of energy banked (user 2026-12-24) -- `changed`

- **What happened.** The area had 4 fusions planned (metal 1.37, energy 0.68 of what the builders pull).  At 7:10 band_t2's REORDER had decided "energy full, metal short" (energy over 70% of STORAGE) and that stayed
  until energy fell under 15% of storage, at 9:22, so the fusions of the first area went behind its nine mohos.
- **Why the rule was wrong.** Energy storage holds 1-3 s of income, metal storage far more.  "70% full" says nothing about how long a bank lasts; bank / income does.
- **Principle.** Compare banks in seconds of income: the one that runs out first is what to build.
- **Change.** REORDER.RUNOUT 1.5 (fusions first once the metal bank lasts 1.5 x the energy bank and over 3 s; last only while energy lasts longer), BAND_T2.FLOAT and LINE_WIND_FLOAT (over 5 s of metal income banked, both
  banks count over 20 s: wind / fusion instead of a mex).
- **Expected:** income level to 12:00, higher after.  **eco_sim, 4 seeds:** 14:00 1,303 -> 1,477 m/s on average, up on all four; 8:00-12:00 about level.  Real game ec1m (MASS, 20 min): the first T2 area's 4 fusions went first; income 2,580 v 76 at 20:00, their commander killed 19:52 (their income led to 13:00: 700 v 634).
- **Real games on the deployed version (CORE_v5_HUMAN, one each):** Wasp 14 min won, Blitz 16 min LOST (income 274 v 594 at 12:00), Blitz again 15 min won (475 v 247 at 12:00; 1,032 v 586 at 15:00).  0 Lua errors in all three.
  Same settings, opposite results against Blitz: the early fights (first Gators dead at 5:18, 22 constructors lost) decide it more than this change does.  Three games do not show what the change is worth.

### #263 How the user's Gators and Brutes beat the bot's in the same game (user v Blitz, 2026-12-24 20:37; "it seems flipy ... not getting as much value as they can") -- `studied, not changed`

- **Method.** play_bot.py game, CORE_v5 with the user taking units over.  Replay packets split the user's clicks (COMMAND) from the bot's orders (AICOMMAND); unit_micro_log.lua gives positions, kills (X rows, new) and
  shots.  "In contact" = an armed enemy within range + 200.  Only up to 12:30: the Blitz bot's order delay grew from 3 frames to 97 at 13:00 and 858 at 15:00 (both engines sat on one CPU core; play_bot.py fixed).
- **Gators, about 10 contact-minutes each:** user killed 2.2k metal for 0.6k lost (5 Gators), bot 2.1k for 1.9k (16).  Same killing, a third of the losses.  Median distance to the nearest enemy 241 (just outside the 230
  range) v 193; in range 45% v 64% of the time.
- **Brutes, 35 and 25 contact-minutes:** user 12.0k for 8.7k, bot 4.0k for 5.9k.  Median distance 119 v 291 at range 350, in range 92% v 64%, 37 v 24 shots a minute.  The opposite of the Gators: driven right in.
- **Flipping:** move orders that turn the last one round within 3 s: bot's Gators 3.1 a contact-minute, user's 0.5; real U-turns 1.24 v 0.32.  Worst 8:30-8:40 and 7:30-7:40.
- **Likely cause at 8:30 (not proven):** early_pair KeepOff SLIDE: a goal beyond a Pounder's circle becomes a point 0.6 rad along the circle; with the goal less than 1.6 rad round, the side is picked again every step, and the
  LINE slot (the goal) moves as columns and nearest enemies change -> 300 one way, 330 the other, 0.2 s apart.  At 7:30: a Gator jammed among our own buildings with orders of 2-60 elmos.
- **Caveats:** one game, small counts for Gators; the user picked which fights to take over; kills only (no damage credit).

#### #263 addendum: Shurikens and fighters in the same game (2026-12-24, to 12:30; user: "I think the main gains I had was really with shuriken and figs but not sure")
One game. "User" = the last order on the unit was a person's click; a stun belongs to whoever held the nearest Shuriken (within 450). Kills count only
those by Gators, Brutes and fighters (Banishers and the rest were not tracked).

| | user | bot |
|---|---|---|
| separate stuns / metal stunned | 61 / 8,682 | 19 / 3,088 |
| of them with a Gator or Brute within 500 | 45 (74%) | 3 (16%) |
| killed before the stun wore off | 41 / 5,540 metal | 1 / 110 metal |
| stunned metal-seconds | 64k | 70k |
| fighters: kills / own losses (metal) | 3,696 / 4,225 | 726 / 511 |

- Stun time was about equal; the follow-up was not. The bot's Shurikens kept units stunned (10:30) where no Gator / Brute was near.
- The user's fighters killed 34 Shurikens and 28 Finches, and cost more than they killed. ~44 of the 49 fighters lost have no killer in the log (cause unknown).
- To try: ground and Shurikens pick the same target. Measure: share of stuns with our ground within 500, and share killed before it wears off.

### #264 When to stop caring about trades and just kill things (user 2026-12-24, after the second game v Blitz) -- `parked: user "I think it is mostly fine it is a safer way to play"`
"the bot does not know when to just send it. It doesn't know when it needs to stop careing about trading well and just killing enemy value"
- **Game:** `2026-12-25_05-22-36-095` (user's own; CORE_v5 + the user v CORE_T1G_BLITZ), won on a commander kill at ~16:35. No order lag (median 3-6 frames all game).
- **State (our ground army v the bot's estimate of theirs):** 9:22 13.5k v 6.6k; 11:48 21.8k v 10.0k; 13:28 39.6k v 11.9k; 14:02 49.8k v 13.8k; 16:40 100k v 1.1k.
- **Decision:** FINISH (every group at its own place) came on at 14:10, at 4 x their army. Before it 8 dives, by the "body" only (14-41 Gators / Brutes), one place at a time;
  three of the four from 11:48 to 13:28 were over in 3 to 21 s.
- **Code:** `gator_group` DiveAt and `finish.lua` ask "are we K x stronger there / overall?". Nothing asks "what can we afford to lose, and what do we kill for it?".
- **Idea (not built):** a loss budget = our army - what holds theirs + what we build on the way. A place is worth it when what dies there is worth more than the expected loss and the loss fits
  the budget. Grows by itself with the lead, so no single 4 x switch. #263 and #208 are the same family.
- **Caveat:** the user held part of the army, so not every quiet minute is the bot's.

### #265 Few Shurikens in the user's second Blitz game ("I was not given any shuriken or units ... just want to know what happened") -- `studied, not changed`
Playbacks of both games (unit finished / destroyed). Game 1 = `04-37-08-590`, game 2 = `05-22-36-095`.
- Shurikens finished to 13:00: 74 v 40; alive with the wing at 10:30 / 12:30: 35 / 43 v 4 / 6. The bot was short 18-27 of what it wanted from 8:00 to 13:00.
- T1 air labs finished by 7:30: 4 v 2. Game 2: three more sites (6:57, 8:19, 8:47) went away unfinished, none by the enemy; one of the two labs was reclaimed by our nanos at 10:24
  while a T2 vehicle lab job had "1 lab to eat". It wanted 5-6 and got no new one until 13:30. Fighters went ahead of Shurikens in the queue.
- Metal finished 9:00-13:00: eco 52k (34%) v 92k (48%), army 69k (45%) v 56k (29%). At 9:00 3.3k metal lay in the bank.
- To look at if picked up: why air lab sites are dropped, and the T2 job eating an air lab while air labs are short.

### #266 The user's three games: what their control added, and what it showed about v5 (user 2026-12-24) -- `studied; three fixes in, stun follow-up open`
Games (user's own replays): 1 `04-37-08-590` and 2 `05-22-36-095` = user + v5 v the Blitz bot (won); 3 `06-18-46-638` = user + Blitz v the v5 bot (lost ~16:05). Playbacks with a full-game
recorder. Three games, different opponents: strong hints, not proof.
- **Metal used at 13:00:** v5 247k / 276k / 201k; Blitz 158k / 156k (bot) / 215k (user, but that Blitz also had newer eco rules). In game 3 v5 was slightly ahead 6:00-11:00, the user from ~12:00.
- **T1 eco full (v5):** 12:01 / 10:37 / 13:45. v5 did NOT build more army in game 3 than in 1 and 2 (the "80%" in the FSM rows is what was asked for, not what was built).
- **The raids of game 3 were defended well (user agrees):** the user's units killed ~20k to 13:00 for ~46k lost.
- **User v bot micro:** see #263: stuns followed up 74% v 16% (41 kills v 1), Brutes driven in to ~119 v ~291, Gators at the edge of range with a sixth of the reversals.
- **Commander, 13:16-13:40:** 750-850 from up to five Banishers (range 800), full health, on radar all the time, in sight only for moments. `shot_share` asks for a health; radar gives none; he was left out.
- **Over-chasing, 5:36-6:36:** eight Gators 260-470 behind two hurt ones, same speed, range 230. The "can it catch them" check was only for home guards, not for the Gator groups.
- **Start / stop:** all of them stood still 5:41-5:44 and again ~5:53. Likely (not proven) the switch from "fight" to "join the main group" when the runaways left the group's view.
- **Constructors:** con #9 at the back of the lab's queue 5:05 -> out 6:47; 8 cons at 6:00 v 11-12. None had been killed by then.
- **Open:** ground units killing what Shurikens stun (JOIN_STRIKE exists; measure it again), Brutes closing in.

### #267 Shurikens: always bring follow-up (user 2026-12-25) -- `changed, six games`
> "There is not point having the shuriken stun units that are further than the army can reach. That does not apply for raids or the open feild as much ... you just always want to bring follow up on shuriken stuns." / "have 1 air scout follow the shuriken once there are 10 or so"
- **Before (4 games, 424 stuns):** 42% had none of our guns within 7 s, 47% died while stunned, 92% were on our own third.  A raid pack had no "is our ground near" test at all, and once in it re-centred on whatever stood within 1000: one unit further each time, up the reinforcement line to the lab.
- **Change 1, `FOLLOW_UP`:** a target counts only if our ground or static guns can have it in range in 2.5 s (strike) / 4 s (raid), half as long again once it is stunned; a raider near the eco always counts.
- **Change 2, `SCOUT_MIN = 10`:** the wing orders its own Finch.  The scout wave used to take every one ("scout no" in every earlier game).
- **Change 3, `ESC_STAND = 1.5`:** most packs that ran, ran from ONE fighter with 3-16 of ours along.  They stay when 1.5 of our fighters within 2000 stand against each of theirs.  First try (only the wing's own escort, within 1200) missed: 68 of 73 runs had 1.5 x theirs within 2200.
- **After:**

| games | stuns | nobody within 7 s | killed while stunned | kills a game | Shurikens lost by 14:00 |
|---|---|---|---|---|---|
| before (trl1, trl3, trl4, + 1) | 424 | 42% | 47% | ~50 | 0-19 |
| fu1 (1 + 2) | 188 | 15% | 76% | 71 | 0, 16 |
| fu2 (+ 3, first try) | 235 | 25% | 74% | 87 | 14, 18 |
| fu3 (+ 3, all fighters) | 216 | 4% | 62% | 67 | 30, 12 |

- fu3: 131 of 216 stuns on their side of the map (8% past our third before).  There 47% die: the open part.  Six of six won, all v the Blitz bots, so no evidence yet against others.
- **Principle:** a stun is worth what kills the unit before it wakes.  Ask "who shoots it, and when" before "what can I reach".
- **Open:** on their side the ground needs to close in on what is stunned; one game lost 30 Shurikens (17 to fighters, 10 to Flashes).

### #268 Build power in use up to ~70% (user 2026-12-25) -- `studied: spine nanos cut, the rest is worth ~2.5% of the metal`
> "It is at 55% later in the game right now and that means that half the nanos that get built are not strictly needed so that metal theorticly could have gone into eco or army. ... Transporting around nanos that do exist and building more nanos as needed. ... it is better to over build and spend all the metal than under build and float. Just try and get some improvements there."
- **Judge it on:** BAR's own "build power in use" graph, late game, 55% -> ~70%, with the bank no higher than before (a float is worse than idle nanos).
- **Measure:** the tracker's eco row has `bp_use`, `nano_use`, `nano_notgt` (no target at all), sampled every 3 s, both teams.  Ours in real games: 60-72% to 11:00, 50-60% after 12:00.
- **Tried, taken out: a general brake** (no new nanos while those standing work under 70%).  Real game: use did not rise (the spine had ~114 nanos approved already).  eco_sim, 9 seeds: mean income at 20:00 -13%.
- **Found:** the spine sized its nanos by army share x income.  From ~13:00, three games: 3-6 labs, 60-170 nanos, 10-14 of 13-18 blocks with no lab.
- **Change, `NANO_LABS`** (slot_spine): 8 / 20 / 50 nanos per T1 / T2 / T3 lab + 8; no limit while metal floats.  eco_sim, 9 seeds: income at 20:00 up in 8 of 9 (median 4,081 -> 4,317), 12% less metal in nanos.  Real game (one each way): spine
  nanos approved at 15:14 131 -> 85, **use not shown to rise** (55-60% at 12-16 min in both).
- T2 areas with 10 nanos in place of 20: late income falls (3,274 at 20:00); 15: no clear difference.  Left at 20.
- **Next:** nanos with nothing in reach (10-20% of them in real games, the largest single loss in one eco_sim seed looked at).  `eco_ferry.lua` carries such nanos to T2 areas and went off with the plays: run it alone.  Then the swings between metal
  and energy shortage (energy empty for over half a minute at 9:00, 12:00, 16:00 with 1-12k metal banked, game bp0).
- **2026-12-25, the T2 areas' pace and the ferry:**
  - Real games bp0, nlr0, nlr1: from ~11:00 metal is the limit in most minutes while energy banks (25k-190k); 9-19 T2 areas are open at once, most of them short of nanos.
  - Expected: fewer areas at once = each done sooner, fewer nanos, income level or up. **Wrong.** eco_sim, 9 seeds, median income at 20:00 by FLOOR.PER / FULL.PER: 125 / 100 (now) 4,317; 180 / 150 3,036; 250 / 200 2,136. The number of open areas is the eco's claim on the metal against the army.
  - Faster, 90 / 75: 16:00 1,996 -> 2,222, 18:00 2,929 -> 3,281, 20:00 4,317 -> 4,555 (5 of 9 seeds up), army spent by 16:00 133k -> 115k. Not adopted: the user wants more army once on T2 (2026-12-24).
  - Ferry without the plays: no free transport, 0-5 idle nanos out of reach of an area up to 14:00. Not kept.
  - Size of the prize: nanos are ~13-14% of the metal earned (aa1: 498 standing at 20:00 = 115k of ~850k). Going from 57% to 70% use with the same work done = ~19% fewer nanos = ~2.5% of the metal.

### #269 A won game against a person, and a raid that ate the eco for 90 s (user 2026-12-25) -- `two fixes in, the same raid not seen again yet`
> "There is a game to check vs a person if you want, it won but it took more damge than it should have from a raid"
- **The game** (replay `2026-12-25_09-28-30-488`, CORE_v5_HUMAN, our side rated 26, theirs 37, won at ~12:00).  Army 21.7k v 6.2k at 11:00.
- **The raid:** 9-10 Platypuses (`armamph`: speed 90, 1170 health, laser + a 600-range missile that only hits aircraft), in the eco 10:00-11:30.  10:20-11:40: ~18k lost (56 mexes, 51 wind, 16 nanos, 2 T2 air labs).  Income 484 -> 416.
- **Ground:** 20-25 Brutes / Gators could have been there within 25 s at 10:00-10:15; none was within 900.  The bot saw it ("9 enemies worth 134, 3 of ours worth 40").  The home guard refuses who arrives after the raider reaches our buildings (time left ~0 once it is
  inside) and who cannot catch it (Brute 72 v 90).  Both ask "will it run past?"; a raider in the base stays and shoots.
- **Air:** 26 Shurikens sent in 6 packs, 15 lost in a pack by 11:00, one pack of 9 in 10 s.  `is_dedicated_aa` is false for a unit with a laser as well.
- **Changes:** GUARD `STAY_S = 25` (a raider within 500 of our buildings: whoever arrives within 25 s may go, the front group stays out of it); `UQ.has_aa_weapon` (a weapon that targets only vtol) counts as AA for the Shurikens: Platypus, Jaguar.
- **Tested:** two games v Blitz won, eco lost by 14:00 5.6k and 1.7k (3.9k and 4.8k before): no difference to claim.  In gs1 12:00-12:40 eight raiders were in the base with 51 of 70 units in a fight 4,000 away: 1-7 could come in time, the Shurikens held them.
- **Principle:** a raid has two phases.  On the way, only who can cut it off counts; once it shoots buildings, everybody near counts, because it stands still.
- **Open:** the enemy model's AA count (bombers: "no_aa") still misses these units; nothing stays home when the whole army is in one far fight.

### #270 The second won game against the same person: ~70 Shurikens lost, most to Manticores (user's game 2026-12-25 09:42, won 13.9 min) -- `one fix in, not seen in a real game yet`
- **State:** no raid of note. Our losses 10:00-13:00: Brutes / Gators walking into Cans (15 + 26 in three fights) and Mammoths (8 Brutes); Shurikens to `coraak` (Manticore).
- **What happened:** the defence sent packs of 5, 8 and 10 at groups of 2-3 units with Manticores in them; 7 of 23 came back, two of the three packs stunned nothing.
- **Mechanic:** a Manticore's missile reaches 1300 (one per 1.4 s) and only targets aircraft. At ~260 a second a pack takes 4-5 missiles on the way in; the wing counted 4 Shurikens per T2 AA unit and only within 850. Stunning one alone gains nothing: it cannot hurt ground units.
- **Change:** stun_wing `AA_LONG` (VECH): an AA unit counts from its own range, `W_AA_T2` 4 -> 6, a group that can only shoot aircraft gets no Shurikens. Stub check: two Manticores 10 -> 0, Gators + a Manticore 8 -> 10, a Manticore 1100 away from the Gators 4 -> 10.
- **Tested:** two 20-min games v Blitz won, 0 LUAERR; Blitz builds no Manticore, so the rule itself did not act there.
- **Open:** Brutes / Gators into Cans; in the bot games most Shurikens die to fighters (`corveng` 74 and 63 in a pack).

### #271 Mass T2 air as the follow-up to the Banishers (user 2026-12-25) -- `first version in VECH, six games won; strikes on a base with flak lose too many Wasps`
- **User:** "negotiators and shiva are the wrong follow up right after the banishers, they slow the game down ... after the banishers get up to good numbers ~8 or something the next thing to add on is mass air, 4 maxed T2 air labs. The shuriken work well in the early to mid t1 but they start to fall off during mid t2, since there is more flak and aa. If you can't kill aa with air you are just not bringing enough air."
- **First step (user):** "testing how many wasps and shuriken it takes to kill aa. Test with just wasps first ... a bunch of fights with wasps so we can learn what fights they can win. The air does not need to be able to trade equal value it just needs to be able to know when it can break the aa." Wasps should also help answer raids.
- **Decided:** Shurikens dying to fighters is fine while they stun what matters; the faster T2 pace (#268) stays off ("the point of eco is to make units not to make more eco"); Shurikens hit by AA they cannot see is fine for now.
- **Steps:** (1) arena: Wasps v AA; (2) Wasps + Shurikens; (3) the bot: 4 T2 air labs at ~8 Banishers in place of Negotiators / Shivas; (4) Wasps on raids.
- **Step 1 and 2, answer** (`studies/2026-12-25_wasps_v_aa.md`): Wasps needed = 2.6 x (AA in Furies)^1.4, go at 1.25 x; sharing the targets out is a must (plain FIGHT lost every fight v 4 Furies); under 40 Shurikens add little v flak; 10 Wasps clear most raids in 15-47 s.
- **Step 3, the user's spec (2026-12-25):**
  - Wasps' jobs in order: (1) kill any raid coming for the base, enough for each and quickly; (2) if the raids are covered: the main army when it is collapsing; (3) if it is fine: the spot round the enemy base with the least AA, base damage.
  - Go at 1.5 x the rule, enemy fighters seen against our fighters and Furies near counted in. Nothing safe: wait beside our heavy AA near where they might go in. Waiting is fine for air ("they kill everything or they die killing nothing").
  - **Changed by the user the same day:** the enemy BASE is the main target, build power and eco; units only to stop a raid from killing the base or the army from collapsing ("they are also just good tools to prevent collapse"). Games ww1 / wx1 / wx2 had it backwards: 58 raid jobs, 1 base strike; in ww1 a cluster worth 12-39k metal with no AA stood on the list 13:24-18:12 with 0 Wasps free. Now: only raids our ground does not cover, within 1,800 of the eco, just enough Wasps; help only when outweighed AND melting; a strike under way is never called back.
  - **Labs (user):** the band nanos are the eco's, the Wasps' T2 air labs go in the spine (needs `AIR2.SPINE`). By the bands 8-14 nanos reached two of four labs (`NANOS` only works for a lab its own con built). eco_sim, 3 seeds: 30-55 nanos in reach, 2 labs make ~150 Wasps by 19:30 (4 by the bands: 79-126). A gantry ate the first one after 40 s until `SetLabMin` got `hold`.
  - No Tigers unless the unit cap is a problem: Brutes instead ("brutes do the same thing and are better units and you can make more of them so you can attack a larger area").
  - T3 starts on any of: an enemy T3 unit or lab seen, 24 Banishers, 4 T2 air labs 70% fed. **Changed by the user the same day:** only once the air labs are fully fed, "at least for now" (`SHIVA.ONLY_FED`).
  - Every enemy fighter on the map counts against a strike (user: "they can be anywhere on the map very quickly").
  - Per 10 Wasps at least 3 Hawks and 1 Fury, fighters first; the Furies stay with the Wasps (ground now, transports later).
  - Agreed: one T2 air lab at a time as the army's metal allows; Shurikens fewer once Wasps are out; a scout looks at the target first; test v Blitz (fighters) and a Blitz with flak.
- **Games with the base as the target (20 min limit, one each):** wd1, wd2, we1 v Blitz and we2 v BLITZ_FLAK, all won, 0 LUAERR. we1: 8 Wasps on an unguarded cluster, about 9k metal killed by 14:30, 3 came back.
  we2: 128 Wasps made, 97 lost by 17:30, 15.7k metal killed: five strikes ended "too few left to go in" (14 -> 5, 11 -> 6, 14 -> 7, 15 -> 7, 25 -> 8): they died on the way to the strike or at the place they meet.
- **Open:** why they die before going in (route and meeting place within reach of AA or fighters?); energy is often low, the next limit on Wasp numbers; T3 did not start in wd1 / wd2.

### #272 How the user flies Wasps and fighters (user 2026-12-25) -- `studied, two games; the fighter ball is in VECH, being tested`
- **User:** "It is fine for them to chase raids ... you are mostly just looking for fights you can decisively win quickly"; "I can control the wasps to show how to use them"; "Also look at how I use figs the bot does not do a great job I would say of using them".
- **Set up:** `CORE_v5_HUMAN` leaves every Wasp to the person from birth (`HT.Install` ALWAYS `corape`), other units become theirs when ordered. Headless check: 0 LUAERR, both Wasps stayed the person's.
- **To read after the game:** which fights the Wasps took and turned down (value, AA, fighters, how far from the base), how many went together, how long each fight took, where fighters flew relative to the Wasps. Then loosen or tighten wasp_wing's raid limits (`RAID_FAR`, `RAID_SKIP`) to match.

### #273 Area defence engages too late (user 2026-12-25) -- `queued`
- **User (screenshot, two groups of ~8 closing on the base from N and S):** "there is no reason to let them get so close to the base, that is more a problem with the area defend, it does not seem to try and kill units until too late".

### #274 Early raid damage while there were enough Shurikens (user 2026-12-25) -- `cause found, fix in, being tested`
- **User:** "It also took a decent amount of slowing it down damage in early raids for some reason, when I think there were enough shuriken to slow it down."
- **Answer** (`studies/2026-12-25_user_air_control.md`): right. 7-10 Shurikens stood idle within 900 of the raid because 2-3 enemy fighters near them stop every launch. Now a raid inside our eco is flown at with 3 Shurikens per enemy fighter (`BRAVE`).

### #275 Raids that go round our army are seen and not matched (user 2026-12-25) -- `cause found, fix in VECH, being tested`
- **User:** "It sees enemy units move to one side of the map but then does not have units ready to go out and fight them ... You want to send as many units as you can to the enemy side of the map as you can but you also want to match what ever units they are sending your way."
- **Traced** (game B, 7:18; `ground_flow_log.lua`): 18 raiders worth ~2,200 metal, 7-8 round the south, 10 round the north. 12 of 14 were in sight at 6:24, one at 7:06: sight was lost while they went round.
- **Why:** the home guard (early_pair `GUARD`) knew only enemies seen in the last 15 s, answered only the group nearest to our base, and never took a unit from the main group. The south group got 8 Gators 9 s before it arrived, the north group nothing; ~2,000 metal of army stood in the middle.
- **More optimal:** everything goes forward, except what each group on its way round costs to stop: about 1.5 x its worth, sent to a point on its path in time.
- **Change:** `GUARD.FLANK` (`bar_framework/defence/flank_guard.lua`). `[EP] flank` rows.
- **How the user does it** (game C, `2026-12-25_23-07-49-371`: "keeping track of all the groups of enemies I saw and then using what I can to deal with them"): every group seen gets units, a Finch looks where the next one may be, all the Shurikens (8, later 35) fly to the group and the ground follows to the same spot. 8:10: 19 raiders at (3500, 8200), 30 of ours there, 41 twenty seconds later, 12 of 55 forward. Almost nothing was lost to the enemy all game (to 14:55); the buildings that go from 10:00 on are our own upgrades (killed by our nanos and constructors).
- **First version** (fg1 v BLITZ, won on phi, 14 min): 1,518 of eco lost by 8:00 (fb3-fb5 without it: 1,914-2,376; fb1, fb2: 113-130, so one game shows nothing). Packs of 1.5 x swapped every few seconds, 46 of 85 sent never in range, raiders did not come on the straight line. Now 2 x, a pack keeps its raiders, the way follows their heading first.
- **Second version** (12 min each, both won on phi): never in range 37 of 201 (fg2 v BLITZ) and 30 of 98 (fg3 v T1G), first version 46 of 85. Eco lost by 8:00: 367 and 585; by 10:00: 2,399 and 1,084. Games before it ranged 113-2,376 at 8:00, so the eco number is not proof yet. Open: packs still change often (135 in fg2), and the main group gives almost nobody because it is too far forward to be in time.
- **User on the numbers (2026-12-25):** over-reacting a little is fine "as long as as soon as the raid is dealt with you head to the other side of the map"; the raiders were a bad trade for the enemy, so army can be cut for a bit and eco catch up, then a big attack. Defend with the reinforcements, do not pull the main army back. The Finch that looks where raiders may come from is "very good" (the bot does not do that yet). All the Shurikens at one group was only one control group: 1.35 x what stuns it is enough.

### #276 Ground units stay at the edge of their range from stunned enemies (user 2026-12-25) -- `cause found, fix in VECH, being tested`
- **User:** "the bot still does not use the ground units to kill units that are stunned by shuriken very well. It seems like it tries to keep its units right on the edge of range instead of moving them closer in."
- **Measured** (`stun_follow_log.lua`, fg2, our side): of the ground units within 900 of a stunned enemy 2.5 of 13.7 had it in range before 9:00, 8.3 of 28.5 after.
- **Why:** FightStep puts everyone at 0.85 of its range from the target and the line at 0.92 from the nearest enemy, stunned or not. Right against something that shoots back; against a stunned group the rows behind and the units on the far side never reach.
- **More optimal:** a stunned unit is free: close in until everybody shoots.
- **Expected:** the share in range up by half or more, stunned enemies die sooner. `JOIN_STRIKE.IN = 0.5`, stunned ones first in the flank packs, `SEND = 1.35`.

- **Closer in alone did nothing** (sf1): 4.5 of 25 in range before 9:00, the same 18% as before (fg2).
- **The larger cause:** the army broker sends a MOVE again only when its goal is 250 or more from the last one sent (`ORDER_MOVE_EPS`), and a Gator's range is 230. In a fight most corrections were never sent. sf1, 6:56-7:05: four Gators stood 370-440 from seven stunned Blitzes for 9 s on one old order. It is also the likely cause of units "starting and stopping" (user, Blitz games).
- **Fix:** `MICRO.EPS = 30` (or 0.15 x the way to the target) for fight orders.
- **After** (sf2 v BLITZ, sf3 v T1G, both won on phi, 12 min): stunned enemies have 27% / 25% of the near ground units in range (before / after 9:00; was 18% / 29% in fg2, 18% / 8% in sf1). Standing still out of range 9:00-11:59: 4% -> 0% of the looks. Orders +30-45%. Trades up to 10:00 about the same as in sf1 (2.1 against 2.8 killed per metal lost): no proof yet that it wins fights.

### #277 A scout that looks where the next raid may come from (user 2026-12-25: "This is very good") -- `built (raid_watch.lua), effect not shown`
- One Finch from about 7:00; it went after raiders out of sight 2-34 times a game. Eco lost by 8:00 no lower than before (12 games 329-2,686 v 367-2,680).
### #278 After a beaten raid: everybody across the map at once, a little less army for a while, then one big attack (user 2026-12-25) -- `queued`

### #279 The bot kills almost no buildings while the user does (user's mirror game, 2026-12-25) -- `queued, next`
- **User:** "I was able to do slightly better micro in the early trades so my side was able to greed better, and I also know how to find holes in the defence and slow down the expand." Own mistakes: units left standing, and diving with the first Wasps too early.
- **Measured** (`2026-12-25_23-40-26-364`, the user with CORE_v5 v CORE_v5_BANDS_VECH, both without #276): ground units lost to 8:59 3,802 (user) against 5,184 (bot). Buildings killed by Gators / Brutes / scouts / Banishers / Wasps 8:00-12:59: 108 by the user, 6 by the bot.
- **How:** 9:09-10:22, 8 Gators at the edge farthest from the bot's army (9,790,4,766 then 10,787,5,929) took 20 buildings; 11:32-12:58 Brutes went into the middle of the base and took 69 with nobody there. The first group is what `FREE` / `SPLIT` should do.
- **Metal income, user v bot:** 322 / 194 at 8:00, 479 / 270 at 10:00, 731 / 389 at 12:00. At 8:00 the bot had lost only two buildings to ground units, so most of the early gap is not from raids: find out why the same macro is 1.7 x behind by then.
- **User on the early gap (2026-12-25):** the bot "was forced to make units since it lost the early trades and t1 eco snowballs so fast ... All it takes is a 20% lead and to know how to use it." 376% against 27% value efficacy at 4:45 (BAR's own stat).

- **Small teams tried again (split_off, 8 games of 12:00, v T1G_BLITZ and T1G), switched off again:**

  | version | games | buildings | units lost of sent |
  |---|---|---|---|
  | teams of up to 8, moves under 250 no longer dropped | 2 | 4 | 38 of 90 |
  | + way 900 clear of what moves, units from home too | 2 | 8 | 12 of 88 |
  | + time limit by distance (it called teams home while they drove) | 2 | 1 | 29 of 64 |
  | + 6 units at least, eco only, stay and shoot once there | 2 | 2 | 24 of 27 |

  What stopped them: first the enemy army beside the front group they were taken from; then a clock; then they arrived at the edge of the base, turned back at 17 v 20 and were shot running; then, told to stay, they were met on the way.
  Still not known: why the user's 8 Gators got in.  Differences to look at: the bot's army was far off on the other side at that moment (the user CHOSE the moment); the user's side had cleared the middle; the user steered round each unit seen.
  **User's answer (2026-12-25):** "It is not really about small groups, and they can only work because I was able to get air superority. If you send 8 units but can't protect them from air they should always die for free."
  So the missing condition is the AIR, not the way or the moment: none of the four versions looked at who holds the air over the hole.  Next: fighters first (#281), then a group that goes only under our air.
  Before that answer the plan was: go only while their army is seen busy far from the hole.  Options kept in split_off (`WIDE`, `MIN_N`, `ECO_ONLY`, `STAY_R`, `CONS`), `TEAMS = 0` in VECH.

### #280 What an early raid really costs: the expansion it stops (user 2026-12-25) -- `being studied`
- **User:** "it is only half about what you kill but if you kill a con that means it takes ~25 seconds or so to make a new con and it get to the same spot and start building again. So you sort of kill everything that con would have made before it is replaced ... You want to give them as little space as possible to build new eco, nanos, labs."
- **Measured (eco_sim, 3 seeds each, metal produced less than the same game without the loss; a dead unit is only taken away, no fight or army answer in it):**

  | killed | metal of it | at 4:00: by 6:00 | by 8:00 | by 10:00 | at 6:00: by 8:00 | by 10:00 |
  |---|---|---|---|---|---|---|
  | 1 con | 175 | 1,049 | 2,448 | 5,410 | 442 | 3,078 |
  | 2 cons | 350 | 1,403 | 3,629 | 9,315 | 988 | 4,418 |
  | 4 mex / wind | 182 | 697 | 1,389 | 3,824 | 165 | -4 |
  | 2 nanos | ~ | 1,174 | 1,046 | (noise) | 493 | 92 |

- **Read:** a con killed at 4:00 costs about 14 x its price four minutes later, 1.8 x as much as the same metal in mexes and wind; the same con at 6:00 costs less than half of that. Noisy (3 seeds; the 10:00 column most of all).
- **The user's own game (mirror, 23:40):** mex at 4:00 26 v 18, at 6:00 76 v 48; army made by 6:00 about equal (5,637 v 5,797), eco made 15,960 v 11,885. The first bot con died only at 7:16, so its early gap was NOT cons killed:
  it was the bot putting 33% of its metal into army against 26%, after the lost early trades. The threat of the raid slowed the expansion before a single con died.
- **Used:** split_off `CONS = 5`, fighter_ball `CONS = 6` (x price as a target; under the measured 14 because the con also has to be caught).
### #281 Fighters must not run from fighters; what they are for (user 2026-12-25 / 26) -- `being studied`
- **User:** "you can't run away with figs ... Figs can only shoot forward and have the same move speed so if you run away they just get shot for free. Need to make sure they are facing the right direction." (lost a lot around 9:50)
- **Whose fighters die (sw1 / sw2, SCT rows): 74 of 96 lost fighters were the Shurikens' escort (`STUN_ESC`, stun_wing.lua), 17 the ball's.**  Escorts die beside the enemy base (8384,6250; 8585,5808): they get FIGHT orders, one here and one there.
  So `fighter_ball` FACE (turn on fighters within 1300, no deeper than 0.4) worked on the wrong fighters; kills per loss 1.2 before, 0.74 with it, 0.95 with the depth limit: not shown to help.  Next: the escort, after the user has explained their own moves.
- **RAID rule tried (2026-12-25), to 11:48 a game, figs lost / their figs / our Shurikens / theirs:** before 23/31/16/30 (5 games); RAID + ESC_TAKE 0.2 36/44/33/38 (4); RAID alone 25/32/18/34 (4).  Fewer escorts hurt (ESC_TAKE off); the rest shows no difference.
### #290 Same fighters, one side wins (user 2026-12-25) -- `answered`: `studies/2026-12-25_fighters_v_fighters.md`.  Tight box = everybody shoots the same few; 200 apart on FIGHT wins 24 of 24 against it.  To do: the bot's ball flies loose against fighters.
- **In VECH (2026-12-25), ball 200 apart, FIGHT within 1500 (4 games to 11:48):** figs lost 39, theirs 55 (1.4 a loss; 1.3 before), our Shurikens 17, theirs 30, their air cons 4.5 (2.2).  Small gain at most.  112 of 155 lost fighters are still the Shurikens' escorts, which fly one by one: next.
### #282 Fighters hunt air constructors to slow the expansion (user 2026-12-25) -- `queued`
- **User:** "I also used the figs to try and kill air cons to slow down the expansion as well."

(#283-#289: from the user's explanation of the mirror game, `studies/2026-12-26_user_explains_fighters.md`; one at a time)
### #283 Fighters come round the AA, unseen, to the side the raid is on (user 2026-12-26, 9:08) -- `queued`
### #284 No own fighters and enemy Shurikens seen: Gators do not go forward (user 2026-12-26, 6:03) -- `queued`
### #285 A raid holds back one tempo so its fighters arrive first (user 2026-12-26, 9:22) -- `queued` (seconds only, never a gather step)
### #286 Swap sides: go where their ground AA is not, after showing force on the other side (user 2026-12-26, 11:30 / 15:55) -- `queued` (fighters, Wasps, raids)
### #287 Fight for the early reclaim: 1k metal at 7:10 is a quarter of an army (user 2026-12-26) -- `queued`
### #288 Shurikens do not stun what nobody comes to kill; scouts least of all (user 2026-12-26, 8:19) -- `queued` (FOLLOW_UP covers strikes; the raid answers?)
### #289 Wasps trim the back of the base where the AA is weak, never known flak or the labs that print AA (user 2026-12-26, 13:20 / 14:30) -- `queued`; more air scouts with the fighters
### #291 Split the army round an enemy that comes down the middle (user 2026-12-26, 6:30) -- `queued`: "I can either attack both sides of the enemy or colapse on the center army"
### #292 After losing the air: one tempo slower, fighters in the middle by the Banishers; their fighters over nothing get a flak truck, not our fighters (user 2026-12-26, 10:05) -- `queued`
### #293 Leave what is already covered: Shurikens over Banishers with AA are not the fighters' job; the raid on the other side is (user 2026-12-26, 11:30) -- `partly in (fighter_ball RAID)`

### #294 Raids are for constructors and new buildings, and the way there is half of it (user 2026-12-25) -- `queued`: "We found out how valuable cons are and limiting expand. Part of it is just seeing the path the units should move along" (#280: a con at 4:00 = 2,450 metal by 8:00)
- **Studied: `studies/2026-12-25_slow_the_expansion.md`.**  To 5:00 the user killed 17 enemy buildings, v5 3, with as few units.  Scouts sit where the enemy builds next and kill mexes half-built; Gators come round to there.  **First on the list now.**
### #295 v5 loses to CORE_v5_BANDS_UPG (22 of 68; 2026-12-25: 398 Gators + 164 Shurikens, into the base at 10:00, 47 wind + 23 mexes in a minute) -- `queued`; the user may play it: how do they stop the flood at 9:00-11:00?

**Work list before the user's next game (2026-12-25, from the walk-through of the mirror game; one at a time, in this order):**
1. #290 ball flies loose, FIGHT against fighters.  2. #284 Gators back when Shurikens are there and we have no answer.  3. #288 stunned scouts get killed, no Shurikens or fighters parked on them.
4. #285 + #281 raid steps back for seconds when Shurikens come, the fighters go in.  5. #287 early reclaim.  6. #291 split round the middle.  7. #286 + #283 other side, round the AA.  8. #292 after losing the air.  9. #289 Wasps trim the back.
