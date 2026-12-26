# Same fighters on both sides: why does one side win? (user 2026-12-25)
Replay `2026-12-26_03-15-41-768` (user's own test: 20 v 20 and 25 v 25 T1 fighters, 9 fights). User: "most of the time one side was able to win with a decent margen and I have no idea why".
Recorded with `figobs.lua` (place, facing, reload, target, shots, hits per fighter), read with `figan2.py` / `figan3.py`, then 672 arena duels (`--set wasp`, control `figs:duel=1`). All in `knowledge/combat/figs_2026-12-26/`.

## Facts
- A T1 fighter has 156 hp, a missile does 125: **two hits kill**. Reload 0.9 s, range 680. A hit fighter still flies ~3 s as a wreck.
- Every fight: a head-on pass of ~4 s (a third to a half die on both sides), a turn, a second pass that ends it.
- Team 0 was flown by hand (alt moves, up to 5 a second); team 1 had one FIGHT order 10-27 s before and nothing more. Lost, team 0 v 1: 16-20, 20-15, 19-19, 20-12, 25-11, 25-16 (both FIGHT), 25-20, 13-17 (25 v 17), 9-8 (10 v 8).

## Why
- **Shots per kill: 4.4-8.1 for the hand-flown side, 2.7-5.8 for the other, worse in all 9 fights.** In the first 1.5 s 20-39 missiles went at 2-6 targets. The engine lets each fighter pick its own target; side by side in a box they pick the same ones.
- The box brings all guns at once (20 of 20 against 5 of 19 one second in, 4:01), but most of that volley is overkill, and then all reload and turn together.
- The last volley shows it: 7:04, ATTACK on one fighter with 20: 39 shots at 2 targets, then nobody turned back in time; 6-9 of 11 of theirs had a gun on somebody, 0-1 of ours.

## Arena, 20 v 20, 24 fights a row (margin = ours left - theirs left)
| ours | v a tight box on FIGHT | v strung out (3 wide, 200 apart) on FIGHT |
|---|---|---|
| alt box, moves through them | 0 of 24 ahead, -7.1 | 0 of 24, -6.4 |
| all to one point | 1, -7.6 | 1, -4.6 |
| tight box, FIGHT | 8, -2.1 | 0, -7.5 |
| strung out, FIGHT | 19, +5.1 | 14, +0.7 |
| tight line (20 wide, 64 apart), FIGHT | 22, +7.3 | 2, -7.8 |
| **loose line (20 wide, 200 apart), FIGHT** | **24, +15.1** | 10, +0.4 |
| strung out, two fighters to a target | 15, +3.6 | **22, +6.2** |

- **200 apart, not 64.** Loose beats tight whichever the shape; loose against loose is even.
- **FIGHT, not MOVE.** On FIGHT each fighter turns after its own target; on MOVE they fly on past and shoot only what is in front.
- **Luck is big:** with both sides the same, a single fight ends ~6 fighters either way. 9 fights show the direction, not the size.
- The alt box is still right against Shurikens compared with ONE point (`2026-12-26_user_explains_fighters.md`): they do not shoot at fighters. Against fighters it is the wrong shape.

## For the bot (not coded)
`fighter_ball` RAID ends its moves in boxes 64 apart (BOX): wrong when their fighters are there. Next: 200 apart, FIGHT once fighters are within ~1500, two to a target where it can be handed out. Untested: loose line with two to a target; Hawks; fighters over Shurikens.
