# Raiding with Rascals: an exercise (2026-12-22, question #75)

## 1. The point (user)
> "I think a good exercise would be trying to kill/cripple one of the older bots with scouts(rascles).  Using scouts is requires good decision
> making about when to keep going when to stop when to fight ect.  Using scouts to get damage done requires knowing how to raid and get value out
> of raids.  Set up a basic version you just make many rascals and only make gators/brutes to defend counter attacks.  Done correctly you can have
> a threat from almost every angle.  Just start vs ok bot for now or some other weaker bot.  We are learning how to raid and using scouts I think
> is a good way to learn the principles.  Just a test for me to watch and give feedback on."

## 2. The unit
| | metal | hp | dps (ground / air) | range | speed | sight |
|---|---|---|---|---|---|---|
| Rascal `corfav` | 30 | 90 | 32 / 1.8 | 180 | **153** | **600** |
| Gator `corgator` | 136 | 820 | 94 / 17.5 | 230 | 85 | 330 |
| LLT `corllt` | 100 | 650 | 161 | 435 | - | 500 |
- More damage per metal than a Gator (1.07 vs 0.69 dps / metal), 1.8x its speed, sight 600 > every T1 weapon's range but artillery.
- 90 hp: an LLT kills one in ~0.6 s; anything armed wins a straight fight.  The value is speed and vision: hit eco where nothing stands,
  leave before anything arrives, be everywhere at once.

## 3. The set-up (test bot `candidates/CORE_v5_RASCAL` = BANDS_GATOR +)
- NEEDS `MASS_ONLY = "corfav"` (every raider is a Rascal; fix: MASS_ONLY's unit is now added to the doctrine -- it was in no category, its share
  went to no stance unit and the labs built Brutes); the contest off (no Brute army); eco guards on from 0:00 (the defenders for counter-attacks).
- unit_runtime `RAID_SCOUTS` (new, opt-in) `{ UNITS = { corfav = true }, KEEP = 4 }`: past the first 4 alive, a Rascal is a combat unit, so
  click_army's raid groups take it (flank dive, lab avoid, eco sweep, no fight / attack orders, MOMENTUM, ARMY_FIRST off, no holds).
- click_army `MAX_GROUPS` 8, `JOIN_SAFE MAX_GROUP_AV` 450 (~15 Rascals a group, then a new group): threats from many angles.
- eco_sim (no fights): Rascals 14 / 90 / 256 / 1189 at 6 / 7 / 8 / 10 min; groups of ~8.  At 30 metal a Rascal the army's spend is ~20 a
  second: the unit cap is a risk if they do not die.

## 4. Expectation (vs OK_BOT, 15 min)
- Groups of 8-15 out from ~7:00 on several sides; OK_BOT's eco losses rise from ~8:00.
- Rascals die to any armed unit / LLT they touch: the kill / loss ratio says whether the flank / avoid logic keeps them off defence.
