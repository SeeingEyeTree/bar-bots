# Concepts: abstractions that generalise

A concept is a general idea that explains many situations at once -- one that should hold for Arm and Cortex, T1, T2 and T3, ground and (where it
makes sense) air, and that a bot or a person can use without knowing the particular units.  It comes out of a study (step 7 of the method,
`README.md`) when a specific finding looks like an instance of something general.

Each concept has: a **definition** in terms that do not name units; **why it matters**; **how it shows** in games and data; **how to measure** it;
**where it might break** (the limits we can already see); its **status**; and its **sources**.

Status: `candidate` (proposed, not yet checked by the user or a test), `supported` (evidence from more than one situation), `revised` (changed --
say what and why), `rejected` (a bad abstraction -- keep it, with the reason; that is learning too).

The user reviews new concepts: "Sometimes a bad abstraction might be created but that would hopefully be caught by me."

---

## Combat width (and saturation)

- **Definition.**  The *combat width* of a fight is the frontage across which a force can bring its weapons to bear on the enemy at the same time.
  A front is *saturated* when it already holds as many units as can fire across it: adding more units to the same frontage adds bodies, not
  damage -- the extra units are blocked by their own side, have no target, or stand in the way.  The objective: **fight over the largest combat
  width you can saturate**, so every unit you bring is firing.  (user, 2026-12-16: "There are too many units fighting in one area and it is
  saturated so adding more to the pile does not help.  You want to fight over the largest saturated combat width.")
- **Why it matters.**  Damage output scales with the units that are actually firing, not the units present.  Two equal armies: the one spread over
  a wider saturated front out-shoots the one piled on a narrow one, and the loser's extra units die without contributing.
- **How it shows.**
  - Arena, ~40 a side, equal value (`studies/2026-12-16_combat_width.md`): spaced lines 2-3 deep beat an equal blob in every fight for Incisors
    and Brutes and kept ~0.6 of their value; blob vs blob is even.  Lines that held still also won (Incisors), so the win is width, not kiting.
  - Real games: the Brute group got stuck on itself in a pile; the bot's fire rate in big fights 0.12-0.57 against the user's 0.48-0.77.
- **Three caps on the guns that bear** (measured 2026-12-16; this is the revision):
  1. *Reach* -- a row fires only if it is within range of the enemy's front: about 1 + (range - front distance) / row spacing rows.  Brute
     (350): ~3 rows; artillery (710): 6+ rows.
  2. *Lanes* -- a weapon that cannot fire through friends loses the rows behind even when they are in range.  Incisor (230, beam): rows 2-3
     in range but mostly "no target"; ~2-3 rows fire.  A Brute blob is never blocked.
  3. *The enemy's front* -- frontage wider than the enemy's front (plus reach round its ends) reaches nothing: a 1-deep 2 km Incisor line had a
     third of its units in range and did worse than 2-3 deep.
  4. *Facing* -- the frontage that counts is the one facing the enemy.  A line caught side-on has the width of its end: an Incisor line
     left side-on lost every fight; turning to face after contact brought it back to even (`studies/2026-12-16_facing_concave_exposure.md`).
     A concave bends the ends toward the enemy: a little more of ours in range, a modest gain.
  So the objective is: **as wide as the enemy's front, as deep as the weapon's reach and lanes allow, no deeper.**
- **At the map scale: fronts** (user 2026-12-16).  The same idea one level up: the combat width of a whole game is the number of places where we
  can fight with a lead.  One front saturates at ~2x the enemy's local value -- beyond that, extra units are bodies, not pressure -- so the
  surplus opens another front (around the held position, at their eco), which either pulls their units apart or meets no opposition.
  "Open up as much combat width as you can hold a lead in."  The formation rule (as wide as their front) and the map rule (as many fronts as a
  lead can be held in) are the same principle: every unit we have should be doing damage or forcing them to spend units to stop it.
  The map sets how many fronts there can be: corner spawns have fewer flanks than side-by-side spawns, so less combat width at the map scale
  (user 2026-12-16) -- in the corner games the opponent's eco sometimes still outgrew ours late (fronts game 6).  And it is relative: a
  shape works or fails depending on what the *enemy's* weapons can do (a held 6-deep block beat an Incisor blob, which blocks itself, and lost
  every fight to a Brute blob, which does not).
- **How to measure.**  The arena referee's *active share*: firing samples over samples of EVERY armed unit, overall and per row (`active`,
  `fire_rows`; `fire_duty` counts only units with an enemy in range, so it hides the back rows).  The saturating depth is the row where the
  active share falls near zero.  In games the tracker's `fire_duty` / `shoot_frac` / `afk_frac` are the nearest measures.
- **Where it might break (to test).**
  - Only tested against a blob.  Against an enemy *line* the contact front is set by both sides -- does the same depth hold?
  - Unit size and spacing: bigger units (T2 / T3) need more frontage each; the formula has to scale with footprint.
  - Terrain and wrecks narrow the usable frontage (chokes) -- then the width is set by the map, and the right answer may be to fight elsewhere.
  - A wider front is also thinner: it can be broken through or flanked at one point.  The trade-off with concentration is not yet understood.
  - Mixed armies: short-range units in front and long-range ones behind may fill the depth that one unit type cannot.
- **Status.**  `supported` for direct-fire and medium-range units on open ground (two unit types, three formations, held and moving; the map-scale
  fronts clause is the user's, not yet tested); the
  three caps are the revision of 2026-12-16 (the first version said only "depth depends on the weapon").
- **Sources.**  User 2026-12-16; arena runs 2026-12-16 (`studies/2026-12-16_combat_width.md`; the earlier fire1-fire4 fire rates were void, a
  referee counter bug); the Brute "max 4 deep" note; `bar_framework/contest.lua` lines of 20 x 4 / wings as a first attempt.

## Exposure (misses, splash, friendly fire)

- **Definition.**  How much of the enemy's fire turns into damage on a force depends on how the force stands, not only on the shooter.  Three
  parts: **misses** (spread units make shells miss; a miss in a pile lands on a neighbour; moving makes slow shells miss more), **splash**
  (how many units one shell catches), and **friendly fire** (some weapons hit their own side when it is packed).  Motion has a price for weapons
  that must stand to aim.
- **Why it matters.**  It is the second lever next to combat width: width sets how many of your shots there are, exposure sets what each of
  theirs is worth -- and, through friendly fire, what some of yours cost you.
- **How it shows** (arena 2026-12-16, `studies/2026-12-16_facing_concave_exposure.md`).
  - Misses: shells landed per enemy firing sample against Brutes -- blob 0.415, spaced held line 0.337, moving line 0.245; against artillery --
    blob 0.048, moving thin line 0.011.  The largest of the three parts for shell weapons.
  - Splash: units hit per landed Brute shell -- blob 1.59, lines 1.25-1.42; artillery 2.1-2.8 whatever the spacing (its area is close to the gap).
  - Friendly fire: an Incisor blob did itself 0.55-0.79 damage per enemy hp killed against a target that never fired back (5-25 of 38 lost);
    spaced lines 0.01-0.03; Brutes 0.
  - Motion's price: moving artillery fired 0.25-0.40 of the time against 0.66 standing.
- **How to measure.**  Arena referee shot stats: `hits_taken` / `full_taken` (splash), `full_taken` per enemy `fire_hit` (misses),
  `holdfire` opponents for friendly fire, `eff_taken` vs `raw_taken` (overkill).  In games: damage our units take with no enemy within range
  (friendly fire) -- not tracked yet.
- **Where it might break.**  Instant weapons (beams) cannot be dodged; slow, high shells can.  How much splash matters depends on the enemy's
  area against your spacing.  Spreading out stretches a force (combat width's trade-off).  Shot classing by damage size cannot see beams.
  Friendly fire is measured for one weapon (the Incisor beam); which other BAR weapons do it is unknown.
- **Status.**  `candidate`, revised 2026-12-16 (first written as "exposure per shot: density and motion"; the split into misses / splash /
  friendly fire is from the second study).  The mechanisms are inferred from counts, not traced shot by shot.
- **Sources.**  `studies/2026-12-16_combat_width.md`, `studies/2026-12-16_facing_concave_exposure.md`; the user's question "is it dodging and
  avoiding aoe?"; the user's MOVE-always contest control (units moving ~80% of the time) may partly be the misses part.

## Time to value (time to pay off)

- **Definition.**  The time from spending resources to that spending changing the game: for an army unit, from the order (or from being
  finished) to the moment it threatens or damages the enemy; for eco, the payback time.  Build time + travel (distance / speed) + the wait for
  a fight.  Every option competes on it: a slow unit on a big map, a fast unit, an eco building, tech.
- **Why it matters.**  Value that is not yet doing anything is lost tempo; the side whose spending turns into pressure sooner forces the
  other to react.  The same metal can be worth much more as eco (pays back in ~60-90 s) than as a unit that walks for 90 s and then fights.
- **How it shows.**  User, corner game 6b: Pounders "got no value"; the army was "afk" because it could not reach the other side in time.
  Close spawns tolerate slow units (short walk; the spine shortens it further).
- **How to measure.**  `ttv_log.lua` (replay): per armed unit, built -> first enemy in range, built -> first shot; per type medians and the
  share that never shot; value-weighted per team.  The eco side already has payback measures (`eco_sim.py` payback_s, the nano payback flag).
- **Where it might break.**  Defensive units are worth something without shooting (they deter); a unit that never shoots because the enemy
  never came is not wasted if it held them off.  Rush distance changes during a game (forward labs, proxies, map control).
- **Status.**  `candidate` (user 2026-12-16; first measurement running).
- **Sources.**  User 2026-12-16 (game 6b); `ttv_log.lua`.

## Work in progress and local build power

- **Definition.**  Spending is idle from the moment it goes into a thing until the thing is finished, and build power only works within its
  reach.  So:
  - concentrate the build power in reach on the fewest unfinished things;
  - start new work where build power already stands, or place new build power where it reaches both the current and the next work;
  - move build power only when the work in its reach is done or saturated, because moving is build time lost.
  It extends *time to value* to building.
- **Why it matters.**  The same metal and build power finish the same total either way, but finishing one thing first puts it to work sooner.
  In a compounding economy (eco that builds eco) that lead grows.  Spread builders, lone builders on long items, and builders walking across
  the base all hold metal idle, and the bank grows because the build power cannot reach the work.
- **How it shows.**  The FIELDS opening (2026-12-20): 5 one-builder sites, nanos 62 s each built alone, cons walking 20-83 s to empty
  fields, 300-420 metal banked to 2:00, income 34-40% behind CORE_v5_NEEDS at 3:00.  NEEDS keeps its commander, first con and first nano on one
  site.
- **How to measure.**
  - builds over 20 s and over 45 s (find_weakness `slow_builds` / `build_mistakes`; by 6:00 for the opening);
  - metal in unfinished frames over time (WIP metal-seconds; eco_sim `wip` gives counts);
  - builders per active frame;
  - builder travel share (eco_sim ledger `travel`);
  - bank while BP is idle in reach.
- **Where it might break.**
  - Assist saturates: past some builders per frame, extra build power is better on a second frame next to it.
  - Some things are worth starting early because they take long whatever you do (a lab whose output is needed at a time).
  - Spreading is right when the threat is local (a raid that would kill one big site) or when the next work is only reachable elsewhere.
  - Reclaim / rez fields and repair under fire follow the same rule with a danger term.
- **Status.**  `candidate` (user 2026-12-20).
- **Sources.**  User 2026-12-20 (FIELDS opening); `studies/2026-12-20_how_to_build_the_opening.md`.

## Reaction capacity (ready build space, dual-use build power)

- **Definition.**  How much the base can start building *right now* toward whatever it suddenly needs.  It is the empty buildable space that
  standing build power reaches, where a builder able to start a frame can get to within a short time, counted for each kind of thing that could
  be needed (eco, a lab, defence, a sink).  The build power over that space is **dual-use** when the same builders also reach the labs, so
  they can switch between eco and army by need.
- **Why it matters.**  Needs change faster than build power can move.  A raid, an air switch, a float or a lost field each call for
  something else.  Build power spread over eco fields cannot help a lab, and a lab without eco in reach idles its nanos when the army is
  enough.  Concentrated build power with space and builders ready turns income into whatever is needed within seconds.
- **How it shows.**  FIELDS (2026-12-20): eco ahead at 6:00, no army at 6-8 min, base lost at 10:06; its BP was in the fields, out of the labs'
  reach.  The opposite case: the classic fusion stack, everything inside one block of nanos.
- **How to measure (to build).**
  - The area (or count of slots of each footprint) that is empty, buildable, within reach of standing nanos (with their BP summed), and
    within N s walk of a con that can place it;
  - over time, and as "time to start X" for a few X;
  - the share of BP that reaches both a lab and an eco slot.
- **Where it might break.**  Space in reach is finite: T1 eco is large per income, so concentration runs out of room and must be traded
  for spread (or for T2, which is denser).  Ready space that is never used is a cost (it is space not built on).  Concentration is a target
  for raids, nukes and bombers.
- **Status.**  `candidate` (user 2026-12-20).
- **Sources.**  User 2026-12-20; `studies/2026-12-20_how_to_build_the_opening.md`; question #49.

## Value channels (what spending buys besides kills)

- **Definition.**  The ways a unit or a building changes the game: destruction; forcing a response (the enemy spends units, metal or attention
  on our schedule); diversion (what answers us is not attacking elsewhere); slowing (their builders flee, their eco grows later); denial /
  deterrence (they do not expand or attack where we stand); information; field control (the holder of the ground gets the wrecks); protection
  (tanking, screening); tempo.  A unit's value is the sum over channels, not its kills.
- **Why it matters.**  Judging units, raids or fronts by kills alone misjudges most of them: a raid that ties up three times its value for five
  minutes, an army that keeps the enemy from expanding, a scout that turns a surprise into a warning all score zero on kills.
- **How it shows.**  Fronts game 2: from ~13 min the enemy's defence logs show it could no longer answer our threats (uncovered 5-10 -> 35-57 a
  minute, delay 5 -> 71 s) while their income halved -- value the kill ledgers did not show (`studies/2026-12-16_what_counts_as_value.md`).
- **How to measure.**  Destruction: the ledgers (damage-share credit would be fairer than killing blows).  Forced response / diversion: a bot
  opponent's own [COV] / [INTERCEPT] / [CK] rows; responding value per threat in replays.  Slowing: enemy builder idle / fleeing time near our
  units.  Denial: enemy eco built inside vs outside our army's reach.  Information: [LED] scout lead times, targets found.  Field: rez_study_log.
- **Where it might break.**  Many channels are counterfactual (what would have happened without the unit); proxies can mislead; a person's
  responses are not logged (only bots' are).
- **Status.**  `candidate` (user 2026-12-16, one game measured for forced response).
- **Sources.**  User 2026-12-16; `studies/2026-12-16_what_counts_as_value.md`; `bar_framework/value_weights.lua` (the kill side).

## Reinforcement horizon (local advantage in time)

- **Definition.**  A *local advantage* is only real over the time the engagement takes: our force against **everything that can arrive before the
  fight is decided** (the enemy units already there plus those that can close to weapon range within our travel time + the time to do the job,
  plus static defences), not against what is standing there now.
- **Why it matters.**  An empty road into a base says nothing about the base once you arrive; a group that judges by "who is near me now" walks
  into the reinforcements.
- **How it shows.**  t1g_48i: a 17-33 Brute group pushed into the enemy base because nothing was near it, met the converging army and lost 28k
  for 16.8k (`studies/2026-12-16_contest_push_into_base.md`).  The raid groups, which use a defence-in-time estimate, did not do this.
- **How to measure.**  For a planned target: the estimate (`DefenceInTime` in click_army, `DefenceAt` in contest.lua) at decision time vs the
  enemy value actually present when the group arrives / when the fight ends (from rebuilt replays).
- **Where it might break.**  It depends on what is known: unseen units are not counted, remembered units may be gone (the "phantoms" problem:
  memory is right for choosing targets, wrong for turning back).  Speeds and paths matter (a fast reinforcer far away vs a slow one near).
- **Status.**  `candidate` (from one study and the raids' contrast).
- **Sources.**  `studies/2026-12-16_contest_push_into_base.md`; click_army TIME_DEF (2026-11-24 onward).

## Contested income and its collectors

- **Definition.**  Some income lies on the map and goes to whoever holds the ground it lies on -- wrecks after a fight, also expansion spots and
  their extractors.  It is collected by a few cheap, fragile units (rez bots, constructors, workers).  Three things follow: the side that does
  not hold the ground past the income cannot collect it; the collectors are worth far more than their cost while there is income to collect;
  and denying the enemy's collectors (killing them, or keeping them out of reach) is worth about as much as collecting yourself.
- **Why it matters.**  A fight is not only an exchange: the losses of both sides become income for the holder of the field ("a wreck field
  turns a 2x won game back to even"), so an army can lose the exchange and win the game by holding the ground, and cheap units that hunt
  collectors can outweigh the same metal in fighting units.
- **How it shows.**  Arena field contests (`studies/2026-12-17_winning_a_reclaim_field.md`): two even lines leave the wrecks between them and
  nobody collects; rez bots working just behind their own line at the edge of enemy reach collected ~15k in 5 min on ~30k of income; Grunts or
  Pounders that went after the enemy's rez bots cut the enemy's reclaim from ~5k to 0.6-2.6k and won by 10-12k.
- **How to measure.**  Per side: metal collected from the field (reclaimed + value raised) vs income; collectors built / lost; the share of
  wreck metal out of the enemy's reach (the timeline's `wa` / `wb`); in games, `rez_study_log.lua`.
- **Where it might break.**  Small fields (collecting costs more than it yields); fights far from the collectors' base (they arrive late);
  collectors with escorts or out of reach of anything fast; the arena's simple rez control (it interrupts long jobs).  Collecting by raising
  units instead of reclaiming changes the rates (raised units at 5% hp).
- **Status.**  `candidate` (arena only, one map, one faction pair).
- **Sources.**  User 2026-12-17 ("how to win a reclaim field ... diving to try and kill or force enemy rez bots off the field"); the study above;
  the user's Mariposa game (principles.md, Reclaim).

## Critical mass

- **Definition.**  Some forces work only above a number set by the target.  Below it they are lost for nothing; a little above it they lose almost
  nothing; far above it more adds little.  The number comes from how much must be disabled before it can shoot back.
- **Why it matters.**  The right amount is a threshold to compute from what was scouted, not a share of income.  Sending part of it early is worse
  than sending none.
- **How it shows.**  Shurikens on a raid without AA: at 0.5-0.75 of the needed number 85% die, at 1-1.25 14%, at 1.25-1.5 9%.
- **How to measure.**  Sweep the number against a fixed target; plot success and loss against number / need.
- **Where it might break.**  Arena only; a target that spreads or retreats changes the need.  AA takes a near fixed toll whatever the number.
- **Status.**  `candidate`.
- **Sources.**  `studies/2026-12-22_shuriken_stun.md`.

## Mobility is the choice of the fight

- **Definition.**  A force much faster than what can answer it does not have to win where it is: it can leave, and fight where the answer is weak.  Its strength is its value times the number of places it can reach before the defence does.
- **Why it matters.**  The slow side must be strong everywhere, the fast side in one place.  Showing the force in one place moves the defence there, which opens another.
- **How it shows.**  User's mirror game: fighters shown at the top until the AA was there, then in at the bottom; "you can bring 11k metal to a fight if you don't like it you can just leave and attack a softer target."
- **How to measure.**  Defence (AA) value near the target when the fast force arrives, against the enemy's average and against the place it was last shown.
- **Where it might break.**  Against a force as fast (fighters v fighters: leaving means showing the back); when the thing to protect cannot move.
- **Status.**  `candidate`.
- **Sources.**  `studies/2026-12-26_user_explains_fighters.md`.

## Time budget (whose turn it is)

- **Definition.**  At any place a side has a budget of seconds: from when its force arrives until the other side can bring more there, each unit at its own speed.  It is our turn where that budget is long enough for the job.  The faster
  arm adds to many places at once, so it is counted as a pool, not as a group with a place.
- **Why it matters.**  Fights, raids, the way in and what to do after a win become one question: where is our budget longest for what it buys?  It joins *reinforcement horizon* (who arrives before it is decided) and *mobility* (the fast side chooses).
- **How it shows.**  12 games: tanks there now guess the winner of a round at 0.67, with 20 s of arrivals 0.70, with the Shurikens left over after their AA 0.81.  Raids were answered about as fast as the defenders could physically get there.
- **How to measure.**  Ours / theirs at a place now and in N seconds, against who lost less; estimated against real seconds until outgunned.
- **Where it might break.**  A long budget alone does not make a raid pay (0.60): what stands there counts too.  Measured with full view; unseen units make it a guess.  Something valuable enough may be worth it with the budget at zero (a raid that dies but stops the expansion).
- **Status.**  `candidate`.  Could also be a revision of *reinforcement horizon*; the user's call.
- **Sources.**  `studies/2026-12-26_whose_turn_is_it.md`; user 2026-12-26 on air at 3x the speed.

## Free tests (the price of a loss in time)

- **Definition.**  A force is free to risk when what it costs is a few seconds of what the side produces.  Sent where the enemy's army is not, it forces an answer; every answer but the exact one gives something away (an opening, free hits,
  information, metal in towers).  Its worth is what it kills plus what the answer costs them.
- **Why it matters.**  Winning odds decide where the army goes; they are the wrong question for a cheap party.  The same three units are precious early and free later.
- **How it shows.**  User v UPG 9:48: 3 Gators (3 s of army) killed ~16 things and drew ~1,600 metal, forgotten by both.  12 games: 70% killed a standing building or con with under their own metal near, 16% beside the army.
- **How to measure.**  Price = metal / army metal made per second; metal pulled toward it, as a share of their army; what it killed; what was hit elsewhere meanwhile (not measured yet).
- **Where it might break.**  Early, with nothing new coming; under an air we cannot answer (the party dies unseen); parties that stand still; many "free" ones at once are an army.
- **Status.**  `candidate`.
- **Sources.**  User 2026-12-26; `studies/2026-12-26_free_tests.md`.

## Caught or cut off (relative speed)

- **Definition.**  A group on the move is only stopped by what is faster than it, or by what can get in front of it.  What is behind and no faster never arrives, however strong and however near.  So the question is not "how much is near" but
  "how much can meet me on some way out", and a raid is safe while such a way stays open and it keeps moving.
- **Why it matters.**  It makes places usable that look shut: the edge of a base with the whole army behind you.  It says what stops a raid: air, towers on the way, or units sent to where it is going, not to where it is.  The faster side picks its fights (Blitz 101 v Incisor 85, Brute 72).
- **How it shows.**  Mirror 11:33-12:45: 24 Brutes ran along the back of the enemy base with 6-8k strength 300-580 behind and next to nothing ahead; 20 of 29 tanks left, 51 standing buildings gone.  12 games, raids that kept moving: 31% lost in 30 s where half the runs were free, 52% where fewer were.
- **How to measure.**  Of the ways a group could run for 30 s, the share on which nothing worth half of it can meet it (`data_2026-12-26_clock/free_run.py`).
- **Where it might break.**  As a forecast it is no better than the seconds at the spot (0.64 v 0.68, n 90).  Straight ways only; buildings in the way are not counted, for them or for us.  Needs air control.  Groups that stop get no use of it.
- **Status.**  `candidate`.  Kin of *mobility* and *time budget*; the user's call whether it is its own.
- **Sources.**  User 2026-12-26 on mirror 11:22-11:39; `studies/2026-12-26_whose_turn_is_it.md`.

## Holdable ground (candidate, 2026-12-26, for the user to review)
- **What:** the ground where, if both sides commit, we still have army value at the end: what we can bring there in time and keep sending, less what they can.  Not "where it is safe" and not "where we trade better".
- **How far ahead:** about 20 s, counted from when we get there (user: 60 s is a different game; measured: 20 s from *now* says nothing about a place nobody has reached yet).
- **Holds across** factions, tiers and unit types, with two limits per kind: how fast it gets there, and whether it may be there at all (Banishers at the edge, assault units inside).
- **Its counterpart** is reachable ground: where a group can go, do damage and be gone before they are there in strength.  Raids use the second, armies the first.
- **From:** user on the maps of allowed ground (#312, #313); `studies/2026-12-26_paths_to_value.md` sections 7-10.

## One budget, many places (candidate, 2026-12-26, for the user to review)
- **What it is.**  Each side has one amount of force: what stands now and what it makes in the time looked at.  Spent in one place it is gone from the others, so no place may be judged as if everything could come there.
- **What follows.**  Taking the same amount out of both sides helps the side that is ahead.  Splitting off is good when ahead and bad when behind, unless the answer costs them more than what was sent (slow units, a long way, a wrong guess).
- **Limit: distance.**  It only pulls from the middle if what answers cannot be back in time.  Beside their army one force does both jobs (games 8 and 9, `studies/2026-12-26_map_control.md` 15-16).
- **Where from.**  The user, 2026-12-26: "They can send things to stop a raid but that pulls from their budget, so that makes the middle a little bit better."
- **Evidence.**  `studies/2026-12-26_user_mirror2.md` 5: tells which raids come back; no better at calling the fight in the middle within 40 s.
- **Holds across.**  Factions, tiers, air as well as ground (fighters over a raid are not over the middle).  Air is not measured.
- **Status.**  `candidate`.

## Knowing what you do not know (candidate, 2026-12-26, for the user to review)
- **What it is.**  A map of where they are comes with a map of where they could be.  "Nothing seen there" and "nothing there" are different.
- **What makes a place doubtful.**  Not how long ago we looked, but whether something we lost, or something they built, could have got there since.
- **What follows.**  Doubt grows fast: after about 30 s without sight only a new look helps.  Look where doubt is high and it would hurt.
- **Holds across.**  Factions and tiers; faster units spread doubt faster.  Measured on ground units only.
- **Where from.**  The user, 2026-12-26: "the confidence we should have in our map based on how much we have seen in the past and what vision we have."  `studies/2026-12-26_air_and_trust_maps.md`
- **Status.**  `candidate`.

## Control first, then spend it (candidate, 2026-12-27, for the user to review)
- **What it is.**  One kind of unit wins the place (fighters), another is what the place is for (air-to-ground).  The second is worth nothing without the first.
- **What follows.**  Ask how much production can leave the first kind and still hold.  That is the budget for the second; past it both are lost.
- **Holds across.**  Factions and tiers in the air.  On the ground perhaps: the front holds, raids spend what it can spare (`Space`, #339).  Not measured as one idea.
- **Where from.**  The user, 2026-12-27, on the Air map.  `studies/2026-12-26_air_and_trust_maps.md`
- **Status.**  `candidate`.
