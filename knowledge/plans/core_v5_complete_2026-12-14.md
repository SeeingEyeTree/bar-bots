# A complete CORE_v5 -- the user's list (2026-12-14)

Written after watching CORE_v5_NEEDS vs CORE_v5 (2026-12-14, replay `2026-12-15_01-06-39-856_Full Metal Plate 1.7_2026.09.03.sdfz`).
Nothing here is implemented yet except where marked.  Order is the user's, not a priority.

## Scouting
1. **Starting scouts contain the enemy base, never come home.**  Today they find the enemy base, then do nothing / walk back ("that is
   useless").  They should stay round the enemy base, just out of sight, so we see where every enemy group goes: a contain of scouts for the
   most warning time.
2. **Shadowing.**  From the contain, a scout picks up an enemy group and moves the same way it is heading, using STOP commands to match its
   speed and stay out of its vision.  (Better than today's shadowing.)

## Defence
3. **Defenders go OUT to fight, not line up in front of the base.**  Lining up at the base cedes ground for no reason.  Group up a little,
   but fight as far out from the base as possible:
   - the defending force turns into an attack much faster;
   - the attackers are whittled down over a longer time before they reach anything.
4. **Answer very low-value groups.**  Today it ignores enemies that are worth very little: the user got 36 kills with ONE Grunt, and small
   groups of scouts did real damage early -- it made Grunts but never tried to kill the scouts.
   - **Cause** (`defence/threats.lua`): a group is a threat only if worth >= the floor (CORE_v5: 3 s of income, 25..120, so 120 past ~40
     m/s) and seen scouts count 0.1x their cost unless within 900 of the eco.  One Grunt = 55, three Rovers = 109 (11 farther out): never
     answered.  (area_defence is CORE_v5's only ground answer; raid_response answers air only.)  Example: human game G2 2026-11-21, Rovers
     killed ~30 eco + 6 cons from 3:27 unanswered.
   - **Done 2026-12-14 (on in CORE_v5, untested in a game):** threats `NEAR_ECO_R = 1500` (an armed enemy within 1500 of an area member counts
     full cost and is answered whatever its value) and `KILLER_S = 60` (an enemy that killed one of ours in the last 60 s, the same).
     `[COV] ... small` marks a threat these let in.  Test: the user raids it by hand.
   - **Still open:** units in raid groups cannot be borrowed and the army share is 0 before 4:00, so very early there may be nothing to
     send; Incisors cannot catch Rovers / Rascals.
   - **User's test game 2026-12-14 21:42** (user on CORE_v5_HUMAN, this PC, vs CORE_v5 on TreeServer; replay `2026-12-15_02-33-50-376`;
     rebuilt with `replay_logs.py --bot-team 0` + a `DEF` log flag): "it very much did not work".  The threats WERE listed (Grunt at 3:33,
     `small`), but:
     1. **Bug: borrowed units were orphaned.**  `responding` is shared by raid_response and area_defence; raid_response's stand-down loop
        cleared area_defence's `{ def = true }` entries (under GROUND_EXTERNAL it only has air raids, so none was "near") without releasing
        their COVER claim.  area_defence forgot them, nobody released them: they stood on their last MOVE all game.  Seen as "1 borrowed"
        then 0 five seconds later (4:58, 5:18), and as the 149 idle COVER units at 12:00 in the bot game (item 10).  **Fixed:** raid_response
        skips `def` entries in its stand-down, SQUAD_MIN and order loops.
        **When it came in:** commit bd1ffd7 (2026-11-30, "Simplification: remove modules no live bot uses"), in the bar-framework history
        folded in at 67c7c35.  Removing cover_defence also removed raid_response's two guards for it -- `if not last.cover then` in the
        stand-down loop and `if g.cover then -- cover_defence orders this unit` in the order loop -- but area_defence's entries carry
        `cover = true` too, so the guards had been protecting them since area_defence came in (11-09).  The batch was checked with eco_sim
        order streams (no enemy, so area_defence never borrows) and one real game, which could not show it.  The frozen bots (CORE_1121,
        CORE_NEEDS, CORE_v5_1125) still have the guard; every live bot since 11-30 has had the bug.
     2. **Nothing to borrow:** "0 borrowed, slack -9999" nearly every tick -- every new unit joins a raid group at once (JOIN_SAFE) and raid
        group units were never borrowable.  **Set:** `AREA_DEFENCE.ARMY.GROUP_NEAR_R = 1500` (units of raid groups still within 1500 of our
        eco can be borrowed; tried 11-19 with the orphan bug in place).
     3. **No army before 4:30:** army share 0 until 4:00, first vehicle-lab Incisor 4:36.  EARLY_GRUNTS fired at 3:29 (after the Grunt
        was in), and the raid answer's Grunt pick was blocked by UNIT_ALLOW ("corak is not an allowed combat unit").  **Set:** `corak` in
        UNIT_ALLOW; `EARLY_SCOUTS = { after = 3, unit = "corak", n = 2 }` (2 Grunts ahead in the starter lab once con #3 is out, ~2:23;
        the user's 2 were out by 2:38 -- user: "they can get good value and scouting at the very least").
5. **Better defence interrupts for the spine and the other cons.**
6. **Real commander defence.**

### The early Grunt pair (2026-12-14, on in CORE_v5)
User: "The primary job is scouting but they should raid if there is nothing there ... Raid if they are caught lacking.  I just tried to
stay out of range of any nanos and enemy units and just killed what I could."  Built by macro `EARLY_SCOUTS = { after = 3, unit = "corak",
n = 2 }` (~2:25), run by `bar_framework/early_pair.lua` (unit_runtime `EARLY_PAIR`; reserved, role EARLY_PAIR; `[EP]` rows).  Rules each
0.5 s: evade (danger zones = enemy weapon range + margins, nano build range + 100; or armed in sight > ratio) -> fight a weaker enemy in sight
(start <= 0.6x, keep until > 1.1x, hp-weighted) -> scout the nearest lab when none seen for 45 s -> raid the best safe target (cons x3, mexes
x2, eco x1.2; none within 700 of a fresh armed enemy) -> watch the lab from a safe ring.
- Mirror vs CORE_v5 (both with a pair): the pairs met mid-map and flipped fight / evade every 1.5 s -> fight commitment + hp weighting.
- Vs frozen CORE_v5_1125: at the enemy lab 3:39, raided 4:12-6:12, killed 5 cons + 10 mexes + 8 winds (~1.44k value) for 86; both died
  6:23 to Incisors (136 in sight vs 22 left).  Their deaths are credited to our own Grunt (probably one's death blast finishing the other).
- Open: Incisors are a little faster than Grunts, so once they are in sight it is late; radar dots are not weighed.
- **Round 2 (user):** "Skip the scouting ... go straight to raiding.  Keep the grunts away from mexes and wind [death blasts] ... flanking
  damage, attack from different angles ... 2 grunts every ~30 s after the first 2 up to 4 min ... Don't use attack command, use set target and
  move around ... ground units should never be using attack command"; "The extra grunts should not join the ones [out]: they go to different
  spots around the base".  Now: `EARLY_SCOUTS` `every = 900, till = 7200` (batches 2:23 / 2:53 / 3:23 / 3:53, 8 Grunts); squads of 2 in build
  order; RAID first (no scouting), GO to its own spot by the enemy start when nothing is known; firing spots on a ring at 0.88 x range,
  outside danger zones AND every enemy building's death blast + 40, spread in angle per unit; SET_TARGET + MOVE, never ATTACK; a squad takes
  a target >= 500 from the other squads' targets (only the first squad falls back to the overall best, the rest GO to their spot); walks
  that cross a danger zone detour round it.  eco_sim cost of 8 vs 2 Grunts (1 seed): income -19% 6:00, -9% 8:00, -20% 10:00.
  - Games vs frozen CORE_v5_1125 (10 min): (a) no spreading yet: kills 14 cons + 32 mexes + 19 winds + 11 Rascals (~3.9k), won on phi;
    three squads on one con at 3:39 (a x0.15 penalty inside 1200 hit every target in a small early base alike).  (b) apart >= 500 with a
    shared fallback: ~2.7k, all four squads on one mex at 4:03, 3 Grunts reclaimed by nanos on the way to safe spots.  (c) no shared
    fallback + detours: 6 cons + 3 vehicle cons + 14 mexes + 19 winds + 9 Rascals (~3.0k), no nano deaths, squads on different targets;
    draw on phi (the enemy's eco ran ahead after 7:00 in that game).

### Pass 3 (2026-12-14): intercept, cons, Pounders, spine packages
User: "Work on area defend to intercept further out is main thing"; "turn on always on bot cons until we have enough for the lines";
"way over making pounders ... only make them to defend"; Grunts "1 group of two and the rest join as a group of 6"; "don't give bp +100
range ... nanos can't move"; "check ... generally good things that are missing ... forces the first few labs in the spine ... brings the
random rez bot and air labs in the line into the spine".
- **Intercept** (`defence/army.lua` `INTERCEPT`, on in CORE_v5): a threat whose borrowed units are worth >= its need (1.2x its value) is
  FOUGHT where it is (chase points: at it, then alongside), after a GATHER when the defenders are > 500 apart; kept while >= 0.7x the need;
  never into a FORTIFIED threat.  `[COV] ... INTERCEPT at N from the eco` rows.  12-min game vs CORE_v5_1125: intercepts at 85-3070 from
  the eco (about half 1000+ out); our eco lost by 10:00 765 -> 265 (vs the earlier game on the same matchup without it; one game each).
  Still open: many small threats "never" covered (no free unit in reach), a few covered only at the eco.
- **Cons:** `CON_GAP = {}`, `CON_FALLBACK_FRAMES = 0` (a con the moment the last is out while a lane is free).
- **Pounders:** `UNIT_SWAP corlevlr = false` (no stance share), lab `PUSH` and unit `HEAVY_PUSH` off; only GUARDS' anchors make them.
- **Grunts:** `EARLY_PAIR = { SQUADS = { 2, 6 }, NANO_MARGIN = 0 }`.  (Faster cons put con #3 out at ~1:44, so 5 Grunt batches by 4:00;
  the squads take 8, the other 2 join the army.)
- **Spine packages A + C** (as CORE_T1G_NEEDS): LT_CFG `VP2 = false`, `SPINE_AT_VP`, `REZ_LAB = false`, `SCOUT_LAB = false`,
  `RADAR_RING_ANY_LAB`, `NC_KEEP_OFF_SPINE = { PAD = 200 }`; SPINE_CFG `GRID.FIRST_LABS = { "corvp", "corvp" }`, `EARLY_BLOCKS = 1`,
  `KEEP_UNTIL_BUILT`; lab `SPINE_CON_PRIO = 143`, `REZ_ORDERS = "normal"`; unit `SCOUT_WING.ORDERS`.  Not taken: NC_CHAIN + LINE_DONE pool
  (CORE_T1G_NEEDS: together -50% income at 20:00), CON_PLAN / NEAR_CONS (user 11-30: keep off in CORE_v5).  eco_sim 20 min, seeds 1-2,
  income without -> with: 10:00 506/488 -> 707/576, 14:00 1234/1057 -> 1578/1542, 20:00 2182/1351 -> 2270/2381.

### Pass 4 (2026-12-14): defence from 8:00, 4 Grunts, VP2, the 11k float
User: "Turn off the defence interrupt until 8 min ... It made pounders and twin guards but that costs too much and prevented Incisors";
"only make 4 grunts ... the bot was ~2k metal produced behind"; "make sure that there are two vehicle labs in the line"; "The spine needs
some better logic on how to scale up ... floating 10k metal ... a cardinal sin, everything needs to be throwing down bp".
- macro `DEFENCE_FROM` (new, frame; 0 = off): DEFENCE_INTERRUPTS and GUARDS tick only from it.  CORE_v5: 8:00.
- `EARLY_SCOUTS.batches = 2` (new) + `EARLY_PAIR = { N = 4, SQUADS = { 2, 2 } }`; `EARLY_GRUNTS = 0` (no reactive Grunts on top).
- `VP2 = true` again (package A's VP2 off was the mistake).
- **The float (20-min game vs CORE_v5_1125, pass 3):** bank 2.7k 7:00 -> 11.6k 8:30 -> 17.9k 11:00, energy floating too.  The share
  machine put 80-95% to the army (bomber ramp 7:43) but the army had 4-6 labs (realized share 11-23%); spine nanos 24 / 31 / 49 / 64 at
  7 / 8 / 9 / 10 min.  The spine opened NO block 8:00-10:31 (7 blocks, "nanos allowed 27 need 141-183"): float growth waits while PARALLEL
  blocks still lack nanos, the nanos wait for spine cons, the cons come from the spine's own few labs (first spine labs 7:11 / 8:50; a
  lab job waited 76-106 s on a con busy across the map).  eco_sim does not show it (no threats: bank 3.5k at 8:00, spent by 10:00).
  - Tried: GRID `PARALLEL` 6 / `FLOAT_CONS` 12 -> eco_sim 20:00 income 2270/2140 -> 1782/1455 (2 seeds): reverted.  Kept
    `LANE_CON_TO_SPINE = 10` (done line cons help the spine; eco_sim neutral).
  - Open (the user: "the spine needs some better logic on how to scale up"): builders while floating -- spine labs put cons first, or a
    float sink that is BP (nanos anywhere useful), or the share machine not giving 95% to an army with no labs.
  - **Game with pass 4 (20 min vs CORE_v5_1125): won by commander kill at 17:04**; income 392 vs 151 at 9:00, 2852 vs 1294 at 17:00.
    Float peak 9.7k at 8:00 (was 17.9k at 11:00), spent by 10:30 as the spine went 5 -> 15 labs 8:00-10:00.  Why the first spine lab
    stood only at 7:58: the line's vehicle lab was queued 5:12 (always-on cons kept the bank under its 630: "bank 77 ... short" from
    4:30); the spine opened 5:32 with 1 con; its first lab waited for FIRST_LAB_NANOS 2 nanos, and the nano gate (NANO_BUILD_UTIL 0.45:
    "4 nanos stand, 0% building ... none of the 8 more wanted are built") held more nanos while no lab used them.
    Candidates: FIRST_LAB_NANOS 0-1 (the con starts the lab at once); no nano gate before the first spine labs; the line VP ahead of the
    next cons (a short con hold while its bank fills, CON_HOLD_VP exists).

### Pass 5 (2026-12-14/15): optimize for always-on cons -- the line cons defend and rescue
User: "We want to optimize for always on cons since they give such a large eco boost and I think you can defend with it ... use the line
cons"; "If the spine is dead or falling behind have them just throw down an impromptu lab and nanos"; "Have the line cons build llt ... 6
cons build an llt"; "Turn off creep"; "the share should only park things if resources are limited".
- **Share check:** spend_governor pauses eco only at bank <= 12% with the army starved, never over 35% -- as wanted.  NC parking parks more
  only while the army is short AND the bank low.  The spine parked to the share until both banks were 50% of storage: now
  `FREE_ON 0.35 / FREE_OFF 0.20` (CORE_v5).  (NANO_CREW_PAUSE_SHARE ignores the bank, but the nano crew does not run with NANO_COLS.)
- **`line_transition/line_guard.lua`** (new; LT_CFG `LINE_LLT` / `LINE_POPUP`, both on in CORE_v5; `[LG]` rows; slot_spine `LabCount()` new):
  - LINE_LLT: a threat from area_defence's list (`mb.defence.list`) worth >= 40 within 900 of line cons -> an LLT 150 toward it from those
    cons, by up to 6 line cons within 700 (urgent line jobs on one spot); 450 apart, 2 at once.
  - LINE_POPUP: from 4:00, bank >= 1500 or 15 s of income and spine labs < max(2, income / 150) -> 3 line cons build 2 nanos + a corvp 300
    behind them (away from the enemy start); handed to the spine (AdoptLab keep / AdoptNano).  At most 4, 60 s apart.
- `SCOUT_NET = { CREEP = false }`.
- eco_sim: no [LG] (no threats; the bank never met the pop-up trigger).  NOTE: `--set slot_spine.GRID={...}` REPLACES the whole GRID table --
  the pass-4 "PARALLEL 6 / FLOAT_CONS 12 cuts income" result was CORE_v5's GRID vs the framework's default GRID (2270/2140 vs ~1500-1800 at
  20:00).  CORE_v5's GRID options (FIRST_LABS, OFFSHOOTS, LAB_UTIL_GATE, SHORT_GROW ...) look costly in eco_sim: to sort out.
- **Game (20 min vs CORE_v5_1125): won by commander kill at 16:44**; income 373 vs 174 at 9:00, 2650 vs 365 at 15:00; float peak 7.0k at
  9:00 (9.7k before).  5 LLTs (6:01-9:21, up 7-27 s after the order, 2-6 cons each) killed 18 Incisors (~2.2k) for 2 lost.  1 pop-up lab
  6:28 (spine labs 1 < 2), up in 71 s (its nanos were not up before the frame: "0 nano(s) assisting"), handed to the spine 7:39.  65
  intercepts, 62 at 1000+ out.  BUT our eco lost by 10:00: 115 units / 6.6k -- Incisors killed 58 mexes, 37 winds, 12 cons 6:00-10:00,
  steadily: the LLTs come too late / too few for the line (2 at once, only threats on area_defence's list).

### Pass 6 (2026-12-15): mass + eco, spend everything; the swap to CORE_v5_NEEDS
User: "I mainly want to work on mass and eco right now.  Turn off the bombers and heavy push"; "work on spending everything ... you can lose
a little eco as long as the bank comes down"; LLTs "too late ... up to 3 per line group, only in range"; "Get rid of the impromptu lab";
"swap to a needs based one ... I want to work in that system from now on".
- CORE_v5: machine `v5_mass` (new: t1_air without ramp / burst / T2 air / the bomb posture), `UNIT_SWAP corshad = false`, `BOMB_RUN = false`,
  no Whirlwind in UNIT_ALLOW; `LINE_POPUP` off.
- LINE_LLT round 2: uncovered threats within 2500 of line cons; each lane (line group) up to 3 LLTs round its cons, one at a time, the spot
  inside the build range of the lane con nearest the threat, off the line slots, every lane con on it.
- **eco_sim spine variants** (2 seeds, bank 6-14 min mean / peak, income 10 / 14 / 19): base 1.1k / 4.8k, 625 / 1277 / 1418; no lab gate,
  no nano gate, more spine cons: IDENTICAL to base (those limits never bind in the sim); float growth earlier 3.0k / 16k; no short-grow
  2.6k / 8.8k; no con cap + 3 early cons 2.0k / 9.5k; the framework's default GRID 3.7k / 13.6k but 710 / 1632 / 2166 (the extra income is
  unspent bank).  The sim's peak (4.8k) is far below the real games' (7-10k): the real float is the spine's late start under threats.
- **Real games vs CORE_v5_1125 (one each):** R1 CORE_v5 as is: first spine lab 9:15, bank at 9:00 10.5k, eco lost by 10:00 2.5k, 10 LLTs, won
  by commander kill.  R2 + fast spine start (`CON_CAP 0`, `EARLY_CONS 3`, `NANO_BUILD_UTIL 0`, `FIRST_LAB_NANOS 0`): first spine lab 7:07,
  bank at 9:00 1.9k, eco lost 0.8k, 8 LLTs, won on phi.  **The fast start is in CORE_v5 and CORE_v5_NEEDS** (the sim said the opposite --
  trust the real games for the spine's start).
- **CORE_v5_NEEDS = the main bot from now on:** 3-way merge (base CORE_v5@HEAD, ours CORE_v5 now, theirs CORE_v5_NEEDS) -- conflicts resolved
  to the needs side (machine `needs_share` + `NEEDS`, no UNIT_ALLOW, BOMB_RUN false) with CORE_v5's extended UNIT_SWAP / GUARDS; NAME
  CORE_v5_NEEDS; needs `GUARD.FROM` (new in needs.lua) = 8:00 as DEFENCE_FROM.  eco_sim (2 seeds): 0 errors, income 668 / 1490 / 1740 (v5
  625 / 1277 / 1418) but bank 2.6k / 12.2k: the needs side spends less -- the next thing to work on.  Hand-play: CORE_v5_NEEDS_HUMAN.
- Line endings: Python text-mode writes on Windows had turned 19 edited files to CRLF (the repo is LF): converted back.

## Economy
7. **Nano columns as fill-anything spaces, like the starting lines.**  E.g. a 5x5 that can be filled by a fusion, a mex, some winds -- so the
   block is reactive instead of locked into ~20 fusions.  Spread the fusions out: today they chain-explode and all die (this game: 122
   fusions and 786 mohos lost by CORE_v5_NEEDS).
8. **Spine: the nearest con for a job**, or make a con near the job and use that one.  No walking across the map.

## Army
9. **Good logic for killing commanders with ground units.**
10. **Mass units AFK.**  The mass units stop moving a lot; they never used to.  Is a widget broken?  -> investigated first (below).

## Findings

### 10. Why the mass units AFK (2026-12-14, CORE_v5_NEEDS vs CORE_v5 log) -- no widget broke
- **No Lua errors** in the game (only the engine's NullProgram shader warnings).
- **click_army stops launching at ~8:00 in BOTH bots.**  `[CK] totals`: NEEDS launches=2 all game (both groups spent by 7:26), CORE_v5
  launches=3 (last spent 8:49); from then to 19:00 `groups=0 stage av=0`.  The raid logic gets no units.
- **area_defence's borrowed army takes them all.**  `[UC/army]` role COVER: 12 (8:00) -> 24 -> 50 (10:00) -> 88 -> 149 (12:00); BLOB (the
  stage) -> 0.  `[IDLE]`: 77-97% of army value idle from 8:00.
- **The mechanism** (`area_defence.lua` 417-472, `defence/threats.lua`, `defence/army.lua`):
  - any enemy ground group on our half, or within `SIDE_R` 3000 of an area (the forward spine is an area and grows toward the middle), is a
    threat; need = `COVER_MULT` 1.2 x its value;
  - the pool is every ground unit in no click_army group -- the stage's BLOB units included -- so new units are borrowed before they can
    form a raid group;
  - a threat that stands still and is not closing is in `line` mode: MOVE to a line `LINE_OFF` 400 in front of the threatened member; it
    only pushes out when have >= need, 300 per 6 s.
  - The threats at 9-11 min sat at x 5.5-6.5k (mid-map; we spawn at ~3k): the ENEMY's army, standing in its own COVER line.  Each bot's
    line is the other's threat, so both stand still facing each other and neither stage ever fills.
- **This is also item 3** (defenders line up in front of the base and cede ground).
- Fix ideas (not done): a still, non-closing group that is not at our eco is a raid TARGET for click_army, not a threat to borrow for;
  never borrow the stage below a floor so raids keep launching; once have >= need, go and fight it far out (fight mode), then hand the
  units to click_army (`CA.Adopt`) from where they stand.

## Pass 7 (2026-12-15): game t1g_7, the air-con lab, slot-based nano columns

**Game t1g_7 (CORE_v5_NEEDS vs CORE_T1G): lost, commander ~18:20.** Income flat from 11:00 (414 vs 1,035 m/s at 13:00), bank 12-13k from 13:00.
- Root cause: the nano columns never got air cons. The block's own air lab (ground con 29164 from 4:24) never went up; at 7:42 the line's air lab
  finished, `CheckAirLab` took "an air lab stands" and dropped the block's lab (the con stayed booked to `ncairlab` all game). The line's air lab
  then made 135 fighters, Shurikens, transports and 0 of its 18 ordered air cons (the raid lifted the hold: `AIR_CONS_FIRST` was off).
- Also: a 9-Gator raid killed 3 spine labs at 9:05; 7 offshoot labs sat idle with the bank full (`OFFSHOOT_ORDERS_ONLY`).

**Fixes (CORE_v5_NEEDS):**
- nano_cols/recovery.lua (NC_EARLY): only the block's own air lab counts; its con at HIGH builder priority; a dropped job gives its con back;
  the finished lab joins `T.capAirLabs` (air cons all game, also after the spine adopts it). eco_sim: the block's lab up at 5:30 (was ~6:30).
- macro_runtime `AIR_CON_LAB_HOLD`: any lab with an air con (T1 / T2) queued is held until it is built. lab_rules `AIR_CONS_FIRST` on, and a
  held lab takes no lab-order request either (lab_orders `consFirst`). Without it the T2 cons sat behind a "floor-fighter" put ahead of the
  queue every ~20 s from 11:05 to 16:50 (eco_sim). NOT in CORE_v5: with the old one-kind blocks the hold floods the retrofits (21-23 T2
  cons, 29 retrofits started, none finished by 19:00; income 20:00 2,729 -> 2,282).
- lab_rules: offshoot labs build only orders unless metal floats (bank > 25% of storage and > 15 s of income).
- radar_ring `RADAR_RING_OFFSHOOTS`: a tower behind each offshoot's first block.

**NC_SLOTS (user: "slot based like the lines ... spread out the fusions"):** nano_cols/layout.lua `SlotSpec` / `FusionPlan`, fronts.lua `SlotMix`.
- A block = 5 x 3 cells of 64; each cell a mex or a wind from the plan's energy short when the block starts (winds on the checkerboard first);
  the plan is recomputed after each block (3 fronts at one tick each took the whole short). T2: new blocks stay metal unless energy is short.
- T2 retrofit: energy block = 3 fusions in a row 96 apart (`NC_SLOT_FUSIONS = "row3"`, user: "Some chaining is fine ... not 10 dying if 2 die"),
  its third row kept; metal block = 15 mohos. `"spread2"` = 2 fusions >= 143 apart.
- eco_sim vacuum, 4 seeds (income m/s at 10 / 14 / 20 min): old blocks before the hold 521 / 1,002 / 2,729; old blocks + hold 537 / 972 / 2,282;
  slots (2 spread fusions, mix bug) 510 / 806 / ~1,700; slots row3 + hold 510 / 946 / 2,436. Seeds spread ~1.3x at 20:00.
- Chain stress test (scratchpad chain_test.py: Spring falloff, defs.json blasts, 2 adjacent killed): at full or 60% hp nothing chains in any
  layout; at 35% hp the old 4x2 fusion block loses all 8 fusions + 10-20 nanos, row3 / spread2 only the 2 killed (+3-4 nanos). Winds
  (windboom AoE 90 in today's defs) do not chain in any layout.
- Open: slot runs float energy at 18-19 min (fusions over-built late) and run 18-21 T2 cons; the T1 phase is ~5-8% below the old blocks at 12:00.

## Pass 8 (2026-12-15, night loop): the lean nano-col start in a real game; a stuck T2 lab session
- **t1g_8 (before the lean start):** lost, commander 17:07. Eco ahead (2,695 vs 1,363 m/s at 17:00) but the army ~20k (89 units; needs mass
  28-93 of 500); the base swarmed at 16:20 (~60k of enemy groups, 25 units borrowed). Nano-col nanos paid back in 460-540 s (line cons 35-120 s).
- **Lean start** (tracking_log #21): `FIRST_AIR_CONS 3`, ferry transport first + 4 ferried nanos, `AIR_CON_CAP {6, 300, 100, 16}`, `NC_LEAN`
  (nano rows by need / `PAYBACK_S 120`, no parking, HIGH priority), `NC_LEAP` off. eco_sim vacuum 4 seeds: income 20:00 2,858 -> 2,862 with
  the block's BP:eco 9-10 -> 1.6-2.8 at 11:00. `[NCBP]` row always on; find_weakness `nc_bp_overbuilt`; bot_testing now saves every result to
  `game_results/` and prints the WEAKNESS FLAGS block after every game.
- **t1g_9 (lean start):** lost on phi at 20:00 (phi ahead at 14-18 min: 20.4k vs 15.3k, 37.1k vs 28.1k). The block stayed lean (ratio 1.2-2.1),
  but: income flat 11-19 min (552 -> 840) with metal at the cap (11-18k) and energy short ("float m+ e-").
  - **Root cause:** build session 1+ held T1 air con 17727 on the block's T2 air lab (coraap) site from ~10:30 to the end ("idle 420 s,
    built 0, pending 1"; the idle-session log only logged). No T2 lab -> no T2 cons -> `t2 false` all game: no mohos, no fusions; the
    cells went all-wind (energy short 20-43%) and metal floated. Likely a blocked site (the block was raided all game: wrecks; eco_sim has none).
  - **Fix:** `NC_IDLE_ABORT_S = 90` (fronts.lua): a build session whose con stands idle 90 s with work pending ends; the block waits
    `NC_BLOCKED_S` 120 s; a T2 lab block becomes a reserved spot again so the lab goes to another spot.
- **t1g_10a / 10b (watchdog on):** 10b WON on phi (38.9k vs 22.3k at 18:00); 10a lost on phi at 20:00 although ahead at 14 and 18 min.
  Both: income flat ~1,000 m/s from 15:00. 10a: the watchdog aborted the lab session 3 times -- each lab site failed the same way: the con was a
  line BOT con (`[LN] con #10 out`), which cannot build coraap (tracking_log #22). Fix: lab blocks only for cons that can build the lab.
  New find_weakness flags after every game: no_early_warning (a Rover at the base unseen at 5:31), army_scattered, lab_underused,
  aa_coverage_gap, slow_builds (173-198 builds over 20 s, 117-143k metal sat half-built). `nc_bp_overbuilt` needs >= 2k of BP (8:00 false alarm).
- **t1g_11a / 11b (lab-con fix): both WON on phi** (30.2k vs 22.5k, 33.8k vs 19.2k at 18:00); `nc_no_t2` not flagged, income 2,040-2,150 m/s
  at 19:00. With 10b: 3 wins in a row. **Frozen as `bots/fmp/frozen/NEEDS_1215`** (the mirror baseline).
  - Next: metal floats 38-76k at 17-19 min (11b: income 1,159 -> 1,981, spend 1,186 -> 1,445). The nano cols are fine (payback 36-65 s).
    The spine grew 15 -> 18 blocks in 15-19 min with 28-31 idle cons in its pool, "nanos allowed 38-48 need 307-535"; "wants 4 more corvp,
    free slots 6, jobs 0/21" (the free slots are not T1). eco_sim does not float there (vacuum). Logging why (`grid: floating but no block`).
- **t1g_12a: lost (commander 17:41, 1,127 from base, 51 enemies near); t1g_12b: draw (phi tied at 20:00; 36.6k vs 18.3k at 18:00).**
  - **Spine float, root cause:** `grid: floating but no block: 4-9 block jobs still building (PARALLEL 4)` every minute 10-19 min. 7 of the 9
    blocks opened after 10:30 were OFFSHOOT blocks (base edges, raided, slow), and GridGrow counted their jobs against PARALLEL: the main
    lattice (toward the enemy) opened 2 blocks in 9 minutes with 14-25k banked. Fix: GridGrow counts only the main lattice's block jobs.
  - The army then cannot be rebuilt: 12a army 30.6k (14:00) -> 19.3k (16:00) while the needs budget grew 71k -> 119k and metal banked;
    needs mass 148 -> 79 of 500; a 125-unit / 27.8k enemy army in the main base at 17:20 met nothing (army 0 on every threat).
  - Raids: 35 launches, lost 35.1k for 16.8k killed (backlog: raids that trade badly never stop).
- **mir_1 (offshoot-growth fix vs frozen NEEDS_1215): WON on phi** (42.2k vs 35.3k at 18:00); bank 15-17 min 0.4-0.7k vs the frozen copy's
  33-56k: the float fix works.
- **t1g_13a: lost on phi at 20:00** (ahead 38.4k vs 19.3k at 18:00). The nano cols built nothing 12:46-16:33 (eco 4.1k flat, 6-10 nanos,
  t2 false): one T2 lab job ran 4 min on an energy short and the lean build gate ("one unhelped block at a time") counted it -- every other
  front waited. Fix: the lean gate ignores lab blocks (they still ask for a nano row).
- **Record since the freeze:** vs CORE_T1G L (12a, commander), D (12b), L (13a); mirrors vs NEEDS_1215: W (mir_1).
- **mir_2 (slots swapped, frozen in slot 0): frozen WON on phi** (42.7k vs 26.5k at 18:00) -- mirrors 1-1, each won by slot 0. The new bot's
  nano cols started late in that game: the block's own air lab job (ground con 16675 at 3:55, a line bot con) never placed the lab; another
  con built it at 10:24 (same as t1g_7). Fix: a watchdog on that job -- no lab frame 45 s on and no build order for it in the con's queue:
  log the con's commands, let it go, the next con tries (eco_sim: the con walks / waits with its order, so the order counts as progress).
- **t1g_14a: lost on phi** (25.1k vs 21.9k at 18:00; 87k banked at 19:00). The main lattice still sat at "4-6 block jobs still building".
  New: `GRID.FLOAT_FORCE_S = 20` (bank >= 20 s of income: blocks open past PARALLEL, one per FLOAT_GAP_S) and the float row lists the stuck
  jobs (index, age, builders, nanos built / released) to find why their nanos do not finish.
- Record since the freeze: vs CORE_T1G L, D, L, L; mirrors 1-1.
- **mir_3 (new bot in slot 1): new WON on phi** -> mirrors 2-1 for the new bot. **t1g_15a: lost on phi** (30.2k vs 31.7k at 18:00): the spine grew
  this time (FLOAT_FORCE: blocks 18 -> 29 in 14:26-17:10; some "OpenBlock found no cell"), but the base was taken apart 13-19 min (10-28 nanos
  a minute lost, 9 fusions at 15:00, 47-63 winds a minute at 18-19, labs 17 -> 9; spend 766 -> 137 m/s with 41k banked). Our army (IDLE row)
  22-29k at 12-16 min with the needs at 110-165 of 500 mass while the budget grew 58k -> 116k: production capacity, not budget, binds.
  `COVER_BUILT_ONLY` not needed: this bot runs `HOLD_COVER = false` (raids launch regardless), so production-as-cover only changes the log.
- Record since the freeze vs CORE_T1G: L, D, L, L, L. Check of noise: frozen NEEDS_1215 and the new bot vs CORE_T1G side by side next.
- **Side by side vs CORE_T1G: frozen NEEDS_1215 LOST (commander, ~17:40) and the new bot LOST (commander 18:08)** -- the slump vs T1G since the
  freeze is not from tonight's changes (variance; CORE_T1G out-grew both by 13:00 in these two: 982-1,098 vs 542-582 m/s).
- **Commander deaths decide games** (t1g_8, 12a, frozen, 16a). 16a: dist from base 631 -> 941 -> 1,546 -> 2,516 in 16:30-18:00, at the end 55
  enemies and 1 friend near it. `commander_guard` evaded straight away from the danger's centroid: in an overrun base that is out into the
  open. Fix: `CMDR_FLEE_SMART` (commander_guard `FLEE_SMART`): the flee point is the best of 8 directions by friends (x2) minus enemies (x6)
  within 600, away from the danger, and within `FLEE_HOME_R` 1,200 of home.
- **t1g_17a / 17b (CMDR_FLEE_SMART, both slot orders): both WON on phi** (36.7k vs 14.8k; 29.5k vs 19.8k at 18:00). Mid-game float still
  10-17k at 13-17 min.
- Backlog: `AIR_CON_LAB_HOLD` now has a timeout (macro_runtime TileLabHold): a lab held 150 s in a row is free for 60 s (a con it cannot
  finish -- unit cap, a lost order -- no longer holds it for good). eco_sim unchanged (16:00 1,426 m/s, 2 seeds).
- **mir_4 (new in slot 0): new WON on phi** (close at 18:00: 29.8k vs 31.0k) -> mirrors 3-1 for the new bot.
- **t1g_18a: lost on phi** (income ~490 m/s 13-17 min, 12-14k banked, t2 only at 18:00); **t1g_18b: WON on phi** (38.4k vs 22.4k at 18:00).
  - 18a root cause: every con given the block's own air lab held commands "40,25" (REPAIR / GUARD) -- BAR's stock idle-builder widgets, which
    eco_sim does not run -- so blueprint_placer's single-builder Update (`isBusy = #cmds > 0`) never gave the build order; the watchdog cycled
    cons 3:54-7:00+. The same stall can hit every single-builder placer session in real games (nano-col blocks: slow_builds, "block jobs still
    building").
  - Fixes: recovery.lua gives the air lab's build order directly (queue cleared) when the con holds none; blueprint_placer `FOREIGN_IDLE`
    (macro `PLACER_FOREIGN_IDLE`, on in CORE_v5_NEEDS): a first order of GUARD / PATROL / FIGHT or a REPAIR of a frame not the session's
    counts as idle. eco_sim 2 seeds: 14:00 984 -> 913, 16:00 1,426 -> 1,440 (noise).
- Record since the freeze vs CORE_T1G: L D L L L | L(frozen) L | W W | L W. Mirrors 3-1.
- **t1g_19a / 19b (FOREIGN_IDLE): both LOST on phi at 20:00 while ahead at 18:00** (33.5k vs 25.0k; 36.8k vs 14.0k). Late collapse 18-20 min:
  19a income 1,310 -> 608 and energy 9.5k -> 4.6k in 17-19 min. 19b: army 248-284 units (54-58k) but 52-81% of its value idle 15-19 min
  (the [IDLE] count includes fighters / Shurikens at home); the defence had 78 units borrowed (COVER 79-110 in the broker) spread over 7 threats
  in `line` mode while the 42-unit group at the spine (11.5k) got 2.3-6.8k; raid groups 0 from ~14:00 (21 launches, lost 35.0k for 23.9k).
  Next to look at: the defence spreads the borrowed army over every threat instead of massing on the biggest (no priority by value / distance
  to eco), and units in `line` mode stand still.
- **t1g_20a: WON by commander kill** (31.7k vs 18.2k at 18:00); **t1g_20b (slots swapped): WON by commander kill** (40.2k vs 15.0k);
  **mir_5 (new in slot 1): new WON on phi** (the frozen copy banked 77-85k at 17-19 min, the new bot 8-33k) -> mirrors 4-1.
- Record since the freeze vs CORE_T1G: L D L L L | frozen L, L | W W | L W | L L | W W.
- **t1g_21a: lost on phi** (ahead 36.3k vs 27.5k at 18:00; CORE_T1G's income 2.7k -> 5.0k at 17-19 min vs ours 1.35k -> 1.83k, 66k banked);
  **t1g_21b: WON on phi** (36.8k vs 22.0k). 21a's float row named the stuck jobs: "#11 462s b2 2/4, #10 483s b2 2/4, #18 221s b0 0/4" -- block
  jobs 4-8 min old (one with no builder) held the lattice at PARALLEL. Fix (slot_spine GridGrow): skipped nanos are not work left; a block job
  older than `GRID.STUCK_JOB_S` (240 s in CORE_v5_NEEDS) no longer counts against PARALLEL. eco_sim 2 seeds 20:00 3,014 -> 3,072 m/s.
  Still open: why those jobs' nanos are not built (builders on the job, nothing placed) -- likely the same placer stall family as FOREIGN_IDLE.
- Record since the freeze vs CORE_T1G: L D L L L | frozen L, L | W W | L W | L L | W W | L W. Mirrors 4-1.
- **t1g_22a: lost on phi** (slot 0; income ~660 m/s 15-17 min); **t1g_22b: WON** (slot 1). By slot since 17a: slot 1 (our bot as team 1) won 5
  of 6, slot 0 won 2 of 6. In 22a the block's own air lab stood at 5:45 (the direct-order fix worked: "no build order ... order given"), but
  4 nano-col sessions sat idle at 7:00 with empty queues and 15 items pending, and the first block took ~4 min: the idle-session row now
  shows the first pending item's state (status, defer, test fails, seal defers, waits, claim) and the session's pause / interrupt.
- **t1g_23a / 23b (slot 0): both LOST** (23a commander, 23b phi). The idle-session detail: 4 sessions at 7:00 with idle cons, first item
  "pending, defer -, fails 0, claimed nil", not paused -- the placer never ran. **Root cause:** `CB.Update` (the con broker: hand-out, every
  job's sessions, cons asked from the labs) ran only in UpdateGrids, i.e. from the LINE's air lab (7:10 in 23a). With NC_EARLY the block's
  sessions start when the first air cons come out (AssignCons on UnitFinished) and then sat unrun. 23a: the block kept 2 nanos all game (the
  2 stuck nano sessions held NANO_SESSIONS), eco 4.1k by 19:00. **Fix:** LT.Update runs `CB.Update` while NC_EARLY's block is open and the
  phase is not "grids" yet. eco_sim 4 seeds: income 10 / 16 / 20 min 484 / 1,427 / 2,862 -> 454 / 1,550 / 3,171.
- **t1g_24a (slot 0): lost on phi at 20:00 while ahead at 18:00** (29.4k vs 21.7k; 68.9k banked at 19:00); **t1g_24b (slot 0): WON**
  (41.5k vs 25.2k). The "ahead at 18:00, behind at 20:00" pattern: 19a, 19b, 21a, 22a, 23b, 24a. phi counts economy only as far as the army
  can protect it, so the late float + a thin late army lose the end score -- next to work on: spending the late bank (army) at 17-20 min.
- Record since the freeze vs CORE_T1G (excluding the frozen pair): 10 W, 11 L, 1 D; last 10: 6 W 4 L.
- 24a float detail: the stuck block jobs had NO builders ("#18 207s b0 0/4, #21 144s b0 0/4, #22 110s b0 0/4"); the spine's own cons fell
  31 -> 18 -> 8 -> 6 -> 5 in 15:30-19:30 (they die at the front) while the line held 35-42 lane-done cons. Replacement cons only come through
  lab_rules' "spine" TOP-UP, which never fires while the spine labs' queues are full of army. Fix: slot_spine `CON_SHORT_FIRST` (on in
  CORE_v5_NEEDS): `M.ConShort()` (short of the con target while there is work) joins lab_rules' spine-con-first, so the con goes AHEAD of the
  queue. (Raising CONS_MAX 10 -> 16 / FLOAT_CONS 8 -> 12 instead: eco_sim 4 seeds 20:00 3,171 -> 2,912, reverted.) eco_sim unchanged with
  CON_SHORT_FIRST (cons do not die there).
- **t1g_25a (slot 0): WON** (25.2k vs 17.2k at 18:00); **t1g_25b (slot 1): lost on phi at 20:00 while ahead at 18:00** (32.3k vs 24.8k).
  25b at 20:00 (bot_score --detail): CORE_T1G income 3,162 vs ours 2,412 m/s, army 73k vs 49k -> economy_security 0.74 vs 0.59. The late
  flip = CORE_T1G's eco (its classic nano cols, lots of build power) overtakes ours in 16-20 min, then its army. eco_sim says the lean block
  scales as well (20:00 3,171 vs the old start's 2,858), real games say it falls behind late: check PAYBACK_S / AIR_CON_CAP late.
- **t1g_26a (slot 0, CON_SHORT_FIRST): LOST** (behind from 10:00: 9.2k vs 19.6k at 14:00); **t1g_26b (slot 1): WON by commander kill**
  (CORE_T1G's income 11 m/s at 19:00). 26a: losses 30-40 a minute from 6:00, 60-170 a minute 10-13 min -- 220 Gators and 48 nanos by 13:00
  ("none:static" lost 28k of FMP value by 10:00, mostly spine nanos), to CORE_T1G's Gators / Levelers / Raiders; the army traded about even
  (BLOB 11.5k lost / 9.0k killed). Slot 0 record recently: L L L W W L; slot 1: W W L W. From slot 0 the forward spine sits in CORE_T1G's
  attack path and the defence cannot hold it -- the next thing to look at (defence of the spine from slot 0), not eco.
- **t1g_27a (slot 0) / 27b (slot 1): both LOST on phi at 20:00 while ahead at 18:00** (27.1k vs 22.8k; 29.9k vs 22.9k). 27b at 19:00: 81.6k
  banked, 229 nanos of which 96 "free" (no assignment) and 87 idle, 31 labs (25 building) -- spend 1,369 of 2,211 m/s; the spine grew this
  time (blocks 24 -> 32 in 16:14-17:57) and kept 18-34 cons. Fix: global_ledger `FREE_ASSIST` (on in CORE_v5_NEEDS): while metal floats every
  free idle nano guards the nearest busy lab in its reach at nano_broker `PRIO.FLOAT` (5, the weakest claim), released when the float ends.
  eco_sim unchanged (it never floats there).
- **t1g_28a / 28b (FREE_ASSIST + CON_SHORT_FIRST): both LOST** (28a phi; 28b wallclock -> unit_count_fallback); the float got WORSE: 74k / 124k
  banked at 19:00. FREE_ASSIST moved only 1-3 nanos a minute (the free nanos are not in reach of a busy lab). The spine's cons still 6-8 at
  18:30-19:30: CON_SHORT_FIRST asks, but in a float `ConCapReached` caps the spine at FLOAT_CONS + 1 = 9 cons, so NextOrder never gives one.
  Fix: GRID `FLOAT_CONS` 8 -> 20 in CORE_v5_NEEDS (it only acts while metal floats, which eco_sim never does).
- **User (morning): "It looks better to me but performs worse ... How are the line cons doing ... cut the [air lab] in the line."**
  - Line cons by 10:00, every game tonight: before ~03:30 ~45 (35-52), line buildings ~290; after ~03:30 ~36 (21-55), ~240. The drop starts
    with blueprint_placer FOREIGN_IDLE (games from 03:51): it counted our OWN GUARD orders (cons assisting labs) as idle and cancelled them
    (eco_sim had shown 14:00 -7%). `PLACER_FOREIGN_IDLE` OFF in CORE_v5_NEEDS (the air lab keeps its direct-order fix).
  - `LINE_AIR_LAB_VIA_NC = { WAIT_UNTIL = 8:00 }` (line_transition UpdateWait): with NC_EARLY the block's own air lab is the line's air lab --
    no second one; the line waits for it until 8:00, then builds its own. eco_sim 4 seeds (both with FOREIGN_IDLE off): line air lab kept
    8 / 10 / 14 / 20 min 298 / 458 / 911 / 3,154 m/s -> cut 329 / 490 / 1,029 / 2,766 (better to 14 min, worse at 20).
  - CORE_T1G picks up three framework changes that are not opt-in: slot_spine GridGrow (skipped nanos / jobs with no nano left no longer
    hold growth), nano_cols recovery (a con of an abandoned air-lab job is given back), nano_cols StartBuild (a lab block only for a con that
    can build it). Its late income is often 3.6-5.0k m/s at 19:00 in the later games vs ~1.8-3.1k early in the night.
- **t1g_29a / 29b (FLOAT_CONS 20, old FOREIGN_IDLE on): both LOST on phi_wallclock** (the games hit the wall-clock limit, 1,110 s). Next pair:
  FOREIGN_IDLE off + LINE_AIR_LAB_VIA_NC.

### Pass 9 (2026-12-15 morning): nano columns T2 only (`LT_CFG.NC_T2_ONLY`, user: "Experment with having the nano cols only do t2")
- **The option** (nano_cols/fronts.lua, needs `NC_SLOTS`): the block builds no T1 eco.  The build fronts make only the T2 air lab (and
  rebuild a lost lab / air lab); every eco row becomes a VIRTUAL slot block (`b.virtual`, all cells moho) that the retro fronts build
  straight as mohos / fusions once T2 is up.  `NC_T2_ONLY = { LAB_INCOME = 300 }` plans the first T2 lab at that income (instead of
  `NC_T2_LAB_INCOME`).  The line carries the T1 eco until then.
- **Deadlock 1:** the build front was held to the nanos' reach, but the block has no nanos before T2 -> the reserved lab row 2 rows out
  was never reached (labs 0/0 all game).  BuildForward skips the reach check before T2 under T2-only.
- **Deadlock 2** (seed 2 at LAB_INCOME 250): a ground con (cannot build the T2 air lab) took the front, laid the reserved spot and walked
  the whole column turning rows virtual; BuildForward was nil from then on, so Startable never let a T1 air con take the spot.  Now the
  front stops at the spot under T2-only, and Startable counts an empty reserved spot in the column.  Seed 2: 694 -> 4,329 m/s at 20:00.
- **pair t1g_30a / 30b (no T2-only; FOREIGN_IDLE off + LINE_AIR_LAB_VIA_NC):** won from slot 0, lost from slot 1, both phi_wallclock (30b
  ended ~12 min).  CORE_T1G's own nano columns flagged `nc_no_t2` in 30a.
- **eco_sim 4 seeds, `NC_T2_ONLY = { LAB_INCOME = 300 }` after both fixes:** 8 / 10 / 14 / 20 min 334 / 384 / 1,222 / 4,236 m/s (20:00 range
  3,864-4,530) vs the current bot's 329 / 490 / 1,029 / 2,766.  Behind at 10:00 (no T1 eco in the block), ahead from 14:00.  ON in CORE_v5_NEEDS.
- **The record question (user: "did you go from a bot that was winning vs T1G decently well to one that barely holds parity?"):** saved games
  vs CORE_T1G: before the freeze 3 W 3 L 1 D; since 11 W 22 L; last 12 3 W 9 L.  CORE_T1G's income at 13:00 unchanged (mean 662 -> 655), at
  18:00 +11% (1,757 -> 1,949).  Ours at 13:00 685 -> 590 (-14%), at 18:00 1,249 -> 1,390.  Running frozen NEEDS_1215 vs CORE_T1G in both slots
  to separate "CORE_T1G got stronger" from "we got worse".
- **Frozen NEEDS_1215 vs CORE_T1G, both slots: both LOST** (game_over / phi) -> the frozen copy is 0-3 vs today's CORE_T1G (it was ~even with
  the older CORE_T1G): CORE_T1G got stronger from the shared framework fixes, on top of our own mid-game drop.
- **User (morning 2): line scaling through T1** ("the nano cols starting faster kind of revealed that they were not the best thing to be using
  at least in t1"; "Want to get rid of that 384 vs 490 m/s difference").  New, all on in CORE_v5_NEEDS:
  - `LANE_MOVE_ON` (line_crew `LC.MOVE_ON`): a lane-done con takes the free lane whose first stop is nearest to it, or grows the fan row
    nearest to it (`LC.NearestFreeLane`, `GrowRow(crew, x, z)`); new cons too (from either lab).  Guards (HELP_LANES) only when none is left.
  - `CAP_MODE = { ECO_ONLY = true, ON_FRAC 0.85, OFF_FRAC 0.80, FREE 450 }` (cap_mode `ECO_ONLY`): only the T1 eco cull (winds first while
    energy is the fuller bank, else mexes; reclaimed by a nano in reach, else self-d); WG.CapMode.on stays false (no lab whitelist / army
    cull); culled line slots are not rebuilt (`LC.MarkCulled`) and the line starts nothing while the cull is on (`LC.CAP_FULL`).
  - `CON_LAB2 = { AFTER = 20, NANOS = 2 }` (line_transition/con_lab.lua): after con #20 the medoid of the fan rows still to open is opened
    and its first 3x2 slots hold a T1 bot lab facing its corridor, 2 nano slots beside; HELPERS (2) nearest free line cons REPAIR each frame
    with its builder (user: "Don't build a nano with one con have ~3 build the same one"); the lab is held and queues line cons like the
    starter lab (one open order, 5 s gap).  eco_sim s1: lab 5:16 -> 5:39 (23 s; 63 s alone), nanos 5:49 / 6:11 (alone 6:23 / 7:26).
  - `NC_FROM_LINE` max 3 -> 1 (with T2-only the block has no T1 work for line cons).
  - eco_sim 4 seeds, 10 / 12 / 14 / 20 min: old 490 / - / 1,029 / 2,766; T2-only 384 / 669 / 1,222 / 4,236; + the above 434 / 777 / 1,445 /
    4,462.  At 10:00 the line is metal-bound (pull 917 vs 440 income, energy bank full): more cons do not close the last 10%, mexes would.
  - Tried and reverted: `ROW_MAX` 3 -> 5 (the fan ran out at 7:48 with 3): 10 / 12 / 20 min 443 / 854 / 3,810 (the bigger line box moves
    the nano columns).
- **Pair t1g_31a / 31b** (all of the above + NC_T2_ONLY) running.
- **Pair t1g_31a / 31b: both LOST by commander kill at ~18:00** (31a killer corraid, slot 0; 31b corshad, slot 1).  31b's eco was ahead
  (18:00 2,228 vs CORE_T1G 1,724); 31a's never got going (13:00 328 vs 644; con lab only at 9:08; 44.8k of static lost by 14:00 -- the
  slot-0 raid problem, the block wiped by 16:00).  Replays kept (replays/ + the demos folder, renamed `..._31a_...` / `..._31b_...`).
- **Measures (user: "more than 45 seconds is a mistake, and more than 30 is questionable ... less than 25"):** the tracker's `[TRK] build`
  row now grades BUILDINGS (not mobile units): b25 / b30 / b45 per window + cumulative, per category, and the window's slowest building
  (`worst=<unit>:<s>@<x>,<z>`); find_weakness `build_mistakes` (> 45 s, from 3) and `build_questionable` (30-45 s; categories named).
  `nc_bp_overbuilt` skips the T2-only wait (no eco and no T2 yet), and `[NCBP]` "eco built" now counts every finished eco unit in the block
  (it missed slot-block T2 cells: 0.0k all game in pair 31).
- **31b root cause (commander killed by 116 Whirlwinds at 18:46):** no fighter production.  lab_rules' fighter target (enemy air x 1.0)
  was 150-320 fighters from 14:00; we had 3-23.  One T1 air lab (SPINE_AIR_LAB joins ONE, via SetRequired) made fighters, Shurikens,
  transports and 8-16 scouts a minute (`lo-wing:air` / `picket-scout` corfinks: the "scouts lost for nothing" backlog); 14k banked, 11 of 18
  labs idle at 16:00.  (With PORTFOLIO BOMB = false the needs' escort fighters are off too; needs `FIGHTERS` is read by nothing.)
  Fix: lab_rules `SPINE_AIR_LABS = { PER = 2500, MAX = 6 }` (on in CORE_v5_NEEDS): the spine keeps max(1, ceil(unmet fighter value / PER))
  T1 air labs through slot_spine SetLabMin (merged with heavy_push's), held 120 s after the demand falls.  eco_sim 2 seeds: air labs wanted
  1 -> 2 -> 3 -> 4 at 3:20 / 12:02 / 13:28 / 14:36; income 10 / 14 / 16 min 396 / 1,468 / 2,158 (unchanged).  Pair 32 runs without it.
- **User (afternoon): "the missallocation of recources early" matters more than fighter production.**
  - **Spine cons (user: "22 at 7:10 for no reason"):** t1g_31a 12 / 23 / 33 spine cons at 6:30 / 7:30 / 9:30 (12-21 idle), line 14-16.  Two
    causes: (1) GRID FLOAT_CONS 20 (my overnight change for the late float) also applied to gridShort (the army wants more labs than the spine
    has: true from ~6:00) and to a small early bank; (2) LANE_CON_TO_SPINE 10: lane-done line cons joined the spine (eco_sim s1: 6 of them
    7:17-9:23).  Fixes: slot_spine `FloatConTarget` -- GRID `FLOAT_CONS_PER_INCOME` (float: at most CONS_MIN + income / 75) and `SHORT_CONS`
    (4 when only short of labs); `LANE_CON_TO_SPINE = 0` (the cons move on to a new line).  eco_sim s1: spine 4 / 9 / 11 cons at 6:30 / 7:30 /
    8:30+ (was 4 / 10 / 15 / 17), line 42.
  - **GUARD on labs -> REPAIR the unit on the pad** (user: "use repair commands on units that actually exist to build them not just
    guard"): nano_broker `LAB_REPAIR` (macro `NANO_LAB_REPAIR`, on): a Guard of a factory is a "labassist" claim -- REPAIR of
    GetUnitIsBuilding(lab), re-pointed in Sweep when the next unit starts, no order between units (the nano auto-assists).  [GL] shows
    `[lab-repair n]`.  (The other GUARDs on labs are the sink's decoy commanders: late game, left alone.)
  - nc_bp_overbuilt: the T2-only exemption removed (user: "don't exempt the bp waiting for t2").
  - `LINE_LLT = false` (user: "turn off the llt intrurp in the lines for now I need to come up with better triger condtions").
  - eco_sim 4 seeds (lab repair + spine cons + LANE_CON_TO_SPINE 0), 10 / 12 / 14 / 16 / 20 min: 438 / 862 / 1,532 / 2,499 / 4,289 (before
    434 / 777 / 1,445 / 2,216 / 4,462).
  - **t1g_32a (before these): WON by commander kill.**  New flags: build_mistakes 11 of 699 buildings over 45 s, all nanos (slowest
    cornanotc 164 s); build_questionable 27 more nanos over 30 s.  nc_no_t2: the T2-only block's lab job (8:46) had 1 con + 1-3 nanos all
    10-13 min while the share machine sent 70-95% of income to the army and the block's eco spend was 48-117 m/s -- never finished.  Next.
  - User: "it makes many more transports than it needs. They are idle most of the time" (lab orders `lo-lift:transport`).  Backlog.
- **One T2 air lab in the block** (user: "only make one t2 air lab and a few t2 cons at least at the start. There were two t2 air labs for no
  reason"): the 2nd came from NC_T2_LAB_NEED's "no lab free for fighters" rule (the only lab is the con lab, fighters always short) -- 31b:
  planned 9:10 and 9:44.  `NC_T2_LAB_FIGHTERS = false` (on in CORE_v5_NEEDS): no block lab for a fighter shortage (fighters: SPINE_AIR_LABS).
  eco_sim 4 seeds, 10 / 12 / 14 / 16 / 18 / 20 min: two labs 438 / 862 / 1,532 / 2,499 / 3,657 / 4,289 -> one lab 442 / 728 / 1,442 / 3,040 /
  3,996 / 4,324.  `NC_T2_CONS = { N = 3, PER_INCOME = 500 }` (a cap on the retro T2 con sessions) cut it to 708 / 1,201 / 1,987 / 2,566 /
  3,183 (400+ nanos waiting on 2-8 T2 cons) -- left off; without it the T2 cons ramp 2 / 5 / 6 / 13 / 20 at 10:30-14:30.
- **The checks (user: "Do none of the effecieny checks catch this stuff I have pointed out?").**  Mostly no:
  - spine over-making cons: nothing flagged it (bp_overbuilt reads [LED] spend rows, which these games do not have).  New find_weakness
    `cons_idle` (from the [CB] rows: spine pool idle + free cons >= 6 and > 20% of all, from 5:00): fires on 31a (28 of 45 spine cons idle at
    10:30), 31b, 32a (43 of 54 idle at 14:30) -- and on CORE_T1G (37 of 39 at 13:06): the shared spine over-makes cons there too.
  - idle nanos / GUARD instead of REPAIR: nothing.  New `nanos_idle` (from the [GL] rows, now kept in bot_echo: > 25% of >= 10 nanos idle,
    from 6:00); it reads only games from now on.
  - two T2 labs: `lab_underused` caught it (30b: 6 rows with 2+ T2 air labs under 50%) -- flagged, not acted on.
  - slow nanos: `build_mistakes` / `build_questionable` (new today).  Idle transports: nothing yet.
- **Longer lines** (user: "extend the lengh of the lines so the cons have more time working ... extend the t1 eco phase"): `FAN_COLS = 32`
  (back rows 16 -> 32 columns) and `LINE_K_LAST = 23` (the 4 main lanes 16 -> 24 columns).  eco_sim 4 seeds, 10 / 12 / 14 / 16 / 18 / 20 min:
  442 / 728 / 1,442 / 3,040 / 3,996 / 4,324 -> 568 / 870 / 1,770 / 3,322 / 4,028 / 4,150 (FAN_COLS alone: 442 / 784 / 1,628 / 3,428 /
  4,181 / 4,344; side rows ROW_COLS 32 -> 48 changed nothing).  The 10:00 gap to the old bot (490) is closed.  (eco_sim `--set macro_runtime.*`
  does not reach a bot's own MACRO.Install options: variants were temporary bot copies, deleted after.)
- **t1g_32b: LOST on phi_wallclock** (slot 1) -> pair 32 1-1.  Pair 33: 33a (lab repair + spine cons, before the one-lab change), 33b (+ one T2
  lab, before the longer lines) running.
- **t1g_33a (lab repair + spine-con fix; two T2 labs): WON by commander kill** (slot 0).  cons_idle 3 minutes (was 6-7), worst now late (30 of
  51 spine cons idle at 17:30).  build_mistakes: 78 of 1,005 buildings over 45 s (52 nanos) -- the slow nanos sit on the forward spine
  (x 3.7-5.5k, from 6:30) and in the block's T2 (x 1.2-1.7k, from 11:00).  Root cause: GRID PARALLEL 4 blocks x CORE_NANOS 2 frames on 4-9
  spine cons -> one con a nano (~66 s alone); fewer spine cons made it show.
  - `GRID.CONS_PER_BLOCK = 3` (slot_spine GridGrow): at most one main-lattice block job per 3 spine cons, FLOAT_FORCE_S included.
  - blueprint_placer `TEAM_BUILD` (macro `PLACER_TEAM_BUILD = 3`): in a distributed session a free builder first helps an item another
    builder is on (REPAIR its frame, waits by it <= 15 s for the frame) while it has < 3 builders, then claims a new item.
  - eco_sim 4 seeds 10 / 12 / 14 / 16 / 18 / 20 min: 568 / 870 / 1,770 / 3,322 / 4,028 / 4,150 -> 568 / 862 / 1,890 / 3,464 / 4,111 / 4,258;
    s1 nano build time p90 27.7 -> 21.7 s, max 337 -> 192 (749 nanos vs 582); slow labs 29 -> 20.
- **t1g_33b: INVALID** (phi "win"): both bots built nothing all game (cons 0, income 70 m/s, 42 units, 1% of the map seen) -- neither starter
  lab ever queued con #1; no Lua error in the log; the load took 3:13 (3 eco_sim runs were going at the same time).  34a, started 2 min
  later with the same files, ran normally (con #1 at 0:46, 48 cons / 888 m/s at 13:45).  Not counted.  (A harness check for "no con by 2:00"
  would catch this kind of dud run: backlog.)
- **t1g_34a (all but one T2 lab / longer lines / team build): WON by commander kill** (slot 0) -> valid record 33a W, 34a W.  cons_idle NOT
  flagged (was 3-7 minutes); build_mistakes 31 of 1,298 (was 78 of 1,005); nanos_idle (new): 7 minutes, worst 14:00 81 of 161 idle --
  [GL] 14:00: 82 on lab-repair, 73 unassigned, 11 of 25 labs idle, bank 484 (metal-bound): the idle nanos are build power bought that metal
  cannot feed, not misplaced.  nc_bp_overbuilt: the T2-only block built 6 -> 43 nanos 11-13 min with no eco yet (T2 came ~13:00).  Next:
  the nano counts (spine "allowed" nanos and the block's pre-T2 nanos) against metal, not BP.
- **t1g_34b (everything): LOST on phi** (slot 1) -> valid record 33a W, 34a W, 34b L.  Eco ahead to 16:00 (13:00 964 vs 780, 16:00 2,186 vs
  1,548), then 134k banked at 18:30 with 437 units, 142k of eco destroyed (undefended_economy).  Root cause: GRID.CONS_PER_BLOCK held the
  lattice at 7 block jobs for 23 spine cons from 15:16 ("floating but no block").  Fix: the cap is skipped in a real float (FLOAT_FORCE_S).
  eco_sim unchanged (it never floats).  Not yet in a real game.  (Paused here 2026-12-15 afternoon: the user restarts the PC.)
- **User (after the restart): "The problem was the nano cols and spine.  The nano cols built way to much bp early and the t2 lab was not in
  range of the all the nanos ... The spine got all its nanos stolen by the offshot grids."**
  - **Offshoots OFF** (`GRID.OFFSHOOTS = false`, `RADAR_RING_OFFSHOOTS = false`; user: "I have not ever seen an offshot get value ... could
    better be served by just investing in more air").
  - **A little more air:** lab_rules `SHURI_MAX` 25 -> 35, `SHURI_STEP` 6 -> 8, `AA_VALUE_RATIO` 1.0 -> 1.25 (fighters vs the enemy air);
    the spine's T1 air labs follow the demand (SPINE_AIR_LABS).
  - **The nano plan** (NC_T2_ONLY `NANO_PLAN`, fronts.lua T2OnlyNanoOK; replaces NC_LEAN's BP test while T2-only): before T2 only `AIR_NANOS`
    (6) nanos for the block's T1 air lab; a planned T2 lab block gets the free nano rows of the two columns beside it, nearest first, until
    `LAB_NANOS` (8) nanos reach it (StartNano: "nano row q feeds the planned T2 air lab"); after T2 a new row only while a retro block next to
    the front has < `RETRO_NANOS` (6) nanos in reach, the block's nanos pay back within `PAYBACK_S` (90 s), or metal floats (> max(1500, 20 s
    of income)).  NanoForward skips rows already built out of order.
  - eco_sim 4 seeds 10 / 12 / 14 / 16 / 18 / 20 min: 568 / 862 / 1,890 / 3,464 / 4,111 / 4,258 -> without PAYBACK_S 591 / 884 / 1,291 / 1,968 /
    2,816 / 3,540 (BP starved after T2, payback 40-54 s) -> with PAYBACK_S 90: 591 / 942 / 1,730 / 3,174 / 4,348 / 4,477.  s1: T2 at 9:00
    (13 nanos), nanos 20 / 92 / 181 / 268 / 286 at 10 / 12 / 14 / 16 / 18 min (was 400+), payback 113 / 82 / 53 / 52 / 167 s.
  - **New flag `eco_bp_payback`** (find_weakness, from [NCBP]: 3+ minutes from 8:00 with >= 10 block nanos paying back over 120 s or not at
    all): 34a median 183 s (13:00 43 nanos 459 s), 34b median 123 s (14:00 130 nanos 230 s).
- **t1g_35b (nano plan, offshoots off, a little more air): WON by commander kill at 16:42** (slot 1).  Income 13:00 1,022 vs CORE_T1G 535,
  16:00 2,051 vs 582.  cons_idle and eco_bp_payback NOT flagged; nanos_idle only 3 minutes (worst 7:00, 9 of 25).  nc_bp_overbuilt at 8-9 min
  only (the planned pre-T2 BP: 9-10 nanos + 5-6 air cons, 2.6-3.0k).  build_mistakes 69 of 1,270 (44 nanos): from 11:00 at x 10.5-11.5k,
  behind the spawn = the nano-column block -- single-builder sessions (TEAM_BUILD covers only the spine's distributed ones), NC_HELP_* helpers
  need free cons (air cons capped), T2 jobs have no helpers (NC_HELP_RETRO 0); fusions 94-146 s.  Next look: block nano rows helped / built
  next to standing nanos.
- **t1g_35a: WON on phi** (slot 0) -> pair 35 2-0 (valid record 33a W, 34a W, 34b L, 35b W, 35a W).  Eco ahead to 16:00 (1,979 vs 1,892),
  behind at 18:00 (2,721 vs 3,089); 155k banked at 20:00, no T2 ground lab (the late float again); lab_underused 5 T2 air labs at 0.06 at
  20:00; build_mistakes 130 of 1,805 (76 nanos, 43 energy -- block fusions up to 155 s).
- **t1g_36a: WON by commander kill at 13:58** (slot 0; income 13:00 1,127 vs 450).  3 valid wins in a row (35b, 35a, 36a) ->
  **frozen as `bots/fmp/frozen/NEEDS_1215B`** (the new mirror baseline; eco_sim check: no errors, 568 m/s at 9:45 as the live bot).
  36b (slot 1) still running; mirrors vs NEEDS_1215B next.
- **t1g_36b: WON** (unit_count_fallback, way ahead: 16:00 2,272 vs 947) -> 4 valid wins in a row.  Loop stopped (user).

### Pass 10 (2026-12-15 evening): the defence in the first 8 minutes (user's review of t1g_35b, our bot team 1)
- **What the logs show (35b):**
  - The shadows SAW the raid groups leave: 5:06 one Incisor at (4704, 5958), 5:18 a group of 2 (value 271) at (4725, 6035) 3550 from our eco
    -- but on the enemy half and > SIDE_R 3000 from an area, so not a threat; they became #5 only at 5:50 ("far -> cut").  The shadows lost
    them ("lost its group: follows its heading", "in range of an enemy: steps out") and died.
  - Raid 1 (north-west, 3 -> 7 Incisors, value 844): #3 at 5:40, #4 UNCOVERED at 6:00 829 from the eco with 1 defender (136 of 1,013);
    defenders 271 / 679 / 1,219 at 6:05 / 6:10 / 6:15 -- it reached the eco at 6:10.  Nearly all the early eco loss (850 of 1,162 by 8:00) is
    6:00-6:30.
  - Defenders handed back while threats were uncovered: 6:02 / 6:12 / 6:25 / 6:30 (1 / 3 / 3 / 8 units) -- a threat whose track id changes
    (#3 -> #4, #5 -> #12: merged, or moved > TRACK_R) is "gone", its defenders go back to the army at once.
  - Raid 2 (#12, 2 -> 6 units at the eco at 6:20) UNCOVERED 271 / 326; raid 3 (#16, 6 units from the south-west at 6:40) covered.
  - The Brute: CORE_T1G's `t1g_fortify` stance (3:30) is 62% Brutes; ours: the needs doctrine's placeholder comp before the first Tick was
    every needs unit at share 1 ([STRAT] "stance needs: corgator 7%, corraid 7%, ...").
  - The intercept's chase point is the reachable point on the enemy's path + CHASE_PAST 120 along ITS heading, re-sent at most once a second
    and only if it moved > 80: a defender catching up keeps arriving near its own waypoint and slowing.
- **Changes (all opt-in, on in CORE_v5_NEEDS; real game not yet run):**
  - threats `OUTBOUND = { R = 6500, CLOSING = 30 }`: an armed enemy ground contact on the enemy half within R of what we defend, moving
    toward our base at >= 30 elmos/s, is a threat as soon as it is seen.
  - army `REASSIGN_R = 2500`: a defender of a threat that is gone joins the nearest live threat short of its need before being released.
  - army `CHASE_OVERSHOOT = 500`: a chasing defender's MOVE goes through the target point and 500 beyond, along its own line of travel.
  - needs `FIRST_RAIDER_ONLY`: the placeholder comp is the first mass level only ([STRAT] "stance needs: corgator 100%").
- **Not done yet (user's points):** shadows that follow a group out instead of dying (scout_net SHADOW keeps distance / re-acquires);
  combining fragments (several single sightings heading our way within a minute = one predicted raid of their summed value); raids
  launched before the eco's threats are covered (click_army should not take units while area_defence has an UNCOVERED threat).
- **Follow-up (user: "make sure the threat is delt with first"; shadows; raids while the eco is uncovered):**
  - army `LINGER_S = 15`: a defender whose threat is gone and that no short threat takes over (REASSIGN_R) stays where it is 15 s before it
    goes back (a group that only slipped out of sight shows up again).
  - shadow_net `PARALLEL` (SHADOW = { PARALLEL = true }): the shadow rides beside the group (R out on its own side of the heading) and is
    always given a point FWD_LEAD (320) ahead along the heading -- no stopping to match speed; ahead of its spot it bends outward (OUT_BEND
    260); in danger it takes the escape direction (away, away +-50 degrees, straight out to its side) needing the least turn from where it
    faces that still opens the distance; no orbit in this mode.
  - `HOLD_COVER = "near"` (unit_runtime holdHome): no raid launch / no batch leaves while a threat within area_defence `HOLD_NEAR_R` (2500)
    of the eco is not covered by units that EXIST (published as mb.cover.uncoveredNear; production not counted, far OUTBOUND threats do not
    hold).  eco_sim: loads, 0 errors.  Not yet in a real game.
- **Revised (user: "Don't have a 15 second wait just add some basic memory ... clear threats when the units have been killed"; "far groups ...
  make units to match them, but the are not threats"; "Only hold on raids when there are unmatched threats on our side"; shadows "do need to
  match pace"):**
  - LINGER_S removed from the bot.  threats `MEMORY` (+ `MEMORY_MAX_S` 300 safety): an armed ground unit of a threat is remembered at its last
    spot past TTL / CONTACT_TTL until seen killed (unit_runtime UnitDestroyed -> AD.OnEnemyDestroyed -> TH.Forget) or its spot is in our
    sight with nothing there (self-d out of vision is cleared that way); a cleared threat's defenders go back at once (REASSIGN_R first).
  - `OUTBOUND` contacts are now INCOMING only (TH.Incoming), not threats; area_defence publishes incomingV / homeV (free pool + defenders) /
    incomingShort (incoming x COVER_MULT > homeV); signal `def_incoming_short`; needs_share any-edge -> new node `prepare` (share 0.8)
    while it holds, back to start / main after 15 s matched.
  - raid hold `HOLD_COVER = "near"`: every threat (all on our side now) not covered by EXISTING units (HOLD_NEAR_R nil = no distance limit).
  - shadows PARALLEL pace match: aim where the spot will be FWD_S (1.5 s, the group's speed) on; ahead -> drift out to the spot's side.
  - eco_sim 10 min: 0 errors.  Real pair t1g_37a / 37b started.
- **t1g_37a / 37b (memory, incoming -> prepare, near hold, parallel shadows): both WON by commander kill** (14:17 / 14:43).  prepare fired
  4:36 / 4:41; raid holds 3 / 4.  Eco lost by 8:00 607 / 1,287: 37b's was one 5-Incisor group (#9) down the north flank, first seen at 6:05
  1143 from the eco (no scout there) -- "covered" from 6:20 but met at the eco; 37a at 7:00 three raids at once, one with 0 defenders (pool
  empty).  Shadows still lost 7 by 7:00, 10-12 by 8:00 (lost ones ran down the last heading; break-offs often 99-118 degree turns).
- **Round 11 (user: "Get rid of the bot lab and 2 nanos"; intercept "still too short ... constantly stoping" at ~7:59; idle line nanos "about 4k
  metal in bp doing almost nothing"; LLTs back with "basic time to kill"; + the suggested 1-3):**
  - `CON_LAB2 = false`.
  - army `GATHER_MAX_S = 5` (37b 7:50-7:55: 2,036 on a 12-unit threat stuck in "gather" -- far newly borrowed units kept the spread > GATHER_R
    and the gather point moved every tick); `CHASE_OVERSHOOT` 500 -> 800.
  - `LINE_LABS = {}` (line_transition/line_labs.lua): 6+ line nanos idle 20 s+ -> a vehicle lab on the lane-1 3x2 slot block the most of them
    reach (nanos reclaim the mexes / winds there, the nearest line con builds it, handed to the spine), up to 3.  eco_sim s1: labs at 10:17 /
    10:51 / 12:16.
  - `LINE_LLT = { FIRST_ANY = false, TTK = { DWELL_S 20, VALUE_MULT 1, CLOSE_R 600, CLOSING 20 } }` (line_guard TTKWorth): an LLT only for a
    threat coming at the lane, still there after the LLT's build time (lane cons' BP), whose kills over the shooting time (LLT dps / Incisor hp
    per metal) are worth its cost; [LG] "LLT worth it" rows.
  - area_defence `REBALANCE`: an uncovered threat takes the nearest borrowed units of threats that keep their need without them.
  - shadow_net: `LOST_PRED_S 6` / `LOST_R_MULT 1.5` (a lost shadow's spot predicted at most 6 s on, 1.5x the standoff); `POSTS = { N 3, FRAC
    0.42, SPREAD 0.3 }` (free scouts hold north / centre / south approach posts, first choice to shadow a group near them, back off toward home).
  - eco_sim 4 seeds 10 / 12 / 14 / 16 / 20 min: 447 / 772 / 1,476 / 2,474 / 4,125 (without LINE_LABS 466 / 832 / 1,560 / 2,870 / 4,213 -- the
    line labs' metal goes to army; with CON_LAB2 the earlier 591 / 942 / 1,730 / 3,174 / 4,477).  Real pair t1g_38a / 38b started.
- **User: con lab later + measure it; "make sure the bot has the capability of hitting the human base line with a ~30 [s] lag"; travel time.**
  - Travel, close spawns (3058,6431 / 9230,5857: 6,200 elmos straight, +15% for a path): Blitz 61-71 s, Incisor 73-84, Grunt 77-88, Pawn
    71-82, Brute 86-99, Rascal 41-47, Rover 37-42, Lasher 119-137, Thud 138-158, Pounder 155-178 (a forward spine lab starts nearer).
  - `CON_LAB2 = { AFTER = 26 }` (back, later): eco_sim stands 6:25 (s1); [LN] "con lab con" rows: 6-8 cons a game, walk saved 27-59 s IN ALL
    (some walk further) -- its value is the 2nd con queue, not the walk: 10:00 566 vs 447 without.
  - army spend vs the human baseline (army_baseline.py; knowledge/baselines/army_spend_slimegirl_2026-11-21.json), cumulative with the bot 30 s
    late: 6:00 0.25, 8:00 0.65, 10:00 0.91, 12:00 1.00, 14:00 0.88.  Root cause 5-8 min: the only army lab 5:05-6:00 is the line's vehicle lab
    and it built 6 "scout-first" + ~14 "scout" Rascals 5:14-6:46 (scout_net wanted 16; shadows / posts took scouts from its supply).
  - unit_runtime `SCOUT_CAP = { BASE = 6, PER_INCOME = 100 }` (on): army m/s 10 / 12 / 14 / 16 min 146 / 191 / 172 / 430 -> 179 / 305 / 261 /
    607 (baseline 137 / 198 / 267 / 506); 6 / 8 min still 5 / 45 (40 / 94).
  - Tried, not kept: VP_NANO_ASSIST (+ PRIO 2.2): no change at 4-8 min; VP_DONE_FRAME 4:15 -> 3:45: 8:00 income 296 -> 198, army no better.
  - The 5-8 min gap is lab time: the first army lab stands ~5:05, the spine's 6:00-6:45 (the human: 21.5 m/s in minute 5).
- **Pair t1g_38a / 38b (round 11, before SCOUT_CAP and CON_LAB2 AFTER 26):** 38b (slot 1) WON by commander kill 17:01 (13:00 894 vs 634);
  38a (slot 0) LOST on phi -- behind on eco from 10:00 (13:00 610 vs 865, 16:00 1,247 vs 1,992; the con lab was off and the line labs spend
  eco metal on army).  Early defence much better: eco lost to raids by 9:00 241 / 281 (37a / 37b: 607 / 1,287).
- **Army capacity vs the human baseline (user: "Do we have enough nanos and labs to spend at human base line?"):** real games' tracker
  fac_bp_useful 6 / 8 / 10 / 12 / 16 min ~2.0-2.7k / 5.6-5.9k / 8.0-9.3k / 10.8-11.1k / 17-20k vs the BP the human's army rate needs (Incisor
  19.2 BP per m/s: 1.1k / 2.0k / 2.75k / 4.8k / 10.2k) -- 2-3x in total, but before ~6:00 it sits at the starter bot lab (line cons, the line
  nanos) and the air lab; the only army lab is the line's vehicle plant (150 BP, <= ~8 m/s), the spine's first labs 6:00-6:45, the spine
  "SHORT of nanos (16 of 31)" at 8:00; metal is not the limit (needs budget 57 m/s at 5:00, army spend 5-6).
  - lab_rules `SCOUTS_FIRST_ONCE` (+ SCOUTS_FIRST 6 -> 3): the head-of-queue scouts once in all (they came back at 7:00 in a spine lab).
    (Its first try added a `local` to lab_rules' main chunk -- over Lua's 200-local limit, the lab controller did not load: army 0.  A SQUAD
    field now.  Watch for this in lab_rules / macro_runtime.)
  - air_lift `EARLY_MAX = 2, EARLY_UNTIL = 10:00` (6 lift transports at 7:00, mostly idle).
  - macro `DEMAND_GRUNTS = { UNTIL = 8:00, MAX = 16 }`: while area_defence is short (incoming x 1.2 over the army at home + uncovered threats
    near the eco) the starter lab keeps ceil(short / Grunt cost) Grunts on order ahead of its cons -- the BP already standing there.
  - eco_sim (no enemy -> DEMAND_GRUNTS idle) 4 seeds: 296 / 491 / 830 / 1,506 / 2,650 / 4,078 at 8-20 min; army m/s 6 / 43 / 152 / 233 / 246 /
    604 at 6-16 (baseline 40 / 94 / 137 / 198 / 267 / 506).
- **Pair t1g_39a / 39b (SCOUT_CAP, CON_LAB2 26):** 39b (slot 1) WON by commander kill 17:35 (13:00 901 vs 357; eco lost by 9:00: 7);
  39a (slot 0) LOST on phi -- eco even (18:00 2,748 vs 2,761), 866 eco lost at 8:30.  Slot 0 lost on phi in 38a and 39a.
- One game at a time from here (user).
- **Walk time (user: con-lab walk "27 seconds ... is important ... is there a way the same thing can be done cheeper"; OK'd 1 extend in place,
  2 nearest rows, 3 straight to the row):** line_crew now logs each con's first build on a lane and the time since it joined ("first build on
  lane N s after it joined"): eco_sim by 8:00 36 cons, 419-545 s walking in all (12-15 s each; the far fan rows 21-34 s); no lane is done
  before 8:00, so the move-on walks (900-1700 elmos, 16-30 s each) are after it.
  - `LANE_EXTEND = { COLS = 16 }` (line_crew LC.EXTEND / ExtendLane): a done lane grows a continuation past its far end (same corridor, rows,
    builders per lane; slots inside the nano-column strip are dead, LC.SLOT_FILTER) -- with LANE_MOVE_ON its con takes it: moves of 157-173
    elmos.  eco_sim 4 seeds 14 / 18 / 20 min 1,506 / 3,628 / 4,078 -> 1,584 / 3,785 / 4,437 (18 extensions in s1).
  - 2 (nearest rows) is what NearestFreeLane does already for new cons; 3 not done (no measured gap).
- **t1g_40a (slot 0; DEMAND_GRUNTS, SCOUTS_FIRST_ONCE, lift cap; before LANE_EXTEND): WON by commander kill 14:37.**  10:00 444 vs 374, 13:00
  987 vs 467.  Eco lost 417 at 8:00 (+175 / +50 after).  DEMAND_GRUNTS fired once: 6:11 short 407 (an uncovered threat near the eco) -> 10
  Grunts ahead in the starter lab.
- **t1g_40b (slot 1, everything + LANE_EXTEND): WON on phi_wallclock (19:10).**  13:00 903 vs 790, 16:00 1,819 vs 1,350; eco lost to raids by
  9:00: 83.  DEMAND_GRUNTS from incoming at 4:31 / 4:48 / 5:06 (4 + 1 + 6 Grunts); 12 lane extensions.  LLTs: 39 queued, all from 14:21 -- 2-3
  lanes each built one for the same threat.  Fix: TTK also caps LLTs per threat (over every lane) at ceil(value / what one LLT kills).
  Record since round 11: 38a L, 38b W, 39a L, 39b W, 40a W, 40b W.
- **t1g_41a (slot 0, + LLT per-threat cap): WON on phi.**  Ahead from 6:00 (18:00 2,371 vs 1,535); eco lost by 9:30 ~350.  LLTs: 1 before 8:00
  (6:10), 34 from 8:00 (big threats get up to ceil(value / kills) each) -- ~85 metal apiece, a second or two of late income.  13 lane
  extensions, DEMAND_GRUNTS twice.  Record: 39b, 40a, 40b, 41a W (4 in a row).  Mirror vs frozen NEEDS_1215B (before this evening's
  changes) next.
- **mir_6 (current in slot 0 vs frozen NEEDS_1215B): current WON on phi_wallclock (19:47).**  Income current / frozen 6 / 10 / 13 / 18 min:
  120 / 448 / 863 / 2,239 vs 145 / 437 / 1,003 / 2,364 (the frozen one a little ahead from 13:00); eco lost to raids by 10:00 562 vs 2,026 (the
  frozen one 1,116 at 6:00-6:30).  The evening's defence keeps the eco; a little income given up early (army / DEMAND_GRUNTS / con lab later).
- **mir_7 (current in slot 1): frozen NEEDS_1215B WON on phi_wallclock** -> mirrors 1-1 (each won by slot 0).  The current bot's eco stalled
  13-16 min (825 -> 952; frozen 1,133 -> 2,283): the block's T2 came ~12:00 with 12 nanos, metal banked 14k / 20k at 13 / 14 min, but the
  nano plan's float test (> max(1500, 20 s of income) ~ 19k) did not fire and payback (43 s at 13:00) only applies per front once a retro block
  is short -- the block grew only from 14:00.  Eco lost to raids by 10:00 1,437 vs the frozen one's 878.  Fix: NC_T2_ONLY FLOAT_S 20 -> 8.
- **mir_8 (current in slot 1, FLOAT_S 8): frozen WON on phi_wallclock** -> mirrors 1-2, every one won by slot 0; phi at 10:00 within 4-12% each
  time (mir_6 37.1k vs 35.6k, mir_7 38.2k vs 34.0k, mir_8 52.0k vs 46.7k; ours ahead at 6:00 in mir_7 / 8).  The block fix worked (nanos 32 ->
  86 at 12-15 min, payback 42-63 s; 18:00 3,152 vs 3,038).  Our eco loss 9:00-10:00 (133 / 440 / 629) came with every threat "covered"
  (margin 1.5-2.1) while the main army lost its fight (BLOB 26.5k lost / 17.8k killed by 10:00): the frozen copy's army won a battle, not a
  raid slipping through.  Against CORE_T1G: 4 wins in a row (39b, 40a, 40b, 41a).
- **t1g_41b (slot 1, FLOAT_S 8): LOST on phi_wallclock** although ahead at 10:00 (phi 35.2k vs 27.9k, army 19.4k vs 10.8k) and on eco all game
  (16:00 1,695 vs 875; 19:50 2,732 vs 2,256); eco lost to raids by 10:00 ~200.  End: army 26.6k (182 units) vs CORE_T1G 72.6k (487).
  Root cause, the LATE float: bank 12k / 53k / 113k at 15 / 17 / 19 min; the needs budget 1-2.2k m/s but mass fell 276 -> 115 in a lost
  battle at ~15:00 and rebuilt only ~36 Brutes a minute (~140 m/s); 150 of 270 nanos idle at 19:00; the spine's block jobs had 0-1 builders
  ("b0 0/4") while 12-18 spine-pool cons stood idle (15:30-17:30), and from 16:50 "OpenBlock found no cell" -- the lattice is full (the
  offshoots, off since this afternoon, were its extra room).  Open: late-game spine room (offshoots from mid-game, or a sink), idle pool cons
  not given to block jobs.

### Pass 12 (2026-12-15 night): the plan for the next part of the early game (user)
- "The bot creates what should be an unthrowable lead early but the raid logic and army share inefficiencies bring the game to parity.  The
  first part of the early game is close enough to perfect for right now."  Note for later: **the early Grunts could get more damage done
  with better control.**
- The bot spends more on army earlier than the enemy and loses its eco lead; it plays like Armada (out-speed, attack everywhere), which does
  not suit Cortex (slower units; in a mirror you never fully run by).
- **Plan:** make enough units to defend everything well, as much eco as possible, air superiority.  ONE raid out as a test; otherwise no
  stream of small (~4-unit) raids that attrite.  As few units as possible until ~1-1.5k m/s, then the big attack: raiding with good air
  cover and Shurikens in the fights.  "Swap from constant raids to eco and air until big attack."
- **Implemented (opt-in, on in CORE_v5_NEEDS):** unit_runtime `RAID_PHASE = { INCOME = 1200, TESTS = 1 }` (holdHome: below 1200 m/s, once one
  raid group has been formed, new units stay home -- no launch, no reinforcement batch; at 1200 it opens for good, [RAIDPHASE] row);
  needs_share v2: start / spam / main 0.6 / 0.75 / 0.7 -> 0.35 / 0.4 / 0.4 (attack / prepare stay 0.8), any-edge -> `assault` 0.75 at 1200 m/s;
  lab_rules AA_VALUE_RATIO 1.25 -> 1.5 (air superiority).  eco_sim 4 seeds: 8 / 10 / 14 / 20 min 266 / 489 / 1,416 / 4,303 (army spend about
  the same -- with no fights it is capped by the labs, not the share); assault at 13:34 (1,218 m/s).  Real game t1g_42a started.
- **t1g_42a (our bot slot 0 vs CORE_T1G): lost on phi 115k vs 170k, cut by the wall clock at 17:42.** phi 8:00 24.6k vs 13.4k, 10:00 47.2k vs
  26.7k (1.8x), 12:00 72.5k vs 45.0k, level at 14:00 (74.1k vs 74.3k), then behind.  The low share hardly ran: the share machine sat in
  `attack` (0.8) 7:06-9:34 and 11:09-end (the exit wants enemy_near_base < 300 for 20 s; several small covered threats kept it in).  No raid
  groups at all after the test: 0.9k of their eco killed all game (41b: 5.3k by 10:00), their income passed ours at 10:00.  12:00-15:00 at
  home we lost ~64k of army for their ~38k (67 Shurikens + Brutes in their attack; our army Incisors + 8 Shurikens, no Brutes).

### Pass 13 (2026-12-15 night): the 7:30 window, longer T1, better raids (user's review of t1g_42a)
User: "Make sure line cons have two things queued ... so there is no pause waiting for the next order.  Look at 7:30 and what the bot sees.
That is the perfect time to sneak out some eco.  We have one raid going, everything has been defended and we have good information that there
is not any enemy coming very soon.  The bot is also ahead in eco.  It should build more bot cons in this spot.  It is building the second bot
lab but that lab is starved ... put the labs and nanos that assist them on high prio if the army does not need it.  I think the t2 lab also
comes a little bit too early ... only want to start t2 when you can't spend on t1 ... extend the t1 eco phase as long as possible.  At 7:30
there is like a 73% phi lead.  At 7:50 we see a ton of shuriken.  There are no figs on the map.  I think the second spine lab should always be
an air lab ... If we see air and we don't have aa I would say just try and survive.  The raid does not kill much ... only go in with 2x local
advantage while considering that the enemy reinforces and having figs ready if we have seen enemy air ... stay on the enemy side but only go
in with 2x local and fig cover if we have seen enemy air to ground units.  Better raids and longer t1 eco."
- **What the bot saw at 7:30 (42a log):** 4 small threats near the base, all covered (margin 1.45-6.4); income 215; share 0.8 (attack);
  labs corlab (starter, makes the cons) busy 22%, the 3 spine corvp 41-52%, corap 5%; 32 cons (line 18, spine 10 with 5 idle); a con every
  ~12 s; the con lab only went up at 8:11 and made one con a minute (8:39, 9:39, 10:32, 11:33).
- **Implemented (all opt-in, on in CORE_v5_NEEDS):**
  1. macro_runtime `LINE_QUEUE2` (line_crew `LC.QUEUE2`): once a line con's frame is up, the nearest free slot in its reach is shift-queued
     behind it (mex / wind by WantWind); when the frame ends the queued item is the target at once.  eco_sim 4 seeds (14 min, medians,
     base = CORE_v5_NEEDS before): income 6:00 109 -> 123, 8:00 241 -> 277, 10:00 461 -> 528, 12:00 782 -> 831, 14:00 1306 -> 1511;
     mexes at 8:00 134 -> 158.  (A first version called DropNext before it was defined: the commander's line release threw at ~8:00.)
  2. macro_runtime `ECO_WINDOW = { FROM = 5:00, HOLD_S = 10, UNTIL_INCOME = 1200 }`: while every threat is covered by built units for 10 s
     (area_defence def.covered / coverS), nothing is heading our way past the home army (def.incomingShort) and no air raid (mb.airRaid), the
     starter bot lab, the CON_LAB2 lab and every nano in reach of them are HIGH builder priority (build_priority.lua); low again when it shuts.
     mb.ecoWindow -> signal `eco_window`.  needs_share v3: node `eco` (0.25) by an any-edge (prio 40, from 5:00 under 1200 m/s); back to
     start / main when it shuts.  The attack node no longer waits for an empty base.  [EW] rows.
  3. nano_cols fronts `NC_T2_ONLY.LAB_FLOAT = { BANK = 2000, S = 15, HOLD_S = 20 }`: the first T2 lab once the bank has stayed over
     max(2000, 15 s of income) for 20 s (T1 cannot spend it); LAB_INCOME 300 -> 900 as the backstop.  [NC] "first T2 lab wanted" row.
  4. spine GRID `FIRST_LABS = { "corvp", "corap" }` (was two vehicle labs): the second spine lab is an air lab.
  5. click_army TIME_DEF: `RATIO` 1.3 -> 2.0 (targets, rechecks on the way in, the hold all use the defence that can get there in time),
     `HOLD_LOW` on (mass at a safe point on the way in until 2x), new `AIR_GATE = { MIN = 300, MEMORY_S = 180, RATIO = 1.0 }` (once enemy
     air-to-ground worth 300 was seen in the last 3 min, a group keeps massing until our fighters are worth 1x it), `FIGHTER_ESCORT =
     "air_seen"` (fighters FIGHT over the deepest group once enemy air-to-ground was seen).
- **eco_sim, all of Pass 13 (4 seeds, 14 min, medians; base = before Pass 13):** income 6:00 109 -> 118, 8:00 241 -> 295, 10:00 461 -> 562,
  12:00 782 -> 878, 14:00 1306 -> 1644; mexes at 8:00 134 -> 194; first T2 lab wanted 8:23-8:33 ("T1 cannot spend the bank"; base 8:00 on
  income 300); the spine's air lab stands 7:30; share `eco` 5:03 -> `assault` 13:21 (no enemy in eco_sim: the window never shuts).  With
  LAB_FLOAT S = 15 first, the float rule never fired (15 s of income = 8.7k at 10:00): T2 only at ~11:05 on the unit budget, the bank
  floated 2-17k and income at 14:00 fell to 1145 -- S = 5, BANK = 1500 it is.  No Lua errors.
- **t1g_43a (Pass 13, our bot slot 0 vs CORE_T1G, full 20 min): lost on phi at 20:00 (187.6k vs 223.9k) after leading all game.**
  phi 8:00 22.6k vs 12.6k, 10:00 47.9k vs 28.1k, 12:00 99.5k vs 43.2k (2.3x), 14:00 143.8k vs 73.5k, 18:00 203.2k vs 128.3k, then their
  income ran away: ours 886 / 1540 / 2202 at 14 / 16 / 20 min, theirs 1010 / 1481 / 3082 (their cons 143 -> 186).  Our eco lost: 8k all game;
  their eco killed: 11.5k.  The eco window was open only 196 s (shut 3 times by "air raid" with the defence covered); first T2 lab wanted
  10:16 (float); the spine air lab stood 7:54.
  - **Bug (mine): AIR_GATE counted 0 fighters all game** (only click_army's own free air; the 7-51 Avengers belong to the air defence /
    fighter screen) -> from 8:45 (Shurikens seen) every raid group "massed" at our base: ~700 Incisors (army 88k vs their 38k at 14:00) idle
    at home 12:00-16:00, then 16:00-17:25 groups of 67-117 went and lost ~37k.  Fixed: the fighter value is every dedicated-AA aircraft we
    own (UQ.snapshot).
  - **The share sat in `attack` (0.8) 9:21-20:00** with the defence covered at margins 1.4-14 most of it (the covered streak kept resetting):
    needs_share now also leaves attack after 8 s of def_covered (-> start / main); the assault any-edge no longer fires during an uncovered
    attack (it flipped assault <-> attack every second 15:48-17:00).  ECO_WINDOW no longer shuts on any bomber in our half (`AIR` option,
    off): area_defence's covered already counts bombers the AA cannot answer.
- **t1g_43b (the fixes above; our bot slot 0 vs CORE_T1G): lost on phi at 20:00 (176k vs 359k) after leading to 16:00.**
  - phi 8:00 24.0k vs 12.5k, 10:00 48.4k vs 20.9k (2.3x), 12:00 78.8k vs 42.6k, 14:00 129.6k vs 53.9k, 16:00 197.5k vs 109.4k, 18:00
    198.5k vs 215.3k, 20:00 176k vs 359k.
  - **Eco: the best yet.** Income ours / theirs: 10:00 395 / 344, 14:00 1427 / 1023, 16:00 2474 / 1750, 18:00 4140 / 2680,
    20:00 5010 / 4449.  Eco lost 18k all game.  The share machine left attack once covered (7:49, 9:26); eco node 5:19-7:14,
    8:04-9:15, 9:31-13:18; first T2 lab wanted 7:31 (float); assault from 13:18 (it no longer flips).
  - **The spend fell apart from 16:00:** the bank went 9k -> 65k -> 193k -> 244k (16 / 17 / 18 / 20 min) with pull ~1.4-2.2k against
    income 2.5-5k.  25 labs, ONE T2 (factory_t2 1); the T1 labs were 25-40% busy; idle nanos 57 -> 197.  The army was Incisors (534 of
    ~570 at 16:00; no Brutes all game; needs mass reads 500 raiders COUNT first), and we lost the army race 17:00-20:00 (61k vs 122k:
    224 Brutes, 173 Avengers, 112 Levelers).
  - **The big attack died for nothing:** from 13:18, 13 groups (peaks 24-117 units, cores 4-7.5k "vs 3.9-6.7k needed" = 2x a defence in
    time of ~2-3k) went in and lost 404 units / 54k by 17:04 for ~1.4k killed; their eco lost to us all game: 2.0k.  The defence in time
    misses the enemy army sitting at home (seen > 90 s ago, or not within REACT_DIST): it reinforces from beyond the 2000 run-in, and
    inside COMMIT_R the groups never escape (ESCAPE_RATIO 99).  AIR_GATE now counts the fighters (16:45: 2.5k vs 2.6k air-to-ground).

## Pass 14 (2026-12-16): the army holds forward, Thugs instead of Grunts, the line labs on the outer side

User (after 43b): "It makes units but does nothing with them just afks them in base.  You want to keep them on the enemy side while keeping
them alive, just don't dive and kite away ... Just have them move as 1 big group or something on the enemy side ... I don't think you make
grunts you would just pause con production and make army units ... We have 144% av lead at 9:40 with a eco lead but do nothing with the
army.  You can never do nothing with army it at the very least needs to be testing/threating the enemy ... The idea is just better dive logic
not to never do it."  Later, with a screenshot of the three line labs next to the line's nano row: "The labs in the line are good they are just
on the wrong side."

- **Why it sat at home:** unit_runtime `RAID_PHASE = { INCOME = 1200, TESTS = 1 }` (pass 12): after one test raid every new unit stayed home
  (holdHome) until 1200 m/s -- 13:18 in 43b, and then 13 groups went in at once.  Off in CORE_v5_NEEDS.
- **click_army TIME_DEF `HOLD_FWD`** (new, opt-in): a HOLD_LOW group masses at the most FORWARD safe point on the line target -> our home
  (from START 900 out of the target, STEP 300 toward home, the first point with enemy armed ground value within R 1500 <= SAFE 0.5 x the core:
  2x locally), not at a point stepped back from where the group stands (home, for a group formed there).  The point is measured again every
  RECHECK 60 frames while it holds: it KITES BACK as an army comes on and steps up when it goes (`hold KITES BACK` / `steps up` rows; `MASSES
  FORWARD` when it starts).  Nowhere safe: toward home.
- **`COMMIT_BAIL`** (new, 1.0): a committed group whose core falls under 1.0x the defence on it now drops the commit, avoids the spot and goes
  back to a forward hold point (`BAILS` rows) -- no escape home (ESCAPE_RATIO stays 99).
- **Reinforcements in the dive check:** REACT_DIST 2000 -> 3500, mobile memory (TIME_DEF MEMORY) 90 -> 120 s.  The dive itself is unchanged:
  RATIO 2.0 x the defence that can get there in time.
- **One big group:** JOIN_SAFE MIN_GROUPS 2 -> 1, no MAX_GROUP_AV (was 1500): new units join the group on a safe way.
- **macro DEMAND_GRUNTS `UNIT` / `PAUSE_CONS`** (new): the scouted shortfall is answered with Thugs (`corthud`, 140 m / 1150 e; a Grunt is
  43 / 820 -- 19 e per metal) from the starter lab, at most 6, and no new con is queued (either con lab) while the shortfall stands.  The two
  reactive Grunts (EARLY_GRUNTS) and the scouting pair (EARLY_SCOUTS) are unchanged.
- **line_labs `OUTSIDE`** (new, 256): the line lab goes past lane 3's rows (line-local z 80 + 256), facing out to open ground, in the
  columns the most idle line nanos reach (build distance + 30 of its centre) with a legal spot; no slot is reclaimed.  eco_sim (4 seeds, 14
  min) inside -> outside: income 12:00 886 -> 902, 14:00 1727 -> 1726; mexes standing 349 -> 362 / 355 -> 378; labs at x 3168 (was 2912).

**Game 44a** (`game_results/20261216_002538_CORE_v5_NEEDS_vs_CORE_T1G`): lost on phi, 272k vs 484k at 20:00.  phi was even to 10:00
(9.6k vs 8.5k at 6:00, 41.4k vs 41.5k at 10:00).
- **The army now goes out and trades:** one group from 4:57, kills 145 / 22k value logged by click_army; their eco lost 4.3k by 13:00
  (43b: 2.0k all game), ours 0.4k; army lost about even all game (389k vs 398k).
- **But the hold point jumped across the map:** "steps up 5700m" to 900 from the target when their army was away, "KITES BACK 5700m"
  when it came back; the group walked the map back and forth (fwd_contact 0.0-0.5) and dove only 3 times (GOES 9:51, 12:02, 18:37).
  The dive check (2x the defence in time, reinforcements from 3500) read 10-37k against cores of 1-20k -- their whole army.
- **The eco fell behind from 9:00** (403 vs 476; 13:00 843 vs 1582; 20:00 3.6k vs 6.4k): with the army forward every raid on our base was
  uncovered (area_defence borrows raid-group units only within 1500 of the eco), so the share sat in attack (0.8) for long stretches 10:36-
  13:09 and from 14:01, and we overbuilt army (14:00: 58k vs 31k).
- Fixes: HOLD_FWD `UP_MAX` 200 (the point steps up at most 200 per 2 s, kites back only to the first safe point behind it; the first point
  starts from the group's own distance to the target), `MOVE_MIN` 150; area_defence ARMY `GROUP_HOLD_R` 5000 (new: units of a HOLDING group
  -- click_army `InHoldingGroup`, a hold and no commit -- within 5000 of the eco may be borrowed).

**Game 44b** (`game_results/20261216_003516_CORE_v5_NEEDS_vs_CORE_T1G`, with UP_MAX + GROUP_HOLD_R): **won, their commander killed by an
Incisor at 15:14.**  phi 6:00 7.5k vs 11.0k (behind), 8:00 25.8k vs 12.8k, 10:00 48.7k vs 10.3k.
- Army ours / theirs: 7:00 6.4k / 3.8k, 9:00 14.4k / 4.1k, 12:00 41k / 4.2k.  Their eco lost: 4.3k by 9:00, 19.5k by 12:00, 54.9k by
  15:00 (ours 2.7k).  Income about even to 15:00 (14:00 1189 vs 1015).
- click_army: 21 forward holds, 23 step-ups, 9 kite-backs (no more map-wide jumps), 16 GOES (from 7:21, every 20-50 s at the
  enemy labs), 23 commits, 16 "does NOT commit", 7 bails.
- One game only, and T1G's army stayed small here (4-5k all game), so the swing from 44a is partly the opponent.

## Pass 15 (2026-12-16): split squads, labs worth less, fighters for air-to-ground, front resurrect, a fire-duty measure

User (after 44b): "The bot made thugs for some reason that is not correct ... The attack at 7:30 is a little bit too much.  It should just group
up and split of 2 to each side ... keep army value alive just attack around instead of running right into the army labs of the enemy.  Part of
the issues is just not enough figs.  Make less air scouts and use that time to make figs.  How you use figs is you only send them in to kill air
to ground units ... it needs to always split off at least 4 units to either side after the main attack is 16 units.  Also need rez bots to rez
units on the enemy side or reclaim only if eco can spend extra m ... check how often units are firing at max speed when in a fight ... lower the
value of enemy labs we got a good death ball but kept running it into labs instead of trimming expansion.  The local advantage needs to consider
how fast enemy reinforcements will arrive."

- **Thugs out** (they were pass 14's DEMAND_GRUNTS UNIT, not old code): `UNIT = false` = the shortfall only pauses the cons; the army labs answer.
- **click_army `SPLIT`** (new) `{ MAIN = 16, N = 4, EVERY = 300 }`: a fast attack group with >= 16 + 4 per missing side sends its 4 fastest
  units off as a squad on each flank (FLANK_DIVE side -1 / +1); a squad that ends is replaced (at most every 10 s).  `SPLITS` rows.
- **FLANK_DIVE `LAB_NEAR`** (new) `{ R = 1000, W = 0.3 }`: anything within 1000 of an enemy lab (the lab, its nanos / cons) scores x0.3.
- **HOLD_FWD `ARRIVE_S`** (new, 15): the hold point's safety counts an enemy mobile unit when it can be in range of the point within 15 s at its
  own speed (was: within R 1500 + its range).
- **Fighters:** needs `FIGS` (new) `{ RATIO = 1.5, MIN = 300, MAX = 40, PICK = "corveng" }`: fighters worth 1.5x the enemy air-to-ground
  value seen (goal_system now publishes `enemyAirGround`) are a prio-3 need (lab orders, army budget).  fighter_screen `AG_HUNT` (new): enemy
  air-to-ground units seen in the last 5 s within 2500 of our eco or 2000 of an attack group are hunted (each cluster gets fighters worth 1.5x
  it, best first, at most 3; skipped where enemy AA > 0.5x the fighters sent); the rest stay on the posts.  `FIGHTER_ESCORT` false (no
  fighters over the deep group).  Air scouts: SCOUT_WING AIR_BASE 3, AIR_PER_INC 600, AIR_MAX 5, rings 2 + 1 (was 6 + 1 per 100 m/s, <= 16).
- **rez_broker `RESURRECT_FRONT`** (new, 0.5) with RESURRECT on: a resurrectable wreck past half way to the enemy is resurrected whatever the
  bank; on our half the old rule (resurrect while the bank is over 50%, else reclaim).
- **Tracker `fire_n` / `fire_duty`** (army row, new): every 15 frames up to 150 of our armed ground units are sampled; with an enemy within
  weapon range it is a sample, and "firing" if its first weapon is reloading.  fire_duty = firing / samples since the last row.
- eco_sim smoke (2 seeds, 14 min): 0 errors; SPLITS at 6:41 (4 + 4 off, 16 left).

**Game 45a** (`game_results/20261216_005035_CORE_v5_NEEDS_vs_CORE_T1G`): **won, their commander killed ~15:10** (group #4 found it open at
14:15, guard 1.7k vs 20.9k).  Eco lost ours / theirs: 2.5k / 83k by 15:00 (13.0k at 14:00).  Income even (15:00 1060 vs 1412).
- click_army: 16 forward holds, 30 kite-backs, 10 GOES, 4 SPLITS.  needs `figs` fired (7:20: 306 air-to-ground seen; fighters 1.1-3.5k from
  9:20); mass reached 500 at 13:31 and moved to Rascals (corraid).
- **Two bugs:** the tracker's units / army rows were gone (both teams: `fireN` was declared below snapshotUnits, so it was a nil global
  there -- moved up), so no fire_duty yet and no army value rows / phi; and fighter_screen `AG_HUNT` never sent a fighter (no hunt row) --
  a once-a-minute `[FS] AG_HUNT summary` row (fighters free / held by others, clusters in reach) is added to find why.

**Game 46a** (`game_results/20261216_020607_CORE_v5_NEEDS_vs_CORE_T1G`, pass 15 + commander / line radars / hold-engage / air-con cap):
lost on phi 262k vs 402k (10:00 45.1k vs 23.8k).  Our eco fell behind from 13:00 (836 vs 1158); army 2x theirs 9-16 min (44k vs 22k at
14:00) but traded even.  In-game fire duty ours 0.12-0.50 (9-16 min), theirs 0.17-0.68; split: no target 0.16-0.51, blocked <= 0.08, aiming
0.12-0.37 (the arena's aiming was ~0.12).  Hold-engage never fired, one line radar (the lane ends ~8:20), air cons 4 at 12:00.

### Arena fire tests (2026-12-16; combat_arena referee: control modes + fire duty with a no-target / blocked / aiming split)
- Every control mode (FIGHT, MOVE through, stop-and-shoot, kite, ring hold, set target far) fires ~0.62-0.70 in 12-33 unit fights.
- 100-unit blobs: 0.50-0.58 whatever the mode; the loss is "no target" (0.27-0.36), blocked only 0.02-0.05.  Focus fire that re-picks the
  weakest every 15 frames: 0.80 small, 0.56 big; random switching 0.52-0.62; sticky variants no better.
- **A line abreast, 1 deep, at 0.95 x range: 0.69** (vs 0.56 for the blob) and it beat an equal FIGHT + focus blob in all 18 mirror
  fights, keeping 29-52% of its value (the blob 0%).  Not yet in the bot.

## Pass 16 (2026-12-16): raids and reclaim contests as two needs

User: "There are two main problems: we are making the wrong type of unit for the game state and giving up reclaim ... For the needs we need to
differentiate between raids and reclaim contests ... gators should only really be used for raiding and defending ... a big group ... needs to be
made up of brutes ... You create a new need that starts when the window opens ... raiding share to ~20% of army spending ... The brutes mainly
want to create and fight over reclaim fields ... 2 needs in t1 raiding with gators like in the past just use the old logic before you changes ...
and a contest made up of brutes and rez bots the rez bots heal like heavy push did and resurrect if there are enough and the main contest group is
thining out.  Else you want to reclaim enough to keep the eco running at max speed and pay for tech."
- **needs `CONTEST`** (new) `{ UNIT = "corraid", RAID_FRAC = 0.2 }`: from the first eco window (5:00 in eco_sim) the raider shares are scaled to
  20% and the Brutes take the rest.  eco_sim seed 1: shares corgator 20% / corraid 80% at 10:00; no income change (14:00 2.2k, 2 seeds).
- **heavy_push on the Brutes** (CORE_v5_NEEDS `HEAVY_PUSH`): one group in an arc, rez bots (ESCORT_PER 3, JOB_MAX 5), Lashers 1 per 4,
  `TARGET = "contest"` (new): enemy army cells (x1.5), wreck fields >= 400 metal (x1.0), building clusters (x0.5), over 1 + d / 2500, only
  where the enemy ground threat <= the squad's value; else the nearest building cluster -- it never stands.
- **heavy_push REZ `RECLAIM`** (new): the squad's wrecks are reclaimed instead of raised unless the squad is thinning (value down 20% in 60 s),
  when there is a reason: no T2 lab yet from 8:00 and the bank under 3k (tech), 3k+ metal of wrecks behind it (pile), or the squad 1.5x the
  enemy threat at its centre (strong); a mode holds 15 s.  `[PUSH] ... rez bots RECLAIM / resurrect (why)` rows.
- **Raids back on the old logic** (pre-pass-14: JOIN_SAFE squads, no HOLD_FWD / COMMIT_BAIL / SPLIT / LAB_NEAR, REACT_DIST 2000);
  RAID_PHASE stays off, the fighter changes (FIGS, AG_HUNT, no escort) stay.

**Game 46b** (`game_results/20261216_121316_CORE_v5_NEEDS_vs_CORE_T1G`): won, their commander killed ~13:20 (phi 8:00 27.5k vs 11.2k).  But
**no Brutes were built** (614 Incisors at 13:00) although the needs showed "corgator 20%, corraid 80%" from 5:00.  Root cause (found with a
lab_rules pick log in eco_sim): needs `FIRST_RAIDER_ONLY` (2026-12-15) gave every unit but the Incisor a placeholder share of 0, and
stance_loader.Prepare DROPS a unit with share 0 -- the doctrine was the Incisor alone for the rest of the game, so no later needs share (the
mass ladder's Brutes, CONTEST, ...) could ever be built.  This is also why 43b had no Brutes all game.  Fix: the placeholder is 1e-6.
eco_sim seed 1 to 12:00 (order dump): Incisors 453 -> 91, Brutes 0 -> 182, rez bots 48, fighters 33; income 12:00 1208 -> 1175.
Also: 30 files edited by script this session had been written with CRLF over git's LF -- converted back (content unchanged).

**Game 46c** (`game_results/20261216_122940_CORE_v5_NEEDS_vs_CORE_T1G`, Brutes fixed): lost on phi 247k vs 469k (10:00 38.7k vs 16.7k).
- The contest group works: Brutes from 6:00 (342 at 20:00), one squad up to 207, health 88-99%, fighting armies / wreck fields 7:35-13:50.
  Army ours / theirs: 13:00 51k / 12k, 15:00 94k / 44k.
- **From 14:40 it stood still**: target "buildings (47851)" 6.4k away on the far side of their base, never repicked; health 100% and 0 wrecks
  to 20:00 -- a building group remembered through fog.  **104 rez bots** at 20:00 (MAX_FRAC 0.5 of the squad; the user's game ~20).
- Their eco ran away: income 20:00 6.0k vs 2.4k; their eco lost to us 16k.
- Fixes: heavy_push CONTEST `STALE_S` 20 / `STALE_R` 900 / `BAN_S` 120 (at the target with no enemy unit within 900 for 20 s: banned 2 min,
  pick again; no candidate: the enemy start); REZ `CAP` 30 (new) and MAX_FRAC 0.15.

### The user's Mariposa game (2026-12-16_07-22-36, IamTree = team 1; `rez_study_log.lua`, new)
Rez bots 2 at 7:00, 6 at 10:00, 20 at 14:00; almost all on RESURRECT (one reclaim burst at 6:00, repair only at 14:00).  187 units / 24.5k metal
resurrected in a 16-min game with 42k produced; ~4k / min at 14-16 min (income ~4.5k / min).  The bots work their own side to 10:00 (fwd
0.12-0.21 of the way), then follow the fight onto the middle field (0.32 at 11:00, 0.54-0.62 at 14-15:00) where 5-8.5k metal of wrecks lay.
Victoria had no rez bots until 12:00 and raised 14 units.  Army 1.3k vs 2.7k at 7:00 -> 13.3k vs 4.5k at 14:00 -> 31.9k vs gone at 17:00.

**Game 46d** (stale ban + rez CAP, still heavy_push): won on phi (10:00 61.1k vs 12.5k) but the push picked a target twice all game; army
343k vs 81k at 20:00 while their eco lost 13k (ours 65k) -- the death ball sat.

### How the user fought the contest (Mariposa replay, order_log + rez_study_log, team 1, 9:00-16:00)
MOVE orders only, constantly re-issued: 1,000-2,000 a minute for 45-115 units (one every 2-3 s a unit); FIGHT 2-10%, ATTACK never.  Units
moving 73-83% of the time, on average 640-1,400 from the nearest enemy and 630-1,050 from the wreck field.  Fire duty 0.48-0.77 (0.69-0.77 at
8-10 min).  The army mixed Brutes (8 -> 30) with up to 25 of the opponent's Blitz the user had resurrected.

## Pass 17 (2026-12-16): the contest start is the window; the Brutes get their own module; raids avoid labs

- needs CONTEST `START = "window"` (user: "Brutes are being made way to early ... most things are defend and there is at least on raid on the
  other side"): area_defence covered (and nothing short incoming) for 20 s AND >= 1 raid group past the middle (unit_runtime `mb.raidsOut`,
  new); floor 6:00, backstop 10:00.  eco_sim seed 1: on at 7:18.  The rules are written up in `knowledge/bots/game_phases_t1.md` (new).
- **`bar_framework/contest.lua`** (new, unit_runtime `CONTEST`; user: "fight a little pull back to let rezed units join max like 5 seconds then
  fight again, do this unitl 2x local advantage and then push further unitl critcal mass is lost"): one Brute group, MOVE orders only, a line
  across the heading; states gather (< 6) -> approach (a LEG at a time to an enemy army cell / wreck field / building group) -> burst (the line
  at 0.9 x range from the nearest enemy, every gun in range, sticky SET_TARGET on the weakest in reach; 10 s or 15% lost) -> regroup (back 350,
  5 s) -> burst ...; push at 2x local (MOVE through, until value < 0.6 x the push start or < 1.2 x the enemy); fall when the enemy is > 1.25x.
  Its own rez bots (CAP 30, 1 per 3; repair the hurt first, then resurrect behind the front, reclaim bursts for tech / a pile; rez_broker job
  "contest", lab orders "contest:rez").  heavy_push is off again (it was built for Pounders).  [CONTEST] rows.
- Raids: FLANK_DIVE `LAB_NEAR` W 0.05 within 1200 of an enemy lab; click_army `LAB_AVOID` (new) { R = 1400, W = 1.0 }: raid legs pay for
  passing near enemy labs.

**Games 47b / 47c / 48a** (contest.lua + the AFK fixes; tracking_log #24): 47b won on end score, 47c and **48a won by commander kill**
(~15:00, ~18:30).  48a [RETREAT] still showed BLOB units sent home (115 at 11:00 from 1.21 of the way): HOLD_FWD's "nowhere safe" fallback was
home, and its line always ran target -> home (a group behind the enemy base was walked back across it).  Fixes: HOLD_FWD `ANCHOR_GROUP` (the
line runs from the target back through the group when the group is past the target), `FALLBACK_D` 600 (nowhere safe: a 600 step back, and a new
hold with no safe point stands where it is).  The defence no longer borrows holding groups (GROUP_HOLD_R off), the holds' INTERCEPT is off
(every holding group chased the same raid), area_defence COVER_MULT 1.5 / KEEP_MULT 1.15 (user: "seend only 1.5x value to kill a raid").

**Game 48b** (ANCHOR_GROUP / FALLBACK_D): lost on phi 302k vs 460k -- eco behind from 10:00 (14:00 723 vs 1399); afk 0.38-0.46 at 8, 11-12 min.
**Pass 18** (user: "make the destinations based on what the rescales see ... 90 second range of enemy units is too much to make it 30 ... get rid of
the fighter gate ... The fighters are not tied to any group"): TIME_DEF MEMORY 900 (30 s), AIR_GATE off, GROUP_SCOUT PROBE (the scout up to
1500 toward the target) + POINT 900 (no scout: the fastest member goes ahead), SCOUT_CAP BASE 10, fighter_screen AG_HUNT anywhere (BASE_R 1e9,
4 targets), contest.lua's target threat counts ground units only (Shurikens stopped the Brutes).
**Game 48c**: won on phi 370k vs 241k; their eco lost 54k, their army 9.8k at 20:00.  afk 0.03-0.18 from 11:00 (0.24-0.32 at 7-10); shoot
0.18-0.27 mid-game.  [RETREAT]: free units still walked to the stage near our spawn (20-55 at a time); 246 "group spent" (one-unit groups).
Fix: click_army `FREE_HERE` (new) { JOIN_R = 3000, CLUSTER_R = 900 }: a free unit far from the stage joins the nearest group or launches where it stands.

**Game 48d** (FREE_HERE): won on phi 456k vs 189k (10:00 58.9k vs 10.3k) but did NOT end it: army 266k vs 12k at 20:00, their eco lost 50k,
afk 0.22-0.47 (0.47 at 10:00), 487 BLOB units in [RETREAT] rows, 85 holds.  User (48c review): 7:51 / 8:36 raids go back for no reason; fighters
not sent at 8:26 (too many kept home, small groups); rez bots repair instead of resurrecting ("just use the inbuilt area rez"); "The gators not
being afk is the most important thing right now".  t1g_48c 7:46: seven groups of 400-800 each held for the same nano (4.6k together vs 678).
Fixes (pass 19): TIME_DEF `HOLD_MERGE` 2500 (a holding group merges into a bigger one), JOIN_SAFE MAX_GROUP_AV 1500 -> 3500, fighter_screen
AG_HUNT `ALL_BUT` 2 (every fighter but 2 to the biggest air-to-ground cluster, one group), contest REZ `AREA_R` 700 (the engine's area resurrect
behind the group; army_broker spec.radius = an area order).

**Game 48e** (HOLD_MERGE, MAX_GROUP_AV 3500, ALL_BUT fighters, area rez): **won by commander kill before 10:00** (phi 8:00 22.3k vs 11.1k).  38
merges, 13 BLOB units in [RETREAT] (48d: 487), 9 groups spent; fighter hunts 6 -> 17 fighters together (8:21-9:39).
Then: TIME_DEF `SEEN_ONLY` (new) + SEEN_F 45 (user: "only turn back from actuall units seen never the perdicted 30 second memory"): the
turn-away / hold / commit / kite checks count mobile enemies seen in the last 1.5 s only (statics always; picking keeps the 30 s memory);
JOIN_SAFE MAX_GROUP_AV 10000 (user: "raise the max merge to 10k").

**Game 48f** (SEEN_ONLY, MAX_GROUP_AV 10k): **won by commander kill ~13:50** (phi 8:00 22.8k vs 13.4k; their army 1.1k at 12:00).  afk 0.04 at
10-12 min (48d 0.27-0.47), shoot 0.21-0.22; their eco lost 16k by 10:00, 45k by 12:00; 16 holds, 7 turn-aways, 97 BLOB units in [RETREAT].
Then JOIN_SAFE `MAX_GROUP_S` 20 (new; user: "make it based on eco size"): a group takes joins up to 20 s of our metal income, at least 1500.

**Game 48g** (MAX_GROUP_S 20): **won by commander kill ~15:10** (phi 10:00 53.9k vs 15.9k; army 14:00 88k vs 2.5k); afk 0.10-0.18 all game;
207 BLOB units in [RETREAT], 109 groups spent; 27 fighter hunts.  Three commander kills in a row (48e, 48f, 48g).
**Pass 20** (user, 48f review): click_army `DETACH` (new) { N = 2, R = 700, CLEAR_R = 900, MAX = 2 } (a moving group passing undefended cons leaves
2 units on them, at most twice); `SWEEP_PLUS` (new) { ARMY_FIRST = 0.3, CON_W = 10, LINE = true, GAP = 45 } (an eco sweep: cons swept first, a line
across the heading, no sweep while enemy army worth 0.3x the core is in sight -- the army first); contest.lua `AHEAD_SLACK` 600 / `NEAR_R` 1500
(t1g_48f 8:48: the Brutes turned for an enemy army cell on OUR half: targets only ahead or near, no army cells on our half beyond NEAR_R).
- click_army `CMDR_PINCER` (new) { SPAN = 300, STEP_DEG = 35, RING = 0.85, OUT = 350 } (user, with a sketch of two arcs: "spread out on two arcs around
  the commander to mimize the effectiveness of d guns and maximiz flanking damge ... few units in a line vector from the com"): a group whose target
  is the open commander gives each core unit its own bearing over 300 degrees centred on its side (in the units' bearing order: two arcs, no
  crossing), each order turning it at most 35 degrees round the commander while it stays 350 out, then onto a ring at 0.85 x its weapon range;
  all SET_TARGET the commander, MOVE only.  `PINCER` rows.

**Game 48h** (DETACH / SWEEP_PLUS / contest AHEAD): lost (end score 343k vs 448k; phi 10:00 44.7k vs 23.2k) -- their income ran away from 12:00
(14:00 794 vs 1316, 20:00 2.8k vs 5.8k); 4 detaches, 12 sweeps paused for army, 32 fighter hunts, 137 BLOB units in [RETREAT].
**Pass 21** (user, 48g review): needs CONTEST `RAID_UNIT` "corgator" (new; 48g 14:00 shares corgator 1% / corraid 99% -- the scaled raider share
followed the mass mix to Brutes: no gator raids after ~13 min): the whole raider share is split 20% Incisors / 80% Brutes; contest.lua UNITS +
corlevlr (released anchors / rezzed Pounders sat idle with heavy_push off), `MAX_DEPTH` 4 + GAP 60 (lines grow wider, not deeper);
click_army SWEEP_PLUS `FIGHT_MAX` 0.7 / `AVOID_R` 1000 (48g 8:08: a sweeping group walked into an army it had just seen -- now an army worth
more than 0.7x the core is not fought: the sweep goes on over eco >= 1000 from it).  48g 11:00: COVER 52 + ANCHOR 15 and no raid group at all
(the defence held every Incisor) -- open.


## Needs: targets, not blankets (user 2026-12-17 -- the intended design, not built yet)
"I think you are using the needs system wrong it is not swap to 50% spending on Incisors it is make 20 as close as we can to the path of the raid,
or what ever number you would need to cover it.  I want to use it as more of a target system than blanket ... there is a need to defend this
raid make enough units and of the right mix to defend it.  There is a reclaim field make contest units and rez bots to claim it.  Some things
might be % based like how to decide how much goes into contest or how much goes into raid units but interrupts like defending should be
making enough units to deal with the thing and no more."
- **Standing splits may be shares:** contest vs raiders, eco vs army.
- **Interrupts are targeted needs:** one need per thing to answer -- a raid (the count and mix that covers it, from the labs nearest its path,
  by its deadline), a reclaim field (contest units + rez bots to claim it, sized to the field and its defence), and so on -- each made to
  "enough and no more", and dropped when the thing is gone.
- The guard needs (`needs/guard.lua`: `guard:<block>`, `eco:<threat>`) already work this way for some threats (count from the shortfall,
  labs that can deliver in time, a deadline).  The 2026-12-17 DEF_FRAC switch in `needs.lua` (raider share 20% -> 50% while area defence is
  short) is a blanket stopgap to be replaced by this.
