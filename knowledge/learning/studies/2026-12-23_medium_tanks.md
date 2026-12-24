# What beats medium tanks (questions #114, #115, #118) -- 2026-12-23

**The point (user):** "the things worth figuring out are what ground units to make to fight medium tanks ... demons that have rez bots behind them and stay
at the edge of range will be able to kill medium tanks very effectively but you can't pay ~10k metal for the lab and 6k metal for the unit until there is the
space for it ... 5 mammoths might do very well with brutes in front of them".

**Measured in the arena** (`combat_arena.py --set ctl`, equal metal-equivalent, our side `range_kite` = step back from the nearest enemy inside 85% of range, their
side FIGHT; flat open cell, blob against blob, 1-2 fights per row; `knowledge/combat/medium_2026-12-23/`).  Share of our value left / theirs left:

| ours | v Brutes 24k | v Brutes 40k | v Tigers 24k | v Tigers 40k |
|---|---|---|---|---|
| **Banishers** (T2 vehicle lab) | 0.67 / 0 | 0.90 / 0 | 0.75 / 0 | 0.85 / 0 |
| **Banishers + 12% rez bots** | 0.88 / 0 | 0.84 / 0 | 0.88 / 0 | 0.84 / 0 |
| **Demon** (gantry) | 1.0 / 0 | 1.0 / 0 | 1.0 / 0 | 0.5 / 0 |
| Demon + rez bots | 0.87 / 0 | 0.89 / 0 | 0.87 / 0 | 0.89 / 0 |
| Tigers | 0.36 / 0 | 0.50 / 0 | 0 / 0.23 | 0.06 / 0.06 |
| Mammoths | 0 / 0.63 | 0 / 0.74 | 0.33 / 0 | 0 / 0.14 |
| Mammoths + 50% Brutes | 0 / 0.24 | 0 / 0.38 | 0.62 / 0 | 0.55 / 0 |

(A "left" share counts whole units still standing, so a Demon fight is 1 or 0: 1-2 Demons per side.)

- **It is the stepping back, not the unit.**  The same Banishers told to FIGHT lose to Brutes (0 / 0.70 at 12k, 0 / 0.58 at 36k); 2 Demons on FIGHT lose to 36k of
  Brutes (0 / 0.63) and win untouched when they keep their distance.  Range 800 (Banisher) and 700 (Demon) against 350 (Brute) and 410 (Tiger).
- **Banishers beat what else could come at them** (24k, `weak.jsonl`): Grunts 0.83, Gators 0.67, Thugs 1.0, Tzars (corgol, told to step back at 24k; see below) 1.0, Sheldon-class corhrk 1.0; only an equal force
  of Banishers holds them (0.08 / 0.25).  Not tested: aircraft, defences, broken ground, an enemy that spreads out or comes from two sides.
- **Mammoths are not the answer to Brutes**, alone or behind them -- the arena says the opposite of what we both assumed.  They do win against Tigers with Brutes in
  front.  Possible limits of the test: in a game Mammoths are repaired and hold a place; here they walk at a blob.
- Sheldons, corhrk, Termites, Karganeths and corcan lose or never finish in this set-up.

**Cost of getting there.**  Banishers need one T2 vehicle lab (2,600 metal), which the band's own vehicle cons can place.  A Demon needs the gantry (8,000) and is ~6k itself.
So Banishers first; a Demon once ~14k is a couple of minutes' income.  eco_sim (3 seeds, median income 8 / 10 / 12 min): T2 bots first (T1 bot lab, its con, then the
T2 bot lab) 321 / 554 / 1083; the T2 vehicle lab directly 375 / 666 / 1140.

**What it teaches:** range only counts if the unit uses it.  A unit that outranges the enemy and gives ground is worth several times its cost against one that has
to close; standing still it is worth less than its cost.  So control and choice of unit are one decision.

## Later the same night: Tzars in front of the Banishers (`tzar.jsonl`, 2 fights a row)

Share of value left, ours / theirs, everything stepping back:

| 48-50k metal each | v Brutes | v Tigers | v Banishers |
|---|---|---|---|
| Banishers | 0.88 / 0 | 0.83 / 0 | 0.17 / 0.13 |
| 60% Banishers, 40% Tzars | **1.0 / 0** | **1.0 / 0** | **0.45 / 0** |
| Tzars | 1.0 / 0 | 0.86 / 0 | 0.36 / 0 |
| 75% Banishers, 25% Pounders | 0.76 / 0 | 0.76 / 0 | 0.42 / 0 |

- **Tzars also win when they just attack** (0.71-0.79 against Brutes and Tigers, 0.43-0.75 against Banishers): the only unit tried so far that does not need the micro.
  Slow (39) and with a wide splash (130), so they belong in front of the Banishers, not in the Brutes' melee.
- At half the size (24k = 3 Banishers and 1 Tzar) the mix is no better than Banishers alone.  Two fights a row: gaps under ~0.2 mean nothing.
- This is also the answer to a mirror: Banishers only draw with Banishers, the mix beats them.
