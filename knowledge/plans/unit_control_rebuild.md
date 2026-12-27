# Unit control, rebuilt on the maps (started 2026-12-27)

**Status: notes for later. Nothing here is built, and no bot changes until the user says the maps are good (#344).** It collects what the user has decided, so the rebuild starts from one page. "User" = their rule. "Measured" = from recordings or the arena.

## Why
Unit control is "a patch work of 5 different things" (user). The systems do not ask the maps, and the ground army knows nothing of the air we pay for.

## What it stands on
| Map | The question it answers | For |
|---|---|---|
| Control | if both sides go there, who has army left? | the army |
| Front | does our army stand where it keeps raids out, and which way is open? | the army |
| Go | which of their growing places can we raid now (GO), which of ours can they (GUARD)? | raids, home guard |
| Air | can we kill everything there that would kill our air? | fighters, Shurikens, Wasps |
| Trust, on all four | where may tanks be that we do not see, and where to scout first? | scouts |

Cut down from seven by the user (2026-12-27, #358): Raid and Growth are inside Go; the worth of what stands and reclaim are off the panel. All of them as they were: commit 23a7f47.

Code: `bar_framework/ground_math.lua`, `ground_picture.lua`, `ground_doubt.lua`, `air_count.lua`. To watch them: the Ground Maps widget (`spectator_phi/README.md`).

## Ground
1. **First the ~1,300 round our base.** Raids are met outside it, not in it. (user)
2. **Then the most ground near their base.** The middle is only time, warning and a place to launch from. (user)
3. **Fight at the edge of the ground we control.** Give nothing for free, and leave no army standing idle. (user)
4. **New units go to the middle** and are sent to a side from there. (user)
5. **Fronts are many and change all the time.** A big front splits, a small one does not. Splitting to shut out raids is measured on paper only.
6. **A raid is never reinforced.** The next raid is cut from the front, at another open place. (user)
7. **Best raid targets: the edges of their eco.** (user)
8. **The front may step back about three steps to crush a raid,** then goes forward again. No long chase. (user)
9. **We do not control ground we cannot see.** When a group is lost, look for it at once: the likeliest place first, nearest to what we care about. (user)

10. **Fight for tiles closer to valuable things we do not control** (Value map). Value is a share of what a side has invested, not a matter of the clock. (user, 2026-12-27)
11. **Protect our base first, then do equal damage on the other side.** A fight on our side leaves its reclaim to us, and our units travel less. (user)
12. **Labs, nanos and the commander are the most valuable targets,** hard to reach with assault units. When close enough, a long range unit for them may be worth making. (user)
13. **Be ready to take the reclaim of a fight** before it starts. (user)
14. **Hit where they expand, and keep hitting that spot** so it is never rebuilt (Growth view). A little killed there is worth more than a lot of value elsewhere. (user, 2026-12-27)
15. **Never send tanks into their core** (labs with nanos): a nuke or artillery does that. (user, 2026-12-27)

## Air
**Air control (user, 2026-12-27): "can you kill everything that would kill your air".** In this order:
1. enough fighters for theirs;
2. enough air-to-ground to stun or kill the AA there.

Air-to-ground is what a won air is spent on. A raid can still be covered where we do not have the air, if the fighters only have to kill what would stop it (#347).

### T1 or T2 air? Their ground AA decides (user, 2026-12-27)
| Their ground AA | Main air army | Why |
|---|---|---|
| little | **mostly T1**: fighters, Shurikens, T1 bombers | Only fighters contest Shurikens there. T1 bombers have more burst for their cost |
| lots, or lots of T2 AA | **T2**: T2 fighters, Wasps, T2 bombers | The health and speed are needed. With enough of it the AA can be ignored again |

- **Always at least one T2 air lab**, whatever the army is: T2 scouts, transports, T2 air cons.
- This refines "T2 air once we can afford it" from earlier the same day: the T2 lab always, the army by their AA.
- Not decided: how much AA is "lots". The Air map can count it: red squares, and Shurikens / Wasps needed at their AA.

Measured so far:
- T1 fighters win a straight fight at equal cost. Over one Fury 2 of 10 T1 and 8 of 10 T2 come out (`studies/2026-12-27_t1_v_t2_fighters.md`).
- Bombers from the unit stats, not from fights: per build time a T1 bomber is far ahead (5,050 v 36,000 for 2.5x the damage per second and 2.2x the health). Per metal the T2 one is a little ahead.
- Near the enemy, air-to-ground dies within 15 s: 13% where the map says ours, 83% where our fighters hold it but the AA stands.

### How many Wasps to stop a group
**User (2026-12-27):** count the time. Seen 3,000 out and not allowed nearer than 1,300 = 1,700 of their driving to kill them in. So the need depends on their health, their speed and how far off they are seen. Seeing them earlier is worth Wasps.

Arena (168 fights): all dead after the flight + 6 s + health / (132 x Wasps); each Fury costs more on top. Wasps waiting at the base:

| | seen 3k out | seen 4k out |
|---|---|---|
| 12 Brutes | 28 | 11 |
| 15 Gators | 27 | 8 |
| 5 Banishers | 12 | 8 |
| 2 Mammoths | 5 | 3 |
| 20 Blitz | too late | 16 |

All groups, and what each tank's own AA does: `studies/2026-12-27_tanks_that_shoot_air.md`. The Air map shows this number at their groups.

### Labs
- Fighters or air-to-ground: by the lab time that is free while we still match their fighters (#348).
- T1 labs and their build power need time to swap to Wasps; T2 labs do not.

## To settle before building
**The aim (user, 2026-12-27): "raid the enemy growth and protect our own".** Still missing for it, in order:
1. Done 2026-12-27: the Raid map no longer counts their labs, and warns of their Shurikens (#354).
2. Done 2026-12-27: Growth and Raid put together, the **Go** map (#357): "go here" and "guard here". Good at when (0.75), weak at which place.
3. Paper run done on the user's older raids: too few reached growing ground to prove the places. **Left: the user looks at the Go map in a few of their own games** and says where it is wrong.

Later, not needed to begin: static defences (#356), air and towers in the Front map, units at their real health.

- What is "lots" of AA, and does the choice flip back when it dies?
- #342 the scout that looks for a lost group. #343 a test moment (game 17, 5:50-6:38).
- #345 early 3-for-1 trades: later. #347 cover for a raid without air control.
- `air_cover.lua` and `defence/stun_wing.lua` (the bots' own code) still take any weapon that may shoot aircraft for AA, so also anti-nukes and mines. Leave out with the rebuild.

## How it will be judged
One real game per change, the expectation written first. Units by what a win lets us do next, not by an equal-cost duel (user).
