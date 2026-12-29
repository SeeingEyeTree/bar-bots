# What are the ground maps still missing? (#354, 2026-12-27)

**The user:** "The air map looks right to me. What are the ground maps still missing?" Study only: no map and no bot was changed.
36 recorded games (1,676 fights; 1,376 where one side lost 1.5x the other) and 190 recorded raids. Scripts in `data_2026-12-26_clock/`: `ground_gaps.py`, `ground_gaps2.py`, `raid_air_gap.py`, `raid_air_both.py`, `raid_widget_settings.py`.

## Control: nearly there
"Who loses less" told right, 0.5 = a coin, both sides' view of each fight:

| | All | Towers there | Wasps there |
|---|---|---|---|
| As it is | 0.828 | 0.813 | 0.782 |
| + our own towers (only theirs are in it today) | 0.829 | 0.820 | 0.784 |
| + Wasps (one = 370 metal of tanks) | 0.832 | 0.824 | 0.805 |
| Ground alone, own towers | 0.770 | 0.814 | 0.736 |

- Commander: 0.860 -> 0.88-0.90, only where one is within 900 (82 fights).
- Strength in place of metal: about +.01 to +.02. A Shuriken worth 400 in place of 200: about +.01. Both small, on the tuning games and on the others.
- What we do not see costs little **where a fight already is**: 0.844 by the truth, 0.841 by what a side knows (it knows 72% of their tanks, 89% of those near the fight). This says nothing about empty-looking ground; that is the Trust map's.

## Raid: two real gaps
**1. The widget still has the old lab setting.** It counts all their labs could make as if it stood in the way. #339 found that wrong and fixed it in `CORE_v5_MAPS` only.

| Raid map | Recorded raids it calls open | Of the user's 41 |
|---|---|---|
| widget now | 25 of 190 | 3 |
| labs not counted, the rest as the widget | 56 | 14 |
| the bot's settings, `THERE_K` 1.0 (the bot runs 0.6) | 86 | 23 |

With the last one: a con or more killed in 70% of the open ones, 37% of the shut ones.

**2. No air in it.** Told who loses less than the middle raid: open 0.55, their Shurikens near 0.73, both sides' Shurikens 0.70-0.83 in each of 7-9, 9-11, 11-14 min (so it is not only "late raids meet more Shurikens").
Open by the last setting above:

| | Raids | Metal lost | Killed a con or more |
|---|---|---|---|
| their Shurikens cannot stun the whole raid | 54 | 52% | 76% |
| they can | 32 | 92% | 59% |

So the ground says whether a raid **pays**, the air whether it **comes back**. A raid that dies can still pay (user), so air should be shown beside "open", not simply shut it.

## Front: the same hole, not measured
It counts tanks only: no air of either side, no towers of ours.

## Expected v found
Own towers clearly better near a base: WRONG (+.001; few towers in these games). Commander under .01: right in all, wrong where one is there. Wasps under .01: right in all, wrong where they are (+.02). Air near a raid the biggest: right. Dots of no known type under 10%: right (1-6%).

## Limits
Associations, not tests: who has more Shurikens may also be the better side. Truth was used for the aircraft; a side knows less. Units count at full health in every map (the recordings have no health, so not measured). Known and still open: the newest mexes and cons as targets (#315, #327), a map for one or two units (#323).
