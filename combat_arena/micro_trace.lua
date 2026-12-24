-- combat_arena/micro_trace.lua -- full-view replay logger for micro: `python replay_logs.py <demo> --out <dir> --extra combat_arena/micro_trace.lua --log-teams ""`
-- [MT] P f uid name team x z hp     every 6 frames (armed mobile units);  C f uid cmd p1 p2 p3 opt;  D f uid name team x z;  N f uid name team (created);
-- [MT] H f uid damage dirx dirz (its flanking direction after the hit)
function widget:GetInfo() return { name = "Micro trace", desc = "unit traces for micro_review.py", layer = 50, enabled = true } end
local function E(...) Spring.Echo("[MT] " .. table.concat({ ... }, " ")) end
local function R(v) return string.format("%.0f", v or 0) end
local ok = {}
local function Armed(d) if ok[d] == nil then local u = UnitDefs[d]; ok[d] = u and u.canMove and (u.speed or 0) > 0 and #u.weapons > 0 or false end return ok[d] end
function widget:GameFrame(f)
    if f % 6 ~= 0 then return end
    for _, u in ipairs(Spring.GetAllUnits()) do
        local d = Spring.GetUnitDefID(u)
        if d and Armed(d) then
            local x, _, z = Spring.GetUnitPosition(u)
            E("P", f, u, UnitDefs[d].name, Spring.GetUnitTeam(u), R(x), R(z), R(Spring.GetUnitHealth(u)))
        end
    end
end
function widget:UnitCreated(u, d, t) E("N", Spring.GetGameFrame(), u, UnitDefs[d].name, t) end
function widget:UnitDestroyed(u, d, t) local x, _, z = Spring.GetUnitPosition(u); E("D", Spring.GetGameFrame(), u, UnitDefs[d].name, t, R(x), R(z)) end
function widget:UnitCommand(u, d, t, id, p, o) p = p or {}; E("C", Spring.GetGameFrame(), u, id, R(p[1]), R(p[2]), R(p[3]), type(o) == "table" and (o.coded or 0) or tostring(o)) end
function widget:UnitDamaged(u, d, t, dmg) local _, _, _, _, x, _, z = Spring.GetUnitFlanking(u); E("H", Spring.GetGameFrame(), u, string.format("%.1f %.2f %.2f", dmg, x or 0, z or 0)) end
