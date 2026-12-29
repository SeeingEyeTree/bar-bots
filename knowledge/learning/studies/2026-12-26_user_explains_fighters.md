# The user explains their own moves (mirror game 2026-12-25 15:40, replay `2026-12-25_23-40-26-364`)

I listed moments from the user's order log; the user watched the replay and said why. Quotes are the user's, shortened. "Checked" = compared with the replay data.

| Time | What they saw | What they did and why |
|---|---|---|
| 5:44 | ~8 enemy Shurikens | "they must have less figs since they spent recorces and lab time on thos shuriken" |
| 6:03 | enemy Shurikens in the middle, 0 own fighters | Gators pulled back: "you can't go forward when you know there is enemy air and you have no respons to it"; if they die, the wrecks lie nearer our side |
| 6:30 | enemy units down the middle | army split in two halves round it: hit both sides, or close on the centre |
| 6:36 | 7 Shurikens against 4 | fighters sent in and after them. "if they kill the shuriken and die it does not matter"; better still: back once they are chased off. *Checked: 3 Shurikens and 1 fighter for 3 fighters* |
| 7:10 | a big fight for the time | everything goes for the reclaim: ~1k metal, with armies of 3.5-4.5k; enemy rez bots chased off, own brought up |
| 8:19 | Twin Guards and Pounders setting up | Shurikens stun them so our cons can move up; fighters protect the Shurikens. Noticed after: 5 fighters idle over Shurikens stunning scouts nobody came to kill |
| 9:08 | our ground units going in at the top | 17 fighters there, up and round: less AA, and unseen, so the enemy is more likely to send its Shurikens in. *Checked: 6 Shurikens, 4 fighters, 3 air cons for 3 fighters* |
| 9:22 | Shurikens arrive to stop the raid | raid back "one tempo" so the fighters arrive first |
| 9:40 | not looking | 13 fighters lost with their backs to the enemy's: "turn around there" |
| 10:05 | the ball is gone | pause, stand in the middle (nearest to both sides) by Banishers with AA. Enemy fighters at the top are left: "not accompishing anything being there"; a flak truck kills them for free |
| 10:41 | a ground raid goes in; some T2 fighters | a quick pass: kill the Shurikens and get out. *Checked, 10:40-11:20: 13 Shurikens and 16 fighters for 20 fighters* |
| 11:30 | Shurikens in the middle; raid at the top | middle left to the Banishers; not over a flak truck unless it lets a game-winning raid in; fighters to the bottom: "we were showing figs at the top a lot so they likely have moved gound based aa up there" |
| 13:20 | - | flies over to kill air cons and to see. Wasps should have trimmed the back of the base, not dived the commander by labs that can print AA |
| 14:30, 15:34 | 6 flak trucks on one side, scouts beside eco with T1 AA only | Wasps go "where they have enough numbers to overwelme the aa", never into the flak known |
| 15:55 | same | everything to the other side, where the AA is light |

## What it teaches
1. **Units have objectives, not positions.** "I just had obectives insted of princples and was able to zoom out and look at the map."
2. **A fighter's worth is what it stops from shooting the ground.** Trades between fighters alone mean nothing; fighters over nothing are let be.
3. **What the enemy has bought says what it cannot have.** Many Shurikens = few fighters.
4. **Speed is the choice of the fight:** "you can bring 11k metal to a fight if you don't like it you can just leave and attack a softer target." Show force on one side, go in on the other.
5. **Arriving is a matter of tempo:** the raid waits a moment so its cover is there first. (Not a gather step: seconds, for a named arrival.)
6. **No answer to their air = no advance.**
7. **Stun only what somebody comes to kill.** Otherwise Shurikens and their cover are tied up.
8. **After a loss, slow down one beat** where both sides can be reached.

## The bot against this
- 74 of 96 fighters it lost were Shuriken escorts, each on its own FIGHT order. The user's fighters: 68% in one group (8:00-13:00), the bot's 57%.
- First change: one ball with a job (`fighter_ball` JOBS, `stun_wing` ESC_BALL), questions #281. The other points are #283-#289.

## Thought through (after the user: "I think you moved to fast"; no code until the user has answered)
- **Scouting is for what they cannot have.** Checked: at 5:44 the bot had built 9 Shurikens and 0 fighters, at 6:36 9 and 1. The user's reading was right both times. The bot's `enemy_model` only adds up what was seen: "none seen" and "cannot have any"
  look the same. Missing: lab time and metal of their air labs, less what was seen. Scouting also says where they are NOT (9:29: 6 fighters at the bottom, so the top was open).
- **Who holds the air over a place decides what the ground does there.** Theirs: not forward, stay where the wrecks are ours. Ours on the way: a few seconds. Ours: in, keep moving, trim. Just lost: the middle, by AA.
  No rule found in `gator_group` / `early_pair` that looks at enemy aircraft.
- **Raid and fighters are one plan:** side with few units, little AA, no fighters -> fighters round the AA, unseen -> stand near the raid outside AA -> hit the Shurikens, leave -> next time the other side. The bot picks both places separately.
- **Order to build (proposed):** 1 what fighters they can have; 2 who holds the air, per side; 3 raids and fighters choose a side together, fighters first; 4 the flying (round, leave, swap).
- **Asked:** how "enough" fighters is judged (17 v 11 at 9:08, 20 v 15 with some T2 at 10:41); whose the 5 idle fighters at 8:19 were.
- **What the first try (`fighter_ball` JOBS + `stun_wing` ESC_BALL, not committed) misses:** it follows Shurikens already striking (arrives after them), flies straight, picks no side, reads nothing of the enemy.

## The user's answers (2026-12-26), which correct the plan above
- **No model of what they can have.** "I would only try and predict in the very early game, the branchs of what can happen expand very fast ... Just use the information of how many we have seen on the map at once." (5:44 was hindsight.)
- **Where they are not** is worth using: it "only depends on what is actually true in the game".
- **Fighters are second, not first:** "you hold them on the right side of the map but only send them in if the enemy responds with air to ground."
- **First ask whether the group needs them:** "If there is enough ground based aa with the group you don't need to send the figs in".
- **Enough = about even:** "you don't care about losing figs as long as you kill air to ground"; "I mostly count Shurikens and accept losing figs". To be measured in the arena.
- **8:19: the 5 idle fighters were the BOT's**, sent as escort to Shurikens stunning scouts. The user left them: those scouts could not have done much anyway. And the scouts "should have been dead but for some reason a unit was never sent over there".
- **First try, four games (JOBS + ESC_BALL, taken out):** fighters lost 32 v theirs 40 (before 23 v 31), own Shurikens lost 26 (before 16).

**The rule:** hold on the raid's side outside AA; go in when air-to-ground is on a group whose own AA is not enough and we are about even; out again when it is gone.

## Measured in the arena (~1,270 fights, `combat_arena.py --set wasp`, control `figs`; data in `knowledge/combat/figs_2026-12-26/`)
**How many is enough:** our fighters against half of ALL their aircraft there (Shurikens + fighters). Under 0.5: 33% of the Shurikens die; 0.5-1: 72%; 1-1.5: 96%; over 1.5: 100%.
Straight at the Shurikens beats killing the fighters first (12 v 10 Shurikens + 16 fighters: 83% of the Shurikens against 68%).

**Alt move (user: "Did you check the alt move command in game"):** it is the engine's box formation, not a widget. Each unit gets its own spot: 16 fighters = two rows of 8, 64 apart, facing the way they fly. A plain move sends all to one point.
The user made 124 of them in the mirror game, all fighters. Won / Shurikens killed / ours lost, 16 fights a cell:

| | target each Shuriken | fly through, one point | fly through, alt box |
|---|---|---|---|
| 16 v 10 Shurikens + 8 fighters | 100% / 100% / 3.5 | 62% / 95% / 8.8 | 94% / 99% / 4.9 |
| 16 v 10 + 16 | 69% / 96% / 8.4 | 38% / 89% / 11.6 | 75% / 98% / 5.6 |
| 24 v 10 + 16 | 100% / 100% / 3.0 | 62% / 94% / 15.1 | 100% / 100% / 3.6 |
| 24 v 20 + 16 | 88% / 98% / 11.8 | 6% / 83% / 22.9 | 62% / 96% / 17.7 |

One point is the worst way, and it was the bot's. Widget orders to a list of units do not get the box: the bot works out the spots itself.
**Coded from this (`fighter_ball` RAID, `stun_wing` ESC_TAKE).** Expected before the games: fewer of ours lost as escorts, fewer of our Shurikens lost or no more than the 16 of the baseline, about the same number of theirs killed.
