# The user explains their own moves: the opening and closing it out (v CORE_T1G_NEEDS, replay `2026-12-26_05-51-27-241`)

The user played this game and wrote the walk-through unasked.  Quotes are theirs.  "Checked" = the replay and both logs.  Points: #299 (where to fight, what next).

| Time | What they saw | What they did and why |
|---|---|---|
| 2:55 | the first enemy building | "the instant I see any enemy building I pull all the scouts to where they spawned" |
| 3:23 | Grunts walk at the scouts | back a little; "the instant I see the grunts start going back I bring the scouts back in".  Two pairs on different sides: they must place units, and look, in two places |
| 3:55 | - | the forward Gator back while the one behind it closes in |
| 4:12 | they want to fight | "I bring everything together to win and crush the fight" |
| 4:18 | the fight | Gators first, "so they get shot by the grunts then the scouts join the fight to add dps"; "I also just have more av" |
| after | their army is dead | "I know it is open season so I go straight to trimming the eco".  *Checked: to 5:15, 892 metal of units (5 cons, 4 Grunts, 1 Gator) for 2 scouts; the game's own graph: 1.72k v 61* |
| 4:44 | one Gator comes | it can be won: the hurt Gator and the scouts back, the healthy one starts the fight |
| 5:07 | a Pounder | "it is very slow and I can just go around it" |
| 5:23 | nothing on the way for us, they can print units here | "they just need to keep running, and stay alive to keep the threat of them coming back".  *Checked: instead 3 Gators and 2 scouts lost 5:30-5:35, "out of ego"* |
| 5:38-7:00 | two Gators on the map | no fights: "be annoying and keep track of the enemy units so you know where to reinforce" |
| 5:46 | a hurt unit | "you keep all the units fighting you just pull the low health one back a tiny step so that when you engage the enemy the high hp ones get shot first" |
| 7:00 | busy with Shurikens elsewhere | "a large blunder": Gators left in a Pounder's range.  *Checked: 6 Gators to Pounders 7:05-7:14, 5 of them at one spot.*  Cost: metal goes to army, no pressure on their side, "defend for a tempo" |
| 7:40 | many Shurikens, no fighters of ours | "we are not allowed to play the game": small group hides in the corner, "there is no reason for them to die" |
| 8:20 | a raid on our side | crushed by "pulling in all the nearby units" |
| 9:25 | a real fighter count, theirs thrown away | "so we can play the game": the split-off groups go in, 3 places.  *Checked, 9:00-10:00: 5,921 metal for 2,103 (17 Shurikens, 14 Pounders, 12 fighters)* |
| 10:30 | their build power in offshoots | "~5k of it homeless": too far off to threaten, too far from the main fight.  Send everything at one spot and crush it |
| 10:40 | fighters with nothing to protect | in for a full look and their air cons; Banishers are their own AA.  Not over a lot of AA |
| after | the enemy collapses | 28 Banishers were "the wrong strategic call": they "create a lead through slow av cost effective trades", they do not close a game out; "you just send medium tanks everywhere" |
| 13:20 | zooms out: the bottom is crushing, the top (6k) is losing | the Wasps go to the top, where they are needed; then T1 lab build power (it cannot make what hurts Wasps); then the open commander |

**Income, user / bot:** 5:00 109 / 94, 6:00 194 / 138 (+41%), 8:00 475 / 238 (about double), 9:00 521 / 297 (+75%), 12:00 1,097 / 883.  Army at 9:00: 17.4k / 9.5k.
(User's side = the logger's own income figure averaged over 15 s, bot = the tracker's 30 s average.)

## What it teaches
1. **A won fight is a door, not a result.**  "I just killed the army so I know it is open season": eco at once, before the next units come out.
2. **Ask who is coming, on both sides, before staying.**  Nothing of ours on the way + they can print here = leave, even while winning.
3. **Living units are the threat.**  Once they can do no more there, they run, watch and come back.  Dying there gives the enemy its tempo back.
4. **Hurt units: a tiny step back, still firing.**  "Even at 1 hp they still do full damage."  Healthy ones first in line.
5. **Tanks first, scouts second.**  The scouts join once the tanks are being shot at.
6. **Two small threats on different sides cost the enemy attention;** a fight worth winning gets everything together.
7. **Air decides whether you may play.**  No fighters v many Shurikens = hide and defend.  Air won = every small group goes in.
8. **Homeless army:** what stands too far off to threaten or to help does not count.  Attack where most of theirs is homeless.
9. **Banishers make a lead, medium tanks cash it in.**
10. **Look at the whole map, then send the fast force to the place that is losing.**

## Against the bot's code (read, not tested)
- 5 is there (`early_pair.lua` FightStep: the scouts wait behind the lead until it is in range).
- **4 is missing** in FightStep and its battle line: nobody's place depends on their health.  `HpFrac` also counts a hurt unit as weaker (down to a quarter), so a group of hurt Gators thinks it has
  less gun than it has.  Right for how long it lasts, wrong for what it shoots.
- **2:** the fight is weighed by what is in sight.  Who arrives in 20-30 s is not asked, and in the user's nine games that raised the prediction from 0.73 to 0.81 (`2026-12-26_where_the_user_fights.md`).
- 1, 3, 8, 9, 10: not checked yet.
