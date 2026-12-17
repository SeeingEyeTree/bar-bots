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

## Fighting

- **Lines out-shoot blobs** -- an instance of *combat width* (`concepts.md`).  In real-engine fights of ~50-100 Incisors a side, a blob fires ~0.55 of the time it has an enemy in range, a 1-deep
  line at 0.95x range ~0.69, and the line won 18 of 18 fights against an equal blob, keeping 29-52% of its value.  The blob's loss is mostly "no
  target" -- the units behind cannot shoot through their own.  *measured* (combat arena, 2026-12-16).  In small fights (12-33 units) every
  control style fired ~0.62-0.70: the formation matters once the group is large.
- **Target switching costs shots.**  Re-picking a random target every 0.5 s fired 0.52-0.62 vs 0.79 for a steady focus.  *measured* (arena).
- **The user's units fire 0.48-0.77 in a contest; the bot's 0.12-0.57.**  *measured* (tracker `fire_duty` on the user's Mariposa game and the
  bot's games).
- **A fight goes in bursts.**  Fight with every gun in range, pull back a little for a few seconds (resurrected units join), fight again; push on
  once 2x the local enemy; stop pushing when critical mass is lost.  *user*.
- **Brutes get stuck on each other and on wrecks in big groups: keep lines at most ~4 deep.**  *user*.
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
