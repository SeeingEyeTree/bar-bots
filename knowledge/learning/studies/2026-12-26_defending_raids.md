# Defending raids: who goes, and when does the front come back? (#330, #331, 2026-12-26)

**The point (user, 2026-12-26):** "The front can be called back a little bit, you can take ~3 steps back to crush a raid but you can't over chase and they need to go back forward right after the raid ... My guess is I am willing to
give up map control further in the middle of the map to establish it within the 1300 around the base.  You can pull units from the front if you will lose control of the 1.3k around the base.  What was I doing to defend raids?"

## 1. What the user did (`defend.py`: 8 of their games, raids of 240+ metal that came within 1,300 of the eco, to 12:00; 37 with a front out)
Home = our tanks within 1,300 of the eco 10 s before the raid came in, against the raid's strength (raids of 800+ strength):

| home against the raid | user: raids, front came | bot (games 8-11): raids, front came |
|---|---|---|
| under 1.5x | 3, 2 | 5, **0** |
| 1.5-3x | 2, 2 | 5, 2 (game 8) |
| 3x or more | 26, 4 | 7, 1 (game 8) |

**The user's guess about themselves is right:** the front comes when home cannot do it (4 of 5 under 3x), and hardly else (4 of 26).
When it came (all 9 raids, medians): 19% of the front, 1,270 back, forward again 72 s after the raid came in; it had stood ~1,700-2,900 outside the eco in the short-handed ones.  Clearest: BLZ1 6:15 (38%, 1,400 back, raid dead in 40 s,
nothing lost) and BLZ3 7:51 (19 raiders, 19% came 2,080 back, all dead in 40 s, 60 metal lost, forward after 69 s).  Few cases: 5 short-handed raids.
Picture `data_2026-12-26_clock/maps/defend_user_bot.png` (left): who came back at 7:51 was what was ON ITS WAY to the front, 1,300-2,000 outside the eco; the forward group in the north kept going at their base.
The rest of the front mostly went on forward meanwhile.  Most raids are met by what stands at home and what comes out of the labs.

## 2. The bot
**It does send units** ("nobody stopped it" in `2026-12-26_vision.md` 6 is wrong): the guard met 21 of 22 raids within 40 s, median 12 s (user 31 of 37, 9 s), and lost no more eco for the size of the raid (275 against 269 metal per 1,000).
**Where it fails: a raid as strong as what is at home.**  Game 11, 7:27: 12 raiders of 4,617 strength, home 4,735 split over a second raid in the north, the front (8,343) 2,400 outside and going forward; 1,625 metal lost, 8% of them dead after 40 s.
Its log: "nobody can meet 12 raiders in time" twice.
**Root cause:** `flank_guard` `RING` shuts out the main group and everybody over ~1,600 outside the base, always: "the front is never called back", written by me (#319), stricter than the user meant.

## 3. The change
`FLANK.FRONT` { HOME 1.5, OUT 3000, SHARE 0.4 } (off by default; on in `CORE_v5_MAPS`): when what can meet the raid from home is under 1.5x of it, front units come too, nearest first, from at most 3,000 outside, at most 40% of the front.
They are free again when the raid is dead or out of the ring (no chase).

**Expected (one 15-minute game v CORE_T1G_BLITZ):** in raids stronger than home/1.5 the front comes (0 of 5 before); it is forward again within ~80 s; no raid costs over 1,000 metal; raids that home can handle still leave the front alone.

## 4. Game 12 (front may step back; 15 minutes, ahead on phi, income 1,577 v 723)
| Expected | What happened |
|---|---|
| the front comes when home is short | 7:30: 25% of it came 1,020 back, raid dead in 27 s, 750 metal lost.  8:03: 26% came, but the guard itself called few (its rows: 0 from the front at 8:03, 11 at 8:32); the rest was on its way anyway |
| forward again within ~80 s | 56 s and 99 s |
| no raid over 1,000 metal | **wrong**: the 8:03 raid cost 2,130 (8:46-9:01); 12:32-12:46 cost 1,260 |
| raids home can handle leave the front alone | yes, 0-2% of it came after 10:00 |

**The 8:03 raid was not short of defenders.**  26 raiders (7,740), 10,900 at home when they came in and 15,000 by 8:21.  They ran down the edge of the base from north to south; ours ran along beside them: 13,000-14,000 within 700, only 1,200-4,900
of it in gun range, 2 raiders killed in 20 s.  Blitz 101 speed, Incisor 85 (range 230), Brute 72: who runs beside or behind them never gets there.  At 8:25 the guard dropped the raid (out of the ring); at 8:32-8:36 it changed between "meet" and "fight"
five times, with the meeting point at the edge of our buildings, so the 19 left came in there.  They died once 12,700-14,000 was in range (8:54-9:00: 11 of 14 in 6 s).
Picture: `data_2026-12-26_clock/maps/game12_raid_833.png`.  `in_range.py "name|infolog|m:ss"` follows a raid.

**The three costliest raids in games 6-12 are three of the four with the least of our nearby strength in gun range in the first 40 s** (16 raids of 1,500+ to 12:00; bot median 48%, user 55%):
game 8 7:51 16%, game 11 7:27 0% (nobody there), game 12 8:03 26%.  So two causes: nobody near (game 11; FRONT is for that), and near but beside them (game 12; open, #332).
The user's 19 raiders at 7:51 (BLZ3) ran into units that were in FRONT of them: 0% in range for 9 s, then 9,000+ at once and all dead by 39 s.
One game, one such raid: a lead, not a proof.
