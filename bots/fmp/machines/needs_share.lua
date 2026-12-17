-- needs_share (2026-11-26, CORE_NEEDS): t1_air's SHARE machine only.  The stance machine is gone: production comes from the needs
-- (bar_framework/needs.lua; user: "swapping from stances to a needs based system").  The share machine still sets the army's part of income;
-- the needs spend it by prio and mass takes the rest.  t1_air's ramp / burst / t2air share nodes followed its stances and are dropped (the bomber
-- need eases itself in, BOMBER_RAMP_S).
return {
  name = "needs_share", version = 3,

  share_machine = {
    initial = "open",
    nodes = {
      open   = { share = 0.0,  ramp_s = 1,   x = 60,   y = 100 },
      start  = { share = 0.35, ramp_s = 5,   x = 60,   y = 260 },
      spam   = { share = 0.4,  ramp_s = 5,   x = 300,  y = 260 },
      main   = { share = 0.4,  ramp_s = 10,  x = 560,  y = 260 },
      build  = { share = 0.8,  ramp_s = 10,  x = 810,  y = 100 },
      attack = { share = 0.8,  ramp_s = 3,   x = 1060, y = 420 },
      prepare = { share = 0.8, ramp_s = 5,   x = 1060, y = 620 },
      -- (v2, 2026-12-15, user: "Make as few units as posible until like 1k 1.5k m/s ... then the big attack"): start / spam / main 0.6 / 0.75 / 0.7 ->
      -- 0.35 / 0.4 / 0.4 (defence still gets 0.8 through attack / prepare); at 1200 m/s the assault node
      assault = { share = 0.75, ramp_s = 10, x = 810, y = 420 },
      -- (v3, 2026-12-15, user, game t1g_42a at 7:30: "the perfect time to sneak out some eco ... everything has been defended and we have good
      -- information that there is not any enemy coming very soon ... You cut some army to make more bot cons"): the macro's ECO_WINDOW is open
      -- (every threat covered by built units, nothing heading our way, no air raid) -> eco; the attack node no longer waits for an empty base
      eco = { share = 0.25, ramp_s = 5, x = 300, y = 560 },
    },
    edges = {
      { from = "eco", to = "main", prio = 26, hold_s = 3, note = "the eco window shut (after 9:00)",
        when = { all = { { ["not"] = { sig = "eco_window" } }, { sig = "minute", op = ">=", val = 9 } } } },
      { from = "eco", to = "start", prio = 25, hold_s = 3, note = "the eco window shut (before 9:00)",
        when = { ["not"] = { sig = "eco_window" } } },
      { from = "prepare", to = "main", prio = 21, hold_s = 15, note = "matched (after 9:00)",
        when = { all = { { ["not"] = { sig = "def_incoming_short" } }, { sig = "minute", op = ">=", val = 9 } } } },
      { from = "prepare", to = "start", prio = 20, hold_s = 15, note = "matched (before 9:00)",
        when = { ["not"] = { sig = "def_incoming_short" } } },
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
      -- (game t1g_43a: covered most of 9:21-20:00 at margins 1.4-14 but in attack (0.8) all of it -- the army grew to 88k vs their 38k)
      { from = "attack", to = "main", prio = 23, hold_s = 8, note = "the built defence covers it (after 9:00)",
        when = { all = { { sig = "def_covered" }, { ["not"] = { sig = "def_incoming_short" } }, { sig = "minute", op = ">=", val = 9 } } } },
      { from = "attack", to = "start", prio = 22, hold_s = 8, note = "the built defence covers it (before 9:00)",
        when = { all = { { sig = "def_covered" }, { ["not"] = { sig = "def_incoming_short" } } } } },
      { from = "attack", to = "main", prio = 20, hold_s = 20, note = "the attack is over",
        when = { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 300 }, { sig = "minute", op = ">=", val = 9 } } } },
      { from = "attack", to = "start", prio = 19, hold_s = 20, note = "the attack is over (before 9:00)",
        when = { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 300 } } } },
    },
    any_edges = {
      { to = "eco", prio = 40, hold_s = 3, note = "eco window: every threat covered, nothing coming -- cut army for cons / eco",
        when = { all = { { sig = "minute", op = ">=", val = 5 }, { sig = "eco_window" }, { sig = "metal_income", op = "<", val = 1200 } } } },
      -- (game t1g_43a: assault <-> attack flipped every second 15:48-17:00 -- not while a real attack the built defence does not cover is on)
      { to = "assault", prio = 10, note = "1200 m/s: the big attack (eco and air until then)",
        when = { all = { { sig = "metal_income", op = ">=", val = 1200 },
                         { any = { { sig = "def_covered" }, { all = { { ["not"] = { sig = "under_attack" } }, { sig = "enemy_near_base", op = "<", val = 600 } } } } } } } },
      -- (2026-12-15, user: "still try and make extra units for threats seen on the enemy side so by the time they get to our side we should
      -- already have enough"): armed enemies heading our way on their half outweigh the army at home -> more of the income to the army
      { to = "prepare", prio = 45, note = "enemies heading our way outweigh the army at home",
        when = { all = { { sig = "minute", op = ">=", val = 4 }, { sig = "def_incoming_short" } } } },
      { to = "attack", prio = 50, note = "a real attack the built defence does not cover",
        when = { all = { { sig = "minute", op = ">=", val = 4 }, { any = { { sig = "under_attack" }, { sig = "enemy_near_base", op = ">=", val = 600 } } },
                         { ["not"] = { sig = "def_covered" } } } } },
    },
  },
}
