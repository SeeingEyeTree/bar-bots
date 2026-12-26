# Draft plan: tracking, raids with a life, what next (2026-12-26) -- for the user to change; nothing is built

User: "To do this right a whole new system that does not exist yet would need to be added really and you can't do that well in one step.  Just take it slow."

**The idea.** Today each part orders its own units by what it sees now.  The user follows a few enemy groups and a few of their own, and for each asks: what does this open, who is coming, is it worth more alive.

| Part | The question it answers | From the user |
|---|---|---|
| A. Enemy groups | where is each group, what is it worth, where can it be in 30 s, when did we last see it | "keep track of the enemy units so you know where to reinforce" |
| B. Openings | what is open, how long until an answer comes | the bot sees the open ways already; missing: units that follow it up |
| C. A raid's life | in, kill, out when they come, on until they stop chasing, round, in again elsewhere, fighters ready | the drawing at 12:51 |
| D. What next | after each fight: eco, next fight, reclaim, help at home, or leave | "open season"; "keep them alive" |

**Steps, one at a time; the next one only when the user agrees**
0. More information: the camera; v5 after a won fight; the user's words on early tracking.
1. A as a watcher: it logs, it orders nothing.  Check: played over the recorded games, how far is a group from where it said?
2. B and C on paper: at the user's 18 raids, does it name the same place, and the same moment to leave?
3. One raid group, one game type.  Measure: raids of 400+ metal a game, what they kill, how many live.
4. D for that group.  Then more groups.  Then defence from A: meet what is coming, together (#302).
Later: a learned estimate of a fight in place of hand-set numbers.

**Rules that stay:** no gather steps; every system that orders units goes through `war_state.lua`; off by default.
**To check in step 0:** what the modules there already do (`enemy_intel`, `enemy_model`, `raid_watch`, `open_way`, `split_off`, `gator_group`), and which of them it would replace.  Not a tenth system beside nine.
