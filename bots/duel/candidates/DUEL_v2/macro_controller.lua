-- DUEL_v2 (2026-12-15): the first normal-map 1v1 bot on the spots framework (tested on Comet Catcher Remake 1.8 vs BARb).
-- User 2026-12-15: "Main thing is getting expanding cons, protecting them, scaling bp and e in the main base and getting active with units
-- where you can."  The objectives come from the replay study of top human games (knowledge/bar_play/README.md, unit_control.md).
--   * The eco: bar_framework/spots/ (SUPREME's planner: every free builder x every eco option, by value per builder-second).
--   * The opening: spots/opener_duel.lua (mexes, solars, a vehicle plant; the commander guards the plant at LOW priority until 3 nanos).
--   * The 1v1 eco rules: spots/duel_eco.lua (danger, cons run, the commander's leash, no expansion into the dark, LLTs by contested mexes,
--     radar, solars behind the base, nanos at the plants, expansion cons at HIGH priority).
--   * The army: spots/army/ with MODULES = intel, model, duel_prod (match the army; cons first), duel_groups (main / home / raid, scouts,
--     local force: commit at 2x, leave under 0.5x), duel_micro (spacing in contact, MOVE only), dgun (dodge the enemy commander's D-gun).
-- Run: python bot_testing.py --bot1 bots/duel/candidates/DUEL_v2 --bot2 AI:BARb --map "Comet Catcher Remake 1.8" --end-minutes 20
--      python eco_sim.py run --bot bots/duel/candidates/DUEL_v2 --map "Comet Catcher Remake 1.8" --minutes 12 --no-vacuum
-- Report: python duel_report.py <team log>    Notes: knowledge/bots/duel_2026-12-15.md

function widget:GetInfo()
    return {
        name    = "Macro Controller",
        desc    = "DUEL_v2: spots eco + 1v1 vehicle army (normal maps)",
        author  = "",
        date    = "2026",
        license = "GNU GPL, v3 or later",
        layer   = 0,
        enabled = true
    }
end

local RT = VFS.Include("LuaUI/Widgets/bar_framework/spots/runtime.lua")

RT.Install(widget, WG, {
    NAME   = "DUEL_v2",
    OPENER = "opener_duel",
    EXTRA  = { "duel_eco" },
    -- (game 1 vs BARb: the default server's opening order lag is ~72 frames, worst ~200; at the 75-frame grace every job read "order dropped")
    tasks  = { GRACE = 240 },
    army   = {
        MODULES = { "intel", "model", "duel_prod", "duel_groups", "duel_micro", "dgun" },
    },
    planner = {
        -- no air plant (no transports / air cons in this pass), no rez bots (a vehicle plant cannot make them), no T2 converters
        NO_KINDS    = { airlab = true, maker2 = true },
        TRANS_MAX   = 0, HTRANS_MAX = 0, AIRCON_MAX = 0, REZ_MAX = 0,
        CON_MAX     = 14,
        LAB2_MIN_MEX = 22,                               -- (the study: T2 at ~25 mexes held)
    },
})
