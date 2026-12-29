# How do you win a reclaim field? (questions.md #36)

## 1. The point
User 2026-12-17, after the spam saturation runs: "The combat sim is studying the wrong thing; it is looking for value efficient trades but
that might not matter at all.  The question is how to win a reclaim field.  Give both sides ~100 m/s and all the energy needed and spine grids
to spend, and a starting 10 brutes of starting metal -- you could start with a mix of rez bots and brutes if that is shown to be better.  The
thing you want to find out is when to add rez bots, when to add brutes, when to add pounders, if and when to add spam.  It is not how do we
trade well, it is how to win the reclaim we are making.  It is not a set piece match, it is how to reinforce based on state and how to control
the units.  Diving to try and kill or force enemy rez bots off the field might be worth it ... A wreck field turns a 2x won game back to even,
if you can get it."

## 2. The situation this is about
Not one game moment but a recurring one: the middle of Full Metal Plate in the T1 window.  Both sides feed a contest army from ~100 m/s of
income; every fight leaves wrecks; the side that ends up raising or reclaiming them gains metal the other side paid for.  Earlier evidence:
- The user's Mariposa game (principles.md, Reclaim): 24.5k metal raised in a 16-min game with 42k produced; at 14-16 min ~4k a minute -- about
  the whole income.  Rez bots almost all on RESURRECT, following the fight onto the middle field.
- The bot's fronts game vs CORE_T1G (2026-12-16): a ~9k field at 11:14 that the bot nearly abandoned when it opened a second front (#24).
- The user: "a wreck field turns a 2x won game back to even".

## 3. What the arena measured until now
Set pieces: two fixed armies, spawned once, fought to the death, wrecks removed.  It answered "which formation / mix trades best for a fixed
value" -- and every answer (lines, concave, dive at 3x, spam vs Brutes) is about the exchange.  It has no income, no reinforcements, no wrecks
that persist, no rez bots, no time.  In the real contest none of those is fixed: the armies are a stream, the wrecks are a second income, and
who holds the ground when the shooting stops decides who gets them.

## 4. Why that is not the right measure (the mechanics)
Engine numbers (gamesim/defs.json, today's BAR):
| | metal | hp | speed | wreck metal | wreck reclaimTime | buildTime |
|---|---|---|---|---|---|---|
| Brute (corraid) | 235 | 2000 | 72 | 141 (60%) | 846 | 3900 |
| Pounder (cormart) | 320 | 1400 | 46 | 192 | 1152 | 9000 |
| Grunt (corak) | 43 | 280 | 81 | 25 | 150 | 1250 |
| Tick (armflea) | 21 | 60 | 132 | 12 | 72 | 800 |
| rez bot (cornecro) | 130 | 220 | 78 | 78 | 468 | 2800 (build power 200) |

If the engine's rates are the textbook ones (reclaim time = reclaimTime / build power; resurrect time = buildTime / build power -- **to check
in the arena**), one rez bot:
- **reclaims** a Brute wreck in ~4.2 s: **~33 metal/s, a third of the whole 100 m/s income per rez bot**, but at 60% of the unit's cost, and
  the metal must still be built (spine) and walked to the front;
- **resurrects** a Brute in ~19.5 s (~12 m/s of unit value), at 100% of the cost, **at the front** (no travel), but -- I believe -- at low hp, so
  it also needs repair (another ~20 s?).  To check.

So the two jobs trade wreck metal against rez-bot time: reclaim gives more metal per rez-bot second, resurrect more value per wreck and no
travel.  Which is better depends on what is scarce -- rez bots (they die: 220 hp) or wrecks -- and on how far the front is from the labs.  A
kill also stops being a pure loss for the side that died: the wreck goes to whoever holds the ground.  None of this exists in a set piece.

## 5. What more optimal looks like -- not known yet
That is the question.  The user's hypotheses, and mine:
- Rez bots early, scaled to the wrecks on our side (the user: rez bots "should tell you how fast they are adding full-hp units back and how
  much reclaim they have left -- if there is only 2k metal on the ground they can only ...").
- Holding the ground matters more than the exchange: a fight lost by a little but ending with our army on the wrecks may be won.
- Killing or chasing the enemy's rez bots (a dive) denies their half of the field.
- Pounders: out-range the Brute line; can hit rez bots behind the enemy front.  When they pay is open.
- Spam: open (#34: it does not buy fighting power; might buy rez-bot hunting).

## 6. The experiment: a reclaim-field contest (arena kind `field`)
Each cell is one contest, for `field_s` seconds:
- both sides get `income` metal/s (100) into a bank, energy free, build power unlimited (the spine); units bought appear at the side's lab
  (`lab` elmos from the field centre) and walk in;
- each side starts with ~10 Brutes of metal (2350) in the policy's mix, 700 from the centre;
- wrecks stay; reclaimed metal goes into the side's bank; resurrected units join that side;
- a POLICY per side says what to buy from the state (wrecks on our side, rez bots alive, who holds the field) and how to control: the Brutes
  run the dynamic concave (gap 50, sticky focus), Pounders stand behind the front at 0.85 x range, spam sticks, rez bots work wrecks behind our
  front and step away from enemies, optional hunters go for the enemy's rez bots;
- rows: a timeline every 15 s (bank, army value by type, rez bots, metal reclaimed, value resurrected, wreck metal by half, value near the
  centre) and a final row.  **The score is army value + bank at the end** (both sides had the same income, so the difference is the fight AND
  the field together); also the field share (what each side raised or reclaimed).

### Expected (written before the runs)
- **E1** Brutes only vs Brutes only: about even (slot check); wrecks pile up in the middle and nobody takes them.
- **E2** Rez bots scaled to our wrecks beat Brutes-only clearly (> 2k of value at 5 min), mostly through the field, not the exchange.
- **E3** Starting with rez bots (8 Brutes + 3 rez) vs 10 Brutes: a little worse in the first fight, better by the end -- if the start fight
  makes wrecks on our side.
- **E4** Reclaim vs resurrect: with 1700 elmos of rush distance, reclaim yields more if rez bots are scarce; resurrect wins when rez bots are
  many and wrecks few.  I don't know which regime the default lands in; I'd guess resurrect, since the user's games show it.
- **E5** Hunting enemy rez bots (spam hunters) beats the same metal in Brutes against a rez-heavy opponent; worthless against Brutes-only.
- **E6** Pounders: small or no gain at 1700 rush distance (they walk slowly and the fight is a melee); maybe positive against rez bots behind a line.

## 7. Results

**Smoke runs (150-180 s, Brutes only vs Brutes only / vs one rez bot) -- a finding before any policy comparison: the field is no-man's-land.**
Both armies run the same concave (kite below 1.3 in an even fight), so they stand facing each other at range; units die on the contact line,
and the wrecks lie between or under the two lines.  After 3 min there were 4-6.6k of wrecks on the ground and almost none out of the enemy's
reach: the one rez bot of the rez side reclaimed 0-280 metal.  **A wreck field cannot be worked by the side that does not hold the ground past
it** -- the user's "always push" seen from the reclaim side: the field goes to whoever pushes the other back by at least their range, or to
whoever accepts working inside their reach.  First version's rule (work only wrecks > 500 from any enemy) was too strict for that reason;
now a policy sets the risk:
- `rez_pad`: rez bots work only wrecks out of each armed foe's own range + pad (0 = just out of reach; < 0 = inside it), and step back
  inside range + pad - 40;
- the rez DEMAND counts our wrecks = wrecks whose nearest armed unit is ours (how many rez bots), separate from where they may work;
- `army.push` / `army.kite`: the line's segment odds to step in / step back (defaults 99 / 1.3, i.e. never press, give ground at < 1.3).

**Round 1** (300 s, 100 m/s, lab 1600 from the centre; each policy as side b vs Brutes-only, both orientations; 2 contests each; score =
alive metal + bank, a - b; data `knowledge/combat/field_2026-12-17/r1_keep.jsonl`):
| b's policy | a - b | b reclaimed | b resurrected | b rez bots built / lost | wrecks left |
|---|---|---|---|---|---|
| Brutes only (mirror) | +1.8k (a 2/2) | 0 | 0 | 0 | 15.1k |
| press (push 1.0, kite 0.6) | +1.3k | 0 | 0 | 0 | 19.7k |
| resurrect, pad 0 | **-2.6k** | 0.1k | 1.3k | 16 / 3 | 12.6k |
| resurrect, pad 150 (safe) | -0.5k | 0 | 0.4k | 8.5 / 0 | 14.1k |
| resurrect, pad -120 (risky) | -1.1k | 0.1k | 1.9k | 21.5 / 12 | 11.7k |
| press + resurrect | -1.8k | 0.1k | 0.9k | 17.5 / 2.5 | 13.8k |
| **reclaim, pad 0** | **-10.7k** | **15.1k** | 0 | 11 / 1.5 | 6.6k |
- **The mirror is not even: team 0 won by 1.8k both ways** -- a bias in the referee (it acted for a first every tick) or the engine.  Fixed for
  round 2 by alternating who acts first each second, and by running every pair with the teams swapped too.  Round 1's policies were all side b,
  so their gains are if anything understated.
- **Reclaim beat everything by a wide margin: +10.7k in 5 min** (on ~30k of income each), with 11 rez bots and 1.5 lost.  It took 15k of the
  ~22k of wrecks; the other contests left 12-20k lying on the field.
- **Resurrected units come back at 5% hp** (measured: `rez_hp0` 0.05-0.06) -- so a raised Brute needs a raise (buildTime / build power ~ 20 s)
  AND a repair (about as long) before it is worth its cost; one rez bot raises ~6 m/s of value that way against ~30 m/s reclaiming.  With
  build power free and the lab 1600 away, metal now beats a unit at the front later.
- Pressing alone did not help (the mirror's line already trades evenly); playing rez bots safer (pad 150) raised less, riskier (pad -120) raised
  more but lost 12 of 21 rez bots.

**Round 2** (same set-up; acting order alternates each second; every policy X vs `rec` -- reclaim, pad 0, 1 rez bot + 1 per 700 of our
wrecks, max 15 -- with both team orders and both orientations, 4 contests; X - rec, alive metal + bank; data `r2.jsonl`):
| X | X - rec | the 4 contests |
|---|---|---|
| Brutes only | **-9.6k** | -9.3 / -12.2 / -12.3 / -4.4k |
| reclaim, pad 150 (safe) | -8.5k | reclaimed ~0: no wreck was ever 150 out of reach |
| reclaim + press (push 1.0, kite 0.6) | -7.7k | +5.2 / -17.5 / -16.7 / -1.9k; lost 10 of 15 rez bots |
| resurrect | -6.2k | |
| mix (resurrect Brutes, reclaim the rest) | -5.0k | |
| reclaim, 1 per 1500 (max 8) | -1.9k | |
| reclaim, pad -120 (risky) | -1.0k | lost 14-17 of 16-24 rez bots |
| 8 Brutes + 3 rez bots at the start | +0.6k | |
| reclaim, 2 + 1 per 400 (max 30) | +0.7k | |
| (mirror rec vs rec) | -2.3k | **-6.6 / +1.9k** |
- **Noise is large**: the mirror swung by 8.5k.  A field snowballs -- the side that reclaims first buys more, holds the ground, reclaims more --
  so differences under ~4k are not resolvable with 4 contests.  What is resolved: reclaiming at the edge of the enemy's reach beats not
  reclaiming (-9.6k), resurrecting (-6.2k), mixing (-5.0k), playing it safe (-8.5k) and pressing into an even line (-7.7k).
- **Where the rez bots work matters more than how many**: pad 150 got nothing, pad 0 everything, pad -120 about the same as 0 but at the
  cost of most rez bots.  The work zone is the strip just behind our own line -- the wrecks our own dead leave -- and it exists only while the
  line holds.
- **Pressing lost**: stepping in at even odds traded the line away and, with it, the strip the rez bots work in.  In this set-up holding the
  line and reclaiming behind it beat pushing.  (Caveat: the user's "always push" is about a local lead; an even mirror has none.)

**Round 3** (X vs `rec`, 4 contests unless noted; data `r3sup.jsonl`, `r3cap.jsonl`):
| X | X - rec | X reclaimed | rec reclaimed | rec rez bots built / lost |
|---|---|---|---|---|
| rec + **Pounders 20%**, targeting rez bots first | **+12.1k** (+15.6 / +10.9 / +21.6 / +0.4k) | 5.8k | **0.6k** | 17 / 13 |
| rec + Pounders 20%, plain targeting | **+10.9k** (+11.4 / +6.3 / +12.8 / +12.9k) | 4.8k | 1.1k | 19 / 14 |
| rec + **Grunts 10% hunting rez bots** | **+10.6k** (+16.9 / +5.6 / +13.4 / +6.7k) | 9.6k | 1.7k | 32 / 29 |
| rec + Ticks 8% hunting | not measured: the batch ran at ~0.2x and timed out (Ticks bought and killed endlessly) | | | |
| **labs capped at 130 m/s:** resurrect (6) | -4.4k | 0 (0.7k raised) | 7.4k (3.1k of it banked, unspent) | |
| capped: mix (6) | -4.2k | | 6.3k | |
| capped: Brutes only | -7.6k | 0 | 9.1k (4.9k banked) | |
- **Denying the enemy's rez bots is worth as much as working your own.**  Both Pounders and Grunt hunters won by ~11-12k, and in both the
  loser's reclaim fell from ~5k to 0.6-1.7k while it lost most of its rez bots (13-29).  Pounders did it with no losses of their own (16-17
  bought, all alive) by keeping the strip behind the enemy line under fire; the Grunts by running at the rez bots, dying a lot (272 bought for
  46 alive) and still paying.  The user's "diving to try and kill or force enemy rez bots off the field" -- confirmed in the arena, and it is the
  biggest effect measured after reclaiming itself.
- Part of the Pounder effect is the referee's rule, not only the shells: the enemy's rez bots step back inside each armed foe's range + pad,
  so 800-range Pounders push them 800 back from wherever a Pounder stands.  A person would accept some risk there; still, rez bots that stay
  die (13-14 lost).
- **Capping build power did not flip reclaim vs resurrect**: with the labs at 130 m/s (income + 30%), reclaim still led by ~4.4k; its extra
  metal partly sat in the bank (3.1k), but resurrect raised only 0.7k in 5 min.  The first 2 contests (even) were noise.  The 5%-hp raise is the
  reason: a raised Brute costs ~40 s of a rez bot's time.

**Round 4** (head to head and against an opponent with no rez bots; 4 contests each; data `r4.jsonl`):
| X vs Y | X - Y | contests | notes |
|---|---|---|---|
| rec + Grunt hunters vs rec + Pounders | **+10.0k** | +4.0 / +17.2 / -4.1 / +23.0k | the Pounder side lost 32 of 34 rez bots, reclaimed 2.6k vs 7.3k |
| rec + Pounders + Grunt hunters vs rec + Pounders | +10.4k | +8.3 / +9.7 / +4.6 / +18.9k | |
| Brutes + Pounders 20% vs Brutes only (no rez on either side) | **+3.7k** | +4.0 / +6.6 / +3.1 / +1.2k | Pounders pay as fighters too, at this rush distance |
| Brutes + Grunt hunters vs Brutes only (no rez bots to hunt) | -0.9k | -4.4 / +0.6 / -0.5 / +0.8k | with nothing to hunt they are spam (#34) |

Replay (8 contests, one engine; positions are the cell centres; `a` = team 0):
`2026-12-17_22-39-57-728_Full Metal Plate 1.7_2026.09.03.sdfz`
| cell | time | a (team 0) | a vs b | score a / b |
|---|---|---|---|---|
| (3394,3394) | 0:03-5:03 | west | rec v rec+Pounders | 0.7k / 23.4k |
| (8894,3394) | 0:03-5:03 | east | rec v rec+Pounders | 21.7k / 29.4k |
| (3394,8894) | 0:03-5:03 | west | rec+Grunt hunters v rec | 20.2k / 18.3k |
| (8894,8894) | 0:03-5:03 | east | rec+Grunt hunters v rec | 21.4k / 6.7k |
| (8894,3394) | 5:15-10:15 | west | resurrect v rec | 16.1k / 25.6k |
| (3394,8894) | 5:15-10:15 | east | resurrect v rec | 23.6k / 22.9k |
| (8894,8894) | 5:22-10:22 | west | Brutes only v rec | 15.9k / 28.2k |
| (3394,3394) | 5:29-10:29 | east | Brutes only v rec | 16.1k / 26.6k |

**Round 5: a long rush** (lab 4000 from the centre, one 9000-wide cell; resurrect vs reclaim, 4 contests; `r5lab.jsonl`): resurrect -1.8k
(-2.8 / -1.6 / -0.3 / -2.3k), against -6.2k with the lab at 1600.  The gap shrinks with distance, as expected (a raised unit saves the walk),
but reclaim still led.  The resurrect side raised only 0.2k in 5 min -- and that points at the referee's rez control as much as at the game:
rez bots step back whenever a foe comes within reach and pick a new wreck, so a 4-s reclaim survives the interruptions and a 20-s raise (plus
a 20-s repair) mostly does not.  A player keeps a raise going a little longer, or raises wrecks a step further back.

## 8. What it teaches
1. **The field belongs to the side whose line stands past it.**  Two even lines leave the wrecks between them; nobody can work them.  Rez
   bots work the strip just behind their own line -- the wrecks their own dead leave -- at the edge of the enemy's reach (pad 0 got ~15k in
   5 min, pad 150 nothing, pad -120 the same as 0 but lost most rez bots).
2. **Kill or push the enemy's rez bots: it is worth as much as working your own.**  Grunt hunters (10% of army value) or Pounders (20%) took
   the enemy's reclaim from ~5k to 0.6-2.6k and won by 10-12k in 5 min; hunters beat Pounders head to head (+10k).  The user's dive on rez bots
   is the largest effect after reclaiming itself.
3. **When to add what (in this arena):** rez bots from the start and scaled to our wrecks (the counts tried were all about equal); Pounders
   always at this rush distance (+3.7k even with no rez bots, +11-12k against rez bots); spam only as rez-bot hunters, only while the enemy
   has rez bots on the field (otherwise ~0, as in #34); Brutes for the rest.
4. **Reclaim beat resurrect here** -- raised units come back at 5% hp, so a raised Brute costs ~40 s of a rez bot's time, ~6 m/s of value vs
   ~30 m/s reclaiming.  The gap shrank with rush distance (6.2k at 1600, 1.8k at 4000) and with capped build power stayed (4.4k).  This
   disagrees with the user's own play (mostly RESURRECT in the Mariposa game), so it is a question, not a principle yet: the referee's rez
   control interrupts long raises, and real games have longer rush distances, less build power and repair from other sources.
5. **Pressing an even line lost** (-7.7k): it trades the line away and with it the strip the rez bots work in.  Consistent with "push as far
   as they let you" -- in an even mirror they do not let you.

Limits: the arena is directional only (user); same controller on both sides; open ground, no labs to defend, no other fronts; the rez
control is simple (nearest wreck, step back in reach); noise is large (a mirror swung 8.5k) -- only effects of ~4k+ are resolved.

## 9. Abstraction
`concepts.md`: **Contested income and its collectors** (candidate) -- income that goes to whoever holds the ground (wreck fields, also expansion
spots), where the units that collect it are worth far more than their cost, so denying the enemy's collectors is as valuable as collecting.
