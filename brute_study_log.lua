-- brute_study_log.lua -- replay analysis widget (2026-12-16, user: "Check 1 game the bot won and how the brutes were used, one game it lost.
-- Just focus on the brute control ... that gives a good way to see how wrecks might pile up and the pathing problem").  Loaded by
-- `replay_logs.py <demo> --out <dir> --log-teams "" --extra brute_study_log.lua` (a full-view spectator: both teams).  Rows ([BS]):
--   [BS] A f team n mv stuck fire inr idle nb wr spread core gx gz fwd     every PERIOD frames.  team 0: its Brutes / Levelers (HEAVY);
--        team 1: every armed mobile ground unit (the comparison).  n alive; shares of samples: moving (> 12 elmo/s), stuck (a move-type order,
--        < 30 elmos in the last 6 s, > 150 from the order's goal), firing (weapon 1 reloading), enemy in range (weapon range), idle (no
--        order, not firing, no enemy in range); nb = mean friendly units within 100; wr = mean wrecks within 90; spread = mean distance to
--        the group centre; core = share within 600 of the centre; gx gz = centre; fwd = its forward share (0 own start, 1 enemy start)
--   [BS] S f team x z wr nb cmd dist                                     a unit that became stuck (once per episode): wrecks within 90,
--        friends within 100, its order id and the distance left to the order's goal
--   [BS] F f team inrange firing notgt blocked aim aim_far              (2026-12-17) units with an enemy in range: how many fire, and why the
--        rest do not (no target / blocked / aiming; aim_far = aiming at a set target that is out of their range)
--   [BS] W f m n                                                          wreck metal / count within 900 of team 0's heavy-unit centre
--   [BS] K f team cx cz n_in350 n_in600 med_d                             (2026-12-17) every PERIOD: team 1's commander position and how many of
--        team 0's heavy units are within 350 / 600 of it, their median distance (the contest's commander override: are they in range?)
-- Sample cost: every PERIOD frames, per tracked unit, two cylinder queries; fine for a replay (not for a bot).
function widget:GetInfo()
    return { name = "MetalBot Brute Study Log", desc = "replay analysis: Brute use, wrecks, stuck units", author = "MetalBot",
             date = "2026", license = "GNU GPL v3", layer = 0, enabled = true }
end

local PERIOD = 60          -- 2 s
local HEAVY = { corraid = true, corlevlr = true }
local heavyDef, armedDef, rangeOf = {}, {}, {}
local track = {}           -- uid -> { hist = { {f, x, z}, ... }, stuck = bool }
local starts = {}
local MOVE_CMDS = { [CMD.MOVE] = true, [CMD.FIGHT] = true, [CMD.ATTACK] = true, [CMD.PATROL] = true }
local function Echo(s) Spring.Echo("[BS] " .. s) end

function widget:Initialize()
    for id, d in pairs(UnitDefs) do
        local armed = d.weapons and #d.weapons > 0 and (d.speed or 0) > 0 and not d.isBuilder and not d.canFly
        if armed then armedDef[id] = true end
        if HEAVY[d.name] then heavyDef[id] = true end
        local r = 0
        for _, w in ipairs(d.weapons or {}) do
            local wd = w.weaponDef and WeaponDefs[w.weaponDef]
            if wd and (wd.range or 0) > r then r = wd.range end
        end
        rangeOf[id] = r
    end
end

local function Starts()
    if starts[0] and starts[1] then return true end
    for t = 0, 1 do
        local x, _, z = Spring.GetTeamStartPosition(t)
        if x and x > 0 then starts[t] = { x = x, z = z } end
    end
    return starts[0] ~= nil and starts[1] ~= nil
end
local function Fwd(team, x, z)
    if not Starts() then return 0 end
    local a, b = starts[team], starts[1 - team]
    local dx, dz = b.x - a.x, b.z - a.z
    local L2 = dx * dx + dz * dz
    if L2 <= 0 then return 0 end
    return ((x - a.x) * dx + (z - a.z) * dz) / L2
end

local function WrecksNear(x, z, r)
    local n = 0
    for _, fid in ipairs(Spring.GetFeaturesInCylinder(x, z, r) or {}) do
        local fd = FeatureDefs[Spring.GetFeatureDefID(fid) or -1]
        if fd and fd.name and fd.name:find("_dead") then n = n + 1 end
    end
    return n
end

function widget:UnitDestroyed(uid) track[uid] = nil end

function widget:GameFrame(f)
    if f % PERIOD ~= 0 then return end
    local heavyCentre
    for team = 0, 1 do
        local list = {}
        for _, uid in ipairs(Spring.GetTeamUnits(team) or {}) do
            local d = Spring.GetUnitDefID(uid)
            if d and ((team == 0 and heavyDef[d]) or (team == 1 and armedDef[d])) and not Spring.GetUnitIsBeingBuilt(uid) then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then list[#list + 1] = { uid = uid, d = d, x = x, z = z } end
            end
        end
        local n = #list
        if n > 0 then
            local gx, gz = 0, 0
            for _, u in ipairs(list) do gx, gz = gx + u.x, gz + u.z end
            gx, gz = gx / n, gz / n
            if team == 0 then heavyCentre = { gx, gz } end
            local mv, stuck, fire, inr, idle, nb, wr, spread, core = 0, 0, 0, 0, 0, 0, 0, 0, 0
            local notgtN, blockN, aimN, aimFarN = 0, 0, 0, 0
            for _, u in ipairs(list) do
                local t = track[u.uid] or { hist = {} }
                track[u.uid] = t
                local h = t.hist
                h[#h + 1] = { f, u.x, u.z }
                while #h > 0 and f - h[1][1] > 180 do table.remove(h, 1) end
                local vx, vz, sp = 0, 0, 0
                if #h >= 2 then
                    local p = h[#h - 1]
                    sp = math.sqrt((u.x - p[2]) ^ 2 + (u.z - p[3]) ^ 2) / ((f - p[1]) / 30)
                end
                if sp > 12 then mv = mv + 1 end
                local q = Spring.GetUnitCommands(u.uid, 1)
                local c = q and q[1]
                local isStuck = false
                if c and MOVE_CMDS[c.id] and #h >= 3 and f - h[1][1] >= 150 then
                    local moved = math.sqrt((u.x - h[1][2]) ^ 2 + (u.z - h[1][3]) ^ 2)
                    local gxx, gzz = c.params and c.params[1], c.params and c.params[3]
                    local left = (gxx and gzz and #c.params >= 3) and math.sqrt((u.x - gxx) ^ 2 + (u.z - gzz) ^ 2) or 0
                    if moved < 30 and left > 150 then
                        isStuck = true
                        if not t.stuck then
                            Echo(string.format("S %d %d %.0f %.0f %d %d %d %.0f", f, team, u.x, u.z, WrecksNear(u.x, u.z, 90),
                                math.max(0, #(Spring.GetUnitsInCylinder(u.x, u.z, 100, team) or {}) - 1), c.id, left))
                        end
                    end
                end
                t.stuck = isStuck
                if isStuck then stuck = stuck + 1 end
                local rf = Spring.GetUnitWeaponState(u.uid, 1, "reloadFrame")
                local firing = rf and rf > f
                if firing then fire = fire + 1 end
                local e = (rangeOf[u.d] or 0) > 0 and Spring.GetUnitNearestEnemy(u.uid, rangeOf[u.d], false)
                if e then
                    inr = inr + 1
                    -- (2026-12-17, aiming study) not firing with an enemy in range: no target / line of fire blocked / aiming (a target, a clear
                    -- shot, not reloading) -- and whether that target is out of range (a set target that wandered off)
                    if not firing then
                        local okT, tt, _, tgt = pcall(Spring.GetUnitWeaponTarget, u.uid, 1)
                        if not okT or not tt or tt == 0 then notgtN = notgtN + 1
                        else
                            local okF, free = true, true
                            if tt == 1 then okF, free = pcall(Spring.GetUnitWeaponHaveFreeLineOfFire, u.uid, 1, tgt) end
                            if okF and free == false then blockN = blockN + 1
                            else
                                aimN = aimN + 1
                                if tt == 1 and tgt then
                                    local gx2, _, gz2 = Spring.GetUnitPosition(tgt)
                                    if gx2 and math.sqrt((gx2 - u.x) ^ 2 + (gz2 - u.z) ^ 2) > (rangeOf[u.d] or 0) then aimFarN = aimFarN + 1 end
                                end
                            end
                        end
                    end
                end
                if not c and not firing and not e then idle = idle + 1 end
                nb = nb + math.max(0, #(Spring.GetUnitsInCylinder(u.x, u.z, 100, team) or {}) - 1)
                wr = wr + WrecksNear(u.x, u.z, 90)
                local dc = math.sqrt((u.x - gx) ^ 2 + (u.z - gz) ^ 2)
                spread = spread + dc
                if dc <= 600 then core = core + 1 end
            end
            Echo(string.format("A %d %d %d %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.0f %.2f %.0f %.0f %.2f", f, team, n, mv / n, stuck / n, fire / n,
                inr / n, idle / n, nb / n, wr / n, spread / n, core / n, gx, gz, Fwd(team, gx, gz)))
            if inr > 0 then Echo(string.format("F %d %d %d %d %d %d %d %d", f, team, inr, fire, notgtN, blockN, aimN, aimFarN)) end
        end
    end
    for _, cu in ipairs(Spring.GetTeamUnits(1) or {}) do
        local cd = UnitDefs[Spring.GetUnitDefID(cu) or -1]
        if cd and cd.customParams and cd.customParams.iscommander then
            local kx, _, kz = Spring.GetUnitPosition(cu)
            if kx then
                local ds, n350, n600 = {}, 0, 0
                for _, uid in ipairs(Spring.GetTeamUnits(0) or {}) do
                    if heavyDef[Spring.GetUnitDefID(uid) or -1] then
                        local x, _, z = Spring.GetUnitPosition(uid)
                        if x then
                            local d = math.sqrt((x - kx) ^ 2 + (z - kz) ^ 2)
                            ds[#ds + 1] = d
                            if d <= 350 then n350 = n350 + 1 end
                            if d <= 600 then n600 = n600 + 1 end
                        end
                    end
                end
                table.sort(ds)
                if n600 > 0 then Echo(string.format("K %d 1 %.0f %.0f %d %d %.0f", f, kx, kz, n350, n600, ds[math.ceil(#ds / 2)] or -1)) end
            end
        end
    end
    if heavyCentre and f % 900 == 0 then
        local m, k = 0, 0
        for _, fid in ipairs(Spring.GetFeaturesInCylinder(heavyCentre[1], heavyCentre[2], 900) or {}) do
            local fd = FeatureDefs[Spring.GetFeatureDefID(fid) or -1]
            if fd and fd.name and fd.name:find("_dead") then k = k + 1; m = m + (Spring.GetFeatureResources(fid) or 0) end
        end
        Echo(string.format("W %d %.0f %d", f, m, k))
    end
end
