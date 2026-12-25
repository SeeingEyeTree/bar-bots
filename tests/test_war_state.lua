-- tests/test_war_state.lua   (python tests/run_lua.py tests/test_war_state.lua)
-- Regressions for what broke in the user's games (2026-12-25), through bar_framework/war_state.lua:
--   1. "brutes did not know they had [Banishers] with them so they did not go in": a raid group beside another owner's units goes in on a target it
--      cannot win alone; the same units standing at a post elsewhere do not count; alone it turns away.
--   2. the go / wait / no answer for a target only winnable together with another strike force.
--   3. "the ground army did not go in when the shurikens were going in": a threat our air is on is fought, not held off.
--   4. "Most things also don't know about the static defense": our guns in reach of a point count as cover.
-- The modules run with NO global WG, as in a real game.
local S = dofile("tests/spring_stub.lua")
S.ROOT = "./"
local W = S.W
local failures, checks = 0, 0
local function check(cond, what)
    checks = checks + 1
    if not cond then failures = failures + 1; print("FAIL: " .. what) end
end
local F = "LuaUI/Widgets/bar_framework/"

local function World(war, cfg)
    W.units, W.features, W.orders, W.log, W.errors, W.widgets = {}, {}, {}, {}, {}, {}
    W.frame = 0
    WG = nil
    local E = { WG = { MetalBot = {} }, frame = 0, combat = {} }
    E.MM, E.UQ, E.EI = VFS.Include(F .. "map_model.lua"), VFS.Include(F .. "unit_query.lua"), VFS.Include(F .. "enemy_intel.lua")
    E.ARMY, E.CA = VFS.Include(F .. "army_broker.lua"), VFS.Include(F .. "click_army.lua")
    E.MM.Init(0, 0)
    E.MM.SetHome(W.start[0][1], W.start[0][2])
    E.EI.Init{ UQ = E.UQ, MM = E.MM, allyID = 0 }
    if war then E.war = VFS.Include(F .. "war_state.lua").Get(E.WG).Setup{ teamID = 0, ARMY = E.ARMY, EI = E.EI, UQ = E.UQ } end
    local c = { MAX_GROUPS = 1, FORWARD_CORE = true, FLANK_DIVE = {}, NO_FIGHT = true, ENGAGE = false, CMDR_FRESH = 0,
                TIME_DEF = { RATIO = 1.3, COMMIT_WIN = true, HOLD_LOW = false, REACT_DIST = 2000, NEAR_OTHER = 0.1, OTHER_R = 2500 } }
    for k, v in pairs(cfg or {}) do c[k] = v end
    E.CA.Init{ MM = E.MM, UQ = E.UQ, EI = E.EI, ARMY = E.ARMY, WG = E.WG, WAR = E.war, combat = E.combat, guards = {}, muster = {}, scouts = {},
               responding = {}, bombers = {}, cfg = c }
    E.hx, E.hz = W.start[0][1], W.start[0][2]
    E.fx, E.fz = E.MM.Foe()
    local ax, az = E.hx - E.fx, E.hz - E.fz
    local al = math.sqrt(ax * ax + az * az)
    E.ax, E.az = ax / al, az / al
    function E.Update(pre)
        E.frame = E.frame + 30
        W.frame = E.frame
        E.EI.Scan(E.frame)
        if pre then pre(E.frame) end
        if E.war then E.war.Step(E.frame) end
        E.ARMY.Sweep(E.frame)
        E.CA.Update(E.frame)
        W.orders = {}
    end
    function E.Spawn(name, n, x, z, team)
        local ids = {}
        for i = 1, n do
            ids[i] = S.Spawn(name, team or 0, x + (i % 5) * 30, z + math.floor(i / 5) * 30, { silent = true })
            if not team then E.combat[ids[i]] = UnitDefNames[name].id end
        end
        return ids
    end
    function E.Put(ids, d, side)
        for i, id in ipairs(ids) do
            W.units[id].x = E.fx + E.ax * d - E.az * (side or 0) + (i % 5) * 30
            W.units[id].z = E.fz + E.az * d + E.ax * (side or 0) + math.floor(i / 5) * 30
        end
    end
    function E.Turned() return #S.Log("turns away") + #S.Log("TURN") end
    return E
end

-- 1. Brutes and their support.  allies = "with" (escort role beside them) | "post" (beside them, but a home post is their order) | nil
local function Brutes(war, allies)
    local E = World(war)
    E.Spawn("cornanotc", 1, E.fx, E.fz, 1)
    E.Update()
    local sx, sz = E.CA.StagePoint()
    local b = E.Spawn("corraid", 10, sx, sz)
    for _ = 1, 4 do E.Update() end
    check(#E.CA.Groups() == 1, "the Brutes are a group")
    E.Put(b, 1500)
    E.Spawn("corllt", 30, E.fx, E.fz, 1)
    local t = {}
    if allies then
        for i = 1, 6 do t[i] = S.Spawn("correap", 0, 0, 0, { silent = true }) end
        E.Put(t, 1650)
    end
    local at, own, seen = 0, nil, nil
    for _ = 1, 6 do
        E.Update(function(f)
            for _, id in ipairs(t) do
                E.ARMY.Claim(E.ARMY.PRIO.LINE, id, { role = allies == "with" and "SUP_STOP" or "LINE", cmd = 10,
                    x = allies == "with" and W.units[id].x or E.hx, z = allies == "with" and W.units[id].z or E.hz }, f)
            end
        end)
        local g = E.CA.Groups()[1]
        if g and g.target then at = at + 1 end
        own = g and g.coreValue or own
        seen = g and g.warSeen and g.warSeen.near or seen
    end
    return at, #S.Log("turn"), own, seen, E
end
local at0, turn0, own0 = Brutes(true, nil)
local at1, turn1, own1, seen1 = Brutes(true, "with")
local at2, turn2, own2, seen2 = Brutes(true, "post")
local at3, turn3 = Brutes(false, "with")
print(string.format("Brutes: alone target %d/6 turned %d | with support %d/6 turned %d (own %.0f + beside %.0f) | support on a post: turned %d (beside %.0f) | WAR off with support: turned %d",
    at0, turn0, at1, turn1, own1 or 0, seen1 or 0, turn2, seen2 or 0, turn3))
check(turn0 > 0, "alone: the Brutes turn away from the guarded target")
check(turn1 == 0 and at1 == 6, "with their support beside them: they go in")
check((seen1 or 0) > 3000, "the support's value is seen")
check(turn2 > 0 and (seen2 or 0) == 0, "units beside them on their way to a post elsewhere do not count")
check(turn3 > 0, "WAR off (documents the break): they turn away with the support beside them")

-- 2. joint: the board, no click_army needed
do
    local E = World(true)
    local w = E.war
    E.war.Step(30)
    w.Post("a", { owner = "x", strike = true, phase = "go", x = 0, z = 0, tx = 1000, tz = 0, value = 1000, speed = 100 }, 30)
    local v1 = w.Decide(30, { key = "b", x = 900, z = 0, tx = 1000, tz = 0, eta = 1, value = 1000, def = 1300, ratio = 1.3 })
    check(v1 == "go", "a strike arriving within JOIN_S counts: go")
    w.Post("a", { owner = "x", strike = true, phase = "go", x = -9000, z = 0, tx = 1000, tz = 0, value = 1000, speed = 100 }, 30)
    local v2 = w.Decide(30, { key = "b", x = 900, z = 0, tx = 1000, tz = 0, eta = 1, value = 1000, def = 1300, ratio = 1.3 })
    check(v2 == "wait", "committed but far: wait for it")
    w.Post("a", { owner = "x", strike = true, phase = "back", x = 0, z = 0, tx = 1000, tz = 0, value = 1000, speed = 100 }, 30)
    check(w.Decide(30, { key = "b", x = 900, z = 0, tx = 1000, tz = 0, value = 1000, def = 1300, ratio = 1.3 }) == "no", "it pulls back: no")
    w.Step(300)
    check(next(w.Ops()) == nil, "an operation nobody refreshes expires")
end

-- 3. ground with the air
do
    local DA = VFS.Include(F .. "defence/army.lua")
    local t = { x = 0, z = 0, dEco = 1e4, speed = 0, closing = 0, pushD = 0 }
    local d = { { x = 2000, z = 0 } }
    check(DA.Mode(t, d, DA.CFG) == "line", "no air: the ground holds its line")
    t.airIn = true
    check(DA.Mode(t, d, DA.CFG) == "fight", "our air is on the threat: the ground goes in")
    t.fortV = 1000
    check(DA.Mode(t, d, DA.CFG) ~= "fight", "... but never into enemy static")
end

-- 4. static
do
    local E = World(true)
    S.Spawn("corllt", 0, 3000, 3000, { silent = true })
    S.Spawn("corrl", 0, 3000, 3000, { silent = true })
    E.war.Step(30)
    check(E.war.StaticCover(3300, 3000) == 170 and E.war.StaticCover(5000, 3000) == 0, "a gun counts where it reaches (metal x STATIC_K), AA does not")
    E.war.Post("static:1", { owner = "defence_interrupts", domain = "static", phase = "form", x = 5000, z = 3000, value = 500 }, 30)
    local _, coming = E.war.StaticCover(5000, 3000)
    check(coming == 500, "a gun going up is known before it stands")
end

for _, e in ipairs(W.errors) do print("ERROR " .. tostring(e)); failures = failures + 1 end
print(string.format("%d checks, %d failures", checks, failures))
if failures > 0 then os.exit(1) end
