"""
Single-client matches (bot_testing.py --server single): ONE spring-headless process runs both bots.

The normal harness runs three engine processes per match (a spectator host plus one client per bot). Each of them
simulates the whole game, and the speed governor slows the game down so the clients' order round trip stays near 30
frames. Here a single spectator process owns the game:

  - both teams are led by NullAI (ships with the engine; does nothing), so the game needs no second player;
  - the spectator turns on `cheat` + `godmode 3` (control every team). Widget orders still go through the engine's
    local network loop, so the order round trip grows with speed (150-320 frames at a pinned 150-280x); CONTROL_WIDGET
    governs the speed to hold it near --target-lag, like the normal harness, and both bots share the same lag;
  - both bots' widgets load into the same LuaUI. Each bot file (and each team's stats widgets) is wrapped in
    SHIM_HEAD / SHIM_TAIL below, which make it behave like a fogged player on its own team.

What the shim emulates (per wrapped widget, team T):
  - Spring.GetMyTeamID -> T, GetMyAllyTeamID -> T's allyteam (Spring.GetTeamInfo; equal to T in harness games, not always in
    lobby replays); GetSpectatingState -> not spectating.
  - Enemy units are visible only through allyteam T's LOS/radar (Spring.GetUnitLosState as seen by T):
    GetAllUnits / GetUnitsIn* / GetTeamUnits drop units T cannot see (GetUnitsIn*'s MY/ALLY/ENEMY_UNITS selectors are
    resolved against T, not the spectator); GetUnitDefID is nil for an untyped radar blip;
    position/team for blips; health, velocity etc. need LOS; commands, worker tasks and team resources are own-team only.
    IsPosInLos/Radar/AirLos default to allyteam T.
  - Orders (GiveOrderToUnit*, GiveOrderArrayToUnit*) only reach team T's units. godmode would otherwise let a bot bug
    command the enemy's units.
  - WG is per team (WG.MetalBot of team 0 and team 1 no longer collide); reads fall through to the real WG.
  - VFS.Include runs modules with the team's Spring/VFS (modules otherwise see the global, unshimmed Spring).
  - Unit callins: UnitCreated/Finished/FromFactory/Idle/Command/... only for T's units (as a headless player gets
    them); UnitDamaged/UnitDestroyed for T's units and enemies in T's LOS.
  - Spring.Echo prefixes "<T0> "/"<T1> "; split_log() turns the one log back into per-team logs for _parse_logs.
  - GetPlayerInfo of the local player says "not spectating, on team T"; IsReplay is false.

BAR's stock widgets that automate a player's own units (STOCK_WIDGETS, e.g. nano turrets on FIGHT) do nothing for
a spectator, so each team also gets a shimmed copy of them, read from the installed game archive.

Not emulated: radar position error, cloaked/stealth units, attacker fields hidden by fog, the selection (shared, bots
should not use it), and callin order (team 0's widgets run before team 1's every frame).
"""

import os
import re
import subprocess
import sys
import time
from pathlib import Path

import bot_testing as bt

# Lua placed before each wrapped widget's code. __T__ is the team id.
SHIM_HEAD = r"""-- [single-client shim, team __T__] added by single_client.py; see its docstring
do
    local T = __T__
    local RS, RV, RWG = Spring, VFS, WG
    -- A = T's ALLYTEAM.  Harness games number them alike, but a lobby game need not: in the user's game of 2026-11-24 (hum1) team 0
    -- was allyteam 1, and with A = T each team's tracker saw through the ENEMY's eyes (its own units only where the enemy saw them).
    local A = T
    do
        local ta = RS.GetTeamInfo and select(6, RS.GetTeamInfo(T))
        if type(ta) == "number" then A = ta end
    end
    local G = (getfenv and getfenv(0)) or _G

    -- --profile: P is this team's shim cost record. Every engine function reached through the shim goes through a timed
    -- proxy (P.eng: engine ms per function, P.innerMs/innerN: total), and every shimmed Spring function is timed as a
    -- whole at the end of this block (P.api: gross ms, engine ms inside it, calls, engine calls inside it). The shim's
    -- own Lua cost is gross - engine; the timer overhead (P.rec inside a measured interval, P.unrec outside it) is
    -- calibrated once and subtracted when [SHIMMS] rows are written.
    local P
    if __PROF__ then
        RWG.__mbShimProf = RWG.__mbShimProf or {}
        P = RWG.__mbShimProf[T]
        if not P then
            local GT, DT = RS.GetTimer, RS.DiffTimers
            P = { eng = {}, api = {}, innerMs = 0, innerN = 0, visN = 0, rec = 0, unrec = 0, lastRow = 0, rowT = GT(),
                  GT = GT, DT = DT }
            local real = RS
            local function fin(e, t, ...)
                local dt = DT(GT(), t, true)
                e[1], e[2] = e[1] + dt, e[2] + 1
                P.innerMs, P.innerN = P.innerMs + dt, P.innerN + 1
                return ...
            end
            P.fin = fin
            P.proxy = setmetatable({}, { __index = function(tb, k)
                local f = real[k]
                if type(f) ~= "function" or k == "GetTimer" or k == "DiffTimers" then return f end
                local e = P.eng[k]
                if not e then e = { 0, 0 }; P.eng[k] = e end
                local w = function(...) local t = GT(); return fin(e, t, f(...)) end
                rawset(tb, k, w)
                return w
            end })
            -- calibrate: an empty call through the proxy path, N times
            local dummy, e, N = function() end, { 0, 0 }, 5000
            local t0 = GT()
            for _ = 1, N do local t = GT(); fin(e, t, dummy()) end
            local tot = DT(GT(), t0, true) / N
            P.rec = e[1] / N
            P.unrec = math.max(0, tot - P.rec)
            P.innerMs, P.innerN = 0, 0
        end
        RS = P.proxy
    end

    local floor, unpack = math.floor, unpack or table.unpack
    local spAlly, spTeam, spLos = RS.GetUnitAllyTeam, RS.GetUnitTeam, RS.GetUnitLosState
    -- [team mode]
    -- Team mode: while the host sits on a donor team (MERGE_WIDGET, the first ~20 s) the engine refuses LOS queries for the other
    -- allyteam ("Invalid allyTeam"), which removed stock widgets and broke tracker rows.  Such a query reads as "not seen" instead.
    local SAFE_LOS = __SAFE_LOS__
    local function safe(f, fail)
        if not SAFE_LOS or not f then return f end
        return function(...)
            local ok, a, b, c, d = pcall(f, ...)
            if ok then return a, b, c, d end
            return fail
        end
    end
    spLos = safe(spLos, nil)
    -- [/team mode]

    -- 3 = own allyteam or in LOS, 2 = radar blip of a known type, 1 = untyped radar blip, 0 = unseen
    local function vis(u)
        if P then P.visN = P.visN + 1 end
        local a = spAlly(u)
        if a == nil then return 0 end
        if a == A then return 3 end
        local n = spLos(u, A, true)
        if type(n) ~= "number" then return 0 end
        if n % 2 == 1 then return 3 end
        -- a blip keeps its type only if seen in LOS (4) AND on radar ever since (8), as the engine's "typed" rule
        if floor(n / 2) % 2 == 1 then return (floor(n / 4) % 2 == 1 and floor(n / 8) % 2 == 1) and 2 or 1 end
        return 0
    end
    local function filt(list)
        if type(list) ~= "table" then return list end
        local out = {}
        for i = 1, #list do
            local u = list[i]
            if vis(u) > 0 then out[#out + 1] = u end
        end
        return out
    end
    local function own(u) return spTeam(u) == T end

    local S = setmetatable({}, { __index = RS })
    S.GetMyTeamID       = function() return T end
    S.GetMyAllyTeamID   = function() return A end
    S.GetLocalTeamID    = function() return T end
    S.GetLocalAllyTeamID = function() return A end
    S.GetSpectatingState = function() return false, false, false end
    S.IsReplay = function() return false end
    local myPlayer = RS.GetMyPlayerID and RS.GetMyPlayerID()
    S.GetPlayerInfo = function(pid, ...)
        local r = { RS.GetPlayerInfo(pid, ...) }
        if pid == myPlayer and r[1] ~= nil then r[3], r[4], r[5] = false, T, A end  -- spectator, team, allyteam
        return unpack(r, 1, table.maxn(r))
    end

    local echo, tag = RS.Echo, "<T" .. T .. "> "
    S.Echo = function(a, ...) return echo(tag .. tostring(a), ...) end

    for _, name in ipairs({ "GetAllUnits", "GetVisibleUnits" }) do
        local f = RS[name]
        if f then S[name] = function(...) return filt(f(...)) end end
    end
    -- Area queries take an optional team selector (a team id, or MY_UNITS -2 / ALLY_UNITS -3 / ENEMY_UNITS -4),
    -- which the engine resolves against the SPECTATOR's allyteam. Resolve it against T instead.
    local ALL, MY, ALLY, ENEMY = RS.ALL_UNITS or -1, RS.MY_UNITS or -2, RS.ALLY_UNITS or -3, RS.ENEMY_UNITS or -4
    for name, argc in pairs({ GetUnitsInCylinder = 3, GetUnitsInRectangle = 4, GetUnitsInSphere = 4,
                              GetUnitsInBox = 6, GetUnitsInPlanes = 1 }) do
        local f = RS[name]
        if f then
            S[name] = function(...)
                local args = { ... }
                local sel = args[argc + 1]
                if sel == MY or sel == ALLY then args[argc + 1] = T; return f(unpack(args, 1, argc + 1)) end
                if sel == ENEMY then
                    args[argc + 1] = ALL
                    local r, out = f(unpack(args, 1, argc + 1)), {}
                    for i = 1, #(r or {}) do
                        local u = r[i]
                        if spAlly(u) ~= A and vis(u) > 0 then out[#out + 1] = u end
                    end
                    return out
                end
                return filt(f(...))
            end
        end
    end
    S.GetTeamUnits = function(team, ...)
        local r = RS.GetTeamUnits(team, ...)
        if team == T then return r end
        return filt(r)
    end
    for _, name in ipairs({ "GetTeamUnitCount", "GetTeamResources", "GetTeamStatsHistory", "GetTeamUnitsCounts",
                            "GetTeamUnitsSorted", "GetTeamUnitsByDefs", "GetTeamUnitDefCount" }) do
        local f = RS[name]
        if f then S[name] = function(team, ...) if team == T then return f(team, ...) end return nil end end
    end

    local function gate(names, need)
        for _, name in ipairs(names) do
            local f = RS[name]
            if f then S[name] = function(u, ...) if u and vis(u) >= need then return f(u, ...) end return nil end end
        end
    end
    gate({ "GetUnitDefID" }, 2)
    gate({ "GetUnitPosition", "GetUnitTeam", "GetUnitAllyTeam", "GetUnitBasePosition", "GetUnitIsDead" }, 1)
    gate({ "GetUnitHealth", "GetUnitVelocity", "GetUnitIsBeingBuilt", "GetUnitIsBuilding", "GetUnitBuildFacing",
           "GetUnitDirection", "GetUnitHeading", "GetUnitRadius", "GetUnitIsStunned", "GetUnitStates",
           "GetUnitExperience", "GetUnitIsActive", "GetUnitRulesParam", "GetUnitIsCloaked", "GetUnitTransporter",
           "GetUnitIsTransporting", "GetUnitWeaponState", "GetUnitNearestEnemy" }, 3)
    for _, name in ipairs({ "GetUnitCommands", "GetUnitCommandCount", "GetFactoryCommands", "GetUnitWorkerTask",
                            "GetUnitStockpile", "GetUnitLastAttacker", "GetUnitResources", "GetUnitCurrentCommand",
                            "GetCommandQueue" }) do
        local f = RS[name]
        if f then S[name] = function(u, ...) if u and spAlly(u) == A then return f(u, ...) end return nil end end
    end

    for _, name in ipairs({ "IsPosInLos", "IsPosInRadar", "IsPosInAirLos", "GetPositionLosState" }) do
        local f = RS[name]
    -- [team mode]
        f = safe(f, false)
    -- [/team mode]
        if f then S[name] = function(x, y, z, a) return f(x, y, z, a or A) end end
    end

    S.GiveOrderToUnit = function(u, ...) if own(u) then return RS.GiveOrderToUnit(u, ...) end return false end
    S.GiveOrderArrayToUnit = function(u, ...)
        if own(u) then return RS.GiveOrderArrayToUnit(u, ...) end
        return false
    end
    local function ownList(list)
        local out = {}
        for i = 1, #list do if own(list[i]) then out[#out + 1] = list[i] end end
        return out
    end
    S.GiveOrderToUnitArray = function(list, ...) return RS.GiveOrderToUnitArray(ownList(list), ...) end
    S.GiveOrderArrayToUnitArray = function(list, ...) return RS.GiveOrderArrayToUnitArray(ownList(list), ...) end
    S.GiveOrderToUnitMap = function(map, ...)
        local out = {}
        for u, v in pairs(map) do if own(u) then out[u] = v end end
        return RS.GiveOrderToUnitMap(out, ...)
    end

    RWG.__mbTeams = RWG.__mbTeams or {}
    local tw = RWG.__mbTeams[T]
    if not tw then
        tw = setmetatable({}, { __index = RWG })
        RWG.__mbTeams[T] = tw
    end

    -- Modules see what they saw before (the LuaUI globals, no bare WG) except Spring and VFS. Normally every include
    -- shares LuaUI's one global table, so the env is shared by all of team T's widgets (and only theirs).
    RWG.__mbInc = RWG.__mbInc or {}
    local incEnv = RWG.__mbInc[T]
    if not incEnv then
        incEnv = setmetatable({ Spring = S }, { __index = G })
        RWG.__mbInc[T] = incEnv
    end
    local V = setmetatable({}, { __index = RV })
    V.Include = function(f, env, mode) return RV.Include(f, env or incEnv, mode) end
    incEnv.VFS = V

    if P then
        -- time every shimmed function as a whole (gross), and the engine time inside it (see the P block above)
        local GT, DT = P.GT, P.DT
        local function fin2(a, t, i0, n0, ...)
            local dt = DT(GT(), t, true)
            a[1], a[2], a[3], a[4] = a[1] + dt, a[2] + P.innerMs - i0, a[3] + 1, a[4] + P.innerN - n0
            return ...
        end
        for k, f in pairs(S) do
            if type(f) == "function" then
                local a = P.api[k]
                if not a then a = { 0, 0, 0, 0 }; P.api[k] = a end
                S[k] = function(...)
                    local t, i0, n0 = GT(), P.innerMs, P.innerN
                    return fin2(a, t, i0, n0, f(...))
                end
            end
        end
    end

    Spring, VFS, WG = S, V, tw
    __MB_SHIM = { T = T, vis = vis, prof = __PROF__, P = P }
    -- [team mode]
    __MB_SHIM.RWG = RWG
    -- [/team mode]
end

"""

# Lua placed after the widget's code: gates its unit callins (see the module docstring).
SHIM_TAIL = r"""

-- [single-client shim] callin gate
do
    local sh = __MB_SHIM
    local T, vis = sh.T, sh.vis
    -- [team mode]
    -- Team mode: a bot starts only once its side's teams are merged into it (MERGE_WIDGET sets WG.MB_TEAM_MERGED).  Orders sent while
    -- the host sat on a donor team were lost, and the opener waited on them for the whole game (2026-12-09).  GameStart is deferred to
    -- that frame, GameFrame / Update wait for it; the bot then starts with all its side's commanders.
    if __HOLD_UNTIL_MERGED__ then
        local RWG = sh.RWG
        local gs, gf, up = widget.GameStart, widget.GameFrame, widget.Update
        local started = false
        local function go(self)
            if started then return true end
            if not (RWG and RWG.MB_TEAM_MERGED) then return false end
            started = true
            if type(gs) == "function" then gs(self) end
            return true
        end
        widget.GameStart = function(self) go(self) end
        widget.GameFrame = function(self, n, ...)
            if not go(self) then return end
            if type(gf) == "function" then return gf(self, n, ...) end
        end
        if type(up) == "function" then
            widget.Update = function(self, ...) if started then return up(self, ...) end end
        end
    end
    -- [/team mode]
    for _, name in ipairs({ "UnitCreated", "UnitFinished", "UnitFromFactory", "UnitIdle", "UnitCommand",
                            "UnitCmdDone", "UnitGiven", "UnitTaken", "UnitLoaded", "UnitUnloaded",
                            "UnitStockpileChanged", "UnitExperience", "UnitReverseBuilt" }) do
        local f = widget[name]
        if type(f) == "function" then
            widget[name] = function(self, u, d, team, ...)
                if team == T then return f(self, u, d, team, ...) end
            end
        end
    end
    for _, name in ipairs({ "UnitDamaged", "UnitDestroyed" }) do
        local f = widget[name]
        if type(f) == "function" then
            widget[name] = function(self, u, d, team, ...)
                if team == T or vis(u) == 3 then return f(self, u, d, team, ...) end
            end
        end
    end
    -- --profile: this widget's Lua time per callin, one [LUAMS] row per game-minute (the harness profiler cannot see these widgets in single mode)
    if sh.prof then
        local ms, calls, wname, lastRow = 0, 0, (widget.whInfo and widget.whInfo.name) or (widget.GetInfo and widget:GetInfo().name) or "?", 0
        local GT, DT = Spring.GetTimer, Spring.DiffTimers
        local per = {}
        for _, name in ipairs({ "GameFrame", "Update", "UnitCreated", "UnitFinished", "UnitFromFactory", "UnitIdle", "UnitCommand", "UnitCmdDone",
                                "UnitDestroyed", "UnitDamaged", "UnitEnteredLos", "UnitLeftLos", "UnitEnteredRadar", "UnitLeftRadar",
                                "FeatureCreated", "FeatureDestroyed", "RecvLuaMsg", "UnitGiven", "UnitTaken" }) do
            local f = widget[name]
            if type(f) == "function" then
                widget[name] = function(...)
                    local t = GT()
                    local a, b, c, d = f(...)
                    local dt = DT(GT(), t, true)
                    ms, calls = ms + dt, calls + 1
                    per[name] = (per[name] or 0) + dt
                    if name == "GameFrame" then
                        local n = select(2, ...)
                        if n and n - lastRow >= 1800 then
                            lastRow = n
                            local top = {}
                            for k, v in pairs(per) do top[#top + 1] = { k, v } end
                            table.sort(top, function(x, y) return x[2] > y[2] end)
                            local parts = {}
                            for i = 1, math.min(3, #top) do parts[#parts + 1] = string.format("%s=%.0f", top[i][1], top[i][2]) end
                            Spring.Echo(string.format("[LUAMS] frame=%d team=%d widget=%s ms=%.0f calls=%d | %s", n, T, (wname:gsub("%s", "_")), ms, calls,
                                table.concat(parts, " ")))
                            ms, calls, per = 0, 0, {}
                        end
                        -- one [SHIMMS] row per team per game-minute (whichever of the team's widgets gets here first)
                        local P = sh.P
                        if P and n and n - P.lastRow >= 1800 then
                            P.lastRow = n
                            local rec, unrec = P.rec, P.unrec
                            local gross, inner, nin, ncalls = 0, 0, 0, 0
                            local own = {}
                            for k, a in pairs(P.api) do
                                gross, inner, nin, ncalls = gross + a[1], inner + a[2], nin + a[4], ncalls + a[3]
                                local o = a[1] - a[2] - a[4] * unrec - a[3] * rec
                                if a[3] > 0 then own[#own + 1] = { k, o, a[3] } end
                                a[1], a[2], a[3], a[4] = 0, 0, 0, 0
                            end
                            local shimOwn = gross - inner - nin * unrec - ncalls * rec
                            local shimEng = inner - nin * rec
                            local engAll, engN, engs = P.innerMs - P.innerN * rec, P.innerN, {}
                            for k, e in pairs(P.eng) do
                                if e[2] > 0 then engs[#engs + 1] = { k, e[1] - e[2] * rec, e[2] } end
                                e[1], e[2] = 0, 0
                            end
                            local function top(list, fmt)
                                table.sort(list, function(x, y) return x[2] > y[2] end)
                                local parts = {}
                                for i = 1, math.min(4, #list) do
                                    parts[#parts + 1] = string.format(fmt, list[i][1], list[i][2], list[i][3])
                                end
                                return table.concat(parts, " ")
                            end
                            local wall = DT(GT(), P.rowT, true)
                            P.rowT = GT()
                            Spring.Echo(string.format("[SHIMMS] frame=%d team=%d wall_ms=%.0f shim_own_ms=%.0f shim_engine_ms=%.0f " ..
                                "other_engine_ms=%.0f shim_calls=%d vis_calls=%d engine_calls=%d | own: %s | engine: %s", n, T, wall,
                                shimOwn, shimEng, engAll - shimEng, ncalls, P.visN, engN,
                                top(own, "%s=%.0f/%d"), top(engs, "%s=%.0f/%d")))
                            P.innerMs, P.innerN, P.visN = 0, 0, 0
                        end
                    end
                    return a, b, c, d
                end
            end
        end
    end
end
"""

# Turns on control of every team and governs the speed. Ends the process on GameOver: a spectator's plain "quit"
# never exits (a probe kept simulating to frame 1.47M), "quitforce" does.
#
# Widget orders still travel through the engine's (local) network loop, which takes a few real milliseconds: at a
# pinned 150-280x that measured a 150-320 frame order round trip (5-10 game-seconds), and LINE_CLICK's opening
# stalled (builders idle, 4-8k army at 20:00 instead of ~50k). So, like SPEED_GOVERNOR_WIDGET in bot_testing.py, the
# speed follows the round trip of the Latency Probe's messages (same process here): every 0.25 real seconds, worst
# lag > 1.25 x TARGET cuts the speed in proportion (at most halving it), < 0.8 x TARGET raises it 10%.
# The "speed" logged is the speed actually achieved over the last 300 frames.
CONTROL_WIDGET = r"""
function widget:GetInfo()
    return { name = "Single Control", desc = "cheat + godmode + speed governor", layer = -1000, enabled = true }
end

local MIN_SPEED, MAX_SPEED, TARGET = __MIN__, __MAX__, __TARGET__
local INTERVAL = 0.25
local speed = MIN_SPEED
local worst = 0
local timer, logTimer, lastF

local function SetSpeed(s)
    if s < speed then
        Spring.SendCommands("setminspeed " .. s, "setmaxspeed " .. s)
    else
        Spring.SendCommands("setmaxspeed " .. s, "setminspeed " .. s)
    end
    speed = s
end

-- Start where the lag is still tiny (~1 frame at 11x on its own core) instead of ramping up from MIN_SPEED.
function widget:GameStart()
    Spring.SendCommands("cheat 1", "godmode 3")
    speed = MAX_SPEED
    SetSpeed(math.max(MIN_SPEED, math.min(MAX_SPEED, 20)))
    timer, logTimer, lastF = Spring.GetTimer(), Spring.GetTimer(), 0
end

function widget:RecvLuaMsg(msg, playerID)
    local sent = msg:match("^mblat:(%d+)")
    if not sent then return end
    local lag = Spring.GetGameFrame() - tonumber(sent)
    if lag > worst then worst = lag end
end

function widget:GameFrame(n)
    if not timer then return end
    local now = Spring.GetTimer()
    if Spring.DiffTimers(now, timer) >= INTERVAL then
        timer = now
        if worst > 0 then
            local new = speed
            if worst > TARGET * 1.25 then
                new = speed * math.max(0.5, TARGET / worst)
            elseif worst < TARGET * 0.8 then
                new = speed * 1.1
            end
            new = math.floor(math.max(MIN_SPEED, math.min(MAX_SPEED, new)) * 10 + 0.5) / 10
            if new ~= speed then SetSpeed(new) end
        end
        worst = 0
    end
    if n - lastF >= 300 then
        local dt = Spring.DiffTimers(now, logTimer)
        if dt > 0 then
            Spring.Echo(string.format("[GOV] frame=%d speed=%.1f lag=%d set=%.1f", n, (n - lastF) / dt / 30,
                worst, speed))
        end
        logTimer, lastF = now, n
    end
end

function widget:GameOver(winners)
    for _, a in ipairs(winners or {}) do Spring.Echo("[WINNER] allyteam=" .. a) end
    Spring.Echo("[GameEnder] GameOver, quitting")
    Spring.SendCommands("quitforce")
end
"""

# ── Team mode (--per-side N, 2026-12-09) ─────────────────────────────────────────────────────────────────────────────────────────────
# 2N teams on a map with 2N start positions (StartPosType 0: team t spawns on the map's start t).  Which side (allyteam) each start
# belongs to comes from maps/team_maps.json (Full Metal Plate: west / east; Supreme Isthmus: its starts come in mirrored pairs, even =
# the x > z side), else t % 2.  The two LEADERS are teams 0 and 1 -- the teams the bots, trackers and stats already run as.  At the start the host gives every other team's units and resources to its
# side's leader, so each bot plays one team that starts with N commanders (the user's design: "one bot on each team takes all the
# others").  The engine has no widget call to move another team's units; what works (engine probe 2026-12-09): the cheat command
# "/team d" (the host joins team d, 20-50 frames later), select d's units, Spring.ShareResources(leader, "units") + metal / energy,
# then the next donor, and "/spectator" at the end.  godmode orders keep working afterwards.  2026-12-11: the whole merge runs with the
# game paused at GameStart (0 game frames, ~0.5 s real; it was ~400 frames of commanders standing still), and team mode sets
# startmetalstorage / startenergystorage so the leader keeps the side's whole start bank.  --bot2 AI:BARb (2026-12-11): side 1 is N native
# AI teams, each its own commander, NOT merged, on the map's own starts; no automation widgets for them; the stats / tracker of team 1
# see one of them only.  The game ends when all N of a side's commanders are dead (BAR's game_team_com_ends): [WINNER] -> game_over.
# The storage option is game-wide, so each AI team also gets 500 N + 500 storage (1000 in a real game).
PER_SIDE = 1          # teams per side; > 1 = team mode (set by run_match_single)
AI1 = None            # team mode vs a native AI (2026-12-11, --bot2 AI:BARb): {"short", "profile"}; side 1's teams are AIs, NOT merged
SIDES = []            # team mode: allyteam of each team (team_sides)
TEAM_MAP = "Supreme Isthmus v2.1"   # the default map for team mode: 16 starts (8 v 8)

MERGE_WIDGET = r"""
function widget:GetInfo()
    return { name = "Team Merge", desc = "gives each side's teams to its leader (team mode)", layer = -999, enabled = true }
end
-- 2026-12-11: the merge runs with the game PAUSED (user: "the start is just the commanders standing still"; it took ~400 frames, ~13 s of
-- game time).  Pause on frame 1, step the merge from Update (called while paused; joins and shares are processed between frames), unpause
-- when done: the bots start at frame ~2.  If the pause does not take, the same steps just run with the clock going, as before.
local N = __N__
local SIDES = __SIDES__                                    -- allyteam of team t is SIDES[t + 1]; its leader is team SIDES[t + 1]
local queue, i, state, startF = {}, 1, "join", nil
local t0, tStart                                           -- real-time timers: the current step's, the whole merge's
local coms = {}
local AI_SIDE1 = __AI_SIDE1__                             -- side 1 is a native AI's teams: they keep their own units
for t = 2, 2 * N - 1 do
    if not (AI_SIDE1 and SIDES[t + 1] == 1) then queue[#queue + 1] = t end   -- donors
end
local function E(s) Spring.Echo("[MERGE] " .. s) end
local function Secs(t) return Spring.DiffTimers(Spring.GetTimer(), t) end
local TIMEOUT = 10                                         -- real seconds per step

local spawned, retryAt = false, nil
local function Step(n)
    -- at GameStart the joins need cheats on (Single Control turns them on; a "/team d" sent before that is refused) and the commanders may
    -- not exist yet: no donor is handled before both
    if not spawned then
        if not Spring.IsCheatingEnabled() and Secs(tStart) < TIMEOUT then return end
        for t = 0, 2 * N - 1 do
            if #(Spring.GetTeamUnits(t) or {}) == 0 and Secs(tStart) < TIMEOUT then return end
        end
        spawned = true
    end
    local d = queue[i]
    if not d then
        if state ~= "wait_spec" then Spring.SendCommands("spectator"); state, t0 = "wait_spec", Spring.GetTimer(); return end
        if not Spring.GetSpectatingState() and Secs(t0) < TIMEOUT then return end
        state = "done"
        WG.MB_TEAM_MERGED = true                           -- the bots start now (SHIM_TAIL)
        Spring.SendCommands("pause 0")
        local parts = {}
        for t = 0, 2 * N - 1 do parts[#parts + 1] = t .. ":" .. #(Spring.GetTeamUnits(t) or {}) end
        E(string.format("done in %d frames, %.1f s real (frame %d); units per team %s", n - startF, Secs(tStart), n,
            table.concat(parts, " ")))
        for tt = 0, 2 * N - 1 do     -- every side's commanders (by allyteam) and where they started, for the minute rows below
            for _, u in ipairs(Spring.GetTeamUnits(tt) or {}) do
                local def = UnitDefs[Spring.GetUnitDefID(u)]
                if def and def.customParams and def.customParams.iscommander then
                    local x, _, z = Spring.GetUnitPosition(u)
                    coms[#coms + 1] = { u = u, t = SIDES[tt + 1], x = x, z = z }
                end
            end
        end
        return
    end
    local leader = SIDES[d + 1]
    if state == "join" then
        Spring.SendCommands("team " .. d)
        state, t0 = "wait_join", Spring.GetTimer()
    elseif state == "wait_join" then
        if Spring.GetMyTeamID() == d then
            local units = Spring.GetTeamUnits(d) or {}
            Spring.SelectUnitArray(units)
            Spring.ShareResources(leader, "units")
            state, t0, retryAt = "wait_units", Spring.GetTimer(), nil
        elseif Secs(t0) > TIMEOUT then
            E("team " .. d .. ": the host never joined it; skipped"); i, state, retryAt = i + 1, "join", nil
        elseif Secs(t0) > (retryAt or 1) then
            retryAt = (retryAt or 1) + 1                   -- a refused join is not answered: ask again every second
            Spring.SendCommands("team " .. d)
            E("team " .. d .. ": not joined yet, asking again")
        end
    elseif state == "wait_units" then
        local left = #(Spring.GetTeamUnits(d) or {})
        if left == 0 or Secs(t0) > TIMEOUT then
            -- resources after the units: the commanders' storage now counts for the leader
            local m = Spring.GetTeamResources(d, "metal") or 0
            local e = Spring.GetTeamResources(d, "energy") or 0
            if m > 0 then Spring.ShareResources(leader, "metal", m) end
            if e > 0 then Spring.ShareResources(leader, "energy", e) end
            E(string.format("team %d -> team %d (%s, metal %d, energy %d)", d, leader,
                left > 0 and "units NOT all given" or "units given", m, e))
            Spring.SelectUnitArray({})
            i, state = i + 1, "join"
        end
    end
end

function widget:GameFrame(n)
    if state == "done" then
        -- one row a game-minute: how many of each side's commanders are alive and how many have moved off their spawn (> 300 elmos)
        if n % 1800 == 0 then
            for t = 0, 1 do
                local alive, moved = 0, 0
                for _, c in ipairs(coms) do
                    if c.t == t and Spring.ValidUnitID(c.u) and not Spring.GetUnitIsDead(c.u) then
                        alive = alive + 1
                        local x, _, z = Spring.GetUnitPosition(c.u)
                        if x and ((x - c.x) ^ 2 + (z - c.z) ^ 2) > 300 * 300 then moved = moved + 1 end
                    end
                end
                E(string.format("%d:00 team %d commanders alive %d, moved off spawn %d", math.floor(n / 1800), t, alive, moved))
            end
        end
        return
    end
    if n >= 1 and not startF then
        startF, tStart = n, Spring.GetTimer()
        Spring.SendCommands("pause 1")
        E("pausing at frame " .. n .. " for the merge")
    end
end

function widget:GameStart()
    -- as early as possible (the pause takes a round trip to land); the merge starts here too, since the game may never reach frame 1
    if not startF then
        startF, tStart = Spring.GetGameFrame(), Spring.GetTimer()
        Spring.SendCommands("pause 1")
        E("pausing at game start for the merge")
    end
end

function widget:Update()
    if state == "done" or not startF then return end
    Step(Spring.GetGameFrame())
end
"""


def team_sides(map_name: str, per_side: int) -> list:
    """Allyteam of each of the 2 x per_side teams: maps/team_maps.json when the map is there (the first 2 x per_side starts, which must
    split evenly with team 0 on side 0 and team 1 on side 1), else t % 2."""
    import json
    n = 2 * per_side
    try:
        prof = json.loads((bt.REPO_DIR / "maps" / "team_maps.json").read_text(encoding="utf-8")).get(map_name)
    except (OSError, ValueError):
        prof = None
    sides = list(prof["sides"][:n]) if prof else []
    if len(sides) == n and sides[0] == 0 and sides[1] == 1 and sides.count(0) == per_side:
        return sides
    return [t % 2 for t in range(n)]


def team_spawns(map_name: str, bot_dirs: tuple, per_side: int) -> "list | None":
    """Chosen spawns for team mode (2026-12-10, the Supreme bot): a bot folder may hold a spawns.json (supreme_spawns.py writes it) with
    {"side": 0, "spawns": [{"x", "z", "faction", "role"}, ...]} in its side's coordinates.  Returns one (x, z, faction) per team, or None
    when neither bot has a file (then the script keeps the map's own starts, StartPosType 0).  A side without a file gets the other's
    spawns mirrored through the map's centre (the team maps are point-symmetric); a side with fewer spawns than teams fills the rest from
    the map's starts (maps/team_maps.json)."""
    import json
    files = []
    for d in bot_dirs:
        f = Path(d) / "spawns.json"
        try:
            files.append(json.loads(f.read_text(encoding="utf-8")) if f.exists() else None)
        except (OSError, ValueError) as e:
            raise SystemExit(f"{f}: {e}")
    if not any(files):
        return None
    try:
        prof = json.loads((bt.REPO_DIR / "maps" / "team_maps.json").read_text(encoding="utf-8")).get(map_name) or {}
    except (OSError, ValueError):
        prof = {}
    size = 12288
    spot_file = bt.REPO_DIR / "maps" / "spots" / (re.sub(r"[^a-z0-9.]+", "_", map_name.lower()).strip("_") + ".json")
    if spot_file.exists():
        size = json.loads(spot_file.read_text(encoding="utf-8")).get("x", size)

    def side_list(side: int):
        if side == 1 and AI1:
            return []                                    # a native AI's side: the map's own starts (filled below)
        src = files[side] or files[1 - side]
        flip = src.get("side", side if files[side] else 1 - side) != side
        out = []
        for sp in src.get("spawns", []):
            x, z = float(sp["x"]), float(sp["z"])
            if flip:
                x, z = size - x, size - z
            out.append((x, z, sp.get("faction", "Cortex")))
        return out

    lists = {0: side_list(0), 1: side_list(1)}
    starts = prof.get("starts") or []
    res, used = [], {0: 0, 1: 0}
    for t in range(2 * per_side):
        sd = SIDES[t]
        k = used[sd]
        used[sd] += 1
        if k < len(lists[sd]):
            res.append(lists[sd][k])
        else:
            x, z = starts[t] if t < len(starts) else (size / 2, size / 2)
            res.append((float(x), float(z), "Cortex"))
    return res


def render_team_script(game_type: str, map_name: str, save_replay: bool, host_port: int,
                       name0: str, name1: str, max_speed: float, per_side: int, spawns: "list | None" = None) -> str:
    """Team mode's start script: 2 x per_side teams, allyteam = t % 2, NullAI on every team.  Start positions: the map's own
    (StartPosType 0), or with `spawns` (team_spawns) script-given positions and a faction per team (StartPosType 3)."""
    teams, ais = "", ""
    names = {0: name0, 1: name1}
    for t in range(2 * per_side):
        rgb = "0.2 0.4 0.9" if SIDES[t] == 0 else "0.9 0.2 0.2"
        side, pos = "Cortex", ""
        if spawns:
            x, z, side = spawns[t]
            pos = f"        StartPosX={x:g};\n        StartPosZ={z:g};\n"
        teams += (f"    [TEAM{t}]\n    {{\n        teamleader=0;\n        allyteam={SIDES[t]};\n"
                  f"        side={side};\n        rgbcolor={rgb};\n{pos}{bt.SB.team_lines(SIDES[t])}    }}\n")
        if AI1 and SIDES[t] == 1:
            ais += (f"    [AI{t}]\n    {{\n        Name={AI1['short']}_t{t};\n        ShortName={AI1['short']};\n        Version=stable;\n"
                    f"        Team={t};\n        Host=0;\n        [OPTIONS]\n        {{\n            profile={AI1['profile']};\n        }}\n    }}\n")
        else:
            ais += (f"    [AI{t}]\n    {{\n        Name={names.get(t, f'donor{t}')};\n        ShortName=NullAI;\n        Version=0.1;\n"
                    f"        Team={t};\n        Host=0;\n    }}\n")
    return (
        "[GAME]\n{\n"
        f"    IsHost=1;\n    MyPlayerName=MatchHost;\n    HostPort={host_port};\n"
        f"    GameType={game_type};\n    MapName={map_name};\n"
        f"    StartPosType={3 if spawns else 0};\n    FixedRNGSeed=1;\n"
        f"    RecordDemo={1 if save_replay else 0};\n    GameStartDelay=0;\n"
        "    NoHelperAIs=0;\n\n"
        "    [MODOPTIONS]\n    {\n"
        f"        deathmode={os.environ.get('METALBOT_DEATHMODE', 'com')};\n        maxunits={os.environ.get('METALBOT_MAXUNITS', '3000')};\n"
        f"        maxspeed={max_speed:g};\n        minspeed=1;\n"
        # 2026-12-11: the leader gets the whole side's storage.  In a real N-player team each player has 1000 storage (BAR's
        # game_team_resources sets max(1000, startmetalstorage, commander storage) at GameStart), N x 1000 in all.  After the merge the
        # leader had 1000 + (N - 1) x 500 (the given commanders' storage), so the donors' 1000-each shares overflowed (8 per side: ~4.5k
        # of the 8k start metal / energy kept).  Base 500 N + 500 -> the leader holds N x 1000 after the merge, the real team's total.
        f"        startmetalstorage={500 * per_side + 500};\n        startenergystorage={500 * per_side + 500};\n"
        + bt.tweakdefs_modoption() +
        "        allowuserwidgets=1;\n        allowunitcontrolwidgets=1;\n"
        "        allowuserscripts=1;\n    }\n\n"
        "    [ALLYTEAM0] { numallies=0; }\n    [ALLYTEAM1] { numallies=0; }\n\n"
        + teams +
        "    [PLAYER0]\n    {\n        name=MatchHost;\n        team=0;\n        spectator=1;\n    }\n"
        + ais + "}\n"
    )


# A Lua out-of-memory, or one of the match's own widgets (a bot, tracker, stats, stock copy or control) removed
# after an error: from then on that side plays without it.
LUA_FAILURE_RE = re.compile(r"\[f=(-?\d+)\] ((?:Error: \[LuaUI::RunCallInTraceback\] error=4.*|.*not enough memory.*|"
                            r"Removed widget: .* T[01]\s*$|Removed widget: (?:Single Control|Latency Probe)\s*$))", re.M)

# Both bots, two trackers and 44 stock-widget copies allocate into one LuaUI heap. The engine's incremental collector
# and BAR's backstop (barwidgets.lua) run per Update -- real time -- so at 30-60x game speed garbage outran them: LuaUI
# hit 1.07-1.18 GB in 20-min LINE_CLICK games, and the end-of-game self-destruct took it past BAR's fixed all-Lua limit
# (modrules LuaAllocLimit = 1536 MB): LUA_ERRMEM, every widget dead, the process never quit. This collects per SIM frame
# instead and logs "[MEM] frame=F peak_mb=P" each game-minute.
GC_WIDGET = r"""
function widget:GetInfo()
    return { name = "Single GC", desc = "garbage collection per sim frame", layer = -1001, enabled = true }
end
local SOFT_KB, HARD_KB = 500000, 900000
local peak = 0
function widget:GameFrame(n)
    local kb = collectgarbage("count")
    if kb > peak then peak = kb end
    if kb > HARD_KB then
        collectgarbage("collect")
    elseif kb > SOFT_KB then
        collectgarbage("step", 2048)
    end
    if n % 1800 == 0 then
        Spring.Echo(string.format("[MEM] frame=%d peak_mb=%d now_mb=%d", n, peak / 1000, collectgarbage("count") / 1000))
        peak = 0
    end
end
"""
TAG_RE = re.compile(r"^(\[t=[^\]]*\]\[f=[^\]]*\] )?<T([01])> ")


def rename(content: str, suffix: str) -> str:
    """Append suffix to the widget name in GetInfo (patch_team's rename takes the file's first `name = "..."`,
    which in the stats tracker is an Echo format string)."""
    i = content.find("GetInfo")
    i = 0 if i < 0 else i
    return content[:i] + re.sub(r'(name\s*=\s*)(["\'])(.*?)\2', lambda m: f"{m.group(1)}{m.group(2)}{m.group(3)} "
                                f"{suffix}{m.group(2)}", content[i:], count=1)


def info_name(content: str, fallback: str) -> str:
    """The widget name in GetInfo (see rename)."""
    i = max(0, content.find("GetInfo"))
    m = re.search(r'name\s*=\s*(["\'])(.*?)\1', content[i:])
    return m.group(2) if m else fallback


PROFILE = False      # --profile: the shim times every callin of every wrapped widget ([LUAMS] rows) and its own cost
                     # ([SHIMMS] rows: shim_own_ms = the shim's Lua, shim_engine_ms = engine calls made inside shimmed
                     # functions (LOS lookups), other_engine_ms = every other engine call; timer overhead calibrated out)


TEAM_BEGIN, TEAM_END = "    -- [team mode]" + chr(10), "    -- [/team mode]" + chr(10)
TEAM_BLOCK_RE = re.compile(re.escape(TEAM_BEGIN) + ".*?" + re.escape(TEAM_END), re.S)


def _team_code(text: str) -> str:
    """The shim's team-mode code ("-- [team mode]" blocks) only in team mode; outside it the shim is exactly the 2-team one."""
    if PER_SIDE > 1:
        return text.replace(TEAM_BEGIN, "").replace(TEAM_END, "")
    return TEAM_BLOCK_RE.sub("", text)


def wrap(content: str, team: int, suffix: str, bot: bool = True, bot_name: str = None) -> str:
    """A widget's code wrapped for team `team`. Bot files also get patch_team, exactly as in a normal match.
    In team mode (PER_SIDE > 1) LOS queries the engine refuses during the merge read as "not seen" (SAFE_LOS), and a bot widget waits
    for the merge before it starts (SHIM_TAIL, __HOLD_UNTIL_MERGED__)."""
    body = bt.patch_team(content, team, suffix, bot_name) if bot else rename(content, suffix)
    head = SHIM_HEAD.replace("__T__", str(team)).replace("__PROF__", "true" if PROFILE else "false")
    tail = _team_code(SHIM_TAIL).replace("__HOLD_UNTIL_MERGED__", "true" if bot else "false")
    return _team_code(head).replace("__SAFE_LOS__", "true") + body + tail


# BAR's own widgets that automate a player's units (enabled by default, give orders, do nothing for a spectator).
# In a normal match each bot process runs them for its team, and the bots depend on them -- unit_immobile_builder
# keeps nano turrets on FIGHT so they assist anything in range. Without them the single process's bots spent ~35%
# less by 5:00 (lab assisted by 0 nanos instead of 3, lanes stalled). Each team gets a shimmed copy instead.
# List = default-enabled cmd_/unit_ widgets that call GiveOrder* and check GetSpectatingState, all of which load in a
# normal bot process (BAR test-31530, 2026-10-08).
STOCK_WIDGETS = [
    "cmd_area_commands_filter.lua", "cmd_commandinsert.lua", "cmd_fac_holdposition.lua",
    "cmd_guard_transport_factory.lua", "cmd_holdfire_fix.lua", "cmd_no_duplicate_orders.lua",
    "cmd_transport_preserve_commands.lua", "unit_alt_set_target_type.lua", "unit_area_reclaim_enemy.lua",
    "unit_auto_cloak.lua", "unit_auto_repair_idle_builders.lua", "unit_bombers_default_hold_fire.lua",
    "unit_builder_priority.lua", "unit_clean_builder_queue.lua", "unit_dgun_stall_assist.lua",
    "unit_factory_assist_fix.lua", "unit_factory_quota.lua", "unit_immobile_builder.lua",
    "unit_load_own_moving.lua", "unit_set_fighters_fly.lua", "unit_smart_area_reclaim.lua", "unit_stateprefs.lua",
]


# BAR's display-only widgets (by file prefix). Headless nobody sees them, yet they cost LuaUI time every frame
# (AdvPlayersList alone ~8 s of a 20-min game), so single mode disables them (order 0 in BYAR.lua).
UI_WIDGET_PREFIXES = ("gui_", "gfx_", "snd_", "camera_", "map_", "minimap_", "logo_", "dbg_")
# ...except ones other (kept) widgets depend on: gui_fonthandler provides WG.fonts (Share Tracker, Share Unit Command).
UI_WIDGET_KEEP = ("gui_fonthandler.lua",)


def ui_widget_names() -> "list[str]":
    """GetInfo names of BAR's display-only widgets in the installed game."""
    files = read_game_files(lambda p: p.startswith("luaui/widgets/")
                            and p[len("luaui/widgets/"):].startswith(UI_WIDGET_PREFIXES) and p.endswith(".lua")
                            and "/" not in p[len("luaui/widgets/"):]
                            and p[len("luaui/widgets/"):] not in UI_WIDGET_KEEP)
    return sorted({info_name(src, "") for src in files.values()} - {""})


def read_game_files(paths) -> "dict[str, str]":
    """Files from the installed BAR game archive (rapid pool: versions.gz -> packages/<md5>.sdp -> pool/), by
    lower-case path. `paths` is a list of paths or a predicate on the lower-case path. Missing files are left out."""
    import gzip
    want = paths if callable(paths) else {p.lower() for p in paths}.__contains__
    data = bt.BAR_DATA_DIR
    tag, md5 = bt.get_game_type(), None
    with gzip.open(data / "rapid/repos-cdn.beyondallreason.dev/byar/versions.gz", "rt", encoding="utf-8") as f:
        for line in f:
            p = line.rstrip("\r\n").split(",")
            if len(p) >= 4 and p[3].strip() == tag:
                md5 = p[1]
    if not md5:
        return {}
    raw, i, out = gzip.open(data / "packages" / f"{md5}.sdp").read(), 0, {}
    while i < len(raw):
        n = raw[i]
        name = raw[i + 1:i + 1 + n].decode("utf-8", "replace").lower()
        h = raw[i + 1 + n:i + 17 + n].hex()
        i += 25 + n                                   # name length, name, md5, crc32, size
        if want(name):
            with gzip.open(data / "pool" / h[:2] / (h[2:] + ".gz")) as g:
                out[name] = g.read().decode("utf-8", "replace")
    return out


def write_byar_config(config_dir: Path, names: list, disabled: list) -> None:
    """bot_testing.write_byar_config plus order 0 (= disabled, barwidgets.lua) for `disabled`."""
    def q(s: str) -> str:
        return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
    config_dir.mkdir(parents=True, exist_ok=True)
    order = [f"        [{q(n)}] = {i + 1}," for i, n in enumerate(names)]
    order += [f"        [{q(n)}] = 0," for n in disabled]
    (config_dir / "BYAR.lua").write_text(
        "return {\n    allowUserWidgets = true,\n    data = {},\n    order = {\n" + "\n".join(order) + "\n    },\n}\n",
        encoding="utf-8")


def split_log(text: str) -> "tuple[str, str]":
    """The single process's log as (team 0 log, team 1 log): tagged lines go to their team, untagged to both."""
    out = ([], [])
    for line in text.splitlines():
        m = TAG_RE.match(line)
        if m:
            out[int(m.group(2))].append((m.group(1) or "") + line[m.end():])
        else:
            out[0].append(line)
            out[1].append(line)
    return "\n".join(out[0]), "\n".join(out[1])


def render_script(game_type: str, map_name: str, save_replay: bool, host_port: int,
                  name0: str, name1: str, max_speed: float) -> str:
    sp_type, sp = bt.start_pos_override()
    return (
        "[GAME]\n{\n"
        f"    IsHost=1;\n    MyPlayerName=MatchHost;\n    HostPort={host_port};\n"
        f"    GameType={game_type};\n    MapName={map_name};\n"
        f"    StartPosType={sp_type};\n    FixedRNGSeed=1;\n"
        f"    RecordDemo={1 if save_replay else 0};\n    GameStartDelay=0;\n"
        "    NoHelperAIs=0;\n\n"
        "    [MODOPTIONS]\n    {\n"
        f"        deathmode={os.environ.get('METALBOT_DEATHMODE', 'com')};\n        maxunits={os.environ.get('METALBOT_MAXUNITS', '3000')};\n"
        f"        maxspeed={max_speed:g};\n        minspeed=1;\n"
        + bt.tweakdefs_modoption() +
        "        allowuserwidgets=1;\n        allowunitcontrolwidgets=1;\n"
        "        allowuserscripts=1;\n    }\n\n"
        + bt.start_boxes() +
        "    [TEAM0]\n    {\n        teamleader=0;\n        allyteam=0;\n"
        "        side=Cortex;\n        rgbcolor=0.2 0.4 0.9;\n" + sp[0] + bt.SB.team_lines(0) + "    }\n"
        "    [TEAM1]\n    {\n        teamleader=0;\n        allyteam=1;\n"
        "        side=Cortex;\n        rgbcolor=0.9 0.2 0.2;\n" + sp[1] + bt.SB.team_lines(1) + "    }\n\n"
        "    [PLAYER0]\n    {\n        name=MatchHost;\n        team=0;\n        spectator=1;\n    }\n"
        f"    [AI0]\n    {{\n        Name={name0};\n        ShortName=NullAI;\n        Version=0.1;\n"
        "        Team=0;\n        Host=0;\n    }\n"
        f"    [AI1]\n    {{\n        Name={name1};\n        ShortName=NullAI;\n        Version=0.1;\n"
        "        Team=1;\n        Host=0;\n    }\n"
        "}\n"
    )


def setup(write_dir: Path, bot_files: "tuple[list, list]", game_end_target: int, end_frame: int,
          eco_weight: float, spring_data: str, speeds: "tuple[float, float, float]", profile: bool,
          main_core_mask: int = 0) -> list:
    widgets_dir = write_dir / "LuaUI" / "Widgets"
    widgets_dir.mkdir(parents=True, exist_ok=True)
    active, skip = [], set()

    def put(fname: str, text: str, wname: str) -> None:
        (widgets_dir / fname).write_text(text, encoding="utf-8")
        skip.add(fname)
        active.append(wname)

    lo, hi, target = speeds
    put("single_control.lua", CONTROL_WIDGET.replace("__MIN__", f"{lo:g}").replace("__MAX__", f"{hi:g}")
        .replace("__TARGET__", f"{target:g}"), "Single Control")
    put("headless_latency_probe.lua", bt.LATENCY_PROBE_WIDGET, "Latency Probe")
    put("single_gc.lua", GC_WIDGET, "Single GC")
    if PER_SIDE > 1:
        put("team_merge.lua", MERGE_WIDGET.replace("__N__", str(PER_SIDE)).replace("__AI_SIDE1__", "true" if AI1 else "false")
            .replace("__SIDES__", "{ " + ", ".join(str(a) for a in SIDES) + " }"), "Team Merge")
    global PROFILE
    PROFILE = bool(profile)
    if profile:
        put("headless_profiler.lua", bt.PROFILER_WIDGET, "Harness Profiler")

    stats = (bt.STATS_WIDGET.replace("__ADJ_SECS__", str(game_end_target))
             .replace("__END_FRAME__", str(end_frame)).replace("__ECO_WEIGHT__", str(eco_weight))
             .replace("__QUIT_AFTER_END__", "true" if os.environ.get("METALBOT_DEATHMODE") == "neverend" else "false"))
    tracker_src = bt.REPO_DIR / "metalbot_stats_tracker.lua"
    tracker = tracker_src.read_text(encoding="utf-8") if tracker_src.exists() else None
    dump_src = bt.REPO_DIR / "metalbot_state_dump.lua"   # defs + per-minute unit snapshots for eco_sim.py
    dump = dump_src.read_text(encoding="utf-8") if dump_src.exists() else None
    bt.copy_shared_deps(widgets_dir, skip)
    for team in (0, 1):
        bt.copy_frozen(widgets_dir, bot_files[team])     # frozen/<NAME> bots bring their own framework (freeze_bot.py)

    for team in (0, 1):
        suffix = f"T{team}"
        put(f"headless_stats_{team}.lua", wrap(stats, team, suffix, bot=False), f"Headless Stats {suffix}")
        if tracker:
            put(f"stats_tracker_{team}.lua", wrap(tracker, team, suffix, bot=False),
                f"{bt.extract_widget_name(tracker, 'Stats Tracker')} {suffix}")
        if dump:
            put(f"state_dump_{team}.lua", wrap(dump, team, suffix, bot=False), f"State Dump {suffix}")
        for lua_file in bot_files[team]:
            content = lua_file.read_text(encoding="utf-8")
            wname = f"{bt.extract_widget_name(content, lua_file.stem)} {suffix}"
            put(f"bot_{suffix.lower()}_{lua_file.name}", wrap(content, team, suffix, bot_name=lua_file.parent.name), wname)
            print(f"  [{suffix}] {lua_file.name} -> \"{wname}\"")

    stock = read_game_files([f"luaui/widgets/{n}" for n in STOCK_WIDGETS])
    missing = [n for n in STOCK_WIDGETS if f"luaui/widgets/{n}" not in stock]
    if missing:
        print(f"  WARNING: BAR stock widgets not found in the game archive: {', '.join(missing)}")
    for name in STOCK_WIDGETS:
        src = stock.get(f"luaui/widgets/{name}")
        if src is None:
            continue
        for team in ((0,) if AI1 else (0, 1)):      # (a native AI's units get no automation widgets)
            suffix = f"T{team}"
            put(f"stock_{suffix.lower()}_{name}", wrap(src, team, suffix, bot=False),
                f"{info_name(src, name)} {suffix}")
    print(f"  BAR stock automation widgets: {len(stock)} x 2 teams")

    bt.shadow_bar_widgets(bt.BAR_DATA_DIR / "LuaUI" / "Widgets", widgets_dir, skip)
    disabled = [n for n in ui_widget_names() if n not in active]
    write_byar_config(write_dir / "LuaUI" / "Config", active, disabled)
    print(f"  BAR display widgets disabled: {len(disabled)}")
    (write_dir / "springsettings.cfg").write_text(
        f"SpringData = {spring_data}\n"
        "LuaSocketEnabled = 0\n"
        "LogFlushLevel = 0\n"
        "HangTimeout = 120\n"
        + (f"SetCoreAffinity = {main_core_mask}\n" if main_core_mask else ""),
        encoding="utf-8",
    )
    return active


def claim_core():
    """(mask, lock file) for a physical core no other single match on this machine holds.

    One lock file per core in the temp dir, locked for the life of this process (the OS drops the lock if it dies).
    Cores a normal match pins (main_core_masks(3)) are tried last. (0, None) when every core is taken.
    """
    import tempfile
    n = os.cpu_count() or 1
    step = 2 if n >= 8 else 1
    bits = [n - step * (i + 1) for i in range(n // step)]
    normal = {m.bit_length() - 1 for m in bt.main_core_masks(3) if m}
    bits = [b for b in bits if b not in normal] + [b for b in bits if b in normal]
    for b in bits:
        fh = open(Path(tempfile.gettempdir()) / f"metalbot_single_core_{b}.lock", "a+")
        try:
            fh.seek(0)
            if sys.platform == "win32":
                import msvcrt
                msvcrt.locking(fh.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(fh.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            return 1 << b, fh
        except OSError:
            fh.close()
    return 0, None


def run_match_single(bot0_dir, bot1_dir, duration: int, map_name: str, save_replay: bool, verbose: bool,
                     end_frame: int, eco_weight: float, max_speed: float, profile: bool = False,
                     min_speed: float = 2, target_lag: float = 30, pin_cores: bool = True, per_side: int = 1, ai1: "dict | None" = None):
    """Like bot_testing.run_match, in one process. Returns a bot_testing.MatchResult.
    per_side > 1: team mode (per_side teams a side, each side's teams merged into its leader, teams 0 and 1; see MERGE_WIDGET)."""
    global PER_SIDE, SIDES, AI1
    PER_SIDE = max(1, int(per_side))
    SIDES = team_sides(map_name, PER_SIDE) if PER_SIDE > 1 else []
    if ai1 and PER_SIDE < 2:
        raise ValueError("--server single supports a native AI opponent only in team mode (--per-side > 1)")
    AI1 = ai1
    files = (sorted(Path(bot0_dir).glob("*.lua")), [] if ai1 else sorted(Path(bot1_dir).glob("*.lua")))
    if not files[0] or (not files[1] and not ai1):
        raise ValueError(f"No .lua files in {bot0_dir if not files[0] else bot1_dir}")

    from datetime import datetime
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    tmp = Path(os.environ.get("LOCALAPPDATA", "")) / "Temp" if os.environ.get("LOCALAPPDATA") else Path("/tmp")
    test_dir = tmp / f"bottest_{stamp}_{os.getpid()}"
    solo_dir = test_dir / "solo"
    solo_dir.mkdir(parents=True, exist_ok=True)

    import random
    host_port = random.randint(9000, 19000)
    spring_data = str(bt.BAR_DATA_DIR)
    headless = bt.find_engine("spring-headless.exe")
    game_type = bt.SB.game_type(bt.get_game_type(), bt.BAR_DATA_DIR)      # a mutator of it with a build power boost
    name0, name1 = bt.bot_player_name(bot0_dir, 0), bt.bot_player_name(bot1_dir, 1)
    if verbose:
        print(f"Write dir : {test_dir}  (single client)")
        print(f"Map       : {map_name}")
        print(f"Bot 0     : {Path(bot0_dir).name}  ({len(files[0])} files)")
        print(f"Bot 1     : {Path(bot1_dir).name}  ({len(files[1])} files)")
        if bt.SB.active():
            print(f"Boost     : {bt.SB.describe()}")
        print(f"Speed     : {min_speed:g}-{max_speed:g}x, holding the order round trip near {target_lag:g} frames")
        if PER_SIDE > 1:
            print(f"Teams     : {PER_SIDE} a side ({PER_SIDE} commanders per bot: the other teams give theirs to teams 0 / 1)"
                  if not ai1 else f"Teams     : {PER_SIDE} a side; side 1 = {PER_SIDE} {ai1['short']} AIs ({ai1['profile']}), not merged")

    game_end_target = max(30, duration - 150)
    # Left alone the engine pins its main thread to one "preferred" core (0x4000 here) -- the core a normal match's
    # P0 gets from main_core_masks(3), which halved this process's speed while one ran. Claim a free core instead,
    # so several single matches can run side by side (each uses one core).
    mask, core_lock = claim_core() if pin_cores else (0, None)
    if verbose and mask:
        print(f"Core      : {mask.bit_length() - 1} (mask {mask})")
    setup(solo_dir, files, game_end_target, end_frame, eco_weight, spring_data, (min_speed, max_speed, target_lag),
          profile, mask)
    if PER_SIDE > 1:
        spawns = team_spawns(map_name, (bot0_dir, bot1_dir), PER_SIDE)
        if verbose and spawns:
            print("Spawns    : " + "  ".join(f"T{t}:{x:.0f},{z:.0f} {f[:3]}" for t, (x, z, f) in enumerate(spawns)))
        script = render_team_script(game_type, map_name, save_replay, host_port, name0, name1, max_speed, PER_SIDE, spawns)
    else:
        script = render_script(game_type, map_name, save_replay, host_port, name0, name1, max_speed)
    bt.write_script(solo_dir / "startscript.txt", script)

    log = solo_dir / "headless.log"
    env = {**os.environ, "SPRING_DATADIR": spring_data}
    flags = bt.engine_flags()          # below normal priority (the user plays BAR on this PC)
    start = time.monotonic()
    with open(log, "wb") as fh:
        proc = subprocess.Popen([str(headless), "--isolation", "--write-dir", str(solo_dir),
                                 str(solo_dir / "startscript.txt")],
                                cwd=str(solo_dir), stdout=fh, stderr=subprocess.STDOUT, env=env, creationflags=flags)
    if verbose:
        print(f"  PID {proc.pid}; running for up to {duration}s.\n")
    try:
        while proc.poll() is None and time.monotonic() - start < duration + bt.EXIT_GRACE:
            if verbose:
                print(f"\r  run  {time.monotonic() - start:.0f}s", end="", flush=True)
            time.sleep(2)
        if verbose:
            print(f"\n{'Exited' if proc.poll() is not None else 'Timed out'} after {time.monotonic() - start:.0f}s.")
    except KeyboardInterrupt:
        if verbose:
            print("\nInterrupted; stopping.")
    bt.graceful_stop(proc)
    duration_secs = time.monotonic() - start

    if save_replay:
        found = [f for sub in ("demos", "demos-server") for f in (solo_dir / sub).glob("*.sdfz")
                 if f.stat().st_size > 0]
        if found:
            import shutil
            best = max(found, key=lambda f: f.stat().st_size)
            (bt.BAR_DATA_DIR / "demos").mkdir(exist_ok=True)
            shutil.copy2(str(best), str(bt.BAR_DATA_DIR / "demos" / best.name))
            import replay_cleanup; replay_cleanup.register(bt.BAR_DATA_DIR / "demos" / best.name)
            if verbose:
                print(f"\nReplay saved: {bt.BAR_DATA_DIR / 'demos' / best.name}")
        elif verbose:
            print("\nWARNING: --save-replay set but no non-empty .sdfz was found.")

    text = bt._read_log(log)
    p0_text, p1_text = split_log(text)
    result = bt._parse_logs(p0_text, p1_text, Path(bot0_dir).name, Path(bot1_dir).name, duration_secs,
                            host_text=text)
    bt.note_boost(result, text, SIDES if PER_SIDE > 1 else None, verbose)
    m = LUA_FAILURE_RE.search(text)
    if m:
        result.lua_failure = {"what": m.group(2).strip()[:200], "frame": int(m.group(1))}
        if verbose:
            print(f"\nWARNING: LUA FAILURE at frame {m.group(1)} ({int(m.group(1)) / 1800:.1f} min): "
                  f"{m.group(2).strip()[:160]} -- the bots may have stopped there")
    m = re.search(r"Sync error for (\S+) in frame (\d+)", text)
    if m:
        result.desync = {"player": m.group(1), "frame": int(m.group(2))}
    return result
