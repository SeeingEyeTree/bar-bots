# Open questions

The short list.  Every earlier entry, word for word with its results, is in `questions_archive_2026-12-25.md`; a `#N` anywhere in the repo
(code comments, studies, the tracking log) refers to that number there.  Condensed 2026-12-25.

**Keeping it useful**
- New points get the next number (from #296), in the user's words, one or two lines.  Long working notes go in a study, not here.
- A point ends with a verdict here: `answered` (one line + link), `failed` or `parked` (why).  "Testing" is not an end state.
- Keep "Next" and "Open" to about 25 entries together: if one comes in, park one.

## Next (from the user's mirror game)

1. **#294** Slow their expansion: scouts wait where they build next, Gators go round to it and along the edge (to 5:00 the user killed 17 buildings, v5 3; `studies/2026-12-25_slow_the_expansion.md`).  Scouts done, in VECH (to 5:00 now 14 v UPG, 17 v Blitz; one game each).  **Next:** hold the middle and its reclaim from 7:00 (user: "If you can control the center you can attack the sides easier"), then several places at once when ahead.
2. **#290** Fighters fly loose and FIGHT: in VECH, small gain at most (1.4 lost by them per 1 of ours, was 1.3).  Next: the Shurikens' escorts, which fly one by one and are 112 of 155 fighter losses.
3. **#284** Gators keep going forward when Shurikens can cover them: they step back while it is "bare", in VECH: 33, 69 s bare -> 17, 8; units lost there 13, 24 -> 3, 2 (two games each).
4. **#288** Kill stunned scouts; do not park Shurikens or fighters on them.
5. **#285, #281** A raid steps back a few seconds when Shurikens come, so the fighters go in.  Fighters never run from fighters.
6. **#287** Fight for the early reclaim (1k metal at 7:10 is a quarter of an army).
7. **#291** Split round an enemy that comes down the middle.
8. **#286, #283** Go where their ground AA is not; fighters come round unseen.
9. **#292** After losing the air: one tempo slower, fighters in the middle by the Banishers.
10. **#289** Wasps trim the weak back of their base, never known flak.

## Open (about how the game is played)

**Expansion and raids**
- **#280, #294** Raids are for constructors and new buildings.  A con killed at 4:00 costs about 2,450 metal by 8:00 (eco_sim, 3 seeds).  Which path do raiders take?
- **#279** The user killed 108 buildings to the bot's 6.  The missing condition is air superority over the hole, not small groups.
- **#278** After a beaten raid: everybody across the map, less army for a while, then one big attack.
- **#295** How do you stop a v5 flood of Gators and Shurikens at 9:00-11:00?
- **#273** Area defence engages too late.
- **#282** Fighters hunting air constructors.
- **#296** Air cons are needed to expand fast but "very risky if you are behind on air" (user, v DEFENCE_BOT): when to stop sending them out, or switch to ground cons?
- **#298** The main group leaves the middle with no enemy near it (v5 v UPG 8:15): a raid is met where the last unit sent can be.  `FLANK.MEET` (first point where enough are) tried and taken out: 4 games, 3 won, income low in 3 of 4, the case it was for never came up.  Not solved.
- **#299** Where to fight and what follows (user): "I do consider reinforcements for my side and the enemy. If you attack where the bp and labs are there is going to be"; "Holding the middle is not a good statistic"; "I just know what the next step is and how to follow up"; hard with rules, maybe ML.  STUDY FIRST: every fight in the user's 9 games: where, who could reinforce, how it went, what they did next.
- **#300** From the user's walk-through v CORE_T1G_NEEDS (`studies/2026-12-26_user_explains_opening.md`): hurt units a tiny step back while they keep firing; leave when nothing of ours is coming and they can print units there; after a won fight straight to the eco; their "homeless" army; Banishers make a lead, medium tanks close it.
- **#301** "You always want to make your enemy punish you since they can make mistakes" (user, v UPG 8:48): the bot stood with 3.6k of 10.9k idle ~800 from 1.6k of wrecks while the user held them with less.  Does v5 idle beside reclaim the same way?
- **#302** "My units were grouped up and the bots went in 1 or 2 at a time" (user).  v5 v the user 7:00-10:00: outnumbered at 80% of its tank losses with 14 more on the way; its raid defence counts units 900 away as there (`studies/2026-12-26_together_or_one_at_a_time.md`).  On hold (user: no fixes yet).  After it: hurt units step back (+6% in the arena).
- **#303** Raids from start to finish, what next, tracking theirs (user: the most important; plan first, slowly).  v5 v UPG sends one raid of 400+ metal in three games after 5:30, the user 3-5 a game (`studies/2026-12-26_raids_start_to_finish.md`, plan `knowledge/plans/raid_system_2026-12-26.md`).
- **#304** "It does not know how to play the map": which fights, which way in, what after, when is it our turn (user).  Time is the common measure, each unit at its own speed; the air decides more than ground arrivals (even ground: 83% won with 4+ more Shurikens, 10% with fewer).  `studying`: `studies/2026-12-26_whose_turn_is_it.md`, plan `knowledge/plans/raid_system_2026-12-26.md` (steps 0-2 done: `studies/2026-12-26_clock_watch.md`, `studies/2026-12-26_clock_paper_arena.md`: fights pass, raid targets do not; step 3 waits for the user).
- **#305** v5 left the user's 3 Gators standing among 13 wind, 5 mexes and 10 cons (UPG 9:45-10:15) after they were handed back: "If I was looking I could have kept them moving killing more important targets".  Why did they stand?  (`studies/2026-12-26_free_tests.md`)
- **#306** The clock must know what a fight is FOR (kill, seconds for the base, a test), count stunned units as nothing, and ask about doors with the size of the group that would go (NEEDS 10:36: 5 tanks 2 of 23 places open, 22 tanks 22 of 23).  Part of step 2.
- **#307** Caught or cut off: a group that keeps moving is only stopped by what is faster (air) or already ahead of it (user, mirror 11:22-12:45).  `free_run.py`: moving groups with most runs free lost 31% in 30 s, with few free 52%; as a forecast no better than "how long at this spot" (0.64 v 0.68).  Open: ways round their base (walls of buildings) are not in it.
- **#308** "Blitz are 101 speed so if used correctly they can only ever be stopped by air or fights they chose to take ... Blitz bot does not really know how to use the speed" (user 2026-12-26).  `queued`: what does the Blitz bot do when slower units come at it?
- **#309** Labs and nanos as a source of units: near scouted enemy labs count what they add every second, ours too (user).  `studying`: `studies/2026-12-26_clock_paper_arena.md` section 7.
- **#310** When may a group be split off, and how big: enough to be a threat, not so many that the main fight falls and the reclaim is lost (user, UPG 12:28).  `queued`.
- **#311** The spine could build Twin Guards or Persecutors to keep itself from being overrun, exactly what the push needs (user 2026-12-26).  `queued`.
- **#312** The map of ground a group may fight on (flood fill of "reached before it is outgunned there"; user: "I really like the look of it").  `studying`: `studies/2026-12-26_paths_to_value.md` section 7.  Next: labs by what they can make when pushed, our other units on the map, enemies that are behind and no faster.
- **#314** Two maps, control (who holds it 20 s after arrival) and raid (get in, do damage, be gone): user agrees they differ.  `studying`: `studies/2026-12-26_paths_to_value.md` section 10.  Next: a raid map per group, and what is worth hitting on it.
- **#315** What a place is worth (user 2026-12-26: "the best raid targets are always just the edges of where the enemy eco is.  That is where they are going to be building more and generally the softest target").  `studying`: `studies/2026-12-26_what_a_place_is_worth.md`.  On the raid map in game; open: how much "where they build next" is worth on top of what stands there.
- **#316** The two maps in a bot, ground only (user: "try and just do a ground implementation in a bot").  `testing`: `CORE_v5_MAPS`, same study section 5.
- **#317** The free units after a chance opens (third Blitz game 5:57): on for a small raid, or to the middle?  User: a style choice, the middle is safer, but "you need to be able to be opportunistic".  `queued`.
- **#318** Fast armies hold more ground (Blitz on the control map: "if used well they can be very good ... the bot does not know how to use them").  `queued`.
- **#319** Control of the map, by design (user 2026-12-26: "you are fighting for the most area near the enemy really; the middle just happens to be the right spot").  `studying`: `studies/2026-12-26_map_control.md`.  The user on the first picture: own 1300 first, answered by the reinforcements, then push (sections 6-8; built in `CORE_v5_MAPS`: radar that sees past the edge, `flank_guard` RING, the guard all game).  Open: is the step that gains most net ground the one a strong player takes; why v5 wins fewer middle fights than the user when both are ahead.
- **#313** Where may the other kinds be: Banishers (only the edges), Lashers, Pounders (user 2026-12-26: "different unit types have different places they are allowed to be").  `queued`: assault units first, at the user's word.

**Economy**
- **#4, #209** Why does the opponent's income run away from 8-12 min while we lead in army?
- **#155** Is the game set by the number of line builders at 8:00?
- **#219, #241** When behind on the ground, how long may eco stay cut, and when is buying eco right?
- **#141, #168** Metal banked late while the army is allowed to grow and does not.

**Fighting and strategy**
- **#3, #16** Why do our units fire so little in real fights, and do Incisor groups damage themselves?
- **#35, #38** Where does a real fight saturate, and when does a wreck field stop paying?
- **#21, #235, #236** How is a lead turned into a finished game?
- **#33** How is value counted that is not damage (threat, map, what the enemy must answer with)?
- **#59, #70** Knowing where every enemy group is; how many fronts to force.
- **#74, #144** What is each unit good at (the tools system)?

## Changed, never given a verdict

These have code in a bot.  Most were tried in one game, so "it helped" is mostly unproven.  Do not restudy them as a batch: when one of these
behaviours is seen going wrong, reopen that number; when it is seen working, mark it answered.

| Area | Numbers |
|---|---|
| Shurikens, stun, follow-up | #202 #221 #224 #227 #230 #232 #240 #267 #274 #276 |
| Fighters, Wasps, bombers | #185 #191 #193 #205 #215 #271 #272 |
| Raid and defence response | #147 #158 #181 #182 #269 #275 #277 |
| Gator / Brute / Banisher behaviour | #72 #176-#180 #183 #184 #186 #188 #189 #192 #196 #198 #199 #201 #203 #213 #214 #228 #233 #234 |
| Finishing a won game | #132 #146 #151 #208 #231 #245 #248 #255 #256 |
| Eco, labs, build power | #64-#68 #152 #153 #156 #163 #173 #187 #190 #204 #206 #210 #211 #222 #223 #225 #226 #229 #237 #238 #242-#244 #246 #247 #249 #254 #257 #259 |
| Forward cons and posts | #250-#253 #260 |
| Heavy units, nukes, plays | #128-#131 #133 #134 #137 #139 #142 #143 #148 #149 #160 #172 |

## Answered

- **#297** No Wasps for 7 minutes v DEFENCE_BOT: the old anti-air gate held them while four T2 air labs stood idle and T3 waited; the mass T2 air decides for itself now (58 Wasps at 17:00).
- **#9** Combat width: Incisors and Brutes fight best 2-3 deep, artillery 6+ (arena).
- **#14** A held line hit side-on loses; turning to face it evens the fight.
- **#20** A held position at parity: go around (user).
- **#22** Spacing: friends within 100 fell and units stuck less.
- **#34** Spam to fit more power on a reclaim field: see the archive.
- **#39** The starter line was over-built: the first 6-10 nanos earn, 31 sat half idle.
- **#41** How to build things in the opening (`studies/2026-12-20_how_to_build_the_opening.md`).
- **#53, #54** Bands: energy over-build and nano placement (eco_sim).
- **#90** Tech to T2 air first (`studies/2026-12-22_fast_tech.md`).
- **#100** Fighters did not protect Wasps.
- **#124** An energy shortage does cost: it holds itself up because every builder is throttled.
- **#290** Same fighters: spread 200 apart on FIGHT beat a tight box 24 of 24 (`studies/2026-12-25_fighters_v_fighters.md`).
- Studied, with a change in VECH: #79-#89 (air + ground opening, Rascals, bombers), #263 #265 #266 #268 (the user's games).

## Standing rules

- **#44** Spend all metal and build power; the bank does nothing.
- **#45** Compare with CORE_v5_NEEDS, not the old T1 bot.
- **#145** Test against a different bot before a mirror.

## Parked

Not on any list above: parked, not judged wrong.  Mostly from older bots or lower value now; bring one back when it is seen in a game.
Among them: arena and formation work (#10-#13, #15, #17-#19), the first contest-group games (#1, #2, #5-#8, #24-#32, #36, #37),
later plays and late game (#106, #115-#120, #135, #136, #138, #150, #154, #157, #159, #161, #162), and #63 (machine learning: no data) and
#264 (user's call).
- **#320** The second vehicle lab finds no legal spot from ~5:20 on (7 of 26 games, 2026-12-25/26; `[LT] ... no legal spot for the vehicle lab yet`).  `queued`.  What stands on its place, and does it cost army at 6:00?  (game 2 of 12-26 had 1,320 of tanks without it, game 1 1,200 with it.)
- **#321** At 6:00 v the Blitz bot we have 240-1,700 metal of tanks against 1,700-3,600, in all 8 recorded games; ahead from 7:30-8:00.  `queued`.  How much of the eco lost at 6:00-7:30 is the price of that opening, and is it worth it?
- **#322** Who may leave the edge to raid (user 2026-12-26: "you can't have army value doing nothing ... fighting at the edge of where you control can expand your map control and have more chances to raid")?  `studying`: `studies/2026-12-26_map_control.md` 11-12; built as `MAPS.SPARE` in `CORE_v5_MAPS`, game 6.  Open: a measure that tells "fighting at the edge" from "fighting while stronger".
- **#323** When we give up the turn, one or two units should go to open ground they are "not allowed" on, to see whether they may (user 2026-12-26, mirror 3:57 and 6:11: "there is nothing better for the units to be doing at that time").  `queued`, next after game 6.  The raid map calls everything shut for one unit, so it needs its own rule: where nobody of theirs is, not where it is safe.
- **#324** "A little annoyed that there are so many Banishers instead of assault units" once their base is open (user 2026-12-26, mirror 10:00).  `queued`.  Should what the labs make follow who has the ground: Banishers to hold the edge, Brutes to go in?
- **#325** The user goes for the reclaim at 6:35 though "not allowed" and loses 480 metal for nothing.  `queued`.  When is a field worth going outside our ground for?
- **#326** With 3-4x their army (game 8, 8:47-13:12) the main group wins 2-6 for 1 every minute, but stays 700-1,400 outside their eco from 10:00 to 14:59 while their buildings go from 569 to 967; it needs ten minutes more than the user, who closed the mirror from 1.6-1.8x in two.  `queued`.  When may the front go in, and does the control map count their labs too heavily once their army is this small?  Data: `studies/2026-12-26_map_control.md` 15.
- **#327** Our raid parties now live and kill eco, but their expansion goes on (63-96 mexes a minute in game 9, 1 con killed near a party); the user's raid killed 13 cons and brought it to 0.  `queued`.  Should a party go where the newest mexes and the cons are, instead of the best buildings?  `studies/2026-12-26_map_control.md` 16.
- **#328** "You can't really control an area you don't have vision of since you don't know if you need to respond there."  Radar all the time over the ground we control (a few cons that go out and bring the radar line up), a few extra air scouts to hunt for units that sneak past (user 2026-12-26).  `studying`.  How much of our ground do we see, and what got in unseen?
- **#329** Their air cons: "fly over and kill them with figs if you have air control" (user 2026-12-26).  `queued`.  Con kills cannot be compared between a bot with air cons (T1G_BLITZ) and one with ground cons (the user's mirror).
- **#330** Raiders kill our eco from 7:20 on although we see them 20 s before and have more in reach than they are (games 9-11).  `studying`: they are sent, but nobody is near (front barred, fixed) or they run beside the raid out of gun range (#332).  What were the units in reach doing, and why was nobody sent?  `studies/2026-12-26_vision.md` 6.
- **#331** "What was I doing to defend raids?" (user 2026-12-26): in the games they defended they may have called the front back.  `answered`: when home was short of the raid (4 of 5), about a fifth of the front, forward again after ~70 s (`studies/2026-12-26_defending_raids.md`).  Who met each raid, from where, how far back did the front come and how soon was it forward again?
- **#332** Units sent at a passing raid run beside it and never get in range (game 12, 8:03: 13,000 within 700 of 6,400, 1,200-4,900 in range for 20 s; Blitz 101 speed, Incisor 85, Brute 72).  `queued`, next.  Should the guard stay between the raid and the base, moving along the inside, instead of running at where it is?  Same file, section 4.
- **#333** "We just want to see the enemy units move out from their base ... insted of making 4 scoutes and 2 gators we just open with more scouts ... only make gators at least early if we see we need them" (user 2026-12-26).  `studying`: ten scouts round their base, tanks matched to theirs, `studies/2026-12-26_scouts_first.md`.
- **#334** Defend 1.3k outside the base, not in it (user 2026-12-26), without losing the front: raiders die 100-180 from our buildings, 800-2,600 in four of the user's games.  `studying`: answer earlier, but only what is worth it.  Same file, sections 6 and 7.
- **#335** The user has half their tanks forward from 6:00, the bot 0-42%.  `queued`.  Is that why raids die further out in their games?  Same file, section 7.
- **#336** "An overlay of the control the front gives ... prevent or make leaks take too much time ... use the front to prevent raids from ever getting to our side" (user 2026-12-26).  `studying`: the overlay is made; a big front in two halves shuts far more than one lump, on paper.  Open: how the halves stand against their whole army.  `studies/2026-12-26_front_control.md`.
- **#337** "Are we using [the raid map] on the enemy units to cut off their raid paths?" (user 2026-12-26).  `answered`: no.  Guessing one path is not better than their heading; shutting all of them (#336) is the use.  Same file.
- **#338** "How many 'fronts' was I fighting on in the mirror game and how and when did I split them up or bring them together ... you could have 4 very easily" (user 2026-12-26).  `studying`: 1 to 3 in the mirror, a first set of six rules.  Open: when to open a third and fourth, feeding two that both hold.  `studies/2026-12-26_many_fronts.md`.
- **#339** What map control is for: "you are trading the space in the middle for space near the enemy base" (user 2026-12-26).  `studying`: a raid is allowed by the time and strength at our ring if they all push, not by the middle; true for 11 of 11 of the user's splits.  In the test bot (game 17): 5 raids, ~4.7k of their eco, their mex stopped growing for a minute, game about even.  Open: after 7:30 it is a lack of open places, not of space; and what the front does while they rebuild.  `studies/2026-12-26_many_fronts.md`, last section.
- **#340** An air map: "the ground army does not know anything about the air army ... we are investing a lot in air and then not getting full value from it"; 6:00 of game 17, "a bunch of Shurikens and figs to jump on them and there is ground nearby to kill them but we just let them go" (user 2026-12-26).  `studied`; the Air map is in the widget, no bot uses it: `studies/2026-12-26_air_and_trust_maps.md`.
- **#341** "The confidence we should have in our map based on how much we have seen in the past and what vision we have"; front from our view looks fine, from everything it is very bad (user 2026-12-26).  `studied`; the Trust map is in the widget, no bot uses it.  Weak after ~30 s unseen.  Same file.
- **#342** The air scout's job: "when I am playing and I miss a group I go look for it with that scout"; "that scout could just try and follow at a distance" (user 2026-12-26, game 17 5:20-6:30).  `queued` for the rebuild: the trust map (#341) says where to look.  The user on the trust map at game 17 (2026-12-26): "the purple is where I would look", and first the part closest to what you care about (between the lost group and our side); "if they go back they lose map control", so behind them matters little.  Mostly the whole area can be checked anyway.
- **#343** Game 17, 5:50-6:38: the south group was seen going round, answered at 6:06, then the units went north at 6:09 and the front fell.  "We knew everything we need to know at 5:50" (user 2026-12-26).  `queued`: a test moment for the rebuild.
- **#344** "The unit control [needs] to be rebuilt from the ground up with the maps in mind ... a patch work of 5 different things" (user 2026-12-26).  `queued`: after the maps (#340, #341) are good.  No more changes to the bot's behaviour until then.
- **#345** Early game trades: how the user gets 3 Gators for 1 (user 2026-12-26: "that is for much later, just don't want to forget").  `later`; not before the rebuild (#344).  The game: the user's second mirror, `2026-12-27_01-32-45-371` (copy in `replays/`), **3:20 to 3:57**, middle of the map: 2 of ours v 4 of theirs coming in one after another.  Killed at 3:36, 3:45 and 3:57, ours lost at 3:54; one Gator each left.  The user's account: `studies/2026-12-26_user_mirror2.md`.
- **#346** "Air just needs its own confidence": count their fighters when seen, less what died, plus what they add between looks (user 2026-12-27, mirror 14:22).  `studied`: in the Air map as ranges and purple lines; no bot uses it.  `studies/2026-12-26_air_and_trust_maps.md`.
- **#347** Fighters may go where we have no air control to cover a raid: "I just need to be able to kill what ever is trying to stop my raid" (user 2026-12-27, mirror 9:25).  Checked true there.  `queued` for the rebuild (#344): cover is judged by the raid's job and time, not by the colour.
- **#348** Air control = fighters and lab time; air-to-ground is what a won air is spent on (user 2026-12-27).  `studied`: the Air map rebuilt on it, with the lab time that is free for Shurikens; no bot uses it.  For the rebuild (#344): labs choose fighters or Shurikens by that budget.  `studies/2026-12-26_air_and_trust_maps.md`.
- **#349** Air map: "figs that can be there in 6 seconds not 20", shorter still for T2; count T2 fighters; Wasps for ground groups (user 2026-12-27).  `studied`: right for who wins a fighter fight (0.80-0.90 v 0.61-0.67); colour = now and 20 s together; T2 = 1.8; Wasp numbers at their groups.  Open: Wasps in the control map; is a T2 fighter worth 2x the metal of a T1 (even in a straight fight, 1.4-1.7 T1)?  `studies/2026-12-26_air_and_trust_maps.md`.
- **#350** T1 or T2 fighters at equal meq, up to 300, and mixes; Arm or Cortex (user 2026-12-27: "I feel like it should be 100% t2 wins but I am not sure").  `studied`, 520 arena fights: T1 wins at every size, one T2 = 1.6 T1 for 2.34 the price; every T2 added to a mix makes it worse; stealth gives no free shot head on; Nighthawk clearly beats Highwind, Valiant just beats Falcon.  Open: what the T2's speed and stealth are worth when it picks its fights; our bots prefer T2 fighters (`needs.lua` PICK2).  `studies/2026-12-27_t1_v_t2_fighters.md`.  **Decided by the user:** T2 air once we can afford it; the equal-cost duel is "bait".
- **#351** Is the Air map missing anything? (user 2026-12-27)  `studied`; 1 is built (the user: "I think air map just needs ground aa"), 2-5 are not: 1. ground AA under a fighter fight (who loses less 0.86 -> 0.91), flak far worse for T1 fighters; 2. where in their base a won air can be spent (numbers stand only at tank groups); 3. their T1 and T2 air labs apart (what a win can turn into); 4. T2 fighters are seen less (41% v 55% in the last 15 s); 5. Wasps in the control map, bombers.  `studies/2026-12-26_air_and_trust_maps.md`.
- **#352** Tanks with some AA (Mammoth, Can, Jaguar, Turtle, Platypus, Razorback, Karganeth, Demon, Banisher), and Wasps needed by the time a group takes to get to 1,300 from the base (user 2026-12-27).  `studied`, 1,000+ arena fights, in the Air map: Mammoth and Razorback = 1.5 Lashers, Karganeth and Demon 3, Can nothing to who flies past; Wasps = health / (132 x seconds left after the flight + 6 s).  Open: does a tank in a ground fight still shoot at aircraft?  `studies/2026-12-27_tanks_that_shoot_air.md`.
- **#353** T1 or T2 as the main air army: little ground AA = mostly T1 (fighters, Shurikens, T1 bombers), lots of (T2) AA = T2; always at least one T2 air lab for scouts, transports and air cons (user 2026-12-27).  `queued` for the rebuild (#344).  Open: how much is "lots"; bombers T1 v T2 not tested in fights.  `knowledge/plans/unit_control_rebuild.md`.
- **#354** What are the ground maps still missing? (user 2026-12-27; the Air map "looks right")  `studied`, nothing built: the Raid map in the widget still counts all their labs could make (3 of the user's 41 raids open; 23 with the test bot's kind of setting) and has no air (open raids: 52% lost where their Shurikens cannot stop it, 92% where they can); the Front map has no air either (not measured).  Control is nearly there: own towers, Wasps, commander are small.  `studies/2026-12-27_what_the_ground_maps_miss.md`.
- **#355** A value map: what areas matter the most to fight over: the edges of both bases, cons and nanos further up, reclaim; control close to valuable things counts more, and it gives the direction to fight in (user 2026-12-27: "the most important thing we need").  `studying`: built as the Value map in the widget, no bot uses it; by share of the investment, not by time; ours x 1.25; new fights start on valuable ground (middle rank 0.69, chance 0.5).  The user the same day: "correct but wrong", it does not show how to progress the game -> **Growth** view (where each side's next eco comes from; the user's 10:48 raid spot 15% by value, 47% by growth; 78% of what that enemy was short of was never built, not killed).  Next: growth x who controls it; do raids that go there do better?  Facts: new eco goes within 300 of the old (93-96%); an edge the enemy holds builds 0.57 of the usual and loses 43%, mostly by killing.  `studies/2026-12-27_what_is_worth_fighting_over.md`.
- **#356** The control that static defences give: Twin Guard, Scorpion, Bulwark, Screamer (user 2026-12-27: "It will not be implemented soon I just want it for later").  `queued`, for later.  The maps know all four, but: (1) **ours are not counted on the ground**, only theirs; the Front map has no towers at all; (2) Control prices a tower by its metal, Raid by its strength (in Brutes: Twin Guard 0.8 / 2.3, Scorpion 3.1 / 4.6, Bulwark 12.8 / 18.7), and no test says which is right: 44 mixed arena fights tell nothing, the Bulwark was never in one; (3) **the Screamer reaches 2,400 and the Air map gives every AA 900**, so it shows about a seventh of its area, as strong as a T2 AA unit, a guess; (4) one still being built does not count.  Needed: arena, Brutes / Tigers v each of the four, Shurikens / Wasps v the Screamer; each AA at its own reach; our towers in Control, Raid and Front.  `data_2026-12-26_clock/towers_on_maps.py` (offline it has no damage for units outside `unit_strength.lua`, so Bulwark and Armada show 0 there; in the engine they are right).
- **#357** "We want to raid the enemy growth and protect our own" (user 2026-12-27).  `studying`: built as the **Go** map in the widget (Growth x Raid, both ways), with the Raid map fix (#354: labs not counted, amber = their Shurikens can stop it); no bot uses it.  Tells WHEN (0.75; 10%+ of the growth open: 39% hit within 90 s, else 9%), hardly WHERE (first place 68%, chance 54%).  Open: which of several open places; two groups at once; is the GUARD order right.  `studies/2026-12-27_what_is_worth_fighting_over.md`, "Growth and raid".
- **#358** "Can we simplify ... is there any overlap?" (user 2026-12-27, on the maps).  `answered`: four maps, Control, Front, Go, Air, "with Trust informing all of them and telling where to scout" (user).  Before the cut: commit 23a7f47.  `data_2026-12-26_clock/overlap.py`, 36 games, 1,572 moments: Raid's first place is a GO place 84%; growth hit in the next 90 s told by GUARD 0.75, by Front 0.68, and with under 10% open Front adds nothing (7% v 8%), with more a little (36% leaking, 23% shut); Control and Raid agree on 73% of the ground (not the same map); worth of what stands v growth 0.18.  First proposed to fold Front into Go; the user: "they seem different", and they are: Front = a raid that has not left yet, from anywhere, and where our tanks should stand; GUARD = the parties that are there now and the growth they can reach.  They disagree at 53% of the moments (664 leaks with under 10% open, 171 shut with more).  Now: four maps: **Control** (where do we win), **Front** (where to stand), **Go** (raids and guards; takes in Raid and Growth), **Air** (fighters, Shurikens, Wasps); Trust as purple marks on all three, with where to scout; "Stands there" and "+ reclaim" out.
- **#359** Where should units stand, how do they get there, what does it look like?  (user 2026-12-28: "phi does not do that ... something new needs to be added").  `studying`: the hex war, `hexwar/README.md`: equal sides placed differently and played out, with a what-if map, a best placement and a turn-back map.
- **#360** One strong front or two halves against a weak front?  (hex war, 2026-12-28)  `studying`: standing in two halves but fighting as one front lost the least; two fronts that never join lost twice the eco.  Open: a rule for joining and splitting.  `studies/2026-12-28_hexwar_one_front_or_two.md`
- **#361** "Instead of raids I think it is better to think of it as a weak front": it pushes as far as it is allowed to and can always turn around, and at the same speed it cannot be caught (user 2026-12-28).  `queued` for BAR: which of our groups could be told how deep they may go by the turn-back map?  There units have different speeds, so it is a race in seconds.
- **#362** Dark ground on the raid map is often a win: 3 of theirs chasing 2 of ours on their side are out of the game, and if they leave we go straight back in (user 2026-12-28, after beating every hex war bot and the trained player).  `studying`: in the user's 7 won games 97% of the small groups' time was on dark ground, 1.5% lost a turn, 14% of our army held 23% of theirs.  The user: not "holds them" but **threat bands** 1-5 by nearness to their base; from home none of their tiles can be hit with a way out, from band 3, if they let us stand there, 38-59%.  In the hex war page.  Open: the same on BAR's raid map; how early is too early to split.  `studies/2026-12-28_hexwar_dark_ground.md`
