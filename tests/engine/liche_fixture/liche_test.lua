-- tests/engine/liche_fixture/liche_test.lua -- how a Liche (armliche) answers different orders (run by tests/engine/liche_test.py; user
-- 2026-12-11: "Do a quick test in a sim just to see how the Liches respond to different move commands ... you need them to be dropping bombs
-- every ~12 seconds maximum").  Loaded for both teams by single_client.py; only team 0 acts (the host has cheats on).
-- Five scenarios, each one Liche (team 0) and its own 3 x 3 cluster of enemy solars (team 1, 350 apart), the Liche starting 1500 off:
--   A chain   ATTACK the nearest target; the moment it fires, ATTACK the next nearest
--   B queue   all 9 ATTACKs shift-queued at once (nearest-first chain)
--   C area    one AREA_ATTACK over the cluster
--   D away    ATTACK; on firing MOVE 1500 straight on; reloaded -> ATTACK the next (the bot's way, 2026-12-11)
--   E fight   one FIGHT order onto the cluster centre
-- Rows: [LT] fire <s> t=<s> gap=<s> d=<dist to nearest target> hp=..   [LT] path <s> t=<s> x z speed   [LT] summary <s> drops=<n> mean_gap=<s>
function widget:GetInfo()
    return { name = "Liche Test", desc = "Liche order drill", layer = 0, enabled = true }
end

local TEAM, FOE = 0, 1
local SPAWN_F, GO_F, END_F = 60, 420, 420 + 150 * 30
local SPAWNS
local SC = {
    { key = "A", x = 2500, z = 2500 }, { key = "B", x = 2500, z = 7500 }, { key = "C", x = 7000, z = 2500 },
    { key = "D", x = 7000, z = 7500 }, { key = "E", x = 4800, z = 5000 },
    -- F / G: 6 targets in a row 900 apart (the next is reached before the bomb is back: an overshoot unless the Liche slows down)
    { key = "F", x = 9500, z = 2000, row = true }, { key = "G", x = 9500, z = 8000, row = true }, { key = "H", x = 9500, z = 5000, row = true },
    -- I / J: 4 targets in a row 2200 apart (it arrives ~1-2 s before the bomb is back): I plain, J one STOP + 0.5 s + ATTACK when 0.5-3 s early
    { key = "I", x = 5000, z = 10500, row = true, gap = 2200, n = 4 }, { key = "J", x = 5000, z = 11500, row = true, gap = 2200, n = 4 },
}
local mine = Spring.GetMyTeamID() == TEAM
local L = {}       -- key -> { uid, fires = {}, lastReload, away, x, z }
local D_L

local function Echo(fmt, ...) Spring.Echo(string.format("[LT] " .. fmt, ...)) end
local function Give(name, team, x, z) Spring.SendCommands(string.format("give 1 %s %d @%d,%d,%d", name, team, x, Spring.GetGroundHeight(x, z) or 0, z)) end
local function D2(ax, az, bx, bz) return (ax - bx) ^ 2 + (az - bz) ^ 2 end

local function Targets(s)
    local out = {}
    for _, u in ipairs(Spring.GetAllUnits() or {}) do
        if Spring.GetUnitTeam(u) == FOE then
            local x, _, z = Spring.GetUnitPosition(u)
            local inside = s.row and (math.abs(z - s.z) < 400 and x > s.x - 2000 and x < s.x - 1800 + (s.n or 6) * (s.gap or 900)) or (not s.row and x and D2(x, z, s.x, s.z) < 700 * 700)
            if x and inside then out[#out + 1] = { u = u, x = x, z = z } end
        end
    end
    return out
end
local function Nearest(s, x, z, skip)
    local best, bd
    for _, t in ipairs(Targets(s)) do
        if t.u ~= skip then local d = D2(x, z, t.x, t.z); if not bd or d < bd then best, bd = t, d end end
    end
    return best, bd and math.sqrt(bd)
end

function widget:GameFrame(f)
    if not mine then return end
    -- one /give every 3 frames (50 in one frame: most were dropped, 2026-12-11)
    if f == SPAWN_F - 10 then Spring.SendCommands("globallos") end      -- every target in sight (the drill is about flying, not finding)
    if f >= SPAWN_F and f < SPAWN_F + 3 * 110 and (f - SPAWN_F) % 3 == 0 then
        local k = (f - SPAWN_F) / 3 + 1
        SPAWNS = SPAWNS or (function()
            local list = {}
            for _, s in ipairs(SC) do
                if s.row then
                    for i = 0, (s.n or 6) - 1 do list[#list + 1] = { "corsolar", FOE, s.x - 1800 + i * (s.gap or 900), s.z + ((i % 2) * 2 - 1) * 250 } end
                    list[#list + 1] = { "armliche", TEAM, s.x - 1800 - 1500, s.z }
                else
                    for i = -1, 1 do for kk = -1, 1 do list[#list + 1] = { "corsolar", FOE, s.x + i * 350, s.z + kk * 350 } end end
                    list[#list + 1] = { "armliche", TEAM, s.x - 1500, s.z }
                end
            end
            return list
        end)()
        local g = SPAWNS[k]
        if g then Give(g[1], g[2], g[3], g[4]) end
        return
    end
    if f == GO_F - 1 then
        for _, s in ipairs(SC) do Echo("cluster %s: %d targets", s.key, #Targets(s)) end
    end
    if f == GO_F then
        D_L = UnitDefNames.armliche.id
        for _, u in ipairs(Spring.GetTeamUnits(TEAM) or {}) do
            if Spring.GetUnitDefID(u) == D_L then
                local x, _, z = Spring.GetUnitPosition(u)
                for _, s in ipairs(SC) do
                    local sx = s.row and (s.x - 1800 - 1500) or (s.x - 1500)
                    if D2(x, z, sx, s.z) < 400 * 400 then L[s.key] = { uid = u, s = s, fires = {}, lastReload = 0 } end
                end
            end
        end
        for key, l in pairs(L) do
            local s, u = l.s, l.uid
            if key == "A" or key == "D" or s.row then
                local t = Nearest(s, s.x - 1500, s.z); if t then Spring.GiveOrderToUnit(u, CMD.ATTACK, { t.u }, {}); l.tgt = t.u end
            elseif key == "B" then
                local px, pz, left, opts = s.x - 1500, s.z, Targets(s), {}
                while #left > 0 do
                    local bi, bd
                    for i, t in ipairs(left) do local d = D2(px, pz, t.x, t.z); if not bd or d < bd then bi, bd = i, d end end
                    local t = table.remove(left, bi)
                    Spring.GiveOrderToUnit(u, CMD.ATTACK, { t.u }, opts); opts = { "shift" }; px, pz = t.x, t.z
                end
            elseif key == "C" then
                Spring.GiveOrderToUnit(u, CMD.AREA_ATTACK, { s.x, Spring.GetGroundHeight(s.x, s.z), s.z, 600 }, {})
            elseif key == "E" then
                Spring.GiveOrderToUnit(u, CMD.FIGHT, { s.x, Spring.GetGroundHeight(s.x, s.z), s.z }, {})
            end
        end
        Echo("orders given")
        return
    end
    if f < GO_F or f > END_F + 1 then return end
    for key, l in pairs(L) do
        local u = l.uid
        if Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) then
            local x, _, z = Spring.GetUnitPosition(u)
            local reload = Spring.GetUnitWeaponState(u, 1, "reloadState") or 0
            if reload > l.lastReload + 30 then                     -- fired
                local t, d = Nearest(l.s, x, z)
                local gap = #l.fires > 0 and (f - l.fires[#l.fires]) / 30 or (f - GO_F) / 30
                l.fires[#l.fires + 1] = f
                local hp, mhp = Spring.GetUnitHealth(u)
                local vx2, _, vz2 = Spring.GetUnitVelocity(u)
                Echo("fire %s t=%.1f gap=%.1f d=%.0f targets_left=%d hp=%.0f%% speed=%.0f", key, (f - GO_F) / 30, gap, d or -1, #Targets(l.s),
                    hp / mhp * 100, math.sqrt(vx2 * vx2 + vz2 * vz2) * 30)
                l.firedF = f
                if l.s.row then
                    local nt, best
                    for _, t in ipairs(Targets(l.s)) do
                        if t.u ~= l.tgt and t.x > x - 100 and (not best or t.x < best) then nt, best = t, t.x end
                    end
                    if nt then Spring.GiveOrderToUnit(u, CMD.ATTACK, { nt.u }, {}); l.tgt = nt.u end
                    l.stopped, l.dog, l.nStop = nil, nil, 0
                elseif key == "A" then
                    local nt = Nearest(l.s, x, z, l.tgt)
                    if nt then Spring.GiveOrderToUnit(u, CMD.ATTACK, { nt.u }, {}); l.tgt = nt.u end
                elseif key == "D" then
                    local vx, _, vz = Spring.GetUnitVelocity(u)
                    local vl = math.max(0.01, math.sqrt(vx * vx + vz * vz))
                    Spring.GiveOrderToUnit(u, CMD.MOVE, { x + vx / vl * 1500, 0, z + vz / vl * 1500 }, {})
                    l.away = true
                end
            end
            l.lastReload = reload
            if key == "D" and l.away and reload <= f then
                l.away = false
                local nt = Nearest(l.s, x, z); if nt then Spring.GiveOrderToUnit(u, CMD.ATTACK, { nt.u }, {}); l.tgt = nt.u end
            end
            -- G: arriving before the bomb is back -> one quick STOP (it bleeds speed), then the ATTACK again (user 2026-12-11: "a stop command
            -- and then a move to lose speed but still keep moving")
            if (key == "G" or key == "J") and l.tgt and reload > f and (not l.stopF or f - l.stopF > 30) and (l.nStop or 0) < 3 then
                local tx, _, tz = Spring.GetUnitPosition(l.tgt)
                if tx then
                    local vx, _, vz = Spring.GetUnitVelocity(u)
                    local sp = math.max(0.1, math.sqrt(vx * vx + vz * vz))      -- elmos a frame
                    local arrive = math.max(0, math.sqrt(D2(x, z, tx, tz)) - 250) / sp   -- frames to firing range
                    local early = (reload - f) - arrive
                    if early > 15 and (key == "G" or early <= 90) then
                        Spring.GiveOrderToUnit(u, CMD.STOP, {}, {})      -- (the ATTACK follows 0.5 s later, below)
                        l.stopF, l.stopped = f, true
                        l.nStop = (l.nStop or 0) + 1
                        l.stops = (l.stops or 0) + 1
                    end
                end
            end
            -- G: 0.5 s after the STOP, the ATTACK again (user 2026-12-11: "stop then wait 0.5 seconds then attack or move")
            if (key == "G" or key == "J") and l.stopF and f == l.stopF + 15 and l.tgt then
                Spring.GiveOrderToUnit(u, CMD.ATTACK, { l.tgt }, {})
            end
            -- H: arriving early -> a waypoint off to the side, so the path to firing range is about speed x the reload left; then the ATTACK
            if key == "H" and l.tgt and reload > f then
                local tx, _, tz = Spring.GetUnitPosition(l.tgt)
                if tx and not l.dog then
                    local Dd = math.sqrt(D2(x, z, tx, tz))
                    local sp = 285 / 30                                         -- elmos a frame at cruise
                    local need = (reload - f) * sp + 250                          -- path length that fits the reload (it fires at 250)
                    if need > Dd + 150 then
                        local half = Dd / 2
                        local w = math.sqrt(math.max(0, (need / 2) ^ 2 - half * half))
                        local ux, uz = (tx - x) / Dd, (tz - z) / Dd
                        local side = ((l.sideN or 0) % 2 == 0) and 1 or -1
                        l.sideN = (l.sideN or 0) + 1
                        l.dog = { x = x + ux * half - uz * w * side, z = z + uz * half + ux * w * side }
                        Spring.GiveOrderToUnit(u, CMD.MOVE, { l.dog.x, 0, l.dog.z }, {})
                        Spring.GiveOrderToUnit(u, CMD.ATTACK, { l.tgt }, { "shift" })
                        l.stops = (l.stops or 0) + 1
                    else
                        l.dog = { x = tx, z = tz }
                    end
                end
            end
            if key == "A" and Spring.GetUnitCommands(u, 1) and #Spring.GetUnitCommands(u, 1) == 0 then
                local nt = Nearest(l.s, x, z); if nt then Spring.GiveOrderToUnit(u, CMD.ATTACK, { nt.u }, {}); l.tgt = nt.u end
            end
            if (f - GO_F) % 30 == 0 then
                local vx, _, vz = Spring.GetUnitVelocity(u)
                local _, cd = Nearest(l.s, x, z)
                Echo("path %s t=%d x=%.0f z=%.0f speed=%.0f d_target=%.0f", key, (f - GO_F) / 30, x, z, math.sqrt(vx * vx + vz * vz) * 30, cd or -1)
            end
        end
    end
    if f == END_F then
        for _, s in ipairs(SC) do
            local l = L[s.key]
            local n = l and #l.fires or 0
            local mean = n > 1 and (l.fires[n] - l.fires[1]) / 30 / (n - 1) or -1
            Echo("summary %s drops=%d first=%.1f mean_gap=%.1f targets_left=%d stops=%d", s.key, n, n > 0 and (l.fires[1] - GO_F) / 30 or -1, mean,
                #Targets(s), l and l.stops or 0)
        end
        Echo("DONE")
    end
end
