-- BANSHEE_DROP (2026-12-11): the user's Supreme Isthmus game as a bot (replay 2026-12-11_19-36: all 8 BARb commanders dead by 8:42).
-- User: "4 spawn groups and build air lab that makes banshes. 2 Spawn groups on frount to drop bot lab that makes ticks ... The follow up is a
-- bot con to build 2 nanos 2 centruions that lock down mid ... ~max 16 banshes built into t2 lab that makes a t2 trans that does a com drop
-- ... Com drop into t2 gunships that kill energy. Make sure to build fighters as needed ... one scout after the first 4 banshes ... The macro
-- is making nanos and bot cons and transporting them to mex spots."  And: "Try and make some kind of model based on the hp of the banshs".
--   * The eco: bar_framework/spots/ (SUPREME's planner: cons and nanos flown to the work, T2 cons, rez bots on the trees).
--   * The opening: spots/opener_groups.lua (AIR group: air plant; FRONT pair: bot lab; POST: mexes + LLTs; the back two: the planner).
--   * The army: spots/army/ (army.lua lists the modules: the strike model, Banshee / Roughnecks, Ticks, the front with forward labs, the
--     commander drop, fighters, the scout).
--   * spawns.json: the user's groups, mirrored to side 0.
-- Run: python bot_testing.py --bot1 bots/supreme/candidates/BANSHEE_DROP --bot2 AI:BARb --per-side 8 --server single --end-minutes 10
-- Report: python army_report.py   Notes: knowledge/bots/banshee_drop_2026-12-11.md

function widget:GetInfo()
    return {
        name    = "Macro Controller",
        desc    = "BANSHEE_DROP: spots eco + Banshees, Ticks, Centurions, commander drop",
        author  = "",
        date    = "2026",
        license = "GNU GPL, v3 or later",
        layer   = 0,
        enabled = true
    }
end

local RT = VFS.Include("LuaUI/Widgets/bar_framework/spots/runtime.lua")

RT.Install(widget, WG, {
    NAME   = "BANSHEE_DROP",
    OPENER = "opener_groups",
    -- (user 2026-12-12) all three AIR commanders build the air plant from where they spawn (spawns.json ring), then a mex each, then guard it
    opener = { AIR_ALL_FIRST = true },
    -- the first 5 minutes are the army's (user 2026-12-11: "Getting to 7k kill in 5 minutes is most important"; game 5 put 5.6k of its
    -- 28.4k metal by 5:00 into a T2 bot lab + 7 T2 cons, and 2.6k into T1 cons / rez bots -- the user 1.3k; army 4.9k vs the user's 8.0k)
    army   = {
        -- (2026-12-25, user: "Everything is fighting single battles instead of together") the shared state: lanes, strikes, drop and Ticks know of
        -- each other (bar_framework/war_state.lua)
        core       = { WAR = true },
        -- (replay study 2026-12-12: the user's Ticks killed a mex 270 from team 7's commander; games 81-85 got 0-2 kills by 2:00 with a target
        -- refused inside a commander's range + 120 and a flee at + 120) the real range edge, commanders counted 10 s after last seen
        ticks      = { MAX_ALIVE = 12, MIN_EVAL = 16, PAD = 0, FLEE_PAD = 60, FLEE_EDGE = 100, RUN_PAD = 200, COM_S = 10, WALK = true },
        -- (replay study 2026-12-12) the first 4 Ticks got 9 kills by 2:00, the 28 after them 3: Pawns after the first wave
        -- back commanders walk their mex lines (solars only when short); transports from the 6th Banshee (the user: an Atlas flying
        -- Centurions at 1:34, cons + nanos from 2:11; game 92: no transport until 2:50)
        production = { AAP_AT = 10, TICKS_FIRST_ONLY = true, PAWN_PREEMPT = true, REMOTE_LINE = true, ECO_AFTER = 6, STORK_AFTER = 4,
                       SOLAR_E_FRAC = 0.15 },
        -- (user 2026-12-12) both sides pushed (a lane per side, a commander + Centurions each), MOVE through bases, LLTs killed, the
        -- Centurions flown to their lane's Centurions
        front      = { SIDES = true, MOVE_THROUGH = true, REINF_TO_CENTS = true, WAIT_STORK_S = 20 },
        -- the dropped commander clears the whole base (the replay's third drop killed every mex at team 11 before it died)
        -- (user 2026-12-12) on as soon as the labs / build power in reach are dead; the same commander on to the next base (never home)
        drop       = { CLEAR_R = 800, LABS_DONE = true, NEVER_HOME = true, NEXT_HP = 0.4, PICK_HP = 0.5, DGUN_E_K = 1, COOLDOWN_S = 5,
                       REPAIR_S = 15 },
    },
    logistics = { BUDDY = 1 },                           -- one transport flies a nano along with a con (user 2026-12-12)
    planner = {
        NO_KINDS = { maker = true, maker2 = true,        -- user 2026-12-11: "never build a energy converter that is a wast of time"
                     lab2 = true },                      -- user: "it is making a t2 bot lab and a bunch of t2 cons for no reason"
        CON_MAX  = 6,
        REZ_MAX  = 2,                                    -- tree rez bots for the eco (the front's own rez bots are the army's)
    },
})
