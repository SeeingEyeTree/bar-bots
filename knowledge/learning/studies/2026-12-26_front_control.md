# What the front controls (#336, 2026-12-26)

**The point (user, after stopping game 17):** "I think part of it is needed better use of the front. Can you put an overlay of the control the front gives, part of it is to prevent or make leaks take too much time. I think part of it is knowing how to use the front to prevent raids from ever getting to our side."

## The overlay

- **Front** = our tanks more than 1,300 from our eco. Tanks at home are left out: they are what a leak meets afterwards.
- A raid of 8 of their usual raider may leave now, from any group of theirs that big or from their labs.
- A square is **ours (blue)** when 1.5x the raid's strength of our front is there before the raid can be. Otherwise the raid is first (**red**).
- The raid takes the quickest way to the 1,300 ring that only uses squares where it is first (**yellow**). The number is how many seconds that costs it over having no front. No such way = **shut**.
- Paper: `data_2026-12-26_clock/front_control.py` (`pic`, `games`, `check`). In BAR: the "Front" button of Ground Maps (`GM.Front` in `bar_framework/ground_math.lua`), replays only. No bot uses it yet.

## Does it say anything true?

Expected before running: raids come in more often when it shows a quick leak. 12 games, every ~12 s from 6:00 to 11:50; "in" = half a raid's strength or more newly inside the ring within 60 s.

| The map says | Moments | Raiders in within 60 s |
|---|---|---|
| shut | 94 | 23% |
| leak costs 15 s or more | 31 | 45% |
| 5 to 15 s | 21 | 62% |
| under 5 s | 214 | 78% |

It is not only "more army, fewer raids". From 7:00, moments with the same size of front (counted in raids of 8):

| Front | shut or 15 s+ | under 15 s |
|---|---|---|
| 1.5-3 raids | 57% (14) | 68% (40) |
| 3-5 | 20% (20) | 85% (20) |
| 5-8 | 34% (32) | 60% (20) |
| 8 and more | 18% (55) | 73% (51) |

Association, not a test: moments 12 s apart in one game are not independent.

## The user against the bot

- With the real raiders the user's front holds 2-3x the ground of the bot's. **That comparison is not fair**: four of the user's games were against slower raiders.
- With the same raid (8 Blitz) in every game: against Blitz bots the user's front shuts no more than our bot's (15% v 30-40% of moments), and raids came in as often or more.
- So "the user places the front better" is NOT shown. The user's games against slower raiders show what a shut map looks like: NEEDS 8:55, the front in two parts, north and south.

## What shuts it: two halves, not one lump

The bot's big front (6+ raids) is one group: median 97% of its tanks within reach of each other. A lump covers its own side and the raid takes the other. Paper test (`front_split.py`), bot games 12-16, every 30 s from 7:00: the same strength on the best posts in front of our eco. Share of moments shut, or a leak 15 s dearer:

| Front | n | as it stood | one lump, best post | two halves | three | ALL our tanks out, two halves |
|---|---|---|---|---|---|---|
| under 3 raids | 21 | 5% | 29% | 0% | 0% | 62% |
| 3-6 | 10 | 50% | 40% | 60% | 20% | 60% |
| 6 and more | 19 | 37% | 21% | **63%** | 63% | 63% |

- **Big front: split it.** One half in the middle about 1,700 from our eco, the other at the open end about 1,500 out, roughly 3,800 apart. Three parts are no better.
- **Small front: do not split it, make it bigger.** A half that is weaker than 1.5 raids stops nothing. What helps is taking tanks from home (#335).
- The 7 of 19 that nothing shuts: their army already stands at the ring.

Picture: `data_2026-12-26_clock/maps/front_split_925.png` (game 15, 9:25). The front is in the north, a raid is in the base from the south.

## Limits

- Posts are on paper: how the halves get there, and what their whole army does to one half, is not in it. A half must be able to step back onto the other.
- We are assumed to see the raid leave (3 s to react). That is what the scouts are for (#333).
- 384-wide squares and straight driving; small gaps are not exact.

## Their raid map, to cut off their paths (#337)

**The user:** "We have a map that shows us raid paths, are we using that on the enemy units to cut off their raid paths?"

**No.** `ground_maps.lua` runs the raid map for our own group only. For theirs it takes a group's heading and bends it towards our base (`Threats`, gator_group `LINE`). `flank_guard.lua` does not use the maps at all. (In the replay widget their raid map can be seen: click "For:".)

**Tried on paper** (`their_raid_map.py`): 43-48 raids on the bot, 31-33 on the user, asked 20 / 30 / 40 s before they reached a building. "Right" = within 900 of where the raid crossed the 1,300 ring. Everything known, no fog.

| | Bot 20 s | 30 s | 40 s | User 20 s | 30 s | 40 s |
|---|---|---|---|---|---|---|
| their heading, bent to our base (today) | 63% | 40% | 33% | 77% | 36% | 16% |
| their raid map, nothing of ours in the way: first choice | 49% | 40% | 17% | 74% | 42% | 25% |
| the same, one of its first 3 | 53% | 44% | 27% | 87% | 55% | 38% |
| straight at the nearest building | 42% | 27% | 21% | 48% | 27% | 19% |

- **With all our units and labs counted, the map says no raid is open to them, in 0-7% of raids any place at all.** They came anyway. The map assumes all we have goes to meet them.
- In games 13-16 (53 raids) 1.7x the raid's strength could have been where it arrived within 30 s (median; 1.5x or more in 53%). When it arrived, 1.5x or more was within 500 in 4%, median nothing.
- Expected: right in its first 3 about half the time, better than the nearest building. Half right: true at 20 s, not at 40 s, and no better than the heading we already use.
- **So: use their raid paths, but all of them at once, not a guess at one.** 30-40 s out nobody can tell which end a raid will take, and 20 s out is too late to drive across. The front map is that use: every way in past our front, and the front stands so that none is quick.
