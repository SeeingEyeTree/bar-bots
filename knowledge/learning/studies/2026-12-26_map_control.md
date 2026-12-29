# Getting control of the map (2026-12-26, #319)

> **Prices corrected 2026-12-26 evening:** every "eco lost / killed" number in sections 6-11 is too high (a nano was counted at 700 metal instead of 230, light turrets at 5,100-10,200).  The right ones are in section 14.

## 1. The user
> "Raid windows might be rare in even games ... it is more a fight for control of the map; if you get control of the map that can open the door to raids but you can't always do it.  Eventually map control can always be turned into a win somehow ... I am more interested in fighting for map control than how to get raids, since it is a prerequisite.  It does a pretty good job but it is more by accident that it does than by design."
> "It is not just the middle; you fight in the middle since it lets you swap to either side faster, but you are fighting for the most area near the enemy really.  The middle just happens to be the right spot."

## 2. Measured as
**Net ground** = the share of THEIR half we hold less the share of OUR half they hold.  Hold = if both commit there, we have more army 20 s after our first 300 metal gets there (`hold.py`).  18 recorded games, both sides, everything known.  Scripts: `control_history.py`, `control_fights.py`, `control_stand.py`, `control_buys.py`, `control_step.py`.

## 3. Found
1. **It is the prerequisite.**  Army about even (0.7-1.4), by how much of their half a side holds, eco worth 1,000+ killed in the next 2 minutes: under 5% held: 8% of looks; 5-20%: 12%; 20-40%: 50%; more: 57%.  Ahead: 40%, 75%, 80%.  At the same army ratio ground held still tells it (8 sd).  An association: who holds ground may be about to win anyway.
2. **What holds ground:** army ratio first (+19 points of net ground a standard deviation), speed close behind (+13; much of that is the Blitz games), how far forward the main group is and how much of the army is in it: nothing measurable.
3. **Spread holds more than one ball.**  The army as it really stood held about 15 points more net ground than the same army all at its main group's place.
4. **v5 gains ground step by step as well as the user:** of the places the main group could step to in 20 s, both go to one better than 67% of the rest (chance 50%, +-3).  At the same army ratio v5 and the user hold the same ground.  "A pretty good job" is right.
5. **And by accident:** a step gains +3 points; the best one +8 to +9 (in two halves +12).  Where a step worth 10+ points was open, the user took half of it or more in 53% (39 steps), v5 in 30% (46).  About 2 sd: likely, not certain.
6. **Where the best step is:** at the shoulders of the middle, ~960 off the straight line between the bases; v5's main group stands ~250 off it, the user's ~360.  It is NOT specially "sideways": a random place in reach is nearly as far to the side.

## 4. Tried and wrong
- "v5 loses middle fights when ahead because it brings only a part": no.  Ahead, the user has 17% of the army at the fight, v5 29%.  (In the middle, ahead: user wins 83% and kills 4.1 for one; v5 42%, 1.3.  12 and 14 fights.  The reason is not known.)
- "Stand where you hold the most ground near the enemy": always answers a place beside or behind their base, for it forgets that they walk past us.  Only the NET measure is usable, which is the user's "swap to either side".
- "Share of the middle third": even armies that held more of it traded worse after (0.56 for one); in part they are up against labs by then, in part it is the Blitz games.

## 5. The rule this suggests (not built)
Every 2-3 s, for the main group: of the places within 20 s that are ours, go to the one that gains the most net ground; stay only if none gains.  It is the control map already in the bot, asked "what if we stood there?" for ~40 places.  It replaces `front` ("nearest ground of ours to their base") in `CORE_v5_MAPS`.  Doors and fights in sight go first, as now.
**Limits known now:** they are taken to stand still; it does not see that a step gives up something of ours that is about to be hit; ground counts the same whether anything stands on it.
**Example to ask the user about:** `data_2026-12-26_clock/maps/step_v_UPG2_0945.png`, 59 units of v5's, even game: the rule goes up into the smaller enemy group and gives up the bottom, where 14 of theirs drive at our base.

## 6. The user on the example (v_UPG2 9:45)
> "You have to defend and control the area around your base first.  You never want to let anything ~1300 elmos near your base for free.  You need map control on your side of the map before you can try and get it on the enemy side ... at least with the majority of the units."
> "That was a big mistake I was seeing in the bots before: it was letting the enemy across the map and raid for no reason.  It saw the enemy units and where they were going, it just ignored them until they were too close."
> "I would only send the reinforcing units, since if you pull all those units back you lose a lot of map control.  Pulling units away from an area loses you some control, that is why it matters how much you split off to raid.  You can split off a raid group once you no longer need those units to control that area."

So the rule of section 5 was wrong in its first line: net ground treats a place near our base like any other.  In order: **(1) the 1300 round our base is ours; (2) who answers is who costs the least control to move: the units on their way, not the front; (3) push with the rest; (4) a raid is what is left over once the ground holds without it.**
**Expected of the recordings:** v5 knows of most groups that come in 15 s or more before they are within 1300, and had enough behind its main group to meet them in most cases, but meets them later than the user does.

## 7. Why known and unknown groups get in (18 games, then the two of 2026-12-26 v the Blitz bot)
A "group" = 240+ metal of their tanks whose middle comes within 1300 of our eco or build power.  Scripts: `intruders.py`, `intruders_read.py`, `ring.py`, `intruders_why.py`, `intruders_dots.py`.

| | the user | v5 |
|---|---|---|
| eco lost per group | 587 | 1,514 |
| known before it crosses the line (middle) | 32 s | 15 s |
| known in time, could be met, was not | 19% of the groups | 34% (46% of the eco lost) |
| came unknown (under 15 s) | 53% | 38% (43% of the eco lost) |

- **The map already tells it.**  All of the 1300 ours on the control map: v5 hurt in the next 30 s in 10% of looks.  A little of it theirs: 50%.  Over a quarter: 100% (13 looks).
- **Unknown = no radar out there, not "dots nobody read".**  None of the unknown groups had been a radar dot for 15 s.  The ring itself is 80-90% covered; the 1300 beyond it 13-30% (the user 40%).  A Blitz is first seen as it crosses the line, ~12 s from the buildings.  ROOT CAUSE: a band con builds a radar when none stands within 1400 of ITSELF; early every con is that near to the first tower, so the second one came at ~7:15, at the back.
- **Known and let in,** 23 groups, the guard's own rules run on them: 10 had enough free Incisors / Brutes that could have met them on the way they really took; 7 had too few or none in reach, then the guard sends NOBODY; 4 it left to the main group as "in front" and that did not come; 2 not counted as coming.
- **The guard goes home at 15:00** (`GUARD.UNTIL_S` 900, written for 12-minute games).  Game 1: five groups of ~470 walked in after it, met after 36 s or never, with an army of 40-70k; two of them cost 13k eco at 19:40.

## 8. The change (`CORE_v5_MAPS` only; both options off by default)
1. `line_crew` BANDS `RADAR_SEE`: a tower also where some place 1500 beyond the builder has no radar within 1900.  eco_sim, 3 seeds: first one 4:17-5:06 instead of 8:13-8:49, three by 6:05, income the same.
2. `flank_guard` `RING = 1300`: whatever is that near (or 12 s from it) is met, also a raid the main group let by; loose units first, also when they come up to 25 s late; of the main group only what is missing, and only in time; radar dots count as their likely type.
3. The guard stays on all game.

**Expected, one 20-minute game v the Blitz bot (games 1 and 2 are the "before"):** the 1300 beyond the ring covered 35%+ before 9:00 (was 13-21%); groups that come in unknown: before 10:00 under 3 (3 and 5 before); eco lost per group before 10:00 under 700 (1,110 and 980 before); after 15:00 every group met within 15 s.  Possible harm: too many units held at home, so the main group is smaller; read the `MAPS` and `[WAR]` rows for it.

## 9. The game (`CORE_v5_MAPS` v the Blitz bot, 20 min, commander killed 19:47; one game, against a bot we mostly beat: no proof)
| | games 1, 2 (before) | game 3 (after) | expected |
|---|---|---|---|
| the 1300 beyond the ring covered | 11-30% | 25% at 6:45, 42-53% from 7:18 | 35%+ before 9:00: about right |
| groups that got in after 15:00 | 7 (13,450 eco), 0 | 0 | met |
| groups unknown before 10:00 | 3, 5 | 6 | WRONG (under 3) |
| eco lost per group before 10:00 | 1,110, 980 | 1,420 (twice as much metal came) | WRONG (under 700) |
| eco lost per group 10:00-15:00 | 120, none came in | 1,490 | - |

What it taught:
1. **Towers at the edge buy ~10 s, not 30.**  A dot now shows 9-13 s before the line instead of 0-2 s.  Reach 2100 from inside the base is only ~800 beyond the 1300.  The user's 32 s come from units out on the map.
2. **At 6:09 we had two Incisors (240 metal) against 3,300.**  In all 8 recorded games v the Blitz bot we are far behind at 6:00 (240-1,700 v 1,700-3,600) and ahead at 7:30-8:00.  In this one the matching order came at 6:16 instead of 5:18-5:28: the scouts had seen 381 of their 1,700 by 5:30.  No guard can answer that; it is scouting and the opening.
3. (READ WRONGLY, see section 10: what stands there IS the guard's pack, called back by the change of section 8.)  **The guard sends too little, and the main group is never asked.**  105 packs were sent at raids of 4+: 38% were weaker than the raid; 5 took anything from the main group; 48 rows "nobody can meet" for raids of 4+.
   12:06 (`data_2026-12-26_clock/maps/ring_game3_1206.png`): the main group (10k of our 26k) stands in the middle at the edge of our 1300, about a dozen Blitz / Brutes come in over the top and are answered by 2-4 units at a time; ~5,000 eco lost from 12:24.
   The control map calls that ground ours, since the main group COULD get there; it did not go.  **Ground is only ours if somebody goes.**
4. Older bug seen on the way: in 7 of the last 26 games the second vehicle lab finds "no legal spot" from ~5:20 on, for minutes or for good (not from the radar: 6 of the 7 are from before it).  Not fixed.  Question #320.

**Open for the user (12:06):** who should answer the raid at the top?
## 10. The user on 12:06, and what the log says
> "I think you took the control 1.3k out too literally ... You control the area around your base with what labs can make, not units at the front; you don't need to keep them there.  If they are 4k forward that still means enemy units would need to run through them or take a much longer route around."
> "The units on the front should always try and be right at the edge of the area we control ... that 10k is afk, it is 3 tiles behind the line the map says we control."
> "We probably saw those units taking that path for at least 15-20 seconds ... 2 could have shifted up to slow them down, and 1 spreads out to cover the area.  If you do get into a spot like that the only solution is air."
> "Units need to be on the edge of where they are allowed to be, and respond if the enemy is trying to go around, but never chase."

Checked (`front_gap.py`, game 3): **right on every point.**  The group had left the line at ~11:20 (500-650 behind the edge at 10:40-11:10, 1,900-2,050 from 11:40 to 12:00).  The first of the raid at the top were on radar from 11:30, 36 s before the picture, and going round from 11:36.  We had the air: 21 fighters v 11, 9 Shurikens v 9.
**ROOT CAUSE: my own change of section 8.**  `flank_guard` RING took 1300 round ANY building, forward ones too: their whole army was one raid ("71 raiders worth 839"), and 56 tanks (8.9k) were called back to a point 2,000 behind the line to "meet" it.  The bot's real main group was ONE unit from 11:20 to 12:12.  Section 9 point 3 ("the main group is never asked") read it the wrong way round.

**Rule 2 (built, `CORE_v5_MAPS`):** (1) near the base (its middle + radius + 1300) only what the labs just made answers, nobody is called back; (2) the main group stands at the furthest edge of our ground; (3) `MAPS.LINE`: for each enemy group on its way to our base, the place where it would come onto our ground; no more of the front than it is worth, half at most, goes there along the edge, only if it is there first; it stands across the way, gives ground to something stronger, runs after nothing.
**Expected, one 20-minute game v the Blitz bot:** guard packs under 3,000 metal at any `[WAR]` row (were up to 15,000); main group in front mode under 700 from the edge; shifts happen (10+), most of them there before the raid; eco lost per group that gets in, 10:00-15:00, under 800 (1,490).  Before 7:30 no change expected (no army then, #321).

## 11. The front-line rule in games (v the Blitz bot; one game each, no proof)
**Game 4** (first version, `20261226_171243`, won 14:12 on their commander):

| | game 3 | game 4 | expected |
|---|---|---|---|
| biggest guard pack called home | ~15,000 | 3,295, mostly 0 from 10:00 | under 3,000: about right |
| shifts along the edge | - | 35 | 10+: right |
| eco lost per group that got in, 10:00-15:00 | 1,490 (7 groups) | 21 (4 groups) | under 800: right |
| eco lost per group before 10:00 | 1,417 (11) | 2,557 (6) | no change expected; it was worse |
| main group from its place on the edge, 8:00-12:00 | - | ~2,000 (by the truth 500-3,500) | under 700: WRONG |

**Why it is not at the edge: it keeps leaving to raid.**  From 10:27 to 11:15 the raid map sent the WHOLE main group three times at the same five buildings behind their base, "there in 28-41 s, open 8-10 s", while ~40 of theirs (11.7k strength) stood between.  It logged "0 known there": the check looks at the place, not at what stands on the way or what the front is holding.
Units lost while diving: 78 of the 126 in the log from 10:00 to 13:59, one after another on the same road (count of `lead N lost` rows, `dive` as the last look).  Each time the group is torn in two: the middle of it falls back behind the edge, the rest streams after.
That is the user's rule 1 not built yet: a raid party is split off only when those units are not needed to hold the ground.
Also seen: the posts were taken for groups in the middle, which are the main group's own, and left 2 units for the raid at the top.  Changed for game 5.

## 12. The user on section 11: three rules, and who may leave the edge
> "You need to be fighting at the edge of where you are allowed to, and you can't let the enemy step where they are not allowed to for free.  Also you can't have army value doing nothing, not covering a raid, creating pressure on the enemy, raiding etc.  Standing in an area you control changes nothing, but fighting at the edge of where you control can expand your map control and have more chances to raid."

**Measured** (`data_2026-12-26_clock/jobs.py`, 7:00-14:00, tanks by metal, every 10 s; 7 games of the user, 5 of v5, 4 of `CORE_v5_MAPS`; other opponents in each, so a rough comparison):

| share of the army | the user | v5 | `CORE_v5_MAPS` |
|---|---|---|---|
| enemy in range | 13-54% | 35-52% | 34-48% |
| coming to a fight | 14-29% | 20-32% | 23-29% |
| raiding | 0-5% | 0-1% | 0% in three games, 4% in game 4 |
| behind a fight, or nothing | 12-22% | 17-26% | 17-23% |
| their metal 500+ inside our ground that nobody of ours is near | 1-51% | 19-48% | 20-38% |

- **My expectation was WRONG:** I thought the bot would have far more army doing nothing.  By this count it is not much more than the user.
- Does fighting at the edge gain ground?  Over 1,169 looks in 16 games: **not answered.**  The control map calls the ground under their army ours whenever we would win there, so "firing inside our ground" mostly means "firing while stronger".  It says nothing for or against the rule.
- What does differ is in section 11: v5's main group leaves the edge as a whole to raid.

**Built (`MAPS.SPARE`, `CORE_v5_MAPS` only):** the main group stays at the edge and no longer dives by the raid map (their commander and FINISH stay as they were).  A party raids: only what is over 1.2 x their strength within 2,500 of the main group, 40% of it and 14 units at most, 1,500 strength (~5 Incisors) at least.  The raid map is made for the party.  The numbers are first guesses.
**Expected, one 20-minute game v the Blitz bot (game 6):** main group in front mode under 1,000 from the edge (~2,000); no dive of the whole group but at their commander or to FINISH; 5+ parties; under 25% of the units lost are lost raiding (62% in game 4, 10:00-13:59).

## 13. Games 5 and 6 (v the Blitz bot, one game each, no proof)
**Game 5** (`20261226_172933`, before the parties; won on score at 20:00): 2.2x ahead at 9:00, then the whole main group dived from 8:57 to 10:00; 48 of the 52 units in the log lost at 9:00-9:59 were lost diving.
**Game 6** (`20261226_183149`, `SPARE` + `RAID`; won, their commander killed ~15:00):

| | expected | game 6 |
|---|---|---|
| main group from the edge in front mode | under 1,000 | 110-750 at 4:53-7:53 (1,200 at 3:53); 1,270-2,980 later: half met |
| dives of the whole group but at their commander / FINISH | none | none: right |
| parties | 5+ | 8, but 5 of them called off within 9 s |
| units lost raiding | under 25% | party 15 + dive 15 of 79 from 9:00 = 38%: WRONG (the dives were all at their commander or to FINISH) |
| their tanks inside our ground with nobody near | - | 36% (the user 4%): not better |

**ROOT CAUSE of standing 1,200-2,900 behind the edge with 2-4x their army (9:00-13:30): anything in sight stops the whole group.**  174 of the 190 s it stood in a fight from 8:00 to 14:00 began with less than a fifth of its strength in sight.
**Changed for game 7:** `LINE.SMALL`: less than a fifth in sight = the nearest units worth 2x it turn to it, the others go on.  `SPARE.KEEP_S`: a party keeps its place 12 s after the map shuts it, unless 1.5x its strength is near.
**Expected (one game):** by the truth (`front_gap.py`) under 1,200 from the edge on average at 9:00-13:00 (~2,100 in game 6); most parties out 20 s or more; the game not longer than game 6.

## 14. Game 7, and the eco losses at the right price
**Game 7** (`20261226_184136`, `LINE.SMALL` + `SPARE.KEEP_S`, still `LABS` / `KEEP`; won, their tanks gone by 18:00):
- Main group from the edge at 9:00-13:00, the truth: 1,350 on average (game 6: 2,080; expected under 1,200: nearly).
- 2 parties, out 54 s and 128 s (expected 20 s or more: right).  Few: 2 in 17 minutes.
- Longer than game 6 (~15:00): expectation WRONG.  Their army came back to 24.8k v 33.3k at 12:00.  One game each: could be chance.

**Eco lost per group of 240+ that got in (groups), the recording's own metal:**

| game | to 10:00 | 10:00-15:00 | after |
|---|---|---|---|
| 1 (before) | 188 (7) | 52 (7) | 3,370 (7) |
| 2 (before) | 380 (7) | - | - |
| 3 (RING v1) | 437 (11) | 738 (7) | - |
| 4 (LINE v1) | 1,284 (6) | 21 (4) | - |
| 6 (SPARE) | 0 (2) | 322 (6) | - |
| 7 (SMALL) | 151 (5) | 133 (6) | - |

So raids that get in cost little until late, in all of them; what the front does matters more than the last metre at home.
The share of their tanks inside our ground with nobody near (36%, 32%; the user 4%) is still far off the user's, but those tanks mostly die before they reach eco.

## 15. Game 8 (BUDGET): seven parties died beside their army
**Game 8** (`20261226_185631`; won, ~19 min).  Main group from the edge at 9:00-13:00 ~1,270.  8 parties; 1-7 each ended with 2 of 14 left after 21-59 s (party 8 has no ending row).
Seven of the eight targets were on the near side of their base, beside their army.  The user's raid went round to the back.  Their cons killed 6:00-10:59: 0.

**Root cause: `KEEP` 1.5 is for enemies that come one after the other, and was also used for tanks already standing together at the place.**  At 9:50 the bot KNEW of 5,500 strength within 1,500 of the target (truth 11,000) and
sent 14 units worth ~4,700.  1.5x the group = "open".  Under fog it knew of about half to two thirds of what was near; with the full truth the old sum still says open, so not knowing was not the main fault.
The budget sum makes it worse when we are far ahead: "they need everything in the middle, so nothing comes".  They do not have to choose: at 1,000-1,500 away they hit the party and are back.

**Changed:** `BOTH_S` 16 + `THERE_K` 0.6: tanks that can be there in 16 s stand together; with more than 0.6x the group of them the place, and the way through it, is shut.
Checked on pictures: 4 of the 7 launches shut (10:26, 10:56, 13:12, 16:32), 2 move to another target (9:50, 16:08), 8:47 stays as it was; the user's raid stays open (77, 67, 30, 77 s).  190 recorded raids: 48 open, a con killed in 67% v 46%, lost 48% v 74%.

**The bigger thing in the same game: 3-4x their army and no quick win.**  Strength (all tanks, the truth):

| | ours / theirs | the next 60 s: we lost / they lost |
|---|---|---|
| 8:47 | 3.1x | 6.7k / 11.8k |
| 9:50 | 3.7x | 14.0k / 15.7k |
| 10:26 | 3.1x | 19.6k / 18.1k |
| 10:56 | 2.6x | 15.9k / 22.0k |
| 13:12 | 3.7x | 15.5k / 41.0k |

(the user's mirror: 1.6x at 7:54, 1.8x at 8:40, over by 10:00.)  At 9:50-10:56 about half to 60% of ours was within 900 of an enemy tank; the rest was on its way, not standing.

**It is not the army that trades evenly, it is the parties** (the log names who died in a party; per minute, strength):

| | parties lost | the rest lost | they lost | per 1 of the rest | half of ours from their nearest building | their buildings |
|---|---|---|---|---|---|---|
| 9:00 | 5.3k | 2.2k | 13.1k | 6.1 | 2,740 | 452 |
| 10:00 | 9.1k | 7.0k | 19.4k | 2.8 | 1,410 | 569 |
| 11:00 | 5.8k | 9.3k | 24.7k | 2.7 | 1,200 | 665 |
| 12:00 | 0 | 18.6k | 54.2k | 2.9 | 880 | 812 |
| 13:00 | 7.2k | 20.0k | 41.3k | 2.1 | 880 | 912 |
| 14:00 | 0 | 21.9k | 52.3k | 2.4 | 960 | 967 |

**Why the win is slow: the front wins every minute and stays 700-1,400 outside their eco, which doubles behind it** (`shooting.py`: 0% of our strength in reach of a building only, every minute 8:00-14:59; the user's mirror 5% at 9:00, 42 buildings gone).
The user's raid is what stops that growth while the middle holds; ours have not done it once.  (#326)

**Expected for game 9 (one game):** fewer parties (3-6); most out 40 s or more or ending with over half alive; at least one target on the far side of their base or one of their cons killed by a party.  The even trades at 3x stay.

## 16. Game 9 (`BOTH_S` 16, `THERE_K` 0.6): the parties live and kill
**Game 9** (`20261226_191143`; won at 17:36).  `party_kills.py`: buildings and cons that died within 700 of the party's units (some may be the main group's or the air's), and the units it lost.

| | parties | out, s | dead by the end | buildings near them, metal each | our other tanks within 1,500 |
|---|---|---|---|---|---|
| game 8, parties 1-5 (to 13:45) | 5 | 59 33 27 28 33 | 12 of 14 each | 272, 50, 436, 229, 690 | 6-81k |
| game 9, all 5 | 5 | 2 73 56 105 146 | 3, 10, 8, 9 (of 11), 4 | 0, 645, 7,646, 5,501, 6,155 | ~3.5k (2-4), 40k (5) |

(game 8's parties 6-8, from 16:08, met an army that was already gone: 2.1-12.5k each.)  Parties 3 and 4 each lost ~2,000 metal for 5,500-7,600.

**Against the expectation:** 3-6 parties: right (5).  Most out 40 s or more: right (4 of 5).  A target on the far side of their base: right (party 4, 11240,7103).  One game: the size of the change is not proven, but the mechanism did what it should.
**Not better:** their expansion.  Mexes they finished per minute 10:00-14:59: 63, 91, 84, 96, 93 (the user's raid: 34, 23, 3, 0, 0).  Only 1 con died near a party.  The party goes for buildings; the user went for the cons (#327).
**Not better:** the main group's trades at 10:00, 12:00 and 13:00: 1.1-1.3 for 1 (game 8: 2.1-2.9).  Not understood; one game each.

**What it teaches:** a raid costs them the middle only if what answers it cannot be back in time.  Beside their army the answer is free; round the back it is not.
