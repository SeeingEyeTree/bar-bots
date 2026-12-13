-- ecosim/game_runner.lua -- game_sim: two bots' real widgets in one simulated game.  Driven by game_sim.py run:
--   result = dofile("ecosim/game_runner.lua")(args)
-- args: root, dll (gamesim/core.dll), bots = {[0] = folder, [1] = folder}, widgets = {[0] = {{name=, src=} ...}, [1] = ...},
--       end_frame, seed, phys, set = {[0] = {module = {KEY = v}}, [1] = ...}, defs (gamesim/core.py Defs.table()), start, knobs
--
-- eco_sim's world (ecosim/world.lua) keeps the economy, builders, buildings, factories and transports, unchanged; the combat
-- core (gamesim/core.c, through gamesim/core.lua) holds every unit too: it moves the mobile non-builders, fires every weapon,
-- applies damage, EMP and death explosions, and keeps each team's LOS / radar.  The hooks world.lua offers (W.onNew, W.onKill,
-- W.execCombat, W.onStateCmd, W.canLoad, W.isStunned) connect the two; eco_sim runs never set them.
--
-- Each team's widgets see the engine as single_client.py's shim makes the real one look to a fogged player (its docstring is
-- the reference): own team id; enemies only through the team's LOS / radar (a blip's type only if seen in LOS and on radar
-- since; a blip's position off by a fixed radar error); health, velocity ... only in LOS; commands and resources own-team
-- only; orders only to own units; own WG, VFS and globals; unit callins for own units, UnitDamaged / UnitDestroyed also for
-- enemies in LOS, Unit{Entered,Left}{Los,Radar} for the observer.  Echo lines are tagged "<T0> " / "<T1> ".
--
-- Not modelled (yet): wrecks / features (no reclaim fields, no resurrection), repair of damaged units, shields, cloak,
-- jammers, the D-gun, nukes, terrain (Full Metal Plate is flat).

return function(args)
    local root = args.root
    local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
    local P = dofile(root .. "ecosim/physics.lua")
    for k, v in pairs(args.phys or {}) do P[k] = v end
    P.SEED = args.seed or 1
    if args.start then P.START = args.start end
    math.randomseed(args.seed or 1)
    dofile(root .. "ecosim/determinism.lua")()

    local W = dofile(root .. "ecosim/world.lua")
    -- the bots' UnitDefs: eco_sim's table, or (args.unitdefs) one dumped from the BAR the real games run now
    local D = dofile(args.unitdefs or (root .. "ecosim/unitdefs.lua"))
    local defsById, defsByName = {}, {}
    for _, d in pairs(D.units) do defsById[d.id] = d; defsByName[d.name] = d end
    W.Init(P, defsById)
    W.defsByName = defsByName
    W.game = true
    local CMD = W.CMD
    local units = W.units

    -- ── the combat core ─────────────────────────────────────────────────────
    local C = dofile(root .. "gamesim/core.lua")(args.dll)
    C.reset(args.seed or 1, P.MAP_X, P.MAP_Z)
    for k, v in pairs(args.knobs or {}) do C.knob(k, v) end
    local cdef = {}                       -- unit name -> core def id
    for name, d in pairs(args.defs) do C.def(d); cdef[name] = d.id end
    local nextDyn = 900
    local function CoreDef(d)             -- a unit the defs dump does not have: hp / speed / size only, no weapons
        local id = cdef[d.name]
        if id then return id end
        id = nextDyn; nextDyn = nextDyn + 1
        local u = {}
        for i = 1, 16 do u[i] = 0 end
        u[1], u[2], u[3], u[4] = d.health or 100, (d.speed or 0) / 30, 0.1, 0.2
        u[6], u[7], u[8], u[9] = d.radius or 16, d.sightDistance or d.losRadius or 0, d.airSightDistance or 0, d.radarDistance or d.radarRadius or 0
        u[10], u[12] = d.canFly and 1 or 0, d.canFly and (d.cruiseAltitude or 100) or 0
        u[13], u[14] = 12, d.canMove and 0 or 1
        C.def({ id = id, u = u, w = {}, ex = {} })
        cdef[d.name] = id
        W.Log("[SIM] no combat def for " .. tostring(d.name) .. ": hp only")
        return id
    end

    local slot, lid = {}, {}              -- world unit id <-> core slot
    local cunits = {}                     -- world ids the core moves (mobile non-builders)
    local extunits = {}                   -- world ids world.lua moves (builders, transports): placed in the core every step
    local maxhp = {}                      -- world id -> the core's max hp
    local comms = { [0] = 0, [1] = 0 }
    local function CMoved(d)
        return d.canMove and not d.isBuilder and not d.isFactory and not d.isBuilding and (d.speed or 0) > 0
            and (d.transportCapacity or 0) <= 0
    end
    local function IsCom(d) return d.customParams and (d.customParams.iscommander or d.customParams.is_commander) end
    local function Flags(u)
        if u.carriedBy then return C.F_HIDDEN end
        if not u.built then return C.F_INERT end
        if cunits[u.id] then return 0 end
        if extunits[u.id] then return C.F_EXT end
        return 0
    end

    W.onNew = function(u)
        local d = u.d
        local s = C.spawn(CoreDef(d), u.team, u.x, u.z, 0)
        if s < 0 then W.Log("[SIM] core full"); return end
        slot[u.id], lid[s] = s, u.id
        maxhp[u.id] = C.unit(s)[5]
        if d.canMove and not d.isFactory and not d.isBuilding then
            if CMoved(d) then cunits[u.id] = true else extunits[u.id] = true end
            u.lx, u.lz = u.x, u.z
        end
        if not u.built then C.set_hp(s, max(1, maxhp[u.id] * 0.01)); u.cprog = 0 end
        C.flags(s, Flags(u))
        if IsCom(d) then comms[u.team] = comms[u.team] + 1 end
    end

    -- what game_sim.py reports about transports and EMP, per team (the team that acts)
    local stat = { [0] = { lifts = 0, enemy_lifts = 0, cargo_lost = 0, para_hits = 0, stuns = 0, stunned_kills = 0 },
                   [1] = { lifts = 0, enemy_lifts = 0, cargo_lost = 0, para_hits = 0, stuns = 0, stunned_kills = 0 } }
    local stunnedNow = {}
    local deathVis = {}
    W.onKill = function(u, reason)
        local s = slot[u.id]
        if s then
            deathVis[u.id] = { [0] = C.vis(0, s), [1] = C.vis(1, s) }
            if C.unit(s)[6] > 0 then C.remove(s, reason == "selfd" and 1 or 0) end
        end
        cunits[u.id], extunits[u.id] = nil, nil
        if IsCom(u.d) then comms[u.team] = comms[u.team] - 1 end
        if stunnedNow[u.id] then
            local tr = u.carriedBy and units[u.carriedBy]
            local by = tr and tr.team or (1 - u.team)
            stat[by].stunned_kills = stat[by].stunned_kills + 1
            stunnedNow[u.id] = nil
        end
        if u.cargo then                          -- a transport's cargo dies with it
            local cg = units[u.cargo]
            u.cargo = nil
            if cg then stat[u.team].cargo_lost = stat[u.team].cargo_lost + 1; W.Kill(cg, "transport died") end
        end
    end
    W.isStunned = function(u) local s = slot[u.id]; return s and C.stunned(s) end
    -- a transport lifts an enemy only while it is stunned (kidnap); and only what it can carry
    local djson = args.defs
    W.canLoad = function(tr, t)
        if t.team ~= tr.team and not W.isStunned(t) then return false end
        if t.d.cantBeTransported then return false end
        local tm = tr.d.transportMass or (djson[tr.d.name] and djson[tr.d.name].transportMass)
        local m = t.d.mass or (t.d.metalCost or 0)
        if tm and m and m > tm then return false end
        return true
    end
    -- fire / move states and SET_TARGET reach the core
    local CMD_SET_TARGET, CMD_CANCEL_TARGET = 34923, 34924
    W.onStateCmd = function(u, cmd, params)
        local s = slot[u.id]
        if not s then return end
        if cmd == CMD.FIRE_STATE then u.firestate = params[1]; C.states(s, params[1] or 2, -1)
        elseif cmd == CMD.MOVE_STATE then u.movestate = params[1]; C.states(s, -1, params[1] or 1)
        elseif cmd == CMD_SET_TARGET then
            local t = #params == 1 and slot[params[1]] or nil
            C.set_target(s, t or -1)
        elseif cmd == CMD_CANCEL_TARGET then C.set_target(s, -1) end
    end
    -- combat commands of core-moved units are run below every frame; world.lua must not pop them
    local COMBAT = { [CMD.MOVE] = true, [CMD.FIGHT] = true, [CMD.PATROL] = true, [CMD.ATTACK] = true, [CMD.AREA_ATTACK] = true,
                     [CMD.GUARD] = true }
    W.execCombat = function(u, c) return cunits[u.id] and COMBAT[c.id] or false end

    local function CombatCmd(u, frame)
        local s = slot[u.id]
        local c = u.cmds[1]
        if c ~= u.csent then
            u.csent, u.csentAt = c, frame
            if not c then C.order(s, C.STOP, 0, 0, -1)
            else
                local id, p = c.id, c.params
                if id == CMD.MOVE then C.order(s, C.MOVE, p[1] or u.x, p[3] or u.z, -1)
                elseif id == CMD.FIGHT then C.order(s, C.FIGHT, p[1] or u.x, p[3] or u.z, -1)
                elseif id == CMD.PATROL then C.order(s, C.PATROL, p[1] or u.x, p[3] or u.z, -1)
                elseif id == CMD.ATTACK or id == CMD.AREA_ATTACK then
                    if #p < 3 then
                        local t = slot[p[1] or -1]
                        if t and units[p[1]] then C.order(s, C.ATTACK, 0, 0, t) else W.PopCmd(u, "no target"); return end
                    else C.order(s, C.ATTACK, p[1], p[3], -1) end       -- ATTACK on a position
                elseif id == CMD.GUARD then
                    local g = units[p[1] or -1]
                    if g then C.order(s, C.FIGHT, g.x, g.z, -1) else W.PopCmd(u, "guard gone"); return end
                else C.order(s, C.STOP, 0, 0, -1) end      -- WAIT etc.: stand (world.lua pops what it does not know)
            end
            return
        end
        if not c or frame - (u.csentAt or 0) < 2 then return end
        local id = c.id
        local o = C.unit(s)
        local stopped = o[11] == 0
        if id == CMD.MOVE or id == CMD.FIGHT or ((id == CMD.ATTACK or id == CMD.AREA_ATTACK) and #c.params >= 3) then
            if stopped then W.PopCmd(u, "arrived") end
        elseif id == CMD.ATTACK or id == CMD.AREA_ATTACK then
            if stopped or not units[c.params[1] or -1] then W.PopCmd(u, "target gone") end
        elseif id == CMD.GUARD then
            local g = units[c.params[1] or -1]
            if not g then W.PopCmd(u, "guard gone")
            elseif frame % 30 == 0 then C.order(s, C.FIGHT, g.x, g.z, -1) end
        end
    end

    -- ── per-team engine API (the shim) ──────────────────────────────────────
    local setOv = args.set or {}
    local CUR_TEAM = 0
    local applied = { [0] = {}, [1] = {} }
    local function Wrap(BC)
        if type(BC) ~= "table" or BC._simWrapped then return BC end
        BC._simWrapped = true
        local team = CUR_TEAM
        local ov = setOv[team] or {}
        local origApply = BC.Apply
        BC.Apply = function(module, defaults, overrides, label, nilOptions)
            local o = ov[module]
            if o then
                local m = {}
                for k, v in pairs(overrides or {}) do m[k] = v end
                for k, v in pairs(o) do m[k] = v end
                overrides = m
                applied[team][module] = true
                local parts = {}
                for k, v in pairs(o) do parts[#parts + 1] = k .. "=" .. tostring(v) end
                table.sort(parts)
                Spring.Echo(string.format("[SIM] override %s: %s", module, table.concat(parts, " ")))
            end
            return origApply(module, defaults, overrides, label, nilOptions)
        end
        return BC
    end
    local function IncludeHook(rel, r)
        if rel:find("bar_framework/bot_config%.lua$") then return Wrap(r) end
        return r
    end
    local API = dofile(root .. "ecosim/spring_api.lua")
    local baseS = API.Install(W, P, defsById, defsByName, D.weapons or {}, root, { includeHook = IncludeHook })
    local baseVFS = VFS

    local RADAR_ERR = 48
    local function MakeTeam(T)
        local TE                                  -- the team's global environment (set below)
        local S = setmetatable({}, { __index = baseS })
        local function vis(id)                    -- 3 own / LOS, 2 typed blip, 1 blip, 0 unseen
            local u = units[id]
            if not u then return 0 end
            if u.team == T then return 3 end
            local s = slot[id]
            if not s then return 0 end
            local b = C.vis(T, s)
            if b % 2 == 1 then return 3 end
            if floor(b / 2) % 2 == 1 then return (floor(b / 4) % 2 == 1) and 2 or 1 end
            return 0
        end
        local function filt(list)
            local out = {}
            for i = 1, #list do if vis(list[i]) > 0 then out[#out + 1] = list[i] end end
            return out
        end
        S.GetMyTeamID = function() return T end
        S.GetLocalTeamID = S.GetMyTeamID
        S.GetMyAllyTeamID = function() return T end
        S.GetLocalAllyTeamID = S.GetMyAllyTeamID
        local tag = "<T" .. T .. "> "
        S.Echo = function(...)
            local n = select("#", ...)
            local parts = {}
            for i = 1, n do parts[i] = tostring((select(i, ...))) end
            W.Log(tag .. table.concat(parts, ", "))
        end
        S.Log = function(section, level, ...) S.Echo(...) end
        S.GetAllUnits = function() return filt(baseS.GetAllUnits()) end
        S.GetVisibleUnits = S.GetAllUnits
        local function sel(team)
            if team == -2 or team == -3 then return T, false end
            if team == -4 then return nil, true end
            if team and team < 0 then return nil, false end
            return team, false
        end
        local function area(list, enemyOnly)
            local out = {}
            for i = 1, #list do
                local id = list[i]
                local u = units[id]
                if u and (not enemyOnly or u.team ~= T) and vis(id) > 0 then out[#out + 1] = id end
            end
            return out
        end
        S.GetUnitsInCylinder = function(x, z, r, team)
            local t, en = sel(team)
            return area(W.UnitsInCylinder(x, z, r, t), en)
        end
        S.GetUnitsInSphere = function(x, y, z, r, team) return S.GetUnitsInCylinder(x, z, r, team) end
        S.GetUnitsInRectangle = function(x0, z0, x1, z1, team)
            local t, en = sel(team)
            local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            local r = sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 2
            local out = {}
            for _, id in ipairs(area(W.UnitsInCylinder(cx, cz, r, t), en)) do
                local u = units[id]
                if u.x >= x0 and u.x <= x1 and u.z >= z0 and u.z <= z1 then out[#out + 1] = id end
            end
            return out
        end
        S.GetTeamUnits = function(team)
            local r = baseS.GetTeamUnits(team)
            if team == T then return r end
            return filt(r)
        end
        for _, name in ipairs({ "GetTeamUnitCount", "GetTeamResources", "GetTeamUnitsCounts", "GetTeamUnitsByDefs",
                                "GetTeamUnitDefCount", "GetTeamStatsHistory" }) do
            local f = baseS[name]
            S[name] = function(team, ...) if team == T then return f(team, ...) end return nil end
        end
        S.GetTeamMaxUnits = function(team) return P.MAX_UNITS, W.teams[team] and W.teams[team].count or 0 end
        local function gate(name, need, f)
            f = f or baseS[name]
            S[name] = function(id, ...) if id and vis(id) >= need then return f(id, ...) end return nil end
        end
        gate("GetUnitDefID", 2)
        gate("GetUnitTeam", 1); gate("GetUnitAllyTeam", 1); gate("GetUnitIsDead", 1)
        local function pos(id)
            local u = units[id]
            if not u then return nil end
            local y = P.GROUND_Y + (u.d.canFly and (u.d.cruiseAltitude or 0) or 0)
            if u.team ~= T and vis(id) < 3 then
                return u.x + (id * 7919 % 97) / 97 * 2 * RADAR_ERR - RADAR_ERR, y, u.z + (id * 104729 % 89) / 89 * 2 * RADAR_ERR - RADAR_ERR
            end
            return u.x, y, u.z
        end
        gate("GetUnitPosition", 1, pos)
        gate("GetUnitBasePosition", 1, pos)
        gate("GetUnitHealth", 3, function(id)
            local u, s = units[id], slot[id]
            if not s then return baseS.GetUnitHealth(id) end
            local o = C.unit(s)
            return o[4], o[5], o[9], 0, u.progress
        end)
        gate("GetUnitVelocity", 3, function(id)
            local s = slot[id]
            if not s then return 0, 0, 0, 0 end
            local o = C.unit(s)
            return o[2], 0, o[3], sqrt(o[2] * o[2] + o[3] * o[3])
        end)
        gate("GetUnitIsStunned", 3, function(id)
            local u, s = units[id], slot[id]
            local st = s and C.stunned(s) or false
            return st or not u.built, st, not u.built
        end)
        gate("GetUnitHeading", 3, function(id)
            local s = slot[id]
            local h = s and C.unit(s)[10] or 0
            -- the engine's heading: 0 faces +z, 16384 faces +x (atan2(dx, dz) in 1/32768 of pi)
            local v = floor((math.pi / 2 - h) * 32768 / math.pi + 0.5)
            return (v + 32768) % 65536 - 32768
        end)
        gate("GetUnitDirection", 3, function(id)
            local s = slot[id]
            local h = s and C.unit(s)[10] or 0
            return math.cos(h), 0, math.sin(h)
        end)
        for _, name in ipairs({ "GetUnitIsBeingBuilt", "GetUnitIsBuilding", "GetUnitRadius", "GetUnitTransporter",
                                "GetUnitIsTransporting" }) do gate(name, 3) end
        gate("GetUnitStates", 3, function(id)
            local u = units[id]
            return { active = u.active, firestate = u.firestate or 2, movestate = u.movestate or 1, ["repeat"] = false,
                     cloak = false, trajectory = false }
        end)
        for _, name in ipairs({ "GetUnitCommands", "GetUnitCommandCount", "GetFactoryCommands", "GetFactoryCounts",
                                "GetUnitWorkerTask", "GetUnitStockpile", "GetUnitCurrentCommand", "GetUnitCurrentBuildPower" }) do
            local f = baseS[name]
            S[name] = function(id, ...) local u = units[id]; if u and u.team == T then return f(id, ...) end return nil end
        end
        S.GetUnitLosState = function(id, ally, raw)
            local u, s = units[id], slot[id]
            if not u then return nil end
            local b = (u.team == (ally or T)) and 15 or (s and C.vis(ally or T, s) or 0)
            if raw then return b end
            return { los = b % 2 == 1, radar = floor(b / 2) % 2 == 1, typed = floor(b / 4) % 2 == 1 }
        end
        S.IsPosInLos = function(x, y, z, ally) return C.pos_vis(ally or T, 0, x, z) > 0 end
        S.IsPosInAirLos = function(x, y, z, ally) return C.pos_vis(ally or T, 1, x, z) > 0 end
        S.IsPosInRadar = function(x, y, z, ally) return C.pos_vis(ally or T, 2, x, z) > 0 end
        S.GetPositionLosState = function(x, y, z, ally)
            local l, r = S.IsPosInLos(x, y, z, ally), S.IsPosInRadar(x, y, z, ally)
            return l or r, l, r, false
        end
        S.GetUnitNearestEnemy = function(id, range, useLos)
            local u = units[id]
            if not u then return nil end
            local best, bd
            for _, e in ipairs(S.GetUnitsInCylinder(u.x, u.z, range or 2000, -4)) do
                local v = units[e]
                local d = (v.x - u.x) ^ 2 + (v.z - u.z) ^ 2
                if not bd or d < bd then best, bd = e, d end
            end
            return best
        end
        S.TestBuildOrder = function(defID, x, y, z, facing)
            local r = W.TestBuild(defID, x, z, facing or 0)
            if r ~= 0 and W.teams[T].count >= P.MAX_UNITS then return 0 end
            return r
        end
        S.GiveOrderToUnit = function(id, cmd, params, opts) return W.GiveOrder(id, cmd, params, opts, T) end
        S.GiveOrderToUnitArray = function(ids, cmd, params, opts)
            for _, id in ipairs(ids or {}) do W.GiveOrder(id, cmd, params, opts, T) end
            return true
        end
        S.GiveOrderToUnitMap = function(map, cmd, params, opts)
            for id in pairs(map or {}) do W.GiveOrder(id, cmd, params, opts, T) end
            return true
        end
        S.GiveOrderArrayToUnitArray = function(ids, orders)
            for _, id in ipairs(ids or {}) do for _, o in ipairs(orders or {}) do W.GiveOrder(id, o[1], o[2], o[3], T) end end
            return true
        end
        S.GiveOrderArrayToUnit = function(id, orders)
            for _, o in ipairs(orders or {}) do W.GiveOrder(id, o[1], o[2], o[3], T) end
            return true
        end
        local VFS_T = setmetatable({
            Include = function(path, env) return baseVFS.Include(path, env or TE) end,
        }, { __index = baseVFS })
        local wh = {
            RemoveWidget = function(self, w) end, RemoveCallIn = function() end, UpdateCallIn = function() end,
            RegisterGlobal = function() end, DeregisterGlobal = function() end, IsWidgetKnown = function() return false end,
        }
        TE = setmetatable({ Spring = S, WG = {}, VFS = VFS_T, widgetHandler = wh,
                            SIM_MACRO_OVERRIDES = (setOv[T] or {}).macro }, { __index = _G })
        return { T = T, env = TE, S = S, vis = vis, widgets = {} }
    end
    local teams = { [0] = MakeTeam(0), [1] = MakeTeam(1) }

    -- ── widgets ─────────────────────────────────────────────────────────────
    local errors = {}
    local tb = debug.traceback
    local prof = { callin = { [0] = 0, [1] = 0 }, core = 0, step = 0, orders = 0, sync = 0 }
    local function CallW(team, w, name, ...)
        local f = w[name]
        if not f or w._removed then return end
        local ok, e = xpcall(function(...) return f(w, ...) end, tb, ...)
        if not ok then
            errors[#errors + 1] = { frame = W.frame, team = team.T, widget = w._name, callin = name, err = tostring(e) }
            W.Log("<T" .. team.T .. "> [SIM-ERR] " .. w._name .. " " .. name .. ": " .. tostring(e))
            w._removed = true
        end
    end
    local function CallTeam(T, name, ...)
        local team = teams[T]
        if not team then return end
        CUR_TEAM = T
        local t0 = os.clock()
        for i = 1, #team.widgets do CallW(team, team.widgets[i], name, ...) end
        prof.callin[T] = prof.callin[T] + os.clock() - t0
    end
    for T = 0, 1 do
        local team = teams[T]
        CUR_TEAM = T
        for _, wf in ipairs(args.widgets[T]) do
            local chunk, err = loadstring(wf.src, "@" .. wf.name)
            if not chunk then error("load " .. wf.name .. ": " .. tostring(err)) end
            local w = { _name = wf.name }
            setfenv(chunk, setmetatable({ widget = w, widgetHandler = team.env.widgetHandler }, { __index = team.env }))
            local ok, e = pcall(chunk)
            if not ok then
                errors[#errors + 1] = { frame = 0, team = T, widget = wf.name, err = tostring(e) }
                W.Log("<T" .. T .. "> [SIM-ERR] " .. wf.name .. " load: " .. tostring(e))
            else
                team.widgets[#team.widgets + 1] = w
            end
        end
    end

    -- stock widget emulation (both teams): unit_immobile_builder -- nano turrets FIGHT when created and when idle
    local function NanoFight(id, defID)
        if not P.NANO_FIGHT then return end
        local d = defsById[defID]
        if not (d and d.isBuilder and not d.canMove and not d.isFactory) then return end
        local u = units[id]
        if not u then return end
        local x = u.x > P.MAP_X / 2 and u.x - 50 or u.x + 50
        local z = u.z > P.MAP_Z / 2 and u.z - 50 or u.z + 50
        W.GiveOrderAny(id, CMD.FIGHT, { x, P.GROUND_Y, z }, { "meta" })
    end

    -- callins from world.lua, routed by team
    W.callin = function(name, ...)
        if name == "GameFrame" then CallTeam(0, name, ...); CallTeam(1, name, ...); return end
        local id, defID, team = ...
        if name == "UnitFinished" then
            local u, s = units[id], slot[id]
            if u and s then
                C.set_hp(s, C.unit(s)[4] + (1 - (u.cprog or 1)) * (maxhp[id] or 0))
                u.cprog = nil
                C.teleport(s, u.x, u.z)
                C.flags(s, Flags(u))
                u.lx, u.lz = u.x, u.z
            end
        end
        if name == "UnitFromFactory" then                -- world.lua moved it out of the lab after UnitFinished
            local u, s = units[id], slot[id]
            if u and s then C.teleport(s, u.x, u.z); u.lx, u.lz = u.x, u.z end
        end
        if name == "UnitCreated" or name == "UnitIdle" then NanoFight(id, defID) end
        if name == "UnitDestroyed" then
            local a = select(4, ...)
            local au = a and units[a]
            local adef, ateam = au and au.defID, au and au.team
            CallTeam(team, name, id, defID, team, a, adef, ateam)
            local dv = deathVis[id]
            local other = 1 - team
            if dv and dv[other] % 2 == 1 then CallTeam(other, name, id, defID, team, a, adef, ateam) end
            deathVis[id] = nil
            return
        end
        CallTeam(team, name, ...)
    end

    for T = 0, 1 do CallTeam(T, "Initialize") end
    for T = 0, 1 do CallTeam(T, "GameStart") end

    -- ── core -> world each frame ────────────────────────────────────────────
    local function Events()
        C.events(function(kind, a, b, team, v)
            local id = lid[a]
            local u = id and units[id]
            if not u then return end
            if kind == 1 then
                local aid = b >= 0 and lid[b] or nil
                local au = aid and units[aid]
                local para = team ~= 0
                if para and au then
                    local st = stat[au.team]
                    st.para_hits = st.para_hits + 1
                    if not stunnedNow[id] and C.stunned(a) then stunnedNow[id] = true; st.stuns = st.stuns + 1 end
                end
                CallTeam(u.team, "UnitDamaged", id, u.defID, u.team, v, para, -1, -1, aid, au and au.defID, au and au.team)
                local other = 1 - u.team
                if teams[other].vis(id) == 3 then
                    CallTeam(other, "UnitDamaged", id, u.defID, u.team, v, para, -1, -1, aid, au and au.defID, au and au.team)
                end
            elseif u.team ~= team then
                local nm = (kind == 2 and "UnitEnteredLos") or (kind == 3 and "UnitLeftLos") or (kind == 4 and "UnitEnteredRadar")
                    or "UnitLeftRadar"
                CallTeam(team, nm, id, u.team, team, u.defID)
            end
        end)
        C.deaths(function(s, k)
            local id = lid[s]
            local u = id and units[id]
            if u then W.Kill(u, "killed", k >= 0 and lid[k] or nil) end
        end)
    end

    local function SyncFromCore(frame)
        for id in pairs(cunits) do
            local u = units[id]
            if u then
                if u.built and not u.carriedBy then
                    CombatCmd(u, frame)
                    local o = C.unit(slot[id])
                    if o[0] ~= u.x or o[1] ~= u.z then
                        u.x, u.z = o[0], o[1]
                        u.moving = (o[2] ~= 0 or o[3] ~= 0) or nil
                        W.HashMoveUnit(u)
                    end
                end
            else cunits[id] = nil end
        end
    end

    -- world -> core after every economy step: builders / transports moved, cargo hidden, frames gain hp as they are built
    local function NoteLift(u)
        local tr = units[u.carriedBy]
        if not tr then return end
        local st = stat[tr.team]
        st.lifts = st.lifts + 1
        if tr.team ~= u.team then st.enemy_lifts = st.enemy_lifts + 1 end
    end
    local function SyncToCore(STEP)
        for id in pairs(extunits) do
            local u = units[id]
            if u then
                local s = slot[id]
                if u.carriedBy then
                    if not u.chidden then u.chidden = true; C.flags(s, Flags(u)); NoteLift(u) end
                else
                    if u.chidden then u.chidden = nil; C.flags(s, Flags(u)) end
                    C.place(s, u.x, u.z, (u.x - (u.lx or u.x)) / STEP, (u.z - (u.lz or u.z)) / STEP)
                    u.lx, u.lz = u.x, u.z
                end
            else extunits[id] = nil end
        end
        for id in pairs(cunits) do
            local u = units[id]
            if u then
                local s = slot[id]
                if u.carriedBy then
                    if not u.chidden then u.chidden = true; C.flags(s, Flags(u)); NoteLift(u) end
                    local tr = units[u.carriedBy]
                    if tr then u.x, u.z = tr.x, tr.z; W.HashMoveUnit(u) end
                elseif u.chidden then
                    u.chidden = nil
                    C.flags(s, Flags(u))
                    C.teleport(s, u.x, u.z)
                    u.csent = false                -- re-send its command
                end
            end
        end
        for id in pairs(W.frames) do
            local u = units[id]
            local s = slot[id]
            if u and s and u.cprog then
                local dp = u.progress - u.cprog
                if dp ~= 0 then
                    C.set_hp(s, max(1, C.unit(s)[4] + dp * (maxhp[id] or 0)))
                    u.cprog = u.progress
                end
            end
        end
    end

    -- ── sampling (per team, for game_sim.py's summary; the tracker's [TRK] rows are the full record) ──
    local timeline = { [0] = {}, [1] = {} }
    local function Sample(frame)
        for T = 0, 1 do
            local Tm = W.teams[T]
            local army, n = 0, 0
            for _, id in ipairs(W.TeamList(T)) do
                local u = units[id]
                if u and u.built and cunits[id] and #(u.d.weapons or {}) > 0 then
                    army = army + (u.d.metalCost or 0) + (u.d.energyCost or 0) / 70; n = n + 1
                end
            end
            local t = timeline[T]
            t[#t + 1] = { frame = frame, mi = Tm.mInc, mused = Tm.mUsed, mprod = Tm.mProduced, units = Tm.count, army = army, army_n = n }
        end
    end

    -- ── main loop ───────────────────────────────────────────────────────────
    local traceDef = os.getenv and os.getenv("GAMESIM_TRACE")
    local END = args.end_frame or 36000
    local STEP = P.STEP
    local wall0 = os.clock()
    local over
    W.frame = 0
    for frame = 1, END + 1 do
        W.frame = frame
        if frame == 1 then
            W.Spawn("corcom", 0, P.START[1][1], P.START[1][2])
            W.Spawn("corcom", 1, P.START[2][1], P.START[2][2])
        end
        local t0 = os.clock()
        W.ApplyOrders(frame)
        prof.orders = prof.orders + os.clock() - t0
        t0 = os.clock()
        SyncFromCore(frame)
        prof.sync = prof.sync + os.clock() - t0
        t0 = os.clock()
        C.step(1)
        prof.core = prof.core + os.clock() - t0
        Events()
        if frame % STEP == 0 then
            t0 = os.clock()
            W.Step(STEP)
            prof.step = prof.step + os.clock() - t0
            t0 = os.clock()
            SyncToCore(STEP)
            prof.sync = prof.sync + os.clock() - t0
        end
        W.callin("GameFrame", frame)
        if traceDef and frame % 30 == 0 then
            -- GAMESIM_TRACE=<unit name>: once a second, every such unit's head command, the core's command, position and targets
            local n = 0
            for _, id in ipairs(W.TeamList(0)) do
                local u = units[id]
                if u and u.d.name == traceDef and slot[id] and n < 3 then
                    n = n + 1
                    local o = C.unit(slot[id])
                    local c = u.cmds[1]
                    W.Log(string.format("[GTRACE] %d %s cmd %s {%s} n=%d | core cmd %d eng %d hp %.0f at %.0f,%.0f v %.1f,%.1f", id, u.d.name,
                        c and c.id or "-", c and W.PStr(c.params) or "", #u.cmds, o[11], o[12] >= 0 and (lid[o[12]] or -1) or -1, o[4], o[0], o[1], o[2], o[3]))
                end
            end
        end
        if frame % P.SAMPLE_EVERY == 0 then Sample(frame) end
        -- deathmode com: a team with no commander left has lost (the stats widget self-destructs both at END_FRAME)
        if frame > 30 and frame < END then
            for T = 0, 1 do
                if comms[T] <= 0 and not over then
                    over = { loser = T, frame = frame }
                    W.Log(string.format("[WINNER] allyteam=%d frame=%d (commander of team %d dead)", 1 - T, frame, T))
                end
            end
            if over then break end
        end
        if #errors > 40 then break end
    end

    local log = {}
    for i, l in ipairs(W.log) do
        log[i] = { l[1], l[2] }
        if type(l[2]) == "string" and l[2]:find("[LUAERR]", 1, true) then
            errors[#errors + 1] = { frame = l[1], widget = "contained", err = l[2] }
        end
    end
    local missing = {}
    for k in pairs(W.missing) do missing[#missing + 1] = k end
    table.sort(missing)
    return {
        args = { bots = args.bots, seed = args.seed, end_frame = END, knobs = args.knobs or {} },
        log = log, errors = errors, missing = missing, timeline = timeline, over = over, last_frame = W.frame, stat = stat,
        prof = { wall = os.clock() - wall0, callin0 = prof.callin[0], callin1 = prof.callin[1], core = prof.core,
                 step = prof.step, orders = prof.orders, sync = prof.sync, orders_given = W.ordersGiven or 0 },
    }
end
