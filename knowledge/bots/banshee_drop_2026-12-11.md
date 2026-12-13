# BANSHEE_DROP: the user's Banshee / Tick / Centurion / commander-drop game as a Supreme bot (2026-12-11)

User: "I think the lich hunt bot is a decent base but it hits kind of late and has very poor macro. Take a look at the most recent replay. I
tried to play a game that I want to imitate." The plan the user approved: SUPREME's spots eco + a new army module ported from LICHE_HUNT's
hunt code; 8 v 8; the front copies the replay (Centurions push into bases, commanders follow and build forward labs).

Bot: `bots/supreme/candidates/BANSHEE_DROP` (one config file + `spawns.json`). Code: `bar_framework/spots/opener_groups.lua` and
`bar_framework/spots/army/*.lua` (army.lua lists the modules). Run:
`python bot_testing.py --bot1 bots/supreme/candidates/BANSHEE_DROP --bot2 AI:BARb --per-side 8 --server single --end-minutes 10`,
read with `python army_report.py` (and `supreme_report.py` for the eco).

## The replay (2026-12-11_19-36-00-936, Supreme Isthmus; the user + 8 inactive teammates taken at 0:01 vs 8 hard BARb)

Read with a playback widget, now `replay_study_log.lua` (`replay_logs.py <demo> --out <dir> --log-teams "" --extra replay_study_log.lua`).
User coordinates; the harness's side 0 is the mirror (12288 - x, 12288 - z).

- **Spawns:** AIR group of 4 at ~(2600,8000): the air plant at 0:10, then they guard it all game and build solars round it. FRONT pair (4680,7170)
  + (4960,7410): a bot lab at 0:14. POST single (5380,8420): mexes + 2 LLTs, then it walks forward from 1:00. BACK singles (720,7200) and
  (2110,11720): mexes and solars.
- **Timeline:**

  | Time | Event |
  |---|---|
  | 0:16-0:23 | 4 Ticks |
  | 0:28 / 0:38 | 2 rez bots |
  | 0:49 | a bot con; nanos at 1:07 and 1:44 |
  | 0:19 -> 2:28 | 16 Banshees (one every ~8 s) |
  | 1:16 / 1:28 | 2 Centurions, flown forward by Stork at 1:34 / 1:55 |
  | 1:20 | air con |
  | 2:58 | T2 air plant |
  | 4:09 | Abductor |
  | 4:34 / 4:43 | forward bot labs, on the Centurions' spots |

  Storks flew nanos and cons to mex spots all game.
- **The drop:** a FRONT-pair commander was lifted at 4:39 and dropped at 4:52, 5:18 and 5:30. It killed a vehicle plant, a nano, 2 LLTs, a
  second vehicle plant, an air plant and eco, and died at 5:41. The POST commander was then dropped at 5:59 with the Abductor at 2 / 1170 hp;
  it died at 6:08.
- **Outcome:** all 8 BARb commanders were dead by 8:42: Centurions 4, Roughnecks 3, a Pawn 1. Centurions killed 59 things in all.
  - Banshees: 35 kills (24 of them wind turbines) for 18 lost.
  - Ticks: 16 kills for 55 lost.
  - Metal income was only 43 -> 163 m/s by 6:00.
- **What hurts Banshees:** Banshee hp polled each second, with the armed enemies near.
  - Nearly all the damage came within ~60-400 elmos of an enemy commander, at 100-200 hp/s.
  - Two Banshees died to a commander's death blast.
  - Our own games then showed the **D-gun**: Banshees one-shot to about -15,000 hp.
  - An LLT does ~11 air dps: no threat. A Nettle / Thistle does 68 at 765.

## The model (`spots/army/model.lua`; numbers from the init dump)

| Unit | hp | speed | air dps / range | ground dps / range |
|---|---|---|---|---|
| armkam Banshee | 560 | 185 | - | 39 / 350 |
| armbrawl Roughneck | 1780 | 161 | - | 107 / 380 |
| armwar Centurion | 1590 | 45 | 30 / 325 | 183 / 325 |
| armcom / corcom | 3700 | 38 | 188 / 300 | 388 / 300; D-gun 99999 @ 250, reload 0.9 s, 500 E |
| armllt / corllt | 620-650 | 0 | 11 / 430 | 161 / 430 |
| armrl / corrl (Nettle / Thistle) | 330 | 0 | 68 / 765 | - |
| armjeth / corcrash | 630-640 | 53-56 | 55 / 760 | - |
| corveng / armfig (fighters) | 156-167 | 290 | 139 / 680 | - |

**A strike** is n gunships at an attack point 0.9 x their range short of the first target, killing a list in order: fast-killable non-commander
threats first, then the targets.
- Each enemy weapon covering the point does K[class] x air dps x (2 x its range / our speed + the time until we kill it, or the whole time on
  target).
- A commander whose D-gun reaches the point (range + 120) kills one unit every 2 s of exposure.
- The damage walks the squad's hp, weakest first, to give expected losses.
- A plan is accepted with losses <= 0.5 and value >= 2 x cost (cost = damage / hp x unit cost).
- The squad size is the one with the best (value - 2 x cost) / (time on target + flight + 8 s) / (1 + 0.04 n).

**Live rules:**
- **Bail:** a gunship goes home when hp < measured dps x 2.5 s + 60. The predicted dps counts only under 60% hp.
- **Dodge:** a commander seen in the last 2 s within D-gun range + 120 -> fly 500 straight away.
- **Flee:** an enemy commander dies -> our aircraft within 1000 fly straight on.

**Intel:**
- Commanders are assumed at each enemy team's start (`Spring.GetTeamStartPosition`) until seen.
- Their records live 240 s, with position uncertainty up to 300.
- **K fit** (army_report: taken / predicted over all strikes): 4.5-6.4 in games 2-4. The model is still optimistic: aircraft losses show no
  killer in widget callins, so the missing threats are unknown (probably mobile AA and fighters never seen before the strike).

## Games (10 minutes vs 8 BARb, `--server single`; all 0 Lua errors)

| Game | Change | Winner (method) | Enemy commanders by 10:00 | Banshees kills / lost (value) | Centurions made / kills | Drops | 16th Banshee / T2 plant / Abductor | Income at 5:00 |
|---|---|---|---|---|---|---|---|---|
| replay | the user | -- | 8 by 8:42 | 35 / 18 | 15 / 59 | 4 | 2:28 / 2:58 / 4:09 | 98 (163 at 6:00) |
| 1 | first version | BARb (phi) | 1 | 29 / 16 (3.3k) | 34 / 53 (8.8k) | 1 | 4:50 / 4:40 / 5:03 | 63 |
| 2 | front-lab eco cons, commander priors, measured bail, abort / hp | bot (end score) | 1 | 30 / 15 (2.9k) | 25 / 19 | 2 (2 air plants) | 5:08 / 3:35 / 4:33 | 66 |
| 3 | D-gun kill zones, route cap, the commander meets the transport | BARb (phi) | 0 | 13 / 15 (0.8k) | 11 / 31 | 2 | 5:10 / 3:53 / 5:20 | 68 |
| 4 | fresh-only dodges, squad size by rate, commander uncertainty 300 | bot (phi) | 0 | 45 / 14 (9.1k) | 25 / 54 (8.4k) | 4 (a vehicle plant, a shipyard ...) | 5:21 / 5:19 / 5:53 | 63 |

Single games swing a lot. Game 4's replay is kept: `replays/2026-12-11_22-22-32-994_Supreme Isthmus v2.1_2026.09.03.sdfz`.

**Banshees.** By game 4 they trade better than the user did (45 kills for 14 lost; the replay 35 / 18). Game 3's 60 "dodges" from stale
commander records broke every squad up before it struck.

**What is still short of the replay:**
- **Enemy commanders:** 0-1 by 10:00 against the replay's 8.
  - In the replay, Centurions and Roughnecks did it.
  - Here Roughnecks abort nearly every strike: game 4, 8 strikes, 0 kills, taken 11.4k vs predicted 1.4k.
  - Centurions die to commanders: 9 of game 4's losses to armcom (BARb's are armcom / corcom).
- **The eco:**
  - Income ~60-80 m/s all game (replay 163 at 6:00), so Banshee 16 comes at ~5:00 instead of 2:28.
  - 13 cons by 5:00 in game 2, but mexes 23-31 by 10:00: BARb raids them (`mex-` in supreme_report's job column).
  - The army reserve takes 50-60 m/s of ~65 income from 4:00.
- **Energy early:** the bank sits near 0 from 0:30 to 1:30, even with the AIR group's 3 solar jobs.

## What changed in the framework (all opt-in; SUPREME passes no `army` / `OPENER`)

- **runtime.lua:**
  - `OPENER = "<file>"` picks the opener file.
  - `army = { <module> = {...} }` installs `spots/army/army.lua`: Tick at 2 Hz (`n%15==7`), Fast at 6 Hz, the unit callins.
  - `UnitDestroyed` forwards enemy deaths to the army.
  - `S.labs` is published.
  - Light transports are counted as kind `trans`.
- **planner.lua:** the budget subtracts `S.armyReserveM`, and the trans want counts kind `trans` (an Abductor / Osprey is not an eco
  transport). SUPREME's trans want changes slightly: heavy transports no longer count against it.
- **labs.lua:** `L.PickFor(lab, take)` gives what the eco wants from a lab another module holds.
- **logistics.lua:** nano-follow skips reserved nanos (the front lab's).
- **catalog.lua:** army kinds gunship, gunship2, fig, fig2, abductor, airlab2, cent, pawn, radar, llt.
- **replay_logs.py:** `wrap()` builds the shim head as `single_client.wrap` does. Its assert had broken every run that logged a team.

## Next

1. **Commanders:**
   - Roughnecks need a commander-hunt mode: groups big enough to kill 3700 hp from outside the laser / D-gun (range 380 vs 300 / 250).
   - Centurions should push on bases where the commander is not, or together with Roughnecks.
   - The drop's D-gun on commanders (excluded now) and the commander-death blast near our dropped commander.
2. **Eco:**
   - Guard the mexes the cons take from raids (LLTs, as the POST does).
   - Let the army reserve scale with income.
   - Front-lab eco cons 1 in 2 is a first guess.
3. **The model:** fit K per class once aircraft deaths can be attributed (a replay playback sees the killer: `replay_study_log.lua` KL rows).
4. **Drop:** the 2 bails in game 4 came mid-flight over a base (dps ~300) and the Abductor died 3 s later anyway. Route damage should count the
   base's own AA at the drop point, not only the way there.

## Round 2: always fighting (games 5-9)

User after watching game 4:
- "The main problem is it afks units way too much. The first ticks need to try and kill mexs or wind ... They should be on the enemy side
  trying to kill things. The banshes also need to be trying to kill things not waiting ... Make sure the cents are always fight commanding
  forward only pulling back to be at the edge of range for commanders ect. It needs to always trying to be fighting from 30 seconds in."
- And: "never build a energy converter that is a wast of time" -> planner `NO_KINDS = { maker = true, maker2 = true }` (new planner option;
  it also drops converters from energy's price floor).

**Unit-use trends** (`replay_study_log.lua` playback + a trend script: per minute, forward position 0 = our base -> 1 = theirs, share of
samples moving, orders per unit-minute):

| | the user | game 4 (before) | game 5 (after) |
|---|---|---|---|
| Ticks in the enemy half | 0:40 | 2:10 | 0:40 |
| Ticks moving, minutes 0-1 | 71-89% | 0-21% | 64% (minute 0) |
| Banshees in the enemy half | 0:45 | 2:21 | 0:45 |
| Banshees moving, minutes 0-3 | 85-98% | 16-95% | 89-97% |
| Banshee orders / unit-minute | 15-29 | 3-9 | 7-13 |
| Centurions moving, minutes 4-6 | 50-83% | 6-38% | 68-87% |
| Centurions' forward position, minutes 3-8 | 0.83-1.13 | 0.54-0.74 | 0.52-0.65 |

**Changes:**
- **Ticks:**
  - Always on enemy mex spots, ATTACK what they find.
  - Threats are static defences and commanders always (assumed ones too), other armed units when seen in the last 10 s.
  - A 6 Hz flee straight away.
- **Banshees:**
  - Strikes pass at expected losses <= 1 and value >= 1x cost (Roughnecks 0.6 / 1.5), squads of 1+, gathering at most 6 s.
  - Free Banshees hunt the enemy mex spots instead of waiting at a rally.
  - Strikes and hunts are flown only when the straight path stays clear of every commander's air range + 150; a strike aborts when one
    appears on it.
  - Dodges at the laser's range + 120.
- **Centurions:** `ALWAYS_FIGHT`: FIGHT toward the nearest enemy building / armed unit, stepping back only to the edge (range + 70) of a
  commander or a defence with ground dps >= 300 seen in the last 3 s. A Stork is waited for at most 5 s.

**Games (vs 8 BARb, 10 min, 0 Lua errors):**

| Game | Change | Winner | Enemy commanders by 10:00 | Banshees kills / lost (value) | Banshees lost in strikes | Ticks kills / lost | Centurions kills (value) |
|---|---|---|---|---|---|---|---|
| 5 | always active (Ticks, hunt, ALWAYS_FIGHT) | bot (phi) | 2 (Centurions) | 11 / 16 (0.8k) | 0 | 0 / 8 | 50 (11.6k) |
| 6 | Tick / hunt safety: static + commanders always count; no converters | draw (phi) | 2 | 83 / 16 (6.9k) | 3 | 0 / 8 | 43 (2.7k) |
| 7 | Tick 6 Hz flee | BARb (phi) | 0 | 3 / 16 (0.2k) | 0 | 0 / 8 | 41 (2.9k) |
| 8 | commander path check on strikes and hunts | draw (phi) | 1 | 25 / 16 (1.5k) | 1 | 7 / 14 | 23 (2.7k) |
| 9 | dodge at laser range + 120, hunts re-checked each second, strikes abort on a commander | bot (end score) | 2 | 6 / 16 (0.3k) | 2 | 8 / 17 | 21 (1.3k) |
| 10 | fighters first in both plants (>= 2 once enemy air is seen), fighters cover the gunships | BARb (phi) | 1 | 19 / 16 (2.3k) | 4 | 3 / 10 | 18 (1.7k) |

**What the losses say:**
- Nearly all Banshee losses happen OUTSIDE strikes (hunting, retreating, flying home). Strikes now predict their damage well: K fit
  1.02-1.04 in games 6 and 8.
- Game 8's losses each followed a commander dodge by ~3 s, which led to the fixes in game 9.
- Game 9 had 10 dodges (54 in game 8), yet 14 Banshees still died outside strikes, while BARb's air killed 24 of our fighters.
- **Game 9 playback (HP-drop rows): enemy FIGHTERS.** Avengers (corveng, 139 air dps at 680) were near almost every hit and every death,
  some of them on our side by the front lab; Grunts next. The T1 plant had stopped making Falcons once the T2 plant was up, and the T2 plant
  made fighters only after its queue -> game 10's fix. Game 10 is one game and swung the other way on the ground (metal at 0 from 3:00).
- **Single games swing a lot** (Banshee kills 3-83 over games 5-10 with small changes). The next step needs several games per change, or a
  fixed seed / opponent, to tell a fix from noise.
Game 6's replay is kept: `replays/2026-12-12_01-21-48-472_Supreme Isthmus v2.1_2026.09.03.sdfz` (83 Banshee kills).

## Eco damage: the user vs the bot (2026-12-11, user: "how much did I kill and how much is the bot killing in its wins and loss")

**Enemy eco killed** (energy + mexes + cons / nanos + labs). Values are metal + energy / 60, cumulative. Source: `replay_study_log.lua` KL rows
(full view) for the playbacks; game 9's playback stopped at 5:51.

| | 3:00 | 5:00 | 7:00 | 10:00 | Our own eco lost by 10:00 |
|---|---|---|---|---|---|
| the user (won, all 8 commanders by 8:42) | 1.6k | 7.5k | 13.5k | 23.5k | 3.1k |
| game 4 (bot won on phi) | 0.3k | 2.3k | 3.8k | 7.8k | 10.7k |
| game 5 (bot won on phi) | 1.0k | 3.0k | 4.4k | 4.9k | 10.2k |
| game 9 (bot won on end score; to 5:51) | 0.5k | 0.8k | 1.6k at 5:51 | | 2.3k at 5:51 |

- The user's 23.5k: energy 7.9k, cons / nanos 7.3k, labs 5.8k, mexes 2.5k; plus 10.1k of army.

**Every game, from the tracker** (`[TRK] combat`, team 0): our eco lost / all enemy kills seen by 10:00.
- Wins: game 2 9.3k / 11.6k, game 4 7.7k / 18.2k, game 5 7.7k / 11.8k, game 9 7.3k / 10.4k.
- Draws: game 6 5.5k / 19.4k, game 8 4.3k / 9.9k.
- Losses: game 1 6.6k / 13.3k, game 3 5.9k / 6.0k, game 7 13.5k / 3.4k, game 10 14.9k / 10.0k.

**In short:**
- In its wins the bot kills ~1/3 of the user's eco by 5:00 and 1/5-1/3 by 10:00, while losing 2-3x more of its own.
- Its losses are the games where BARb killed 13-15k of our eco.
- From game 11 on, the bot logs it itself: `[ARMY] ledger` once a minute (kills and losses by class), and `army_report.py` prints the table.

## Round 3: Centurions on the enemy bases, Pawn chasers (games 11-15)

User: "Don't have the Centurions fight to the nearest enemy you wan to keep them moving in the direction of the enemy bases. Make pawns or ticks
to chase down enemy units that get past them."
- **Lanes:** they aim at the 2 enemy START positions nearest the front lab (`intel.starts`). A cleared base moves the lane on to the
  nearest base with buildings, then the next start.
- **Centurions:** FIGHT toward the lane's base (spread side by side), only stepping back to a commander's range edge.
- **Chasers** (front.lua): Pawns go after enemy armed ground units on our half or within 1800 of our buildings, 3 per intruder, nearest our
  buildings first; otherwise they wait 40% of the way from the front lab to the lane. Wanted: 2 + 2 per intruder, at most 14 and at most
  2 + the live Centurions (games 11-13 had them ahead of the Centurions in the lab: 2-3 Centurions by 6:00).
- **`[ARMY] ledger`** (kills / losses by class, once a minute) and its table in army_report.py.

| Game | Result | Enemy eco killed by 3:00 / 5:00 / 7:00 / 10:00 | Enemy army killed by 10:00 | Our eco lost by 5:00 / 7:00 / 10:00 | Centurions made |
|---|---|---|---|---|---|
| the user | won | 1.6k / 7.5k / 13.5k / 23.5k | 10.1k | 1.1k / 2.5k / 3.1k | 15 |
| 11 | BARb (phi) | 1.3k / 3.1k / 5.9k / 8.9k | 5.6k | 0.3k / 2.0k / 8.7k | 12 |
| 12 | draw | 0.8k / 5.1k / 5.5k / 6.6k | 4.3k | 0.6k / 3.2k / 8.0k | 3 |
| 13 | draw | 0.8k / 3.0k / 5.3k / 6.2k | 5.4k | 1.5k / 8.1k / 19.8k | 2 |
| 14 (chaser cap) | bot (end score) | 0.3k / 1.2k / 2.0k / 5.4k | 9.8k | 0.1k / 2.3k / 16.2k | 2 |
| 15 (chaser cap) | BARb (phi) | 0.2k / 2.5k / 5.0k / 5.8k | 6.6k | 0.5k / 1.5k / 23.0k | 14 |

**What it says:**
- The bot's eco damage by 5:00 is 1.2-5.1k against the user's 7.5k.
- Its own eco is safe to ~7:00 (as the user's), then BARb kills 8-23k of it by 10:00 (the user lost 3.1k).
- The front lab is starved of metal (the air side takes most of it): game 14 made 2 Centurions all game even with the lab busy.
- Game 15's replay is kept: `replays/2026-12-12_02-31-09-231_Supreme Isthmus v2.1_2026.09.03.sdfz`.

## Round 4: the first 5 minutes (games 16-18, 6-minute games)

User: "part of the problem is it is making a t2 bot lab and a bunch of t2 cons for no reason. Focus on the first 5 minutes ... Protecting our
own eco is a low priority ... Getting to 7k kill in 5 minutes is most important. Check where the metal is going."

**Where the metal went by 5:00** (units started, metal cost; playbacks):

| | the user | game 5 | game 4 |
|---|---|---|---|
| total | 30.0k | 28.4k | 23.8k |
| army | 8.0k (27%) | 4.9k (17%) | 5.3k (22%) |
| T2 bot lab + T2 cons | 0.3k (an air con) | 5.6k (20%: armalab 2.6k + 7 armack 3.0k) | 0 |
| energy | 9.5k | 6.1k | 6.4k |
| nanos | 3.0k | 0.7k | 2.8k |
| T1 cons + rez | 1.3k | 2.6k | 2.3k |

- Frames thrown away unfinished are small (game 5 0.26k, the user 1.5k).
- The user's army by 5:00: 18 Banshees, 7 Centurions, 5 Roughnecks, 9 Falcons, 2 Abductors, 24 Ticks.

**Config (BANSHEE_DROP):**
- planner `NO_KINDS` lab2 (no T2 bot lab, so no T2 bot cons), `CON_MAX` 6, `REZ_MAX` 2;
- ticks `MAX_ALIVE` 12, `MIN_EVAL` 16;
- production `AAP_AT` 10.

**Kills by 5:00** (`[ARMY] ledger`; TOTAL without commanders):

| | eco | TOTAL | Enemy commanders |
|---|---|---|---|
| the user | 7.5k | ~10.2k | 0 |
| game 16 | 4.2k | 6.4k | 1 |
| game 18 | 4.5k | 6.8k | 2 |
| games 11-15 (before) | 1.2-5.1k | ~2-7k | 0 |

Game 17 never got past loading (3 engines at once) and does not count.

## Round 5: the first 2 minutes (games 20-26, 6-minute games)

User: "The banshes should move as like one group of 4 and try and kill winds don't bother with mexs since at the start there is plenty of
metal and not enough e" and "you want the remote ones to make solars first so you can use more bp on the lab".

**Game 20 playback, the first 2:40:**
- Banshees out: 2 by 0:26, then none until 1:23 (the user: 8 by 1:00). The energy bank was at ~0 from 0:30 to 1:20 while 4.6-6.2k metal sat
  in the bank; income +487 at 1:00 (the user +1024).
- The Banshees killed nothing until 2:30 (the user's killed winds from 1:00).
- The order spike on each 30 s mark is the front rez bots re-sending their area reclaim (every 10 s) plus a stock on/off order to the solars.
- The user's solars by 1:30: 27 -- back commanders 13, AIR group 10, POST 3, FRONT 1; the back commanders took 3 mexes each too.

**Changes:**
- **AIR group:** no solar jobs (`SOLAR_MAX` 0): all on the air plant.
- **Remote (opener "rest") commanders:** solars back to back beside them from 0:00 until 3:00 or energy +900 (`REMOTE_SOLARS`); a failed site
  moves the next search a ring out. 3 mexes first (`REMOTE_MEXES` 3) was worse: energy +280 at 1:00, kills 4.5-5.4k; it is 0 now.
- **Banshees:** strikes need 4 (`N_MIN`); the free ones hunt as ONE group (`HUNT_GROUP`: gather, close up, one spot); the first 4 minutes
  use `gunship_early` weights (energy 5, mex 0.2).

**Kills by 5:00 without commanders** (`[ARMY] ledger`):

| Games | Version | Kills by 5:00 | Mean |
|---|---|---|---|
| 16, 18, 19, 20 | round 4 | 6.4k, 6.7k, 3.8k, 6.7k | 5.9k |
| 21, 22, 25, 26 | solars-only remote + Banshee group | 7.3k, 7.2k, 4.7k, 6.6k | 6.4k |
| 23, 24 | remote 3 mexes first | 5.4k, 4.5k | |

Energy at 1:00 is still +447 with the bank at 0 (the user +1024): it binds the first 1:30 and the air plant's build power waits on it.

## Round 6: no idle seconds (games 27-33, 6-minute games)

User: "The rez bots stand idle instead of reclaiming trees ... Air coms can build solars if there is no e. Only make transports if they are
needed ... have it pre move to the bot lab ... How fast is it getting its mexs, is there any idle time ... Just units shooting as much as they
can and units never being idle. The game is partly decided in 3 minutes." And: "It also is not taking any mexs really."

**Measure:** `replay_study_log.lua` now writes `ST` rows -- every second, each of our mobile units: first command, building, fired in the last
second (a weapon's reload started). Per unit type and 30 s window: idle (no order, not building, not firing, not moving) / moving / building
/ firing. (`replay_logs.py --extra replay_study_log.lua --end 5500`; only one playback at a time -- two at once collide on the network port.)

**Shares of unit-seconds, the first 3 minutes:**

| | the user | game 26 (before) | game 31 (after) |
|---|---|---|---|
| Banshees | moving 80-97%, firing 4-29% | moving 77-95%, firing 0-3% | idle 0-8%, moving 89-97%, firing 4-5% |
| Ticks (from 1:00) | idle 0-14%, firing 10-60% | idle 33-64% | idle 0-6%, firing up to 21% |
| Rez bots, 0:30-1:00 | idle 0% | idle 84% | idle 0% |
| Storks | idle 0-31% | idle 52-92% | idle 20-44% to 2:30 |
| Commanders, 1:30-3:00 | idle 0-9% | idle 13-16% | idle 12-14%: one walker with no lane, fixed after |

**Mexes finished at 0:30 / 1:00 / 1:30 / 2:00 / 3:00:**
- the user: 7 / 11 / 13 / 15 / 21;
- game 21: - / 2 / - / 2 / -;
- games 27-32: - / 10 / - / 11-13 / 15-16.

**Fixes:**
- **reclaim.lua:** a rez bot whose reclaim is no longer its order gets a new cell at once (it could stand up to 60 s).
- **production:** the front lab's first 3 rez bots go to the trees (`TREE_REZ_FIRST`); idle front rez bots area-reclaim round themselves.
- **AIR group:** solars only while the energy bank is empty (`SOLAR_E_FRAC` 0.05, up to 3).
- **Transports:** free transports wait by the front lab (logistics `S.transportPark`).
- **Mexes:**
  - opener: each AIR / FRONT helper with a free mex within 450 builds it first, then helps the lab;
  - remote commanders alternate solar / mex (3 mexes).
- **Gunships:**
  - path checks count only commanders actually seen (90 s; a strike in flight aborts on ones seen in the last 10 s) -- game 26's 6 strikes
    at 1:24-1:53 all aborted on the assumed start commanders;
  - a cluster a strike aborted on is skipped 30 s;
  - 2-3 Banshees may strike targets no known weapon covers and hunt together.
- **Ticks:**
  - threats are statics seen in the last 60 s, commanders in the last 90 s, no assumed ones;
  - 2 per spot;
  - with no safe spot, they look at the stalest group;
  - water targets are skipped, and a target whose ATTACK the engine drops is blacklisted 60 s.
- **Front:**
  - the FRONT pair's guard is re-sent every 5 s while waiting; they walk by 1:30 / 1:45 at the latest;
  - spare walking commanders follow the nearest lane and repair.

**Kills by 5:00 (without commanders):** games 27-33: 5.8k, 6.0k, 6.4k, 5.8k, 6.3k, 6.0k, **7.5k**.
- **Game 33 (all of round 6):**
  - commanders idle 2-11% (the spare walker 40 s by 3:00, was 141);
  - Ticks and rez bots ~0% idle;
  - Storks wait 20-48% from 1:00;
  - Banshees move 89-99% but fire 0-1% in the first 3 minutes (the user 4-29%): their kills come at 3-5 min.
- **Open:** Banshees fly between hunted mex spots instead of hovering over wind fields. Hunt where the energy is (round the enemy bases /
  seen energy), and strike what they see on the way.

## Round 7: braver Banshees (games 34-42, 6-minute games, one engine at a time from game 38)

User: "Try and make them firing more. I think it is just the flip flop too much and are too afraid of coms. They can attack things in range of
a com for a little bit, it does not take that long to kill winds."

**Changes:**
- Only a commander's D-gun reach (+40) blocks a strike / hunt path or a hunt spot; assumed commanders never do.
- A strike that is attacking keeps going (the path abort only while going in).
- The model's exposure uses the distance from each threat to the attack point (in / out only for the part inside its range; time on target
  only if the point is in range); the D-gun term pad 120 -> 30.
- A gunship inside a fresh commander's D-gun range + 40 SIDESTEPS to the range + 90, stays in its squad, and resumes after 1.5 s (game 35: 139
  dodges that each left the squad).
- Stage points 400 back, only for dedicated AA.

**Kills by 5:00 (without commanders):**
- games 34-35 (without the sidestep): 9.2k, 2.7k;
- games 36-42 (final): 3.6k, 7.1k, 4.2k, 5.0k, 5.8k, 11.9k, 4.6k -- mean 6.0k, median 5.0k;
- round 6 (games 27-33): mean 6.3k, median 6.0k, 5.8-7.5k.

No gain on average, more spread: the best game so far (game 41, 11.9k) and the worst ones.

**Harness:** engines now start at below-normal priority (`bot_testing.engine_flags()`): two parallel games + a playback at normal priority had
lagged the user's own BAR game into a pause.

## Round 8: the air plant makes Banshees first (games 43-50)

**Games 43-46** (front lab, its nanos and the FRONT pair at LOW builder priority for the first 2:30, `PRIO_S`):
- still 2 Banshees at 1:00 and 5-6 at 2:00 (the energy bank FULL at 2:00, 4-9k);
- kills by 5:00 5.3k, 3.6k, 5.0k, 9.5k.
- The priority stays (harmless) but was not the cause.

**The cause** (playbacks, the air plant's first 2 minutes):
- the user: 8 Banshees started by 1:06, one every 6-13 s, the first Stork at 1:06, the air con 1:16;
- game 27: Banshee 0:19, Banshee 0:27, Stork 0:32, Banshee 0:50, Banshee 1:16, Stork, scout, air con ... 6 Banshees by 2:00.
- Every 3rd air-plant slot went to the eco's wants from the start.

**Fix (production):**
- `ECO_AFTER` 8: no eco units from the air plant before 8 Banshees;
- `AIRCON_AT` 8;
- `STORK_AFTER` 6: the front's Stork after 6.

**Games 47-50:**
- 3 Banshees at 1:00, 8-9 at 2:00;
- kills by 5:00 5.1k, 3.5k, 9.3k, 8.0k (mean 6.5k: round 6 6.3k, round 7 6.0k).

**Still open:** energy binds 0:30-1:20 (bank ~200, +520 at 1:00; the user +587), then floats at 2:00 (4-7k banked).
