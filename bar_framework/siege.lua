-- bar_framework/siege.lua
-- SIEGE (user 2026-12-24: "no arbiters/Negotiator were ever made when there were building in range if they were standing near the static.  They could have killed some nanos and labs, to use the position
-- we are holding right next to the enemy" ... "making Negotiators when they can easily safely get in range of enemy buildings"; questions #251)
--   SPOT    every LOOK frames: of our finished ground guns away from home the one from which the most enemy building worth (labs and build power count K_BP times) is in the launchers' range, standing at
--           most one of AHEAD in front of the gun (further only when it reaches FAR_K times as much, and our army there is twice theirs); a spot no known gun of theirs reaches, where our guns and units (war_state.lua) match what of theirs is near.  It is kept while it is still good.
--   ASK     a finished LAB and at least WORTH in range: MIN Negotiators, one more per PER of worth, MAX at most, asked of the labs (WG.LabOrders "siege").
--   FIRE    they stand SIDE apart at the spot and shoot what is in range: nanos and labs first, no more of them on a building than it needs; a building that does not die in BAN_S is left for a while.
--           In-flight missiles count (user 2026-12-24: "make sure the negotiators don't over kill"): a launcher that has just fired leaves its missile on the building for FLY_S, everyone (itself too)
--           looks for a building not yet covered, and a launcher with none holds its fire.
--           A building out of sight is shot at by its place (the ground): it does not move.
--   BACK    stronger enemies near the spot: they go toward home until it is ours again.  Nobody waits for the others: each one walks up when it is made.
-- Posts "siege" on the shared state.  Off unless the bot sets SIEGE (unit_runtime option).  [SIEGE] rows.
local WAR = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
local M = {}
M.CFG = { UNIT = "corvroc", LAB = "coravp", RANGE = 1310, USE = 0.95, AHEAD = { 160, 450, 800 }, FAR_K = 1.3, ARMY_MIN = 4000, ARMY_BACK = 350, BEHIND = 90, LOOK = 90, AWAY = 1800, K_BP = 3, WORTH = 600, MIN = 3, PER = 900, MAX = 6, SIDE = 80, OK = 1.0, NEAR = 1100,
          AFTER_T3 = false,      -- (user 2026-12-25: Negotiators right after the Banishers "slow the game down") true: asked for only in the T3 phase (mb.shivaPhase)
          BAN_S = 60, FLY_S = 9, KEEP = 0.6, PRIO = 3 }
local C, D
local units, n = {}, 0                      -- [uid] = { t = target uid, tf = since }
local G = { ban = {} }
local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
local SET, CANCEL = 34923, 34924
local function Dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end
local function Log(f, fmt, ...) Spring.Echo(string.format("[SIEGE] %d:%02d ", floor(f / 1800), floor(f / 30) % 60) .. string.format(fmt, ...)) end

function M.Init(o)
    D, C, units, n, G = o, {}, {}, 0, { ban = {} }
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CFG] siege: option '" .. tostring(k) .. "' is not an option (typo?)") end
        C[k] = v
    end
end
function M.Take(uid, defID)
    local d = UnitDefs[defID]
    if not (C and d and d.name == C.UNIT) then return false end
    units[uid], n = { v = d.metalCost or 0 }, n + 1
    D.ARMY.Reserve(uid, "SIEGE")
    Log(Spring.GetGameFrame(), "%s %d joins (%d)", d.name, uid, n)
    return true
end
function M.Lost(uid)
    if not units[uid] then return end
    units[uid], n = nil, n - 1
    Log(Spring.GetGameFrame(), "one is dead, %d left (%s)", n, G.back and "going back" or G.spot and "at its spot" or "no spot")
end

-- the enemy's buildings worth shooting: { uid, x, z, v, bp }
local function Buildings(frame)
    local out = {}
    for _, rec in ipairs(D.EI.EcoRecords()) do
        local c = rec.c
        if rec.x and not c.mobile and (G.ban[rec.uid] or 0) < frame then
            local bp = c.factory or c.builder or (c.bp or 0) > 0
            out[#out + 1] = { uid = rec.uid, x = rec.x, z = rec.z, v = (c.value or 50) * (bp and C.K_BP or 1), bp = bp, id = rec.defID }
        end
    end
    return out
end
local function Worth(list, x, z)
    local v, k, r2 = 0, 0, (C.RANGE * C.USE) ^ 2
    for i = 1, #list do local b = list[i]; if (b.x - x) ^ 2 + (b.z - z) ^ 2 <= r2 then v, k = v + b.v, k + 1 end end
    return v, k
end
-- is the ground at (x, z) ours?  (what of theirs is near, what of ours is)
local function Ours(W, frame, x, z)
    local st = W.FoeReach(frame, x, z, 60, 1e4)
    local _, mo = W.Foe(frame, x, z, C.NEAR, 15)
    local own = (W.StaticCover(x, z)) + W.Near(x, z, 900).ground
    return st <= 0 and mo <= C.OK * own, mo, own, st
end

local function Look(W, frame)
    local hx, hz = D.MM.Home()
    local fx, fz = D.MM.Foe()
    if not (hx and fx) then return end
    local list = Buildings(frame)
    G.list = list
    local best, bv, bk, bs
    local top = 0
    -- (one candidate per 200-elmo cell: guns stand in groups)
    local seen = {}
    W.Each(hx, hz, 1e4, function(e, d)
        if e.kind ~= "static" or d < C.AWAY then return end
        local cell = floor(e.x / 200) * 4096 + floor(e.z / 200)
        if seen[cell] then return end
        seen[cell] = true
        local l = max(1, Dist(e.x, e.z, fx, fz))
        local ux, uz = (fx - e.x) / l, (fz - e.z) / l
        local w = 1
        for i = 0, #C.AHEAD do
            local a = i == 0 and -C.BEHIND or C.AHEAD[i]
            local x, z = e.x + ux * a, e.z + uz * a
            local v, k = Worth(list, x, z)
            if v > top then top = v end
            if v >= C.WORTH and (not bv or v / w > bs) then
                local ok, mo, own = Ours(W, frame, x, z)
                if ok and (i < 2 or mo <= 0.5 * own and own >= 1500) then best, bv, bk, bs = { x = x, z = z, ux = ux, uz = uz }, v, k, v / w end
            end
            w = w * C.FAR_K
        end
    end)
    -- behind a strong group of ours that goes at them (game lu2n: six stood idle from 12:12, the guns' ground reached nothing any more, our army 3,000 further on)
    for _, op in pairs(W.Ops()) do
        if op.domain == "ground" and op.strike and op.phase ~= "back" and op.value >= C.ARMY_MIN then
            local l = max(1, Dist(op.x, op.z, fx, fz))
            local ux, uz = (fx - op.x) / l, (fz - op.z) / l
            local x, z = op.x - ux * C.ARMY_BACK, op.z - uz * C.ARMY_BACK
            local v, k = Worth(list, x, z)
            if v > top then top = v end
            local w = C.FAR_K ^ 3
            if v >= C.WORTH and (not bv or v / w > bs or v / w == bs and x < best.x) and Dist(x, z, hx, hz) >= C.AWAY then
                local ok, mo, own = Ours(W, frame, x, z)
                if ok and mo <= 0.5 * own then best, bv, bk, bs = { x = x, z = z, ux = ux, uz = uz }, v, k, v / w end
            end
        end
    end
    if not best and frame - (G.noF or -1e9) >= 1800 then G.noF = frame; Log(frame, "no spot: %d buildings known, %.0f at most in range of our guns' ground", #list, top) end
    local S = G.spot
    if S then
        local v = Worth(list, S.x, S.z)
        S.v = v
        if G.back then return end                                          -- (it waits for its place to be ours again)
        if v >= C.WORTH / 2 and not (best and bv * C.KEEP > v) then return end
        if v < C.WORTH / 2 and not best then Log(frame, "nothing more in range of (%.0f, %.0f)", S.x, S.z); G.spot = nil; return end
    end
    if best then
        best.v = bv
        G.spot, G.back = best, nil
        Log(frame, "spot (%.0f, %.0f) on our ground: %d buildings worth %.0f in range, %d Negotiators", best.x, best.z, bk, bv, n)
    end
end

local function Ask(frame)
    local LO = D.WG and D.WG.LabOrders
    if not LO then return end
    local ld = UnitDefNames[C.LAB]
    local lab = false
    for _, u in ipairs(ld and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), ld.id) or {}) do if not Spring.GetUnitIsBeingBuilt(u) then lab = true end end
    local S = G.spot
    local want = S and not G.back and lab and (not C.AFTER_T3 or D.WG.MetalBot and D.WG.MetalBot.shivaPhase) and (S.v or 0) >= C.WORTH and min(C.MAX, C.MIN + floor((S.v - C.WORTH) / C.PER)) or 0
    if want > n then LO.Request("siege", { picks = { C.UNIT }, n = want - n, tier = "high", budget = true, require = false }) else LO.Drop("siege") end
    if want ~= G.want then G.want = want; Log(frame, "want %d Negotiators, have %d", want, n) end
end

local function Fire(frame)
    -- hits a building needs: its health over one volley (the weapon's own numbers), spread over the launchers in range
    local ud = UnitDefNames[C.UNIT]
    local wd = ud and ud.weapons and ud.weapons[1] and WeaponDefs[ud.weapons[1].weaponDef]
    local dmg = wd and wd.damages and (wd.damages[0] or wd.damages[1]) or 500
    local on = {}
    G.fly = G.fly or {}
    for k, l in pairs(G.fly) do
        for i = #l, 1, -1 do if frame >= l[i] then table.remove(l, i) end end
        if #l == 0 or not D.EI.Records()[k] then G.fly[k] = nil else on[k] = #l end
    end
    local ids = {}
    for uid in pairs(units) do ids[#ids + 1] = uid end
    table.sort(ids)
    for _, uid in ipairs(ids) do
        local m = units[uid]
        local x, _, z = Spring.GetUnitPosition(uid)
        local t
        -- (fired since the last look: the reload clock jumped)
        local rl = Spring.GetUnitWeaponState(uid, 1, "reloadState") or 0
        if m.rl and rl > m.rl + 30 and m.t then
            local l = G.fly[m.t] or {}
            G.fly[m.t] = l; l[#l + 1] = frame + C.FLY_S * 30
            on[m.t] = (on[m.t] or 0) + 1
            G.shots = (G.shots or 0) + 1
        end
        m.rl = rl
        if x then
            local bs
            for _, b in ipairs(G.list or {}) do
                local d = Dist(b.x, b.z, x, z)
                if d <= C.RANGE * 0.98 and (G.ban[b.uid] or 0) < frame and D.EI.Records()[b.uid] then
                    local hp = Spring.GetUnitHealth(b.uid) or b.id and UnitDefs[b.id] and UnitDefs[b.id].health or 2000
                    local need = max(1, math.ceil(hp / dmg))
                    if (on[b.uid] or 0) < need then
                        local s = b.v / need * (b.uid == m.t and 1.5 or 1)
                        if not bs or s > bs then t, bs = b, s end
                    end
                end
            end
        end
        local fs = t and 2 or 0
        if m.fs ~= fs then m.fs = fs; Spring.GiveOrderToUnit(uid, CMD.FIRE_STATE or 45, { fs }, {}) if fs == 0 then G.held = (G.held or 0) + 1 end end
        if t then
            on[t.uid] = (on[t.uid] or 0) + 1
            local see = Spring.GetUnitPosition(t.uid) ~= nil and Spring.IsUnitInLos and Spring.GetUnitDefID(t.uid) ~= nil
            if m.t ~= t.uid or m.see ~= see or frame - (m.setF or -1e9) > 300 then
                if m.t ~= t.uid then m.tf = frame end
                m.t, m.see, m.setF = t.uid, see, frame
                if see then Spring.GiveOrderToUnit(uid, SET, { t.uid }, {}) else Spring.GiveOrderToUnit(uid, SET, { t.x, Gy(t.x, t.z), t.z }, {}) end
            elseif frame - m.tf > C.BAN_S * 30 then G.ban[t.uid] = frame + 3 * C.BAN_S * 30; m.t = nil end
        elseif m.t then m.t = nil; Spring.GiveOrderToUnit(uid, CANCEL, {}, {}) end
    end
end

function M.Step(frame)
    if not C or frame % 15 ~= 0 then return end
    local W = WAR.Get(D.WG)
    if not W.On() then return end
    if frame % C.LOOK == 0 then Look(W, frame); Ask(frame) end
    local S = G.spot
    if n == 0 then return end
    if S and frame % 30 == 0 then
        local ok, mo, own, st = Ours(W, frame, S.x, S.z)
        if not ok and not G.back then G.back = frame; Log(frame, "back from the spot: %.0f of theirs near, %.0f in guns that reach it, ours %.0f", mo, st, own)
        elseif ok and G.back and frame - G.back > 90 then G.back = nil
        elseif G.back and frame - G.back > 1800 then G.spot, G.back, S = nil, nil, nil end
    end
    local hx, hz = D.MM.Home()
    local gx, gz, ux, uz
    if S then
        ux, uz = S.ux, S.uz
        local b = G.back and 900 or 0
        gx, gz = S.x - ux * b, S.z - uz * b
    else                                                                    -- (no spot: behind the forward post, else halfway home)
        local fp = D.WG and D.WG.MetalBot and D.WG.MetalBot.fwdPost
        local fx, fz = D.MM.Foe()
        if not fx then return end
        local l = max(1, Dist(hx, hz, fx, fz))
        ux, uz = (fx - hx) / l, (fz - hz) / l
        if fp and frame - fp.f < 900 then gx, gz = fp.x - ux * 150, fp.z - uz * 150 else gx, gz = hx + ux * 0.3 * l, hz + uz * 0.3 * l end
    end
    local i, sx, sz, v, set = 0, 0, 0, 0, {}
    local ids = {}
    for uid in pairs(units) do ids[#ids + 1] = uid end
    table.sort(ids)
    for _, uid in ipairs(ids) do
        i = i + 1
        local k = (i % 2 == 0 and 1 or -1) * floor(i / 2) * C.SIDE
        local px, pz = gx - uz * k, gz + ux * k
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then
            sx, sz, v, set[uid] = sx + x, sz + z, v + units[uid].v, true
            if Dist(x, z, px, pz) > 60 then D.ARMY.Claim(C.PRIO, uid, { role = "SIEGE", cmd = CMD.MOVE or 10, x = px, z = pz }, frame) end
        end
    end
    if i > 0 then W.Post("siege", { owner = "siege", domain = "ground", phase = G.back and "back" or "hold", x = sx / i, z = sz / i, tx = gx, tz = gz, value = v, speed = 40, units = set }, frame) end
    if frame % 30 == 0 then Fire(frame) end
    if frame % 1800 == 0 then Log(frame, "%d Negotiators, %d shots, %d times none left to shoot at, %d buildings worth %.0f in range", n, G.shots or 0, G.held or 0, S and select(2, Worth(G.list or {}, S.x, S.z)) or 0, S and S.v or 0) end
end

return M
