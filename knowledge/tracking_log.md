# Tracking log: problems found, their root cause, and the measure that now catches them

When a session finds and fixes a real problem, it ends with a capture (user 2026-11-21: "you found a problem, fix it and update tracking"):
1. **Root cause.** Name the root cause in the original bot, not the symptom.
2. **Check what exists.** Check whether an existing measure already flags it:
   - tracker rows (`metalbot_stats_tracker.lua`);
   - `find_weakness.py`;
   - phi (`bot_score.py`);
   - the ledgers (`ledger_report.py`);
   - `eco_sim.py compare` / `report`;
   - `match_summary.py`.
3. **Add a measure if nothing flags it.** Add the smallest measure that separates before from after, in the tool where it belongs, and
   check it on before / after runs (sim and / or real games).
4. **Make it checked.** A real-game measure becomes a `find_weakness.py` detector: `bot_testing.py` saves every game's result
   (`game_results/`) and prints the top flags after every game (2026-12-15). After a game, read that block and act on a flag.
5. **Log it** here: one entry per real root cause, not per tweak. If an existing measure already caught it, say which one, and note
   that it was not acted on.

Keep it light: a measure that does not separate before from after on real runs is not worth adding.

---

## 1. Build power over-built for the eco it builds (2026-11-21)
- **Problem.** The nano-column block started slowly in games vs people. The user's estimate: "3k metal in BP for ~1k metal in eco
  buildings", at the 60-80% army share the bot needs. In the 11-21 game it watched, the first block took until 8:17.
- **Root cause.** Each block row got 18 nano turrets (36 after the T2 fill) for 4 blocks of mex / wind, and the nano fronts ran ahead of
  the build fronts. Much of the eco side's metal and build-power time went into building more build power: the nanos spent more BP
  building nanos than building eco (eco_sim ledger: `build:nano` 127.6k BP-s vs `build:mex` + `build:wind` 91.3k by 6:50).
- **Why nothing flagged it:**
  - eco_sim's `bp_idle%` counts only idle builders, so BP busy building BP looked healthy;
  - the spend ledger splits `eco` and `bp`, but nothing compared them;
  - `find_weakness.py` had no rule about it;
  - phi only names the scarcest of metal / energy / BP.
- **Fix.** Leapfrog crews (`NC_LEAP`, `bar_framework/line_transition/nano_cols/crews.lua`): 3 flown nanos + 1 air con per front, filled by
  pulling line / spine nanos, and the columns fill later.
- **Measure (where it lives):**
  - **eco payback** = (metal into eco + build power) / income gained over a window, seconds;
  - **BP:eco** = metal into build power / metal into eco.
  - eco_sim: `alloc_window()` in `eco_sim.py`. `compare` rows: `payback_s`, `bp_eco`, `bpt_eco%`, `bpt_bp%`, `bpt_army%`, `bpt_off%` (share of
    builder BP-time). Run summary: `pay_<a>_<b>` / `bpeco_<a>_<b>` for 5-8, 8-11 and 11-14 min.
  - Real games: `alloc_windows()` in `ledger_report.py`, from the `[LED] spend` rows (`to_eco`, `to_bp`, `m_inc`). Printed in SPEND,
    in GAPS when flagged, in `match_summary.py`, and as the `find_weakness.py` rule `bp_overbuilt`. The harness keeps the
    `[LED] spend` rows in `result["bot_echo"]` from 2026-11-22.
  - Flag: BP:eco > 1.4 in the 5-8 or 8-11 min window (`ALLOC_BP_ECO_MAX`). Payback is evidence only: a low income gain can also mean eco
    was lost in a fight.
  - **Definition (fixed 2026-11-22, user):**
    - **Build power is a whitelist** (`ledger_logger.lua` `BpKind`). The spend row splits it into `to_bp_nano`, `to_bp_con`, `to_bp_lab`
      and `to_bp_decoy`.
    - **Not build power:** rez bots, minelayers, spy bots and the assist-only Fark have build power but can't build with it, so their
      spend goes to `other`.
    - **BP:eco uses nanos + constructors only.** Labs and decoy commanders (the sink's) are production and are shown apart.
    - **Reclaim** = the `m_reclaim` / `m_reclaim_rez` columns (builders' `GetUnitResources` metalMake, commanders excluded). Payback uses
      *extraction* gain (`m_inc - m_reclaim`), since reclaim is a temporary boost.
    - Logs from before the split show `(all bp)` and read higher.
    - The sim's `alloc_window` already used nanos + cons only.
- **Before -> after:**
  - **eco_sim** (CORE_v4, `ecosim/runs/pull_fill`, 4 seeds, 5-8 min): payback per seed is 108-138 s before and 84-106 s after (no overlap).
    BP:eco 1.56-1.62 -> 1.16-1.25. Builder time on eco 19-20% -> 25%; not building 37-38% -> 32%. At 8-11 min the new start reads worse
    (payback 114-182 s, BP:eco 1.65): that is when the crews end and the columns fill. **Open lead:** the column fill over-builds again.
  - **Real games vs people, 11-21, old start (rebuilt logs):**
    - G4 (slimegirl, lost): 5-8 min BP:eco 2.66, payback 156 s; 8-11 min 1.76, 361 s.
    - G5 (BM_akumar6, lost): 5-8 min BP:eco 3.18, payback 282 s; 8-11 min 3.12.
    - The human akumar in the same game: 5-8 min BP:eco 1.17, payback 86 s.
    - G1-G3 rebuilds have no attributed spend (`explained=0`): skipped.
  - **Real game, CORE_v4 (crews) vs CORE_v4_base (old start), 11-22, with the fixed definition** (`replay_logs.py` rebuild with the new ledger):
    - **5-8 min:** BP:eco 1.20 (CORE_v4) vs 1.96 (old start, flagged); payback 135 vs 125 s.
    - **8-11 min:** 1.80 (flagged) vs 1.55. CORE_v4's T2 started at 10:13 and the crews ended at 9:25 (column fill), and 13.2k went into
      labs in that window (several T2 labs: too many, user -- a separate problem).
    - **Reclaim:** rez bots 85.7 m/s at 10:30, which explains much of that row's income spike (350 -> 569 -> 407).
  - **The same game, old definition (all bp):** Replay `2026-11-22_06-12-30-884`; logs rebuilt with `replay_logs.py`.
    - BP:eco: 5-8 min 1.64 vs 2.55; 8-11 min 3.48 vs 3.33.
    - Payback: 5-8 min 161 vs 150 s; 8-11 min 181 vs 145 s.
    - The crews only started at 6:48 here (the air lab came later than in the sim) and ended at 9:25, so 5-8 min is mostly pre-crew.
      8-11 min is the column fill.
    - Old-definition `to_bp` included labs, rez bots and decoys, so both bots read above the threshold; that is fixed now (above).
      Re-check the 1.4 threshold once results carry the spend rows (`result["bot_echo"]`) for more games.

## 2. T2 air labs built before the standing ones are used (2026-11-22, KPF 27)
- **Problem.** User, after a CORE_v4 game vs CORE_v4_base: "~3 t2 air labs going up at ~11 min in the nano col ... each one only built a
  few units and it stalled on metal while making them." In the earlier real game, 13.2k metal went into labs at 8-11 min.
- **Root cause.** The nano-column block planned T2 air labs from income and air signals, never from how much the standing labs produced
  (`nano_cols/fronts.lua` `LabsWanted`):
  - one more lab per `NC_T2_LAB_STEP` 400 m/s of income;
  - +`NC_T2_LAB_AIR_EXTRA` 2 for ANY enemy air near a raid, with the first lab's bar lowered to 0.6x;
  - +1 while the bank floats, up to `NC_T2_LABS_MAX` 10.
  In that game, 459 metal of enemy air at 7:57 put 3 labs up at 9:01-10:33 on ~600 m/s. A lab rolls out one unit at a time, so more
  labs only add output once the standing ones are busy and fed (user: "you would want to put the metal into figs if you actually need more
  air, not a t2 lab").
- **Why nothing flagged it:**
  - BP:eco (#1) leaves labs out on purpose (production, not build power);
  - `fac_bp_useful` counts build power IN REACH of a lab, not what the lab uses;
  - `production_idle` fires only with half the labs empty AND >30% metal banked (here the bank was empty: labs half-fed, not idle).
- **Fix.** `NC_T2_LAB_NEED` (on in CORE_v4): the first T2 air lab at `NC_T2_LAB_INCOME`, then one more only when every finished block lab
  is >= 50% utilized (60 s average, `NC_T2_LAB_UTIL`), one at a time, no cap. The air / float / step rules and the max are ignored under it.
  An earlier same-day version (scaled air, bank and 2-min gates, a cap) was replaced by the utilization rule at the user's request.
- **Measure (where it lives):**
  - **lab utilization** = min(1, (lab BP + BP assisting its build) / (build time of the unit it builds / 2.5 s)), 0 while idle.
    2.5 s per unit is a guess (roll-off time; unit-dependent).
  - Tracker (`metalbot_stats_tracker.lua` `probeLabs`, once a second, averaged per eco row): `lab_util` (all labs), `lab_util_t2air`,
    `t2air_labs` (most finished T2 air labs at once). The bot's copy of the formula: `bar_framework/lab_util.lua`.
  - `find_weakness.py` rule `lab_underused`: 2+ T2 air labs at < 0.5 utilization in at least 2 eco rows (`LAB_UTIL_MIN`).
  - The bot logs `[NC] T2 air lab utilization <id>:<util>` every minute.
- **Before -> after** (one real game, CORE_v4 vs CORE_v4_base, 15 min, `--server single`, 2026-11-22; the base runs the old rule on the
  same framework; the tracker logs both teams):
  - old rule (CORE_v4_base): 2 T2 air labs at 11:00, 4 from 12:00, at 0.12-0.20 utilization. `lab_underused` flags it: 9 rows, worst
    14:00 (4 labs at 0.12), ~3.2 labs' worth unused on average.
  - new rule (CORE_v4): 1 T2 air lab from ~11:00, 0.07-0.24 utilization; not flagged. CORE_v4 won on phi.
  - eco_sim (4 seeds, no enemy air): 1 lab at ~9:15 in all seeds, peak utilization 0.31-0.47, so no second lab. Metal spent 1.28M vs 1.28M.
  - Still open: even the single lab runs at ~0.1-0.25. It is fed few nanos or has an empty queue (KPF 27 notes).
- **Follow-up, same day:**
  - `NC_LAB_FEED` feeds the lab with nanos instead of adding labs (KPF 27).
  - The tracker's `labs` row (`name#id=util/helpBP` per lab, every eco row) found the spine's T1 labs idle half the time with 1.4-5.8k BP
    of help (KPF 44).


## 3. A state machine silently rejected: the bot played its fallback share (2026-11-24, CORE_T1G)
- **Problem.** From game 6 on, CORE_T1G banked 16-66k metal at 14-18 min (318k at 20:00) with its labs ~35% busy, and built only ~12% more
  army than CORE_1121 while spending 1.6x the metal.
- **Root cause.** `machines/t1_goals.lua`: the eco / defended-burst EDGES were commented out but their NODES were left in.
  `fsm.lua` rejects a machine with an unreachable node (`[FSM] ERROR share_machine: node 'eco_burst' is unreachable` ->
  `machine 't1_goals' rejected; using the CFG switch options`), so the bot ran macro_runtime's fallback: the `match_enemy` share hook
  (0.05-0.24 instead of the machine's 0.7) and the `PLAN` stances (no goal posture -> stance mapping).
- **Why nothing flagged it:** something did -- `match_summary.py` prints `** ... state machine NOT loaded -- playing the fallback stance
  options **` (games 6 and 10; game 5: `machine 't1_goals' loaded`).  It was not run on those games: the session read results through a
  digest script that filtered the `[FSM]` rows.  Not acted on.
- **Fix.** The two dead nodes removed.  eco_sim (seed 1, 18 min): `[FSM] machine 't1_goals' loaded`, share 0.75-0.8 (was 0.05-0.24),
  bank 2-7k at 14-17 min (was 49-247k); army m/s vs the slimegirl baseline (`army_baseline.py`) 1.36-1.72x at 10-14 min, 0.98-0.99 at 16-18.
- **Measure.** The existing one: `match_summary.py` (FSM_OK_RE / FSM_BAD_RE).  Lesson: run `match_summary.py` on every game result
  after editing a machine, before reading anything else (games 6-11 of the T1G series are not results of the config they were meant to test).

## 2026-11-24: CORE_T1G's army got 20-25% of the spend at a 60-80% share -- the forward spine grew one block a minute
- **Problem:** vs CORE_1121 the bot out-earned it but only matched its army (the user: "it seems to just be matching when it could way out
  spend").
- **Root cause:** slot_spine GRID opens blocks fast only while metal floats (it never did: the nano columns spend everything), plus a 1-con cap
  to 10:00. At 17:40, 60 spine nanos stood against a need of 242. The share governor sat at ECO PAUSED with its boost at the maximum all game,
  and the nano columns do not honour the pause.
- **Measure (existing):** `python army_baseline.py ecosim/runs/<tag>` flags it (0.56x the baseline's army spend at 16:00); the governor's `[SG]`
  `realized=` row shows the slide in a real game.
- **Fix:** `GRID.SHORT_GROW` + more spine cons (CORE_T1G).
- **Before -> after:** eco_sim army spend 0.56x -> 0.93x at 16:00, 0.96x -> 1.37x at 18:00. Real games L1 / L2: spent 715-835k by 18:00, enemy
  eco lost 75-77k (was 10-36k).

## 5. The bot ran without tempo, and nothing measured tempo (2026-11-24/25, CORE_T1G)
- **Problem.** CORE_T1G got much stronger once it started fast, ran several squads at once and raided with MOVE only, with no better units.
  phi, army value and eco measures could not say why. The user calls it tempo: "forcing the enemy to respond to you and creating problems
  for them ... fighting as much as it realistically can".
- **Root cause (old bot).** It raided with one or two groups that kept returning to the same front, and left the enemy long quiet
  stretches to eco in. Its forward units mostly stood (contact 22-31% of the forward army against DRAGON_ECO), and against CORE_1121 its
  kills were half army.
- **Why nothing flagged it.** Every existing measure counts value (army, eco, trades). None counts initiative, simultaneous fronts, the
  enemy's free time, or whether forward units are fighting.
- **Measures (`tempo.py`, printed by `match_summary.py`; tracker fields `intruder_*`, `intruder_groups`, `fronts`, `defending_*`,
  `fwd_contact_frac`, `army_speed`, `scout_n`, `lost_fwd_mv` / `lost_home_mv`, `kills_fwd_mv` / `kills_home_mv`, `lost_to_scouts_mv`;
  `unit_value_report.py` for replays).**
  - **Kept** (separates old -> new in both pairs, humans at or past the new bot): **the foe's free time**, i.e. 30-s samples with no
    armed intruder **that the foe can see** in its half, 4-14 min.
    - The full-view audit: in full view every side is present in the enemy half almost all the time (free time 60 s in every game).
      So this measures how much of our presence is close enough to be SEEN: the same finding as the forward army's contact share.
    - The numbers:
    - total: DRAGON 270 -> 180 s, CORE_1121 120 -> 90 s; human 90 s; slimegirl 0 s;
    - longest: 180 -> 150 s, 90 -> 60 s; human 60 s; slimegirl 0 s.
  - **Human vs bot only** (reported, not used to judge old / new):
    - fronts at once (slimegirl 4.1 vs CORE_v4 1.7);
    - raids per minute;
    - initiative;
    - the forward army's contact;
    - fwd_trade;
    - growth_hit (the human's raids cut DRAGON_ECO's income growth by 59 m/s per minute against trend; the bot's did not);
    - Layer 2's kill-target split (eco / build power / commander: slimegirl 46% vs CORE_v4 5%).
  - **Do not separate:** slack (the bank), response lag (0 everywhere), credit per tempo-second built.
  - Details: `knowledge/sessions/tempo_2026-11-24.md`.

## 6. Replay rebuilds of lobby games read through the enemy's eyes (2026-11-25, `single_client.py`)
- **Problem.** The first tempo card said the user's army (hum1) was 78% forward and 77% in contact. The full view showed 56% forward,
  with 45% of the forward army fighting.
- **Root cause.** The single-client shim, which `replay_logs.py` uses to fog each team, used the team number as its allyteam. In hum1 the
  lobby numbered them the other way (team 0 = allyteam 1). So each team saw its own units only where the enemy saw them, and saw the
  enemy's base as its own.
- **Measure.** The cross-check that caught it: the tracker's own army count (`army` row `n`) against the order log's full-view `S` rows
  for the same team and minute (4-47 vs 14-240 units). It is worth repeating on any rebuilt lobby game:
  `[TRK] init` with `fullview=0` and an army count far below the order log's means fogging is wrong.
- **Fix.** The shim takes the allyteam from `Spring.GetTeamInfo`. hum1 after the fix: army 42% forward, contact 21% (of the whole army).
  Earlier rebuilds of lobby games with swapped numbering are suspect (tracker, ledger and state-dump rows); the order log is not.

## 7. The unit controller's cost grew with unit count, and nothing measured it on a real game (2026-11-25, speed refactor)
- **Problem.** In a real 3,400-unit game (Full Metal Plate, 2026-11-25) the unit controller averaged 11 ms per sim frame at 15:00,
  with frames up to 400 ms and ~1.1 GB of Lua garbage per game-minute.
- **Root cause.** Three patterns, each repeated across the modules:
  - Linear scans inside loops. `EI.ThreatAt` walked every remembered enemy record, buildings included, for each candidate / bomber / group;
    bomb_run's clustering compared every enemy building with every other one.
  - Derived lists rebuilt by each caller, for each group (RaidTargets, FlankTarget's scores, BPTargets).
  - Planners re-run 4 times a second in fights (click_army, area_defence, raid_response).
  - On top of that, the spy_bomb group pass ran with no spies at all.
- **Why nothing flagged it:**
  - `--profile` reports per-widget time but runs on live games, where both bots differ every run;
  - eco_sim's `[UPROF]` runs under LuaJIT with no enemy, so every enemy-scaled path was idle;
  - the `[UPROF]` rows printed only the top 14 tags, and area_defence had no tag (it turned out to be the biggest subsystem).
- **Measure added:** `speed_bench.py`.
  - What it does: plays a fixed real-game replay in BAR (Lua 5.1) with the current code, then reports unit-controller seconds per
    game-minute, MB allocated and frames over 16/33/50 ms.
  - `--digest`: compares order digests between code versions. The replay takes one of two reproducible branches from minute 14, so a
    run must match one of them.
  - The profiler prints every tag with its call count, and it has sub-tags (`ad/...`, `ca/...`, `--fn`).
- **Numbers** (minutes 13-18 of the benchmark game):
  - Before: 55.9 s; minute 15 at 6.4 ms per frame (11.0 in the first profile, before the earlier speed pass).
  - After stage 1, with identical orders: 32.3 s; minute 15 at 3.5 ms per frame.
  - Team log: 8.6 → 2.0 MB (log channels, `log_volume.py`).

## 8. Strategy switches lag: labs the plan dropped kept standing (2026-11-26, CORE_T1G_AIR)
- **Problem.** The user, watching CORE_T1G_AIR: "As soon as an air lab is not needed it should be eaten.  Every second it is a lab you are
  'losing' 30 m/s ... If you stall on m eat a lab ... you want the lag time between what you were doing and what you are doing now to be as low
  as possible."  After the bomber ramp ended, the T1 air plants stood on.  Surplus labs (more of a type than the plan needs) stood while metal
  stalled.
- **Root cause.** `slot_spine` reclaimed a lab the plan no longer has only with `RECLAIM_UNNEEDED` (off in the CORE line), after
  `RECLAIM_DELAY` (900 frames = 30 s), and only through a placer session that waits for a free spine con in range, inside the `MAX_JOBS` (3)
  build-or-clear slots.  Surplus labs of a type the plan still has (fewer wanted than stand) were never cleared.  The spine's nanos, all in reach
  of the lab, were never used for it.
- **Why nothing flagged it.** No measure looked at labs standing that the plan did not want.  The tracker's `lab_util` / `fac_idle` mix it
  in with labs short of orders, and the spend ledger counts a lab's metal only when it is built, never the metal sitting in an unneeded one.
- **Fix** (`bar_framework/slot_spine.lua`, on in CORE_T1G_AIR):
  - `FAST_CLEAR`: every spine nano in reach reclaims the lab at once (nano_broker, ahead of the spine's guards), and clears are not
    queued behind builds;
  - `RECLAIM_DELAY 0` with `RECLAIM_UNNEEDED`;
  - `RECLAIM_ON_STALL`: while metal stalls (bank < 3% of storage, pull >= income) surplus labs are eaten too.
- **Measure (where it lives).** `slot_spine` `[SLOT]` rows (always on):
  - **surplus lab-seconds**: labs standing that the plan does not need (surplus or being cleared) x seconds. Logged once a minute as
    "surplus labs: N standing now, X lab-seconds so far; reclaimed K (mean lag L s, worst W s)";
  - one row per reclaimed lab: "reclaimed N s after it became surplus (clear took M s)".
  Read them with `grep "surplus labs:"` on the team log.
- **Before -> after** (eco_sim, CORE_T1G_AIR, seeds 1-3, 20 min; before = `FAST_CLEAR` / `RECLAIM_ON_STALL` off, `RECLAIM_DELAY` 900):
  - surplus lab-seconds 962 / 0 / 2049 -> 243 / 0 / 340;
  - reclaimed 0 / 0 / 0 -> 29 / 0 / 88, mean lag 3-4 s (worst 20 s);
  - median income 16:00 691 -> 730, 18:00 935 -> 1012, 20:00 1131 -> 1397.
  - Real game 12 vs CORE_T1G_CLOAK (before the lag row was fixed): clears took 2-3 s (slot 6 "clearing" 10:03 -> "free" 10:05, 18 nanos).
- **Caveat / next.** The stall rule churns.  All 88 of seed 3's clears were stall eats and lab spend rose (16-18 min 28 -> 103 m/s): labs eaten
  on a stall were re-wanted soon after.  **Fixed the same day:** while metal stalls no new lab is planned, and no lab of a type eaten on a stall
  is planned again for `EAT_HOLD_S` (60 s).  Seeds 1-3 again:
  - reclaims 29 / 0 / 88 -> 9 / 3 / 11, surplus lab-seconds 243 / 0 / 340 -> 50 / 30 / 154, mean lag 3-5 s;
  - median lab spend 16:00 73 -> 5, 20:00 89 -> 15 m/s;
  - income 12:00 401 -> 472, 18:00 1012 -> 1091, 20:00 1397 -> 1360.
- **Real games, same day.**
  - Game 13 (vs CORE_T1G_CLOAK): 11 labs stood surplus for up to 347 s after the burst (3092 lab-seconds). Clearing still needed a spine con in
    range, and the plan still wanted 1-2 of the type, so they were "surplus", not "unneeded".
  - Game 14 (vs CORE_T1G): mean lag 78 s (1905 lab-seconds).
  - Fixed: nanos in reach suffice; a clear whose lab is gone ends; with `FAST_CLEAR` any lab over the plan's count goes; `EAT_HOLD_S` applies
    to every eat.
  - eco_sim seeds 1-3: 46 / 21 / 30 lab-seconds, every reclaim within 9 s; income 20:00 1360 -> 1271 (inside the seed spread).

## 9. The spine had no plan for getting a con to a lab, and nothing measured the wait (2026-11-27, CORE_NEEDS)

- **Problem.** Getting the right con to the right spot had been a problem for a while (user). The cases:
  - Lab jobs waited, or a lab was dropped from the plan.
  - A T2 bot lab's lane job ordered air cons, none of which can place it.
  - Cons walked across the map.
- **Root cause** (`slot_spine` `ServiceBuilders` / `HasConSource`):
  - a lab job could take only the spine's own cons, a broker air con, or a con made by a spine lab;
  - air cons were ordered for any T2 / T3 lane job;
  - a lab nothing of the spine's could serve was zeroed in the plan.
- **Measure.** None existed. `[CP]` rows (`bar_framework/con_plan.lua`) now give:
  - per lab job: the route chosen (which lab makes which con), the predicted ETA, and the real wait;
  - every minute: "con waits: N served (mean, worst), M waiting (oldest)".
- **Fix.** slot_spine `CON_PLAN` (CORE_NEEDS):
  - the producer with the lowest ETA among all our labs gets the order (a non-spine lab through `lab_orders`);
  - a con far from its site is flown in;
  - air cons are ordered only for labs they can place;
  - `HasConSource` counts all our cons and labs.
- **Numbers.** There is no before figure: nothing measured the wait before.
  - eco_sim: 3 waits, mean 5-7 s, against a predicted 15-24 s.
  - Real game 2 vs CORE_T1G: 18 served, mean 5 s, worst 13 s, 0 waiting at the end.

## 10. The spine could not place a T2 / T3 ground lab, so the army could not climb a tier (2026-11-27, CORE_NEEDS)

- **Problem.** In games 6-8 vs CORE_T1G:
  - the needs flow asked for Tigers, Sumos, Demons and the T2 bombing run, but none were built;
  - 200-324k metal floated;
  - game 8 at 24:00: 279 Incisors, 0 Tigers / Sumos / Demons;
  - games 6 and 8 never had a T2 vehicle plant / T2 bot lab / gantry; games 3-7 had one, late (15:30-18:30).
- **Root cause** (`bar_framework/slot_spine.lua`, `GridFreeSlot`): `GRID.SLOT_GROUND_TEST`, added 2026-11-26 to keep T2 labs off lanes the line
  had built on, tested a lane with `Spring.TestBuildOrder`. That also fails on the spine's OWN corner nanos touching the snapped 144-elmo
  footprint, so every lane rested 60 s at a time and no T2 lab could stand.
- **Why nothing flagged it:**
  - `max_tech` read 2 in every game: the nano columns' T2 AIR lab counts.
  - `find_weakness metal_float` fired in all games, before and after, without the cause.
- **Fix.** The lane test fails only on a building that is not the spine's own (`S.labs` / `S.nanos`), over the lab's footprint
  (`GetUnitsInRectangle`).
  - eco_sim after the fix: the T2 bot lab stands at 15:34 (its con routed by CON_PLAN), T2 vehicle plants from 16:00, a gantry by 18:29.
- **Measure.** `find_weakness.py` `no_higher_tier_ground_labs`: metal >= 30 s of income banked in >= 3 eco rows after 12:00 while no T2 / T3
  GROUND lab (`T2_GROUND_LABS`) stands, read from the tracker's `labs` row. Severity 40 + 3 per row.
  - The needs `[NEED]` row also prints the spine's lab plan, standing / planned per lab.
- **Before -> after** (CORE_NEEDS, team 0):
  - game 8 flagged (13 rows, peak 298k at 5.4k m/s, "never");
  - games 9 / 10 not flagged: T2 bot lab at 17:00 / 16:00, T2 vehicle plants from 19:30;
  - game 10: 54 Tigers, 17 Sumos, 20 Dragons at 24:00.
  - Game 6 (no T2 ground lab either) is NOT flagged: it froze at the unit cap instead of floating.
  - CORE_T1G is always flagged: a T1-only bot, by design.


## 11. The air lab went down on a site it never claimed, and the eco later froze (2026-11-27, opener study, CORE_NEEDS)

- **Problem.** eco_sim, CORE_NEEDS with cons on repeat: 1 seed in 6 (in two variants) froze at 542 m/s from ~11:30 to 20:00 (energy pull
  12k vs 7.2k income, wind / mex counts flat).  `[LN] ERROR in job-done handler (lab): line_transition.lua:1362: attempt to index field 'site'`
  at 5:14.
- **Root cause** (`bar_framework/line_transition.lua`, `UpdateWait`): the air lab is "ready" by `AIR_LAB_INCOME` (110 m/s) or `AIR_LAB_FLOAT`
  even when the bank test fails, but the site was claimed (`T.site`) only on the bank test, the latest frame or a nearly full lane.  A fast
  opener reaches 110 m/s at 5:00 with an empty bank: the lab was queued on the unclaimed candidate site, no nanos-first, its slots stayed
  open to the line, and the finish handler crashed, leaving the transition half done.
- **Why nothing flagged it:** the handler is pcall'd, so eco_sim's `errors` stayed 0; the frozen seed only showed as a low minimum.
- **Fix.** Claim the site whenever the lab is about to be queued.  order_check identical for all 7 bots (none hit the path).
- **Measure.** eco_sim summary `handler_errors` (printed as `herr` per run): rows the bot's own handlers caught (`] ERROR`).
- **Before -> after:** the two frozen seeds 1 / 1 -> 0 (6 seeds each); 20:00 worst-seed income 542 -> 2,372 m/s.

## 12. Nothing measured how long buildings and units take to go up (2026-11-29, CORE_NEEDS clean-up P0)

- **Problem.** User: "CORE_NEEDS does all the right things but slowly ... if it takes longer than 20 seconds for the building or unit to be
  built you are doing something wrong. A half built building is just a waste of metal." The spine's first nanos took 53-65 s and nothing
  reported it; the only timings were one-off `[LT] ... N s after it was queued` rows for a few labs.
- **Measure.**
  - eco_sim: every `finished` event (army too, with `team`, `by` = the starter's category, `m` = metal) -> `eco_sim.py build_times`:
    summary `slow20_n` / `slow20_m` / `slow20_<cat>` / `slow20_6min` (printed per run as `slow N (M by 6:00)`), `compare` rows
    `slow_*` / `bt_nano` / `bt_lab` per window, `report` table + `--slowest N --slow-until MIN`.
  - Real games: tracker `[TRK] build` every 30 s (`n_ / med_ / max_ / slow_<cat>`, `slow_m`, `cum_slow`, `cum_slow_m`);
    `find_weakness.py slow_builds`.
  - Build time = creation (frame placed / lab started) -> finished.  The walk or queue wait BEFORE a frame is placed is not in it.
- **Baseline** (CORE_NEEDS, eco_sim 6 seeds, `ecosim/runs/p0_base_20`): 450-523 slow builds per 20-min game, 11-13 by 6:00.
  Seed 1 by category: nano 180 (41k metal), mex 107, fusion 66 (238k metal half-built), army 58, wind 48, con 23, moho 18, lab 15.
  `army_baseline.py`: SHORT at 6:00 (0.45) and 16-20:00.

## 13. Three labs that only make scouts or rez bots (2026-11-29, CORE_NEEDS clean-up package C)

- **Problem.** CORE_NEEDS built a scout air lab, a scout vehicle lab (2 nanos each, past lane 4) and a rez lab on the line between 5:50 and
  7:20, while the spine's labs already make corfink, corfav and cornecro.
- **Root cause.** The scout wing could only claim scouts by builder id (`WG.ScoutLabs`). The rez floor had its own lab (`REZ_LAB`). Neither
  could ask the spine (lab_orders) for units.
- **Measure.** Metal in finished labs by 8:00, from eco_sim `finished` events with `cat == "lab"` (no new tool): labs that are not spine,
  line or nano-column labs should cost 0.
- **Before -> after** (6 seeds, `p0_base_10` -> `c_10`): 4,255 -> 2,870 metal in labs by 8:00; labs standing at 8:00 8 -> 5.
  The wing reaches the same strength by 9:00-9:30. Metal used at 10:00 580 -> 619 m/s.

## 14. The spine's first block opened late, out of the standing nanos' reach, and its first labs waited behind other labs (2026-11-29, CORE_NEEDS clean-up A)

- **Problem.** eco_sim CORE_NEEDS (`p0_base_10`, 6 seeds): the first spine block opened at 6:08 (mean), its first nano took 56 s (the con
  alone), the first two spine labs stood at 8:02 / 8:30, and 80 of 178 spine nanos + labs took over 20 s.
- **Root causes** (`bar_framework/slot_spine.lua`, `line_transition.lua`):
  - the block opened only after the line's SECOND vehicle lab + 20 s (`UpdateSpineOpen`, VP2), though its one con came from the first;
  - `GridAnchorToLine` tested block centres at 350 and `GridPickCell` then opened a different block (0:0, 650 from the vehicle lab's
    nanos) than the one that was in reach (0:1, 250 away); the nanos went up in blueprint order (front corner first);
  - `FIRST_VP` counted the adopted line labs, so it never forced anything; nothing kept other labs (the required air lab) out first;
  - the one con stayed on the block's next nano while a placed first lab had no builder; the next block waited for the grow gate.
- **Measure.** `python spine_start_report.py <run dirs>`: per seed, when block 1 opened, its nanos' finish and build times, the first two
  spine labs (type @ time), and spine nanos + labs over 20 s.  The P0 build-time stat (`slow20_nano` / `slow20_lab`) shows the same thing
  coarser.
- **Fix** (opt-in, on in CORE_NEEDS only): `GRID.CHAIN`, `GRID.FIRST_LABS`, `EARLY_BLOCKS 1`, line_transition `VP2 = false` +
  `SPINE_AT_VP`, lab_rules `SPINE_CON_PRIO` 143.  order_check identical for the other 7 bots.
- **Before -> after** (6 seeds, 10 min): block 1 open 6:08 -> 4:53; first nano 56 s -> 11-13 s (block-1 nanos max 56 -> 21-38 s);
  spine labs 8:02 / 8:30 -> 5:51 / 6:36, both vehicle labs 6/6; spine slow 80/178 (45%) -> 37/265 (14%); all slow builds by 10:00
  83.8 -> 67.5 per game.

## 15. Block nanos were built alone, and finished line cons guarded other lanes for ever (2026-11-29, CORE_NEEDS clean-up package B)

- **Problem.** Nano-column nanos took 40-100 s although standing nanos were often 48-192 away; every block session before T2 used an air
  con; a line con whose lane was done guarded another lane (HELP_LANES) for the rest of the game, at most 3 went to the spine; the block
  grew past its predicted length into the spine's offshoots.
- **Root causes.**
  - `blueprint_placer` hands a frame to nanos only at `NC_HANDOFF` (30% progress) and only with 3 nanos in range; the block's focus
    (`nano_cols/nanos.lua`) covered mex / wind / fusion / lab frames, never nano frames, and every in-reach nano was held at FOCUS by an eco
    frame.  So a lone air con (BP 55) built ~30% of each nano (~29 s) and often all of it (~96 s).
  - `CB.AddJob` without `kind` = air only (`con_broker` `Fits`).
  - `line_crew` HELP_LANES; `lane_air_lab` `LANE_CON_TO_SPINE` cap 3.
  - `MakeRowOK` cached a row's "yes" from before the spine's offshoots came; `nc.extent` assumed every column was built.
- **Measure** (`nc_measure.py <run dirs>`, needs `LT_CFG NC_MEASURE`: `[NCM]` rows + `[LAL] pool` rows): block-strip slow builds / slow
  nanos / nano median, nano rows whose first nano had a nano in reach, T1 sessions by air / ground, pool idle seconds, block rows past the
  extent and block centres within 200 of a spine block.  `eco_sim.py compare` `slow_*` (P0) for the whole base.
- **Before -> after** (6 seeds; before = CORE_NEEDS + NC_MEASURE only, `b_meas_10` / `b_meas_20`; after `nanocols_10` / `nanocols_20`):
  - block slow builds 10 min 51.5 -> 25.5, 20 min 382.5 -> 185; block slow nanos 18.5 -> 7.5 and 124.5 -> 38.
  - first nano in reach 125 of 158 rows -> every row.
  - past extent / near spine at 20:00: 10 / 8 -> 0 / 0.
  - whole-base slow builds (`compare` vs `p0_base_20`, `slow_all` per 2-min window): 8-10 68 -> 30, 10-12 90 -> 74, 12-14 96 -> 68, 14-16 95 -> 59.
  - T1 ground sessions 0 -> 2.5 (10 min) / 9.5 (20 min); air T1 sessions 49 -> 30 / 53.5 (the air fallback still does most: see the note).

## 16. The heavy push's rez bots never caught up with it (2026-11-30, CORE_v5)
- **Problem.** The Pounder wall with rez bots behind it was "unkillable" while the rez bots kept up, and stalled once they fell behind
  (user, game 8 vs CORE_T1G_NEEDS). Rez bots never waited: every one was always busy, ~1.1-1.5 per job, and the push lost 47 -> 19 Pounders
  and 26 -> 12 rez bots in 15:30-16:30 while it wanted 33.
- **Root cause** (three supply faults, all in the original CORE_v5):
  - only the stances' never-built 4% Thug share made the spine plan a T1 bot lab, so 2-3 stood all game; the line's rez lab and the starter lab
    are excluded from lab orders, so ONE bot lab served the push;
  - asked for more (heavy_push `LABS_PER` -> `slot_spine.SetLabMin`), the spine's slot-room trim ranks labs by comp share, and a requested lab
    has `REQUIRED_SHARE` 0.05: cut to 1-2 while the push asked for 4-6;
  - the push adopted only rez bots within `ADOPT_R` 2500, so the bots its own order built at labs further away fell into the reclaim pool
    (20-34 per game from 15:00 while the push was short).
- **Why nothing flagged it:** the tracker counts rez bots in total, not the push's; the push's want / have was only on the PUSH debug channel.
- **Fix** (heavy_push / slot_spine / lab_rules / stance_loader; CORE_v5 config):
  - `UNIT_SWAP = { corthud = false }` drops the Thug share;
  - `LABS_PER` 8 / `LABS_MAX` 6: forward bot labs, 1 per 8 rez bots wanted, placed nearest the push; SetLabMin labs sort first, past the trim, and
    the BLOCK_LAB_NANOS extra lab skips them (else built and eaten as surplus a second later);
  - a bot whose lab-order origin is `push:rez` belongs to the push wherever it was built; the push's rez order at tier "high";
  - escort `ESCORT_PER` 2 (sweep: 1 per 2 met the health targets; 1 per 1 and 2 per 1 shrank the push and lost, one game each).
- **Measure:** `[PUSH] health` row, every 30 s, always on (heavy_push `RezUpdate`): units of the pushing squads at >= 40% hp, total hp share,
  wrecks behind the front that went (median / p90 age), waiting and oldest, and the push's rez bots have / want.  Targets (user): most units
  above 40%, total >= 80%, wrecks raised in ~15 s.  Replay side: `push_watch.lua` (`replay_logs.py --extra push_watch.lua`): rez-bot deaths with
  killer and distance to the nearest Pounder, rez bots near / far from the Pounders every 10 s.
- **Before -> after** (vs CORE_T1G_NEEDS; before = sweep round 1, `runs_push/sweep_R2` / `sweep_R1`; after = round 2, `runs_push/sw2_R2`):
  - push rez have / want 13-15 min: 13-23 / 23-30 (R2), 20-22 / 27-60 (R1) -> 17-26 / 18-26 (R2);
  - T1 bot labs at 16:00: 3 -> 6;
  - health (after only, the row is new): units >= 40% 85-97%, total hp 79-93% -- met; wrecks: median 25-60 s, 30-60 waiting at 13-14 min,
    oldest 30-160 s -- NOT met (the open item: size the wreck want for 15 s, choose rez vs reclaim by wreck value);
  - still short late (17-19 min: have 16-29 / want 28-40, at the 6-lab cap).

## 17. Team mode's leader started with ~4.5k of the side's 8k metal and energy (2026-12-11, harness; found by LICHE_RUSH)
- **Problem.** In `--per-side 8` games the bot started with ~4.5k metal / 4.5k energy, where a real 8-player team has 8k of each. For an opener
  that spends the bank (2 Liches from 8 commanders) this was worth ~90 s in the model (4:13 vs 2:42 to the 2nd Liche).
- **Root cause.** `single_client.py`'s merge gives the donors' units to the leader, then shares their 1000 metal / 1000 energy. The leader's
  storage was 1000 + 7 x 500 (its own base, plus the given commanders' storage), so the shares beyond ~4.5k overflowed and were lost. BAR's
  `game_team_resources` sets each team's storage to max(1000, `startmetalstorage`, commander storage) at GameStart.
- **Why nothing flagged it:** the `[MERGE]` rows print what each donor SENT, not what the leader kept; the tracker's first eco row is at 0:30.
- **Fix:** team mode's start script sets `startmetalstorage` / `startenergystorage` = 500 N + 500, so the leader holds N x 1000 after the merge
  (the real team's total; the donors' storage does not matter).
- **Measure:** LICHE_RUSH's `[LICHE] init` row prints the leader's bank / storage when it gets control. Before: SUPREME's first `[SUP] row` read
  m=.../4471, e=.../4500. After: `metal 7926/8000 energy 7690/8000`.

## 18. Gunships flew into commanders: the threat model counted only dedicated AA (2026-12-11, BANSHEE_DROP / LICHE_HUNT)
- **Problem.** The user lost more Banshees than they should have (replay 2026-12-11_19-36: 18 lost for 35 kills). The first BANSHEE_DROP
  strikes planned with 0 predicted damage and took it anyway (game 1); in game 2 four Banshees died at once, at about -15,000 hp.
- **Root cause.**
  - LICHE_HUNT's `HuntScan` (the code the army was ported from) counts as AA only weapons with `onlyTargets.vtol`. Commanders, whose laser hits
    aircraft (188 dps at 300) and whose D-gun one-shots a hovering gunship within ~250, were not threats at all.
  - Commander records were also forgotten 45 s after the last sighting, so strikes on mexes beside a commander looked free.
- **Why nothing flagged it:** nothing compared a strike's expected damage with what it took; aircraft deaths carry no attacker in widget
  callins (the `lost ... by ?` rows).
- **Fix** (`bar_framework/spots/army/`):
  - model.lua counts every air-capable weapon, and a D-gun reaching the attack point costs one unit per 2 s;
  - intel.lua keeps commanders 240 s, and assumes one at each enemy start until seen;
  - gunships dodge a commander seen in the last 2 s within D-gun range + 120 (game 3: dodging stale records broke every squad up).
- **Measure:** `[ARMY] strike` rows (pred_dmg, pred_loss) against `strike_end` (taken, lost, killV); `army_report.py` prints them per kind and
  the K fit (taken / predicted); `[ARMY] lost <kind> ... by <killer>` rows. Replay side: `replay_study_log.lua` TR rows (hp each second with
  the armed enemies within 800).
- **Before -> after** (one game each vs 8 BARb, 10 min):
  - game 1: 29 kills / 16 lost (3.3k worth), most strikes predicted 0;
  - game 4: 45 kills / 14 lost (9.1k worth), the replay 35 / 18;
  - K fit 44 (game 1, inflated by a death-blast hp of -16k) -> 5.1 -> 4.5 -> 6.4: still optimistic. Probably mobile AA and fighters that are
    never seen before the strike; not yet attributable.

## 19. T2 labs never stood in lanes a flown-in nano was set down in; nanos stayed paused through a double float (2026-12-13, CORE_v5 / CORE_v5_NEEDS)
- **Problem.** KPF 51: the spine "wants 31 more coraap" and built none for minutes. eco_sim with CORE_v5 forced into t1ga_t2air at 16:25: the plan
  wanted 14-50 T2 air plants, 3 stood by 24:00; T2 air was ~26% of the army output for a 71% comp. Separately, CORE_v5_NEEDS spent 9-19% of its
  nano time paused while both banks sat at 100%.
- **Root cause.**
  - slot_spine `GRID.CHAIN` (and LEAP) set lifted nanos down at the block centre +-190 across the lattice: inside the side lane (+-168, 144 wide).
    The lane's T2 lab failed every try; `SLOT_GROUND_TEST` skipped the spine's own nanos, so the job was restarted and failed again.
  - The util gate let one T2 lab of a type go up at a time and only once every standing one ran >= 45%, which lane labs reach slowly or never.
  - The nano columns park nanos to the army share without looking at the banks; only the spine had a "free run".
- **Why nothing flagged it:** `[SLOT] ... not built (placer item skipped)` rows said a slot failed, not why; no row counted paused nanos.
- **Fix:** lifts set down on the block's own nano spots; a lane eats a stray spine nano on its footprint; `LAB_UTIL_GATE` `FULL_BUSY` /
  `TRANSITION` / `PARALLEL`; `bar_framework/global_ledger.lua` + `NANO.SetHoldOff` (no pause while both float).
- **Measure:** `[GL]` rows (`acc ... paused-in-float N ns`); `[SLOT] grid: lane slot ... stray spine nano(s)` and `[SLOT] transition:` rows; the
  eco_sim forced-T2 test (`knowledge/bots/spine_transition_2026-12-13.md`: T2 labs standing by 20 / 22 / 24, T2 air output).
- **Before -> after:** paused share of nano time while both float 9.6% -> 0.1% (NEEDS, 4 seeds). Forced T2 air (4 seeds): T2 labs by 24:00
  3 -> 12, T2 air output 22-24 min 361 -> 471 m/s, income at 24:00 3333 -> 3529.

## 20. Gantries never stood: the gantry and its enabler waited on each other; lanes held radars and winds (2026-12-13, CORE_v5)
- **Problem.** eco_sim, CORE_v5 (T3 units allowed) forced to t3_late at 14:00: the plan wanted 3 -> 29 gantries, none stood in 10 minutes (4 of
  4 seeds). Forced T2 air: lane 33 failed every T2 air plant all game.
- **Root cause.**
  - `HasConSource(corgant)` ignored the con held for gantry jobs (`HOLD_T3_CON`), so the gantry waited for its enabler T2 lab; while a gantry is
    wanted, every lane next to a free crossing is kept free for it, so the enabler never got a lane. Deadlock.
  - The radar ring placed towers by `TestBuildOrder` alone, inside lanes the lattice later grew over; the lane ground test shrank the footprint
    by 8 and tested building centres, so an edge-overlapping radar passed and the placer failed instead.
- **Why nothing flagged it:** `[SLOT] block N opened for a coravp (no free slot of its tier)` repeated every 20 s; no row said a planned lab type
  had never started.
- **Fix:** the held con counts as a source and lanes are kept free only once a gantry can be placed; the radar ring keeps off the lattice; the
  ground test checks both footprints; `GRID.EAT_BLOCKERS` (CORE_v5: 200 metal).
- **Measure:** the forced-stance tests (`ecosim/patches/force_stances.lua`, `force_burst.lua`): gantries / T2 plants standing by 20 / 24, T3 /
  T2 air output; `[SLOT] grid: lane slot ... on X's footprint` rows.
- **Before -> after:** gantries by 24:00 0 -> 6.5 (mean), T3 output 16-24 min 0 -> 561 m/s, army spend 846 -> 1236 m/s. Forced T2 air: T2
  plants by 24:00 12 -> 14, T2 air output 22-24 min 471 -> 616 m/s.


## 21. The nano-column block built ~4x the build power it could use, and nothing in real games measured it (2026-12-15, CORE_v5_NEEDS)
- **Problem.** User (real game t1g_8): "at 11:25 there was ~32k metal in bp nanos and air cons and 8.5k in mexs and wind". The block's
  log: 9:00 22 nanos + 22 T1 air cons and no eco block finished; 11:00 86 nanos + ~41 air cons for 3 mex blocks; 45 T1 air cons by 10:10.
- **Root cause.** Three things in the classic start (NC_LEAP off, the default nano fronts):
  - **Air cons on demand:** the con broker ordered one for every front with work (`NC_CONS_PER_FRONT` 3 x 8 build + 6 nano fronts) with
    `AIR_CON_CAP` off. An air con is the worst eco builder (55 BP: payback 108 s fully fed, FMP meq).
  - **Nanos ahead of need:** nano rows were built to keep up with the fronts (pattern 1010 = 18 nanos per block row), not with the metal the
    block could spend. Nanos then ran at ~7% of their rate.
  - **The eco got no metal:** the share machine gives the army 60-80% from 4:00, the block's nanos were parked to meet it, and at normal
    builder priority they lost the rest to the spine / labs. The first block's 3 x 15 cells took ~4 min each (eco_sim).
- **Why nothing flagged it.** #1's measure (`bp_overbuilt`, eco payback / BP:eco) reads the `[LED] spend` rows; single-client games write
  none, so in real games it never ran. eco_sim `compare` `bp_eco` does separate the runs (10-14 min 1.70 -> 0.88, 1.39 -> 0.36), but it is
  the whole base (spine nanos included) and nobody looked at it.
- **Fix (CORE_v5_NEEDS; options default off):**
  - `FIRST_AIR_CONS = 3`: the first T1 air lab makes 3 air cons before anything else; the ferry's transport goes first on the block's own
    lab (`NcFerryOrderFirst`, `NC_FERRY_NANOS = 4`).
  - `AIR_CON_CAP = { n = 6, from = 300, per_income = 100, max = 16 }`.
  - `NC_LEAN` (nano_cols/fronts.lua, nanos.lua): a nano row only while a block being built has fewer than 3 nanos in reach, the nanos pay
    themselves back in eco within `PAYBACK_S = 120` (the line's bot cons: 35-60 s early, ~120 s at 5-9 min, FMP meq), or metal banks; a
    build front starts a block only where a nano reaches (or one bootstrap block at a time); no parking; HIGH builder priority.
  - `NC_LEAP = false` (the crews held the first air cons idle till ~7:20).
- **Measure (where it lives):**
  - `[NCBP]` row, always on, once a minute (fronts.lua `Status`): the block's nanos + T1 air cons, their metal, the metal of finished eco in
    the block, the ratio, and the nano payback (FMP meq of eco finished over the last 60 s against the nanos' worth; unit_value.lua). Kept in
    `result["bot_echo"]` (bot_testing `BOT_ECHO_TAGS`).
  - `find_weakness.py` rule `nc_bp_overbuilt`: a minute from 8:00 with ratio > 2 and payback > 300 s.
- **Theory (FMP unit_value model):** a T1 mex / wind / nano base at 100% use rebuilds itself in 75 s (doubles in 52 s); its balanced mix is
  1 mex : 1 wind : 0.37 nano, i.e. build power ~0.85 of the eco's worth (~1:1 in metal). Fully fed paybacks: nano 41 s, bot con 56 s,
  vehicle con 59 s, air con 108 s.
- **Before -> after:**
  - eco_sim vacuum, 4 seeds (tf_before: classic start; tf_after: CORE_v5_NEEDS now): [NCBP] flags 3-6 minutes in every before seed
    (9:00 ratio 5,900-9,800, payback 360-1,100 s; 11:00 ratio 9.2-10.0) and none after (9:00 1.7-4.6 / 100-200 s; 11:00 1.6-2.8 /
    50-240 s; 13:00 1.5-2.1 / 40-170 s). Income m/s at 10 / 14 / 20 min: 530 / 1,162 / 2,858 -> 484 / 984 / 2,862; doubling 14-20 min
    4.67 -> 3.74 min.
  - Real game t1g_8 (before; no [NCBP] row yet, from its [NC] block rows, scratchpad payback.py): nano payback 460-540 s at 9-13 min,
    line cons 33-58 s (1-5 min) and 112-122 s (5-9 min). After: the next real game.
- **Not fixed here:** the block's metal share is still the share machine's (army 54-64% of all metal spent in eco_sim), and the + side of the
  block has room for only 6 block rows (both build fronts reached the map edge at ~9:40).

## 22. The nano-column block never reached T2: a line bot con held the T2 air lab block it could not build (2026-12-15, CORE_v5_NEEDS)
- **Problem.** Games t1g_9 and t1g_10a: `t2 false` all game (no mohos, no fusions); the block's cells went all-wind on an energy short, metal
  sat at the cap (11-20k) and income stayed ~1,000 m/s from 15:00 while CORE_T1G's reached 2.6-3.5k.
- **Root cause.** `NC_FROM_LINE` hands line bot cons (corck) to the block and its T1 jobs take any con (NC_EARLY GROUND). StartBuild gave
  whichever con came a reserved T2 air lab block (`TakeReserved` / the new-row lab kind); a bot con cannot build coraap, the engine dropped the
  order and the session held the con with "pending 1, current coraap" for the rest of the game (t1g_9: 10:30-20:00). eco_sim never showed
  it: an air con happened to take the lab block there.
- **Why nothing flagged it.** The idle-session row was only logged (`[NC] idle session`, debug channel); nothing checked T2 timing.
- **Fix.** fronts.lua StartBuild: a lab / airlab block is started only by a con that can build its lab (`T.BP.CanBuild`), for redo, reserved
  and skipped blocks and the new-row lab kind. Plus `NC_IDLE_ABORT_S = 90`: a build session whose con stands idle 90 s with work pending
  ends (the block waits `NC_BLOCKED_S` 120 s; a lab block goes back to a reserved spot). t1g_10a: the abort fired 3 times (13:00, 15:00,
  17:00) -- every lab site failed the same way, which showed the cause was the con, not the site.
- **Measure.** `[NCBP]` row now ends `| t2 <bool> labs <done>/<planned>`; find_weakness rule `nc_no_t2`: the block still `t2 false` at 14:00.
- **Before -> after:** before: t1g_9 and t1g_10a t2 false all game (labs 0-1 of 1-2). After: the next games (pass 8 notes).

## 23. The spine bought 2-3x the cons it could use from ~6:00, and nothing flagged it (2026-12-15, CORE_v5_NEEDS)

- **Problem (user, watching a game):** "The spine is also way over making cons. There were 22 at 7:10 for no reason, way too much idle bp."
  t1g_31a: spine cons 12 / 23 / 33 at 6:30 / 7:30 / 9:30, 12-21 of them idle; the line had 14-16.
- **Root cause:** (1) slot_spine's float con target `GRID.FLOAT_CONS` (raised 8 -> 20 for the late float, 2026-12-15 night) was also used
  while `gridShort` (the army wants more labs than the spine has -- true from ~6:00) and for a small early bank (1.4k on 139 m/s passes
  FLOAT_S); (2) `LANE_CON_TO_SPINE = 10`: line cons that finished their lane joined the spine (eco_sim s1: 6 of them at 7:17-9:23).
- **Why nothing flagged it:** `bp_overbuilt` reads the [LED] spend rows (not in these games); no detector read the con broker's pools.
- **Fix:** slot_spine `FloatConTarget`: GRID `FLOAT_CONS_PER_INCOME` (in a float at most CONS_MIN + income / 75) and `SHORT_CONS` (4 when only
  short of labs); `LANE_CON_TO_SPINE = 0` with `LANE_MOVE_ON` (done cons start a new lane).  eco_sim s1: spine 4 / 9 / 11 cons at 6:30 / 7:30
  / 8:30+ (was 4 / 10 / 15 / 17).
- **Measure:** find_weakness `cons_idle` (the [CB] rows in bot_echo: spine-ground pool idle + free cons >= 6 and > 20% of all cons, from
  5:00; 2+ minutes flag it).  Before: 31a 7 minutes (worst 10:30, 28 of 45 spine cons idle), 31b 6, 32a 6 (43 of 54 at 14:30); CORE_T1G too
  (31b 37 of 39 at 13:06).  After: pair 33 (running).  Companion `nanos_idle` from the [GL] rows (now in bot_echo).

## 24. Army units AFK: idle at home, massing, standing on targets, walking back to the stage (2026-12-16, CORE_v5_NEEDS)
- **Problem.** The user, games t1g_47a / 47b: "at 8:24 we have 11k army value in the middle of our base doing nothing ... The same thing happend
  with the brutes latter they won the game but they stoped shooting ... Stoping for +5 seconds is always a mistake ... It also counts as afk if
  there is a 3x local army lead and they do not push in."  Large phi leads early, games not ended.
- **Root causes** (several, one symptom):
  - click_army TIME_DEF `HOLD_LOW` placed a waiting group's hold point by stepping from the GROUP toward HOME until safe: a group formed at
    home massed on our spawn ("MASSES at (3058,6431)", 57-150 s in 47a), and a group deep on the enemy side was sent all the way home (10:28).
  - A group that could not take its chosen target held instead of taking another (10:52: 12-27 s standing still).
  - `EndGroup` with `NO_FALL = false`: survivors of a "group spent" walked back to the stage near our spawn (32 group ends in 47c; [RETREAT]
    BLOB 37-52 units every 30 s).
  - The Brute group (heavy_push, then contest.lua) held a wreck field / a remembered building cluster for minutes with a 4-9x lead.
  - Pass 14's area_defence `GROUP_HOLD_R` 5000 let the defence borrow every holding raid group: 11-27 of 25-46 units on COVER at 6-7 min.
- **Why nothing flagged it.** No measure of activity: `army_scattered`, phi and the trades all looked fine (the army existed and was big).
- **Fix.** click_army `HOLD_FWD` (+ `OUT_R` 600: never inside the eco, `ENGAGE_R` 1200: attack weak enemies near the hold), `SOFT_SWITCH`
  (a target the group can take before any hold), `NO_FALL = true`; contest.lua `PRESS` (pushing / 3x every known army: no wreck-field
  targets) and the stale-target ban; area_defence `GROUP_HOLD_R` off again, `COVER_MULT` 1.5, `KEEP_MULT` 1.15; no gather steps (design rule
  in CLAUDE.md: the intercept gather and the stage wait are off).
- **Measure.** Tracker army row `afk_frac` / `afk_n` / `shoot_frac` (new, metalbot_stats_tracker.lua: every 15 frames up to 150 armed ground
  army units -- scouts out -- are ENGAGED (an enemy within 1.5 x weapon range), APPROACHING (moving >= 20 elmo/s within 0.6 cos of the nearest
  enemy) or neither; neither for >= 5 s = AFK, value-weighted per interval; shoot_frac = value share with the first weapon reloading).
  find_weakness `army_afk` (new): >= 3 army rows after 6:00 with afk_frac >= 0.30.  Retreats: army_broker `[RETREAT]` rows (unit_runtime
  `RETREAT_LOG`, a log only: MOVE / FIGHT claims that send an armed ground unit past half way >= 1500 back, per role every 30 s).
- **Before -> after** (rebuilt from the replays with the fixed tracker, `replay_logs.py --log-teams 0,1`): 47a afk_frac 0.21-0.41 (8:00 0.41)
  -> 47c 0.04-0.19 (8:00 0.15); `army_afk` fires on 47a (severity 61, 7 of 29 rows) and not on 47c.  shoot_frac stays low (0.01-0.25) -- the
  fire rate is the next problem (arena: line abreast).
- **Tracker breakages found on the way:** the main chunk passed Lua's 200-local limit inside the game shim (no tracker rows in 47b / 47c --
  counters now in tables; `bot_testing.py` warns "NO stats-tracker eco / army rows"), and `local ex, _, ez = ne and Spring.GetUnitPosition(ne)`
  kept one value (the sampler errored every tick).

## 25. The con pause waited for an army lab that did not exist (2026-12-22, CORE_v5_BANDS_VECH)

- **Problem.** Real game 20261222_145739: no con between 2:42 and 7:01; income at 7:00 111 against 225.  eco_sim cannot show it (no enemy).
- **Root cause.** macro `DEMAND_GRUNTS` with `UNIT = false` holds every new con while a seen enemy is uncovered and leaves the answer to "the
  army labs".  With the air lab second none stood before 5:00-6:00, and Rascals are scouts, not cover: 109 metal of Grunts held it on.
- **Fix (this bot only).** `UNIT = "corgator"`: the vehicle starter lab makes the answer itself.
- **Measure.** The longest gap between `[LN] con #N out` rows 2:00-6:00 (read by hand; no find_weakness flag yet).  259 s -> 84 s (one game each).
  UPG has the same pause without a lab until ~4:30 (longest gaps 57-71 s in the three games).
- **Superseded the same day** (user: no Gators at the very start, the bands defend with build power): `DEMAND_GRUNTS = false` in this bot, so
  neither the units nor the con pause.  The `UNIT = "corgator"` fix above is no longer in it.

## 26. Four Grunts in the base kept the spine shut (2026-12-22, CORE_v5_BANDS_VECH)

- **Problem.** Real game 20261222_152814: 911 m/s at 10:00 but 2-3 labs from 5:00 to 10:00, army value 58 at 8:00, 17.9k metal banked; the
  base was overrun (221 eco buildings, 41 cons lost).
- **Root cause.** `slot_spine` refuses a new block with any threat group within `SAFE_R` 900.  With no defence units nothing clears a small raid
  that sits in the base, so the first block stayed shut 4:30-6:31 (4 Grunts, 172 metal) -- and without the spine there is no army to clear it.
- **Fix (opt-in).** `GRID.FIRST_THREAT_MIN` (600 in VECH): until `FIRST_THREAT_BLOCKS` (2) blocks are open, a threat group scored under it does not
  refuse a cell.  `mb.threats` records now carry `score`.
- **Measure.** Existing: find_weakness `metal_float` flagged the game.  New to read: `[SLOT] ... no cell can open (0:0 threat` rows before `opened
  block #1`.  Refusal rows 4 -> 0, block #1 6:31 -> 4:25, labs at 10:00 3 -> 11 (one game each; how small raids behave differs per game).
  Now 1e9 in VECH (at 600 a slightly larger raid shut it again, 5:32-9:33, game 20261222_155438).

## 27. A greedy opening starved its own eco: seven nanos by 4:00 (2026-12-22, CORE_v5_BANDS_VECH)

- **Problem.** The user saw it far behind at 3:40.  eco_sim: income 42 against 53 at 3:40; 1,610 metal in nanos by 4:00 against 460, while stalled.
- **Root cause.** The cover rule placed nanos past the nano budget, several at once (3,200 E each), and the first nano spent about half its work on
  the lab.  Also a con that walked ~690 to its first job, a mex left unfinished 1:17-3:06, 8 Rascals and the air lab at 4:07.
- **Fix (opt-in, line_crew `BANDS_DEFAULTS`).** `FIRST_COVER`, `NANO_PACE`, `NANO_MIN_BANK`, `FOCUS_ALL_INC`, `FOCUS_OLD_S`; macro `CON_HOLD_INC`;
  line_transition `VP_MIN_INC`.
- **Measure.** `ecosim/opening.py <run.json>`: every early building with its place, the nanos in reach, the stalls.  Income at 3:40 42 -> 53-54
  (eco_sim medians); real games are level with UPG or a little ahead at 3:30 (metal made 3.4-3.6k / 3.2-3.3k).

## 28. Delaying the air lab delayed the whole army (2026-12-22, CORE_v5_BANDS_VECH)

- **Problem.** Real games 20261222_155746 and _160131: eco ahead, army 0 at 8:00-10:00 or close to it, 19-29k metal banked, 5.7k eco lost by 8:00.
- **Root cause.** (1) `SPINE_AT_VP` opens the spine when "the line's vehicle lab" stands; here that lab is the air lab, held to 120 m/s, so the first
  block came at 6:01 (UPG 4:29).  (2) With metal floating `AIR_BUILD.PARALLEL` 12 let a coraap want open a block every 6 s (12 from 6:16): 50-100
  frames waiting for ~10 air cons, few labs finished.
- **Tried, not the cause.** More air cons for the spine (`CONS_PER_INCOME` 30, `FRAMES_PER_CON` 2.5, `SPINE_FROM_LINE.air`): 17 stood at 9:13 and
  6 at 9:47, still 3 labs busy at 10:00.
- **Fix (opt-in).** line_transition `SPINE_OPEN_INC` 110; `PARALLEL` 4.
- **Measure.** `[LT] spine: first block opens` and `[UPG] air build: N frames waiting` rows.  Block #1 6:01 -> 5:17, waiting 57-101 -> 13-14 (33 at
  10:07), army at 10:00 0 -> 3.4k, phi 0.2k / 54.3k -> 22.9k / 37.1k (one game each).  **Not solved:** VECH had 5 labs at
  10:00 against 19.

## 29. Shurikens went at raids one at a time (2026-12-22, area_defence's air squad)

- **Problem.** User: "they can never go in 1 at a time ... bring enough to stune everything very quickly".
- **Root cause.** defence/air.lua sent each Shuriken at a threat as soon as it existed, shared them over raids by metal value, and never compared their
  number with what the raid needs; targets were re-picked about twice a second (1 Hz planner, 1 s order floor).  lab_rules sized the extra air labs by
  missing fighters only.
- **Fix (opt-in).** `defence/stun_wing.lua` (AIR.WING): need from the raid's units (study 2026-12-22_shuriken_stun), launch at 1.25 x (1 x at the eco),
  line abreast 1050 out, AA first with shots counted, home below half; `mb.stunWant` + lab_orders `defence:stun` + one more air lab per 10 short.
- **Measure.** `[WING]` rows: have / want, packs, turned back, losses by killer.  Arena `--ctl-a "wing:scatter=1200"`: too few (12) -> 0 lost (the old
  rule lost all 12, one fight); 34 vs 20 Blitz + 3 Whistlers, scattered start: 9.2 lost -> 3.2, 98% -> 100% held.  Shurikens at 7:30 in games: 7 -> 13-37.
- **Not solved.** Games vs UPG with it: won 1 of 5 (the version changed between them; the two games before it were wins).  Enemy fighters kill nearly all
  of them, at home too.  None before ~6:30: the air lab stands at ~6:00.

## 30. No fighters although the target asked for them (2026-12-22, CORE_v5_BANDS_VECH)

- **Problem.** 77 of 80 Shurikens shot by Valiants (game 20261222_182221); we had 0 fighters at every minute mark with a target of up to ~60.
- **Root cause.** (1) Urgent Shuriken requests (`defence:stun` and `need:eco:*`) took every air-lab insert; the fighter floor is a lower want: ~90
  Shuriken orders, 1 fighter.  (2) unit_runtime's AIR_DEF took the escort.  (3) The spine's T2 upgrade spot ate the only air lab in a raid (slot 1,
  7:13, 3 wanted) and its T2 lab was not up by 11:00 (game 20261222_185046: 0-5 fighters).
- **Fix (opt-in).** stun_wing `ESCORT`: `defence:escort` at the Shurikens' tier (1 per 4, 1.25 per enemy fighter seen, at most 1 per Shuriken), an air scout,
  running to our ground AA; needs/guard asks for no Shurikens while the wing does; slot_spine GRID `UPG_EAT_KEEP`; line_crew BANDS `AA` (Thistles).
- **Measure.** `[WING] escort` row every 30 s (fighters have / want, with the Shurikens, ran, held, escort lost) + killers in the status row; `[UPG] ... ready to
  eat ... waits`.  Shurikens lost in packs 0-8 a game; fighters at 8:00 0 -> 10 and at 11:00 0 -> 22 (game 20261222_185351, won 49.3k / 42.6k phi at 10:00).
- **Not solved.** One win in five; escorts still lost 61-66 a game when outnumbered; 5-6 labs at 9:00-10:00 against 10-13.

## 31. Nothing guarded the edge of the build power (2026-12-22, CORE_v5_BANDS_VECH)

- **Problem.** 38 eco buildings (2.7k metal) and 5 cons lost by 8:00, 32 kills by enemy Gators (game 20261222_185351); the user saw the commander D-gun a lab.
- **Root cause.** (1) The starter vehicle lab made only cons and Rascals; the first Gators waited for the spine's own vehicle lab (~7:27).  (2)
  commander_guard `DGunTick` picks the line through the most enemies and never checks for our own buildings on it.
- **Fix (opt-in).** `edge_guard.lua` (unit_runtime `EDGE_GUARD`), macro `STARTER_ARMY`, line_crew `LC.BandEdges`; VECH `CMDR_DGUN = false`.
- **Measure.** Existing: tracker `lost_enemy_eco_mv`, `lost_cons`.  New: `[EDGE]` rows.  Eco lost to enemies by 10:00 2,959 -> 0 and 0 (two games).
- **Not solved.** The D-gun itself is only switched off here; the other bots that have it still shoot through their own buildings.

## 32. The commander threw away its second mex or wind (2026-12-22, blueprint_placer, every bot)

- **Problem.** User: "It will build 1 mex start the next then skip to wind ... it only built one wind then lab."
- **Root cause.** The commander has its next building shift-queued.  If the engine started that frame before the placer's next 10-frame tick, OnUnitCreated
  marked it "started" with no owner, and UpdateDistributed only promoted a "pending" one.  It then gave a fresh, unqueued order for the item after it,
  which replaced the queue; the new frame decayed.
- **Fix (always on: a bug).** `UpdateDistributed` promotes a queued item whose frame is already up.  `tests/test_placer_promote.lua` fails on the old code.
- **Measure.** `[LN] 0:45 status`: metal inc 6.7 + energy inc 80 = 2 mexes + 2 winds; 4.4 = one mex, 55 = one wind.  December games before: 99 of 394
  openings short (VECH 14 of 27, NEEDS 50 of 136, CORE_T1G 7 of 125).  Frozen bots carry their own framework copy; blueprint_placer was not checked there.

## 33. The opening's bombers sat in the air lab's queue for 3 minutes (2026-12-22, lab_broker, CORE_v5_BANDS_VECH)

- **Problem.** 2 bombers ordered at 5:41 first flew at 8:42; the air lab itself came 52 s after the last unit (game 20261222_202756).
- **Root cause.** (1) Raid answers (lab_orders `lo-defence`) insert AHEAD of the queue every few seconds, so a plain order never reached the front.  (2) The lab
  waited for its own 2 nanos though 12 stood in reach.  (3) The lane's con placed it, from up to 41 s away (game 203556).
- **Fix.** `LB.Hold` / `LB.Release` (no inserts until the bombers are out, 60 s at most); no nanos-first and the nearest free con after an OPENING_PACK.
- **Measure.** New `[LN]` rows `opening pack ...`, `first air lab`, `opening bomber out`.  Pack over -> 2nd bomber: ~230 s -> 48 / 64 -> 40 s.

## 34. Rascals ran straight past Grunts (2026-12-22, early_pair, CORE_v5_BANDS_VECH)

- **Problem.** 3 of the first 6 Rascals dead by 3:30, each after 0.4-1.6 s inside a Grunt's range at close to full speed.
- **Root cause.** `Zones` leaves an enemy worth under 0.6 x (2 x unit value) off the danger map (66; a Grunt is 55); decisions at 2 Hz; the broker drops small moves.
- **Fix.** early_pair `DODGE` (`bar_framework/dodge.lua`), 5 Hz, orders with `eps` 50.
- **Measure.** `combat_arena/micro_trace.lua` on a playback: early Rascal deaths and seconds in an enemy's range before them.  Arena `run`: 12 of 12 runs wiped out ->
  0 of 12 at 5 Hz.  Real game: see the study.

## 35. A crashed bot module looked like bad play (2026-12-22, bot_testing)

- **Problem.** `ROAM = {}` made early_pair fail every step from 3:15 in two games (212612, 220348); the first was read as "the change does not help".
- **Root cause.** The option's fields had no defaults; `[LUAERR]` rows were saved but nothing pointed at them.
- **Fix.** A partial `ROAM` table is filled in.
- **Measure.** `print_weakness_flags` prints `!!! Team t: bot module(s) CRASHED: ...` (flags 220348; silent on 211459, 212023).

## 36. Bombers flew once and went home (2026-12-22, click_army, CORE_v5_BANDS_VECH)

- **Problem.** After the nano died the 2 bombers took no new target.
- **Root cause.** `UpdateBombers`: one target a run, then `BOMB_COOLDOWN` 90 s.
- **Fix.** `bar_framework/bomb_pair.lua` picks again as soon as the pair is loaded; stop micro in `bomb_micro.lua`.
- **Measure.** `[BP2]` rows (target of every pass, order lag, when the STOP landed).  Real game: see the study.

## 37. Shurikens went out for nothing, or not at all (2026-12-22, stun_wing `STRIKE`, CORE_v5_BANDS_VECH)

- **Problem.** 19 strikes, 3 hits (222727); then none in a whole game (223044).
- **Root cause.** No minimum worth and no check for a strike already on the same group; a raid they were too few for kept them home.
- **Fix.** `MIN_V`, `MATE_MAX`, no scouts, one strike a place; `busy` only for a raid they are enough for.
- **Measure.** `[WING]` rows: `STRIKE pack`, `hit`, `home (why)`, and once a minute why groups were passed over.  Arena: `--set skirm`, control `wing`.

## 38. Bombers let nothing go (2026-12-22, bomb_pair / bomb_micro, CORE_v5_BANDS_VECH)

- **Problem.** In game 231044 five passes in a row dropped no bomb; in 231225 one of the two broke off every time.
- **Root cause.** A nano got no run-up, so they came slow and turning and the early STOP cancelled the drop; the route was only weighed for the first bomber.
- **Fix.** A run-up for every target, the STOP ahead of time only at cruise speed, the worse of the two routes.
- **Measure.** `[BP2]` "stop pass ... stop - after its first bomb" = no bomb fell; "breaks off".

## 39. T2 decided at 5:42, standing at 10:56 (2026-12-22, spine, CORE_v5_BANDS_VECH)

- **Problem.** 5 minutes from the decision to the lab with metal banked.  Then, with the lab early, energy at ~5% from 7:00 to 8:00.
- **Root cause.** The spine's slot / nano / con wait; a flat floor of 40 T2 fighters (5.1k energy each).
- **Fix.** `t2_direct.lua`; `FLOOR2_PER`, `E_MIN`.
- **Measure.** `[T2D]` "STANDS, n s after it was due": 314 s (from `[BT2]` / `[SLOT]` rows) -> 37-66 s.

## 40. Gators long after the switch to Brutes (2026-12-22, needs guard, CORE_v5_BANDS_VECH)

- **Problem.** 117 Gators and 25 Brutes in minute 13 with the split at "80% Brutes".
- **Root cause.** Each `eco:` guard need orders up to 12 Gators; "defence short" lifts the raider share to 50%.
- **Fix.** `CONTEST.SHURI`, guard `ECO_PICK2`.
- **Measure.** `[STATS] built` corgator / corraid per minute; `[NEED]` "Shurikens cover".

## 41. Bombers waited until they were shot down (2026-12-23, bomb_pair, CORE_v5_BANDS_VECH)

- **Problem.** Games 234223, 234847: "no pass worth its AA" for 1-5 minutes, both bombers lost with no bomb dropped.
- **Root cause.** A hard cap on expected damage (0.45 x health) on a straight route; the expected damage is also far above the real one (1.3-2.0k expected, 680 health, both dropped).
- **Fix.** No cap; least-AA route (Dijkstra); no turning back.
- **Measure.** `[BP2]` "stop pass" rows per bomber lost: 0 of 2, 2 of 2, 0 of 2 -> 2 of 2.

## 42. No radar outside the base by 7:50 (2026-12-23, radar_ring, every bot on bands)

- **Problem.** One tower until 9:00.
- **Root cause.** `UpdateRadarRing` ran in `UpdateGrids`, a phase a bot on bands never enters (the contain had the same mistake).  Then its cons counted a stock GUARD order as work.
- **Fix.** `RADAR_RING_FORWARD` runs it in every phase; only builds and walks count as work.
- **Measure.** `[LT] radar ring: con ... builds` rows; `corrad` in `[SNAP]`.

## 43. Wasps before Shurikens (2026-12-23, needs / lab_rules, CORE_v5_BANDS_VECH)

- **Problem.** 23-60 Shurikens wanted from 7:30, 8-10 alive until 10:00 while the T1 air lab stood idle and Wasps were made.
- **Root cause.** No standing Shuriken need; Wasps by income alone, and a second rule (`raid-air`) made them too.
- **Fix.** `STUN_FLOOR`; `WASPS { SHURI, FIGS, MIN_INC }`; `mb.waspHold` in lab_rules' one gate for all wants.
- **Measure.** `[WING] status: have`; `[NEED] Wasps from now on / off`.  7:30: 6 -> 10 Shurikens; 10:00: 10 -> 20.

## 44. Labs logged as eaten that stood all game (2026-12-23, t2_direct / slot_spine, CORE_v5_BANDS_VECH)

- **Problem.** Game 002731: "corlab is eaten: 13 nanos on it" at 7:00; it stood at 14:00 and had made ~40 rez bots.
- **Root cause.** The reclaim was asked at `CLEAR` (3): the spine's guards (2.5) took the nanos back within seconds, and nanos not asked auto-repaired the lab.  The log row was written at the order, not at the result.
- **Fix.** `NANO.EatAll`: every nano in reach, above all other claims, asked again each second; nothing is queued in the lab meanwhile.
- **Measure.** `[T2D] lab N is GONE, s after its nanos were sent`, `[SLOT] eat: N gone after s`.

## 45. The share machine stuck at 80% army (2026-12-23, needs_share, every bot on it)

- **Problem.** Game 002731: node `attack` 8:51-16:00; income flat 10:00-14:00; lost.
- **Root cause.** `attack` ends only on "covered" or "nobody near"; steady pressure gives neither.  No limit on its length.
- **Fix.** `ECO_CUT { MAX_S 60, SHARE 0.45, REST 3 }` (VECH only so far).
- **Measure.** `[FSM] share ... node=attack` rows in a row; `[ECOCUT]` rows.  eco_sim, 80% wanted all game: 1250 -> 1720 m/s at 16:00.

## 46. Pickups ordered and called off a second later (2026-12-23, air_lift)

- **Problem.** Game 002731, 14:00-15:00: ~40 pickups "called off: fighters".
- **Root cause.** The fighter check ran only after the pickup was ordered.
- **Fix.** No pickup starts with a fighter within `DROP_R` of the transport or the unit.
- **Measure.** `[LIFT] pickup of N called off` rows per game.

## 47. Band cons standing 60 short of their stop for minutes (2026-12-23, line_crew, every bot on bands)

- **Problem.** Game 012616: 10 band builders and 111-126 mexes from 9:00 to 12:00.  Lane 9's con stood 58 from its stop from 9:15 to 14:00, lanes 10 and 12 the same;
  game 004728 had lane 7 from 8:30 to 11:15.
- **Root cause.** With HELP_LANES a con has "arrived" at 64, but a lane with one con skips an empty stop only within 16.  Nothing in reach from 60 away: the same stop was
  ordered again, counted as reached at once, and so on.
- **Fix.** Sent to the stop it just came to, a con goes all the way; nothing to place from there either, it skips the stop.
- **Measure.** `[LN] ... status` rows: the same `move sN dM` for a lane in rows 15 s apart; `[BND] status` "stops walked to twice".  eco_sim, 4 seeds, 6 bands: 948 -> 1040 at
  12:00, 1429 -> 1565 at 14:00.

## 48. Lanes without cons while the spine's cons stand idle (2026-12-23, macro_runtime, CORE_v5_BANDS_VECH)

- **Problem.** Same game: band con orders given up after 90 s, 12 of the spine's 22 ground cons idle at 10:00.
- **Root cause.** Only a newly made con could take a lane, and under attack the labs make army.
- **Fix.** `LINE_BANDS.BORROW { KEEP }`: a free lane takes an idle spine con (con_broker pool), one a second.  eco_sim: no clear difference (1040 -> 1096, 1565 -> 1521).
- **Measure.** `[CB]` rows "spine-ground N (idle M)" next to `[BND] status` band builders; find_weakness `cons_idle` already flags it.
- **#47 and #48 in a real game** (012616 before, 013741 after; one game each, the opponent has the #47 fix too): band builders at 10 / 12 min 11 / 14 -> 17 / 23, mexes at 12:00
  126 -> 225, income at 12 / 14 / 16 min 325 / 422 / 448 -> 588 / 827 / 1079.  Lost on phi -> won outright after 17:00.

## 49. Lab orders of tier "normal" starve in the T1 air labs (2026-12-23, lab_orders, CORE_v5_BANDS_VECH; found with #111)

- **Problem.** Game n1 (020343): no scout wave and no scout-wing scout in 13 minutes; the wing asked for 3 from 7:00 on (`[SW] ... air 0/3` in every row).
- **Root cause.** Tier normal is priority 60; an air lab always has fighters, Shurikens, cons or picket scouts above it, so its turn never comes.
- **Fix.** The waves ask at tier "urgent"; picket and wing are off in VECH.  The tier itself is unchanged: T1 air units still on "normal" can starve too (in the T2 air lab they are served: 17 fighter and 10 Wasp orders in n3).
- **Measure.** `[SW] air have/want`, `[WAVE]` rows per game: 0 -> 11 waves (n3).

## 50. Aircraft losses carry no killer (2026-12-23, measuring)

- **Problem.** A per-unit trade table said T1 fighters lost 15k; it was 46.6k, and that bombers were hardly lost when 20 of 21 were.
- **Root cause.** A shot-down aircraft crashes: UnitDestroyed has no attacker (`attacker_team=-1`), and each side's log only holds what it saw.
- **Fix / measure.** Count aircraft with no attacker as lost, and every event once over both logs (max of the two).  Applies to any `killers=` / lost-to-enemy number for aircraft in older notes.

## 51. T2 units trapped on the pad: the T2 lab's way out built over (2026-12-23, t2_direct, CORE_v5_BANDS_VECH)

- **Problem.** Game n4: 3 Banishers built in 20 minutes, 0 kills.  n5: team 0's T2 vehicle lab stood still from 16:00.
- **Root cause.** The lab stands between the bands; their next cells were built across its exit.
- **Fix.** `DOOR = true`: a free corridor is part of the choice of the site and its cells are closed; a unit 15 s on the pad makes cheap buildings in the way self-destruct.
- **Measure.** `[T2D] ... its way out` and the number of Banishers built (`unit_trades.py`): 3 (n4) -> 11 / 44 / 68 (n6, n7 both sides).

## 52. Raids starve the eco of constructors (2026-12-23, macro_runtime, CORE_v5_BANDS_VECH)

- **Problem.** Game n6 (025954) v CORE_v5_NEEDS, lost at 17:20: 5 band builders from 6:00 to 9:30 (won games: 15-23), 2-7.8k metal banked from 9:30 to 12:30, income flat at 350-450 from 10:00
  while the enemy went 380 -> 1071.
- **Root cause.** Con #8 was ordered at 6:20 into the starter lab, which the T2 lab ate at 6:26: the order was lost for 90 s.  The next ones went into one air lab (of up to six), where
  the raid answer (Shurikens and fighters "over cons") and our scout waves were put ahead of them every 2 s: 110 s for one con.  So a steady trickle of raiders switches our growth off.
- **Fix.** `LINE_CON_ANY`: the order goes to the T1 air lab with the shortest queue, that lab builds nothing else until the con starts, and an order whose lab is gone is given again at once.
- **Measure.** `[BND] status` "N band builders" per minute; `[LN] con #N queued` -> `out` times; `[BND] ... 90 s old: given up`.  eco_sim cannot show it (no raids).

## 53. Our own splash kills our own army, and nothing counted it (2026-12-23, measuring; not fixed)

- **Problem.** Pounders landed the last shot on 38.0k and 34.5k metal of our own units in games n3 and n4 (28k and 25k of it Brutes), Banishers on 5-15k a game; in n6 a Banisher
  shooting Gators in our base also destroyed four air lab frames.
- **Root cause.** Splash (Pounder 72 elmos, Banisher 65) fired into a melee.  The engine keeps a shot from passing through friends, not its splash from hitting them.
- **Measure.** `unit_trades.py` has "own units killed" and a net value.  Net kills per metal over six games: Banisher 2.5-4.9 (n3: 0.05), Pounder 0.4-1.8, Brute 0.13-0.68, Gator 0.24-1.2.
  It counts last shots only, so it says how large the leak may be, not how much damage was ours.
- **Tried, no gain (mirror n15).** skirmish `SAFE_FIRE` (pick targets away from our own units, else hold fire): 4.3k of own units killed per 41k of Banishers with it, 2.4k per 56k
  without.  134 targets picked, 13 shots held: it rarely has a better target.  Off.

## 54. Blind for six minutes, then nuked (2026-12-23, scout_wave + needs, CORE_v5_BANDS_VECH)

- **Problem.** Mirror n15: the enemy silo stood from 10:53, the loser saw it at 16:31 and was hit at 17:00: ~72k of kills for a 7.7k silo; its eco losses went 16k -> 90k in two minutes.
- **Root cause.** (a) Every scout wave flew the straight line to the enemy, through its fighters and army: 18 of 20 scouts died short of the base, 0% of it seen from 14:00 on.  (b) The rule
  "their base is not in view -> a mobile anti-nuke" began at 900 m/s; we would build a silo ourselves from 400.
- **Fix.** scout_wave `ROUTE`: the wave goes round by the side with the fewest scouts shot down lately and the least known anti-air.  needs `ANTINUKE.BLIND1`: one Savior (1250 metal) from
  400 m/s and 10:00 while blind; `HOLD_S`: a lower want counts after 60 s (it flapped 2 / 0 / 2).
- **Measure.** `[EM]` "base seen in 180 s" per minute; `[WAVE] way` and "N of M lost"; share of `[DTHL] WAVE:air` rows short of the base (x < 7200 from the left spawn): n9 15/26, n13 19/31,
  n14 6/29, n15 18/20.  After: n17 0/8, n18 4/27, base in view 55-100% in n18.

## 55. Ahead in army, out-grown in eco (2026-12-23, band_t2 + needs, CORE_v5_BANDS_VECH)

- **Problem.** Game n14 v frozen NEEDS_1215: army 146k v 41k at 20:00, income 1,158 v 2,414.
- **Root cause.** The T2 pass opens areas from the metal nobody is spending; urgent orders (Banishers, Tzars) spend it outside the army share, so one area was at work for minutes.
- **Fix.** `BAND_T2.FLOOR` (areas by income), `SKIRMISH.RATE` (an allowance instead of a head count).
- **Measure.** Metal finished per class per 4 minutes for both sides, `[BT2] status` areas wanted / working.  Eco share 12-16 min: n14 16%, n16 ~30%; income at 20:00 1,158 -> 1,732.

## 56. A T2 lab job vanished and nobody noticed (2026-12-23, t2_direct, CORE_v5_BANDS_VECH)

- **Problem.** Game n17 v CORE_T1G, lost: no fusion and no moho all game, 17k metal banked at 10:00 and 25k from 12:00 to the end.
- **Root cause.** The T2 air lab was queued on con 30280 at 8:22; the spine took that con for a lab of its own at 8:43.  The job ended without a callback, t2_direct stayed "queued" and
  told the T2 pass "it is on its way" for 12 minutes.
- **Fix.** A watchdog: queued, nothing at the site, and the con dead or 75 s gone -> failed and given again.  Also `SKIRMISH.RATE` stands aside while metal piles up (it held Banishers to 20%
  of the income with a full bank).
- **Measure.** `[T2D] ... lost, its con ...`; the flag `metal_float` caught it (21 of 25 snapshots at the cap); first `coraca` built: 7:31-11:01 in n8-n16, never in n17.

## 57. Far ahead in army and still arming (2026-12-23, macro_runtime ECO_CUT, CORE_v5_BANDS_VECH)

- **Problem.** Game n18: army 48k v 15k at 14:00, 57% of the metal of 12:00-16:00 into army (theirs 29%), income at 20:00 1,089 v 2,958.
- **Root cause.** The share machine knows "attacked" and "covered" but not "far ahead"; the 45% cap of ECO_CUT leaves out the urgent orders on top.
- **Fix.** `ECO_CUT.AHEAD`: our army 3x the enemy ground army known, 25k at least, 40% of their base in view -> army share 25% at most.
- **Measure.** Known / true enemy army over eight games: we know 35-60% of it at most times, so 3x known is ~1.5x true.  `[ECOCUT] far ahead`; army share per 4 minutes of both sides.

## 58. The good unit's allowance paid for the bad one (2026-12-23, needs SKIRMISH, CORE_v5_BANDS_VECH)

- **Problem.** Game n20: 156k metal of Brutes (killed 0.25 per metal), 55k of Banishers (1.94).  Our splash landed the last shot on 88k of our own units, mostly those Brutes.
- **Root cause.** The army mix gives Banishers a share by how short they are of the number wanted.  `RATE` (#55) capped that number just above the number there, so the mix saw "nearly
  complete" and gave Brutes 85%.  Without it the target (income / 40) is also met by ~13:00, and all further army metal is Brutes again.
- **Fix.** The mix uses the number wanted before the allowance.  The target itself (income / 20) is on trial in mirror n22.
- **Measure.** `[NEED]` "shares:" per 30 s; metal per type and "own units killed" in `unit_trades.py`.

## 59. The second missile on the ruins of the first (2026-12-23, defense_crew, every bot with a silo)

- **Problem.** Mirror n21: both missiles of team 0 went to 9648,6064, cluster value 28,566 both times; none of the 116 buildings known there had been seen in between.
- **Root cause.** A building we know stays known until it is seen gone, and nothing flew over after the hit.
- **Fix.** What stood within 600 of our own hit counts as a target only once it is seen again after the impact.
- **Measure.** `[DC] nuke launched at`: the same place twice; `[REACT] the nuke at ...: N of M known, K seen since`.

## 60. 113k metal banked and one lab to spend it (2026-12-23, spine lab jobs + T2_DIRECT, CORE_v5_BANDS_VECH)

- **Problem.** Mirror n25: killed at ~16:00 with an income of 2,300 (the other side 950) and 16k of army.  6 Banishers built all game, 40-95 short from 11:30, metal bank 14k -> 113k.
- **Root cause.** One T2 vehicle lab.  A Banisher is 30 build time a metal, so 1,200 build power spends 40 m/s on them, whatever is banked; that lab also made the AA trucks and the Savior
  (54 s).  The spine planned 4-17 more, and its job waited 220 s without a builder: its three vehicle cons had died on the walk to the forward slot, the T1 vehicle labs had been
  eaten, and it ordered an air con every 30 s although no air con can place a coravp (only corcv, coracv, corch, corhacv, cormuskrat can).
- **Corrects an earlier reading of the same night:** the `labs` row's util is not the share of build power used.  It is measured against a lab that rolls out a unit every ~2 s, so 0.10 at
  1,200 build power is a lab working flat out.  "The T2 labs are metal-limited" was wrong for such labs: they are build-power-limited.
- **Fix.** t2_direct `WHEN` (one more lab by the line once 8 Banishers short with metal banked for 20 s, its con made by the standing T2 lab) and `REDO` (a lost lab is due again);
  slot_spine `CON_RESCUE` (a job 40 s without a builder asks any lab that makes a con able to place it; no air cons for what they cannot place).
- **Measure.** `[SLOT] job lab ... builders 0 [] conWanted true` past 90 s; the bank against `[NEED] skirmish short`; `[T2D] one more coravp`.  **Not shown to win games:** four mirrors with and without (n26-n29): 1-3.  The extra lab came at
  11:54-18:14, mostly on the side already behind.  In n29 it took 209 s: the same con was given the job three times and never built (now: a con that failed is not asked again, 40 s a try).
  Kept as a safety net; its worth is open.

## 61. The commander at 10% health, and nothing followed (2026-12-23, defense_crew NUKE_COM, CORE_v5_BANDS_VECH)

- **Problem.** Mirror n27, 16:25: the first missile aimed at the enemy commander left him at 10% of his health.  The next was launched at 19:30; by then he was back to 100%.  n26: down to 53%, 60% half a minute later.
- **Root cause.** 3,000 damage against 3,700 health, a missile about every three minutes, and he heals (or is repaired) in that time.  One missile at him is a missile half wasted.
- **Fix.** `NUKE_COM.PAIR` = 200 s: the first missile for him waits at most that long for a second, then both go, 20-30 s apart.  The price is a cluster shot (20-40k of buildings) about three minutes later.
- **Measure.** `[REACT] ... the missile waits for a second one`, then `[TRK] cmdr hp` of the other team.  Not yet seen in a game.

## 62. Constructors fed one by one to the enemy's fighters (2026-12-23, spine air cons, CORE_v5_BANDS_VECH)

- **Problem.** n30 v CORE_T1G_BLITZ (won on army 121k v 81k, income 944 v 2,330): 41 air cons lost to the enemy from 8:00 to 16:00, against 4-17 enemy fighters.  The T2 air lab was due at
  8:38 and stood at 14:35, its con dead three times.  n25's loser lost 90 in the same eight minutes, n29's 30; most other sides under 10.
- **Root cause.** A lost air con is ordered again ahead of everything in the spine's air labs, so ahead of the fighters that would have kept it alive.  30-46 fighters were wanted and
  4-11k metal banked; at no minute from 7:00 to 10:00 did one stand.
- **Fix.** `air_deny.lua` (macro `AIR_DENY`): 3 air cons lost in 90 s with enemy fighters known and too few of ours -> no new air con, fighters urgent (6, or 1.2 x theirs, 24 at most), for
  120 s at the longest, then 60 s of rest.
- **Measure.** Air cons lost per 4 minutes (over 10 = it is happening); `[DENY]` rows.  After: n33 (the same matchup) lost 8 air cons and the rule never fired, so it says nothing; in n34 it fired four times and did harm (#63).

## 63. A hold that waited for a fighter no lab could make (2026-12-23, air_deny + band_t2 + the spine's ground cons, CORE_v5_BANDS_VECH)

- **Problem.** n34 v CORE_T1G_CLOAK (won 77k v 65k army, 216k of theirs killed for 29k): 73 air cons lost, 72k metal banked (full) at 17:00 on 1,600 m/s with 44 army units, the spine at 6 labs
  while it planned 35; about 50 blocks opened from 12:37 on, 227-255 frames waiting for a builder, 4-8 minutes each.
- **Root causes, three in a row.**
  1. `air_deny` (#62) asked for `corveng`, the T1 fighter.  Only a T2 air lab stood (3,000 build power, a T2 fighter in 4 s).  Four holds of two minutes ended with 4 / 1 / 1 / 0 fighters of the
     19-24 wanted, and the held cons were the ones that build the T1 air lab.
  2. `band_t2` did not know the hold: the T2 air lab made a `coraca` every 10 s from 11:22 to 19:57 (about 48, 17k metal), each shot down.
  3. The one T1 vehicle lab, no nanos, was asked for a con every 20 s "ahead of the queue"; later orders went in front.  12:00-19:40: 4 cons, 22 Gators / scouts / Trappers / AA trucks.  Only a T1
     con places nanos (`coracv` can place a T2 lab and mohos, not a nano), so nothing else could stand in.
- **Fix.** The hold asks for the fighter a standing lab makes (none = no hold), lab_rules `deny-air` clears that lab's queue for it, a hold without 3 more fighters after 45 s ends and rests 180 s;
  band_t2 orders no air con during it; slot_spine `CON_ONLY`: 16+ frames waiting and too few builders for 20 s -> the T1 ground labs make cons and nothing else.
- **Measure.** Fighters at the end of a `[DENY]` hold; air cons lost per 4 minutes; bank at 17:00; `[UPG] air build: N frames waiting ... 0 stand`.  After (one game each): holds last 1-33 s instead of 120 and end with the fighters there; air cons lost before 16:00: n36 v BLITZ 13,
  n35 v CLOAK 26, n34 before the fix 47.  `CON_ONLY` never fired in either, so it is untested in a game.

## 64. 217k metal banked beside 242 idle nanos (2026-12-23, T2_DIRECT's extra labs, CORE_v5_BANDS_VECH)

- **Problem.** n35 v CORE_T1G_CLOAK, **lost** 63k v 90k army at 20:00 on equal income (killed 213k for 33k).  From 18:00 both banks were full; 217k metal at the end, 38 Banishers of the 100
  wanted; 135-242 of 291-415 nanos idle.  Third game with this picture (n25 113k, n34 72k).
- **Root cause.** Three T2 vehicle labs with 800-1,600 build power each took about 40k metal from 16:00 to 20:00.  The spine planned 21 more, but had no nanos of its own all game: its lab jobs
  waited up to seven minutes for them.  The nanos stand in the bands, where the T2 pass leaves them without work.  The two extra labs of #60 went up there 14 and 23 s after they were due; two was all the rule allowed.
- **Fix.** t2_direct `REPEAT` = 9: due again while 8+ units are short with metal banked, 20 s apart; the spot counts nanos no lab reaches yet, idle ones most.
- **Measure.** The bank at 20:00 against `[NEED] skirmish short`; `[GL] nanos ... idle` in a double float; `[T2D] one more coravp`.  After: n37 v CORE_T1G_CLOAK won 115k v 67k with at most 9k banked, but its spine had 24 labs, so
  only one extra lab was asked for: the repeat is unproven.  Whether the spine gets going at all is the bigger swing (6 labs in n34 and n35, 24-37 in n36 and n37).

## 65. The best weapon we have came at 18:00 (2026-12-23, defense_crew NANO_SITE, CORE_v5_BANDS_VECH)

- **Problem.** A missile destroys 58-260k of buildings (n33, n36, n37, n38) for a 7.7k silo, but the first launch came at 17:50-18:45.
- **Root cause.** The silo was ordered at 10:12-12:38 and stood at 14:50-15:45: 181,000 build work, on a spot near a lab picked without a look at the nanos.  The missile itself takes 3 minutes.
- **Fix.** Macro `NUKE.NANOS` = 20: the legal spot with the most finished nanos in reach, 240 clear of any lab, and up to 20 of them on the frame ahead of labs and eco.
- **Measure.** `[DC] silo N STANDS, S s after its frame`; the time of the first `nuke launched`.  eco_sim: 46-60 s after the frame, first missile about 13:30-14:00; income at 16:00 1,710 against 2,065 with no silo at
  all (3 seeds).  Real games: n41 132 and 186 s, n42 196 s, first launches 17:30-19:50: the nanos were on it but at LOW priority (BAR sets every new builder low) while the bank was empty.  Fix: the silo's
  helpers build at HIGH until it stands (eco_sim 32-52 s); n44: 104 s, first launch about 15:30.

## 66. A raid switched an old build plan back on (2026-12-23, LT_CFG.AIR_LAB, CORE_v5_BANDS_VECH)

- **Problem.** n35 v CORE_T1G_CLOAK, lost: the forward spine had 1-2 air cons and 3-6 labs all game, where the games that went well had 5-20 cons and 14-25 labs.  Eight of its lab frames stood without a builder from 8:16 to past 12:16.
- **Root cause.** The bot still carried the older bots' step "air lab on the line, then the nano-column block".  It never ran only because the bands leave no 3x2 gap in the line.  A raid made one: 6:07 `air lab: 2 nanos first`,
  7:10 the block starts, and from then on its `ncnano` job took 3-14 air cons and put up 80 nanos behind the line.  n38 and n39 did the same at 18:14 and 19:29.
- **Fix.** `AIR_LAB = false` in the bot's LT_CFG.  eco_sim: 43,357 orders in 16 minutes identical with and without it (nothing is destroyed there, so the step never ran).
- **Measure.** No `[LT] air lab:` row and no `[NCBP]` row for our side; `ncnano` absent from `[CB]`.  Checked on n33-n40: our side has them in n35, n38 T1 and n39 T0 only.  After: n42 v CORE_T1G_CLOAK (the opponent of n35) won 92k v 19k, no `air lab:` row, 10 labs at 10:30 and 21 at 19:30 (n35: 3-6).
- **It was already flagged.**  `nc_bp_overbuilt` (#21) was the FIRST weakness flag of n35 for our side; it was skipped because this bot "has no nano columns".  A flag about something the bot should not have is the strongest kind.
- n34 had the same few labs for another reason: its cons were shot down (#63).

## 67. Income flat for eight minutes once the bands are full (2026-12-23, BAND_T2.FULL, CORE_v5_BANDS_VECH)

- **Problem.** n44 v CORE_T1G_BLITZ (won, but by the nuke): our T1 mexes 285 at 14:00 and 286 at 16:30, income 719 -> 954 from 14:30 to 19:30; theirs 206 -> 743 mexes and 452 -> 2,043.  Same shape in n36 and n42.
- **Root cause.** The bands reach their share of the unit cap at 12:00-13:30; after that the T2 pass is the only growth, and it asked for one area per 250 m/s behind an army that takes 75-85%: 1-3 areas at work, seven
  minutes each, 0-1 finished by 19:00 in n36, n42 and n44 with 20-90 band nanos idle.  (n43, far ahead, finished 5.)
- **Fix.** `FULL = { FRAC = 0.25, PER = 100, HIGH = true }`: with under a quarter of the band cells free, one area per 100 m/s, its nanos at HIGH builder priority; `FLOOR.PER` 250 -> 150.
- **Measure.** `[BT2] status ... done N`, `the bands are FULL`; mexes and income between 12:00 and 18:00.  eco_sim, 3 seeds: income at 20:00 2,891 [2,809-3,185] -> 5,254 [4,119-5,353]; army metal by 16:00 153k -> 113k, by 20:00
  335k -> 346k.  Real game n46 v BLITZ (won, 93k v 41k): **did not work**: income 497 -> 575 from 12:00 to 20:00, no area
  finished, because energy was empty (#68).  Risk: 13:00-16:00.
  Real game n47 v CLOAK (won, 94k v 37k at 18:00): **worked**: 11 areas done by 18:57, income 675 at 12:00 -> 1,807 at 18:00 (n42, same opponent, without it: 418 -> 634).

## 68. Energy empty for six minutes, 5-10k metal banked (2026-12-23, ENERGY_FIRST, CORE_v5_BANDS_VECH)

- **Problem.** n46: energy stalled 40-87% of each interval from 12:00 to 18:00; energy income = energy spent at 7-9k/s; metal bank 5-10k; three to five T2 areas open and none finished.
- **Root cause.** With the energy bank empty every builder is throttled alike, also the ones on the fusions and wind that would end it.  The old ENERGY_PRIORITY ran only in the nano-column block.
  This was seen before (questions #124) and put aside because eco_sim said it cost nothing: the simulator recovers from it by itself, the engine does not.
- **Fix.** macro `ENERGY_FIRST` { ON 0.1, OFF 0.35, N 20 }: while energy is under 10% of storage (until 35%) nanos on power plants build HIGH and up to 20 nanos in reach go onto each unfinished fusion.
- **Measure.** `stall_e` with metal banked, 12:00-18:00; `[EF]` rows.  eco_sim: income unchanged, army metal by 16:00 113k -> 130k.  Real games: being measured (n48).
- **Also n47, and `stall_e` said 0.00 there.**  Energy stood at 6-9% of storage from 13:00 to 18:00 with energy spent = energy income (11-31k/s) and 52k metal banked.
  The tracker counts a stall only under 2% of storage.  Better sign: energy under 15% of storage while the metal bank GROWS (`[GL]` rows).  The bot spent 14-19 energy per metal and earned about 13 per metal.
- **After (n48 v BLITZ slot 1, the matchup of n46).**  Won 132k v 60k; income 628 at 12:00 -> 1,501 at 18:00 -> 2,278 at 20:00 (n46: 497 -> 533 -> 575).  Energy still sat at 5-10% of storage from 15:00 on, so it is eased, not solved:
  `BAND_T2.E_DRY` { FRAC 0.15, K 0.5, FUS 4 } (more fusions per area while dry) is on from n49.  eco_sim, 4 seeds, 10:00-19:00: rows under 15% energy 62% -> 33%, metal bank at 18:00 55k -> 28k, income and army metal about the same.

## 69. Banishers overkill (2026-12-23, SKIRMISH.SHARE, CORE_v5_BANDS_VECH)

- **Problem.** The user's replay: 10 of 18 Banisher missiles went at a Brute already doomed by missiles in the air.
- **Root cause.** The bot left targeting to the engine; units next to each other choose the same target, and a slow missile with a long reload makes each double hit cost 7.5 s of fire.
- **Fix.** `bar_framework/shot_share.lua`, on through unit_runtime `SKIRMISH = { SHARE = true }`.  Arena numbers: questions.md 130.
- **Measure.** `[SKR] fire sharing: N missiles so far, M of them at a tank already doomed`.  Replay without it: 10 of 18 v Brutes.  Real games: n51 v BLITZ 227 of 1,151 (20%) by 18:09, Banishers killed 4.85 per metal (n49: 3.67); n50 47% by 19:44, when 106 Banishers had almost nothing left to shoot at.

## 70. A lab built in another lab's way out (2026-12-23, n49, t2_direct)

- **Problem.** The T2 vehicle lab made nothing from ~12:15 to the end of the game (lost on points).
- **Root cause.** `Spot` checked a new lab's own door, never the door of the labs that stand.  The T2 air lab, which needs no door, went up 192 in front of it.
- **Fix.** `Spot` refuses ground in the way out of any lab with a door.
- **Measure.** `[T2D] ... unit N cannot leave the <lab>`: 23 rows in n49, 0 in n47 / n48.  The row now names what is too dear to remove.

## 71. Dead enemies counted for five minutes (2026-12-23, enemy_intel VANISH)

- **Problem.** n50: known enemy army 41k at 18:00, true 22k; 29k v 6k at 20:00.  Everything that asks "are we ahead" answered no.
- **Root cause.** UnitDestroyed for an enemy reaches the widget only in line of sight; kills on radar were never taken out of memory.
- **Measure.** `[EM] N:00 known (k): army` against the other team's `[TRK] army mv` at the same minute; `[EM] ... written off so far`.  After: being measured (n52, n53).

## 72. Our own Banishers missing from our army value (2026-12-23, unit_runtime, n52)

- **Problem.** `[REACT] the ground is WON: our army 39878` at 20:01 with 90 Banishers alive; the engine's own count was 164k.  The bot believed it was behind or level all game.
- **Root cause.** SKIRMISH (and HOLDERS) take their units before they reach `combatUnits`, which `mb.armyValue` / `mb.armyGround` sum.  Every comparison with the enemy's army was too low: the "won" test, the Banisher rate (RATE_BEHIND), the army share.
- **Fix.** Both modules' units are added to the sums.
- **Measure.** `our army` in the `[REACT] the ground is` row against `[TRK] army mv` at the same minute.  After: from n55 (n54 started before the fix).
- **#71 after:** known 27.7k v 32.9k real at 18:00, 13.5k v 13.2k at 20:00 (n50: 41k v 22k, 29k v 6k).


## 73. The T2 air lab is lost and nobody hurries to replace it (2026-12-23, n53, t2_direct)

- **Problem.** Gators killed the only T2 air lab and its con at 11:55.  The next T2 con came at 17:10; no T2 area was finished all game while the enemy built about 95 mohos.  Income 880 v 1,943 at 18:09.
- **Root cause.** T2_DIRECT's REDO (due again 20 s after a loss) was set for the T2 vehicle lab only.  The air lab fell back to the spine's queue, behind its other jobs.
- **Fix.** `REDO = 20` on the coraap entry; for those 20 s T2DirectLab answers "way", so the spine does not start its own.
- **Measure.** `[T2D] the coraap is lost` to the next `[STATS] built ... coraca`.  eco_sim with the lab and all T2 cons killed at 12:00: the first con again after 48 s and 100 s (2 seeds); n53: 5 min 15 s.

## 74. Air cons shot down because fighters were only asked for afterwards (2026-12-23, n50-n54, needs FIGS.SKY)

- **Problem.** 26-40 T1 air cons lost a game in four of five games (2 in n51, the one where we had as many fighters early).  n54: 21 from 8:00 to 11:00, the bands' crew 20 -> 10, and 18 again only at 16:00; the enemy had 60-144 cons.
- **Root cause.** The fighter need counted the enemy's air-to-ground units only.  339 metal of enemy fighters were known at 7:00 and 791 at 8:00 with none of ours; air_deny (#62) acts after three losses.  The deaths have no attacker in either side's log (probably: a shot-down aircraft falls first and the engine then names nobody; not proven), so no report blamed the fighters.
- **Fix.** `FIGS.SKY = { K = 1.2, MAX_S = 10 }`: fighters worth 1.2 x their known fighters, at most 10 s of income, urgent while under 70% of that.
- **Measure.** Air cons destroyed per game without an attacker, by minute, next to fighters alive on both sides.  After: from n56.

## 75. The Tigers' group is taken apart by the defence (2026-12-23, n54 / n55, defence/army Pool)

- **Problem.** n55: 13 Tigers launched at 15:44, 0 in the group 5 s later, none lost.  Again with 12 at 15:53.  n54: 54 Tigers built, no group at all, 25 lost to units on defence duty.
- **Root cause.** area_defence borrows every unit within 1500 of our eco, raid groups included (GROUP_NEAR_R), and the big group forms there.  And "launch held" (a threat at home not covered) empties the list of free units, the Tigers' too.
- **Fix.** click_army `IsBig`: never in the defence's pool; the big group forms and leaves under a hold.
- **Measure.** `[CK] BIG group #N` rows against the `group #N end` row: seconds out, units lost.  After: from n56.

## 76. Fusions into a full energy bank (2026-12-23, n54, band_t2 REORDER)

- **Problem.** Energy 99% of storage and 115-150 metal banked from 13:00 to 15:30, while three areas built the fusions planned at 11:42 in an energy stall: 18k metal of fusions and 4 mohos in four minutes.
- **Root cause.** An area's plan is made once, for the need at that minute.
- **Fix.** `REORDER = { E = 0.7, M_S = 3, HOLD_S = 20 }`: the fusions not begun go behind the mohos, and back in front when energy is short.
- **Measure.** `[BT2] energy full, metal short` rows; fusion v moho metal by four minutes while the energy bank is over 90%.  eco_sim: 16:00 2256 -> 2272 (3 against 4 seeds: no difference shown); the stall has not been reproduced there.


## 77. Our Banishers shoot our own tanks (2026-12-23, n47-n55, shot_share OWN)

- **Problem.** 9-33k metal of our own army a game killed by our own Banishers; n55: 32.6k, 23 of 101 Tigers lost in the fight and more than any single enemy unit but the Gators.
- **Root cause.** The missile (read from BAR's own unit file) does 1,000 damage in a blast of 65 radius, 500 at its edge, to friends too.  The choice of target counted the enemies in the blast only; our tanks stand among them.
- **Fix.** shot_share `OWN = 2`: our own health in the blast counts twice against a target; every shot a loss -> hold fire.
- **Measure.** `unit_trades.py` column "own units killed", row corban; `[SKR] fire sharing ... N times held`.  Arena, 16 matched fights with Tigers or Brutes in front: value kept minus theirs 0.765 -> 0.814 (Tigers alone 0.82 -> 0.90).  An earlier rule (SAFE_FIRE, #54) showed no gain in one mirror.  In a real game: from n57.


### 76, after game n56: the switch back never came
- Energy stood at 12% of storage from 11:00 to 15:58 with 5k -> 21k metal banked, and the fusions stayed behind the mohos all that time (the switch to the back had come at 9:12). Income 540 -> 650 in those five minutes, theirs 500 -> 1,480.
- **Cause.** "Energy short" asked for 20 unbroken seconds under 15%; the bank flickered over it and each time the count started again.
- **Fix.** Short = under 15% most of the last minute, or under 40% while metal piles up (twice M_S of income); 5 s instead of 20; in between the count is left alone. eco_sim 4 seeds 16:00: 2,333 (2,256-2,366 before), switches both ways in 3 of 4 seeds.
- **Measure.** `[BT2] energy full / energy short` rows against `[TRK] eco` metal and energy.

## 78. A 14-20k Tiger group walks five minutes for a mex (2026-12-23, n56, click_army BIG.CLUMP)

- **Problem.** The ground was won at 11:29 and our army was 2-3 times theirs, yet their income tripled between 12:00 and 16:00. Two groups of 12-24 Tigers were out from 12:15 on.
- **Root cause.** They used the fast raiders' target rules: the single building worth most by its distance from the enemy labs (mexes worth 57), reached by a run of 5-8k elmos round the side; and an "open" commander beats everything, so 35 Tigers went through the base at one whose health never moved (15 lost in 40 s).
- **Fix.** `BIG.CLUMP`: a big group goes for the cluster of buildings worth most over its distance, straight there with the steering round armies on, needs 1.5 x the defence instead of 2 x, and takes the commander only within 1,800.
- **Measure.** `[CK]` rows: time between `BIG group goes out` and the first `SWEEP`, value per target; `unit_trades.py` correap. Before: 0.58 killed per metal (n56), 0.49 (n55). After: from n58.

- **After (n58, same matchup and slot as n56):** the first group was in their base 102 s after it left (n56: none in five minutes), 385 kills by 16:30, commander killed 16:51, 2.8k of Tigers lost to the enemy (n56: 55.9k).  One game; n59 / n60 repeat it v NEEDS and from the other slot.


## 79. One T2 area for seven minutes (2026-12-23, n57, BAND_T2.FLOOR)

- **Problem.** Income 242 at 9:00, 366 at 13:00, 606 at 16:00; the enemy (BLITZ) 310, 829, 1,444. In n58, with 4 T2 cons by 11:00, ours went 467 -> 1,164 from 11:00 to 13:00.
- **Root cause.** The number of T2 areas (and so T2 cons) follows the metal the army leaves; the army took 60-70% of the metal finished from 10:00 to 13:00, so one area was wanted. The floor under it began at 400 income, which came at 13:30: the rule meant to help a slow eco waited for the eco to be fast.
- **Fix.** `FLOOR = { FROM = 250, PER = 125 }`. eco_sim 6 seeds: 16:00 2,430 -> 2,453 (no difference: the sim's army never presses).
- **Measure.** `[BT2] status` "T2 cons N, areas wanted N" at 10:00-14:00, and income at 13:00. After: from n61.


## 80. Air cons fed to fighters over our own base (2026-12-23, n59, line_crew BANDS AA.LOSS)

- **Problem.** 25 T1 air cons shot down from 9:00 to 12:00 (8 a minute), the bands stood still, income 279 -> 245 -> 294; 25-40 air cons lost in n50, n52-n54 too.
- **Root cause.** They built 176 fighters from 9:00 to 13:00 (floor-fighter orders in up to nine air labs), we about 20. Our count of their fighters comes from sightings (791-1,243 metal known, really 5,000 and more), our two or three air labs could not follow even that, and the ground AA was a fixed 6 Thistles 1,100 apart.
- **Fix.** `AA.LOSS = { WINDOW_S = 180, R = 1200, MAX = 18, GAP = 450 }`: every air con shot down near a builder in the last 3 minutes allows one Thistle more, 450 apart. A Thistle costs 92 metal, a T1 fighter has 156 health and cannot hit it. eco_sim with an air con killed every 8 s from 9:00: 12 more Thistles by 11:30-12:30, income as before.
- **Measure.** `[BND] Thistle #N ... (k air cons shot down near)`; air cons lost per minute (`flat.py`). After: from n62.

## 81. Our own missile ended the game (2026-12-23, n59, shot_share OWN)

- **Problem.** Commander killed at 15:23 by one of our Banishers.
- **Root cause.** With `OWN` our commander counted as its metal x the share of health lost, like any tank; a crowd of enemies round it outweighed that.
- **Fix.** A target with our commander in the blast is never shot at.
- **Measure.** `[TRK] event commander_lost killer=corban by_team=<own>`.


## 82. A nuke eight minutes after it was paid for (2026-12-23, n55-n60, nano_broker PROJECT)

- **Problem.** Silo frame to standing: 70 s (n55), 84, 96, 142, 304 s (n60); a missile takes 3 minutes more, always. n60's first flew at 19:50 for a frame laid at 11:44. The nukes that fly do 35-190k each, the best trade we have.
- **Root cause.** 2-13 nanos worked on it where 12-20 were in reach: the claim gave way to nanos held for army labs or defence, and reach was measured to the silo's centre, not its edge.
- **Fix.** `NANO.BuildAll` at `PROJECT` priority (above army labs and defence, 20 nanos, edge reach). eco_sim (VIEW 0 so a silo is allowed): 40-48 s with 18.5-20 nanos on it, 3 seeds.
- **Measure.** `[DC] silo N STANDS, s after its frame (nanos on it on average, in reach)`; `nuke launched` time. After: from the first game with it (n63).

- **#79 after (n61, same matchup and slot as n57):** T2 cons 5 at 13:05 (n57: 1), income 650 / 1,083 / 1,135 at 14 / 15 / 16:00 (473 / 621 / 606).  Other fixes went in between too (energy switch, Tiger clusters), so not all of it is the floor.

- **#80 after (n62, same matchup and slot as n59):** 14 Thistles, 7 air cons lost from 9:00 to 19:00 (n59: 35 by 15:23), income 617 / 1,099 / 2,297 at 13 / 16 / 19:00.  Their fighters came later too (10 at 9:00, not 24), so part of it is the game.

- **#82 after (n63, same matchup and slot as n60):** silo stood 52 s after its frame with 19.9 nanos on it, first missile 16:25 (n60: 304 s, 19:50); two missiles, 212k killed for 7.7k.

## 83. Seven orders for the same Brutes (2026-12-23, n63, needs/guard.lua ECO_ALIVE)

- **Problem.** Brutes 0.25-0.7 killed per metal in every game n54-n63 and 20-58k a game into them, also after the ground is won. Income flat at 500-750 from 14:00 to 17:00 (n63).
- **Root cause.** Each threatened spot of the eco asks for up to 12 raiders built near, with `have = 0`: none counts the raiders alive or the other spots' orders (seven open at 15:01, 60 Brutes). Built, they join the contest group at the front and die there (117 of 120 lost).
- **Fix.** `ECO_ALIVE = { N = 24, WON = 12 }`: all eco needs together ask for that many less those alive.
- **Measure.** `[LabCtrl] lo-need:eco:` orders of corraid per game, corraid metal in `spend.py`, `unit_trades.py` corraid. After: from n65.


## 84. "Won" on half a picture (2026-12-23, n50-n64, enemy_model UNSEEN)

- **Problem.** WON is called at 11:30-13:50, fewer Banishers are ordered and 8 Tigers go out, and then income and front stand still for five minutes.
- **Root cause.** The enemy army known is 0.48 of the real one from 9:00 to 14:00 (90 minute marks of 15 games) and 0.70 from 15:00: what stands at home or behind the front is not seen. n63 at 13:00: 12k known, 27k real, 27k ours.
- **Tried.** An even opponent has built what we built less what we killed: x1.45 of the real army early, x3.0 late, never called a win. Not used.
- **Fix.** `UNSEEN`: known x 2 until 13:00, falling to x 1.4 at 16:00, for the lead only (WON, FINISH, ECO_CUT.AHEAD). On the 15 games: wrong calls (ours under 1.5 x the real army) 35 of 107 -> 5 of 58, real ones found 52 -> 46 of 54; the same on either half of the games.
- **Measure.** `known.py`, `est.py` (temp scripts: [EM] known against the other team's [TRK] army); the `[REACT] the ground is WON ... known, about` row.
- **Left open.** The factor says the scouting misses half the army at the time it matters most; better sight of what stands behind their front would replace it.

- **#83 after (n65):** 14k of Brutes in the game (n64: 72k).  Different opponents, so only the direction counts.

## 85. The missile that waited for a second one (2026-12-23, n39-n65, defense_crew NUKE_COM.PAIR)

- **Problem.** The first missile is held up to 200 s when the enemy commander's place is known; 110 s in n65 with a 49k cluster in reach.
- **Root cause.** Two missiles do kill a commander, but the second takes 180 s and he has moved or gone unseen by then. Eight games waited (n39, n43, n44, n47, n50, n51, n56, n65); no commander died to a missile in any.
- **Fix.** `NUKE_COM = { PAIR = 0 }`: a lone missile goes for the best cluster at once, two in stock go for him.
- **Measure.** Time from `[DC] silo N STANDS` to the first `nuke launched`: 180 s + a few is the floor. After: from n67.

## 86. Twenty builders for a growing field (2026-12-23, n61-n66, line_crew BANDS.BORROW / FRONTS)

- **Problem.** In five of six games we lead in income at 7:00 by 1.4-1.8x (n61: level). By 13:00 four of the six are behind, by 1.3-1.8x; only n62 and n66 stay ahead. Our mexes stand still from 11:00 to 13:00 (192 -> 215 in n64), theirs do not (232 -> 367).
- **What it costs.** n61, 9:00-13:30: they put ~28k into mexes and winds for +500 m/s, we put ~38k into eco (half of it fusions) for +235 m/s. While T1 cells are free a mex (50 metal, ~2.3 m/s) is far ahead of anything T2.
- **Root cause.** 16-22 band builders from 9:00 to 20:00: one con per lane, a lane's second front opens only with 6 columns of gap and 18 free cells, and the last 3 idle spine cons are never lent. In n64 17-28 spine cons stood idle. With the bank at zero each con stays and builds its cell alone, ~2 cells a minute.
- **Fix.** `BORROW KEEP 0`, `FRONTS MIN_GAP 4, MIN_CELLS 10`. eco_sim, 6 seeds: income 492 -> 599 at 10:00, 916 -> 1,090 at 12:00, 2,381 -> 2,914 at 16:00, army metal the same from 12:00 on but 1-4k less before.
- **Measure.** `[BND] status: N band builders`; mex count of both sides per minute (`ecomp.py`, temp script on [TRK] units). After: from n67.
- **Left open.** In a metal stall the band's nanos are at low priority next to the labs' nanos; the sim has no fights, so its mex count at 11:00 is about double the real one.

- **#85 after (n67, n68):** the missile left 180 s and 182 s after its silo stood.

- **#86 after (n67, n68, same matchups and slots as n65, n64):** income at 13:00 1,389 and 1,406 (400 and 575), mexes at 11:00 219 and 301 (131 and 192). The builders went from 16-19 to 24-25 at 8:00-9:00 but were 20-25 later, not the 28 or more expected: the gain comes from more of them early, not from more of them all game.

## 87. Fifty thousand banked and three labs (2026-12-23, n67 / n68, slot_spine T2_EARLY, band_t2 GROUND)

- **Problem.** 55k metal banked at 14:00 in both games with energy full; 54-74% of the build power used from 12:00 to 15:00.
- **Root cause 1.** The plan wanted 12-15 T2 vehicle labs at 14:13, 3 stood. A T2 job waited 57-223 s for its 8-12 ring nanos (4-5 of the 14-19 spine air cons wanted were alive); the lab itself took 23-33 s.
- **Root cause 2.** 14-23 T2 areas wanted, 5-9 worked, 50-70 band nanos idle. T2 air cons were shot down, then air_deny rightly stopped new ones, and nothing else can work an area.
- **Fix.** `T2_EARLY = 4`: while metal floats the lab goes up with 4 of its nanos (eco_sim, 6 seeds: prep 77 -> 25 s, income unchanged). `GROUND = { MAX = 8, INC = 700 }`: T2 vehicle cons work the areas while the air is denied (eco_sim, 3 seeds, a T2 air con killed every 10 s from 12:00 to 15:00: income at 16:00 1,343 -> 2,417).
- **Measure.** `bpuse2.py` (temp script: build time finished against build power owned); `[UPG] ... stands -- prep`; `[BT2] status` cons against areas wanted; bank per minute. After: from n69.
- **Left open.** eco_sim has no ground traffic: whether a vehicle con gets through the bands shows only in a real game (`[BT2] ground con N stands in area`).

## 88. Brutes into Banishers all game (2026-12-23, n70, needs.lua TRADE)

- **Problem.** Mirror n70: 75k and 69k of Brutes killed 6k and 3k; 54k and 47k of them were lost.  0.36-0.55 per metal in n66-n68.
- **Root cause.** `M.Pick` KEEP BUSY: a T1 lab that can make nothing in the wanted mix makes the best raider it can, a Brute, up to the army budget.  Nothing looks at how they trade.
- **Fix.** `TRADE = { MIN = 8000, RATIO = 0.25, HOLD_S = 90, HOLDERS = 4 }`: with 8k of T1 raiders lost lately (fading over 120 s) for under a quarter of that killed, and 4 Banishers alive, the labs stop making them for 90 s.  Located needs (a raid at home) still get them.
- **Measure.** `[REACT] ... T1 raiders trade badly` rows; `unit_trades.py` corraid metal and ratio.  After: from n71.
- **Also open (n70).** The side whose base was hit had four Saviors standing (built from 13:56 on), the other two; that one stopped its missile.  Not known if they were loaded: `[DC] anti-nuke N has its first missile` is new for that.

- **#87 after (n69):** one lab upgraded with a 2 s prep, but its spot waited 293 s in EAT, so prep was not the only wait.  Ground cons do get through: T2 cons were 10-19 for 9-24 areas wanted from 13:00 on.

## 89. Lending the last con (2026-12-23, n69, caused by #86's BORROW KEEP 0)

- **Problem.** n69 lost: 12 cons from 7:00 to 9:00, no air con before 9:25, up to 11 spine lab jobs with no builder.
- **Root cause.** With KEEP 0 the bands took the spine's one idle con at 6:59, 7:11, 8:05, 8:12 and 8:18, while the spine's air lab frames waited for a builder.  No air lab, no air cons, and so nothing for the line either.  The same lending shows in n68 and n70, less costly there.
- **Fix.** `PoolCount().waiting` (spine lab jobs without a builder); BandsBorrow lends only idle cons beyond those.  eco_sim, 6 seeds: income at 10:00 561 (KEEP 3: 478, KEEP 0 without it: 603), at 16:00 2,909 (2,592, 2,643); `builders 0` rows 9 -> 1.
- **Measure.** `[SLOT] job lab ... builders 0` rows; time of the first `corca`; cons at 9:00.  After: from n72.
- **Lesson.** The two wins with KEEP 0 (n67, n68) hid it: both had the air lab up before the lending began.

- **#88 after (n71, n72):** the pause never fired in either game, so it is still untested in a real game.
- **#89 after (n72):** first air con 6:08 (n69: 9:25).  `builders 0` rows still show (6 in n72; one vehicle lab frame stood without a builder from 8:11 to 10:11).

## 90. Rich, and dead with 28-41k metal in the bank (2026-12-23, n72, t2_direct PAR / BEHIND)

- **Problem.** n72 lost at 13:34 with 2.3x the enemy's income: our army was worth 9-13k, theirs 23-27k.
- **Root cause.** Too few labs (4-6).  The spine had 5 cons for its lab jobs.  The line's own T2 vehicle labs, up in under a minute with idle band nanos, were called only for 8 missing Banishers (4-6 were missing, because we knew of a third of their army), and one at a time.
- **Fix.** `WHEN.BEHIND = { K = 0.7, BANK = 1000 }`: a lab is also due while our army is worth under 0.7x the estimate of theirs.  `PAR = { N = 3, BANK_S = 12 }`: up to 3 at once while 12 s of income is banked.  eco_sim, 6 seeds: no change in income; with a made-up 30k enemy army, 7 labs stood by 16:00 over 3 seeds against 5, so the effect there is small.
- **Measure.** `[T2D] one more coravp ... our army N, theirs about M`; labs and bank at 12:00.  After: from n73.

## 91. The refund of an eaten lab read as income (2026-12-23, n71, t2_direct INC_HOLD_S)

- **Problem.** Mirror n71: level to 7:00, then income 212 v 333 at 8:00 and 4.4k banked.
- **Root cause (likely, one game).** Eating the T1 vehicle lab at 6:48 pushed the measured income from 209 to 376, over the 350 gate of the T2 air lab.  It was due at 6:52 instead of 7:30, and the first area (3 fusions, 13 nanos) started at 212 m/s while the other side added 40 mexes.
- **Fix.** `INC_HOLD_S = 15`: the income must hold that long.
- **Measure.** `[T2D] coraap due (income N ...)` against `metal_inc_avg` of the same half minute.  eco_sim shows no such peak (due at 7:30 in all 6 seeds), so only a real game tests it.  After: from n73 / n74.

## 92. "No silo seen" taken for "no silo" (2026-12-23, n71, needs.lua ANTINUKE.PART)

- **Problem.** Mirror n71: hit by a missile at 15:25 with no anti-nuke standing.  Our eco losses went from 3k at 14:00 to 112k at 16:00 (the missile and the ground attack after it).
- **Root cause.** Their silo stood from 12:18 and our model never listed it (silos 0 in every row to 16:00).  50-76% of their base was in view, above the 30% under which the need counts as blind, so the need was 0 while the cover plan asked for 1 to 5.
- **Fix.** `ANTINUKE.PART = { INC = 500, PER = 250, VIEW = 0.9, FROM = 10:00 }`: with under 90% of their base in view, one Savior from 500 m/s and one more per 250 m/s, at most the cover plan.  One costs 1,250 metal.  eco_sim (view forced to 60%, 3 seeds): 4-5 standing by 12:42-14:52, income unchanged.
- **Measure.** `[REACT] anti-nukes wanted N: no silo seen, but only V% ...`; Saviors standing in `[DC] cover plan` when a missile flies.  After: from n75.
- **Lesson.** What scouting has not seen is unknown, not absent; cheap cover for the unseen part, scaled by income.

- **#90 after (n73, n74):** neither game banked much before 16:00, so PAR never ran; in n74 one more T2 lab was called at 16:50 and stood 38 s later.  Still to be proven.
- **#91 after (n73, n74):** the T2 air lab was due at 8:20 and 7:40, not on the refund.
- **#88 after (n74):** the pause ran three times (12:53, 14:23, 17:41).  Our Brutes: 42k built, 0.29 per metal (n70: 0.04-0.08).

## 93. The only T2 air lab makes fighters while the T2 pass waits for constructors (2026-12-23, n73, t2_direct FIRST_KEEP)

- **Problem.** n73: 3 T2 air cons in 5 minutes (10:23-15:06), one alive from 11:17 to 17:17 with 2-4 areas wanted; one area done by 17:30.  10k in mohos against their 54k.
- **Root cause.** Metal was at 0 all game, and only the first T2 con gets high priority: afterwards the lab ran at 9-24% of its build power.  Fighters were also ordered ahead of the con in its queue, with 3-5 T1 air labs standing.
- **Fix.** `FIRST_KEEP = 8`: while areas wait for a con (`mb.bandConNeed`) and fewer than 8 T2 air cons stand, the lab keeps high priority and takes no other orders (off while the air is denied).  eco_sim, 6 seeds: income at 10 / 12 / 16:00 589 / 1,057 / 3,066 against 561 / 1,034 / 2,909.
- **Measure.** `[BT2] status`: T2 cons against areas wanted; `[TRK] labs` use of the coraap.  After: from n75.
- **Also open (n73).** From 11:19 to 11:43 the same con put down a fusion frame 13 times, and Brutes shot each one.

- **#92 after (n75, n76):** Saviors ordered from 11:01 and 10:05; loaded at the end: 4 of 4 and 6 of 6.  Neither enemy fired a missile, so the cover itself is untested.
- **#93 after (n75, n76):** T2 cons 4 at 11:54 and 5 at 12:07 (n73: 1), 22 at 19:54 in n75; areas done 11 and 33 (n73: 1).

## 94. The T2 pass took the nuke silo's constructor (2026-12-23, n73 / n75 / n76, caused by BAND_T2.GROUND)

- **Problem.** From the silo's con being ready to the silo's frame: 49 s in n74, but 6:00 in n75, 7:26 in n76, never in n73.  A missile takes 3 minutes more, and one missile decided n70, n74 and n75.
- **Root cause.** macro_runtime names the first T2 vehicle con "the silo's" and leaves it out of the con broker.  The line adopts ground cons it finds, and since GROUND the T2 pass takes any kind of con: it put the silo's con on an area (n75 at 9:06, n76 at 11:06), then reclaimed it for standing in that area.
- **Fix.** `CB.Reserve(id)`: a reserved con is never adopted by the broker, and the T2 pass sends it out of an area instead of eating it.  eco_sim, 4 seeds, their base shown as seen: silo standing at 10:24-11:30.
- **Measure.** Time from `T2 con N is the silo's` to `silo frame ... up`.  After: from n77.
- **Lesson.** A new consumer of a shared pool (kind "any") must be checked against everyone who relied on the old limit.

- **#94 after (n77, n78): not fixed by Reserve alone.**  The con was left alone, but the silo was ordered six times in each game and never started.  BAR's auto-repair widget keeps an idle con repairing; our order was appended behind that and dropped after 80 s.  Now `DC.OWN_CON`: the silo's con is always its builder, and the order replaces what it is doing.  eco_sim with a con that always repairs (4 seeds): standing at 10:26-10:56.  After: from n79.

- **#94 after (n79, n80):** all four sides got a silo; from the first order to standing it took 1:14, 1:24, 2:46 and 4:16.

## 95. Metal piles up because there is no energy to spend it with (2026-12-23, mirrors n79 / n80, band_t2 GROW)

- **Problem.** 40-140k metal banked from 17:00 on, the T2 vehicle labs at 4-38% of their build power, 140+ Tigers short.  Both sides of both mirrors, and n76.
- **Root cause.** Energy: the bank near empty at most full minutes from 16:00 to 19:00, the pull equal to the income.  The area rule compares energy with today's pull.  While that looked fine (1.2-1.4x), 5-6 areas in a row were planned with no fusion and 11-25 mohos each; the metal those bring costs energy to spend, and a minute later energy covered 0.75 of the pull.
- **Not the same as #90:** in n72 the energy bank was full (64-75k) while metal piled up, so there it was labs.
- **Fix.** `GROW = { K = 0.5 }`: the demand counts half of the energy it takes to spend the metal from the mohos planned and under way.  eco_sim, 6 seeds: metal spent by 18:00 990k v 969k, bank at 17:00 10k v 24k, income the same; K = 1 over-builds energy (bank 88-98% full at 14 / 17 / 18:00).
- **Measure.** Metal bank and energy bank at each full minute (`[TRK] eco` metal, energy / energy_cap).  `stall_e` misses it: it read 0.00 with the bank at 6-14% and the pull held to the income.  After: from n81 / n82.
- **Rule of thumb.** Metal banked and energy bank full = labs; metal banked and energy bank empty = fusions.

- **#95 after (n81, n82):** our bank 0-4k at each full minute from 13:00 to 17:00 (n79 / n80, our side: 0-41k), then 14k and 1k at 18:00; 73k at 19:00 in n81 and 60k at 20:00 in n82, so the very late float is still there.  The energy bank still dips to 7-22% at times.


## 96. A nuke silo counted as a defence of the whole map (2026-12-23, n83, enemy_intel STRAT_UNARMED)

- **Problem.** Game n83: 40 Tigers (27.6k metal) killed nothing and lost nothing.  Group #8 stood outside our base from 14:50 to 20:06 and every later Tiger group merged into it.
- **Root cause.** `enemy_intel` takes a building's longest weapon range as the ground it defends.  A silo's missile reaches 72,000, so once the silo is scouted every target has 8,871 x STATIC_W 2 = 17,742 of
  "defence in time" (click_army), and a group needs 1.5x (Tigers) or 2x (raiders) that.  contest and safe_route read the same range.  Not new: 15 of 38 holds in n74, 15 in n80, 12 in n83, 6 in n84 have exactly that number.
- **Fix.** `EI.STRAT_UNARMED`: a building with a stockpiled missile of range >= 10,000 is not armed (still a silo for the anti-nuke count).  On in VECH only.
- **Measure.** `grep -c "MASSES.*defence in time 17742"`; more general, a unit type with thousands of metal built and 0 killed and 0 lost in `unit_trades.py`.  After: n85 / n86.
- **Not fixed.** Other long holds are real armies: Tiger groups of n79, n81, n82 held 90-228 s for 29-123k of defence.  A hold that long is still the wait the user does not want.
- **After (n85, n86).** 0 silo holds on the fixed side in both games, 5 on the other side in n86.  Longest finished Tiger hold 36 s and 3 s.  Results split 1-1 (the west side won both), Tigers still trade 0.25 and 0.06: getting them out is not
  enough, see questions #139.

## 97. A front kept chasing a commander that had just died (2026-12-23, n77 / n84, contest.lua)

- **Problem.** `[LUAERR] unit/contest ... :76 bx (a nil value)` once, right after the enemy commander's death.
- **Root cause.** A front's state is held for MIN_S; "commander" was held with no commander known, and its branch measures the distance to him.
- **Fix.** That state is not held once EI.Commander() is empty.  **Measure:** the harness's existing "bot module(s) CRASHED" line.


## 98. The lab job went to a constructor that was busy (2026-12-23, n90-n96, t2_direct BUSY_S)

- **Problem.** T2 lab jobs lost to "its con is elsewhere": 4, 3, 2, 4 and 14 vehicle lab jobs in n90, n91, n92, n95, n96 (both sides).  In n95 one lab took from 17:10 to 19:18 while the bank went from 23k to 157k.
- **Root cause.** `Builder` took the nearest con by walking time and did not look whether it had a job.  "urgent" only interrupts line work: line_crew `preempt` is skipped in phase "job", so the lab waited behind that job until the 75 s ran out.
- **Fix.** `BUSY_S = 60` on VECH's T2 lab entries: a con with a job counts as 60 s further away.  Not covered: cons that stood still with the lab's own order (n95 17:50, order -285, speed 0).
- **Measure.** `grep -c "job lost"` in the log.  eco_sim (4 seeds) shows no difference, as it hardly loses such jobs.  After: n97 / n98.


## 99. No attack between the opening and about 14:00 (2026-12-23, user; early_pair PLAYS)

- **Problem.** The army stands at home from about 8:00 to 14:00; the enemy techs for free.
- **Root cause.** `HOLD_COVER = "near"` (unit_runtime holdHome) stops every raid launch while any threat near our eco is uncovered, and in a real game there nearly always is one.  No module owned "the next attack".
- **Fix.** early_pair `PLAYS`, see questions #142.  Found on the way in eco_sim: units ordered for a play were taken by the contest front as they came out (plays dropped with 0 at home), so a play may draw its own units (LabOrders origin) from there.
- **Measure.** Kills on the enemy's half per 30 s window and the longest quiet spell between 5:00 and 15:00.  Before (slot 0 / slot 1): n92 270 / 30 s, n93b 270 / 60, n95 360 / 60, n96 330 / 30, n89 90 / 120, n91 60 / 90.  Slot 0 is the quiet side in four of the six mirrors.  After: b1, p1.
- **After (b1, p1).**  Longest quiet spell 30 s in slot 0 in both (180 s for b1's slot 1).  Not proof that the plays did it: p1 played CLOAK, the before games were mirrors, and b1's slot 0 had +25% income.
- **Second fault, same day.**  First play dropped in b1 (both sides) and p1, most others 36-61 s late, and "round" at once on some.  The squad waited for its full worth, a miss threw the play away, and the draft took the raiders nearest the enemy, so there was no way round left to walk.  Now: leaves on time with 40% of the worth, never dropped, drafted nearest to the way round.  eco_sim (4 seeds): plays 2-4 are 0-23 s late, the way round takes 31-57 s; play 1 still leaves ~6:40 with 4 Gators (one T1 lab at 5:00).  In a real game: s2.

## 100. The strategic pad stood on the raid lane and made the wrong unit (2026-12-23, s1 / s2; line_transition/strat_bp.lua)

- **Problem.** s2: the pad's lab and most of its nanos lost 24 s after the lab stood.  s1: 200 Tigers killed 0.55 of their cost against Brutes.
- **Root cause.** Site scored plain distance, only forward ground cost more, so ground beside the base (outside the walls) won.  The play's unit was fixed and did not look at `groundLead`.
- **Fix.** `SIDE`, no rebuilding with enemies near, a lost pad moves; `FIRST` on a play.
- **Measure.** `[SBP] ... is lost` rows; `unit_trades.py` kills per metal for correap / corban.  Before: s2 1 lab lost at 11:04, Tigers 0.55 / 0.33.  After: s3, s4.

## 101. A local function called above its definition crashed another bot's macro (2026-12-23, e3; line_transition/con_lab.lua)

- **Problem.** CORE_v5_NEEDS lost its whole line_transition from 7:15 on; the game looked like a clean win for the other side.
- **Root cause.** `ReleaseHelpers` is a `local function` defined 20 lines below its first use, so that use read a nil global.  It only runs when a helper's
  building ends or times out.  `nano_cols/fronts.lua` had the same fault (`Income`).
- **Fix.** Both names are declared at the top of Install.
- **Measure.** `tests/check_lua_unbound.py` now also lists calls above the local definition (all framework modules and the bots' controllers).  Before: 2, after: 0.
  In a game the existing "bot module(s) CRASHED" line flags it: read it before counting a win.

## 102. War spending ran past the army share (2026-12-23, c1; lab_rules WAR_BUDGET)

- **Problem.** Share 25-45%, real war spending about 80% from 12:00 to 16:00; income 342 -> 457 m/s while the enemy went 521 -> 1,194.
- **Root cause.** Only the labs' own picks were charged.  The strategic pad (20% of income), the silo and static guns were each sized alone and stacked on top.
- **Fix.** `WAR_BUDGET`: one bucket for all of them from 8:00, at most 40 s of income in debt.
- **Measure.** `[WARB]` rows, and metal finished by class per 2 minutes from the `[STATS] built` rows.  Before: 23k eco finished 8:00-14:00 (c1).  After: 110k (c2, same opponent and side).
- **Not proven to be this fix.**  In c2 the bucket was nearly always full (5-13k), so it hardly held a lab back.  The eco play taken at 10:20 (areas at work 2 -> 9 by 12:50) is the likelier cause.  c1 had 11 areas ready at 12:34 and was not offered it; not explained (`airDeny` was logged on only at 12:40, six seconds later).

## 103. The enemy army estimate did not know when it was blind (2026-12-23, e4; enemy_model UNSEEN.FIT, strat_bp eco play)

- **Problem.** Lost at 12:24 with 13k metal banked and more income: army 9.9k against 26.8k, believed 7.9k.
- **Root cause.** armyEst was known x 2 whatever part of their base was in view.  The eco play's guard read `groundLead`, which is 1 unless the ground is won.
- **Fix.** armyEst from known and view (fit over 110 games); the eco play compares armyValue with armyEst.
- **Measure.** `[EM] ... army about X` against the other side's `[TRK] army mv`.  Error of ln(ratio): 0.38 before, 0.29 after (held-out games).  e4 at 12:00: 7.9k known, 24k now, 26.8k real.

## 104. The bomber wave bombed a lab, past 9k of fighters (2026-12-23, c2; bomb_wave.lua)

- **Problem.** The first waves that flew: 13 Hailstorms (4,000 metal) lost, no kill recorded.
- **Root cause.** Buildings worth under 200 were no targets, so winds (all of the enemy's energy then) never counted; the go rule counted ground AA only.
- **Fix.** Small buildings count by 200-wide cells of up to 6, one bomber each; the enemy's known fighters over ours are a loss no waiting time overrides.
- **Measure.** `[BW]` rows (targets named) and corhurc in `unit_trades.py`.  Before: 13 made, 0 killed.  After: t1 if the play comes up.

## #105 The Blitz opponent had no Blitz (2026-12-23, found by the user watching a replay)
- **Problem:** 18 games against `CORE_T1G_BLITZ` (n30-n76, s4, f1, t1, e2, r2, flood1) ran without `tweakdefs/corvp_blitz.lua`, so its vehicle plants could not build `armflash`.
  It played Brutes + Shurikens.  Nothing those games say about Blitz holds; as games against a T1 Brute / Shuriken bot they stand.
- **Root cause:** the tweak was an environment variable the caller had to set; the bot's header said so, nothing checked it.
- **Measure / fix:** `bot_testing.add_bot_tweakdefs`: a bot whose macro_controller.lua says `Needs METALBOT_TWEAKDEFS=<file>` gets it, and the run prints a `Tweakdefs :` line.
- **Before -> after:** 0 Blitzes built in r2 / e2 / flood1 -> 81 by ~8:30 in blitz1.

## #106 Army priority without a cap starves the eco (2026-12-23, games plan2 / plan2n)
- **Problem:** two losses with income flat at 340-400 from 10:00 to 14:00, 4-6k metal banked and energy near empty.
- **Root cause:** match_first `T2_ARMY = true` gave the T2 lab's units every nano in reach at HIGH builder priority with no limit; nothing compared the army with the metal made, or saw that energy was short.
- **Fix:** `T2_ARMY = { SHARE, E_MIN, BANK_S }`: first only under SHARE of the metal made, and not while energy is low with metal banked.
- **Measure:** a `[MF] T2 army: N in army since the pack of M metal made (P%)` row each minute.  Low energy alone is no signal, this bot always runs near empty; low energy WITH metal banked is.
- **Before -> after:** share at 8:00-12:00 43-45% -> sim 21-34%; real games: see questions.md #173.

### #107 Band nanos starve in a metal stall (2026-12-24)
- **Problem (user):** eco stalled in T1 "for no reason in one of the games".  **Root cause:** new builders are LOW priority; labs take the metal first, so the bands stop growing exactly when metal is short.
- **Measure:** eco_sim `compare` income at 10:00 (6 seeds): 383 -> 481.  In games: `[BH]` rows (nanos HIGH, seconds off).

### #108 Shurikens pile onto one stunned unit (2026-12-24)
- **Problem (user):** 16 Shurikens held 1 unit.  **Root cause:** `stun_wing.lua` Wave dealt spares round-robin onto whatever was left.  **Measure:** `[WING] pack N: a stay on b units (c stunned), d move on`.

### #109 Bomber stop micro fails on a late order (2026-12-24)
- **Problem (user):** the stop micro goes wrong sometimes.  **Root cause:** no margin for an order-delay spike.  **Measure:** arena `bsweep` (share of passes whose bombs pile up): 84% -> 93% at a jumpy delay, 183/184 -> 139/139 at a normal one.

### #110 Units boxed in behind a new lab (2026-12-24)
- **Problem (user):** 17 units (1.4k metal, ~10% of the army) stuck in the T1 lab behind the T2 lab, game chase1.  **Root cause:** `t2_direct.lua` Spot kept only its own labs' doors open, not the opening lab's.
- **Measure:** the tracker had it all along (`stuck_units`, `stuck_top`), nothing read it.  `find_weakness.py` `units_boxed_in`: 3+ units stuck in 3 rows running.  Of the 14 newest VECH games it fires on
  chase1 (10:00-15:00, up to 14) and on one opponent (14 Blitzes), on nothing else.  **Before -> after:** see questions.md #190.

### #111 The strategic pad's lab filled with fighters (2026-12-24)
- **Problem:** the T1 bomber play made 5 of 30 (fix1) and 4 of 30 (con1n) bombers in 140 s.  **Root cause:** `TileLabHold` is a soft hold; `deny-air` (mode flush) does not ask it, cleared the queue and refilled it.
- **Measure:** `[SBP] play N is over: made of asked`, there all along.  **Before -> after:** 5 / 30, 4 / 30 -> see questions.md #191.

### #112 The main front stands at home on wreck fields (2026-12-24)
- **Problem (user):** "it just loses the plot a little bit in the mid game".  **Root cause:** `contest.lua` wreck targets had no lower limit on how far forward they lie.
- **Measure:** `[CONTEST]` rows' target place; a script over the log (share of the front's value in our quarter of the map, by minute).  fix1 12:00-15:00: 51 -> 90 Brutes there.  **After:** see questions.md #192.

### #113 A bombing wave planned from the wrong place, landing after one drop (2026-12-24)
- **Problem (user):** "the bombers land and try and fly out of the enemy base to pass again", no fighters with them.  **Root cause:** `spPos` returns x, y, z and the way was planned from (x, y); nothing chose a second
  target; idle bombers land; fighters started after the bombers and from elsewhere.
- **Measure:** `[BW] off: N of M in line after S s`, `[BW] ... fighters with it, N within 1500`, `[BW] wave over: ... drops`.  **Before:** 0-26 of 30 in line, 0 fighters, one drop each.  **After:** see questions.md #205.

### #114 Two rules, one spot: radar built in a lab's door and blown up again (2026-12-24)
- **Problem (user):** "killed 2 cons for no reason".  **Root cause:** forward_crew placed by TestBuildOrder only; DoorWatch self-destructed without looking who stood beside it.
- **Measure:** `[T2D] unit N cannot leave the L: K buildings ... (names)`; a script lists our own deaths with no attacker within 8 s of it.  ow1n: 3 in 40 s, 3 cons lost.  **After:** see questions.md #206.

### #115 Fifty times the army and nothing in range of their base (2026-12-24)
- **Problem (user):** "15k av to 1.8k av ... How does it not win".  **Root cause:** the group's targets were moving constructors, air ones included; labs / commander had weight 0; nano and commander circles shut at any odds;
  one enemy in sight stopped the whole group.
- **Measure:** the group's seconds by mode from its `[EP] body` rows, and army value of ours within 450 of their buildings against the army ratio, minute by minute (scripts over `[SNAP]`).  **Before:** ow1n 10:00-14:00:
  19 of 240 s raiding; 0.1k of 21.3k in range at 10:00.  **After:** see questions.md #208.
### #116 The army that was not counted (2026-12-24)
- **Problem (user):** "It pull back army units when the enemy had zero army units"; rez bots stayed at home.  **Root cause:** the Gator group is not click_army's, so `mb.armyGround` read 0: the share machine sat in `attack` /
  `prepare` (80% army), area defence called everything home, rez bots saw no front.
- **Measure:** `[INC]` rows (what heads our way v our ground army), `[PULL]` (unit-seconds toward home with nothing known near), seconds per share node.  **Before -> after:** metal made by 10:00 against Blitz 70.8k -> 84.4k.

### #117 A game known before it was seen: the enemy's start point (2026-12-24)
- **Problem (user):** "It seems to send the scouts to where the enemy spawned even when it should not know that".  **Root cause:** `map_model` read `GetTeamStartPosition` of the enemy; harness games give the exact point.
- **Measure:** `[MM] ... foe x,z (start_box | start_pos | sighted)`: `start_pos` must never show in a game.  **Before -> after:** start_pos -> start_box, sighted at 3:06.

### #118 Winning fights walked out of (2026-12-24)
- **Problem (user):** "it just needs to kill the enemy, with it".  **Root cause:** a dive was given up under 1.8 to one, a fight is taken at 1.2.
- **Measure:** the odds in `[EP] body's dive is over: ours A, B known` rows.  **Before:** 29 of 45 ends at 1.5-1.8 to one.  **After:** see questions.md #214.

### #119 Small air paid in energy (2026-12-24)
- **Problem:** three losses on points with income half of the wins'.  **Root cause:** the second air lab had no limit but its metal (questions.md #229).
- **Measure:** tracker `stall_e` + `energy_inc_avg` at 10:00, and energy per unit type from the [STATS] rows (`energy` in unit_catalog.json).  **Before:** stall_e 0.53-1.00, 2.9-3.8k e/s.  **After:** see questions.md #229.

### #120 The pile at the back (2026-12-24)
- **Problem (user):** "units pilling up at the back that can't do much".  **Root cause:** every unit was sent to its range from one target (early_pair FightStep).
- **Measure:** tracker `fire_duty` / `shoot_frac`; arena controls `pile` / `line` (combat_arena/skirm.lua).  **Before -> after (arena, 30 units):** 0.45-0.72 -> 0.58-0.84; real games see questions.md #228.  Real games 8:00-10:00: 0.33-0.49 -> 0.51-0.72 (4 games).

### #121 The builder pause without an end (2026-12-24)
- **Problem:** 200-300 m/s at 10:00 in the games where the enemy looked stronger, 430-470 in the others.  **Root cause:** match_first PauseCons held the line at 6 builders as long as we were outmatched (ln2: 2.5 minutes).
- **Measure:** `[LN] 8:00 status: cons N` (and `[MF] ... the pause for new cons is used up`).  **Before -> after:** 6 / 11 -> 22 (Blitz, ln2 / air2 -> ln3), 12 -> 14 (NEEDS).

### #122 The dive that never arrived (2026-12-24)
- **Problem:** 119 units "dived" at 59 buildings for 3.5 minutes and stood 3,500 short of them (ln5).  **Root cause:** gator_group took the next step, the reach check and the row's facing from the group's MEAN; units streaming in from home keep the mean back, so
  the front was ordered back to it: a gather step nobody wrote as one.  Now `LEAD_PART` (the furthest third along the way).
- **Measure:** the enemy tracker's non-army losses to us, 9:00-14:00 (`lost_enemy_mv - lost_enemy_army_mv` of the ENEMY's combat rows).  Do not sum the `[STATS] destroyed` rows: lab frames count at full price there (28.5k against 10.3k).
  **Before -> after:** 7.1k / 3.3k -> 11.5k (Blitz) / 10.3k (NEEDS), one game each.

### #123 The commander nobody went for (2026-12-24)
- **Problem (user):** "it just needs to kill the enemy, with it".  lk1w and lk2w ended on points at 20:00 with 184k v 1k and 140k v 12k of ground, their commander alive.  **Root cause:** he was one target among the buildings, needed a fresh sighting and a big body,
  and the units sent there walked to a place, not to him.  Now HUNT / COM_LEAD (gator_group) and COM (skirmish) once our army is three times theirs.
- **Measure:** `commander_lost killer=` and the minute the game ends.  A lead of 3:1 with him alive 3 minutes later is the flag (read by hand from `[TRK] army` and `commander_lost`).
  **Before -> after:** alive at 20:00 (2 WASP games) -> killed 17:38 (WASP) / 14:35 (NEEDS), one game each.

### #124 The army's share decided and not spent (2026-12-24)
- **Problem (user):** big leads at 9-13 min that do not end the game.  lk4: 41k v 10k at 15:00, 44k v 36k at 17:00.  **Root causes:** (1) ECO_CUT AHEAD cut the army to 25% while the enemy had the income to build his again in a minute; (2) in a metal stall the band nanos (HIGH)
  ate first and the labs (LOW) got what was left: 7-29k of army budget unspent.
- **Measure:** army value made per minute (change of `army mv` + `lost_army_mv`) as a part of `metal_inc_avg`, both sides, from the tracker rows; `mb.armyOwedS` / `[OWED]` rows live.  Under 0.35 with a share of 0.45 = the budget is not carried out.
  **Before -> after (11:00-14:00):** 0.25-0.30 (lk5n) -> 0.34-0.46 (lk7n), NEEDS, one game each.

## #125 Labs that stand idle while the army is short (2026-12-24)
- **Problem:** CORE_v5_BANDS_VECH outmatched from 6:20 (game ln15m, MASS) and its army got 23% of the metal made against the 40% allowed, with 380-550 metal banked.
- **Root cause:** match_first MIX kept 3 units on order over all vehicle labs, whatever the gap: with three labs none had a second order waiting, each idle between two units.
- **Measure:** `[MF] FILL` row (army spent of allowed, once a minute) and vehicles made per minute 6-8:00; tracker `labs` util alone did not flag it.
- **Before -> after:** allowance used by ~9:00 57% (ln15m) -> 80% (ln16n), 65% at 9:20 (ln16m); vehicles in minute 6 / 7 / 8: 10 / 41 / 33 -> 25 / 36 / 55 and 21 / 42 / 40.  One game each.

## #126 A hold on constructors with no end (2026-12-24)
- **Problem:** ln13m: raided from 8:00, income 261 at 9:00 and 304 at 20:00; 10 air constructors against 31 in a won game.
- **Root cause:** CON_HOLD_VALUE stops new air constructors while any 800 metal raid is near the eco, for as long as raids go on.
- **Measure:** `[LT] CON HOLD` rows now name their cause (raid / their fighters), `CON HOLD over` when the 45 s cap ends it.
- **Before -> after:** NOT shown: 13-15 hold rows in the raided games, 1-7 since, but no later game was raided the same way.

## #127 A won game not finished: the main group drives round their base (2026-12-24)
- **Problem:** 38.7k v 10.9k at 14:00 (lo1w) and no kill by 20:00; the Gator / Brute group dived at the wind field behind the enemy base, 3,500-6,900 of way, losing the front unit every few seconds.
- **Root cause:** a dive's place needs 3 to 1 of the group's own strength; the Banishers standing beside the near places were not counted, so only the far, empty places passed, and with a 2 to 1 lead no distance was too far.
- **Measure:** `dive_report.py <tag>`: metal aimed at, gone there, lost, by length of way; the `body DIVES` row now ends with `guns there N`.
- **Before -> after:** ten games: 17 of 29 dives over 3,500, 245k aimed at, 23k gone there, 166k lost.  lq1m: 0 of 3 (all 552-1,910), 8.4k gone for 5.0k aimed at, 12.0k lost, game won at ~16:50.  One game.

## #128 An option that never worked: FIRST_THREAT_MIN (2026-12-24)
- **Problem:** the first spine cells (the second vehicle lab) refused for 60 s because of a few Grunts, though VECH sets the option against that (lp1m, ln15m).
- **Root cause:** `mb.threats` publishes `g.score`; the intruder groups have no `score`, and grid_recovery's ThreatNear takes a missing one as a threat.  Nothing warned: the option exists and the module binds.
- **Measure:** `[SLOT] ... refused: threat` rows before the second block; time from "first block opens" to "slot 1: building".
- **Before -> after:** 60-61 s in 2 of 10 games -> no refusal in lq1m (ordered 4:43).
- **Same games, #244:** the job then waited 10-119 s (median 43) for a builder -> a line con is lent after 3-4 s (lp1m, lq1m; `[BND] ... is lent to the spine`).
## #129 Fighting systems decided on their own units only (2026-12-25, CORE_v5 / BANSHEE_DROP)
- **Problem** (user): Brutes did not know their Banishers were with them and did not go in; the ground did not go in when the Shurikens did; most systems
  do not know of the forward cons' static.
- **Root cause.** `WG.MetalBot` carries signals, not forces or intent. click_army weighs a target against its own group's value; area_defence counts walls and
  borrowed army (not static, not that our air is on the threat); only defence_interrupts counted static, privately; nobody posted where it was going.
- **Fix.** `bar_framework/war_state.lua` (option `WAR`), read and written by every fighting system.
- **Measure:** the `[WAR]` row, every 30 s, `together N%` = the share of strike value going where another strike goes too, with the operations board. Nothing
  measured this before. `tests/check_war_state.py` stops new modules from skipping it.
- **Before -> after** (`tests/test_war_state.lua`): 10 Brutes with 6 heavy support units beside them against 30 LLTs turn away (WAR off) / go in (WAR on); alone they
  turn away in both. **No real game yet**, so `together` has no before / after from a fight.

## #130 Links between modules were dead in real games: a bare `WG` (2026-12-25, CORE_v5 and older)
- **Root cause.** An included module has no `WG` in BAR (only the widget has). heavy_push, click_army `PUSH_AVOID`, home_defence, needs, guard_runner and
  raid_response read one anyway behind `if WG and ...`, so they silently did nothing: no push position published, no Lasher / rez orders for the push, no
  wall reclaim, no guard orders. eco_sim and the test stub define a global `WG`, which hid it.
- **Fix.** `WG` is passed in at Init.
- **Measure:** `tests/check_war_state.py` rule 2 (6 modules before -> 0). In a real game: `mb.push` / `push:aa` orders in `[LB]` rows should now appear.
- **Checked 2026-12-24 (VECH merge):** in our harness games a bare `WG` in an included module IS the widget's (`[WAR] <runtime>: modules' WG was the widget's`, both teams, 3 games), so the "nil" above was not
  seen there; a lobby game is not checked yet.  Every runtime's Install now binds it (`wg_bind.lua`) and logs what it was; rule 2 of the check is now "each runtime calls wg_bind".

## #131 Play system off = the early raid groups' step failed every time from 11:06 (2026-12-24, VECH fef27a5 .. dc32a25)
- **Root cause.** early_pair's "go round the flank" step read `C.PLAYS.VIA` / `VIA_S`; the flood scouts use the same step, so with `PLAYS = nil` it errored from the first flood scout on and everything after it in
  early_pair stopped. eco_sim did not show it (no error in any seed), so "0 errors" there said nothing about it.
- **Fix.** The step has its own defaults when PLAYS is off.
- **Measure (already there):** `[LUAERR]` rows, printed as "bot module(s) CRASHED" only when a game ENDS; the two running games had 27 and 10 rows and I read their other rows first. Look at `grep -c LUAERR` on a running log before anything else.
- **Before:** lu10b 27 rows, lu11m 10 rows, both stopped at 18 / 12 min and void. **After:** 0 rows in two 15-min games; dep1 (MASS) won outright before 15:00, dep2 (Blitz) won on points, 51k army v 17k.

## #132 Taking units over made the bot think its army was smaller (user 2026-12-24, every *_HUMAN bot)
- **Root cause, two opposite faults.** (1) A taken unit leaves `combatUnits` (2026-11-25, for frame time), and the army totals (`mb.armyValue / armyGround / armyAir`: share, tech timing, "ahead", finish mode) are
  summed from it. (2) The group systems added since (raid squads, skirmish, siege, bombers, wasps, guards, walls, scouts, rez crew) never heard of a take, so the unit stayed a member: group middle and strength included it.
- **Fix.** `unit_runtime` `NET.HtPark` / `HtLet` / `HtArmy`: every owner lets go, the totals count the person's units, a unit handed back goes to its old squad or through UnitFinished; the person's groups are posted
  on the shared war state as `person:N`.
- **Measure:** `[HT]` rows: each take ("let go by: raiders 8, skr 2"), each return, and every 30 s what the person holds beside the bot's own army totals.
- **Before -> after:** scripted person in a real game (v Wasp, 13 min, every third unit taken for 60 s, every 2 min): the gap between the army that exists and what the bot thinks stays the same through a take
  (7:00 440 -> 440; 9:00 1,155 -> 875; 11:00 1,965 -> 1,840 metal) with 1.6-6.7k held; 0 LUAERR.  Before, the whole held amount would have been missing (by the code; not run).
- **Was "still open", closed 2026-12-24:** the "missing" 9k of 45k at 13:00 was two totals that count different things.  `ARMY_ALL` adds any fighting unit no list has and names it in a [HT] row: 1 unit at a time to 10:30 (game hc1b).

## #133 Frames of 0.3-1.3 s late in a game: three searches that grew with the square of the game's size (user 2026-12-24: "laging a tiny bit near the end")
- **Root cause 1, economy.** `line_transition/t2_direct.lua` Spot (where a T2 lab goes) held ~2,000 places x 4 facings against every planned cell of the base, and was asked again every 3 s while a lab was due:
  96% of the economy's slow frames, up to 848 ms.
- **Root cause 2, raid groups.** early_pair asked every known tower, nano and building of the enemy for each firing spot, each unit and each 80 elmos of its way: 0.5 s of Lua a game-minute at 13:00, 33 s at 17:00.
- **Root cause 3, a wrong answer as well as a slow one.** war_state StaticCover searched as far as our longest static gun; a nuke silo "reaches" 72,000, so it scanned far past the map AND counted as guns over every
  raid on us, so fewer units were sent to defend.
- **Fix.** Spot scores all places first and checks them best first, near cells only; `zone_index.lua` (a grid of the danger circles; same answers); statics over STATIC_FAR (3,000) are no cover.
- **Why it went unseen:** the economy controller was never timed (`--profile` is empty in single mode), and the user's game ends before the unit side explodes.
- **Measure:** `[SLOW] m:ss <step> N ms`, one row per step over 25 ms, in every game, both controllers.  `ECOSIM_SLOW_SAMPLE=<file>` with eco_sim names the lines the slow steps spend their time in.
- **Before -> after:** eco_sim 12 min, two seeds: 2,322 and 3,882 ms in slow steps -> 0 and 89 ms, all 51,055 orders identical.  Replay of the 20-min game with a second engine running: unit code at 17:00 48.6 -> 24.3 s a game-minute, worst frame 1.30 -> 0.44 s (without the war_state fix); with it (that run was ~2.2 x slower from minute 1, two engines) 15.1 s at 17:00, about 7 x cheaper than before when allowed for; index checked against brute force, 0 of 180,000 differ. The raid log rows differ a little between two replays from 5:54 on; not explained (first difference: a health rounding).

## #134 (2026-12-24) Blitz's spine: many nanos, few labs (user: "It makes many nanos but no labs")
- **Root cause:** old spine config (LAB_MIN_NANOS 2, FIRST_LAB_NANOS 2, no FIRST_THREAT_MIN), and GridGrow opening a block every 6 s on ~5 s of income banked while the open blocks had no lab
  (blzj 7:51-9:03: 13 blocks on ~200 m/s).
- **Fix:** CORE_v5's values in `candidates/BLITZ`; new option slot_spine GRID `LAB_FIRST` (off by default): an open block without a lab gets one before another block opens.
- **Measure:** `[SLOT] blocks N ... slots` rows: standing labs per open block at ~9:40. Before 5/10, 4/12; config only 4/16, 7/12; with LAB_FIRST 5/6 and 0/9 (that spine was overrun, army 2.2k v 17.4k).
- **Open:** Blitz (alone) lost all 8 games to CORE_v5; fighters at 9:00 9 before, 3-13 after more air labs (not shown to help); 4-7 spine cons for 7 lab jobs.

## #135 (2026-12-24) Banishers ignored a commander on radar; a Gator pack behind two runaways; a constructor stuck in the lab queue (user's Blitz game, questions #266)
- **Root causes:** (a) `shot_share` skipped any enemy without a known health, and radar gives none. (b) `gator_group` fought whatever was in sight with everybody. (c) one con order may be open at a time;
  one queued at the back (reason timer) waited behind the Gators and kept CON_FLOAT's "ahead" rule shut until the order was given up after 90 s.
- **Fixes (options, on in VECH):** SKIRMISH `SHARE.COM = 25000` (last known health when unseen) + `COM_STEP` (3+ Banishers near him walk up to 0.85 of their range); GROUP `TRAIL` (units worth 1.2 x the
  runaways stay on them, the others go on); `CON_FLOAT.JUMP = 30` (con #4 on, also in BLITZ: to the front when the metal floats or after 30 s).
- **Measures:** `[SKR] their COMMANDER in reach`, `[EP] TRAIL` / `trail so far`, `[LN] con #N waited`; queued -> out times in the `[LN]` rows.
- **Before -> after:** (a) five Banishers near him for 15 s, none aiming -> trl1 14:26-14:38, radar only, full health: aimed at him, walked 860 -> 650, killed, game won (one case). (b) fired 1-2 times a game
  against bots (they rarely run): NOT proven. (c) before: 102 s, and 52 s in trl1; trl3 / trl4: at most 63 s, 12 cons queued by 6:42, but the jump itself did not fire in them.
- **Slip:** without the "con #4 on" limit the jump also reordered the opening (trl2: con #5 at 4:48).
- **Games:** v5 won trl1 (commander), trl3, trl4 (phi); trl2 (the slip) had no winner line and v5 behind on income (911 v 1660).

## #136 (2026-12-25) Stuns nobody follows up, and packs that run from one fighter (CORE_v5_BANDS_VECH, question #267)
- **Problem.** 42% of the units Shurikens stunned had no gun of ours within 7 s; most packs that ran did so from one enemy fighter.
- **Root cause.** No "can our ground get there" test for raid packs; the danger test counted their fighters and never ours.
- **Measure.** `[WING] ... follow-up:` rows (targets looked at with / without our ground there) and `[WING] pack N runs: / stays:`.  The stuns themselves were counted from replays (each enemy unit stunned near a Shuriken, seconds until one of our guns has it in range).
- **Before -> after:** nobody within 7 s 42% -> 4% (15%, 25% on the way); killed while stunned 47% -> 62-76%; stunned units killed a game ~50 -> 67-87.

## #137 (2026-12-25) A raid inside the base that nobody was sent at; Shurikens into a unit with a laser and an AA missile (a game against a person, question #269)
- **Root causes:** (a) `early_pair` GUARD's "too late" and "cannot catch it" tests assume the raider runs past; inside the base both refuse everybody. (b) `UQ.is_dedicated_aa` is the only AA test of the Shuriken wing.
- **Fixes:** GUARD `STAY_S = 25` (VECH); `UQ.has_aa_weapon` in `stun_wing` Kind.
- **Measures:** `[EP] guard fight / meet: N enemies worth X ..., M of ours worth Y`; `[WING] ... lost n in a pack; killers:`.
- **Before -> after:** before: 134 of theirs in the base, 40 of ours sent, 20+ units within 25 s. After: not seen yet in the same situation.

## #138 (2026-12-25) Shurikens sent at Manticores (a game against a person, question #270)
- **Root cause:** the wing's cost of a T2 AA unit was a guess (4 Shurikens, within 850); a Manticore's missile reaches 1300, and a lone one is no danger to ground units.
- **Fix:** stun_wing `AA_LONG`, `W_AA_T2 = 6` (VECH).
- **Measure:** `[WING] pack N: n go for raid ...` against `pack N home ... k of n back`; `killers: coraak`.
- **Before -> after:** before: 23 sent in three packs, 7 back. After: stub check only (two Manticores: 10 asked for -> 0).

## #139 (2026-12-25) Wasps used on raids while the enemy base stood open, and T2 air labs short of nanos (question #271)
- **Problem:** games ww1 / wx1 / wx2: 58 raid jobs to 1 base strike; T2 air labs by the bands were not fully fed.
- **Root cause:** raids outranked the base and could take Wasps from a strike still collecting (one went in with 1 of 10); lab `NANOS` only works for a lab its own con built, and the band nanos belong to the eco.
- **Fix:** base first, raids only where the ground does not cover them, a strike under way is not robbed (`wasp_wing.lua`); the labs stand in the spine (`AIR2.SPINE`), held against a gantry's crossing (`SetLabMin` `hold`).
- **Measure:** `[WW]` rows every 30 s: jobs so far raid / help / base / broken off, Wasps made / lost, metal killed.
- **Before -> after:** jobs raid : base 58 : 1 -> 1 : 10 in we2. Nanos in reach of a T2 air lab 8-14 (two of four labs by the bands) -> 30-55 (spine, eco_sim, 3 seeds).
- **Still wrong:** v flak most Wasps die before the strike goes in (we2: 97 lost for 15.7k metal killed).

## #140 (2026-12-25) Fighters scattered, Shurikens grounded by a few fighters (questions #272, #274)
- **Root cause:** fighters stood at ten posts and never went for enemy fighters; any enemy fighter near the waiting Shurikens stopped every launch, also with a raid in the eco.
- **Fix:** `fighter_ball.lua` (one ball, on our side under 25), stun_wing `BRAVE`; a unit the person takes no longer keeps the bot's hold fire (`human_takeover.lua`).
- **Measure:** `[STATS]` fighter losses per side, `[FB]` rows; `air_study_log.lua` on a replay.
- **Before -> after:** enemy fighters down / ours lost: 87 / 85 (we1) -> 250 / 136 (fb4), 176 / ~98 to 17:59 (fb5).
- **Still wrong:** the ball stays over the enemy's AA when no enemy fighter is left (fb5: ~140 lost 19:00-20:00).

## #141 (2026-12-25) Raids that go round our army were seen and not matched (question #275)
- **Root cause:** the home guard answered only the group nearest to the base, forgot raiders 15 s after they left sight, and never used the main group.
- **Fix:** early_pair `GUARD.FLANK` (`defence/flank_guard.lua`): every raid is remembered and gets its own pack of 2 x its worth, on its way.
- **Measure:** `[EP] guard sent N times so far, k of them never in range`; `ground_flow_log.lua` on a replay (raiders near home against ours beside them).
- **Before -> after:** first version 46 of 85 never in range (fg1) -> 37 of 201 (fg2), 30 of 98 (fg3). Eco lost by 8:00 367 / 585, inside the spread of earlier games (113-2,376): not proven.

## #142 (2026-12-25) Units in a fight drive to an old spot and stand there (question #276)
- **Root cause:** `army_broker` `ORDER_MOVE_EPS` 250: a fight order less than 250 from the last one is dropped, and Gators reach 230. FightStep never set its own `eps`.
- **Fix:** early_pair `MICRO.EPS = 30`; `JOIN_STRIKE.IN = 0.5` (right up to stunned enemies); stun_wing `SEND = 1.35`.
- **Measure:** `stun_follow_log.lua` (ground units with a stunned enemy in range, of those within 900); standing still out of range from `ground_flow_log.lua`.
- **Before -> after:** in range before 9:00 18% -> 27%; standing still out of range 9:00-11:59 4% -> 0% (one game each).
- **Same trap elsewhere:** any `ARMY.Claim` for close fighting without `eps` (heavy units, Banishers: not checked).


## #143 (2026-12-26) A Lua file that does not parse passed every check (two games played with the raiders' module crashed)
- **Root cause:** a comment inserted in the middle of a line cut off its `end`; `check_lua_unbound.py` reads files as text and never compiled them.
- **Fix / measure:** `check_lua_unbound.py` now compiles every framework and candidate file (lupa) and reports "does not parse".
- **Before -> after:** the broken split_off.lua: "0 unbound" -> "does not parse: 299: 'end' expected".
- **Also new:** `[SCT]` rows for our fighters (METALBOT_LOG=SCT): which system owned a fighter when it died. 74 of 96 were Shuriken escorts, after two wrong guesses without it.


## #144 (2026-12-25) Scouts died in their base with nothing killed (question #294)
- **Root cause:** three. A scout squad is one unit to the fight rule, so three scouts spread over the map all drove at one Grunt; the way to the next edge went through the base; the dodge steered round weapons only, not nanos (reach 400).
- **Fix:** `scout_post.lua` (each scout for itself, at the newest, outermost building), asked before the fight rule; round the outside; nanos in the dodge for scouts on a post.
- **Measure:** `kills_by_minute.py` (their buildings / constructors killed to 5:00, 8:00, 11:00); `[SCT] died corfav ... killer=cornanotc`.
- **Before -> after:** killed to 5:00 v UPG 3, 7 -> 14; v Blitz 6, 8 -> 17. Scouts reclaimed to 8:00: 3-6 a game -> 0, 1.

## #145 (2026-12-26) The home guard went off at 15:00 (question #319)
- **Root cause:** early_pair `GUARD.UNTIL_S` 900, written for 12-minute games; nothing said so in the log.
- **Fix:** `UNTIL_S = 1e6` in `CORE_v5_MAPS` only (VECH and what the user plays still stop at 15:00).
- **Measure:** `intruders.py` on a playback (groups of 240+ metal that come within 1300 of our eco, eco they kill, seconds until met); quick look: `[EP] flank` rows after 15:00.
- **Before -> after:** rows after 15:00: 0 -> 132; groups that got in after 15:00: 7 with 13,450 eco killed (game 1), 0 (game 2) -> 0 (game 3).  One game each.

## #146 (2026-12-26) Raids first seen 12 s from the buildings (question #319)
- **Root cause:** the band radar rule asks whether the CON is covered (a tower within 1400), not whether we see past the edge; second tower at ~7:15, at the back.
- **Fix:** line_crew BANDS `RADAR_SEE` (off by default, on in `CORE_v5_MAPS`): a tower where some place 1500 beyond the builder has no radar within 1900.
- **Measure:** `intruders_dots.py`: cover of the 1300 beyond the ring, seconds a group was a dot before it crossed.
- **Before -> after:** cover 11-30% -> 25-53%; a dot 0-2 s -> 9-13 s before.  Eco lost per early raid not better (1,050 -> 1,420): 10 s is not enough by itself.
## #147 (2026-12-26) The front was called back, left to raid, and stopped for a few (question #319, #322)
- **Root causes, one after another:** (1) my flank_guard RING v1 took 1300 round any building and called 56 tanks home; (2) the raid map sent the whole main group (game 4: 78 of 126 units lost 10:00-13:59 were lost diving); (3) anything in sight stopped all of it (174 of 190 s of fights began with under a fifth of its strength in sight).
- **Fix (`CORE_v5_MAPS` only):** RING round the base alone; `MAPS.LINE` / `SPARE` / `LINE.SMALL`.
- **Measure:** `front_gap.py` (main group to the edge of our ground, the truth), the `[EP] MAPS the last minute` row (the same as the bot sees it), `PARTY` rows.
- **Before -> after:** 9:00-13:00 from the edge 2,080 (game 6) -> 1,350 (game 7).  One game each.

## #148 (2026-12-26) The study scripts priced nanos and turrets wrongly
- **Root cause:** `raids.cost()` reads `mass`, which BAR sets apart from the price for some buildings (nano 700 v 230, light turret 5,100, Twin Guard 10,200).
- **Fix:** the clock scripts use the recording's own metal (`q[6]` of a building).  `raids.cost()` itself is unchanged: right for tanks, do not use it for buildings.
- **Before -> after:** eco lost per early raid in games 1-2: 1,110 / 980 -> 188 / 380.

## #149 (2026-12-26) Raid parties sent in beside their army
- **Problem:** game 8: 7 of 8 parties ended with 2 of 14 left after 21-59 s; at 9:00-10:59 they were over half of all tanks we lost.
- **Root cause:** `ground_math` `Raid`: `KEEP` 1.5 (right for enemies that come one after the other) was also the limit for tanks already standing together at the place.
- **Fix:** `BOTH_S` 16 + `THERE_K` 0.6 (options, off by default; on in `CORE_v5_MAPS`).
- **Measure:** `[EP] PARTY n over after` rows (seconds, how many left) and `studies/data_2026-12-26_clock/party_kills.py` (metal killed near a party v units lost).
- **Before -> after (one game each, parties before 15:00):** eco killed near a party 50-690 -> 0, 645, 7,646, 5,501, 6,155 metal; time out 27-59 s -> 2, 73, 56, 105, 146 s.

## #150 (2026-12-26) We controlled ground we could not see
- **Problem:** the edge of the ground we control seen 13-32% at 6:00-11:59; a third to two thirds of their tanks stepped onto it unseen (game 9).
- **Root cause:** radar was only built inside the eco (`RADAR_GAP`), the ring was off, and `SCOUT_WING` was set to 0 scouts in VECH: nobody looked at our own ground.
- **Fix:** `RADAR_RING_LINE` (two cons bring towers up as our ground grows) and `scout_wing` `HUNT_N` 2; on in `CORE_v5_MAPS`.  The wing's requests also needed `held_ok`, or the line's air lab never made one.
- **Measure:** `studies/data_2026-12-26_clock/vision.py` (needs a recorded playback); in a game log `[LT] radar ring` and `[SW] ... hunt n`.
- **Before -> after (one game each):** edge seen at 10:00 / 12:00 / 14:00: 26 / 41 / 40% -> 70 / 76 / 84%; stepped in unseen 18 / 36 / 42% -> 17 / 0 / 6%.
- **Still open:** before 10:00 the edge is seen 31-33% in games 10 and 11: raiders turn the radar cons back (#330).

## #151 (2026-12-26) The front was never allowed back for a raid as strong as home
- **Problem:** game 11, 7:27: 12 raiders, home as strong as they were and split over two raids, front 2,400 outside going forward; 1,625 metal lost.
- **Root cause:** `flank_guard` `RING` shut out everybody beyond ~1,600 outside the base, always (#319 read too strictly).
- **Fix:** `FLANK.FRONT` (option, off by default; on in `CORE_v5_MAPS`).
- **Measure:** `studies/data_2026-12-26_clock/defend.py` (who met the raid, from where) and "(n from the front)" in the `[EP] flank` rows.
- **Before -> after (one game):** 7:30 raid of 8: 25% of the front came, dead in 27 s, 750 metal.  **Not solved:** the 8:03 raid still cost 2,130, for another reason (#332): `in_range.py`, share of our nearby strength in gun range, 26% there, median 48%.

## #152 (2026-12-26) The bot hardly raided: their labs shut the raid map
- **Problem:** games 12-16: 1 raid in five games; their buildings that fell beside our raiders: 0.
- **Root cause:** `ground_math` `Raid` counted all that their labs and nanos could make on the way as standing in our path (`NANO`, `FULL`), so a place was open in 0% of the moments looked at; and `gator_group` `Party` allowed one raid, by the size of the middle.
- **Fix:** `RAID = { NANO = 0, FULL = 0 }` and `SPARE = { SPACE = true, N = 3 }` in `CORE_v5_MAPS` (options, off by default): a raid may leave when we still have 1.2x at our 1,300 ring if they all push.
- **Measure:** `studies/data_2026-12-26_clock/raid_rule.py` (raids, why none, eco lost on both sides; from result.json), `raid_kills.py` (needs a recorded playback), `[EP] RAID?` rows.
- **Before -> after (one game):** raids 1 in 5 games -> 5 in one; buildings killed by raiders 0 -> ~4.7k metal; their mex growth 10:00-11:00 +27 to +67 -> 0.  Not shown to win games.
