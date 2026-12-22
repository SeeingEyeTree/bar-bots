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
