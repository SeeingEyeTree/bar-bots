-- bar_framework/holders.lua  (unit_runtime HOLDERS; nil = off)
-- Mammoths that hold ground (user 2026-12-22: "mammoths are very good at holding an area but are very slow that can be mitgated by moving them with
-- skyhoke the t2 transport ... if it wants to move more than 600 elmos you want to use a transport ... The mammoth can still move towards where it wants to
-- go since the transport can pick it up while it is moving"; question #91).
--
-- Groups of up to PER, each on its own lane between our base and the enemy's (the middle, then LANE to each side).  Every 2 s a group's spot is the point
-- furthest along its lane where what the enemy has within FOE_R (seen, remembered) is worth at most RATIO x the group and our army near it -- so it goes
-- forward as far as it is allowed, and back when that changes.  No gathering: every Mammoth walks (MOVE; it fires on the move) from the moment it is made,
-- and one with more than LIFT_D to go asks air_lift.lua for a transport meanwhile (its WALK / AVOID_R / DROP_R rules).
-- O(groups x lane points x armed records) per 2 s.  [HOLD] rows.
local M = {}
M.CFG = {
    UNIT = "corsumo", PER = 3, LANE = 1500, STEP = 300, FOE_R = 1000, OUR_R = 1200, RATIO = 0.8, MIN_D = 900, SEEN_S = 60,
    LIFT_D = 600, SPREAD = 110, EVERY = 60, MOVED = 250,
}
local C, ARMY, MM, EI, LIFT, defID, cost
local units, groups = {}, {}          -- [uid] = group;  { lane, u = {}, x, z }
local LANES = { 0, 1, -1, 2, -2 }
local sqrt = math.sqrt
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Log(f, fmt, ...) Spring.Echo("[HOLD] " .. Clock(f) .. " " .. string.format(fmt, ...)) end

function M.Init(o)
    C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    ARMY, MM, EI, LIFT = o.ARMY, o.MM, o.EI, o.LIFT
    local ud = UnitDefNames and UnitDefNames[C.UNIT]
    defID, cost = ud and ud.id, ud and ud.metalCost or 2000
end
function M.Units() return units end          -- (unit_runtime: they count as our army)
function M.Owns(uid) return units[uid] ~= nil end
function M.Take(uid, d)
    if not C or d ~= defID then return false end
    local g
    for _, q in ipairs(groups) do if #q.u < C.PER then g = q; break end end
    if not g then
        local used = {}
        for _, q in ipairs(groups) do used[q.lane] = true end
        local lane = 0
        for _, l in ipairs(LANES) do if not used[l] then lane = l; break end end
        g = { lane = lane, u = {} }
        groups[#groups + 1] = g
    end
    g.u[#g.u + 1] = uid
    units[uid] = g
    ARMY.Reserve(uid, "HOLDERS")
    Log(Spring.GetGameFrame(), "%s %d joins lane %d (%d there)", C.UNIT, uid, g.lane, #g.u)
    return true
end
function M.Lost(uid)
    local g = units[uid]
    if not g then return end
    units[uid] = nil
    for i, u in ipairs(g.u) do if u == uid then table.remove(g.u, i); break end end
    if #g.u == 0 then for i, q in ipairs(groups) do if q == g then table.remove(groups, i); break end end end
    if LIFT then LIFT.Cancel(uid) end
    ARMY.Unreserve(uid)
    Log(Spring.GetGameFrame(), "%s %d lost on lane %d", C.UNIT, uid, g.lane)
end

local function Spot(g, foes, ours)
    local bx, bz = MM.Base()
    local fx, fz = MM.Foe()
    if not (bx and fx) then return end
    local L = sqrt((fx - bx) ^ 2 + (fz - bz) ^ 2)
    if L < 1 then return end
    local ux, uz = (fx - bx) / L, (fz - bz) / L
    local bestX, bestZ, bd
    for d = C.MIN_D, L, C.STEP do
        local off = g.lane * C.LANE * math.min(1, 4 * d / L, 4 * (L - d) / L)       -- (the lanes meet at both bases)
        local x, z = MM.Clamp(bx + ux * d - uz * off, bz + uz * d + ux * off, 200)
        local e, o = 0, #g.u * cost
        for i = 1, #foes do local r = foes[i]; if (r.x - x) ^ 2 + (r.z - z) ^ 2 <= C.FOE_R ^ 2 then e = e + r.v end end
        for i = 1, #ours do local r = ours[i]; if (r.x - x) ^ 2 + (r.z - z) ^ 2 <= C.OUR_R ^ 2 then o = o + r.v end end
        if e > C.RATIO * o then break end                        -- (nothing further on: it would have to pass this)
        bestX, bestZ, bd = x, z, d
    end
    if not bestX then return bx + ux * C.MIN_D * 0.6, bz + uz * C.MIN_D * 0.6, 0, L end
    return bestX, bestZ, bd, L
end

function M.Step(frame)
    if not C or #groups == 0 or frame % C.EVERY ~= 0 or not (MM and MM.Ready()) then return end
    local foes, ours = {}, {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if not c.air and frame - (rec.frame or 0) <= (c.mobile and C.SEEN_S or 1e6) * 30 then foes[#foes + 1] = { x = rec.x, z = rec.z, v = c.value or 100 } end
    end
    for _, uid in ipairs(Spring.GetTeamUnits(Spring.GetMyTeamID()) or {}) do
        if not units[uid] then
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            if d and not d.canFly and (d.speed or 0) > 0 and #(d.weapons or {}) > 0 and (d.buildSpeed or 0) == 0 then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then ours[#ours + 1] = { x = x, z = z, v = d.metalCost or 0 } end
            end
        end
    end
    for _, g in ipairs(groups) do
        local x, z, d, L = Spot(g, foes, ours)
        if x and (not g.x or (x - g.x) ^ 2 + (z - g.z) ^ 2 > C.MOVED ^ 2) then g.x, g.z, g.new = x, z, true end
        if g.x then
            if frame - (g.logF or -1e9) >= 900 then
                g.logF = frame
                Log(frame, "lane %d: %d hold at (%.0f, %.0f), %.0f%% of the way to them", g.lane, #g.u, g.x, g.z, d and L and 100 * d / L or 0)
            end
            for i, uid in ipairs(g.u) do
                local ux, _, uz = Spring.GetUnitPosition(uid)
                local tx, tz = MM.Clamp(g.x + (i - (#g.u + 1) / 2) * C.SPREAD, g.z + (i % 2) * C.SPREAD, 150)
                if ux and not Spring.GetUnitTransporter(uid) then
                    local far = sqrt((tx - ux) ^ 2 + (tz - uz) ^ 2)
                    if LIFT then
                        if far > C.LIFT_D then LIFT.Request(uid, tx, tz, 5, "holders") elseif LIFT.Waiting(uid) then LIFT.Cancel(uid) end
                    end
                    if far > 90 and (g.new or Spring.GetUnitCommandCount(uid) == 0) then
                        Spring.GiveOrderToUnit(uid, 10, { tx, Spring.GetGroundHeight(tx, tz) or 0, tz }, {})
                    end
                elseif ux and LIFT then LIFT.Request(uid, tx, tz, 5, "holders") end          -- (aboard: the drop follows the spot)
            end
            g.new = nil
        end
    end
end
return M
