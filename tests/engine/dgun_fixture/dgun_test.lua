-- tests/engine/dgun_fixture/dgun_test.lua -- Banshees killing winds beside an enemy commander that D-guns them (run by tests/engine/dgun_test.py).
-- User 2026-12-12: "They killed all the wind right over the commander with out getting dguned. You can track the dgun projectlt and have only
-- the ones that will step back only a tiny bit."  Replay study (pv2a): D-gun shots at Banshees climb from the commander (~10 elmos/frame) and
-- reach them in 10-25 frames; every MOVING Banshee was missed, the two that died were hovering with no orders.
-- Loaded for both teams by single_client.py.  Team 1 (the FOE) instance: each commander MANUALFIREs the nearest Banshee in range whenever its
-- D-gun is reloaded (as BARb does).  Team 0 instance: 3 Banshees per scenario attack the 3 winds round their commander:
--   A hover   ATTACK + shift-ATTACK on the winds (a gunship hovers over its target: the bot's way before 2026-12-12)
--   B move    SET_TARGET on the nearest wind + MOVE points round it (always moving, firing on the set target)
--   C dodge   as A, plus: a Banshee in a D-gun shot's path steps aside (the shot as a straight line p + v t, closest approach)
--   D both    as B, plus the step-aside
--   E passes  SET_TARGET on the nearest wind + straight MOVE passes 350 long across it, the direction turned ~110 degrees every pass (the
--             user's MOVEs of 300-400 at 0:53-1:02)
-- The commander fires at most every GAP frames (BARb is short of energy early: team 7 fired 4 shots in 15 s, gaps 8.4 / 3.4 / 1.7 s).
-- Rows: [DT] shot <sc> f=..  [DT] dodge <sc> ..  [DT] dead <sc> <what> big=<last hit> t=<s>  [DT] summary <sc> banshees_alive winds_dead shots hits
function widget:GetInfo()
    return { name = "Dgun Test", desc = "D-gun vs Banshees drill", layer = 0, enabled = true }
end

local TEAM, FOE = 0, 1
local SPAWN_F, GO_F, END_F = 60, 450, 450 + 75 * 30
local SC = { { key = "A", x = 2500, z = 2500 }, { key = "B", x = 2500, z = 7500 }, { key = "C", x = 7000, z = 2500 }, { key = "D", x = 7000, z = 7500 },
             { key = "E", x = 4800, z = 5000 } }
local GAP = 60
local lastShot = {}
local me = Spring.GetMyTeamID()
local SET_TARGET = (Game.CustomCommands and Game.CustomCommands.GameCMD and Game.CustomCommands.GameCMD.UNIT_SET_TARGET) or 34923
local lastHit, stat = {}, {}
local DGW = {}         -- weaponDefID -> { aoe }
local dgIndex = {}     -- commander defID -> weapon index of its D-gun

local function Echo(fmt, ...) Spring.Echo(string.format("[DT] " .. fmt, ...)) end
local function Give(name, team, x, z) Spring.SendCommands(string.format("give 1 %s %d @%d,%d,%d", name, team, x, Spring.GetGroundHeight(x, z) or 0, z)) end
local function D2(ax, az, bx, bz) return (ax - bx) ^ 2 + (az - bz) ^ 2 end
local function scOf(x, z)
    for _, s in ipairs(SC) do if D2(x, z, s.x, s.z) < 1500 * 1500 then return s end end
end

function widget:Initialize()
    for id, d in pairs(UnitDefs) do
        if d.customParams and d.customParams.iscommander then
            for wi, w in ipairs(d.weapons or {}) do
                local wd = WeaponDefs[w.weaponDef]
                if wd and (wd.manualFire or (wd.customParams and wd.customParams.manualfire)) then
                    DGW[w.weaponDef] = { aoe = wd.damageAreaOfEffect or 32 }; dgIndex[id] = wi
                end
            end
        end
    end
    for _, s in ipairs(SC) do stat[s.key] = { shots = 0, hits = 0, winds = 0, dodges = 0, lost = 0 } end
end

local SPAWNS
function widget:GameFrame(f)
    if me == TEAM and f == SPAWN_F - 10 then Spring.SendCommands("globallos") end
    if me == TEAM and f >= SPAWN_F and f < SPAWN_F + 3 * 50 and (f - SPAWN_F) % 3 == 0 then
        SPAWNS = SPAWNS or (function()
            -- (user 2026-12-12: "The limit is the d gun cost 500 e and the ai does not always have 500") a D-gun costs 500 energy: the foe's
            -- 5 commanders share ~5 x 25 (commanders) + 10 solars x 20 + 15 winds = ~350 e/s, about one shot per commander every 7 s
            local l = {}
            for k = 0, 9 do l[#l + 1] = { "corsolar", FOE, 10200 + (k % 5) * 160, 10400 + math.floor(k / 5) * 160 } end
            for _, s in ipairs(SC) do
                l[#l + 1] = { "corcom", FOE, s.x, s.z }
                l[#l + 1] = { "corwin", FOE, s.x - 90, s.z + 60 }
                l[#l + 1] = { "corwin", FOE, s.x + 90, s.z + 60 }
                l[#l + 1] = { "corwin", FOE, s.x, s.z - 100 }
                for i = 1, 3 do l[#l + 1] = { "armkam", TEAM, s.x - 900, s.z + (i - 2) * 80 } end
            end
            return l
        end)()
        local g = SPAWNS[(f - SPAWN_F) / 3 + 1]
        if g then Give(g[1], g[2], g[3], g[4]) end
        return
    end
    if f < GO_F or f > END_F + 1 then return end
    if me == FOE then
        -- every commander: D-gun the nearest Banshee in range when reloaded; otherwise stand still (no chasing)
        if f % 3 == 0 then
            for _, u in ipairs(Spring.GetTeamUnits(FOE) or {}) do
                local d = Spring.GetUnitDefID(u)
                local wi = d and dgIndex[d]
                if wi then
                    local x, _, z = Spring.GetUnitPosition(u)
                    local rs = Spring.GetUnitWeaponState(u, wi, "reloadState") or 0
                    if rs <= f and f - (lastShot[u] or -999) >= GAP then
                        local best, bd
                        for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, 260) or {}) do
                            if Spring.GetUnitTeam(e) == TEAM then
                                local ex, _, ez = Spring.GetUnitPosition(e)
                                local dd = D2(x, z, ex, ez)
                                if not bd or dd < bd then best, bd = e, dd end
                            end
                        end
                        if best then Spring.GiveOrderToUnit(u, CMD.MANUALFIRE, { best }, {}); lastShot[u] = f end
                    end
                end
            end
        end
        return
    end
    -- team 0
    if f == GO_F then
        for _, u in ipairs(Spring.GetTeamUnits(TEAM) or {}) do
            local x, _, z = Spring.GetUnitPosition(u)
            local s = scOf(x, z)
            if s then s.bs = s.bs or {}; s.bs[#s.bs + 1] = u end
        end
        for _, s in ipairs(SC) do Echo("scenario %s: %d banshees", s.key, s.bs and #s.bs or 0) end
    end
    for _, s in ipairs(SC) do
        local winds = {}
        for _, u in ipairs(Spring.GetUnitsInCylinder(s.x, s.z, 400) or {}) do
            if Spring.GetUnitTeam(u) == FOE and UnitDefs[Spring.GetUnitDefID(u)].name == "corwin" then winds[#winds + 1] = u end
        end
        s.winds = winds
        local moving = s.key == "B" or s.key == "D"
        for i, u in ipairs(s.bs or {}) do
            if Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) then
                local x, y, z = Spring.GetUnitPosition(u)
                local w = winds[1]
                if w then
                    local wx, _, wz = Spring.GetUnitPosition(w)
                    if s.key == "E" then
                        -- passes: from where it is, straight across the wind to 175 past it, then turn
                        local dx, dz = wx - x, wz - z
                        local dl = math.sqrt(dx * dx + dz * dz)
                        if f == GO_F or (s.passT and s.passT[u] and f >= s.passT[u]) or dl < 60 then
                            s.passT = s.passT or {}; s.ang = s.ang or {}
                            s.ang[u] = (s.ang[u] or (i * 2.0)) + 1.9
                            local a = s.ang[u]
                            local px, pz = wx + math.cos(a) * 175, wz + math.sin(a) * 175
                            Spring.GiveOrderToUnit(u, SET_TARGET, { w }, {})
                            Spring.GiveOrderToUnit(u, CMD.MOVE, { px, Spring.GetGroundHeight(px, pz) or 0, pz }, {})
                            local qx, qz = wx - math.cos(a) * 175, wz - math.sin(a) * 175
                            Spring.GiveOrderToUnit(u, CMD.MOVE, { qx, Spring.GetGroundHeight(qx, qz) or 0, qz }, { "shift" })
                            s.passT[u] = f + 30
                        end
                    elseif not moving then
                        if f == GO_F or (f - GO_F) % 45 == 0 then
                            local opts = {}
                            for _, t in ipairs(winds) do Spring.GiveOrderToUnit(u, CMD.ATTACK, { t }, opts); opts = { "shift" } end
                        end
                    elseif f == GO_F or (f - GO_F) % 30 == i * 7 then
                        -- always moving: set target on the wind, 3 MOVE points round it at 150, each Banshee its own phase
                        Spring.GiveOrderToUnit(u, SET_TARGET, { w }, {})
                        local a0 = (f / 30) * 1.3 + i * 2.1
                        for k = 0, 2 do
                            local a = a0 + k * 2.1
                            local px, pz = wx + math.cos(a) * 150, wz + math.sin(a) * 150
                            Spring.GiveOrderToUnit(u, CMD.MOVE, { px, Spring.GetGroundHeight(px, pz) or 0, pz }, k == 0 and {} or { "shift" })
                        end
                    end
                end
                -- step-aside (C, D): the shot as a straight line in 3D, closest approach to this Banshee
                if (s.key == "C" or s.key == "D") and f % 2 == 0 then
                    for _, pid in ipairs(Spring.GetProjectilesInRectangle(x - 500, z - 500, x + 500, z + 500) or {}) do
                        local wd = Spring.GetProjectileDefID(pid)
                        if wd and DGW[wd] and not (s.dodged and s.dodged[u .. ":" .. pid]) then
                            local px, py, pz = Spring.GetProjectilePosition(pid)
                            local vx, vy, vz = Spring.GetProjectileVelocity(pid)
                            local ux, uy, uz = Spring.GetUnitVelocity(u)
                            local rx, ry, rz = x - px, y - py, z - pz
                            local dvx, dvy, dvz = ux - vx, uy - vy, uz - vz
                            local dd = dvx * dvx + dvy * dvy + dvz * dvz
                            local t = dd > 1e-6 and -(rx * dvx + ry * dvy + rz * dvz) / dd or 0
                            if t > 0 and t < 40 then
                                local cx, cz = rx + dvx * t, rz + dvz * t
                                local cy = ry + dvy * t
                                local miss = math.sqrt(cx * cx + cy * cy + cz * cz)
                                local hitR = DGW[wd].aoe / 2 + 30 + 16
                                if miss < hitR then
                                    -- sideways in the ground plane, away from the shot's ground track
                                    local hl = math.sqrt(vx * vx + vz * vz)
                                    local nx, nz
                                    if hl > 1 then nx, nz = -vz / hl, vx / hl else
                                        local l = math.max(1, math.sqrt(rx * rx + rz * rz)); nx, nz = rx / l, rz / l end
                                    if cx * nx + cz * nz < 0 then nx, nz = -nx, -nz end
                                    local lat = math.abs(cx * nx + cz * nz)
                                    local step = math.max(40, hitR - lat + 30)
                                    local cmds = Spring.GetUnitCommands(u, 8) or {}
                                    local tx, tz = x + nx * step, z + nz * step
                                    Spring.GiveOrderToUnit(u, CMD.MOVE, { tx, Spring.GetGroundHeight(tx, tz) or 0, tz }, {})
                                    for _, c in ipairs(cmds) do Spring.GiveOrderToUnit(u, c.id, c.params or {}, { "shift" }) end
                                    s.dodged = s.dodged or {}; s.dodged[u .. ":" .. pid] = true
                                    stat[s.key].dodges = stat[s.key].dodges + 1
                                    Echo("dodge %s banshee %d shot %d miss %.0f/%.0f in %.0ff step %.0f t=%.1f", s.key, u, pid, miss, hitR, t, step, (f - GO_F) / 30)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if f % 3 == 0 then
        for _, s in ipairs(SC) do
            for _, pid in ipairs(Spring.GetProjectilesInRectangle(s.x - 600, s.z - 600, s.x + 600, s.z + 600) or {}) do
                local wd = Spring.GetProjectileDefID(pid)
                if wd and DGW[wd] then
                    s.shots = s.shots or {}
                    if not s.shots[pid] then s.shots[pid] = f; stat[s.key].shots = stat[s.key].shots + 1; Echo("shot %s %d t=%.1f", s.key, pid, (f - GO_F) / 30) end
                end
            end
        end
    end
    if f == END_F then
        for _, s in ipairs(SC) do
            local alive = 0
            for _, u in ipairs(s.bs or {}) do if Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) then alive = alive + 1 end end
            local st = stat[s.key]
            Echo("summary %s banshees_alive=%d winds_dead=%d shots=%d dgun_kills=%d dodges=%d first3_winds_t=%s", s.key, alive, st.winds, st.shots, st.hits,
                st.dodges, tostring(st.windsT))
        end
    end
end

function widget:UnitDamaged(u, d, team, dmg)
    lastHit[u] = dmg
end

function widget:UnitDestroyed(u, d, team)
    if me ~= TEAM then return end
    local x, _, z = Spring.GetUnitPosition(u)
    local s = x and scOf(x, z)
    if not s or Spring.GetGameFrame() < GO_F then return end
    local n = UnitDefs[d].name
    local st = stat[s.key]
    if n == "corwin" then
        st.winds = st.winds + 1
        if st.winds == 3 then st.windsT = string.format("%.1f", (Spring.GetGameFrame() - GO_F) / 30) end
    elseif n == "armkam" then
        st.lost = st.lost + 1
        if (lastHit[u] or 0) > 1500 then st.hits = st.hits + 1 end
    end
    Echo("dead %s %s big=%.0f t=%.1f", s.key, n, lastHit[u] or 0, (Spring.GetGameFrame() - GO_F) / 30)
end
