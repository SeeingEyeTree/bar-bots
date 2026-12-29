-- v5_mass (2026-12-15, CORE_v5; user: "I mainly want to work on mass and eco right now.  Turn off the bombers and heavy push"): machines/t1_air.lua
-- without the bomber ramp, the eco burst, T2 air and the goal system's bomb posture.
--
-- STANCE MACHINE (game state only)
--   raid    Incisors (t1g_raid)
--   mix     income >= 180: Incisors + Brutes (t1ga_mix), for the rest of the game
--   fortify / mass   the goal system's postures (as in t1_air), back to raid / mix when the goal says raid
-- SHARE MACHINE: t1_air's nodes without ramp / burst / t2air.
return {
  name = "v5_mass", version = 1,

  stance_machine = {
    initial = "raid",
    nodes = {
      raid    = { stance = "t1g_raid",    x = 60,  y = 260 },
      mix     = { stance = "t1ga_mix",    x = 260, y = 260 },
      fortify = { stance = "t1g_fortify", x = 260, y = 60 },
      mass    = { stance = "t1g_mass",    x = 460, y = 60 },
    },
    edges = {
      { from = "raid", to = "mix", prio = 10, hold_s = 5, note = "income >= 180 m/s: Brutes join the Incisors",
        when = { sig = "metal_income", op = ">=", val = 180 } },
    },
    any_edges = {
      { to = "fortify", prio = 100, note = "goal: home is not covered",
        when = { sig = "goal_posture", op = "==", val = "fortify" } },
      { to = "mass", prio = 80, hold_s = 3, note = "goal: mass one army on one target",
        when = { sig = "goal_posture", op = "==", val = "mass" } },
      { to = "mix", prio = 71, hold_s = 3, note = "goal: raid, income >= 180 (back from a posture)",
        when = { all = { { sig = "goal_posture", op = "==", val = "raid" }, { sig = "metal_income", op = ">=", val = 180 },
                         { sig = "stance", op = "!=", val = "t1ga_mix" } } } },
      { to = "raid", prio = 70, hold_s = 3, note = "goal: raid, income < 180 (back from a posture)",
        when = { all = { { sig = "goal_posture", op = "==", val = "raid" }, { sig = "metal_income", op = "<", val = 180 },
                         { sig = "stance", op = "!=", val = "t1g_raid" } } } },
    },
  },

  share_machine = {
    initial = "open",
    nodes = {
      open   = { share = 0.0,  ramp_s = 1,   x = 60,   y = 100 },
      start  = { share = 0.6,  ramp_s = 5,   x = 60,   y = 260 },
      spam   = { share = 0.75, ramp_s = 5,   x = 300,  y = 260 },
      main   = { share = 0.7,  ramp_s = 10,  x = 560,  y = 260 },
      build  = { share = 0.8,  ramp_s = 10,  x = 810,  y = 100 },
      attack = { share = 0.8,  ramp_s = 3,   x = 1060, y = 420 },
    },
    edges = {
      { from = "open", to = "start", prio = 30, note = "4:00: the army starts spending",
        when = { sig = "minute", op = ">=", val = 4 } },
      { from = "start", to = "spam", prio = 15, hold_s = 10, note = "income >= 126 m/s: all the spine's nanos on",
        when = { sig = "metal_income", op = ">=", val = 126 } },
      { from = "start", to = "main", prio = 9, note = "9:00",
        when = { sig = "minute", op = ">=", val = 9 } },
      { from = "spam", to = "main", prio = 9, hold_s = 5, note = "9:00: only the opening spams",
        when = { sig = "minute", op = ">=", val = 9 } },
      { from = "spam", to = "main", prio = 8, hold_s = 20, note = "income fell under 111 m/s",
        when = { sig = "metal_income", op = "<", val = 111 } },
      { from = "main", to = "build", prio = 18, hold_s = 5, note = "the goal saves up for a mass army",
        when = { all = { { sig = "goal_posture", op = "==", val = "mass" }, { ["not"] = { sig = "goal_ready" } } } } },
      { from = "build", to = "main", prio = 18, hold_s = 5, note = "the army is ready, or the goal changed",
        when = { any = { { sig = "goal_ready" }, { sig = "goal_posture", op = "!=", val = "mass" } } } },
      { from = "attack", to = "main", prio = 20, hold_s = 20, note = "the attack is over",
        when = { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 300 }, { sig = "minute", op = ">=", val = 9 } } } },
      { from = "attack", to = "start", prio = 19, hold_s = 20, note = "the attack is over (before 9:00)",
        when = { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 300 } } } },
    },
    any_edges = {
      { to = "attack", prio = 50, note = "a real attack the built defence does not cover",
        when = { all = { { sig = "minute", op = ">=", val = 4 }, { any = { { sig = "under_attack" }, { sig = "enemy_near_base", op = ">=", val = 600 } } },
                         { ["not"] = { sig = "def_covered" } } } } },
    },
  },
}
