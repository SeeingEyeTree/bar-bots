-- ground_picture.lua -- what the ground maps (ground_math.lua) are worked out from: a side's tanks and nanos, and what it knows of the other side.  Shared by the bots
-- (ground_maps.lua) and the watching widget (spectator_phi/gui_ground_maps.lua).  Orders nothing.
--   local GP = VFS.Include(...).New{ GM = ground_math, UQ = unit_query, STRENGTH = unit_strength's table, VW = value_weights }
--   GP.Kind(defID)            tank, lab, nano, w (strength), m (metal), v (speed), dive (an assault unit: may go in among their labs)
--   GP.Ours(teams)            tanks {{x, z, strength, metal, speed, dive, uid}}, nanos beside labs {{x, z}}
--   GP.Known(clock)           pic for Control / Raid, their eco and build power {{x, z, worth, by a lab}}, their cons seen now {{x, z, worth}}      (clock = a map_clock)
--   GP.Worth(clock | nil, teams), GP.Heaps()      for the value map: what a side has by its worth; the wrecks
--   GP.Known(nil, teams)      the same from everything there is (a spectator's "Everything")
local M = {}
local max, min, sqrt = math.max, math.min, math.sqrt
function M.New(X)
    local GM, UQ, STRENGTH, VW = X.GM, X.UQ, X.STRENGTH, X.VW
    local P, kinds = {}, {}
    local function Strength(d)                                -- the arena strength the study used; a unit it does not have: from its guns and health, the same scale
        local s = STRENGTH[d.name]
        if s then return s end
        local dps, range = 0, 0
        for _, w in ipairs(d.weapons or {}) do
            local wd = WeaponDefs[w.weaponDef]
            local only = w.onlyTargets or {}
            if wd and not only.vtol and wd.canAttackGround ~= false and not wd.paralyzer then
                local dmg = 0
                for _, v in pairs(wd.damages or {}) do if type(v) == "number" and v < 1e5 then dmg = max(dmg, v) end end
                dps = dps + dmg * (wd.salvoSize or 1) * (wd.projectiles or 1) / max(0.1, wd.reload or 1); range = max(range, wd.range or 0)
            end
        end
        return dps > 0 and 1.1 * sqrt(dps * max(1, d.health or 1)) * (max(230, range) / 230) ^ 0.7 or 0
    end
    function P.Grows(d) for _, b in ipairs(d.buildOptions or {}) do if (UnitDefs[b] and UnitDefs[b].extractsMetal or 0) > 0 then return true end end return false end      -- (can build eco: no rez bots, no minelayers)
    local Kind
    function Kind(def)
        local k = kinds[def]
        if k then return k end
        local d = UnitDefs[def]
        local still, air = (d.speed or 0) == 0, d.canFly == true
        local armed = UQ.has_weapons(def) and UQ.can_hit_ground(def) and not UQ.is_commander(def) and not UQ.is_scout(def) and not d.isBuilder
        k = { tank = armed and not still and not air, still = still, lab = d.isFactory == true, nano = still and d.isBuilder and not d.isFactory and (d.buildSpeed or 0) > 0, w = armed and not air and Strength(d) or 0,
              m = d.metalCost or 0, v = max(20, d.speed or 60), dive = GM.ASSAULT[d.name] ~= nil, com = UQ.is_commander(def),
              con = not still and not air and d.isBuilder and not UQ.is_commander(def), worth = VW.Value(def) or 0, eco = VW.Category(def) == "eco" or VW.Category(def) == "bp",
              inc = 2400 * (d.extractsMetal or 0) }           -- (a T1 mex on this map 2.4 metal a second, a T2 one 9.6)
        k.what = k.com and "com" or k.lab and "lab" or k.nano and "nano" or still and k.eco and "eco" or not still and d.isBuilder and (P.Grows(d) and "con" or "rez") or nil      -- (for the value map; the air ones too)
        local only, any, stun, bomb = air and not still, false, false, false        -- (the air: stunners, fighters, AA in T1 units)
        k.aa = GM.AA_ALSO[d.name] or 0
        for _, w in ipairs(d.weapons or {}) do
            local wd, vtol = WeaponDefs[w.weaponDef], w.onlyTargets and w.onlyTargets.vtol
            any = true
            if not vtol then only = false end
            if wd and wd.paralyzer then stun = true end
            if wd and (wd.type == "AircraftBomb" or wd.type == "TorpedoLauncher") then bomb = true end
        end
        local t2 = tonumber((d.customParams or {}).techlevel or 1) >= 2
        if not air and not d.isFactory and UQ.has_aa_weapon(def) then k.aa = GM.AAW[d.name] or t2 and 5 or 1 end      -- (made for aircraft only: a weapon without a list has every kind on it, vtol too: anti-nukes and mines were AA until 2026-12-27)
        k.air, k.fig, k.sh, k.speed = air, any and only, air and stun, d.speed or 0
        k.figs = k.fig and (t2 and GM.SKY.T2 or 1) or 0                                          -- (in T1 fighters)
        k.wasp = air and any and not only and not stun and not bomb and (d.metalCost or 0) / GM.WASP.METAL or 0      -- (gunships, in Wasps by their metal)
        k.fury = k.aa > 0 and (GM.FURY[d.name] or (t2 and 1 or 0.15)) or 0
        k.hp = d.health or 0
        k.stun = max(GM.A.TANK, (GM.STUN[d.name] or k.hp > GM.BIG.HP and k.hp / GM.BIG.PER or GM.A.TANK) - GM.A.TRUCK * k.aa)      -- (Shurikens to stun it; what its own AA costs is counted with the AA)
        kinds[def] = k
        if k.lab then for _, b in ipairs(d.buildOptions or {}) do if UnitDefs[b] and Kind(b).fig then k.airlab = true; break end end end      -- (can make fighters)
        return k
    end
    P.Kind = Kind
    local function Near(list, x, z, r) for _, l in ipairs(list) do if (x - l[1]) ^ 2 + (z - l[2]) ^ 2 < r * r then return true end end return false end
    local function BesideLab(nanos, labs)
        local out = {}
        for _, n in ipairs(nanos) do if Near(labs, n[1], n[2], 600) then out[#out + 1] = n end end
        return out
    end
    function P.Ours(teams)
        local tanks, nanos, labs = {}, {}, {}
        for _, t in ipairs(teams) do for _, u in ipairs(Spring.GetTeamUnits(t) or {}) do
            local def = Spring.GetUnitDefID(u)
            local k = def and Kind(def)
            if k and (k.tank or k.lab or k.nano) and not Spring.GetUnitIsBeingBuilt(u) then
                local x, _, z = Spring.GetUnitPosition(u)
                if k.tank then tanks[#tanks + 1] = { x, z, k.w, k.m, k.v, k.dive, u } elseif k.lab then labs[#labs + 1] = { x, z } else nanos[#nanos + 1] = { x, z } end
            end
        end end
        return tanks, BesideLab(nanos, labs)
    end
    -- the air of a side: { sh = {{x, z, speed}}, fig, wasp = {{x, z, speed, in T1 fighters / in Wasps}}, aa = {{x, z, T1 AA units, Furies, health, a T2 one}}, labs = {{x, z}} that make fighters }: teams = everything they have; clock = what we know of theirs (aircraft seen within AIR_S, where they were)
    local AIR_S = 60
    function P.Air(clock, teams)
        local a = { sh = {}, fig = {}, wasp = {}, aa = {}, labs = {} }
        local function One(def, x, z) local k = Kind(def); if k.sh then a.sh[#a.sh + 1] = { x, z, k.speed } elseif k.fig then a.fig[#a.fig + 1] = { x, z, k.speed, k.figs } elseif k.wasp > 0 then a.wasp[#a.wasp + 1] = { x, z, k.speed, k.wasp } elseif k.airlab then a.labs[#a.labs + 1] = { x, z } elseif k.aa > 0 then a.aa[#a.aa + 1] = { x, z, k.aa, k.fury, k.hp, k.aa >= 5 } end end
        if clock then
            for _, t in pairs(clock.tracks) do if t.def and (not Kind(t.def).air or (t.age or 0) <= AIR_S) then One(t.def, t.x, t.z) end end
            for _, b in pairs(clock.builds) do One(b.def, b.x, b.z) end
        else
            for _, t in ipairs(teams) do for _, u in ipairs(Spring.GetTeamUnits(t) or {}) do
                local def = Spring.GetUnitDefID(u)
                local x, _, z = Spring.GetUnitPosition(u)
                if def and x and not Spring.GetUnitIsBeingBuilt(u) then One(def, x, z) end
            end end
        end
        return a
    end
    -- for the value map (GM.Value): what a side has by its worth.  teams = everything they have; clock = what we know of theirs (constructors and the commander where they were seen last, within CON_S)
    local CON_S = 60
    --   born = { [uid] = the frame it was finished }, now: the eco of the last minute for GM.Growth.  Of theirs only what the side knows of; that it is new is taken as known (a bot has to tell it from an empty place it saw before)
    function P.Worth(clock, teams, born, now)
        local w = { items = {}, total = 0, inc = 0, tanks = {}, new = {}, eco = 0 }
        local function One(def, x, z, fresh, uid)
            local k = Kind(def)
            if k.what == "eco" then
                w.eco = w.eco + k.worth
                local f = born and born[uid]
                if f and now - f <= 1800 and now >= f then w.new[#w.new + 1] = { x, z, k.worth } end
            end
            w.total, w.inc = w.total + k.worth, w.inc + k.inc
            if k.what and (k.still or fresh) then w.items[#w.items + 1] = { x, z, k.worth, k.what } end
            if k.tank and fresh then w.tanks[#w.tanks + 1] = { x, z, k.m } end
        end
        if clock then
            for _, t in pairs(clock.tracks) do if t.def then One(t.def, t.x, t.z, (t.age or 0) <= CON_S) end end
            for u, b in pairs(clock.builds) do One(b.def, b.x, b.z, true, u) end
        else
            for _, t in ipairs(teams) do for _, u in ipairs(Spring.GetTeamUnits(t) or {}) do
                local def = Spring.GetUnitDefID(u)
                local x, _, z = Spring.GetUnitPosition(u)
                if def and x and not Spring.GetUnitIsBeingBuilt(u) then One(def, x, z, true, u) end
            end end
        end
        return w
    end
    -- the wrecks (every one is in sight in BAR, modrules featureVisibility 3): {{x, z, metal}}
    function P.Heaps()
        local o = {}
        for _, f in ipairs(Spring.GetAllFeatures() or {}) do
            local m = Spring.GetFeatureResources(f)
            if m and m >= 5 then local x, _, z = Spring.GetFeaturePosition(f); if x then o[#o + 1] = { x, z, m } end end
        end
        return o
    end
    -- for ground_doubt: the tanks of theirs that we have lost sight of, and the strength of all we know of
    function P.Lost(clock)
        local lost, known, ids = {}, 0, {}
        for uid, t in pairs(clock.tracks) do if t.def and Kind(t.def).tank then ids[#ids + 1] = uid end end
        table.sort(ids)
        for _, uid in ipairs(ids) do
            local t = clock.tracks[uid]; local k = Kind(t.def)
            known = known + k.w
            if not t.seen and (t.age or 0) > 1.5 then lost[#lost + 1] = { uid, t.sx, t.sz, t.vx, t.vz, k.v, k.w } end
        end
        return lost, known
    end
    function P.Known(clock, teams)
        local pic, nanos, labs, blds, cons = { mv = {}, tw = {}, inc = 0 }, {}, {}, {}, {}
        local function Building(def, x, z)
            local k = Kind(def)
            if k.lab then labs[#labs + 1] = { x, z } elseif k.nano then nanos[#nanos + 1] = { x, z } end
            if k.w > 0 then pic.tw[#pic.tw + 1] = { x, z, k.w, k.m, UQ.max_weapon_range(def) } end
            pic.inc = pic.inc + k.inc
            if k.eco then blds[#blds + 1] = { x, z, k.worth, false } end      -- (no guns, no radars: a forward tower is not the edge of their eco)
        end
        local function Mover(def, x, z, now)
            local k = Kind(def)
            if k.tank then pic.mv[#pic.mv + 1] = { x, z, k.w, k.m, k.v, k.dive, k.hp, k.stun } elseif k.con and now then cons[#cons + 1] = { x, z, k.worth } end
        end
        if clock then
            local ids = {}
            for uid, t in pairs(clock.tracks) do if t.def then ids[#ids + 1] = uid end end
            table.sort(ids)
            for _, uid in ipairs(ids) do local t = clock.tracks[uid]; Mover(t.def, t.x, t.z, (t.age or 0) <= 3) end
            ids = {}
            for uid in pairs(clock.builds) do ids[#ids + 1] = uid end
            table.sort(ids)
            for _, uid in ipairs(ids) do local b = clock.builds[uid]; Building(b.def, b.x, b.z) end
        else
            for _, t in ipairs(teams) do for _, u in ipairs(Spring.GetTeamUnits(t) or {}) do
                local def = Spring.GetUnitDefID(u)
                local x, _, z = Spring.GetUnitPosition(u)
                if def and x and not Spring.GetUnitIsBeingBuilt(u) then if Kind(def).still then Building(def, x, z) else Mover(def, x, z, true) end end
            end end
        end
        for _, b in ipairs(blds) do b[4] = Near(labs, b[1], b[2], GM.W.LAB_R) end
        pic.nano, pic.labs = BesideLab(nanos, labs), labs
        return pic, blds, cons
    end
    return P
end
return M
