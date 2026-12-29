# Bombers through AA, radar outside the base, Wasps after Shurikens (2026-12-23, questions #95-#100)

All on in CORE_v5_BANDS_VECH, against CORE_v5_BANDS_UPG.  Games: 20261223_001317 (12 min), 001557 and 001725 (20 min).

## 1. Bombers (#95, #97)
- **Before** (234223, 234601, 234847): a cap on expected damage (0.45 x health) on a straight route.  Four of six bombers died without dropping, after 1-5 minutes of waiting.
- **Why wrong.** A T1 bomber loses its worth with time (the AA only grows), and waiting near the enemy kills it as well.  Its price is sunk; the drop is the return.
- **Now.** Least-AA route (Dijkstra on a 320 grid, one expected damage = 20 elmos of detour), always a pass, no turning back.
- **Result.** All 6 dropped, all 6 died within about 15 s.  Mexes / winds dead right after the passes: ~6 (001317), 7 and 7 (001557), 5 and 4 (001725).
  The attacker is often not logged (the bomber is dead when the bomb lands), so this is by place and time.
- The expected damage is about 2-3 x too high: 0.3-1.7k expected to the drop, 680 health, all got there.  Good for comparing routes, not as a forecast.
- Fire state was only set at the first pass; now from birth, checked every 2 s.

## 2. Radar (#96)
- The ring job sat in a phase that bots on bands never enter.  Now: 2 cons at 4:00, the enemy side first, then towards the enemy.
- 001557: 3 towers at 7:00, 4 at 8:00, 6 at 10:00.  The forward ones (from ~5,765, 6,109) have not stood in any game: the con is chased or killed.

## 3. Shurikens and Wasps (#98, #99)
- Shurikens at 8:00 / 10:00: 8 / 10 before; 11 / 20, 9 / 17 and 16 / 27 now.
- Strikes: 4 in 001557.  "Too few near" is the main reason; the row now says how many were short.
- Wasps from 9:55 and 9:04 at 500 m/s, but only 2-4 by 14:00: one T2 air lab cannot "make tons".  Gate raised to 1,000 m/s afterwards (not yet played).

## 4. The wall (#92)
Teeth go up (5-10 by 6:30), then the Trapper is chased off, and a place nearer to us does not hold either.  Still no contain.
