# Threat bands: the dark of the raid map is shades of danger (2026-12-28, #362)

**The point (user).** "Some of the dark areas on the map it may be true the enemy can bring the same amount of forces but much of the time that is an absolute win for us. If they have 3 units chasing 2 units on their side of the map that means that all the units are 'dead' but if they try and have their units leave and go do something useful we can instantly go back in and threaten their eco, and their units would have a much higher travel time before they could do anything helpful, and reinforcements could catch it."

**What the maps do.** BAR's raid map (`ground_math.lua` `M.Raid`) and the hex war's turn-back map both make a place dark once enough of theirs *can* be there in time. Neither asks what it costs them to be there. The BAR map already takes what they need against our main army out of what can come (`BUDGET`); the hex war map does not, there every unit of theirs can answer everywhere at once.

## Measured: the user's 7 won hex war games (`hexwar/study_pins.py`)
A small group = away from our biggest cluster, at most a third of our army, nearer their eco than ours. "Held" = theirs within 3 hexes of it and nearer to it than to our main.

| | |
|---|---|
| Group-turns on dark ground | 464 of 479 (97%) |
| Lost there | 11 of 730 unit-turns (1.5% a turn) |
| Size, share of the army | ours 14%, theirs held 23%; 1.29 of theirs for each of ours |
| They held at least as many as the group | 267 of 464 group-turns (58%) |
| In those: turns to something useful | our group 1.8 (their eco), their holders 5.6 (our main or our eco); theirs further in 94% |

Against the trained player `better2`: one Incisor stood out from turn 16 to 49, held 1-3 of theirs most of that time, and lived.

## What it says
- **"Can they match us there?" is the wrong question for a group that can step back.** The questions are: can it get away, how many must they keep there, and who is nearer to something useful when they leave?
- The turn-back map would have forbidden almost everything the user did with small groups.

## Not known
- Only games the user won and that were saved (the two losses to `better2`, "split off a little too early", were not), against bots that defend badly.
- Some of the "held" units would have been near home anyway (new ones from the lab), so 1.29 is an upper guess of what the group caused.
- In the hex war all units have one speed, so a group that steps back in time cannot be caught. In BAR faster units, longer range and air can.
- When is it too early to split? The two losses say there is a limit: what is left in the middle has to hold.

## The user's correction: threat bands
My proposal was a "holds them" colour. "That is not the right way to think about it ... it is more like threat bands" (user, drawing on the raid map, bands from the far corner to their base):
- **5, the edge of their base:** they must respond, we have a high chance of dying. **1, far from both bases:** they could stop us, neither side cares.
- **3:** they do not want to respond, it is far out and we would just run; but if they let us get there "your raid map opens very far up and there might even be safe paths into their base from it".
- "If your units get a response and live that is the best case for us and worst case for them." "You always want to take as much space as the enemy will let you"; if they come, "lead them on a merry chase".
- Green is perfectly safe. Ground only: air can catch, and is the only way to bail out of a bad spot.

## Measured
**They answer more the higher the band** (`hexwar/study_bands.py`, the 7 won games; answer = more of theirs within 3 hexes 3 turns later): green 2%, band 1 16%, 2 27%, 3 33%, 4 41%, 5 33%. Lost within 3 turns: 0-5% in every band, so "5 = high chance of dying" did not show against these bots.

**What opens if they do not answer** (staged: 30 v 30, four enemy shapes, their units held where they stand, a group of 2 or 4 of ours on each hex; "opens" = share of their tiles it could hit and get away from):

| Band | Small map | Big map |
|---|---|---|
| from home, or anywhere green | 0% | 0% |
| 1 | 0% | 0% |
| 2 | 6% | 9% |
| 3 | 38% | 59% |
| 4 | 68% | 89% |
| 5 | 76% | 93% |

**The old turn-back map asked the wrong thing.** "Can it get all the way home?" gave 0% everywhere, also in green. "Can it still get away: reach any place enough of theirs need 7 turns or more to get to?" gives the table above.

## In the hex war page
The turn-back map (S) draws green as before but by "get there first and can get away", and the dark in bands 1-5, a green ring where standing there opens 30% or more of their tiles, and a cross where there is no way out if they come now. Bands by turns to their nearest tile: 10 / 20 / 40 / 60% of the distance between the bases (first guess).

## Next
- The same bands on BAR's raid map: distance in seconds, their ranges, and air as what can catch us.
- A rule for a group: go to the middle band; no answer = go deeper; an answer = run and keep them running.
