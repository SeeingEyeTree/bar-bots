-- bar_framework/wasp_strike.lua   (2026-12-13, user: "Test a bot with t2 units. I think wasps and flack trucks is what I want to try";
-- Wasps as a STRIKE FORCE, flak trucks ESCORT the Wasps)
-- CORE's unit side had no offensive gunships: Wasps only joined area_defence's air squad near home.  This hosts the Supreme bots' strike code
-- (bar_framework/spots/army/: intel.lua = a fogged scan of enemy units and their weapons, model.lua = expected damage of a strike, gunships.lua
-- = squads that strike clusters of eco / build power / labs, hunt when nothing passes, go home to repair) with Wasps as its "gunship" kind,
-- and adds the escort: every flak truck drives under the Wasp squad with the most members (the strike's attack point once the squad is
-- there), else under the free Wasps, else waits at the gunships' rally point.
--
-- unit_runtime WASP_STRIKE = { ... M.CFG keys, GUN = { gunships.CFG keys }, INTEL = {...}, MODEL = {...} }:
--   WS.Init{ teamID, allyID, MM, ARMY, WG, cfg }   WS.Take(uid, defID) -> true when the unit is ours (UnitFinished, before area_defence)
--   WS.Step(frame) every frame (2 Hz plan, 6 Hz fast)  WS.Lost(uid)  WS.EnemyDestroyed(uid, defID)  WS.NoteCreated(uid, defID, builderID)
-- Its units are army_broker-RESERVED (role "wasp"): no other claim moves them.  Rows "[WASP] ..." (gunships' "strike" / "strike_end" rows
-- keep their own text).  On Full Metal Plate there are no mex spots: the hunt / staleness points are a MEX_GRID lattice (ours = our half).

local M = {}

M.CFG = {
    NAMES       = { corape = "gunship" },       -- unit name -> the strike code's kind
    FLAK        = { corsent = true },            -- the escort
    MEX_GRID    = 768,
    FLAK_EVERY  = 45,                            -- frames between escort orders
    FLAK_SPREAD = 140,                           -- flak trucks spread round the escort point
    FLAK_REORDER_D = 200,                        -- a new order only when the point moved this far
    ROW_EVERY   = 1800,
    GUN = {}, INTEL = {}, MODEL = {},
}

local CMD_MOVE = (CMD and CMD.MOVE) or 10

local D = {}            -- Init's env
local S, A, GUN, INTEL, MODEL
local units, flak = {}, {}        -- [uid] = kind / true
local early = {}                  -- units taken before the strike state is built
local stat = { taken = 0, flak = 0, lost = 0, flakLost = 0, kills = 0, killV = 0 }

local function Clock(f) local s = math.floor((f or 0) / 30); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
local function Dist(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

local function Load(name) return VFS.Include("LuaUI/Widgets/bar_framework/spots/army/" .. name .. ".lua") end

function M.Init(o)
    D = o or {}
    local C = M.CFG
    for k, v in pairs(D.cfg or {}) do
        if C[k] == nil then Spring.Echo("[CFG] wasp_strike: option '" .. tostring(k) .. "' is not in the defaults (typo?)") end
        C[k] = v
    end
end

-- built on the first step once map_model knows our home (unit_runtime sets it from the commander)
local function Build()
    local C = M.CFG
    MODEL, INTEL, GUN = Load("model"), Load("intel"), Load("gunships")
    for k, v in pairs(C.MODEL or {}) do MODEL.CFG[k] = v end
    for k, v in pairs(C.INTEL or {}) do INTEL.CFG[k] = v end
    for k, v in pairs(C.GUN or {}) do GUN.CFG[k] = v end
    local mx, mz = Game.mapSizeX or 12288, Game.mapSizeZ or 12288
    local hx, hz = 0, 0
    if D.MM and D.MM.Home then hx, hz = D.MM.Home() end
    local ex, ez = mx - hx, mz - hz
    if D.MM and D.MM.Foe then local fx, fz = D.MM.Foe(); if fx then ex, ez = fx, fz end end
    -- the hunt lattice (no discrete mex spots on a metal map): ours = our half
    local mex = {}
    local g = C.MEX_GRID
    for x = g / 2, mx, g do
        for z = g / 2, mz, g do
            local ours = Dist(x, z, hx, hz) < Dist(x, z, ex, ez)
            mex[#mex + 1] = { x = x, z = z, ours = ours }
        end
    end
    S = { frame = 0, base = { x = hx, z = hz }, map = { W = mx, Z = mz, ex = ex, ez = ez, mex = mex }, team = D.teamID }
    function S.Clock(f) return Clock(f) end
    A = { S = S, units = {}, byKind = {}, orders = {}, ordersF = {}, flee = {}, labs = {}, model = MODEL, ally = D.allyID }
    function A.Log(s) Spring.Echo("[WASP] " .. s) end
    function A.Clock(f) return Clock(f or S.frame) end
    function A.Valid(u) return u and Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) end
    function A.Pos(u) local x, _, z = Spring.GetUnitPosition(u); return x, z end
    function A.HpFrac(u) local hp, m = Spring.GetUnitHealth(u); return (hp and m and m > 0) and hp / m or 0, hp or 0 end
    function A.Ground(x, z) return Spring.GetGroundHeight(x, z) or 0 end
    function A.Value(def) local d = UnitDefs[def]; return d and ((d.metalCost or 0) + (d.energyCost or 0) / 60) or 0 end
    function A.Order(u, key, cmd, params, opts, again)
        local f = S.frame
        if A.orders[u] == key and f - (A.ordersF[u] or 0) < (again or 1e9) then return false end
        A.orders[u], A.ordersF[u] = key, f
        Spring.GiveOrderToUnit(u, cmd, params or {}, opts or {})
        return true
    end
    function A.Forget(u) A.orders[u] = nil end
    function A.MoveTo(u, key, x, z, again) return A.Order(u, key, CMD_MOVE, { x, A.Ground(x, z), z }, {}, again) end
    function A.List(kind)
        local out = {}
        for u in pairs(A.byKind[kind] or {}) do if A.Valid(u) then out[#out + 1] = u end end
        table.sort(out)
        return out
    end
    function A.Fleeing(u) return A.flee[u] and S.frame < A.flee[u] end
    A.intel = INTEL.New(A)
    A.gun = GUN.New(A)
    for _, e in ipairs(early) do M.Take(e[1], e[2]) end
    early = {}
    Spring.Echo(string.format("[WASP] init team %s home %.0f,%.0f foe %.0f,%.0f hunt points %d", tostring(D.teamID), hx, hz, ex, ez, #mex))
end

local function KindOf(defID)
    local d = UnitDefs[defID]
    return d and M.CFG.NAMES[d.name] or nil
end

function M.NoteCreated(uid, defID, builderID)
    if not A then return end
    local k = KindOf(defID)
    if k then pcall(A.gun.UnitCreated, uid, defID, builderID, k) end
end

function M.Take(uid, defID)
    local d = UnitDefs[defID]
    if not A and d and (M.CFG.NAMES[d.name] or M.CFG.FLAK[d.name]) then early[#early + 1] = { uid, defID }; return true end
    if not A then return false end
    if not d then return false end
    local k = M.CFG.NAMES[d.name]
    if k then
        units[uid] = k
        A.units[uid] = { kind = k, def = defID, born = S.frame }
        A.byKind[k] = A.byKind[k] or {}
        A.byKind[k][uid] = true
        stat.taken = stat.taken + 1
    elseif M.CFG.FLAK[d.name] then
        flak[uid] = true
        stat.flak = stat.flak + 1
    else
        return false
    end
    if D.ARMY and D.ARMY.Reserve then D.ARMY.Reserve(uid, "wasp") end
    return true
end

function M.Lost(uid)
    if units[uid] then
        local k = units[uid]
        units[uid] = nil
        if A.byKind[k] then A.byKind[k][uid] = nil end
        A.units[uid] = nil
        stat.lost = stat.lost + 1
        pcall(A.gun.OwnDestroyed, uid)
    elseif flak[uid] then
        flak[uid] = nil
        stat.flakLost = stat.flakLost + 1
    end
    if D.ARMY and D.ARMY.Unreserve then D.ARMY.Unreserve(uid) end
end

function M.EnemyDestroyed(uid, defID, attackerID)
    if not A then return end
    local x, _, z = Spring.GetUnitPosition(uid)
    local ak = attackerID and units[attackerID] or nil
    if ak then stat.kills = stat.kills + 1; stat.killV = stat.killV + A.Value(defID) end
    pcall(A.intel.EnemyDestroyed, uid)
    pcall(A.gun.EnemyDestroyed, uid, defID, x, z, ak)
end

-- the nearest finished T2 air plant of ours: where hurt Wasps go to be repaired
local function RefreshLabs()
    local best, bd
    local hx, hz = S.base.x, S.base.z
    for _, uid in ipairs(Spring.GetTeamUnits(D.teamID) or {}) do
        local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if d and d.isFactory and d.name == "coraap" then
            local _, _, _, _, bp = Spring.GetUnitHealth(uid)
            if not bp or bp >= 1 then
                local x, _, z = Spring.GetUnitPosition(uid)
                local dd = x and Dist(x, z, hx, hz)
                if dd and (not bd or dd < bd) then best, bd = uid, dd end
            end
        end
    end
    A.labs.air = best
end

-- the escort: under the Wasp squad with the most members, else under the free Wasps, else at the rally point
local function EscortPoint()
    local best, bn
    for _, sq in pairs(A.gun.squads or {}) do
        local n, sx, sz = 0, 0, 0
        for _, u in ipairs(sq.members or sq.all or {}) do
            local x, z = A.Pos(u)
            if x then n, sx, sz = n + 1, sx + x, sz + z end
        end
        if n > 0 and (not bn or n > bn) then best, bn = { x = sx / n, z = sz / n, why = "squad " .. tostring(sq.id) }, n end
    end
    if best then return best.x, best.z, best.why end
    local n, sx, sz = 0, 0, 0
    for u in pairs(units) do local x, z = A.Pos(u); if x then n, sx, sz = n + 1, sx + x, sz + z end end
    if n > 0 then return sx / n, sz / n, "free wasps" end
    local f = GUN.CFG.RALLY_FRAC or 0.45
    return S.base.x + (S.map.ex - S.base.x) * f, S.base.z + (S.map.ez - S.base.z) * f, "rally"
end

local escort = { x = nil, z = nil, why = nil }
local function StepFlak(f)
    local px, pz, why = EscortPoint()
    if not px then return end
    local moved = not escort.x or Dist(px, pz, escort.x, escort.z) >= M.CFG.FLAK_REORDER_D
    if moved then escort.x, escort.z, escort.why = px, pz, why end
    local list = {}
    for u in pairs(flak) do if A.Valid(u) then list[#list + 1] = u end end
    table.sort(list)
    local n = #list
    for i, u in ipairs(list) do
        local a = (i / math.max(n, 1)) * 2 * math.pi
        local r = (n > 1) and M.CFG.FLAK_SPREAD or 0
        local tx, tz = escort.x + math.cos(a) * r, escort.z + math.sin(a) * r
        A.MoveTo(u, string.format("esc%.0f:%.0f", escort.x, escort.z), tx, tz)
    end
end

function M.Step(frame)
    if not A then
        if not D.teamID or frame < 30 or not (D.MM and D.MM.Home and D.MM.Home()) then return end
        local ok, err = pcall(Build)
        if not ok then Spring.Echo("[LUAERR] wasp_strike init: " .. tostring(err)); D.teamID = nil; return end
    end
    S.frame = frame
    if frame % 30 == 0 then
        pcall(RefreshLabs)
        local ok, err = pcall(A.intel.Tick, frame)
        if not ok then Spring.Echo("[LUAERR] wasp intel: " .. tostring(err)) end
    end
    if frame % 15 == 0 then
        local ok, err = pcall(A.gun.Tick, frame)
        if not ok then Spring.Echo("[LUAERR] wasp gunships Tick: " .. tostring(err)) end
    end
    if frame % 5 == 0 then
        local ok, err = pcall(A.gun.Fast, frame)
        if not ok then Spring.Echo("[LUAERR] wasp gunships Fast: " .. tostring(err)) end
    end
    if frame % M.CFG.FLAK_EVERY == 0 then pcall(StepFlak, frame) end
    if frame % 30 == 0 then                                                  -- WAR: the squads, for the ground near them
        local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(D.WG or WG)
        for i, sq in pairs(W.On() and A.gun.squads or {}) do
            local sx, sz, k, set = 0, 0, 0, {}
            for _, u in ipairs(sq.members or sq.all or {}) do local x, z = A.Pos(u); if x then sx, sz, k, set[u] = sx + x, sz + z, k + 1, true end end
            local t = type(sq.target) == "table" and sq.target or nil
            if k > 0 then
                sx, sz = sx / k, sz / k
                W.Post("wasps:" .. tostring(sq.id or i), { owner = "wasp_strike", domain = "air", strike = t ~= nil and t.x ~= nil, phase = t and t.x and "go" or "hold", x = sx, z = sz, tx = t and t.x or sx, tz = t and t.z or sz, value = 500 * k, speed = 200,
                    units = set }, frame)
            end
        end
    end
    if frame % M.CFG.ROW_EVERY == 0 and (stat.taken + stat.flak) > 0 then
        local nw, nf = 0, 0
        for _ in pairs(units) do nw = nw + 1 end
        for _ in pairs(flak) do nf = nf + 1 end
        local nsq = 0
        for _ in pairs(A.gun.squads or {}) do nsq = nsq + 1 end
        Spring.Echo(string.format("[WASP] %s row: wasps %d (made %d lost %d) squads %d kills %d worth %.0f | flak %d (made %d lost %d) escort %s",
            Clock(frame), nw, stat.taken, stat.lost, nsq, stat.kills, stat.killV, nf, stat.flak, stat.flakLost, tostring(escort.why)))
    end
end

function M.Stats() return stat end

return M
