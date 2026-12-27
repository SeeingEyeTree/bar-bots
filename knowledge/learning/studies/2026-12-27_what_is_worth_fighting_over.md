# What is worth fighting over: a value map (#355, 2026-12-27)

**Status: built, the Value button of the Ground Maps widget (same day): Growth / Stands there / + reclaim. No bot uses it.**

## The user
> "I think the most important thing we need is to know what areas matter the most to fight over."
- **The edges of each base:** cons work there, eco and infrastructure stand there. "If you control the area around their base you don't even really need to kill anything, you just slow down the expand and expand freely on your side."
- **The edges of ours,** to expand as fast as needed. 1.3k is about the range of a Catapult or an Arbiter: units safe there can chip at the eco (slow, not the aim).
- **Cons and nanos further up,** either side's: killing theirs, keeping ours alive.
- **Reclaim:** to have it and to deny it. 2k reclaim is a 4k difference by who gets it.
- "Control closer to valuable things is more important." The map should say what to fight over and in what direction.

## Checked (36 recorded games; `data_2026-12-26_clock/value_facts.py`, `value_edges.py`)
- **1.3k fits:** Arbiter 1,210, Negotiator 1,310, Catapult 1,350, Tremor 1,470.
- **The next building goes on the edge:** 93-96% of new eco stands within 300 of eco that was already there, under 1% further than 700.
- **Does holding an edge slow it?** New eco within 500 of an edge in the next minute, 1 = that side's usual edge:

| Their enemy's tanks within 1,300 | Edges | Builds | Of what stands there, lost |
|---|---|---|---|
| none | 13,599 | 1.07 | 4% |
| weaker | 1,963 | 0.77 | 6% |
| even | 690 | 0.66 | 16% |
| stronger | 644 | 0.57 | 43% |

  But those edges built less the minute before too (0.67). Of edges that were growing, the pace kept: 92% with nobody there, 79% with the enemy stronger. Where the enemy was stronger and nothing died, no slowing seen (38 edges, too few). So **being there slows a little, killing the cons and buildings does most of it**. Most of these sides are bots, and a bot does not stop building because tanks stand near; a person may. Expected 0.6 or less even with nothing lost: WRONG.
- **Whole base:** no slowing to be seen; one edge under pressure does not stop the others.
- **Reclaim grows with the game:** metal lying about 400 at 4-8 min, 3,400 at 8-12, 8,000 at 12-16 (most 29,000). About 40% of it in the middle.
- A con is worth most early: ~2,450 metal by 8:00 if killed at 4:00, ~440 at 6:00 (#280, eco_sim).

## The user's answers
- Room to grow: yes.
- Not time: **"what percentage of your investment it is, not time".** With 50 cons and 1k metal a second, one con or 400 reclaim matters little; 25 cons or 20k reclaim still would. An aggressive early game makes the clock useless.
- Wrecks to come: yes, "if you take a fight there will be reclaim and you want to be ready to get" it.
- **Start with what is valuable;** where to fight follows: tiles closer to valuable things you do not control.
- **Ours a little higher.** Protect our base first, then try to do equal damage on the other side. Defending gives the fight on our side: the reclaim is ours and our units travel less.
- **Labs, nanos and the commander are the most valuable,** only hard to kill with assault units (labs: an endless stream comes out). Close enough, a long range unit might be made for them. So hard to kill is not the value map's business.

## The map (`GM.Value` in `bar_framework/ground_math.lua`, `GP.Worth` / `GP.Heaps` in `ground_picture.lua`)
- Every price is `value_weights.lua`'s (the user's of October), as a share of all that side has. What we know of theirs counts as at least half of ours.
- **Room:** 2.1 x a minute of its mex income (771 side-minutes; that is 15-25% of all it has, every minute), spread over the free ground at the edge of its eco.
- **Wrecks** count for us and against them: metal / ours + metal / theirs. **To come:** where tanks of both stand near each other, 0.45 x the smaller side, up to 1,800 (1,255 places).
- Ours x 1.25 (a guess for "a little"). A tile is worth all that is near it: whole at 0, half at 1,300, nothing at 2,600.
- Drawn: glow = close to value; filled = what stands there; hollow = room to build; green = wrecks.

## Checked
- **Where new fights start** (365), among the ground both could contest: middle rank 0.69 (0.5 = chance, 1 = the most valuable), 53% in the best third (chance 33%). Expected over 0.6: right. The user's games alone 0.59 (78 fights), weaker. (`value_where.py` on paper, `value_lua.py` the game's own code)
- Reach 1,300 / 2,600 / 3,900 / 5,200: 0.67 / 0.70 / 0.71 / 0.63.
- This says fights happen near value, not that fighting there wins.
- Where a side builds next: all rules did about the same once spread (0.67-0.74), so the simple one stands.
- Engine playback to 8:50: no errors, slowest frame 9 ms.
- Picture: `data_2026-12-26_clock/maps/value_mirror_1200.png`.

## Without reclaim (same day)
**The user:** "With reclaim I think it will always say just fight in the same spot." A fight leaves wrecks, the wrecks make the place worth more. So the map now starts without them (nor those to come); the button "+ reclaim" puts them back.
Where new fights start: 0.70 without, 0.69 with: they told nothing extra. Picture: `maps/value_no_reclaim_mirror_1200.png`.

## Growth: what stopping them is worth (same day)
**The user,** on their second mirror at 10:48, just before their raid went in: "It is correct but wrong." The map gave the place 15% of the value. "If I kill the expanding cons over there, they can't build eco for ~30 seconds and we can ... I will just keep attacking that spot and never let them rebuild ... the game became unrecoverable but I was only attacking 15% of their value. This is a good static view but it does not show how to progress the game or the real value of expansion. **I would nuke the 50% or attack it with artillery but never try and attack there** ... if you stop the enemy expanding the game is over even if you just killed a little bit."

**That game** (`growth_case.py`): they added 2,500-2,800 of eco every 30 s before the raids, 200-900 after 9:30. The 11:00-11:30 raid killed 14 of 30 cons. Mex income 9:30 -> 12:30: theirs 327 -> 242, the user's 559 -> 1,122. Of the ~54k they were short of their own pace by 12:30, **12k was killed and 42k (78%) was never built**.

**All recorded games:**
- **How long does it stop them?** (`growth_stop.py`) After 20-35% of the cons die in 30 s a side builds at 0.59-0.34 of its usual for 3 minutes, though only 3.8% of its eco died (8 times). After 10-20%: 0.87-0.73 (34 times, but it was 0.86 before too).
- **What gives the lead 3 minutes later?** (`growth_stop2.py`, 218 side-minutes) With army ratio, value killed and cons killed counted together: 10% more of their cons killed goes with a 22% bigger eco lead; value killed adds nothing (-7%).
- **What a stop is worth:** eco grows ~54% a minute at 4-6 min, ~30% at 8-14. A 60 s stop = 1.27-1.54 times the lead, 180 s = 2.1-3.6 times. This is arithmetic from the growth rates, not measured on stops.
- **Where does the next minute's eco go up?** (`growth_where.py`) Rank of the place (0.5 = chance): last minute's new eco + cons 0.84, cons beside eco 0.71, worth of what stands 0.60.
- **Limits:** associations, few cases of big con kills (8 and 13), and most sides are bots.

**The Growth view** (`GM.Growth`, now what the Value button shows first): a tile's share of a side's growth = half the eco finished there in the last minute, half the cons with eco beside them. Tiles beside a lab with 4+ nanos are drawn hollow and named "by labs": nuke or artillery, not tanks; theirs are left out of the glow. 4 nanos and 800 are guesses.
- Second mirror 10:48: the place the user raided **15% by value -> 47% of their growth** (4 cons as we saw it); their core is the hollow part. `maps/growth_mirror2_1048.png`.
- First mirror 10:18: their back edge 52%. 28 tanks went round toward it. `maps/growth_mirror_1018.png`.
- **Do raids that go where Growth points do better? Not shown** (`growth_raids.py`, 88 raids that reached their eco). A raid at a place with more growth did not slow them more (x1.03 a step, 90%: 0.82-1.14). Expected 0.1-0.2 slower: WRONG. But only 7 of the 88 went where 15%+ of the growth was, none to a place like the user's 47%, so the recordings can hardly tell.
- What does show: **a raid has to kill the cons.** Eco they build in the 2 minutes after / before: 0.77 where the raid killed 20%+ of the cons (21 raids), 2.21 where it killed under 5% (46). The bigger our army, the more they are slowed (x0.76 a step).
- A bot must notice itself which buildings are new; the widget is told by the game, also about theirs when it was just scouted.
- Engine playback to 10:20: no errors, slowest frame 20 ms (the Control map's), Growth 8 ms.

## Growth and raid: the Go map (#357, same day)
**The user:** "We want to raid the enemy growth and protect our own." `GM.Aims`, the Go button. Orange = their growing places, red = ours; full = the other side's party (3+ assault units) gets there and has 8 s or more before it is outgunned, hollow = not. Places beside working labs are left out on both sides.
- **GO**: the most growth for the way: share / (seconds there + 20). **GUARD**: ours that they can reach, the soonest first.
- "air!": the other side's Shurikens can stop that party there (1.1 a tank, after fighters and AA).

**The Raid map was fixed first** (#354): their labs are not counted any more, all our other tanks hold the middle (it was only the assault units), amber = their Shurikens can stop it.

**Checked, 36 games, 1,572 moments** (`go_guard.py`, `aims_check.py`; everything known, no air):
- **When:** does an attack kill eco or cons there in the next 90 s? Told 0.75 by the share that is open (army ratio 0.71); the user's attacks 0.80 v 0.68. 10%+ open: 39% hit; less: 9%.
- **Where:** kills within the first GO place 68%, chance 54%. Expected 0.70 for the place: WRONG. Attackers hit what is **nearest** (0.76), not what grows most (0.56). So the map says where it pays, not where they will go; the three GUARD places did no better than chance (73% v 81%, 51 moments).
- **Paper run, the user's 23 older raids of 3+ assault units** (`go_v_user.py`, `go_v_user_ways.py`): 14 never came near a growing place (outposts, or a fight in the middle). Of the 9 that did, 8 passed a named one. The three places cover most of the growing ground, so that proves little.
- **Second mirror, 8:39 and 10:48:** GO names the place the user raided (60% and 43% of the growth); from the other side GUARD names the same back edge. `maps/go_mirror2_0839.png`, `go_mirror2_1048.png`, `guard_mirror2_0839.png`. This is the game the Growth idea came from, so it is an example, not a test.
- Engine playback to 10:20: no errors, slowest frame 8 ms.

## Open
- Nanos are 26-41% of all a side has by these prices (a nano = 5 x its metal), so they pull hardest; wrecks are about 1.5%.
- The commander is 25,000 whatever the size of the game: 42% at 4-6 min, 4% at 12-16.
- It does not know yet who controls a tile; the next step the user described is value x not ours.
