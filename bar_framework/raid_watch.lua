-- bar_framework/raid_watch.lua -- an air scout that looks for the raids that come round our army (unit_runtime RAID_WATCH; false = off).
-- 2026-12-25, question #277.  The user's Finch in game C (7:30-9:00) looked where raiders might be coming from, and every group was met before it got
-- home ("This is very good").  Our scout waves look at the enemy BASE; nothing looked at the ground beside the army.
--   LOST    first, raiders we saw and lost (flank_guard's tracks): fly to where they should be now, the one nearest our base first.
--   FLANKS  else the points on both sides of the way between the bases, by how long nobody has seen them; what is near our base counts more.
--   SAFE    never to a point where enemy AA or fighters are known (AIR_V), and off when one comes within RUN_R.
-- N scouts, ordered from the labs as "watch:air" from FROM on.  One op ("raidwatch") on the shared board.  O(points + tracks) twice a second.  [RW] rows.
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")
local WAR = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
local M = {}
M.CFG = { N = 1, FROM = 4 * 60 * 30, MIN_INC = 50, TIER = "high", ALONG = { 0.15, 0.3, 0.45, 0.6 }, SIDE = { 1500, 2800, 4200 }, LOST_S = 2, STALE_S = 20, AIR_V = 60, RUN_R = 900,
          EVERY = 15, LOG_S = 60 }
local D, C = {}, M.CFG
local units, pts = {}, nil
local S = { made = 0, lost = 0, logF = 0, looks = 0, found = 0 }
local function Dist(a, b, c, d) return math.sqrt((a - c) ^ 2 + (b - d) ^ 2) end

-- deps: { MM, ARMY, EI, WG, allyID, teamID, tracks = fn(frame) -> list of { uid, x, z, age, base }, cfg }
function M.Init(deps)
    for k, v in pairs(deps) do D[k] = v end
    for k, v in pairs(type(deps.cfg) == "table" and deps.cfg or {}) do
        if C[k] == nil then Spring.Echo("[RW] option '" .. tostring(k) .. "' is not a raid_watch option (typo?)") end
        C[k] = v
    end
end
function M.Take(uid)
    local LO = D.WG and D.WG.LabOrders
    if not (LO and LO.Origin and LO.Origin(uid) == "watch:air") then return false end
    units[uid] = {}
    S.made = S.made + 1
    return true
end
function M.Owns(uid) return units[uid] ~= nil end
function M.Lost(uid, taken)                       -- taken: by the person, not dead
    if units[uid] and not taken then S.lost = S.lost + 1 end
    units[uid] = nil
end

local function Points(hx, hz, fx, fz)
    local l = math.max(1, Dist(hx, hz, fx, fz))
    local ax, az = (fx - hx) / l, (fz - hz) / l
    local out = {}
    for _, a in ipairs(C.ALONG) do
        for _, s in ipairs(C.SIDE) do
            for k = -1, 1, 2 do
                local x, z = hx + ax * a * l - az * s * k, hz + az * a * l + ax * s * k
                if x > 150 and z > 150 and x < Game.mapSizeX - 150 and z < Game.mapSizeZ - 150 then out[#out + 1] = { x = x, z = z, seen = 0, w = 1.3 - 0.6 * a } end
            end
        end
    end
    return out
end

function M.Step(frame)
    local MM = D.MM
    if frame % C.EVERY ~= 0 or not (MM and MM.Ready and MM.Ready() and D.EI) then return end
    local ud = UnitDefNames[ROLES.Get("scout_air") or ""]
    if not ud then return end
    local ids = {}
    for uid in pairs(units) do if Spring.GetUnitDefID(uid) then ids[#ids + 1] = uid else units[uid] = nil end end
    table.sort(ids)
    local W = WAR.Get(D.WG)
    if frame % 30 == 0 then
        local _, _, _, inc = Spring.GetTeamResources(D.teamID, "metal")
        S.on = S.on or frame >= C.FROM and (inc or 0) >= C.MIN_INC
        local LO = D.WG and D.WG.LabOrders
        if S.on and LO then
            LO.Request("watch:air", { picks = { ud.name }, n = math.max(0, C.N - #ids), tier = C.TIER, budget = false,
                                      require = LO.FirstLabsReady or function() return true end, free_labs = true, held_ok = true })
        end
    end
    if #ids == 0 then W.Drop("raidwatch"); return end
    local hx, hz = MM.Home()
    local fx, fz = MM.Foe()
    if not (hx and fx) then return end
    if not pts or Dist(fx, fz, S.fx, S.fz) > 600 then pts, S.fx, S.fz = Points(hx, hz, fx, fz), fx, fz end
    for _, p in ipairs(pts) do
        if Spring.IsPosInLos(p.x, Spring.GetGroundHeight(p.x, p.z) or 0, p.z, D.allyID) then p.seen = frame end
    end
    local function Danger(x, z) return D.EI.ThreatAt and D.EI.ThreatAt(frame, x, z, "air") or 0 end
    -- raiders we lost sight of
    local lost = {}
    for _, t in ipairs(D.tracks and D.tracks(frame) or {}) do if t.age >= C.LOST_S and Danger(t.x, t.z) <= C.AIR_V then lost[#lost + 1] = t end end
    table.sort(lost, function(p, q) if p.base ~= q.base then return p.base < q.base end return p.uid < q.uid end)
    local taken, set = {}, {}
    local function Free(x, z) for _, q in ipairs(taken) do if Dist(q.x, q.z, x, z) < 1200 then return false end end return true end
    local gx, gz, what
    for _, uid in ipairs(ids) do
        local u = units[uid]
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then
            set[uid] = true
            local g, why
            for _, r in ipairs(D.EI.ArmedRecords()) do           -- a fighter of theirs beside it: home
                local c = r.c
                if c.air and c.hitsAir and frame - r.frame <= 60 and Dist(r.x, r.z, x, z) <= C.RUN_R then g, why = { x = hx, z = hz }, "run"; break end
            end
            if not g then
                for _, t in ipairs(lost) do if Free(t.x, t.z) then g, why = t, "lost"; break end end
            end
            if not g then
                local bs
                for _, p in ipairs(pts) do
                    local old = (frame - p.seen) / 30
                    if old >= C.STALE_S and Free(p.x, p.z) and Danger(p.x, p.z) <= C.AIR_V then
                        local s = math.min(180, old) * p.w / (1200 + Dist(x, z, p.x, p.z)) * (u.p == p and 1.4 or 1)
                        if not bs or s > bs then g, bs, why = p, s, "flank" end
                    end
                end
                u.p = g
            end
            if not g then g, why = { x = hx + (fx - hx) * 0.2, z = hz + (fz - hz) * 0.2 }, "all seen" end
            taken[#taken + 1] = g
            if why ~= u.why then
                if why == "lost" then S.looks = S.looks + 1 end
                u.why = why
            end
            gx, gz, what = g.x, g.z, why
            local tx, tz = MM.Clamp(g.x, g.z, 100)
            D.ARMY.Claim(D.ARMY.PRIO.SCOUT, uid, { role = "RAID_WATCH", cmd = D.ARMY.CMD_MOVE, x = tx, z = tz }, frame)
        end
    end
    if gx then W.Post("raidwatch", { owner = "raid_watch", domain = "air", phase = "go", x = gx, z = gz, tx = gx, tz = gz, value = 0, units = set }, frame) end
    if frame - S.logF >= C.LOG_S * 30 then
        S.logF = frame
        local n, old = 0, 0
        for _, p in ipairs(pts) do if frame - p.seen <= 900 then n = n + 1 end end
        Spring.Echo(string.format("[RW] %d:%02d %d up (%d made, %d lost), now %s; %d of %d flank points seen in the last 30 s; %d times after raiders out of sight", math.floor(frame / 1800),
            math.floor(frame / 30) % 60, #ids, S.made, S.lost, what or "-", n, #pts, S.looks))
    end
end

return M
