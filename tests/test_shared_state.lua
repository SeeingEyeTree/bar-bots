-- tests/test_shared_state.lua     python tests/run_lua.py tests/test_shared_state.lua
-- Regression test for what the user saw in real games (2026-12-25): "brutes did not know they had [banishers] with them so they did not go in", the
-- ground army "did not go in when the shurikens were going in", and "most things don't know about the static defense that the forward cons make".
-- CORE_v5's own CLICK_ARMY config, the real click_army / enemy_intel / army_broker, and WG.Shared (shared_state.lua) off and on: one group of
-- Brutes near an enemy nano whose defenders outweigh the Brutes alone.
local S = dofile("tests/spring_stub.lua")
S.ROOT = "./"
local W = S.W
local FW = "LuaUI/Widgets/bar_framework/"
local failures = 0
local function check(cond, what) if not cond then failures = failures + 1; print("FAIL: " .. what) end end
local function Dist(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

-- CORE_v5's unit_runtime options, read from its controller
local K
do
    local real = VFS.Include
    VFS.Include = function(p, ...)
        if p:find("unit_runtime") then return { Install = function(_, _, k) K = k end } end
        return real(p, ...)
    end
    widget = {}
    dofile("bots/fmp/candidates/CORE_v5/unit_controller.lua")
    VFS.Include = real
end
check(K and K.CLICK_ARMY and K.SHARED_STATE, "CORE_v5 has CLICK_ARMY and SHARED_STATE")

-- help: "none" | "banishers" (the group's own heavy tanks trailing behind the core) | "push" (heavier tanks of another system beside the Brutes, going at the same place) | "air" (a strike landing on the target)
-- returns true when the group still goes for the defended nano, and how many Brutes are ordered away from it
local function Scenario(on, help)
    W.units, W.features, W.orders, W.log, W.errors, W.widgets = {}, {}, {}, {}, {}, {}
    W.frame, WG = 0, nil                 -- (no global WG: a module sees none in --server single)
    local wg = {}
    local I = function(n) return VFS.Include(FW .. n .. ".lua") end
    local MM, UQ, EI, ARMY, CA, SS = I("map_model"), I("unit_query"), I("enemy_intel"), I("army_broker"), I("click_army"), I("shared_state")
    MM.Init(0, 0); MM.SetHome(W.start[0][1], W.start[0][2])
    EI.Init{ UQ = UQ, MM = MM, allyID = 0 }
    SS.Init{ UQ = UQ, ARMY = ARMY, teamID = 0, cfg = on or nil }
    local combat = {}
    CA.Init{ WG = wg, SS = SS, MM = MM, UQ = UQ, EI = EI, ARMY = ARMY, combat = combat, guards = {}, muster = {}, scouts = {}, responding = {}, bombers = {},
             cfg = VFS.Include(FW .. "bot_config.lua").Preset("click_army", "RAID", K.CLICK_ARMY) }
    local hx, hz = W.start[0][1], W.start[0][2]
    local fx, fz = MM.Foe()
    local ax, az = hx - fx, hz - fz
    local al = math.sqrt(ax * ax + az * az); ax, az = ax / al, az / al
    local tx, tz = fx + ax * 3000, fz + az * 3000                       -- the enemy's forward nano
    S.Spawn("cornanotc", 1, tx, tz, { silent = true })
    local frame = 9000
    local function Update()
        frame = frame + 30; W.frame = frame
        EI.Scan(frame); ARMY.Sweep(frame)
        if help == "push" and W.frame > 9400 then SS.Post(frame, "push:1", { kind = "push", domain = "ground", x = tx, z = tz, cx = tx + ax * 1800, cz = tz + az * 1800, v = 4900, eta = 25 }) end
        if help == "air" then SS.Post(frame, "def_air:1", { kind = "stun", domain = "air", x = tx, z = tz, v = 4000, eta = 3 }) end
        CA.Update(frame)
        for f = frame + 1, frame + 14 do CA.Step(f) end          -- (SPREAD_GROUPS: the queued groups plan between the updates, as in the game)
        local o = W.orders; W.orders = {}
        return o
    end
    Update()
    local sx, sz = CA.StagePoint()
    local brutes = {}
    for i = 1, 12 do
        local id = S.Spawn("corraid", 0, sx + (i % 4) * 50, sz + math.floor(i / 4) * 50, { silent = true })
        combat[id] = UnitDefNames.corraid.id; brutes[i] = id
    end
    for _ = 1, 12 do Update() end
    check(#CA.Groups() >= 1, "the Brutes launch")
    -- 1600 short of the nano: 12 Brutes defend it (as many as ours: alone they lose the 1.3x test); a second, bare nano stands far off to the side
    local px, pz = tx + ax * 1600, tz + az * 1600
    for i, id in ipairs(brutes) do W.units[id].x, W.units[id].z = px + (i % 4) * 50, pz + math.floor(i / 4) * 50 end
    for i = 1, 12 do S.Spawn("corraid", 1, tx + (i % 4) * 50, tz + math.floor(i / 4) * 50, { silent = true }) end
    S.Spawn("cornanotc", 1, tx + az * 6000, tz - ax * 6000, { silent = true })
    if help == "banishers" then           -- the group's own heavier tanks, 2000 behind (they kite at the edge of their range: not in the forward core)
        for i = 1, 2 do local u = W.units[brutes[13 - i]]; u.defID = UnitDefNames.correap.id; combat[brutes[13 - i]] = u.defID; u.x, u.z = px + ax * 2000 + i * 50, pz + az * 2000 end
    elseif help == "push" then
        for i = 1, 6 do S.Spawn("correap", 0, px + ax * 250 + i * 50, pz + az * 250, { silent = true }) end      -- (not in `combat`: another system's)
    end
    local last = {}
    for _ = 1, 6 do for _, o in ipairs(Update()) do last[o.id] = o end end
    local toward, away = 0, 0
    for _, id in ipairs(brutes) do
        local o, u = last[id], W.units[id]
        if o and o.params and o.params[1] and o.params[3] then
            local d = Dist(o.params[1], o.params[3], tx, tz) - Dist(u.x, u.z, tx, tz)
            if d < -50 then toward = toward + 1 elseif d > 50 then away = away + 1 end
        end
    end
    local ch = {}
    for k, n in pairs(SS.ChangedCounts()) do ch[#ch + 1] = k .. "=" .. n end
    local t = CA.Groups()[1].target
    local goes = t ~= nil and Dist(t.x, t.z, tx, tz) < 300
    print(string.format("%-9s shared %-5s: %s (%d Brutes ordered nearer, %d away); changed: %s; %d ops", help, tostring(on), goes and "GOES IN" or "turns away",
        toward, away, table.concat(ch, " "), #SS.Ops(frame)))
    for _, e in ipairs(W.errors) do check(false, tostring(e)) end
    return goes, away
end

for _, help in ipairs({ "banishers", "push", "air" }) do
    check(not Scenario(false, help), help .. ": without the shared state the Brutes turn away (documents the bug)")
    local goes, away = Scenario(true, help)
    check(goes and away == 0, help .. ": with it they go in")
end
check(not Scenario(true, "none"), "alone against as many: they still turn away")

-- ── home defence: a raid of Brutes on a wind block of ours ──────────────────────
-- towers: our LLTs at the winds (a con put them there: nobody registers them); air: Shurikens of the air squad on the raid.
-- returns the units borrowed from the army, the threat as published, and its mode
local function Defence(on, towers, air)
    W.units, W.features, W.orders, W.log, W.errors, W.widgets = {}, {}, {}, {}, {}, {}
    W.frame, WG = 9000, nil
    local wg = { MetalBot = {} }
    local I = function(n) return VFS.Include(FW .. n .. ".lua") end
    local MM, UQ, EI, ARMY, SS, TM = I("map_model"), I("unit_query"), I("enemy_intel"), I("army_broker"), I("shared_state"), I("threat_map")
    MM.Init(0, 0); MM.SetHome(W.start[0][1], W.start[0][2])
    EI.Init{ UQ = UQ, MM = MM, allyID = 0 }
    TM.Init{ MM = MM, UQ = UQ, teamID = 0, allyID = 0 }
    SS.Init{ UQ = UQ, ARMY = ARMY, teamID = 0, cfg = on or nil }
    local combat, responding = {}, {}
    local hx, hz = W.start[0][1], W.start[0][2]
    for i = 0, 15 do S.Spawn("corwin", 0, hx + (i % 4) * 60, hz + math.floor(i / 4) * 60, { silent = true }) end
    if towers then for i = 1, 6 do S.Spawn("corllt", 0, hx + 250, hz + i * 60, { silent = true }) end end
    for i = 1, 12 do
        local id = S.Spawn("corraid", 0, hx - 300 + i * 30, hz - 300, { silent = true })
        combat[id] = UnitDefNames.corraid.id
    end
    local AD = I("area_defence").New{ cfg = K.AREA_DEFENCE, label = "test", ARMY = ARMY, UQ = UQ, TM = TM, EI = EI, MM = MM, WG = wg, SS = SS, combatUnits = combat,
        musterPool = {}, responding = responding, teamID = 0, allyID = 0, homeAA = function() return 0, 0, 0 end, giveBack = function() end }
    local foes, shuri = {}, {}
    local x0, z0 = hx + 2300, hz + 300
    for i = 1, 5 do foes[i] = S.Spawn("corraid", 1, x0, z0 + i * 50, { silent = true }) end
    if air then
        for i = 1, 8 do shuri[i] = S.Spawn("corbw", 0, hx + 900, hz + i * 40, { silent = true }); AD.Offer(shuri[i], UnitDefNames.corbw.id) end
    end
    local seen, fightF, strike = nil, nil, 0
    for k = 1, 22 do
        local frame = 9000 + 30 * k
        W.frame = frame
        for _, id in ipairs(foes) do W.units[id].x = x0 - math.min(k * 60, 700) end           -- (they come to 1600 and stand there)
        for _, id in ipairs(shuri) do W.units[id].x, W.units[id].z = W.units[foes[1]].x, z0 + 100 end
        TM.ScanContacts(frame); TM.Update(frame); EI.Scan(frame); ARMY.Sweep(frame); AD.Step(frame); AD.Publish(frame, wg.MetalBot)
        local d = wg.MetalBot.defence
        if d and d.list[1] then seen = d.list[1] end
        strike = math.max(strike, (SS.OpsAt(frame, W.units[foes[1]].x, z0, 600, { domain = "air" })))
        for _, g in ipairs(AD.FightGroups()) do if g then fightF = fightF or k end end
    end
    for _, e in ipairs(W.errors) do check(false, tostring(e)) end
    local n = 0
    for _ in pairs(responding) do n = n + 1 end
    print(string.format("defence   shared %-5s towers %-5s air %-5s: borrowed %d, need %.0f built %.0f static %.0f, air op %.0f, fights from tick %s", tostring(on), tostring(towers),
        tostring(air), n, seen and seen.need or -1, seen and seen.built or -1, seen and seen.static or 0, strike, tostring(fightF)))
    return n, seen, fightF, strike
end
local n0, s0 = Defence(false, true, false)
local n1, s1 = Defence(true, true, false)
check(s0 and s1 and n0 > 0, "the raid is seen and answered")
check(s1 and (s1.static or 0) > 0 and n1 > 0 and n1 < n0, "with towers at the winds fewer raiders are pulled home, but some still come")
local _, _, f0 = Defence(false, false, true)
local _, _, f1, v1 = Defence(true, false, true)
check(v1 > 0, "the Shurikens on the raid are a published operation")
check(f1 and (not f0 or f1 < f0), "the ground defenders go in while the Shurikens are on it")

if failures > 0 then print(failures .. " failure(s)"); os.exit(1) end
print("ok")
