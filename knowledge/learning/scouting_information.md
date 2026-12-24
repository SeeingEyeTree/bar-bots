# What scouting is for, and what a scout can find out

User 2026-12-21: "the goal with scouting is to find attack paths to the enemy, cover our own attack paths."  The scouting feeds a model of
the enemy (`bar_framework/enemy_intel.lua` is the start of one).  Each row says what the information is, what it is used for, and how a
scout gets it.  Status: what the bots do today (from the code, 2026-12-21), not yet checked in a game.

## Early game (0 - ~5 min)

| # | Information | What it is used for | How to get it | Bots today |
|---|---|---|---|---|
| E1 | **Where they spawned** | rush distance (close and far spawns are played differently), their expansion paths, where our raids go | the first scouts sweep the enemy start area; the first one to see a building or the commander settles it, then the rest change job | `scout_lanes` FIND sweep; settled by `FoeFound` |
| E2 | **Rush distance / travel time** | how soon their first units can reach our eco, how many units at home and how early | path length spawn-to-spawn divided by the speed of their first units (worked out once E1 is known) | not computed as a number |
| E3 | **Which lab they started, and when** | their tech and unit types (bots vs vehicles vs air): what to counter, AA timing | look at the commander's first building; the lab's footprint gives its type even before it finishes | `enemy_intel` stores buildings; no "opening" label |
| E4 | **How many units they are making** | how many to defend with, whether to raid or hold, whether they cut eco for army | count units leaving the lab; lab count x lab build rate is the most they can make | `EI` army value; units-per-minute not tracked |
| E5 | **Eco size** (mex count, winds / solars, cons) | who is ahead, whether they are greedy (punish) or army-heavy (defend) | walk the edge of their base and count mexes and energy; mex spots are known from the map, so check each spot | `EI.EcoRecords`; no count of how many spots are taken |
| E6 | **Where their first units go** | which of our approaches gets hit first | the first group seen gets a shadow (follow it, stay out of range) | `shadow_net`, but see the problem below |
| E7 | **Commander position** | a commander away from home is a target; a commander at the front adds a D-gun to the fight | keep it in sight when found | `EI` keeps it; commanders are left out of `EI.Groups` |

## The whole game

| # | Information | What it is used for | How to get it | Bots today |
|---|---|---|---|---|
| G1 | **Where every enemy group is, its size and heading** | match each group with one of ours: enough to defend, the rest attack; find gaps to attack through | one shadow per group, circling it to see how big it is (`ORBIT`); approach-lane posts pick up new groups | `shadow_net` (MAX 4, POSTS 3) |
| G2 | **Where their value is** (eco, build power, labs) | attack paths: go for the eco and build power that is furthest from their army | sweep their base outside their defences; remember buildings (they don't move) | `EI` static memory (30 min) |
| G3 | **What defends it** (LLTs, static AA, garrisons) | which targets are open; how big a raid needs to be | see the defences from just outside their range | `EI` + click_army `TARGET_DEF_MAX` |
| G4 | **Their radar range** | where we can move without being seen; where a scout or raid can wait out of sight | a seen radar tower's 2100 circle is known exactly | `EI.RadarCovers` is stored; nothing paths around it yet |
| G5 | **Their tech** (T2 lab, mohos, fusion, air) | the timing of the next threat (T2 units, bombers); when to tech ourselves | look for T2 buildings: an advanced lab, mohos, fusion; the first T2 unit seen | partly (`max_tech` for us; `enemy_def` signal) |
| G6 | **Their air** (air lab, bombers, how many) | AA floor and timing | an air lab seen is the early warning; bombers on radar | `mb.airRaid`, AA floor once a bomber is seen |
| G7 | **Their expansions** (new mexes, forward labs / nanos) | targets for raids; whether they are taking map | check the mex spots on the paths between bases from time to time | scout_net / scout_wing sweep stale cells |
| G8 | **Are they coming?** (early warning on our approaches) | defend in time without keeping the whole army at home | posts on the approach lanes, as far forward as survives; radar | `shadow_net` POSTS, radar ring, PICKET |
| G9 | **Strategic threats** (nuke, LRPC, big T3) | anti-nuke, a timing to kill it | late-game sweeps of their back base | tracker `first_enemy_nuke` / `lrpc` |
| G10 | **What they know about us** (their scouts, radar over our base) | kill their scouts so their model is blind; hide where their radar is not | treat their scouts as targets; G4 | defence counts scouts x0.1 |

## Which unit does which job

- **Ground scouts (Rascal `corfav` 153 speed, sight 600; Rover `armfav` 168, 635):** cheap, fast; the first wave (E1, E3, E5), shadows (G1),
  lane posts (G8).  Fast but turn slowly -- run alongside, not straight away (shadow `PARALLEL`).
- **Air scouts:** see over everything, faster; base sweeps (G2, G5, G6, G9) once the air lab is up; they die to AA, so fly round the AA (G3).
- **The first Grunts / raiders:** scouting with a gun -- they see what an early raid would meet and kill what is open (`early_pair`).
- **Radar towers:** cheap (60 m) fixed cover of our approaches (G8); a blip's speed gives a rough unit type.
- **Any unit:** every unit sees; the army's own sight is the cheapest vision there is.

## Open problem: the first wave dies instead of shadowing (questions.md #56)

From the code only, so far: (1) `EI.Groups` leaves out commanders and buildings, and `shadow_net` needs an armed group of value >= 100
(`MIN_V`), so in the first minutes (a commander, an LLT, 1-2 units) there is often no "group" to shadow; (2) the FIND sweep
(`scout_lanes`) has no danger check, so the scout keeps sweeping into the base and dies to the commander or an LLT.  To check in a game
with `METALBOT_LOG=SHD` before changing anything.
