-- combat_arena/bomb_trace.lua -- full-view replay logger for bomber micro (user 2026-12-22, stop micro): `replay_logs.py <demo> --extra combat_arena/bomb_trace.lua --log-teams ""`
-- [BT] P f uid x y z speed reloadFrame salvoLeft hdg   every frame for bombers within 90 frames of a drop or an attack order, else every 15
-- [BT] C f uid cmd p1 p2 p3 opt   their orders;  H f uid name x z damage hp   hits on buildings;  D f uid name x z;  W facts of the bomb
function widget:GetInfo() return { name = "Bomb trace", desc = "bomber traces", layer = 50, enabled = true } end
local function E(...) Spring.Echo("[BT] " .. table.concat({ ... }, " ")) end
local function R(v) return string.format("%.0f", v or 0) end
local hot, isB, said, last = {}, {}, {}, {}
local function Bomber(d)
    if isB[d] == nil then
        local u, w = UnitDefs[d], nil
        w = u and u.canFly and u.weapons[1] and WeaponDefs[u.weapons[1].weaponDef]
        isB[d] = w and w.type == "AircraftBomb" or false
        if isB[d] then
            E("W", u.name, "dmg", tostring(w.damages[0]), "salvo", tostring(w.salvoSize), "delay", tostring(w.salvoDelay), "aoe", tostring(w.damageAreaOfEffect), "edge",
              tostring(w.edgeEffectiveness), "reload", tostring(w.reload), "speed", tostring(u.speed), "accel", tostring(u.maxAcc), "brake", tostring(u.maxDec), "h", tostring(u.wantedHeight or u.cruiseAltitude))
        end
    end
    return isB[d]
end
function widget:GameFrame(f)
    for _, u in ipairs(Spring.GetAllUnits()) do
        local d = Spring.GetUnitDefID(u)
        if d and Bomber(d) then
            local _, _, rl, salvo = Spring.GetUnitWeaponState(u, 1)
            rl = Spring.GetUnitWeaponState(u, 1, "reloadState") or 0
            local left = Spring.GetUnitWeaponState(u, 1, "salvoLeft") or 0
            if last[u] and rl > last[u] + 5 then hot[u] = f + 90; E("DROP", f, u, R(rl - f)) end
            last[u] = rl
            if f % 15 == 0 or (hot[u] or 0) > f then
                local x, y, z = Spring.GetUnitPosition(u)
                local vx, vy, vz = Spring.GetUnitVelocity(u)
                E("P", f, u, R(x), R(y), R(z), string.format("%.2f", math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2)), R(rl), R(left), string.format("%.2f", math.atan2(vz or 0, vx or 0)))
            end
        end
    end
end
function widget:UnitCommand(u, d, t, id, p, o)
    if d and Bomber(d) then p = p or {}; hot[u] = Spring.GetGameFrame() + 90
        E("C", Spring.GetGameFrame(), u, id, R(p[1]), R(p[2]), R(p[3]), type(o) == "table" and (o.coded or 0) or tostring(o)) end
end
function widget:UnitDamaged(u, d, t, dmg)
    local ud = UnitDefs[d]
    if (ud.speed or 0) == 0 then local x, _, z = Spring.GetUnitPosition(u); E("H", Spring.GetGameFrame(), u, ud.name, R(x), R(z), string.format("%.1f", dmg), R(Spring.GetUnitHealth(u))) end
end
function widget:UnitDestroyed(u, d, t) local x, _, z = Spring.GetUnitPosition(u); E("D", Spring.GetGameFrame(), u, UnitDefs[d].name, R(x), R(z)) end
