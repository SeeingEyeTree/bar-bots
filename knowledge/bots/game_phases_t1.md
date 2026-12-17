# T1 game phases, the window, raids vs contests (the user's rules, 2026-12-16)

How the user plays the T1 phase on Full Metal Plate, as said in the CORE_v5_NEEDS sessions of 2026-12-15 / 16.  The bot's pieces that follow
these rules are named after each one.

## The phases

1. **Early raid and defend** (start to ~7-8 min).  Incisors (and the opener's Grunts) raid and defend; they are fast, so they catch raids and
   keep up.  No contest units yet.
2. **The window** -- the user: "when most things are defend and there is at least one raid on the other side"; also "we have one raid going,
   everything has been defended and we have good information that there is not any enemy coming very soon" (game t1g_42a, 7:30).  It is a
   game state, not a time: it usually comes at ~7-8 min.  In it:
   - sneak out eco: more cons, their labs and nanos on high builder priority (macro `ECO_WINDOW`, the share machine's `eco` node);
   - start the **contest**: production moves to contest units (Brutes in T1), raiding drops to ~20% of the army spend
     (needs `CONTEST` with `START = "window"`: area_defence covered for 20 s and at least one raid group past the middle of the map,
     unit_runtime `mb.raidsOut`; 6:00 floor, 10:00 at the latest).
3. **Extend T1** as long as T1 can still spend: "you kind of only want to start t2 when you can't spend on t1" (a T2 lab is ~3k metal that
   could be mexes).  nano_cols `NC_T2_ONLY.LAB_FLOAT`.

## Two needs in T1: raids and reclaim contests

- **Raids: Incisors.**  "gators should only really be used for raiding and defending since they are faster and can catch up/keep up."  Raid
  the flanks / expansions (click_army FLANK_DIVE), not down the middle.  Dives want a 2x local edge counting what reinforces (TIME_DEF RATIO 2).
- **The contest: Brutes + rez bots** (heavy_push with `TARGET = "contest"`).  "brutes trade very well into everything and they work better as a
  group since they can shoot over each other."  Their job: **create reclaim by fighting and hold the field.**  "You always need to be testing
  and fighting ... the group up is good but it is only about keeping a critical mass alive you still always need to be fighting."
- **Reclaim is the comeback and snowball mechanic.**  Rez bots heal the contest group and mostly RESURRECT on the field (new units right at
  the front); reclaim comes in short bursts -- to pay for tech (e.g. ~3k for the T2 air lab), when the field piles up, or when the group is
  clearly stronger -- and stops when the group is thinning (heavy_push REZ `RECLAIM`).

## The user's own reclaim fight (Mariposa, 2026-12-16_07-22-36, the user = IamTree, team 1; `rez_study_log.lua`)

Behind ~100% in army at 7:30, the user had 2 rez bots at 7:00, 6 at 10:00, 20 at 14:00, nearly all on RESURRECT (one reclaim burst at 6:00).
187 units / 24.5k metal were raised in a 16-min game with 42k metal produced -- ~4k a minute at 14-16 min, about the whole income.  The bots
worked their own side first, then followed the fight onto the middle field (5-8.5k metal of wrecks there at 12-14 min).  The opponent had no
rez bots until 12:00.  Army 1.3k vs 2.7k (7:00) -> 13.3k vs 4.5k (14:00) -> won.

## Units in a fight: shoot all the time

The user: getting the fire rate to at least 70% (units with an enemy in range that are reloading).  Arena (2026-12-16): blobs of 100 fire
~0.55 whatever the orders -- mostly "no target" (lasers do not pick a target through friends); a 1-deep line abreast at 0.95x range fires
~0.69 and beat an equal blob in 18 of 18 fights.  Tracker `fire_duty` / `fire_notgt` / `fire_blocked` / `fire_aim`.
