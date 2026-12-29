-- every 3 frames each fighter of both teams: place, height, speed vector, facing, health, frames to reload, target; every shot, hit and death at its frame
function widget:GetInfo() return { name = "figobs", layer = 0, enabled = true } end
local FIG = {}
local E, F = Spring.Echo, string.format
local last, figs = {}, {}
local once
function widget:Initialize()
    for id, d in pairs(UnitDefs) do
        if d.name == "corveng" or d.name == "corvamp" then
            FIG[id] = d.name
            for i, w in ipairs(d.weapons) do
                local wd = WeaponDefs[w.weaponDef]
                E(F("[FD] %s hp=%s speed=%s w%d %s range=%s reload=%s salvo=%s dmg=%s vel=%s start=%s accel=%s turn=%s flight=%s tol=%s maxAngleDif=%s tracks=%s turnRate=%s maxAcc=%s maxBank=%s cat=%s", d.name, d.health, d.speed, i, wd.type, wd.range, wd.reload, tostring(wd.salvoSize), tostring(wd.damages and wd.damages[0]),
                    tostring(wd.projectilespeed), tostring(wd.startvelocity), tostring(wd.weaponAcceleration), tostring(wd.turnRate), tostring(wd.flightTime), tostring(wd.tolerance), tostring(w.maxAngleDif), tostring(wd.tracks), tostring(d.turnRate), tostring(d.maxAcc), tostring(d.maxBank), ""))
                local s = {}
                if wd.damages then for k, v in pairs(wd.damages) do if type(k) == "number" then s[#s + 1] = k .. ":" .. v end end end
                E("[FD] dmg " .. table.concat(s, " ") .. " armor=" .. tostring(d.armorType))
            end
        end
    end
end
function widget:GameFrame(f)
    if f % 15 == 0 then
        figs = {}
        for _, u in ipairs(Spring.GetAllUnits()) do if FIG[Spring.GetUnitDefID(u) or -1] then figs[#figs + 1] = u end end
    end
    local out = {}
    for _, u in ipairs(figs) do
        local x, y, z = Spring.GetUnitPosition(u)
        if x then
            local _, ready, rf = Spring.GetUnitWeaponState(u, 1)
            rf = rf or 0
            local tt, _, tg = Spring.GetUnitWeaponTarget(u, 1)
            if type(tg) ~= "number" then tg = 0 end
            if last[u] and rf > last[u] + 1 and rf > f then E(F("[FS] %d %d %d %d", f, u, tg, rf - f)) end
            last[u] = rf
            if f % 3 == 0 then
                local vx, vy, vz = Spring.GetUnitVelocity(u)
                local hp = Spring.GetUnitHealth(u) or 0
                local h = Spring.GetUnitHeading(u) or 0
                out[#out + 1] = F("%d,%d,%.0f,%.0f,%.0f,%.1f,%.1f,%d,%.0f,%d,%d", u, Spring.GetUnitTeam(u) or -1, x, y, z, vx or 0, vz or 0, h, hp, math.max(0, rf - f), tg)
            end
        end
    end
    if #out > 0 then
        for i = 1, #out, 40 do E("[FP] " .. f .. " " .. table.concat(out, ";", i, math.min(#out, i + 39))) end
    end
end
function widget:UnitDamaged(u, def, team, dmg, para, wid, pid, att)
    if FIG[def] then E(F("[FH] %d %d %d %.0f %s %s", Spring.GetGameFrame(), u, team, dmg, tostring(wid), tostring(att))) end
end
function widget:UnitDestroyed(u, def, team, att)
    if FIG[def] then E(F("[FX] %d %d %d %s", Spring.GetGameFrame(), u, team, tostring(att))) end
end
