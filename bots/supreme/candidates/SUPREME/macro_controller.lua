-- SUPREME (2026-12-10): the first Supreme Isthmus team bot -- one bot, 8 commanders (bot_testing.py --per-side 8), eco only.
-- User 2026-12-10: "focus on getting the comi macro to be clean, spawn thought, scale energy and bp very fast, get all the land mexs t2 fast,
-- get all the geos and ageos up ... Give it all the tools and let it find the best way to spend all the metal as fast as possible and take
-- all the mexs and get them upgraded."
--   * Spawns: spawns.json in this folder (python supreme_spawns.py): 3 front commanders (one Cortex: its air lab makes the transports), the
--     4th front (rez lab), geo_sea, beach_sea, back, pond.  The harness reads it in team mode.
--   * Everything is bar_framework/spots/ (runtime.lua lists the modules): a planner that scores every free builder x every eco option by
--     break-even time, the user's fixed opening, transports that fly cons and nanos to the work, rez bots on the trees.
--   * This one widget owns every order the bot gives (builders, nanos, labs, transports, rez bots, Ticks).  The army (the commander drop, the
--     landing scout, the Centurions) comes next session, as its own controller.
-- Notes: knowledge/bots/supreme_2026-12-10.md.

function widget:GetInfo()
    return {
        name    = "Macro Controller",
        desc    = "SUPREME: spot-map team eco (bar_framework/spots/runtime.lua)",
        author  = "",
        date    = "2026",
        license = "GNU GPL, v3 or later",
        layer   = 0,
        enabled = true
    }
end

local RT = VFS.Include("LuaUI/Widgets/bar_framework/spots/runtime.lua")

RT.Install(widget, WG, {
    NAME = "SUPREME",
})
