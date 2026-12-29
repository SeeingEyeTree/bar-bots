-- bar_framework/air_cover.lua -- who holds the air over a place, counted from what is SEEN (user 2026-12-26: "Just use the information of how many we have seen on the map at once"; questions #281, #284)
--   AC.AAUnits(defID)            what one of our ground units counts as AA, in T1 AA units: flak 5, T1 AA 1, a Banisher 1 (arena: one T1 AA unit kills ~1.8 Shurikens on their way in)
--   AC.GroupAA(x, z, r, team)    the sum of those round a place
--   AC.Theirs(EI, frame, x, z, r, fresh) -> air-to-ground, fighters, middle x, z of the air-to-ground
--   AC.Figs(x, z, r, team)       our fighters that near
-- Asked at 1-2 Hz by one group each; no state but the tables of unit types.
local M = {}
M.KILL = 1.8
local aaOf, figOf = {}, {}
local Roles = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")

function M.AAUnits(defID)
    local v = defID and aaOf[defID]
    if defID and not v then
        v = 0
        local d = UnitDefs[defID]
        if d and not d.canFly then
            for _, w in ipairs(d.weapons or {}) do
                local n = w.onlyTargets
                if n and n.vtol then v = tonumber((d.customParams or {}).techlevel or 1) >= 2 and 5 or 1 end
            end
            if v == 0 and d.name == Roles.Get("rocket_tank") then v = 1 end
        end
        aaOf[defID] = v
    end
    return v or 0
end

function M.IsFig(defID)
    if figOf[defID] == nil then
        local d, only, any = UnitDefs[defID], true, false
        if d and d.canFly and (d.speed or 0) > 0 then
            for _, w in ipairs(d.weapons or {}) do any = true; if not (w.onlyTargets and w.onlyTargets.vtol) then only = false end end
        end
        figOf[defID] = any and only
    end
    return figOf[defID]
end

function M.GroupAA(x, z, r, team)
    local n = 0
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, team) or {}) do n = n + M.AAUnits(Spring.GetUnitDefID(uid)) end
    return n
end

function M.Figs(x, z, r, team)
    local n = 0
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, team) or {}) do if M.IsFig(Spring.GetUnitDefID(uid)) then n = n + 1 end end
    return n
end

function M.Theirs(EI, frame, x, z, r, fresh)
    local ag, fig, ax, az = 0, 0, 0, 0
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.air and frame - rec.frame <= fresh and (rec.x - x) ^ 2 + (rec.z - z) ^ 2 <= r * r then
            if c.hitsGnd == false then fig = fig + 1 else ag = ag + 1; ax, az = ax + rec.x, az + rec.z end
        end
    end
    if ag > 0 then ax, az = ax / ag, az / ag end
    return ag, fig, ax, az
end
return M
