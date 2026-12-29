-- bar_framework/spots/runtime.lua  (2026-12-10, the Supreme bot: wires the spots modules into one widget)
-- A spot-map team bot (first: Supreme Isthmus, 8 commanders a side, bots/supreme/).  User 2026-12-10: "focus on getting the comi macro to be
-- clean, spawn thought, scale energy and bp very fast, get all the land mexs t2 fast, get all the geos and ageos up".  Eco only for now: the
-- commander drop, the landing scout and the Centurions come next session.
--
-- The modules (each file's header says more):
--   catalog.lua    unit names per faction, what each of our units is
--   map_spots.lua  mex spots (game rules params), geo vents, water; whose each spot is
--   tasks.lua      carries out build jobs (the one owner of builder orders)
--   logistics.lua  transports: fly a builder to a job, fly idle nanos to long jobs (the one owner of transport orders)
--   planner.lua    THE BRAIN: every free builder x every eco option, by break-even time; the labs' wants
--   opener.lua     the user's fixed opening (bot lab + Ticks + con + nano + air lab; the rez lab)
--   labs.lua       factory queues from the wants
--   reclaim.lua    rez bots on the trees
--   report.lua     [SUP] rows + milestones (supreme_report.py)
-- Shared state S: S.units[uid] = {def, cls, x, z, built}, S.byClass[cls] = {uid...}, S.count[cls|kind], S.res.m / S.res.e = {cur, stor, pull,
-- inc, exp}, S.map, S.base, S.wants, and the helpers below (FindSite, NanoBP, NanosNear, WaterNear, IsWaterAt, WorkCentre, LabFacing).
-- Timing: units / resources / planner / labs / reclaim at 2 Hz, logistics at 6 Hz (PERFORMANCE.md: planners at 1-2 Hz).
--
--   local RT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/runtime.lua")
--   RT.Install(widget, WG, { NAME = "SUPREME", planner = {...}, logistics = {...}, opener = {...}, reclaim = {...}, labs = {...} })
-- Options (2026-12-11, BANSHEE_DROP): OPENER = "<file in spots/>" picks another opener (default "opener"); army = { <module> = {...} }
-- installs spots/army/army.lua (the army: its labs in S.labHold, its units reserved in tasks), ticked at 2 Hz (+ a 6 Hz fast tick).
-- EXTRA = { "<file in spots/>", ... } (2026-12-15, DUEL_v2: "duel_eco"): more eco-side modules, each M.CFG set from cfg[<name>], built after
-- the army as S[<name>] = mod.New(S), then Init(f) / Tick(f) (2 Hz) / Fast(f) (6 Hz) / UnitCreated / UnitFinished / UnitDestroyed if it has them.
local BC  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/bot_config.lua")
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")
local MS  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/map_spots.lua")
local TK  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/tasks.lua")
local LG  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/logistics.lua")
local PL  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/planner.lua")
local OP  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/opener.lua")
local LBS = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/labs.lua")
local RC  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/reclaim.lua")
local RP  = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/report.lua")

local M = {}

M.CFG = { TICK = 15, LOGI_TICK = 5, KEEP_SPOT = 110, DOOR_KEEP = 140 }

local function D2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end

function M.Install(widget, WG, cfg)
    cfg = cfg or {}
    local name = cfg.NAME or "SPOTS"
    if cfg.OPENER then OP = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/" .. cfg.OPENER .. ".lua") end
    local AR = nil
    if cfg.army then
        AR = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/army/army.lua")
        AR.Configure(cfg.army, name)
    end
    BC.Apply("spots.planner", PL.CFG, cfg.planner, name)
    BC.Apply("spots.logistics", LG.CFG, cfg.logistics, name)
    BC.Apply("spots.opener", OP.CFG, cfg.opener, name)
    BC.Apply("spots.reclaim", RC.CFG, cfg.reclaim, name)
    BC.Apply("spots.labs", LBS.CFG, cfg.labs, name)
    BC.Apply("spots.runtime", M.CFG, cfg.runtime, name)
    if cfg.tasks then BC.Apply("spots.tasks", TK, cfg.tasks, name) end
    local EXS = {}
    for _, n in ipairs(cfg.EXTRA or {}) do
        local m = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/" .. n .. ".lua")
        if m.CFG then BC.Apply("spots." .. n, m.CFG, cfg[n], name) end
        EXS[#EXS + 1] = { name = n, mod = m }
    end
    local C = M.CFG

    local S = { cfg = cfg, frame = 0, units = {}, byClass = {}, count = {}, res = {}, labHold = {}, wants = {},
                builtSpots = { t1 = 0, t2 = 0, geo2 = 0 }, flyDemand = 0 }
    S.log = function(s) Spring.Echo(s) end
    S.Clock = function(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

    local function readRes(kind)
        local cur, stor, pull, inc, exp = Spring.GetTeamResources(S.team, kind)
        return { cur = cur or 0, stor = math.max(stor or 1, 1), pull = pull or 0, inc = inc or 0, exp = exp or 0 }
    end

    -- units and resources (2 Hz)
    local function refresh()
        local units, byClass, count = {}, {}, {}
        local bpTotal, bpIdle, makerCap, nanoBP, nanoIdleBP = 0, 0, 0, 0, 0
        for _, u in ipairs(Spring.GetTeamUnits(S.team) or {}) do
            local def = Spring.GetUnitDefID(u)
            if def then
                local cls = CAT.Class(def)
                local x, _, z = Spring.GetUnitPosition(u)
                local _, _, _, _, prog = Spring.GetUnitHealth(u)
                local built = (prog or 1) >= 1
                units[u] = { def = def, cls = cls, x = x or 0, z = z or 0, built = built }
                local l = byClass[cls]
                if not l then l = {}; byClass[cls] = l end
                l[#l + 1] = u
                count[cls] = (count[cls] or 0) + 1
                local kind = CAT.KindOf(def)
                if kind and (cls == "lab" or kind == "htrans" or kind == "trans") then count[kind] = (count[kind] or 0) + 1 end
                if built then
                    local cp = UnitDefs[def].customParams
                    local cap = cp and tonumber(cp.energyconv_capacity)
                    if cap then makerCap = makerCap + cap end
                end
                if built and (cls == "commander" or cls == "con" or cls == "con2" or cls == "aircon" or cls == "nano") then
                    local bp = UnitDefs[def].buildSpeed or 0
                    bpTotal = bpTotal + bp
                    local idle = not Spring.GetUnitIsBuilding(u)
                    if idle then bpIdle = bpIdle + bp end
                    if cls == "nano" then nanoBP = nanoBP + bp; if idle then nanoIdleBP = nanoIdleBP + bp end end
                end
            end
        end
        count.trans = count.trans or 0
        S.units, S.byClass, S.count = units, byClass, count
        S.bpTotal, S.bpIdle, S.makerCap, S.nanoBP, S.nanoIdleBP = bpTotal, bpIdle, makerCap, nanoBP, nanoIdleBP
        S.res.m, S.res.e = readRes("metal"), readRes("energy")
        if S.map then
            MS.Refresh(S.map, byClass, function(u) local i = units[u]; if i then return i.x, i.z end end)
            local b = { t1 = 0, t2 = 0, geo2 = 0 }
            for _, s in ipairs(S.map.mex) do
                if s.ours and s.uid and units[s.uid] and units[s.uid].built then
                    if s.state == "t1" then b.t1 = b.t1 + 1 elseif s.state == "t2" then b.t2 = b.t2 + 1 end
                end
            end
            for _, g in ipairs(S.map.geo) do
                if g.ours and g.state == "t2" and g.uid and units[g.uid] and units[g.uid].built then b.geo2 = b.geo2 + 1 end
            end
            S.builtSpots = b
        end
    end

    -- helpers the modules share
    function S.NanoBP(x, z, r)
        local bp, r2 = 0, r * r
        for _, n in ipairs(S.byClass.nano or {}) do
            local u = S.units[n]
            if u and u.built and D2(u.x, u.z, x, z) <= r2 then bp = bp + (UnitDefs[u.def].buildSpeed or 0) end
        end
        return bp
    end
    function S.NanosNear(x, z, r)
        local c, r2 = 0, r * r
        for _, n in ipairs(S.byClass.nano or {}) do
            local u = S.units[n]
            if u and D2(u.x, u.z, x, z) <= r2 then c = c + 1 end
        end
        return c
    end
    function S.BuildPowerAt(x, z, builder)
        local info = builder and S.units[builder]
        return (info and UnitDefs[info.def].buildSpeed or 0) + S.NanoBP(x, z, 380)
    end
    function S.IsWaterAt(x, z) return MS.IsWater(S.map, x, z) end
    function S.WaterNear(x, z, r, depth)
        for _, w in ipairs(MS.WaterSites(S.map, x, z, r, depth)) do
            local clash = false
            for _, j in ipairs(S.tasks.Active()) do
                if D2(j.x, j.z, w.x, w.z) < 64 * 64 then clash = true; break end
            end
            if not clash then return w end
        end
    end
    -- where build power should go: the active job with the most work left, else the base
    function S.WorkCentre()
        local best, bl = nil, 0
        for _, j in ipairs(S.tasks.Active()) do
            local bt = UnitDefs[j.def] and UnitDefs[j.def].buildTime or 0
            if bt > bl then best, bl = j, bt end
        end
        if best and bl > 8000 then return best.x, best.z end
        return S.base.x, S.base.z
    end
    function S.LabFacing()
        local dx, dz = S.map.ex - S.base.x, S.map.ez - S.base.z
        if math.abs(dx) > math.abs(dz) then return dx > 0 and 1 or 3 end
        return dz > 0 and 0 or 2
    end

    local FACE = { [0] = { 0, 1 }, [1] = { 1, 0 }, [2] = { 0, -1 }, [3] = { -1, 0 } }
    -- a spot for a building near (x, z): spiral rings outward, TestBuildOrder, away from mex / geo spots, the doors of labs (built or
    -- planned) and the sites of other jobs.  opts: minR, maxR, step, facing, water (deep enough for the def).
    function S.FindSite(def, x, z, opts)
        opts = opts or {}
        local ud = UnitDefs[def]
        if not ud then return nil end
        local half = math.max(ud.xsize or 4, ud.zsize or 4) * 4
        local facing = opts.facing or 0
        local step = opts.step or math.max(32, half)
        local minR, maxR = opts.minR or 0, opts.maxR or 700
        local isSpotDef = (ud.extractsMetal or 0) > 0 or ud.needGeo
        local isLab = ud.isFactory
        local doors, others = {}, {}
        for _, l in ipairs(S.byClass.lab or {}) do
            local u = S.units[l]
            local f = Spring.GetUnitBuildFacing and Spring.GetUnitBuildFacing(l) or 0
            local lh = math.max(UnitDefs[u.def].xsize or 6, UnitDefs[u.def].zsize or 6) * 4
            local v = FACE[f] or FACE[0]
            doors[#doors + 1] = { x = u.x + v[1] * (lh + 90), z = u.z + v[2] * (lh + 90), r = C.DOOR_KEEP }
            others[#others + 1] = { x = u.x, z = u.z, r = lh }
        end
        for _, j in ipairs(S.tasks.Active()) do
            local jd = UnitDefs[j.def]
            local jh = jd and math.max(jd.xsize or 4, jd.zsize or 4) * 4 or 32
            others[#others + 1] = { x = j.x, z = j.z, r = jh }
            if jd and jd.isFactory then
                local v = FACE[j.facing or 0] or FACE[0]
                doors[#doors + 1] = { x = j.x + v[1] * (jh + 90), z = j.z + v[2] * (jh + 90), r = C.DOOR_KEEP }
            end
        end
        local depth = (ud.minWaterDepth or 0)
        local function ok(sx, sz)
            if sx < half or sz < half or sx > S.map.W - half or sz > S.map.Z - half then return 0 end
            local h = MS.Height(S.map, sx, sz)
            if opts.water then
                if h > -math.max(depth, 1) then return 0 end
            end
            if not isSpotDef then
                for _, s in ipairs(S.map.mex) do if D2(s.x, s.z, sx, sz) < (C.KEEP_SPOT + half) ^ 2 then return 0 end end
                for _, g in ipairs(S.map.geo) do if D2(g.x, g.z, sx, sz) < (C.KEEP_SPOT + half) ^ 2 then return 0 end end
            end
            for _, d in ipairs(doors) do if D2(d.x, d.z, sx, sz) < (d.r + half) ^ 2 then return 0 end end
            for _, o in ipairs(others) do if D2(o.x, o.z, sx, sz) < (o.r + half + 8) ^ 2 then return 0 end end
            if isLab then          -- a lab's own door must be clear of everything
                local v = FACE[facing] or FACE[0]
                local dx, dz = sx + v[1] * (half + 90), sz + v[2] * (half + 90)
                for _, o in ipairs(others) do if D2(o.x, o.z, dx, dz) < (o.r + C.DOOR_KEEP) ^ 2 then return 0 end end
            end
            local y = Spring.GetGroundHeight(sx, sz) or 0
            return Spring.TestBuildOrder(def, sx, y, sz, facing) or 0
        end
        -- two passes: ground that is clear first (TestBuildOrder 2), then ground with trees / rocks on it (1: the builder clears them)
        local fallback
        for r = minR, maxR, step do
            local n = (r == 0) and 1 or math.max(6, math.floor(2 * math.pi * r / step))
            local a0 = (r / step) * 0.7
            for k = 0, n - 1 do
                local a = a0 + 2 * math.pi * k / n
                local sx, sz = x + r * math.cos(a), z + r * math.sin(a)
                local t = ok(sx, sz)
                if t == 2 then return { x = sx, z = sz } end
                if t == 1 and not fallback then fallback = { x = sx, z = sz } end
            end
        end
        return fallback
    end

    local T, L, P, O, LB, R, REP, A
    local started = false

    local function init(frame)
        S.team = Spring.GetMyTeamID()
        S.startF = frame
        refresh()
        S.map = MS.New()
        local hx, hz, n = 0, 0, 0
        for _, u in ipairs(S.byClass.commander or {}) do
            local i = S.units[u]; hx, hz, n = hx + i.x, hz + i.z, n + 1
        end
        if n == 0 then hx, hz, n = S.map.W / 4, S.map.Z / 4, 1 end
        MS.SetHome(S.map, hx / n, hz / n)
        S.base = { x = hx / n, z = hz / n }
        T = TK.New(S); S.tasks = T
        L = LG.New(S); S.logistics = L
        P = PL.New(S); S.planner = P
        O = OP.New(S); S.opener = O
        LB = LBS.New(S); S.labs = LB
        R = RC.New(S)
        REP = RP.New(S)
        refresh()
        S.log(string.format("[SUP] init %s team %d: %d commanders, %d land mex spots (%d ours), %d sea spots skipped, %d geos, tidal %.0f, wind %.0f-%.0f",
            name, S.team, n, #S.map.mex, S.map.ourMex, #S.map.sea, #S.map.geo, Game.tidal or 0, Game.windMin or 0, Game.windMax or 0))
        -- what each kind costs and makes, for the Armada builder (a check that the catalog and the planner read the defs right)
        local stats = {}
        for _, kind in ipairs({ "mex", "mex2", "geo", "geo2", "tidal", "solar", "advsolar", "wind", "fusion", "maker", "maker2", "nano", "lab2" }) do
            local def = CAT.DefFor(kind, "arm")
            local d = def and UnitDefs[def]
            if d then
                local cp = d.customParams or {}
                stats[#stats + 1] = string.format("%s=%s m%d e%d bt%d bp%d emake%.0f eup%.1f xm%.4f conv%s/%s", kind, d.name, d.metalCost or 0,
                    d.energyCost or 0, d.buildTime or 0, d.buildSpeed or 0, d.energyMake or 0, d.energyUpkeep or 0, d.extractsMetal or 0,
                    tostring(cp.energyconv_capacity), tostring(cp.energyconv_efficiency))
            else
                stats[#stats + 1] = kind .. "=MISSING"
            end
        end
        S.log("[SUP] defs " .. table.concat(stats, " | "))
        O.Init()
        R.Init()
        if AR then A = AR.New(S); S.army = A; A.Init(frame) end
        for _, e in ipairs(EXS) do
            e.inst = e.mod.New(S)
            S[e.name] = e.inst
            if e.inst.Init then e.inst.Init(frame) end
        end
        started = true
    end

    local function safe(tag, fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then Spring.Echo(string.format("[LUAERR] spots %s: %s", tag, tostring(err))) end
    end

    function widget:GameFrame(n)
        S.frame = n
        if not started then safe("init", init, n); if not started then return end end
        if n % C.LOGI_TICK == 0 then safe("logistics", L.Update, n) end
        if n % C.TICK == 0 then
            safe("refresh", refresh)
            for _, job in ipairs(T.Update(n)) do safe("ended", P.JobEnded, job) end
            safe("opener", O.Update, n)
            safe("planner", P.Tick, n)
            safe("labs", LB.Tick, n)
            safe("reclaim", R.Tick, n)
            safe("report", REP.Tick, n)
        end
        if A then
            if n % C.TICK == 7 then safe("army", A.Tick, n) end
            if n % C.LOGI_TICK == 2 then safe("army.fast", A.Fast, n) end
            if n % 3 == 1 then safe("army.dodge", A.Dodge, n) end
        end
        for _, e in ipairs(EXS) do
            local m = e.inst
            if m then
                if m.Tick and n % C.TICK == 11 then safe(e.name, m.Tick, n) end
                if m.Fast and n % C.LOGI_TICK == 3 then safe(e.name .. ".fast", m.Fast, n) end
            end
        end
    end
    local function extra(fn, ...)
        for _, e in ipairs(EXS) do
            local h = e.inst and e.inst[fn]
            if h then safe(e.name .. "." .. fn, h, ...) end
        end
    end

    function widget:UnitCreated(uid, defID, team, builderID)
        if not started or team ~= S.team then return end
        T.UnitCreated(uid, defID, builderID)
        O.UnitCreated(uid, defID, builderID)
        if A then safe("army.created", A.UnitCreated, uid, defID, builderID) end
        extra("UnitCreated", uid, defID, builderID)
    end

    function widget:UnitFinished(uid, defID, team)
        if not started or team ~= S.team then return end
        T.UnitFinished(uid)
        O.UnitFinished(uid, defID)
        if A then safe("army.finished", A.UnitFinished, uid, defID) end
        extra("UnitFinished", uid, defID)
    end

    function widget:UnitDestroyed(uid, defID, team, attackerID, attackerDefID, attackerTeam)
        if not started then return end
        if A then safe("army.destroyed", A.UnitDestroyed, uid, defID, team, attackerID, attackerDefID, attackerTeam) end
        extra("UnitDestroyed", uid, defID, team, attackerID, attackerDefID, attackerTeam)
        if team ~= S.team then return end
        T.UnitDestroyed(uid)
    end

    WG.SpotsBot = S
    return S
end

return M
