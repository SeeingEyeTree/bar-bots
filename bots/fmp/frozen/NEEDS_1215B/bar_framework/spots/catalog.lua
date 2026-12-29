-- bar_framework/spots/catalog.lua  (2026-12-10, the Supreme bot: unit names per faction, and what each of our units IS)
-- User 2026-12-10: "The unit types can be hard coded but I more mean the strategy".  So the unit names are a table here; nothing in it says
-- WHEN to build anything (that is planner.lua's job).  A builder uses its own faction's name for a kind (an Armada con builds armmex, the
-- Cortex commander cormex); a kind a builder cannot build (BT.CanBuild) is not on its list.
--
--   local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")
--   CAT.Def(kind, builderDefID)   -> the defID of `kind` this builder can build, or nil
--   CAT.DefFor(kind, faction)     -> the defID of `kind` in a faction ("arm" / "cor"), or nil
--   CAT.Class(defID)              -> "commander" | "con" | "con2" | "aircon" | "nano" | "lab" | "transport" | "rez" | "mex" | "mex2" |
--                                    "geo" | "geo2" | "energy" | "scout" | "other"     (cached)
--   CAT.Faction(defID)            -> "arm" | "cor" | "leg" | nil
--   CAT.KindOf(defID)             -> the kind name a def is listed under (first match), or nil
local BT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/build_tree.lua")

local M = {}

-- kind -> faction -> unit name.  Kinds the planner, labs and opener ask for.
M.NAMES = {
    mex      = { arm = "armmex",      cor = "cormex" },
    mex2     = { arm = "armmoho",     cor = "cormoho" },
    tidal    = { arm = "armtide",     cor = "cortide" },
    solar    = { arm = "armsolar",    cor = "corsolar" },
    advsolar = { arm = "armadvsol",   cor = "coradvsol" },
    wind     = { arm = "armwin",      cor = "corwin" },
    geo      = { arm = "armgeo",      cor = "corgeo" },
    geo2     = { arm = "armageo",     cor = "corageo" },
    fusion   = { arm = "armfus",      cor = "corfus" },
    maker    = { arm = "armmakr",     cor = "cormakr" },         -- energy -> metal converter, T1
    maker2   = { arm = "armmmkr",     cor = "cormmkr" },         -- T2 converter
    nano     = { arm = "armnanotc",   cor = "cornanotc" },
    lab      = { arm = "armlab",      cor = "corlab" },          -- T1 bot lab
    lab2     = { arm = "armalab",     cor = "coralab" },         -- T2 bot lab
    airlab   = { arm = "armap",       cor = "corap" },           -- T1 air lab
    con      = { arm = "armck",       cor = "corck" },
    con2     = { arm = "armack",      cor = "corack" },
    aircon   = { arm = "armca",       cor = "corca" },
    trans    = { arm = "armatlas",    cor = "corvalk" },         -- light transport: nanos, cons
    htrans   = { arm = "armhvytrans", cor = "corhvytrans" },     -- heavy transport: commanders (the drop, next session)
    rez      = { arm = "armrectr",    cor = "cornecro" },
    tick     = { arm = "armflea",     cor = "corak" },           -- cheap fast scout bot (Cortex has no Tick: a Grunt)
    scout    = { arm = "armpeep",     cor = "corfink" },         -- air scout
    -- army kinds (spots/army/, 2026-12-11 BANSHEE_DROP); Armada-only where the factions differ in what they are
    gunship  = { arm = "armkam" },                               -- Banshee, T1 gunship
    gunship2 = { arm = "armbrawl",    cor = "corape" },          -- Roughneck, T2 gunship
    fig      = { arm = "armfig",      cor = "corveng" },         -- T1 fighter
    fig2     = { arm = "armhawk",     cor = "corvamp" },         -- T2 fighter
    abductor = { arm = "armdfly" },                              -- T2 transport: lifts a commander (the drop)
    airlab2  = { arm = "armaap",      cor = "coraap" },          -- T2 air plant
    cent     = { arm = "armwar" },                               -- Centurion
    pawn     = { arm = "armpw" },
    radar    = { arm = "armrad",      cor = "corrad" },
    llt      = { arm = "armllt",      cor = "corllt" },
    -- (2026-12-15, DUEL_v2: normal-map 1v1 with a vehicle opening; the replay study knowledge/bar_play/README.md section 3)
    vlab     = { arm = "armvp",       cor = "corvp" },           -- T1 vehicle plant
    vcon     = { arm = "armcv",       cor = "corcv" },           -- T1 vehicle con (what a vehicle plant makes for `con`: M.ALT)
    rascal   = { arm = "armfav",      cor = "corfav" },          -- Rascal: fast scout / con hunter
    incisor  = { arm = "armflash",    cor = "corgator" },        -- Incisor: the T1 workhorse
    pounder  = { cor = "corlevlr" },                             -- Pounder: anti-swarm riot tank
    wolverine = { arm = "armart",     cor = "corwolv" },         -- Wolverine: light artillery (vs static)
    brute    = { arm = "armstump",    cor = "corraid" },         -- Brute: medium tank
}

-- a kind a builder cannot build falls back to its alternative (a vehicle plant asked for a `con` makes a vehicle con)
M.ALT = { con = "vcon" }

local defCache, classCache, kindOf = {}, {}, nil

function M.DefFor(kind, faction)
    local t = M.NAMES[kind]
    local n = t and faction and t[faction]
    local d = n and UnitDefNames and UnitDefNames[n]
    return d and d.id or nil
end

function M.Faction(defID)
    local d = defID and UnitDefs[defID]
    if not d then return nil end
    local p = string.sub(d.name or "", 1, 3)
    if p == "arm" or p == "cor" or p == "leg" then return p end
    return nil
end

-- the def of `kind` this builder can build (its own faction first, then any faction it can build)
function M.Def(kind, builderDefID)
    if not builderDefID then return nil end
    local key = kind .. ":" .. builderDefID
    local v = defCache[key]
    if v ~= nil then return v or nil end
    local res = false
    local own = M.DefFor(kind, M.Faction(builderDefID))
    if own and BT.CanBuild(builderDefID, own) then
        res = own
    else
        for f, _ in pairs(M.NAMES[kind] or {}) do
            local d = M.DefFor(kind, f)
            if d and BT.CanBuild(builderDefID, d) then res = d; break end
        end
    end
    if not res and M.ALT[kind] then res = M.Def(M.ALT[kind], builderDefID) or false end
    defCache[key] = res
    return res or nil
end

function M.KindOf(defID)
    if not kindOf then
        kindOf = {}
        for kind, t in pairs(M.NAMES) do
            for _, n in pairs(t) do
                local d = UnitDefNames and UnitDefNames[n]
                if d and not kindOf[d.id] then kindOf[d.id] = kind end
            end
        end
    end
    return kindOf[defID]
end

function M.Class(defID)
    local c = classCache[defID]
    if c then return c end
    local d = UnitDefs[defID]
    if not d then return "other" end
    local cp = d.customParams or {}
    local kind = M.KindOf(defID)
    if cp.iscommander then c = "commander"
    elseif d.isFactory then c = "lab"
    elseif cp.isnanoturret or (d.isBuilder and d.isImmobile and not d.isFactory) then c = "nano"
    elseif (d.transportCapacity or 0) > 0 and d.canFly then c = "transport"
    elseif d.canResurrect then c = "rez"
    elseif d.isBuilder and d.canFly then c = "aircon"
    elseif d.isBuilder and not d.isImmobile then c = (tonumber(cp.techlevel) or 1) >= 2 and "con2" or "con"
    elseif (d.extractsMetal or 0) > 0 then c = (kind == "mex2" or (tonumber(cp.techlevel) or 1) >= 2) and "mex2" or "mex"
    elseif kind == "geo" then c = "geo"
    elseif kind == "geo2" then c = "geo2"
    elseif (d.energyMake or 0) > 0 or (d.tidalGenerator or 0) > 0 or (d.windGenerator or 0) > 0 then c = "energy"
    elseif kind == "tick" or kind == "scout" then c = "scout"
    else c = "other" end
    classCache[defID] = c
    return c
end

return M
