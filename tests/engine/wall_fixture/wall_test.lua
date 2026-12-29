-- engine test (tests/engine/wall_test.py): which gap between dragon's teeth stops which unit (user 2026-12-22: "you can put a 48 elmo gap between the walls and
-- it still prevent pathing for enemy units").  For each gap and unit: a closed square ring of teeth, the unit outside, a MOVE to the middle.
-- Rows: [WT] gap <g> <unit> IN after <s> | OUT (closest <d>)
function widget:GetInfo() return { name = "Wall Test", desc = "gap between teeth", layer = 0, enabled = true } end
local GAPS, UNITS = { 0, 16, 32, 48, 64 }, { "corfav", "corak", "corgator", "corlevlr", "corraid", "corsumo" }
local mine = Spring.GetMyTeamID() == 0
local C = {}
local function Give(n, team, x, z) Spring.SendCommands(string.format("give 1 %s %d @%d,%d,%d", n, team, x, Spring.GetGroundHeight(x, z) or 0, z)) end
local function Echo(f, ...) Spring.Echo(string.format("[WT] " .. f, ...)) end
function widget:GameFrame(f)
    if not mine then return end
    if f == 60 then
        for i, g in ipairs(GAPS) do for j, u in ipairs(UNITS) do
            local c = { g = g, u = u, x = 2400 + j * 1040 - 16, z = 2400 + i * 1040 - 16, best = 1e9 }
            c.x, c.z = math.floor(c.x / 16) * 16, math.floor(c.z / 16) * 16
            C[#C + 1] = c
            local p = 32 + g
            local n = math.ceil(240 / p)
            c.r = n * p
            for k = -n, n do
                Give("cordrag", 0, c.x + k * p, c.z - c.r); Give("cordrag", 0, c.x + k * p, c.z + c.r)
                if math.abs(k) < n then Give("cordrag", 0, c.x - c.r, c.z + k * p); Give("cordrag", 0, c.x + c.r, c.z + k * p) end
            end
            Give(u, 0, c.x - c.r - 130, c.z + 40)
        end end
    elseif f == 210 then
        for _, c in ipairs(C) do
            local teeth = 0
            for _, uid in ipairs(Spring.GetUnitsInCylinder(c.x, c.z, 600) or {}) do
                local n = UnitDefs[Spring.GetUnitDefID(uid)].name
                local x, _, z = Spring.GetUnitPosition(uid)
                if n == c.u and math.abs(x - c.x) < 520 and math.abs(z - c.z) < 520 then c.id = uid end
                if n == "cordrag" and math.max(math.abs(x - c.x), math.abs(z - c.z)) < c.r + 20 then teeth = teeth + 1 end
            end
            c.teeth = teeth
            if c.id then Spring.GiveOrderToUnit(c.id, CMD.MOVE, { c.x, Spring.GetGroundHeight(c.x, c.z), c.z }, {}) end
        end
    elseif f > 210 and f % 10 == 0 then
        for _, c in ipairs(C) do
            local x, _, z = nil, nil, nil
            if c.id then x, _, z = Spring.GetUnitPosition(c.id) end
            if x then
                local d = math.max(math.abs(x - c.x), math.abs(z - c.z))
                c.best = math.min(c.best, d)
                if d < c.r - 40 and not c.done then c.done = f; Echo("gap %d %s IN after %.0f s (%d teeth)", c.g, c.u, (f - 210) / 30, c.teeth) end
            end
        end
        if f == 210 + 45 * 30 then
            for _, c in ipairs(C) do if not c.done then Echo("gap %d %s OUT (closest %.0f, ring %.0f, %d teeth, unit %s)", c.g, c.u, c.best, c.r, c.teeth or -1, tostring(c.id)) end end
            Echo("RESULT done")
        end
    end
end
