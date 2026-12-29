# The clock as a watcher (step 1 of `knowledge/plans/raid_system_2026-12-26.md`, #304)

`bar_framework/map_clock.lua` played over the user's five games, seeing only what each side saw, against the truth.  No bot loads it.  Settings chosen on UPG and mirror, then frozen; the numbers here are the three other games
(DEFENCE_BOT, NEEDS, Blitz 3), both sides.  Scripts, output: `data_2026-12-26_clock/` (`fogobs.lua` records, `clock_run.py` scores, `clock_unseen_games.txt`).

## Where an unseen army unit is
| unseen for | typical error: clock | where we last saw it | clock nearer / further |
|---|---|---|---|
| 10 s (n 1,364 alive) | **351** | 561 | 52% / 20% |
| 20 s | **730** | 909 | 49% / 21% |
| 30 s | 1,045 | 1,153 | 39% / 16% |
| 60 s | 1,438 | 1,475 | 11% / 7% |

- Pass, but at 30 s only just: 33% within 600 for both, and on 2 of 6 sides last-seen had the lower median.  After 30 s say "somewhere within ~1,000", not a spot.
- What they do: they keep going for about 7 s of their old speed.  Those still unseen after 30 s have mostly turned back: had they come on, we would have seen them.  Being unseen is evidence.
- Following the group-mates we still see made it worse (they are the ones coming at us); a small share (0.3) helps.

## Enough Shurikens for this place?
Truth = the AA and tanks there when the Shurikens would arrive, by the need rule (2.5 per AA, 1.1 per tank, + 4).  The rule itself is not tested here; the arena is step 2.

| | right | always the commoner answer |
|---|---|---|
| their buildings (n 3,239) | **82%** | 62% |
| the biggest fight (n 152) | **82%** | 55% |

- **"Enough" is as good as the last look:** 88% right in sight, 80% after 1-3 minutes, 54% after 3 (tuning games: 90%, 64%, 45%).  A careful need that charges for this: "enough" right 92%, at the price of more missed chances.
- Their AA does not come to meet us: what stands there on arrival is what stood there at the start.  The user's fixed map.

## Weak: their ground near their buildings
Believed / true strength that can be there in 20 s: 0.96 at fights, **0.80 at their buildings, 0.50 in the tuning games** (rank correlation 0.61 and 0.57).  Doors look more open than they are.  For a free test that matters little; for the army it does.

## In the engine
Same units, median 1 apart from the offline run over 13 minutes of UPG (33 of 898 over 200).  Cost: ~1.2 ms a step once a second with ~300 units tracked, `Doors` 2-11 ms (ask it every few seconds).
