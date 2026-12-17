# Concepts: abstractions that generalise

A concept is a general idea that explains many situations at once -- one that should hold for Arm and Cortex, T1, T2 and T3, ground and (where it
makes sense) air, and that a bot or a person can use without knowing the particular units.  It comes out of a study (step 7 of the method,
`README.md`) when a specific finding looks like an instance of something general.

Each concept has: a **definition** in terms that do not name units; **why it matters**; **how it shows** in games and data; **how to measure** it;
**where it might break** (the limits we can already see); its **status**; and its **sources**.

Status: `candidate` (proposed, not yet checked by the user or a test), `supported` (evidence from more than one situation), `revised` (changed --
say what and why), `rejected` (a bad abstraction -- keep it, with the reason; that is learning too).

The user reviews new concepts: "Sometimes a bad abstraction might be created but that would hopefully be caught by me."

---

## Combat width (and saturation)

- **Definition.**  The *combat width* of a fight is the frontage across which a force can bring its weapons to bear on the enemy at the same time.
  A front is *saturated* when it already holds as many units as can fire across it: adding more units to the same frontage adds bodies, not
  damage -- the extra units are blocked by their own side, have no target, or stand in the way.  The objective: **fight over the largest combat
  width you can saturate**, so every unit you bring is firing.  (user, 2026-12-16: "There are too many units fighting in one area and it is
  saturated so adding more to the pile does not help.  You want to fight over the largest saturated combat width.")
- **Why it matters.**  Damage output scales with the units that are actually firing, not the units present.  Two equal armies: the one spread over
  a wider saturated front out-shoots the one piled on a narrow one, and the loser's extra units die without contributing.
- **How it shows.**
  - Arena, ~50-100 Incisors a side: a blob fires ~0.55 of the time it has an enemy in range, a 1-deep line ~0.69; the line won 18 of 18 fights.
    The blob's loss is mostly "no target" (`fire_notgt` 0.27-0.36): the back units cannot fire through the front.  In small fights (12-33 units)
    every formation fired about the same -- a small group does not saturate any front.  (`principles.md`, *Fighting*)
  - Real games: the Brute group got stuck on itself in a pile; the bot's fire rate in big fights 0.12-0.57 against the user's 0.48-0.77.
- **How to measure.**  Fire duty against units per frontage: for a group, frontage = its width across the direction of the enemy; density =
  units / frontage (and rows deep).  The saturation point is where adding a row stops raising the damage per second.  Arena test: the same units
  in lines of 1, 2, 3, 4, 6 rows over a fixed frontage, and the same count over wider and narrower frontages; record `fire_duty`, `fire_notgt`
  and damage dealt.
- **Where it might break (to test).**
  - It depends on the weapon: direct-fire lasers / cannons cannot fire through friends, so maybe 1-2 rows fire; arcing artillery and missiles can
    fire over, so more rows saturate the same front.  The saturating depth is a property of the weapon type, not a constant.
  - Unit size and spacing: bigger units (T2 / T3) need more frontage each; the formula has to scale with footprint.
  - Range: long-range units reach a wider arc from a point, so their effective frontage is wider than their line.
  - Terrain and wrecks narrow the usable frontage (chokes) -- then the width is set by the map, and the right answer may be to fight elsewhere.
  - A wider front is also thinner: it can be broken through or flanked at one point.  The trade-off with concentration is not yet understood.
- **Status.**  `candidate` (the user's idea; the arena line-vs-blob result supports it for one direct-fire unit type).
- **Sources.**  User 2026-12-16; arena runs 2026-12-16 (fire1-fire4, `combat_arena/referee.lua` control modes + fire-duty split); the Brute
  "max 4 deep" note; `bar_framework/contest.lua` lines of 20 x 4 / wings as a first attempt.

## Reinforcement horizon (local advantage in time)

- **Definition.**  A *local advantage* is only real over the time the engagement takes: our force against **everything that can arrive before the
  fight is decided** (the enemy units already there plus those that can close to weapon range within our travel time + the time to do the job,
  plus static defences), not against what is standing there now.
- **Why it matters.**  An empty road into a base says nothing about the base once you arrive; a group that judges by "who is near me now" walks
  into the reinforcements.
- **How it shows.**  t1g_48i: a 17-33 Brute group pushed into the enemy base because nothing was near it, met the converging army and lost 28k
  for 16.8k (`studies/2026-12-16_contest_push_into_base.md`).  The raid groups, which use a defence-in-time estimate, did not do this.
- **How to measure.**  For a planned target: the estimate (`DefenceInTime` in click_army, `DefenceAt` in contest.lua) at decision time vs the
  enemy value actually present when the group arrives / when the fight ends (from rebuilt replays).
- **Where it might break.**  It depends on what is known: unseen units are not counted, remembered units may be gone (the "phantoms" problem:
  memory is right for choosing targets, wrong for turning back).  Speeds and paths matter (a fast reinforcer far away vs a slow one near).
- **Status.**  `candidate` (from one study and the raids' contrast).
- **Sources.**  `studies/2026-12-16_contest_push_into_base.md`; click_army TIME_DEF (2026-11-24 onward).
