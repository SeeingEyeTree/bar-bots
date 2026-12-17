-- wasp_flak (2026-12-13, CORE_v5_WASP; user: "Test a bot with t2 units. I think wasps and flack trucks"): t1_air's opening (raid -> mix, the goal
-- postures), then at 300 m/s straight to T2 -- Wasp strike squads and flak trucks (t2_wasp_flak) -- instead of the T1 bomber ramp / burst / T2 air.
-- SHARE MACHINE: t1_air's nodes; wasp = 0.8, eased in over 90 s.
return {
  name = "wasp_flak", version = 1,

  stance_machine = {
    initial = "raid",
    nodes = {
      raid    = { stance = "t1g_raid",    x = 60,  y = 260 },
      mix     = { stance = "t1ga_mix",    x = 260, y = 260 },
      wasp    = { stance = "t2_wasp_flak", x = 460, y = 260 },
      fortify = { stance = "t1g_fortify", x = 260, y = 60 },
      bomb    = { stance = "t1g_bomb",    x = 460, y = 60 },
      mass    = { stance = "t1g_mass",    x = 660, y = 60 },
    },
    edges = {
      { from = "raid", to = "mix", prio = 10, hold_s = 5, note = "income >= 180 m/s: Brutes join the Incisors",
        when = { sig = "metal_income", op = ">=", val = 180 } },
      { from = "mix", to = "wasp", prio = 10, hold_s = 20, note = "income >= 300 m/s: T2 -- Wasp squads and flak trucks",
        when = { sig = "metal_income", op = ">=", val = 300 } },
    },
    any_edges = {
      -- (2026-12-13, real game vs CORE_v5: the goal held "fortify" from 9:10 to the end, and the only way to T2 was mix -> wasp: never T2)
      { to = "wasp", prio = 110, hold_s = 20, note = "income >= 300 m/s from any stance: T2 -- Wasp squads and flak trucks (absorbing)",
        when = { all = { { sig = "metal_income", op = ">=", val = 300 }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
      { to = "fortify", prio = 100, note = "goal: home is not covered (before the ramp)",
        when = { all = { { sig = "goal_posture", op = "==", val = "fortify" }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
      { to = "bomb", prio = 90, hold_s = 3, note = "goal: the air is open, bomb (before the ramp)",
        when = { all = { { sig = "goal_posture", op = "==", val = "bomb" }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
      { to = "mass", prio = 80, hold_s = 3, note = "goal: mass one army on one target (before the ramp)",
        when = { all = { { sig = "goal_posture", op = "==", val = "mass" }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
      { to = "wasp", prio = 72, hold_s = 3, note = "goal: raid, income >= 300 (back from a posture): T2",
        when = { all = { { sig = "goal_posture", op = "==", val = "raid" }, { sig = "metal_income", op = ">=", val = 300 }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
      { to = "mix", prio = 71, hold_s = 3, note = "goal: raid, income 180-300 (back from a posture)",
        when = { all = { { sig = "goal_posture", op = "==", val = "raid" }, { sig = "metal_income", op = ">=", val = 180 }, { sig = "metal_income", op = "<", val = 300 },
                         { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
      { to = "raid", prio = 70, hold_s = 3, note = "goal: raid, income < 180 (back from a posture)",
        when = { all = { { sig = "goal_posture", op = "==", val = "raid" }, { sig = "metal_income", op = "<", val = 180 }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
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
      wasp   = { share = 0.80, ramp_s = 90,  x = 810,  y = 500 },   -- T2: Wasps + flak trucks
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
      { from = "main", to = "build", prio = 18, hold_s = 5, note = "the goal saves up for a bomb wave / a mass army",
        when = { all = { { any = { { sig = "goal_posture", op = "==", val = "bomb" }, { sig = "goal_posture", op = "==", val = "mass" } } },
                         { ["not"] = { sig = "goal_ready" } } } } },
      { from = "build", to = "main", prio = 18, hold_s = 5, note = "the wave / army is ready, or the goal changed",
        when = { any = { { sig = "goal_ready" }, { all = { { sig = "goal_posture", op = "!=", val = "bomb" }, { sig = "goal_posture", op = "!=", val = "mass" } } } } } },
      { from = "attack", to = "main", prio = 20, hold_s = 20, note = "the attack is over",
        when = { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 300 }, { sig = "minute", op = ">=", val = 9 } } } },
      { from = "attack", to = "start", prio = 19, hold_s = 20, note = "the attack is over (before 9:00)",
        when = { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 300 } } } },
    },
    any_edges = {
      { to = "wasp", prio = 200, note = "T2: Wasps + flak trucks",
        when = { sig = "stance", op = "==", val = "t2_wasp_flak" } },
      { to = "attack", prio = 50, note = "a real attack the built defence does not cover (not during the ramp)",
        when = { all = { { sig = "minute", op = ">=", val = 4 }, { any = { { sig = "under_attack" }, { sig = "enemy_near_base", op = ">=", val = 600 } } },
                         { ["not"] = { sig = "def_covered" } }, { sig = "stance", op = "!=", val = "t2_wasp_flak" } } } },
    },
  },
}
