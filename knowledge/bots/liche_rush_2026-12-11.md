# LICHE_RUSH: 2 Liches from 8 commanders, solars only (2026-12-11)

User: "With 8 commanders you start with 8k metal and +16 m/s. That is more than enough to build 2 Liche at the start of the game. What limits
you is bp and energy ... Use solors for energy so it is map independent ... Just get 2 Liche as fast as possible with 0 mexs and only solors
and 8 commanders. I did some very rough math and I think you can do it in 3.8 minutes."

**Result: the 2nd Liche at 2:54 game time** (twice), after two changes from the user's review: the solars packed on a diamond lattice, and
the team merge run with the game paused (it used to take the first ~13 s of game time with the commanders standing still). Before them: 3:05.
Bot: `bots/supreme/candidates/LICHE_RUSH` (one scripted widget + `spawns.json` + `liche_model.py`); with 3 mexes `LICHE_RUSH_MEX`: **2:47 / 2:48**.

## The numbers that decide it

| Unit | Metal | Energy | Build time | BP |
|---|---|---|---|---|
| armcom (x8) | | +30 E/s, +2 m/s each | | 300 each = 2400 |
| armap (T1 air plant) | 650 | 1,100 | 5,450 | 150 |
| armca (air con: the only T1 con that can place armaap) | 110 | 2,100 | 5,000 | 50 |
| armaap (T2 air plant) | 2,900 | 29,000 | 32,000 | 600 |
| armliche (x2) | 2,200 | 46,000 | 73,000 | |
| armsolar | 155 | 0 | 2,600 | +20 E/s |

The chain costs ~8.1k metal and ~124k energy. Start: 8k metal, 8k energy, 240 E/s, 16 m/s. **Energy binds**: the solars are the
whole game. Metal binds at the very end (each Liche is 2200 m : 46000 E), and a solar's 155 metal comes back when it is reclaimed. So the
plan builds more solars than the metal allows, then eats them back while the 2nd Liche builds. BP is close to binding in the first minute:
building ~36 solars and the T2 plant takes ~420 commander-seconds of the ~480 available.

## The model (`liche_model.py`)

A resource-flow model: build progress = BP / build time, cost paid in proportion, the chain paid before solars, storage caps the bank.
Best: 36 solars, 15 eaten back at the end, **2:42 after control** (2:50 game time with the merge). Without the solar reclaim the best is 23 solars
and 3:00. With the harness's old 4.5k start bank (below) the best was 4:13.

## Real games (vs INACTIVE_BOT, `--per-side 8 --server single`, Supreme Isthmus, flat clearing at 10688,1856)

| Game | Change | 2nd Liche (game time) | Solars built / eaten |
|---|---|---|---|
| 1-2 | first version | 4:43 | 31 / 0 |
| 3 | solar reclaim gate fixed | 4:32 | 31 / 1 |
| 4 | order-lag grace (see below) | not reached by 5:00 | 35 / 0 (stuck frames) |
| 5 | no frame work once metal binds; frames reclaimed first | 3:07 | 30 / 9 |
| 6-8 | 28 / 42 solars; 88-elmo grid | 3:14 / 3:07 / 3:05 | |
| 9 | solars go on into the Liche phase until metal binds | **3:05** | 35 / 16 |
| 10 | reclaim earlier (metal < 300 and bank > 60%) | 3:15 (dropped) | 34 / 15 |
| 11-12 | **merge paused** (bot starts at frame 2) + **diamond solar lattice**, ring 140 | **2:54, 2:54** | 35-36 / 15-17 |
| 13 | same, 42 solars | 2:55 | 35 / 18 (metal closes solars at ~35 either way) |

In the 2:54 games: T1 air plant started 0:03 (BAR's commander spawn-in; from frame 2 the orders wait ~3 s), done 0:06, air con 0:09, the
T1 plant eaten 0:14, T2 plant 0:14 -> 1:06 with 35 solars up, 1st Liche 1:49-1:51, 2nd 2:54.

## Three mexes: `LICHE_RUSH_MEX` (user: "the build stalls on metal ... spawn closer to the mexs and take 3")

Same widget with `MEXES = 3` (spots from BAR's game rules params `mex_count` / `mex_x<i>`, the 3 nearest the ring; the commander nearest each
builds its mex while the others build the T1 air plant; no solar within 48 L1 of a mex square). The ring stands beside the back trio
(10176,560; a search over the terrain file: flat, no trees, each mex in reach of a ring commander, 49 solar sites). A mex there is +2.3 m/s
(spot 2300 x 0.001) for 50 m + 500 E and 3 E/s. Model: 162 -> 156 s (39 solars, 12 eaten).

| Game | 2nd Liche | Solars built / eaten |
|---|---|---|
| LICHE_RUSH_MEX | **2:48, 2:47** | 37 / 12, 36 / 12 |
| LICHE_RUSH_MEX, 40 solars | 2:48 | 37 / 17 |
| LICHE_RUSH (same batch) | 2:52 | 34 / 16 |

The mexes are up by 0:10; the T1 plant finishes a second later (5 commanders on it, not 8) and the T2 plant ~3 s later, but fewer solars
have to be eaten back at the end. ~5 s faster, as the model said.

## 6 commanders, ONE Liche, 3 mexes: `LICHE_RUSH_6` (`--per-side 6`)

LICHE_RUSH_MEX with `LICHES = 1`, a 6-commander ring (radius 140) beside the same trio, start bank 6k. Model: 135 s + 3 s spawn-in with 25 solars
(4 eaten); without mexes 143 s; 2 Liches with 6 commanders 219 s.

| Solars | T2 plant done | The Liche |
|---|---|---|
| 20 | 1:16 | 2:34 |
| 22 | 1:15 | 2:33 |
| **25** | 1:14-1:15 | **2:28, 2:29** |
| 30 | 1:32 | 2:40 (the extra solars delay the plant) |

## 4 commanders: one Liche (`LICHE_RUSH_4`), two Abductors (`ABDUCT_RUSH_4`) -- `--per-side 4`

Start bank 4k. Model, one Liche: 212 s + 3 with 3 mexes (15 solars), 253 s without mexes. Two Abductors (armdfly: 320 m, 10,000 E, 19,000
build time, from the same T2 air plant): 137 s + 3 (19 solars).

Two widget fixes came out of it (shared by every copy; the 8- / 6-commander games never reach these cases):
- **The plant crew.** With 4 commanders, 3 went to the mexes and 1 built the T1 plant alone (0:17); with 3 in the ring none was left and the
  plant was never built. Now at least 2 ring commanders build the plant and spare mex spots are queued on the mex builders.
- **Metal runs out during the T2 plant.** With 4k, metal hit 0 at 1:29 while the energy bank filled to its cap and overflowed for 45 s. Solars
  now close, and the solar reclaim starts, from the T2 plant on (it was the Liche phase only).

| 4 commanders | Product | T2 plant done | Done |
|---|---|---|---|
| ring of 4, 12 / 15 solars | 1 Liche | 1:52 / 1:56 | 4:07 / 3:55 |
| **3 ring + 1 remote**, cap 18 / 22 | 1 Liche | 2:05 / 2:17 | **3:43** / 3:45 |
| **ring of 4, 19 solars** | 2 Abductors | 1:57, 1:57, 1:58 | **2:36, 2:38, 2:42** |
| ring of 4, 15 solars | 2 Abductors | 1:52 (and one slow start: 2:35) | 2:37 (3:33) |
| 3 ring + 1 remote, cap 22 / 18 | 2 Abductors | 2:11 / 2:06 | 2:43 / 2:47 |

With 4 commanders and a Liche, metal binds and the **remote spawn pays** (~12 s): its 3 mexes (+6.9 m/s) are worth more than its build power in
the ring. For 2 Abductors (640 metal) energy binds and the ring wins. One Abductor game started slowly (3 solars by 0:48, the mexes late) for
reasons not looked into: 3:33 instead of ~2:37.

## The human build card: `LICHE_HUMAN` (user: "a human executable build, with simpler rules ... with check points so a person can do it")

A widget that plays ONLY these rules (fixed groups, triggers a player can see: the metal / energy bars and the buildings), so its time is what
a person following the card gets. Same spawn as LICHE_RUSH_MEX (ring of 8 beside a mex trio). **2:52 in both games** (the optimized bot 2:47-2:49).

| When | Do | Checkpoint (game time) |
|---|---|---|
| 0:00 | The commander nearest each of the 3 mexes builds it. The other 5 build the T1 air plant together in the middle. | mexes 0:09 |
| T1 plant up | Queue 1 air con; the 5 assist the plant. | T1 plant 0:07, air con 0:11 |
| Air con out | The 5 reclaim the T1 plant; the air con builds the T2 air plant on the same spot. | T2 plant placed 0:15 |
| T2 placed | 1 commander + the air con assist the T2 plant. Everyone else builds solars, packed (corners interlocking), nearest first, a few steps at most. | |
| Energy bar full | Move one more solar builder onto the T2 plant (it stays there). | ~0:45, ~1:05 |
| Metal below 600 (first time) | No more new solars, ever: solar builders finish the one in hand and assist the T2 plant. | ~1:15, ~39 solars |
| T2 plant up | Queue 2 Liches. Everyone guards the T2 plant, except 2 commanders: whenever metal is empty and energy is not, each reclaims its nearest solar. | T2 plant 1:13-1:15 |
| | | Liche 1 2:02, Liche 2 **2:52**, ~12 solars eaten |

Tried on the way: rules v1 (3 or 4 commanders on the T2 plant all the time, solars stop when the T2 plant is up): 3:14 / 3:23 -- the energy bank
sat at 0 (the extra plant builders added nothing) while metal floated to the end (2.2k unspent at 1:15). 2 on the plant with solars to
"metal below 600": 3:06, but the builders only used sites in reach of where they stood, ran out at 26 and stood idle; a person would walk a few
steps (sites to 250 out: 39 solars).

## Commanders away from the ring (user: "7 commanders part of the circle and 1 spawn on a different spawn and build the mexs and then solars ... I don't think you need all the bp")

The widget handles it with no new option: a commander with fewer than 2 others within `RING_R` (450) is REMOTE. It takes the 3 mex spots
nearest it (`REMOTE_MEXES`), builds them, then builds solars from where it stands; once metal binds it eats them back. It never helps the
plants. The solar cap grows by `REMOTE_SOLARS` (10) per remote. Remote spawns: the back-side trios at 11568,5088 / 9760,4320 / 7520,1232
(standing spots that minimise walking to their 3 mexes); the ring drops slots not needed to reach its own mexes.

| Ring + remote | T2 plant done | Solars built / eaten | 2nd Liche |
|---|---|---|---|
| 8 + 0 (LICHE_RUSH_MEX, sites in reach) | 1:08-1:09 | 36-37 / 12 | **2:47, 2:48, 2:49** |
| 8 + 0, sites to 250 (`SITE_R`, short walks) | 1:10 | 38 / 13 | 2:53 |
| 7 + 1, sites to 250 | 1:16 | 39 / 11 | **2:48** |
| 6 + 2, sites to 250 | 1:22 | 42 / 5 | 2:54 |
| 7 + 1 / 6 + 2 / 5 + 3, sites in reach only | 1:13 / 1:22 / 1:31 | 33-35 | 2:52 / 3:02 / 3:16 |

**No gain.** One remote ties the best 8-ring games; two or three are slower. Build power is short in the first minute: the ring has to
build the T2 plant AND ~36 solars, and each commander taken away makes the plant ~4-8 s later. The remote's extra metal (+6.9 m/s) is not
what binds once the ring's 3 mexes are up (only ~12 solars are eaten back), and a lone commander makes its own solars no faster than it
would in the ring. With only in-reach sites, 7 ring commanders run out of sites (36) and metal floats (1000+ m unspent from 1:14 to 2:30).
Build power is slack only in the Liche phase, when the plant's 600 BP + 3 commanders can spend the whole income.

## Solar packing (user 2026-12-11: "Arm solars can be placed very close next to each other they just need the blueprint placed down")

armsolar's yardmap is `yyoyy yoooy ooooo yoooy yyoyy` (5 x 5 cells of 16 elmos): only a diamond is solid. Engine probe (TestBuildOrder
round a placed frame, on the 16-elmo build grid): another solar's centre is allowed wherever |dx| + |dz| >= 80. On empty ground every
offset tests free -- the limit only shows once a frame exists, hence "the blueprint placed down". The densest lattice is (48, 32) x (32, -48):
3328 elmo^2 a solar against 7744 for an 88 grid (2.3x). With the commanders on a ring of radius 140 round the plant, 48 sites are within
175 of a commander's standing spot (build distance 145 + solar radius 40) and clear of the plant's square and the commanders: nobody walks.

## Team merge, paused (`single_client.py` MERGE_WIDGET)

The host pauses at GameStart and steps the merge from `Update` (joins and shares are processed while paused), then unpauses: 0 game frames,
~0.5 s real, the bots start at frame 2. Two traps: a `/team d` sent before Single Control has turned cheats on is silently refused (the first
donor was skipped until the merge waited for `Spring.IsCheatingEnabled()`; joins are also re-sent every second), and the merge waits until
every team has its commander.

Game-to-game noise is about +-5 s. Milestones in the 3:05 game: T1 air plant 0:17, air con 0:19, T2 plant placed 0:24 and done 1:18,
1st Liche ~2:08, 2nd 3:05. Both banks were at 0 when the 2nd Liche finished.

What went wrong along the way:
- **Order lag.** In single-client mode an order takes up to ~30 frames to show in `GetUnitCommands`. A job check that reads the queue at once
  thought every new REPAIR / RECLAIM had been dropped. Solar builders churned, and a reclaim target was never released, so only one solar
  was ever eaten. Each role now has a 45-frame grace.
- **LOW-priority frames starve.** BAR's builder-priority gadget gives LOW builders only what the HIGH ones leave over. Once metal hit 0,
  three half-built solars could never finish, and their builders sat on them for 3 minutes. Now the first time metal falls below 150 in the
  Liche phase, solar work stops for good, and the reclaim eats the frames first.

## Harness fix: team mode lost ~3.5k of the 8k start bank

`single_client.py` merges each side's 8 teams into the leader by sharing their resources. The leader's storage was 1000 + 7 x 500 (the given
commanders), so the donors' 1000-metal / 1000-energy shares overflowed: **the leader started with ~4.5k, not 8k** (SUPREME's games from
2026-12-10 included). In a real 8-player team each player keeps its own 1000 (BAR's `game_team_resources`: storage = max(1000, the
`startmetalstorage` option, commander storage)). Team mode now sets `startmetalstorage` / `startenergystorage` = 500 N + 500, so the
leader holds N x 1000 after the merge. Checked: `[LICHE] init ... metal 7926/8000 energy 7690/8000`.

## Not done / ideas

- Reclaim the air con once the T2 plant is up (+110 m, ~2 s); advanced solars from the air con (80 E/s for 350 m + 5000 E: roughly even
  over a 3-minute horizon); a layout where each solar commander stands in a 3 x 3 block of 8 solars it reaches without walking.
- The Liches do nothing yet: they hover over the plant.
- The air con could place the T2 plant beside the T1 plant instead of waiting ~5 s for it to be eaten (the bank had room then, so little to gain).

## LICHE_HUNT: winning the 8 v 8 vs BARb (games 1-31, 2026-12-11)

Run: `python bot_testing.py --bot1 bots/supreme/candidates/LICHE_HUNT --bot2 AI:BARb --per-side 8 --server single --end-minutes 10`.

**Harness (team mode vs a native AI):** `--bot2 AI:BARb --per-side N` now works in single mode: side 1 is N BARb teams (each its own
commander, NOT merged, on the map's own starts, no automation widgets); the game ends when all N of a side's commanders are dead
(`[WINNER]` -> game_over). The merge runs paused (0 game frames). Team 1's stats / tracker see one BARb team only.

**The bot** (shared widget options, all on for LICHE_HUNT): ring of 6 on the front trio, 2 remotes across the isthmus (mexes + 3 LLTs each);
T1 scout from the T1 air plant; T2 queue Liche, Oracle, Highwind x2, Liche; then the plants build Oracle (always one; up to 3 while no enemy
build power is known) > T2 air con > Highwinds (as enemy air is seen) > Roughnecks; no Liche rebuilds.
- **Liches** hunt labs all game: targets are value points (bomb_run's bombing-point idea: what one bomb kills, x5 air lab, x2.5 lab, x2
  build power, commanders x0.4 only), score / (1 + distance / 6000) / (1 + AA). A drop chains straight to the next target; on-the-way drops
  (bomb_run's EnRoute, 4 s leeway, target >= 200 ahead, also on the way home); when it would arrive 0.5-3 s early: STOP, wait 0.5 s, attack
  again. Re-target at 1.3x. Flee 3 s straight on from a commander's death; home for repair at < 30% (rez bots + commanders repair a landed
  Liche), round known ground AA.
- **Gunships** (Roughnecks) clear bases: AA first, then cons / nanos / labs / commanders; squads of 2 x AA + 0.5 x BP (2-6), MOVE / ATTACK
  only (never FIGHT); a cleared base keeps one gunship only while it has mexes / winds; idle ones fly to the stalest area. No build power
  known -> commanders and buildings, and a whole-map search.
- **Highwinds**: one escort per Liche (enemy side only), one per gunship squad (enemy side), the rest hunt enemy aircraft.
- **Scaling** after the queue: the T2 air con builds a 2nd T2 plant, then fusions when energy is short; the T1 air con advanced solars / nanos;
  every spare ring commander helps ONE frame (the T2 con's first); a bot lab makes 4 cons (mexes) + 3 rez bots.

**Measured** (`python tests/engine/liche_test.py`, the Liche order drill on Full Metal Plate):

| Order scheme | Drop every |
|---|---|
| ATTACK the next target the moment it fires | 10.3 s (9 s reload) |
| shift-queued ATTACKs | 11.6 s |
| fly 1500 straight on, then back (the first hunt version) | 19.8 s |
| AREA_ATTACK / FIGHT | never drops |
| targets 2200 apart, plain | 12.3 s (every other pass missed) |
| same, STOP + 0.5 s + ATTACK when 0.5-3 s early | **9.0 s** |
| STOP + ATTACK in the same frame | no effect |

Game files: a Liche hit does **3150 to commanders** (3700 hp; `damage.commanders`), 5625 to the rest, AoE 280, no self damage. A
commander's death explosion: AoE 700, 5000 damage falling to 0 at the edge -- a Liche diving low within ~200 is wrecked.

**Results** (single games; they swing a lot):

| Game | Change | Commanders dead by 10:00 | Labs |
|---|---|---|---|
| 7 | first working hunt | 4 | - |
| 15-16 | value points, chain drops, no waiting | 4 (game 16) | 21-22 |
| 20-22 | STOP timing, escorts, commanders after the lab pass | 3-6 | 17-22 |
| 23-25 | the pair (2 Liches snipe together) | 1-5 | 4-19 |
| 26-29 | gunship base squads, labs-only Liches, MOVE-only gunships | 3-5 | 19-22 |
| **30** | one scaling frame at a time (2nd T2 plant 8:33) | **7 by 7:33** (4 in 20 s by 15 gunships) | 26 |
| 31 | + whole-map search | 2 (gunships fed in by 2s and died: 28 built, 28 lost) | 26 |

| 32 | Liches never share a non-commander target; gunships on AA in pairs; LLTs before mexes / winds | **5 by 7:24** | 18 |

Last round (user, after watching game 30: "pretty good on the air side"): the Liches know each other's targets (main and on-the-way) and only
share a commander; a gunship squad of one holds short of an AA target's reach until a second is there; armed buildings (LLTs) are their own
tier, before mexes / winds. Game 32: 13 drops on 13 different targets, 5 commanders dead by 7:24.

Keeping the copies in step: LICHE_RUSH/macro_controller.lua is the one source; edit it, then `python bots/supreme/candidates/sync_liche.py`
(rewrites LICHE_RUSH_MEX / _6 / _4, ABDUCT_RUSH_4 and LICHE_HUNT with their own CFG lines and compile-checks each).
Replays kept: `replays/2026-12-11_11-24-02-201_...` (game 30, 7 commanders by 7:33) and `replays/2026-12-11_11-45-04-831_...` (game 32).

Open: squads big enough for the real AA (game 31: 28 gunships built and lost in pairs), the last commander off the mex spots (game 30),
the 3rd-plus commanders the gunships cannot reach in time; not yet tried on another map or vs anything but BARb.
