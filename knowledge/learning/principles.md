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
- **D-gun: approach a commander on two arcs, few units on any line from it, from all sides at once (flanking damage).**  *user*; *idea* (the bot's
  pincer is untested against a real D-gun).

## Reclaim

- **Reclaim is the comeback and snowball mechanic; fights make the fields.**  The main group fights to create wrecks and to hold the field.
  *user*.
- **Resurrect at the front; reclaim in bursts to pay for something.**  In the user's Mariposa game (2026-12-16_07-22-36): 2 rez bots at 7:00, 6 at
  10:00, 20 at 14:00, almost all on RESURRECT; 187 units / 24.5k metal raised in a 16-min game with 42k produced -- at 14-16 min ~4k a minute,
  about the whole income.  The bots worked their own side first, then followed the fight onto the middle field.  The opponent had no rez bots
  until 12:00.  *measured* (rez_study_log.lua).
- **The user controls a contest with MOVE orders, constantly re-issued, units moving ~80% of the time, ~650-1000 from the nearest enemy.**
  1,000-2,000 MOVEs a minute for 45-115 units; FIGHT 2-10%.  *measured* (order_log.lua, same game).

## Air

- **Fighters stay together and only go in to kill air-to-ground units, wherever those are.**  Not tied to a ground group; enough of them early
  that Shurikens do not get free value.  *user*.

## Economy and the late game

- **Eco is judged by metal spent, not produced.**  *user* (2026-11-21; CLAUDE.md history).
- **(open)** Why does the opponent's income sometimes run away after ~12 min (t1g_48b, 48h) while the bot leads in army?  See `questions.md`.
