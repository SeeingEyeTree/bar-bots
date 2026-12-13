-- gamesim/defs_dump.lua -- dump every arm / cor / leg unit def and its weapons, as the running engine has them (BAR's
-- unitdef post-processing and tweaks applied), for game_sim's combat core.
--
-- One "[DEFS] {json}" line per unit in infolog.txt, then "[DEFS] done N".  Read them with:
--     python gamesim/defs_extract.py <infolog.txt>        -> gamesim/defs.json
-- Run it once in any game (a skirmish vs nobody is enough): copy to LuaUI/Widgets, enable, it dumps at the first
-- GameFrame and switches itself off.  Units of other factions (critters, hats, chickens / raptors / scavengers) are skipped.

function widget:GetInfo()
    return { name = "game_sim defs dump", desc = "UnitDefs + WeaponDefs -> infolog [DEFS] rows", author = "MetalBot",
             layer = 0, enabled = true }
end

local function Enc(v, depth)
    depth = depth or 0
    local t = type(v)
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
        return string.format("%.6g", v)
    elseif t == "boolean" then return v and "true" or "false"
    elseif t == "string" then return (string.format("%q", v):gsub("\\\n", "\\n"))
    elseif t == "table" and depth < 6 then
        local n, isArr = 0, true
        for k in pairs(v) do n = n + 1; if type(k) ~= "number" then isArr = false end end
        if isArr and n == #v then
            local p = {}
            for i = 1, #v do p[i] = Enc(v[i], depth + 1) end
            return "[" .. table.concat(p, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        local p = {}
        for _, k in ipairs(keys) do
            local x = v[k]; if x == nil then x = v[tonumber(k)] end
            p[#p + 1] = string.format("%q", k) .. ":" .. Enc(x, depth + 1)
        end
        return "{" .. table.concat(p, ",") .. "}"
    end
    return "null"
end

local function Pick(src, keys)
    local o = {}
    for _, k in ipairs(keys) do
        local ok, v = pcall(function() return src[k] end)
        if ok and v ~= nil and type(v) ~= "function" and type(v) ~= "userdata" then o[k] = v end
    end
    return o
end

local UNIT_KEYS = { "name", "id", "health", "speed", "turnRate", "maxAcc", "maxDec", "sightDistance", "airSightDistance",
    "radarDistance", "sonarDistance", "jammerDistance", "radius", "height", "canFly", "cruiseAltitude", "hoverAttack",
    "isBuilding", "isFactory", "isBuilder", "canMove", "metalCost", "energyCost", "buildTime", "buildSpeed",
    "armorType", "xsize", "zsize", "upright", "canCloak", "stealth", "selfDExplosion", "deathExplosion",
    "maxWeaponRange", "canSubmerge", "minWaterDepth", "maxWaterDepth", "canAttack", "isTransport",
    "transportCapacity", "idleAutoHeal", "autoHeal", "repairable", "capturable", "wreckName", "corpse",
    "techLevel", "maxSlope", "humanName", "mass", "transportSize", "transportMass", "minTransportSize", "cantBeTransported",
    "loadingRadius", "unloadSpread", "isFirePlatform", "canSelfD", "selfDCountdown", "stealth", "sonarStealth" }

local WEAPON_KEYS = { "name", "id", "type", "range", "reload", "salvoSize", "salvoDelay", "projectiles",
    "edgeEffectiveness", "projectilespeed", "startvelocity", "weaponacceleration", "accuracy",
    "sprayAngle", "movingAccuracy", "targetMoveError", "leadLimit", "leadBonus", "predictBoost", "beamtime",
    "beamTTL", "impactOnly", "noSelfDamage", "paralyzer", "damageAreaOfEffect", "craterAreaOfEffect",
    "interceptor", "targetable", "stockpile", "stockpileTime", "metalCost", "energyCost", "waterWeapon",
    "canAttackGround", "manualFire", "tracks", "turnRate", "wobble", "dance", "trajectoryHeight",
    "highTrajectory", "heightMod", "cylinderTargeting", "proximityPriority", "duration", "flightTime",
    "size", "laserFlareSize", "description", "minIntensity", "fireStarter", "camera", "selfExplode" }

local done = false
function widget:GameFrame()
    if done then return end
    done = true
    local armor = {}
    for name, idx in pairs(Game.armorTypes or {}) do if type(name) == "string" then armor[idx] = name end end
    Spring.Echo("[DEFS] armor " .. Enc(armor))
    local n = 0
    for id, ud in pairs(UnitDefs) do
        local nm = ud.name or ""
        if nm:match("^arm") or nm:match("^cor") or nm:match("^leg") then
            local u = Pick(ud, UNIT_KEYS)
            u.moveDef = ud.moveDef and Pick(ud.moveDef, { "name", "family", "maxSlope", "depth", "crushStrength" }) or nil
            u.customParams = ud.customParams
            -- the wreck it leaves (metal for reclaim / resurrect)
            local fd = (FeatureDefNames or {})[ud.corpse or ud.wreckName or ""]
            if fd then u.wreck = Pick(fd, { "name", "metal", "energy", "maxHealth", "reclaimTime", "resurrectable" }) end
            -- death / self-destruct explosions (spy EMP bombs, commander blasts)
            for _, key in ipairs({ "deathExplosion", "selfDExplosion" }) do
                local wd = ud[key] and (WeaponDefNames or {})[string.lower(ud[key])]
                if wd then
                    local e = Pick(wd, { "name", "damageAreaOfEffect", "edgeEffectiveness", "paralyzer" })
                    local dmg = {}
                    for k, v in pairs(wd.damages or {}) do
                        if type(k) == "number" then dmg[armor[k] or tostring(k)] = v elseif type(v) ~= "function" then dmg[k] = v end
                    end
                    e.damages = dmg
                    u[key .. "Def"] = e
                end
            end
            u.weapons = {}
            for wi, w in ipairs(ud.weapons or {}) do
                local wd = WeaponDefs[w.weaponDef]
                local wo = Pick(w, { "slavedTo", "maxAngleDif", "onlyTargets", "badTargets", "mainDir" })
                if wd then
                    wo.def = Pick(wd, WEAPON_KEYS)
                    local dmg = {}
                    for k, v in pairs(wd.damages or {}) do
                        if type(k) == "number" then dmg[armor[k] or tostring(k)] = v
                        elseif type(v) ~= "function" then dmg[k] = v end
                    end
                    wo.def.damages = dmg
                    wo.def.customParams = wd.customParams
                end
                u.weapons[wi] = wo
            end
            Spring.Echo("[DEFS] " .. Enc(u))
            n = n + 1
        end
    end
    Spring.Echo("[DEFS] done " .. n)
    widgetHandler:RemoveWidget(self)
end
