# How BAR / RTS is played: principles

Each principle has its evidence and its source.  Strength of the evidence is marked: **user** (the user's experience / explanation),
**measured** (a test with numbers), **observed** (seen in a game, not tested), **idea** (proposed, untested).  Update a principle in place when
a study adds to it or contradicts it; say what changed.

Scope so far: Full Metal Plate, 1v1, Cortex, T1 into early T2.

## Phases and timing

- **The game has phases, and a phase is a game state, not a clock time.**  Early raid-and-defend; then "the window"; then extending T1 for as long
  as T1 can still spend.  *user* -- `knowledge/bots/game_phases_t1.md`.
- **The window: most threats at home are covered and at least one of our raids is on the enemy side.**  That is when to add eco (more cons, their
  labs on high builder priority) and to start the contest units.  It usually comes at ~7-8 min.  *user*; in games t1g_47a-48g the bot's rule
  (defended for 20 s + one raid past the middle) fired at 6:48-9:24.
- **Go to T2 only when T1 can no longer spend.**  A T2 lab is ~3k metal that could be mexes.  *user*.

## Using the army

- **An army that is not fighting or moving toward a fight is wasted value.**  Stopping for 5 s+ is a mistake; a lead has to be pressed, not
  held.  *user*; *measured*: the bot's idle share (tracker `afk_frac`) was 21-41% of army value in t1g_47a and 4-19% after the fixes in t1g_47c,
  and the games after that ended in commander kills (tracking_log #24).
- **Raids need real, current information.**  Turn back only from enemy units actually seen, not from units remembered from 30-90 s ago
  ("phantoms"); use memory to pick targets, and send a fast unit or a scout ahead to see what is really there.  *user*; *observed*: with turn-backs on
  seen units only (t1g_48f), holds fell from 85 to 16 and the AFK share from ~0.3-0.5 to 0.04 at 10-12 min.
- **Several small groups waiting on the same target are one group that would win.**  Seven groups of 400-800 each held for one nano defended by
  ~680, worth 4.6k together (t1g_48c 7:46).  *observed*.
- **Raiders raid the flanks and eco; they are also the fast defenders.**  Incisors (fast) for raids and home defence; Brutes (shoot over each
  other, trade well) for the main group.  *user*.
- **Send ~1.5x a raid's value to kill it, not everything.**  Over-chasing pulls the army off its job.  *user*.
- **Do not walk into an army you can see.**  A raid that has just seen a stronger army should raid elsewhere, not go through it.  *user*
  (t1g_48g 8:08).
- **While raiding eco: spread into a line, kill cons first, eco second -- but kill a small responding army first.**  *user* (t1g_48f 8:30).
- **Leave one or two units behind on undefended cons while the group moves on.**  *user* (t1g_48f 8:20).
- **Trading well is a means; position and using the lead decide the game.**  The Brute group traded 1.4-1.6 in both a won and a lost game;
  in the loss it never took the middle (stood at 0.23-0.35 of the way while 130-200 strong) and never fought the enemy army that grew in front
  of it (172 -> 323 units in 2 min); in the win it held the middle but took ~4 min to turn a 5:1 lead into an attack on buildings.  *user* +
  *observed* (`studies/2026-12-16_brute_use_win_loss.md`).
- **Attack a held position by going around: open more fronts.**  The enemy has a finite army; force it to split over as many places as possible,
  so any over-investment in one place can be punished somewhere else.  With a 2-3x army lead, keep ~1.5x in front of where they hold and send
  the rest to attack somewhere else -- either they pull units off the first front, or the new front meets no real opposition.  Past ~2x local
  lead, more units on the same front add nothing: send reinforcements to open more combat width instead.  *user* (2026-12-16).  (This is
  what flank raids are for; the bot's raiding is a separate study.)  *observed* in the bot 2026-12-16: a second front sent straight at its target walked into the main
  fight (one front in practice); with go-around waypoints two flank fronts hit the enemy eco (income 876 -> 489 m/s) and the game ended in a
  commander kill (`studies/2026-12-16_brute_use_win_loss.md`).
- **Push as far forward as the enemy lets you -- never "hold, then advance".**  A front does not stop to hold and then move: it advances and
  takes as much ground as the enemy allows, all the time.  Holding is slow, and you almost never want to be slow.  *user* (2026-12-16).
- **A standoff is not neutral: it favours the better eco.**  When the enemy holds and out-grows us, waiting loses; take the field or go
  elsewhere.  *observed* (same study; t1g 144937 lost after the enemy's army went 172 -> 577 units).

- **Time to value: spend where it pays off soonest.**  An army unit is worth something only once it threatens the enemy.  With a long rush
  distance a slow unit walks 90+ s before it does anything; that metal is better in eco, tech or fast units that can force a response.
  Close spawns (and a forward spine) shorten the walk, so slow units are fine there.  *user* (2026-12-16, corner game 6b: "the pounders got
  no value ... the army too very 'afk' since it was pounders and could not force a response").  Fix ideas (later): eco harder / air on long
  rush distances; proxy build power closer (user: not now).
  *measured* (`ttv_log.lua`, game 6b corners vs fronts game 2 close): our army's value-weighted median time to first shot 97 s vs 58 s;
  Brutes / Incisors killed 1.0x their value vs 2.4-3.3x; Pounders waited a median 182 s vs 87 s to fire.
- **Value is more than kills.**  A threat the enemy must answer costs them units, time and attention; once their defence cannot keep up,
  every new threat is nearly free.  *user*; *measured* (fronts game 2, from the enemy's own logs: uncovered threats 5-10 -> 35-57 a minute from
  13 min, while their income halved).  `concepts.md` value channels.
- **Defend with fast units; the slow main group defends only when it must.**  Incisors chase raids anyway and have local air support;
  Brutes sent to defend over-chase and leave the fight.  *user* (game 6b).
- **Rez bots stay with the group that is looking for a fight** -- left behind they raise nothing.  *user* (game 6b).
- **Spawn toward the middle of the map** to cut the worst-case rush distance.  *user*.

## Fighting

- **The side with more guns bearing on the contact front wins** -- *combat width* (`concepts.md`).  Arena, ~40 a side, equal value
  (`studies/2026-12-16_combat_width.md`): spaced lines 2-3 deep beat an equal blob in every fight for Incisors (kept 0.62) and Brutes (0.61-0.63);
  blob vs blob is even.  For Incisors the win is width, not kiting: lines that held still won too.  *measured*.  (Earlier numbers here -- "blob
  fires ~0.55, line ~0.69", "50-100 a side" -- came from a referee bug and a misreading; replaced 2026-12-16.)
- **How deep a front can usefully be depends on the weapon.**  Incisor (range 230, straight beam): ~2-3 rows fire; rows 2-3 are in range but
  have no clear shot, rows 4+ are out of reach.  Brute (350, cannon): fires over friends (blob "no target" 0.00, duty 0.88) -- the cap is reach,
  ~3 rows.  Artillery (710): all 6 rows fire alike.  The user's "max 4 deep" for Brutes is close; the arena says 3.  *measured* + *user*.
- **A front wider than the enemy's is wasted.**  A 1-deep Incisor line 2 km wide had a third of its units in range and kept 0.42 against
  0.62 at 2-3 deep.  *measured*.
- **A narrow deep block loses to an enemy that can fire over itself.**  A held 6-deep Brute block lost all three fights to a Brute blob (its
  back rows could not reach; the blob wrapped its front and fired 2.3x as often); the same block of Incisors won, because an Incisor blob blocks
  itself.  What the enemy's weapons can do decides whether your shape works.  *measured*.
- **Spacing lowers the damage each enemy shot does.**  Spaced lines took 0.4-0.6x the damage per enemy shot a blob took (splash and misses land
  on a neighbour in a pile); a dense block of the same shape did about as badly as the blob.  *measured*.
- **A line has a facing.**  Caught side-on (the enemy line meets its end) and left there, an Incisor line lost every fight, keeping nothing
  against 0.44; turning to face after contact brought it back to about even.  *user* (the risk) + *measured*
  (`studies/2026-12-16_facing_concave_exposure.md`).
- **A concave helps a little.**  Against a blob it put more of ours in range (0.70 vs 0.52) but not fewer of theirs; kept 0.67-0.71 at 90 deg
  vs 0.62 straight.  Against an advancing line it helped a held line (8/8 wins vs 3/8) and made no difference to a moving one.  Facing the enemy
  and not piling up matter much more.  *user* (the idea) + *measured*.
- **Some weapons shoot their own side in a pile.**  An Incisor blob killing a target that never fires back did 0.55-0.79 damage to itself per
  enemy hp killed and lost 5-25 of 38 units (spaced lines 0.01-0.03; Brutes 0) -- with or without focus fire, and with the raid-style
  move-through control.  Beam weapons must be spread.  *measured* (arena); whether the bot's raid groups suffer this in games is open.
- **Spread units make the enemy miss.**  Shells landed per enemy shot against Brutes: blob 0.415, spaced held line 0.337, moving line 0.245;
  against artillery: blob 0.048, moving thin line 0.011.  A miss in a pile lands on a neighbour.  Splash is a smaller effect (a Brute shell hits
  1.59 units in a blob, 1.25-1.42 in a line).  *measured*.
- **Artillery: moving dodges shells but stops its own fire.**  Moving artillery lines took 3-9 damage per enemy shell (blob 13) but fired 0.25-0.40
  of the time (standing 0.66).  A thin line that only slides, or a spaced held block, won; deep moving lines lost.  Moving also made Brute shells miss more (0.245 landed per enemy shot vs 0.337 held; first read of 2026-12-16 said
  it did not -- that measure was too coarse).  *measured*.
- **Target switching costs shots.**  Re-picking a random target every 0.5 s fired 0.52-0.62 vs 0.79 for a steady focus.  *measured* (arena).
- **The user's units fire 0.48-0.77 in a contest; the bot's 0.12-0.57.**  *measured* (tracker `fire_duty` on the user's Mariposa game and the
  bot's games).
- **A fight goes in bursts.**  Fight with every gun in range, pull back a little for a few seconds (resurrected units join), fight again; push on
  once 2x the local enemy; stop pushing when critical mass is lost.  *user*.
- **Brutes get stuck on each other and on wrecks in big groups: keep lines at most ~4 deep.**  *user*; the arena's firing depth for Brutes is
  ~3 (above; the sticking itself is not tested yet).
- **Spam does not buy more fighting power than the same value of a main tank, even on a narrow front.**  Against a Brute blob, +6k as
  Brutes left 13-14k (open ground / 15 a row) and 8-11k (8 a row, 6 rows deep); +6k as Ticks or Grunts left 4-11k.  Deep Brute rows act as a
  reserve that refills the front where it thins; spam dies in the first volleys, worst against focus fire.  Equal-value swaps of Brutes for
  spam lose; zig-zag does not beat simply sticking to an enemy.  *measured* (arena, `studies/2026-12-17_spam.md`); real-game limits
  (wrecks, pathing) not tested.
- **Frontage first, composition second.**  Narrowing the same 26k Brute army from 15 to 8 a row cost ~6k of value left -- more than any spam
  mix added.  *measured* (arena, same study).
- **D-gun: approach a commander on two arcs, few units on any line from it, from all sides at once (flanking damage).**  *user*; *idea* (the bot's
  pincer is untested against a real D-gun).

## Reclaim

- **Reclaim is the comeback and snowball mechanic; fights make the fields.**  The main group fights to create wrecks and to hold the field.
  *user*.
- **Resurrect at the front; reclaim in bursts to pay for something.**  In the user's Mariposa game (2026-12-16_07-22-36): 2 rez bots at 7:00, 6 at
  10:00, 20 at 14:00, almost all on RESURRECT; 187 units / 24.5k metal raised in a 16-min game with 42k produced -- at 14-16 min ~4k a minute,
  about the whole income.  The bots worked their own side first, then followed the fight onto the middle field.  The opponent had no rez bots
  until 12:00.  *measured* (rez_study_log.lua).
- **A wreck field belongs to the side whose line stands past it.**  Two even lines leave the wrecks between them; rez bots work the strip just
  behind their own line, at the edge of the enemy's reach (pad 0: ~15k reclaimed in 5 min; 150 out of reach: nothing).  *measured* (arena field
  contests, `studies/2026-12-17_winning_a_reclaim_field.md`).
- **Kill or push off the enemy's rez bots.**  Grunt hunters (10% of value) or Pounders (20%) cut the enemy's reclaim from ~5k to 0.6-2.6k and
  won by 10-12k in 5 min; spam pays only as rez-bot hunters.  *user* ("diving to try and kill or force enemy rez bots off the field") +
  *measured* (same study).
- **(open) Reclaim or resurrect?**  In the arena reclaim beat resurrect (raised units come back at 5% hp: ~40 s of rez-bot time per Brute) --
  by 6.2k at a 1600 rush, 1.8k at 4000; the user resurrects.  See questions.md #37.
- **The user controls a contest with MOVE orders, constantly re-issued, units moving ~80% of the time, ~650-1000 from the nearest enemy.**
  1,000-2,000 MOVEs a minute for 45-115 units; FIGHT 2-10%.  *measured* (order_log.lua, same game).

## Air
- **Run from fighters early or not at all.**  A Valiant shoots 680 and flies 298/s, a Shuriken 270/s with 83 hp: from ~1700 away it needs ~38 s to catch up,
  from 700 it is already shooting.  Running needs early sight (radar, a scout with the pack) and AA to run to.  (questions #79)
- **Air-to-ground is worth what its fighters are.**  With enemy fighters over a raid the Shurikens cannot go, however many there are.  (questions #79)

- **Shurikens stop a raid above a number, and die for nothing below it.**  Least that works: 0.9 per tank, 0.6 per Grunt / Pawn, 2 per mobile AA;
  build x 1.25.  AA first, then what is not stunned, then renew; come in side by side.  AA kills ~1.8 Shurikens each whatever the number sent.
  *measured* (arena, `studies/2026-12-22_shuriken_stun.md`).
- **Fighters stay together and only go in to kill air-to-ground units, wherever those are.**  Not tied to a ground group; enough of them early
  that Shurikens do not get free value.  *user*.

## Economy and the late game

- **Eco is judged by metal spent, not produced.**  *user* (2026-11-21; CLAUDE.md history).
- **Build power is only as useful as the frames there are to put it on.**  A nano turret cannot start a building: a con (or the commander)
  drops every frame and the nanos finish it.  With many small buildings (mex / wind squares) the scarce thing is frame droppers, not BP.  The
  spine + fields layout with one con per field: field nanos 42% busy, 45% of their time with nothing in reach; 5 cons at 6:00 against the line
  bot's 38, income 29-61 vs 117 m/s.  The starter line had the opposite problem (31 nanos for a line its cons built).  *measured* (eco_sim,
  `plans/core_v5_fields_2026-12-20.md`, `studies/2026-12-19_line_nano_efficiency.md`).
- **Finish what is in reach before starting more: work in progress is idle metal, and build power is local** (user 2026-12-20: "you only
  get the value out of them once they are finshed if you have 3 33% done wind tunrbines that is the same cost as 1 that is done but they give
  you nothing ... build power is not global it is a local recource").
  - Two builders on two frames finish both at T; on one frame and then the other, the first finishes at T/2.
  - A builder that walks is not building, and BP 400+ away cannot help.
  - The FIELDS opening split its builders over 5 one-builder sites.  Lone cons built nanos (62 s each against 14 s with the commander) and
    walked 20-83 s to empty fields, so 300-420 metal sat banked to 2:00.
  - Income at 3:00: 23 vs NEEDS' 35.  Builds over 20 s by 6:00: 22-32 vs 8-9.
  - Measured limit: in a metal-short opening, finishing faster on its own did little.  Three cons per frame (mex 19 -> 5 s) gave no more
    income; metal was the limit.  What cost the opening was **build power before the resources to use it**: block 1's four nanos back to back
    (~3200 E each) stalled the cons on energy 41% of 1:30-2:00.  One nano with the commander, then eco, brought 3-5 min income to NEEDS'
    level (32 / 58 / 109 vs 33 / 65 / 112 m/s, eco_sim).
  *user + measured* (`studies/2026-12-20_how_to_build_the_opening.md`).
- **Plan the opening; adapt after it** (user 2026-12-20: "in the first ~4 minutes you can get a decent idea of what the best build and paths
  are ... It is not really eco first it is at the same time.  You have cons always adding on eco and a con adding on nanos as the eco grows").
  Before ~10 cons nothing varies much (one lab, the commander, empty ground), so a fixed build with fixed paths beats rules.
  - Eco and build power grow together: cons always on eco, one con adding a nano per N finished eco items, the commander helping it.
  - STACK, eco_sim: the dynamic rules reached 33 m/s at 4:00 and 79 at 6:00.  The planned 4 minutes reached 66 / 162, level with NEEDS' line
    (65 / 158), and 20:00 rose from 7.2k to 8.0k.
  *user + measured* (`plans/stack_2026-12-20.md`, "A fixed opening").
- **Dual-use build power: the same BP should be able to build eco or army by need, so keep it concentrated where both are in reach** (user
  2026-12-20: "The same bp can both work on eco or army depending on need ... you need distrubited bp since t1 eco takes up so much area but
  you want your bp concetrated so you can do things quickly and can react").
  - FIELDS real game 6 had the eco (142 vs 110 m/s at 6:00) and no army: 0 vs 3-8k at 6-8 min, lost at 10:06.  Its BP was in the fields, out
    of reach of any lab.
  - The tension: T1 eco takes area (so BP spreads out), while reacting fast needs BP concentrated (nano columns, the classic fusion stack).
  *user + observed* (`studies/2026-12-20_how_to_build_the_opening.md`; question #49).
- **Grow the eco in ratio: metal, energy, build power, each added while it is the scarce one** (user 2026-12-20: "stay near the right energy
  metal bp ratio for the eco").  A mex adds metal, a wind energy, a nano or con BP; a resource that is being wasted is not the scarce one.  The
  BP has to be where the work is: idle cons in the spine do nothing for a field that is short of frame droppers.  FIELDS with idle spine cons
  let into the fields, the fields growing on, and no wind while energy spills (6.6k storage against a 10k metal bank):
  - eco_sim income at 12:00 844 -> 1454 m/s (NEEDS 911);
  - con idle 60-67% -> 3-28%;
  - mex + wind spend rising with income instead of flat.
  *measured* (eco_sim, `plans/core_v5_fields_2026-12-20.md` pass 3).
- **T1 eco is unit-dense, and that is what ends it.**  About 0.84 eco units per m/s (mex + wind + nanos).  At 13:00 in eco_sim: 1.45k eco
  units for 1.7k m/s, plus 0.9k army and 0.13k cons, reach 85% of a 3000 cap.  Moho / fusion give more per unit; that, not metal, is the T1 -> T2 reason under a cap.  *measured*
  (eco_sim, the army never dies there, so the real cap comes later), why not checked in a real game.
- **(open)** Why does the opponent's income sometimes run away after ~12 min (t1g_48b, 48h) while the bot leads in army?  See `questions.md`.

- **Build power defends only where it already reaches; put the first one or two units just past its edge** (user 2026-12-22, questions #80).  Nanos reclaim what
  comes into range, so a greedy opening needs no army inside the base, but frames and cons going up beyond the last nano are free kills.  1-4 Gators there took
  eco losses by 10:00 from 2,959 metal to 0 in two games.
- **A raid that cannot win outright should trim: hit what nothing covers, stay out of every weapon's range, leave** (user 2026-12-22: "it is unlikely we can out right
  kill we just want to find exposed parts of the base and trim a little bit off").  A Rascal that runs straight past a Grunt is dead in ~5 s; one that steers
  round its range passes for a minute unhurt.  Fight only clearly stronger and together: 4 Rascals for one Grunt, 8 for an Incisor.
  *user + measured* (arena, `studies/2026-12-22_rascal_micro.md`).
- **Fit the bomb line to the target** (user 2026-12-22).  At cruise speed (7.7 elmos a frame) its 5 bombs fall ~62 apart and a mex in a row
  lives with a few hp: 0 of 12 killed.  A STOP as they fall bunches them, ~70 short of the target, so it must aim ~100 past it: ~3 mexes a pass.  (Corrected
  2026-12-22: "6-10 a pass without a stop" came from bombers that started too close to reach cruise speed.)  *user + measured* (same study).
- **Stun to win a fight that is already there** (user 2026-12-22): only what the ground units can kill right now, in one small area, then out.  Bring enough for
  the whole group: 8 Shurikens turned 4 Gators v 5 from 0 of 14 wins to 9 of 14, 6 changed little.  Wider or further forward they only meet AA and fighters.
  *user + measured* (arena, `studies/2026-12-22_shuriken_strike.md`).
- **Tech is bought with energy and with where the build power stands, not with metal** (user 2026-12-22: "it should go t2 air faster").  The T2 air lab was decided at
  5:42 and stood at 10:56 because it waited for a spine slot; put beside the line's nanos it takes ~40 s.  It costs 28k energy and each T2 fighter 5.1k: 40 of
  them asked for at 2.2k e/s stopped the eco for two minutes with metal in the bank.  *user + measured* (`studies/2026-12-22_fast_tech.md`).
- **Small units held by a cheap wall, big ones not** (user 2026-12-22, a light contain): a dragon's tooth is 8 metal for 2,800 hp.  A free gap of 16 elmos stops
  every T1 vehicle and Grunt, 32 only Brutes and Januses, 48 nothing; a Mammoth drives over it.  Never let your own wall choose your attack angle: blow the gap.
  *user + measured* (`tests/engine/wall_test.py`).

- **Never stop scaling for more than about a minute, not even under attack.**  *user* (2026-12-23): build power rarely suffices to turn the whole income into army, so
  the cut eco is simply lost; losing some ground or a little eco costs less than the growth.  *measured*: a bot held at 80% army for 7 minutes grew 506 -> 650 m/s
  with 8k metal unspent while its enemy grew 461 -> 940.
- **Range is worth nothing standing still and several times the cost giving ground.**  *measured* (arena, `studies/2026-12-23_medium_tanks.md`): Banishers (range 800) that
  step back beat equal metal of Brutes or Tigers with 67-90% left; the same Banishers standing their ground lose.  Demons the same.  Mammoths lose to Brutes at equal
  metal, also with Brutes in front.  Not yet shown on broken ground or against an enemy from two sides.
- **Raids are paid for in constructors, not in buildings.**  *measured* (n6, tracking_log #52): the trickle of raiders kept the air labs on Shurikens and fighters, one constructor took
  110 s, and income stood at 350-450 for four minutes with metal in the bank.  Whatever answers a raid must not stand in the constructors' queue.
- **What you cannot see, insure against at the price of what you would do yourself.**  *measured* (mirror n15, tracking_log #54): if we could afford a silo at this income, so can they.
  1,250 metal of mobile anti-nuke against ~70k of losses.  Being blind is itself a signal: the enemy has the sky or the middle, and something is being hidden.
- **A scout that dies on the way has told you only where the danger is.**  Use that: go round by the side where none died.  *measured* (n17, n18): scouts lost on the way,
  short of the base: 18 of 20 before (n15), 0 of 8 and 4 of 27 after, and 55-100% of the base stayed in view in n18 (n15 without it: 0% from 14:00).
- **Metal becomes army only through the build power at the labs.**  *measured* (n25, tracking_log #60): a Banisher takes 30 build work per metal, so a lab reached by 1,200 build power
  turns 40 m/s into Banishers, however full the bank is.  To put S m/s into them takes 30 x S of build power at labs that make them.  A side with 2.4x the income died with 6
  Banishers and 113k banked.  A bank that grows while an army is short means: more labs and nanos, not more eco.
- **A replacement sent into what killed the last one is a gift.**  *measured* (n34, tracking_log #63): one T2 builder every 10 s for eight minutes, all shot down, 17k metal, while the same lab
  could have made a fighter every 4 s.  After the second or third loss in the same place, first remove the killer or use a kind it cannot reach (here: ground cons), then replace.
- **A rule that says "first X, then Y" must know that X can be made.**  *measured* (same game): the wait for a T1 fighter held back the builder of the only lab that makes it.
- **A unit's price includes the power plants it needs.**  *unit data + n36*: a Banisher takes 23 energy per metal, a Brute 10.  At one fusion (3,600 metal) per 850 energy/s, each 100 metal/s moved
  from Brutes to Banishers asks for 1,300 more energy/s: about 1.5 fusions, 5.4k metal, before the first extra unit.  They still killed 2.5 per metal against 0.35 for our Brutes; but switch to them
  early in a tight economy and it is the economy that pays.

- **Winning the fight is not the gain; what it lets you reach is** (2026-12-23, r1 / r2 / s1). With 1.5-2 x their army and almost no static defence in the way, every minute spent 1,300 from their buildings instead of 700
  is a minute their eco keeps doubling. After a won fight the next target is their nearest building, not the place where the fight was. The strongest group sets the line; the weaker ones come up to it.
- **Group up only for a fight** (user 2026-12-24).  Time near undefended eco is worth something only until their next unit is out; game wr2n gave away ~20 s that way.
- **What an enemy army cannot reach is not a threat, it is a chance** (user 2026-12-24): slow units (Pounder 40) and towers are metal that cannot hurt us for a while.  Go round them and take the time as eco.
- **An air force that is over the target should stay over it** (user 2026-12-24).  The dear part of a bombing run is getting there; the next drop costs one turn (~7 s), the next run another minute through the same AA.
  The plan for the second target belongs to the first pass, and the fighters go in ahead: they trade with the enemy's fighters while those have no bombers to shoot.  *arena: 3 -> 164 buildings for the same 20 bombers.*
- **Wrecks count twice** (user 2026-12-24): 3k metal left lying where the enemy can fetch it is a 6k swing.  A few rez bots before T2 pay for themselves with one won fight.
- **A lead that is not used shrinks** (user 2026-12-24: "a 1000% av lead does not instantly win game smh").  Army is only worth what it does next: with several times their army, the target is no longer the safest building but
  the one that ends the game soonest (labs, nanos, commander), and stragglers are shot on the way, not stopped for.  *measured*: ow1n and bw1 stood 5 minutes with 4 to 50 times the army.
- **An early raid is worth the expansion it stops, not what it kills** (user 2026-12-25).  *measured in eco_sim* (#280): one constructor (175 metal) killed at 4:00 costs ~2,450 metal by 8:00, 14 x its price; at 6:00 ~440 two
  minutes later.  So early: constructors first, then the ground they would build on.  The threat alone works too: the bot fell behind the user before losing any constructor, by turning metal into army.
- **A small group reaches a hole only if it never meets the army** (#279).  *measured*: teams of up to 8 taken from the front group met the enemy's army within seconds (4 buildings for 21+ units lost in two games); sent wide round
  what moves, from units the enemy is not near, they lost fewer (12 of 88) but still killed little (8 buildings).  The way there and the moment decide, not the guard at the target.
- **A raid lives under its own air** (user 2026-12-25): "If you send 8 units but can't protect them from air they should always die for free."  First win the air over the place, then send the few units.  (8 games of teams without that check: 15 buildings
  for 103 units, #279.)
- **Fighters are for what shoots the ground** (user 2026-12-26): "if they kill the shuriken and die it does not matter".  Enemy fighters over nothing of ours are let be; ours go where our Shurikens and raiders are.
- **Aircraft need room to shoot** (alt move, arena 2026-12-26): a group sent to one point bunches up; in rows of 8, 64 apart, 16 fighters won 75% of the even fights instead of 38% and lost half as many.  Same idea as combat width on the ground.
- **Units that pick their own target waste shots when they stand together** (fighters, 2026-12-25): side by side they all choose the same few.  Fighters v fighters: 200 apart on FIGHT beat a box 64 apart 24 of 24, same numbers.
- **Early raiders belong where the enemy builds next** (user's game 2026-12-25): two scouts at the edge of the expansion killed each mex half-built for 55 s; 17 buildings by 5:00, against 3 for the bot, whose scouts died inside the base.
- **What they bought says what they cannot have** (user 2026-12-26): eight Shurikens at 5:44 is lab time and metal that did not become fighters, so ours can go in.
- **Do not advance under an air you cannot answer** (user 2026-12-26).  If the units die anyway, let it be near our side, where the wrecks are ours.
- **Show on one side, go in on the other** (user 2026-12-26): AA follows what it has seen, and aircraft cross the map faster than trucks.
- **Give the enemy cheap chances to make a mistake** (user 2026-12-26): three units where their army is not demand an answer.  Too much opens another place, too little lets them hit eco for free.  *measured*: parties to 800 metal from 7:00 killed
  something in 70% of cases with less than their own metal within 1,500, in 16% beside the army; they drew about 2.3 x their metal (`studies/2026-12-26_free_tests.md`).
- **What is free depends on what you make** (user 2026-12-26): count a loss in seconds of army production.  Three Gators are 3 s at 9:48 and over a minute at 4:30.
- **An enemy that turns to help is not on its way to our base** (user 2026-12-26, NEEDS 7:18): a small fight on a raid's way is worth the seconds it takes from them, if our units are as fast and can leave.  A few seconds more to build is the difference
  between no damage and some.
- **What is behind you and no faster does not count** (user 2026-12-26, mirror 11:39): keep moving and do damage on the way; only air, towers ahead or units cutting you off can stop it.  Look at speeds and at who can be where you are going, not at who is near.
- **Medium tanks can go and look** (user 2026-12-26): few things catch them, they have the health to turn round, and they trade well going back.  With fighter control a thinly scouted way in is acceptable.
- **Far ahead, take the safe target** (user 2026-12-26, NEEDS 10:35): the commander or the labs end it sooner but can throw the game; cutting eco and expansion cannot.
- **Shurikens beside tanks count for far more than alone** (*measured*, arena 2026-12-26): 2.5k of ground beats 5k with 10 Shurikens and no AA, 15 against 4 AA; each one beyond ~1.3 per AA unit is worth ~300 metal of tanks.  8 into 4-6 AA die for nothing.
  Sent in before the tanks meet they save more of ours (68% left against 47%) (`studies/2026-12-26_clock_paper_arena.md`).
- **Go round the build power** (user 2026-12-26): labs and nanos are the most valuable target and the hardest, because they answer a push with what stops it while it goes on.  Raids pass wide of them, to the eco behind.
- **Split off a raid only when the main fight can spare it** (user 2026-12-26): enough to be a real threat, not so many that the middle falls, for with it goes the reclaim.
- **A raid that is chased is still working** (user 2026-12-26, UPG 12:00-13:18): nine units killed ~470 metal of eco, then pulled 14 Incisors out of the lab area across the map and killed 8 of them on the run, longer range against a strung-out chase
  (`studies/2026-12-26_paths_to_value.md` section 5).  Run away from their army, not home, and come back in where nobody is left.
- **Each kind of unit has its own ground** (user 2026-12-26, UPG 11:36): Banishers make the lead but only ever fight at the edges, they cannot dive; assault units (medium tanks) may go into a position.  An army's total strength does not say where it may go: ask it of the units that would go in.
- **Labs are the worst target while the eco at the sides is open** (user 2026-12-26).
- **A fight is decided by who has army left when the smoke clears, not by the trade** (user 2026-12-26).  Units trade about the same wherever they fight; what differs is who keeps coming.  *measured*, 627 fights: the middle one kills 0.8-1.0 metal per metal lost whoever is favoured, but the side that can bring 1.5 x more
  within a minute has more army there afterwards in 60-75%, the other in 23-34% (`studies/2026-12-26_paths_to_value.md` section 9).
- **Look about 20 s past your arrival, not a minute** (user 2026-12-26: "in 60 seconds the eco could have almost doubled").  *measured*: at 5-8 min an army grows x1.26 in 20 s and x1.78 in 60 s.  In a fight already going, see who is there; for one still to come, travel time + 20 s tells who will have army left (0.78-0.80; who is near it now 0.52-0.55).  `studies/2026-12-26_paths_to_value.md` section 10.
- **Raid the edges of their eco** (user 2026-12-26): it is the softest target and it is where they build next.  *measured*, 25 of the user's raids: 84% at the outermost third of the known eco and build power (chance 33%; some of that is only that who comes from outside meets an edge first).  They lost 35% of their units there; they did not kill more in the first minute.  `studies/2026-12-26_what_a_place_is_worth.md`.
- **A door has to be open when you arrive, not when you leave** (Blitz game 9:36: the bot counted who stood at the labs, 170 against 353, and drove into who came).
- **Fight for area near the enemy; the middle is where you can swap sides fastest** (user 2026-12-26).  *measured*, even armies: holding under 5% of their half, 1,000+ of their eco dies in the next 2 minutes in 8% of looks; holding 20% or more, in half.  Count it net of what they hold of ours, or the answer is always "behind their base".  `studies/2026-12-26_map_control.md`.
- **Own the ground round your own base first** (user 2026-12-26: "you never want to let anything ~1300 elmos near your base for free"): what the labs make answers there, the front is never called back (tried, 2026-12-26: 56 tanks called home, and the raids walked round where they had stood).  Answer with the units on their way to the front, not with the front: pulling units off a place costs the control they gave, which is also the price of a raid party.
  *measured*, 18 games: a group that gets that near costs the user 590 of eco, the bot 1,500; where a little of that ground is the enemy's on the control map, eco dies in the next 30 s in half of the looks, else in one of ten.
- **The front stands on the edge of the ground you control, and shifts along it** (user 2026-12-26): units 4,000 forward still guard the base, for the enemy has to go through them or a much longer way round.  Behind the edge they do nothing.  When a group sets off to go round, a part as big as it moves sideways to
  be there first, the rest spreads out; nobody chases.  Once they are round, only air can still answer.  `studies/2026-12-26_map_control.md` section 10.
- **No army value does nothing: it fights at the edge, covers a raid, puts pressure on, or raids** (user 2026-12-26).  Standing in ground you control changes nothing; fighting at its edge can widen it and opens more raids.  The enemy never steps onto your ground for free.
  Who raids is what the edge can spare, never the whole front: in game 4 the main group left the edge three times for the same five buildings and 78 of 126 units lost were lost on those raids.  *Not proven by numbers* that fighting at the edge gains ground: the control map cannot tell "at the edge" from "stronger" (`studies/2026-12-26_map_control.md` 11-12).
- **Win the middle, then raid out of it** (user 2026-12-26, mirror 7:54): once the middle is won the new units keep it, and a few of those already there go round to the edge of their eco.  *measured*, one game: 16 tanks (24% of the army) killed 13 construction units; mexes they finished per minute went 34, 23, 3, 0, 0.  The middle weakened meanwhile and it did not matter: the way from it to our eco was long.
- **Each side has one budget** (user 2026-12-26): what they send at a raid is gone from the middle.  Taking the same out of both sides helps whoever is ahead, so a raid out of a won middle is good whether they answer it or not.  *measured*, one game (the user's) and 190 raids: raids the budget calls open lose 49% of their units, the others 77%.  `studies/2026-12-26_user_mirror2.md` 5.
- **Giving up the turn is not going home** (user 2026-12-26): when their air is up or nothing is left, the main group backs off and one or two units try the open ground, to see whether they are let.  `studies/2026-12-26_user_mirror2.md`.
- **To hold ground you have to see past it** (*measured*): the bot saw 80-90% of the 1300 round its base and 13-30% of the 1300 beyond; a fast raid showed up 12 s from the buildings.  Radar that covers where you stand is not a warning; radar that covers where they come from is.  `studies/2026-12-26_map_control.md` section 7.
- **You do not control ground you cannot see** (user 2026-12-26): you cannot answer what you do not know of.  Radar over all of it all the time, brought up by a few cons as the ground grows; a few air scouts to look for
  what slipped past.  A person can fill the holes by keeping track of what the enemy can have; a bot has to look.  `studies/2026-12-26_vision.md`
- **The front may take about three steps back to crush a raid, then goes forward again at once** (user 2026-12-26, softening "never call the front back"): no long chase, no staying home.  What you give up is ground
  further out in the middle, to keep the ~1300 round the base: pull units from the front when you would otherwise lose that.  "You always want to try and go forward as much as you can but sometimes you can't."
- **A front keeps raids out by where it stands, not only by its size** (user 2026-12-26: "use the front to prevent raids from ever getting to our side"): one lump shuts its own side and leaves the other open.  *measured*, 12 games: raiders came in within a minute
  in 23% of the moments when no way past the front was open, 78% when the quickest way past cost them under 5 s, also with fronts of the same size.  *Paper only*: a big front in two halves shuts 63% of moments, as it stood 37%; a small one should not be split.  `studies/2026-12-26_front_control.md`
- **New tanks walk to the middle; the side is chosen on the way** (user 2026-12-26): from the middle they reach either side soonest.  *measured*, one game: 99% of the new tanks.  `studies/2026-12-26_many_fronts.md`
- **A raid is never reinforced; the next one is** (user 2026-12-26): it is too deep, with their tanks between it and you.  Keep the pressure with a new raid out of the front, at another open spot.  A raid that has done its damage is spent: back in if a good target is in reach, out if a way is open, nothing is sent for it.
- **The middle is worth nothing in itself: it is time and warning, and you spend it to get ground near their base** (user 2026-12-26).  A closed map slows every way to your side and shows what is coming, so you can send just enough there.  Being pushed back some way costs nothing while there is a lot left in front of them.
  *measured*, six games: when the user split off a raid the middle was left at 0.4 to 5 times what it faced, but at our own ring we would have been ahead in 11 of 11 had all of theirs pushed.  `studies/2026-12-26_many_fronts.md`
- **When you lose a group, look for it at once** (user 2026-12-26: "when I miss a group I go look for it with that scout").  *measured*, 36 games: a lost tank is in the 10 likeliest squares 84% of the time after 9 s, 36% after 30 s.  `studies/2026-12-26_air_and_trust_maps.md`
- **The air decides even ground** (user 2026-12-26: count our air before letting a group go by).  *measured*, 1,763 fights: about even on the ground, we had more left in 62% with the better air, 20% with the worse.  Same file.
- **Air can do a job where it does not have control** (user 2026-12-27: "air units die very very quickly, I just need to be able to kill whatever is trying to stop my raid").  *checked*, one raid: 15 fighters for 13 aircraft, and the raid took 16 buildings.  `studies/2026-12-26_air_and_trust_maps.md`
- **Fighters lose over enemy AA, whatever their number.**  *measured*, 92 fights: 2 lost for 1 with 4.4x their fighters; over our own AA 0.5 for 1.  Go in there for a purpose, not for the trade.  Same file.
- **Win the air with fighters, then spend it on air-to-ground** (user 2026-12-27: "the atg is just what you do with a won air").  *measured*, 36 games: near the enemy it dies within 15 s in 45% where they have twice our fighters, 10% where we have twice theirs.  Fighters are replaced every minute, so lab time is the real stock.  `studies/2026-12-26_air_and_trust_maps.md`
- **An air fight is won by who is already there; the air is held by who can come** (user 2026-12-27: "air fights happen much faster than ground fights").  *measured*, 36 games: fighters within 6 s tell who wins (0.80-0.90), within 20 s hardly (0.61-0.67).  But air-to-ground where we have more now and they have more in 20 s still dies at 44% in 15 s: in and out, do not stay.  Same file.
- **Their ground AA decides T1 or T2 air; judge air by what a win lets you do, not by the duel** (user 2026-12-27, refining "T2 air once we can afford it": little AA = mostly T1, lots = T2 for the health and speed; always at least one T2 air lab for scouts, transports, air cons).  The same day (user 2026-12-27: T1 fighters "might be able to win the air a little bit easier but then it is much harder to do anything with a won air ... it is bait").  *measured*: at equal meq T1 wins head-on (a T2 is worth 1.6 T1 and costs 2.34), but 10 fighters over one flak truck: 2 of 10 T1 come out, 8 of 10 T2; one T1 AA unit never kills a passing T2.  T2 labs can go straight to Wasps, T1 labs have to be swapped.  `studies/2026-12-27_t1_v_t2_fighters.md`
- **Air control = you can kill everything that would kill your air** (user 2026-12-27): first their fighters, then the AA on the ground, with Shurikens or Wasps.  *measured*, 36 games: with our fighters ahead, air-to-ground near the enemy dies within 15 s in 11% where there is no AA, about 80% where there is AA it cannot stop.  `studies/2026-12-26_air_and_trust_maps.md`
- **Air that defends is counted in time: they have to be dead before they are 1,300 from the base** (user 2026-12-27).  *measured* in the arena: 12 Brutes seen 3,000 out take 28 Wasps from the base, seen 4,000 out 11 (by the rule); 2 Mammoths 5.  Fast groups need early sight or Wasps already out in front; 20 Blitz seen at 3,000 cannot be stopped from the base.  `studies/2026-12-27_tanks_that_shoot_air.md`
- **Stop them growing; how much you kill matters less** (user 2026-12-27: "if you stop the enemy expanding the game is over even if you just killed a little bit").  Go for the cons where they expand, and go back to that spot so it is never rebuilt.  Their core is for a nuke or artillery, not for tanks.  *measured*, one game: of what they were short 3 minutes later 78% was never built, 22% killed.  36 games, association: 10% more of their cons killed goes with a 22% bigger eco lead, value killed with none.  `studies/2026-12-27_what_is_worth_fighting_over.md`
