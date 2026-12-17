# Open questions and hypotheses

Status: `queued` (written down, not studied), `studying`, `answered` (link to the study / principle), `parked` (not now, and why).
The user's points go here first, one entry each, in their words; then they are studied one at a time (`README.md`).

## Queued (from the user's notes, 2026-12-16)

1. **Brute contest control.**  "you are kind of going in and out standing still and fight commanding is not it"; "fight a little pull back to
   let rezed units join max like 5 seconds then fight again ... until 2x local advantage and then push further until critical mass is lost";
   "max 4 deep".  `bar_framework/contest.lua` was written for this (bursts / regroup / push / fall, lines of 20 x 4 as wings).  Open: does it
   fight in bursts in practice; do wings help or split the group; how does it compare with the user's MOVE-only, always-moving contest?
   -- status `queued`.
2. **The contest group pushed into the enemy base and died (t1g_48i 7:39-11:00).**  See `studies/2026-12-16_contest_push_into_base.md`.
   Uncommitted change (not yet run): targets need 1.2x the defence in time, the current target is re-checked every 3 s, the fallback is to hold
   0.45 of the way, the defence no longer borrows contest units.  -- status `studying` (experiment not run).
3. **Why is the fire rate low in real fights?**  Bot 0.12-0.57 vs the user 0.48-0.77 (tracker `fire_duty`).  In the arena a blob of 100 fires
   ~0.55, a line ~0.69.  Is the in-game gap the formation, the target switching, the "aiming" share (0.12-0.37 in games vs ~0.12 in the arena),
   or set targets on things out of range?  -- `queued`.
4. **The late eco race.**  t1g_48b and 48h were lost after the bot led: T1G's income ran away from ~12:00 (14:00 794 vs 1316; 20:00 2.8k vs 5.8k)
   while our army was bigger but did not hit their eco.  What does T1G do at 12-16 min that we do not?  -- `queued`.
5. **The defence held every Incisor (t1g_48g 11:00: COVER 52, no raid group).**  How much of the army should defend, and from what?  -- `queued`.
6. **Raid hesitation at 7:30 (t1g_48f).**  A group turned toward the middle then back out to the flank -- it merged into another group.  Should
   merges only go to groups heading the same way?  -- `queued`.
7. **Commander kills.**  The pincer (two arcs, one unit per bearing) -- does it actually reduce D-gun losses and speed up kills?  Needs a game
   where a group gets to an open commander, or an arena scenario with a D-gunning commander.  -- `queued`.
8. **What does T1G do that wins the games it wins?**  Read its side of a lost game the same way as the user's replays.  -- `queued`.

9. **Where does a front saturate?**  (`concepts.md`, combat width)  Arena: the same units in 1 / 2 / 3 / 4 / 6 rows over a fixed frontage, and over
   wider / narrower frontages, for a direct-fire unit (Incisor, Brute) and an arcing one (artillery / missiles) -- fire duty, no-target share,
   damage.  Does the saturating depth depend on the weapon type as expected?  -- `queued`.

## Answered

- (none yet in this format; this session's earlier findings are in `principles.md` with their sources)
