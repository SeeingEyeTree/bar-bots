# How to build things: the FIELDS opening (2026-12-20, question #41)

## 1. The point
User, after watching the FIELDS games (screenshot: the first minutes; field squares, a lone nano frame showing "ETA ???"):
> "I think it is worth studying how to build things I guess.  You have the commander skip helping build the first two nanos, the second con
> walks to narina out side of range of the first few nanos that are getting built and builds a nano by itself.  At 3 min it is 55% behind on
> m/s.  It just breaks a lot of the princples for building things.  So you want to build things as quickly as possible since you only get the
> value out of them once they are finshed if you have 3 33% done wind tunrbines that is the same cost as 1 that is done but they give you
> nothing.  You need to balance that you with the fact that build power is not global it is a local recource it has a limited range it can
> move but when moving it you are losing build time since it is not working.  You genrally want to have all the metal/bp spent and not banking
> it since it does nothing in the bank.  Have needs be the base line not T1 ...  The first few nanos don't have a plan.  They are around the bot
> lab bot no eco is being built around them. ...  For the feilds you can have one con walk backwords and it is in range of most of the slots
> where it would build.  This just breaks most of the ways you should build things, need to find and figure out how to build things."

Games:
- CORE_v5_FIELDS, the opening, 0:00-4:00, team 0: real games `game_results/20261220_140700` (game 5) and `20261220_140335` (game 4);
- eco_sim `ecosim/runs/fld20g`, seed 1;
- the baseline is CORE_v5_NEEDS (user: "Have needs be the base line"): real game `20261217_112025`, eco_sim `ecosim/runs/needs20`.

The other parts of the message are queued as #42-#48.  Several share this study's cause; see part 6.

## 2. Game state
Macro.  Nothing has fought yet: this is a pure build race.

Tracker `metal_inc` / metal bank, real games:

| | 1:30 | 2:00 | 2:30 | 3:00 | 3:30 | 4:00 |
|---|---|---|---|---|---|---|
| FIELDS g5 | 9 / 416 | 14 / 321 | 16 / 114 | 23 / 16 | 28 / 17 | 40 / 18 |
| FIELDS g4 | 9 / 406 | 14 / 317 | 19 / 173 | 21 / 29 | 26 / 14 | 35 / 17 |
| NEEDS | 7 / 332 | 11 / 11 | 26 / 17 | 35 / 138 | 42 / 157 | 68 / 396 |

FIELDS is 34-40% behind at 3:00 and 41-48% at 4:00 (the user saw 55% at a moment around 3 min).  It banks 300-420 metal through 2:00, when
NEEDS has spent its starting bank.

Builders (both bots): the commander (300 BP, reach 161) and cons from a bot lab, one every ~25 s (corck: 85 BP, reach ~146, speed 34.5).
Unit costs (`ecosim/unitdefs.lua`):

| | build time | metal | one con (85 BP) | con + commander (385 BP) |
|---|---|---|---|---|
| mex | 1870 | 50 | 22 s | 4.9 s |
| wind | 1680 | 43 | 20 s | 4.4 s |
| nano | 5300 | 230 | **62 s** | 14 s |

## 3. What happened (game 5, `bot_echo`)
- 0:46: lab #1 done.  `[SLOT] block 1: the corlab already standing in lab slot 1 is its lab`; block 1 opens: 4 nanos around the lab.
- 1:06: `[LN] starter placed, commander helps the lab with con #1`.
- 1:09: `[FLD] con #1 drives off the lab's pad for the spine`, and `[LN] commander joins its lane` (field A).  From here the commander and
  con #1 work apart: con #1 builds block 1's nanos alone, and the commander places field A's squares, out of their reach.
- 1:34: con #2 out.  It walks to field D; `first build on lane 4 20 s after it joined`.  Its first square is a nano: the nano rule sees 0
  nanos in reach of the next square.  It builds that nano alone, out of reach of block 1's nanos (the user's "builds a nano by itself").
- 1:58: con #3 out, to field B, first build 2:23 (45 s of walking in all).  2:38: con #4 out, to field C, first build 3:16 (83 s in all).
- 3:01: `[SLOT] ... nanos allowed 4 ... parked 2`: two of block 1's nanos are parked, with nothing in reach to build.
- eco_sim, the same opening: no nano finished until 2:30.  From 1:30 to 3:00 two nano frames (460 metal) stand unfinished with one con each.
  NEEDS' first nano stands at about 1:26.

What the bot believed: every rule did what it was written to do.  Con #1 "goes to the spine" (`SPINE_CONS` 1).  Each new con takes "the field
with the fewest builders" (`F.PickField`).  A field's first square is a nano because "the next square has fewer than 2 nanos in reach"
(`F.SlotKind`).  No rule looks at where the build power already is.

## 4. Why it is not optimal
**In game terms.**
- **A thing gives nothing until it is finished.**  Metal and energy in a frame are spent but idle.  Two builders on two frames finish both at
  time T; the same two on one frame and then the other finish the first at T/2 and the second at T.  The total is the same, but the first
  works for T/2 longer.
  - A lone con on a nano holds 230 metal idle for 62 s; with the commander beside it, for 14 s.
  - In FIELDS' opening the builders are on 5 sites with 1 builder each, and the slowest items (nanos) are the ones built alone.
- **Build power is local.**  A nano reaches 400, a con ~146, the commander ~161.  Builders 400+ apart cannot help each other, and a builder
  that walks is not building.
  - FIELDS sends each new con to the emptiest field, the farthest from the others: 20 / 45 / 83 s of walking.
  - Block 1's nanos stand where the only work is the lab, so two of them were parked at 3:00.
- **Banked metal does nothing.**  300-420 metal sat in the bank to 2:00 because the build power was too thin and too spread to spend it.
  NEEDS had spent it by 2:00, on eco next to its builders.

**In bot terms** (`bar_framework/macro_runtime.lua`, `bar_framework/fields.lua`):
- `Con1BuildsNano()` (macro_runtime.lua:960) is what makes the commander help con #1 with a nano.  It looks for con #1 in the field crew
  (`crew.cons[TS.con1ID]`).  In FIELDS con #1 is the spine's (`TS.FieldsCon` -> `FieldsToSpine`), so the test is always false and the
  commander never helps.  This is the user's "commander skip helping build the first two nanos".
- `TS.FieldsCon` -> `F.PickField` gives a new con "the fewest builders, then the nearest".  The four fields start empty, so cons #2-#4 go to
  the three untouched fields, wherever those are from the lab door.
- `F.SlotKind`: a nano when the next free square has fewer than `COVER_MIN` (2) nanos in reach.  At a fresh field that is always true, so a
  con's first job there is a 62-s nano alone.
- The spine's block 1 is a lab with 4 nanos (the drawing), opened at once by slot_spine.  Those nanos are BP for the lab's queue (cons, every
  ~25 s, gated by the bank), not for eco.  Nothing puts eco in their reach.  Nothing in the fields design says where the first nanos go:
  that is the user's "the first few nanos don't have a plan".
- eco_sim showed the gap (FIELDS 23 vs NEEDS 35 m/s at 3:00), and the 62-s nanos were in its "slowest" list, but the passes so far tuned the
  later game.

## 5. What more optimal looks like
The objective in the opening is the fastest growth of income.  That means every bit of metal and BP working on things that finish soon,
where the builders already are.  The principles (user, this point):
1. **Finish before starting.**  Put the BP in reach on as few frames as possible, so things finish one after another.  Start a second frame
   only when the first already has all the help in reach.
2. **BP is local; moving costs build time.**  Build next to the BP you have.  Put new BP where it reaches the next work and the current work.
   A new con starts where it comes out (the lab door), not across the map.
3. **Spend it all.**  No bank while there is BP in reach; no idle BP while there is metal.  Add BP where the metal would otherwise bank.
4. **Every nano has a plan:** eco is built in its reach from the moment it stands.

Evidence:
- **NEEDS** (the user's baseline) does these things.
  - The commander helps con #1 with the first nano (1:13 and 2:28 rows).
  - The nano stands on the line next to the squares the commander is building, so it adds 200 BP to the eco at once.
  - Con #2 starts 0 s after it comes out (its lane starts at the lab).
  - Bank 11 at 2:00; income 35 vs 23 at 3:00.
- The existing tracker / find_weakness measure separates the two bots (`slow_builds`; part 6).
- Not known yet: the best order for a fresh field.  The user's last point (#48), one con walking back along a column in reach of most of its
  squares, is a different answer to "where should the builder stand" and has not been studied.

## 6. What this teaches about the game
- New principle (`principles.md`, Economy): **"Finish what is in reach before starting more: work in progress is idle metal, and build power
  is local."**  Evidence: user (this point) + measured (eco_sim and real-game numbers above).
- The measure is already there:
  - find_weakness `slow_builds`, builds over 20 s by 6:00: NEEDS 8-9, FIELDS 22-32 (games 3-5, 27 in game 2);
  - `build_mistakes`, the first build over 45 s: FIELDS 2:30 in every game, NEEDS 6:30-7:00.
  A new opening should bring "by 6:00" down to NEEDS' level before anything else is judged.
- The same cause sits under several of the user's points: #42 (finish first), #43 (BP is local), #44 (spend it all) and #46 (no plan for the
  first nanos) are the same mistake seen from four sides.  #47 (what carried over from the nano cols / line scaling) is the wider version:
  NEEDS' line and nano cols had these rules built in (nanos next to the slots the cons build, cons on lanes that start at the lab), and FIELDS
  dropped them with the line.
- New question: how to lay out a field build so a con's stop is in reach of the most squares it will build (user #48, walking back along a
  column), against how many builders share a field.

## 7. Abstraction
Proposed concept, **"Work in progress and local build power"** (`concepts.md`, `candidate`; it extends *time to value* to building).  Spending
is idle until the thing is finished, and build power only works in reach, so:
- concentrate the BP in reach on the fewest unfinished things;
- start new work where BP already is, or place new BP where it reaches both the current and the next work;
- move BP only when the work in reach is done or saturated (moving is build time lost).

It should hold for eco, labs (a queue of half-built units; assisting a factory), repair, reclaim and rez (one wreck at a time), at any tier.
Measure: metal in unfinished frames over time (WIP metal-seconds); builds over 20 s; builders per active frame; builder travel share.

## 8. Experiment (user: "Go ahead")
Expected (written before running):
- builds over 20 s by 6:00 from 22-32 down to under 12;
- bank at 2:00 under 50;
- income at 3:00 / 4:00 at NEEDS' 35 / 61 (sim) or better.

Changes, all fields / line_crew options, off by default, so CORE_v5_NEEDS gives the identical order stream:

| option | what it does |
|---|---|
| `RUNS = "near"` | each field starts at its edge column nearest lab #1 and sweeps away; columns run from the spine outward; the stop stays on the unbuilt side (a filled column of mexes, 64 wide on a 64 pitch, is a wall) |
| `PICK = "near"` | a new con takes the field whose next square is nearest it |
| `NANO_HELP` | a nano square only with a standing nano or the commander in reach of it |
| `FRAME_HELP = 3` | every field frame gets the 3 nearest standing nanos at HANDOFF priority, the spine's too (block 1's nanos build the eco around them) |
| `Con1BuildsNano` | also sees a spine con #1 building a nano, so the commander helps it |
| `NANOS_HELPED = 1` | as in NEEDS, the commander helps one nano, then builds eco |
| `SPINE_FIRST_NANOS = 1`, `SPINE_AGAIN = 40` | con #1 leaves block 1 once 1 nano stands; the spine gets a con again from 40 m/s |
| `GUARD = k` (tried, not kept) | a field con helps the nearest frame-dropper with fewer than k helpers |
| `LINE_WIND_SPILL_STORE = 3000` (kept, no effect in the opening) | the spill rule needs more energy storage than this |

What happened (eco_sim, seeds 1-2, median income in m/s):

| | 3:00 | 4:00 | 5:00 | 6:00 | 8:00 | 10:00 | 12:00 | builds > 20 s by 6:00 |
|---|---|---|---|---|---|---|---|---|
| before (fld20g) | 26 | 45 | 87 | 155 | 507 | 1013 | 1685 | 33-37 |
| + near / pick / nano help, commander helps 2 nanos | 21 | 38 | 64 | 111 | 320 | 674 | 1330 | 33 |
| + frame help, 1 helped nano (fld20i) | 28 | 45 | 94 | 151 | 414 | 914 | 1538 | 35 |
| + GUARD 2 (fld20j) | 23 | 49 | 90 | 154 | 345 | 792 | 1403 | **8-9** |
| + GUARD only in a metal stall (fld20k) | 23 | 49 | 90 | 149 | 372 | 856 | 1448 | 9-10 |
| fld20i + con #1 leaves block 1 after 1 nano (**fld20n, kept**) | **32** | **58** | **109** | **187** | **567** | **1108** | 1621 | 36-41 |
| NEEDS | 33 | 65 | 112 | 166 | 435 | 714 | 937 | 9-15 |

What it showed:
- **Surprise 1: finishing faster did not raise income.**
  - GUARD 2 (three cons per frame) brought the median mex build time from 19 s to 5 s and the slow builds by 6:00 down to NEEDS' level.
  - But income was no higher, and from 8:00 lower: fewer frame droppers once metal is no longer short.
  - In a metal-short opening, metal is the limit.  Finishing a frame sooner only moves its income a few seconds earlier, about 30 metal a
    mex.
  - So the build-time measure is about time to value, not by itself about growth.
- **Surprise 2: the real cost was BP before the resources to use it.**
  - In every version so far con #1 built block 1's four nanos back to back, about 3200 E each, on ~200 E/s.
  - The cons stalled on energy 41% of 1:30-2:00 and on metal 25% of 2:00-3:00.
  - NEEDS' con #1 builds one nano (with the commander), then winds.
  - With con #1 leaving after one nano, the stall went and income at 3-5 min came to NEEDS' level (32 / 58 / 109 against 33 / 65 / 112).
  - From 6:00 FIELDS is ahead: 187 vs 166 at 6:00, 1108 vs 714 at 10:00.
  - This is the user's "the first few nanos don't have a plan" in numbers: BP that comes before the metal and energy to use it starves the
    eco that would pay for it.
- **Not met:** builds over 20 s by 6:00 are still 36-41 (expected under 12).
  - Field squares are still built by one con each (median mex 19 s).
  - GUARD fixes that but costs growth later.  A rule that groups only while it pays (by the metal / BP state) is open.
- **New problem, the next point (#44 "spend it all"):** from 8:00 the eco outgrows the spending.
  - Bank 9k at 8:00 and 36k at 12:00.
  - The sim's bottleneck reads "metal floats (BP short)", then "work/BP" with 16-36% of BP idle.
  - The army labs come one block per ~20 s, and lab #1 goes to the army only at 9:46.

**Real game 6** (`game_results/20261220_151241`, the kept opening, 12 min vs CORE_T1G):
- Lost: commander killed by Raiders at 10:06.
- Opening income (tracker `metal_inc_avg`) at 3 / 4 / 5 / 6 / 7 min: 20 / 39 / 71 / 142 / 186, against T1G's 28 / 59 / 94 / 110 / 180.
- Builds over 20 s by 6:00: 17 (games 3-5: 22-32).
- **Army about 0 at 6:00 and 8:00 against T1G's 3.0k and 8.2k.**  The eco went from 7:00 (income 186 -> 22 by 10:00).
- Flags: `commander_exposed`, `bad_trades` (8.6x), `no_ground_defense` (6 snapshots), `builder_attrition` (27 cons lost).
- The eco gain is real, but an eco that cannot turn into army when the enemy comes is lost with everything in it.

## The user's conclusion (2026-12-20, after this study)
> "One thing with this new layout is dule use bp.  Part of the gain here is that if you can do the layout in such a way where the spine nanos
> can reach some of the eco buildings.  So if the army value is enough the can build eco, or if it needs more it can focues more on army.  The
> same bp can both work on eco or army depending on need.  I think the real solution is to put everything in nano cols/ the clasice afus stack
> set up.  The problem is that you need distrubited bp since t1 eco takes up so much area but you want your bp concetrated so you can do things
> quickly and can react ...  To execute this well the bot needs a good understanding of what it needs and it needs to manage its space well.
> I think for right now lets just work look at dule use bp having it concentrated, and getting it scaling as fast as it can.  We are effectivly
> making the nano cols but giving it all of the jobs.  I think we need to add a new tracking for empty space that can be reached by bp and has
> a con that could place something there.  Basicly How fast can it react to something."

This is where the study ends.
- The opening's lesson (finish in reach; no BP before the resources to use it) holds.
- The layout question becomes *dual-use, concentrated build power*: one block of nanos that serves eco and army by need, with the space in its
  reach managed.
- Next: a new bot, STACK (question #49).
