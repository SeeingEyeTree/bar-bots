-- replay_study_log.lua -- full-view analysis of a recorded game (2026-12-11: how the user's Supreme Isthmus game was read for BANSHEE_DROP)
-- Load it into a replay playback:  python replay_logs.py <demo.sdfz> --out <dir> --log-teams "" --extra replay_study_log.lua
-- Rows "[SL] ..." (allyteam 0 = the side studied; everything for both sides where marked):
--   teams <team:allyteam ...>                       once
--   CR f team uid name x z builder builderName      a unit started (allyteam 0)
--   FN f team uid name x z                          a unit finished (both sides)
--   GV f team uid name from <team>                  a unit given (e.g. /take of the inactive teammates)
--   KL f team uid name x z ateam auid aname ax az   a unit died, and its killer when known (both sides)
--   LD / UL f team uid name tid tname x z hp/max    loaded / unloaded by a transport (the transport's hp)
--   CM f team uid name cmd params opts x z          every command to an allyteam-0 unit (cmd B:<name> = a build; 105 = D-gun)
--   TR f uid name x z hp frac transporter [HIT <enemy:dist ...>]  allyteam-0 aircraft / commanders / transports every 3 s, and every
--                                                   second they lose hp, with the armed enemies within 800 (who is hitting it)
--   RS f team m cur/stor +inc pull .. e ..          resources every 10 s;  MP f uid name x z: other mobile units every 10 s
-- v2 (2026-12-12, how the user dodged D-guns), only inside FINE windows (frames):
--   DG f pid owner ownerName team x y z vx vz       a commander D-gun projectile, every 3 frames while it lives (first row = fired)
--   DGX f pid x z                                   a D-gun projectile gone (its last position = where it ended)
--   EC f uid team name x z hp                       every enemy commander every 15 frames
--   FP f uid name x z hp cmd                        allyteam-0 aircraft / commanders every 6 frames (cmd = first command id)
function widget:GetInfo()
    return { name = "Replay Study Log", desc = "builds, loads, commands, air hp, kills", author = "MetalBot", layer = 0, enabled = true }
end

local AT = {}
local floor = math.floor
local GF = Spring.GetGameFrame
local function E(s) Spring.Echo("[SL] " .. s) end
local function nm(d) return d and UnitDefs[d] and UnitDefs[d].name or "?" end
local function pos(u)
    local x, _, z = Spring.GetUnitPosition(u)
    if not x then return -1, -1 end
    return floor(x), floor(z)
end
local armed, isAir, isCmd, isTrans = {}, {}, {}, {}
local DGUN = {}      -- weaponDefID -> true for every commander's manual-fire weapon
local FINE = { { 900, 3100 }, { 8000, 11200 } }
local dgLive = {}    -- pid -> { x, z }
local track = {}     -- ally-0 air / commanders / transports: uid -> last hp
local mob = {}       -- ally-0 mobile units

function widget:Initialize()
    local s = ""
    for _, t in ipairs(Spring.GetTeamList()) do
        local r = { Spring.GetTeamInfo(t, false) }
        AT[t] = r[6]
        s = s .. t .. ":" .. tostring(r[6]) .. " "
    end
    E("teams " .. s)
    for id, d in pairs(UnitDefs) do
        armed[id] = d.weapons and #d.weapons > 0
        isAir[id] = d.canFly
        isCmd[id] = d.customParams and d.customParams.iscommander
        isTrans[id] = (d.transportCapacity or 0) > 0
        if isCmd[id] then
            for _, w in ipairs(d.weapons or {}) do
                local wd = w.weaponDef and WeaponDefs[w.weaponDef]
                if wd and (wd.manualFire or (wd.customParams and wd.customParams.manualfire)) then DGUN[w.weaponDef] = wd.name end
            end
        end
    end
    local dl = {}
    for wid, n in pairs(DGUN) do dl[#dl + 1] = wid .. "=" .. n end
    E("dgun_defs " .. table.concat(dl, " "))
    for _, u in ipairs(Spring.GetAllUnits()) do
        local d, t = Spring.GetUnitDefID(u), Spring.GetUnitTeam(u)
        widget:UnitFinished(u, d, t)
    end
end

local function Reg(u, d, t)
    if AT[t] ~= 0 then return end
    if isAir[d] or isCmd[d] or isTrans[d] then track[u] = 1 end
    if (UnitDefs[d].speed or 0) > 0 then mob[u] = true end
end

function widget:UnitCreated(u, d, t, b)
    local x, z = pos(u)
    E(string.format("CR %d %d %d %s %d %d %s %s", GF(), t, u, nm(d), x, z, tostring(b or "-"), b and nm(Spring.GetUnitDefID(b)) or "-"))
end

function widget:UnitFinished(u, d, t)
    local x, z = pos(u)
    E(string.format("FN %d %d %d %s %d %d", GF(), t, u, nm(d), x, z))
    Reg(u, d, t)
end

function widget:UnitGiven(u, d, newT, oldT) E(string.format("GV %d %d %d %s from %d", GF(), newT, u, nm(d), oldT)); Reg(u, d, newT) end

function widget:UnitDestroyed(u, d, t, a, ad, at)
    local x, z = pos(u)
    local ax, az = -1, -1
    if a then ax, az = pos(a) end
    E(string.format("KL %d %d %d %s %d %d %s %s %s %d %d", GF(), t, u, nm(d), x, z, tostring(at or "-"), tostring(a or "-"), ad and nm(ad) or "-", ax, az))
    track[u] = nil; mob[u] = nil
end

function widget:UnitLoaded(u, d, t, tr, tt)
    local x, z = pos(tr)
    local hp, mhp = Spring.GetUnitHealth(tr)
    E(string.format("LD %d %d %d %s %d %s %d %d %.0f/%.0f", GF(), t, u, nm(d), tr, nm(Spring.GetUnitDefID(tr)), x, z, hp or -1, mhp or -1))
end

function widget:UnitUnloaded(u, d, t, tr, tt)
    local x, z = pos(u)
    local hp, mhp = Spring.GetUnitHealth(tr or -1)
    E(string.format("UL %d %d %d %s %d %s %d %d %.0f/%.0f", GF(), t, u, nm(d), tr or -1, tr and nm(Spring.GetUnitDefID(tr)) or "-", x, z, hp or -1, mhp or -1))
end

function widget:UnitCommand(u, d, t, cmd, params, opts)
    if AT[t] ~= 0 then return end
    local p = "-"
    if params then
        if #params >= 3 then p = floor(params[1]) .. "," .. floor(params[3]) .. (params[4] and ("," .. floor(params[4])) or "")
        elseif #params == 1 then
            local tg = params[1]
            local td = Spring.GetUnitDefID(tg)
            local tx, tz = pos(tg)
            p = "u" .. floor(tg) .. ":" .. (td and nm(td) or "f") .. "@" .. tx .. "," .. tz
        elseif #params > 0 then p = table.concat(params, ",") end
    end
    local cn = cmd < 0 and ("B:" .. nm(-cmd)) or tostring(cmd)
    local o = type(opts) == "table" and ((opts.shift and "s" or "") .. (opts.ctrl and "c" or "") .. (opts.alt and "a" or "")) or ""
    local x, z = pos(u)
    E(string.format("CM %d %d %d %s %s %s %s %d %d", GF(), t, u, nm(d), cn, p, o ~= "" and o or "-", x, z))
end

local function NearEnemy(u, r)
    local x, y, z = Spring.GetUnitPosition(u)
    if not x then return "" end
    local out, n = {}, 0
    for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, r)) do
        local et = Spring.GetUnitTeam(e)
        if AT[et] ~= 0 then
            local ed = Spring.GetUnitDefID(e)
            if armed[ed] then
                local ex, _, ez = Spring.GetUnitPosition(e)
                n = n + 1
                if n <= 12 then out[#out + 1] = nm(ed) .. ":" .. floor(math.sqrt((ex - x) ^ 2 + (ez - z) ^ 2)) end
            end
        end
    end
    return table.concat(out, " ")
end

local function fineFrame(f)
    for _, w in ipairs(FINE) do if f >= w[1] and f <= w[2] then return true end end
    return false
end

local function Fine(f)
    if f % 3 == 0 then
        local seen = {}
        for _, pid in ipairs(Spring.GetProjectilesInRectangle(0, 0, Game.mapSizeX, Game.mapSizeZ) or {}) do
            local wd = Spring.GetProjectileDefID(pid)
            if wd and DGUN[wd] then
                seen[pid] = true
                local x, y, z = Spring.GetProjectilePosition(pid)
                local vx, _, vz = Spring.GetProjectileVelocity(pid)
                local o = Spring.GetProjectileOwnerID(pid)
                local od = o and Spring.GetUnitDefID(o)
                if x then
                    E(string.format("DG %d %d %s %s %s %d %d %d %.1f %.1f", f, pid, tostring(o or "-"), od and nm(od) or "-",
                        tostring(o and Spring.GetUnitTeam(o) or "-"), x, y, z, vx or 0, vz or 0))
                    dgLive[pid] = { x, z }
                end
            end
        end
        for pid, p in pairs(dgLive) do
            if not seen[pid] then E(string.format("DGX %d %d %d %d", f, pid, p[1], p[2])); dgLive[pid] = nil end
        end
    end
    if f % 15 == 0 then
        for _, u in ipairs(Spring.GetAllUnits()) do
            local d = Spring.GetUnitDefID(u)
            local t = Spring.GetUnitTeam(u)
            if d and isCmd[d] and AT[t] ~= 0 then
                local x, z = pos(u)
                local hp = Spring.GetUnitHealth(u)
                E(string.format("EC %d %d %d %s %d %d %.0f", f, u, t, nm(d), x, z, hp or -1))
            end
        end
    end
    if f % 6 == 0 then
        for u in pairs(track) do
            local d = Spring.GetUnitDefID(u)
            if d then
                local x, z = pos(u)
                local hp = Spring.GetUnitHealth(u)
                local q = Spring.GetUnitCommands(u, 1)
                E(string.format("FP %d %d %s %d %d %.0f %s", f, u, nm(d), x, z, hp or -1, tostring(q and q[1] and q[1].id or "-")))
            end
        end
    end
end

function widget:GameFrame(f)
    if fineFrame(f) then Fine(f) end
    if f % 30 == 0 then
        for u, last in pairs(track) do
            local hp, mhp = Spring.GetUnitHealth(u)
            if hp then
                local d = Spring.GetUnitDefID(u)
                local x, z = pos(u)
                local tr = Spring.GetUnitTransporter(u)
                local frac = hp / mhp
                local line = string.format("TR %d %d %s %d %d %.0f %.3f %s", f, u, nm(d), x, z, hp, frac, tr and tostring(tr) or "-")
                if frac < last - 0.005 then line = line .. " HIT " .. NearEnemy(u, 800) end
                track[u] = frac
                if f % 90 == 0 or frac < last - 0.005 then E(line) end
            end
        end
    end
    -- ST f uid name x z cmd bld fired: every second, each allyteam-0 mobile unit (and nanos): its first command (- = none), building
    -- (1/0), fired in the last second (1/0, any weapon's reload started within 30 frames) -- for idle / moving / shooting shares
    if f % 30 == 0 then
        for u in pairs(mob) do
            local d = Spring.GetUnitDefID(u)
            if d then
                local x, z = pos(u)
                local q = Spring.GetUnitCommands(u, 1)
                local c = q and q[1] and q[1].id or "-"
                local b = Spring.GetUnitIsBuilding(u) and 1 or 0
                local fired = 0
                for wi = 1, #(UnitDefs[d].weapons or {}) do
                    local rs = Spring.GetUnitWeaponState(u, wi, "reloadState")
                    local rt = (WeaponDefs[UnitDefs[d].weapons[wi].weaponDef] or {}).reload or 1
                    if rs and rs > f and rs - f <= rt * 30 and rs - f > rt * 30 - 30 then fired = 1 end
                end
                E(string.format("ST %d %d %s %d %d %s %d %d", f, u, nm(d), x, z, tostring(c), b, fired))
            end
        end
    end
    if f % 300 == 0 then
        for _, t in ipairs(Spring.GetTeamList()) do
            if AT[t] == 0 then
                local m, ms, mp, mi = Spring.GetTeamResources(t, "metal")
                local e, es, ep, ei = Spring.GetTeamResources(t, "energy")
                if mi and (mi > 0 or ei > 0) then
                    E(string.format("RS %d %d m %.0f/%.0f +%.1f pull %.1f e %.0f/%.0f +%.1f pull %.1f", f, t, m, ms, mi, mp, e, es, ei, ep))
                end
            end
        end
        for u in pairs(mob) do
            local d = Spring.GetUnitDefID(u)
            if d and not track[u] then
                local x, z = pos(u)
                E(string.format("MP %d %d %s %d %d", f, u, nm(d), x, z))
            end
        end
    end
end
