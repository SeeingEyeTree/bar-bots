# Together, or one at a time (#302)

User: "I think the early fights were more decided since my units were grouped up and the bots went in 1 or 2 at a time.  The health thing is just a nice extra I do since I have the apm for it."

## Measured (`data_2026-12-26_fights/together.py`): who stood within 450 of a tank when it died near an enemy tank
| | tanks lost | friends near | enemies near | outnumbered | friends still coming (450-1500) |
|---|---|---|---|---|---|
| 3:00-7:00, UPG v the user | 10 | 0.9 | 4.9 | 80% | 4.9 |
| 3:00-7:00, Blitz v the user | 6 | 1.2 | 3.3 | 66% | 3.7 |
| 3:00-7:00, v5 playing alone (5 games) | 29 | 3.4 | 3.3 | 27% | 1.1 |
| 7:00-10:00, the user (5 games) | 125 | 9.5 | 7.2 | 34% | 9.0 |
| 7:00-10:00, v5 playing alone (5 games) | 225 | 13.5 | 10.7 | 29% | 18.0 |
| **7:00-10:00, v5 v the user (1 game)** | 41 | 5.3 | 12.7 | **80%** | **13.7** |

- Holds for UPG and Blitz.  Not for v5 v NEEDS / UPG / Blitz.  It IS how v5 loses tanks against the user, 7:00-10:00: enough units in the area, not at the fight (8:20: 3 at it v 12, 18 more on the way).
- Limits: one game of v5 v the user; small counts before 7:00; the side that is winning has more company when it loses one; looks are 3 s apart.

## v5's own rows at 8:20 (`flank_guard.lua`, the raid defence)
"flank fight 16: 7 raiders worth 62 (7 of them out of sight), 15 of ours worth 124, 110 of it there".
- "There" = within JOIN_R **900** of the raid's middle.  A Gator shoots 230: 900 is ~8 s of driving, in a string.
- 7 raiders known, 12 at the fight.  It starts at 0.9 x what is KNOWN.
Likely cause, not proven: the count of who is there.  To try: count only those near enough to shoot with the first ones; the first ones step back toward the rest until then (moving, never a wait at a spot: seconds).

## The hurt unit's step back (arena, 600 even fights, `skirm.lua` "pile" cfg.back)
4 v 4, 6 v 6, 10 v 10 Gators, and 4 + 2 scouts, 30 fights each.  Margin in health, % of our starting army:

| control | margin |
|---|---|
| as now (all at 0.85 x range) | +4.0 (+- 1.8) |
| under 60% health: 0.97 x range, still shooting | +9.8 (+- 2.0) |
| under 60%: 1.12 x range, out of it | +11.0 (+- 1.7) |
| all by health, 0.80 to 0.97 | +10.5 (+- 1.7) |

About 6-7 points better; the three versions cannot be told apart.  The arena's enemy only drives at the nearest.  A small extra, as the user says: after the first point.
