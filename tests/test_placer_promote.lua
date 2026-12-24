-- tests/test_placer_promote.lua     python tests/run_lua.py tests/test_placer_promote.lua
-- blueprint_placer.lua, distributed: the commander's shift-queued next building must not be abandoned when the engine starts its frame before the
-- placer's next 10-frame tick (user 2026-12-22: "build 1 mex start the next then skip to wind"; 2026-12 games: 1 opening in 4 lost a mex or a wind).
local S = dofile("tests/spring_stub.lua")
S.ROOT = "./"
local failures, checks = 0, 0
local function check(cond, what)
    checks = checks + 1
    if not cond then failures = failures + 1; print("FAIL: " .. what) end
end

local BP = VFS.Include("LuaUI/Widgets/blueprint_placer.lua")
local MEX, WIND = UnitDefNames.cormex.id, UnitDefNames.corwin.id
local bluep = { layout = { { n = "cormex", x = 0, z = 0, f = 0 }, { n = "cormex", x = 64, z = 0, f = 0 },
                           { n = "corwin", x = 0, z = 64, f = 0 }, { n = "corwin", x = 64, z = 64, f = 0 } } }
local RES = { metal = 900, metalStorage = 1000, energy = 900, energyStorage = 1000 }

-- the engine by hand: units and orders
local units, orders, defOf, posOf, building = nil, nil, {}, {}, {}
local real = { def = Spring.GetUnitDefID, pos = Spring.GetUnitPosition }
Spring.GetUnitDefID = function(u) return defOf[u] end
Spring.GetUnitPosition = function(u) local p = posOf[u]; if p then return p[1], 0, p[2] end end
Spring.GetUnitIsBeingBuilt = function(u) if building[u] then return true, building[u] end; return false, 1 end
Spring.GetUnitCommands = function() return {} end
Spring.TestBuildOrder = function() return 2 end
Spring.GiveOrderToUnit = function(u, cmd, p, o)
    local shift = type(o) == "table" and o[1] == "shift"
    orders[#orders + 1] = { cmd = cmd, shift = shift, x = p[1], z = p[3] }
end

local function Run(gap)          -- gap: frames between a building finishing and the next frame going up (the placer ticks every 10)
    orders, defOf, posOf, building = {}, {}, {}, {}
    local com = 1
    defOf[com], posOf[com] = UnitDefNames.corcom.id, { 1000, 1000 }
    local st = BP.NewDistributed(bluep, 1000, 1000, 0)
    BP.AddBuilder(st, com)
    BP.UpdateDistributed(st, 0, RES)
    local q, nxt, abandoned = st.queue, 100, 0
    local ev, f = {}, 3
    for i = 1, 4 do ev[f] = { "new", i }; ev[f + 60] = { "done", i }; f = f + 60 + gap end
    for fr = 1, f do
        local e = ev[fr]
        if e then
            local it = q[e[2]]
            if e[1] == "new" then
                nxt = nxt + 1; it.uid = nxt
                defOf[nxt], posOf[nxt], building[nxt] = it.defID, { it.wx, it.wz }, 0.01
                BP.OnUnitCreated(st, nxt, it.defID, com)
            else building[it.uid] = nil; BP.OnUnitFinished(st, it.uid, it.defID, it.wx, it.wz) end
        end
        if fr % 10 == 0 then
            local n0 = #orders
            BP.UpdateDistributed(st, fr, RES)
            -- an order that is not queued while a frame is going up throws that frame away
            for k = n0 + 1, #orders do
                if not orders[k].shift then for u in pairs(building) do if building[u] then abandoned = abandoned + 1 end end end
            end
        end
    end
    return abandoned, st
end

for _, gap in ipairs({ 1, 4, 8, 15 }) do
    local n, st = Run(gap)
    check(n == 0, string.format("gap %d: %d frame(s) abandoned", gap, n))
    local built = 0
    for _, it in ipairs(st.queue) do if it.status == "built" then built = built + 1 end end
    check(built == 4, string.format("gap %d: %d of 4 built", gap, built))
end
print(string.format("%d checks, %d failures", checks, failures))
if failures > 0 then error("test failed") end
