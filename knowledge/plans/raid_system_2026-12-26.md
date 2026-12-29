# Plan: playing the map, one clock with the air on it (approved 2026-12-26: steps 0-2)

Replaces the first draft (tracking, raids with a life, what next; in git at 04eecdf).  Evidence: `knowledge/learning/studies/2026-12-26_whose_turn_is_it.md`, `..._raids_start_to_finish.md`.
**Approved: steps 0 to 2, no change to how any bot plays.  Stop and report after each step; the next starts when the user agrees.**

## What gets built
`bar_framework/map_clock.lua`, one per team, asked through `war_state.lua`.  It orders nothing.  1 Hz, groups x places, never units x units.
1. **Ground:** their groups, where each can be when unseen (tracking moves here from `flank_guard.lua`), who arrives where by when, both sides.
2. **Air:** Shurikens and fighters of both sides as pools; their AA as a map (towers, units, how far they shift in our flight time); who holds the air over a place, from what was SEEN, not predicted (`air_cover.lua`).
3. **Swing:** a fight or door with our Shurikens on it, and with theirs.  Need = 2-2.5 per AA + ~1.1 per tank (`2026-12-22_shuriken_stun.md`).  Under the need counts as nothing: together or not at all.
4. **Doors:** their buildings and cons, with the seconds until we are outgunned there; ground alone, and with the air.

**One pick for both arms:** the fight or door where adding the air gains most; ground and Shurikens go to the same place, timed to arrive together.  Fighters hold on that side and go in when their air-to-ground shows up.
**A raid is worth** its kills + the expansion it stops.  It stays while that is more than its units; a way out is taken if there is one, it is not required.
**Free tests** (user 2026-12-26, `..._free_tests.md`; proposed, not agreed yet): a party of about 3 whose price is a few seconds of army production is not held back by the winning odds.  It goes where their army is not, keeps moving from target to
target, and its news is the point: they send much -> the clock shows what opened elsewhere; little -> it goes on killing; air -> count it; towers -> concentrate on the weak part.  Early, when the price is a minute, the odds do count.
**What next:** when a fight ends, a door shuts or the air changes hands, each group chooses again at once: door, fight, wrecks, help another group, home, stay alive.  No gather step.  Groups post their pick in the war state.

## Steps
| Step | What | Good enough to go on |
|---|---|---|
| **0** done | Study, #304, candidate concept | - |
| **1** done (`..._clock_watch.md`) | The clock only logs, ground and air, over the user's games under real fog, against the truth | Beats "where we last saw them" at 10 and 30 s unseen.  Right about "enough Shurikens for this place" 70% of the time |
| **2** done, half passed (`..._clock_paper_arena.md`): fights 0.80 (0.72 ground only) = pass; raid target 11 of 21, no better than the nearest = not passed (and the user's target is no good yardstick; the clock sends raids to the labs, section 6); swing table done.  Step 3 not agreed yet | At the user's orders, the 18 raids and v5's lost fights: what would it have picked?  Arena: 2.5k v 5k ground, 0-40 Shurikens, 0-6 AA | Calls fights at 0.78+ under fog (0.70 without air).  The user's raid target in its top 3 for 10 of 18.  A swing table instead of a guess |
| 3 Body + Shurikens | The Gator / Brute body and the Shurikens take the one pick | Shurikens at the biggest fight 18-40% -> 60%+; more even fights won |
| 4 After a fight, raids | Survivors choose again at once; raids through doors the air holds open; a free test out all the time once 3 units cost under ~5 s of army | Won fights that kill a standing building in 60 s up from 10% (user games 46%), compared at equal lead; more than one 400+ raid in three games v UPG |
| 5 More groups | A few units to each side, then Banishers and `contest.lua`, then doors on OUR side.  Remove what is replaced | One at a time, each measured |
| 6 Win the air to close | Army ahead but not the air: that is the next goal, and production is told | Their eco killed per minute when we are ahead |

If step 2 fails: tell the user and rethink.  The small teams of #279 are step 5: none of the four versions looked at who held the air or where their army was.

**Into step 2 from the user's answers (#306):** stunned units count for nothing while the stun lasts; doors asked with the real group, not 5 tanks; a fight has a purpose (win it / seconds for the base / a free test); far ahead, the safe target first.

## How it is checked
- Steps 1-2: `replay_logs.py <demo> --extra <observer>` on the mirror, UPG, NEEDS, DEFENCE_BOT and third Blitz games; thresholds set on some games, scored on the others.  Arena: `combat_arena.py`.
- Step 3 on: options off by default, and off = the same order stream (eco_sim `ECOSIM_ORDER_DUMP`); `tests/check_war_state.py`; one real 20-minute game v `CORE_v5_BANDS_UPG`, expectation written first; `speed_bench.py`.
- Not touched before step 6: macro and labs.  The play system and unit micro stay as they are.
