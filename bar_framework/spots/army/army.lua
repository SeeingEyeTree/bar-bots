-- bar_framework/spots/army/army.lua  (2026-12-11, BANSHEE_DROP: the army on top of the spots eco)
-- The user's game (replay 2026-12-11_19-36, Supreme Isthmus, all 8 BARb commanders dead by 8:42): an air plant makes up to 16 Banshees that
-- kill energy (then build power / mexes); a front bot lab makes Ticks (hunt anything exposed, out of commander / LLT range), rez bots, a con
-- (2 nanos) and Centurions flown forward; the front commanders walk behind the Centurions (radar, repair, forward bot labs); a T2 air plant
-- makes an Abductor for the COMMANDER DROP (drop beside a base, D-gun, lift, next base; bail out early), then Roughnecks on energy; fighters
-- as enemy air is seen; one Blink after the 4th Banshee.  The eco (spots planner) runs everything else.
--
-- Modules (each file's header says more), included ONCE here (VFS.Include re-runs a file: one copy = one state):
--   intel.lua       enemy records (fogged), threat grids (every weapon that hits air / ground, commanders included), bases, stale areas
--   model.lua       the strike model: weapon stats per def, expected damage / losses of a strike, bail rule
--   production.lua  the army labs' queues (S.labHold "army"), the T2 air plant, S.armyReserveM, the AIR group (solars, repairs)
--   gunships.lua    Banshee and Roughneck strike squads chosen by the model
--   ticks.lua       Ticks: exposed targets only
--   front.lua       Centurions, the walking front commanders (radar, repair), forward bot labs, front rez bots
--   drop.lua        the commander drop
--   air.lua         fighters and the scout
--   dgun.lua        enemy D-gun shots tracked (10 Hz, A.Dodge): units in a shot's path step aside just enough
-- Ownership: the army's units are tasks.Reserve("army:<role>") from UnitCreated (so the planner, labs.lua, logistics and reclaim leave them).
-- Rows: "[ARMY] ..." (army_report.py).
-- MODULES (2026-12-15, DUEL_v2): cfg.army.MODULES = { "intel", "model", ... } runs only those modules (each New(A) is A[name]; files
-- in spots/army/ not in the default list are loaded on demand).  Unset = the default list (BANSHEE_DROP), built as before.
--
--   local AR = VFS.Include("LuaUI/Widgets/bar_framework/spots/army/army.lua")
--   AR.Configure(cfg.army, name)  ;  local A = AR.New(S)  ;  A.Init(f)  ;  A.Tick(f) (2 Hz)  ;  A.Fast(f) (6 Hz)
--   A.UnitCreated(uid, def, builder)  ;  A.UnitFinished(uid, def)  ;  A.UnitDestroyed(uid, def, team, attacker, attackerDef, attackerTeam)
local BC  = VFS.Include("LuaUI/Widgets/bar_framework/bot_config.lua")
local CAT = VFS.Include("LuaUI/Widgets/bar_framework/spots/catalog.lua")

local M = {}

local NAMES = { "intel", "model", "production", "gunships", "ticks", "front", "drop", "air", "dgun" }
M.MODS = {}
for _, n in ipairs(NAMES) do M.MODS[n] = VFS.Include("LuaUI/Widgets/bar_framework/spots/army/" .. n .. ".lua") end

M.CFG = {
    ROW_EVERY = 300,     -- frames between [ARMY] rows
    FLEE_R    = 1000,    -- an enemy commander's death blast (AoE 700 + margin): our aircraft this close fly straight on ...
    FLEE_TO   = 1500,    -- ... this far ...
    FLEE_S    = 3,       -- ... for this long
    -- WAR (2026-12-25; true, or a table of bar_framework/war_state.lua's M.CFG keys): the shared state (A.war, nil = off).  The lanes, strikes, drop and
    -- Tick pairs post what they do; lanes, strikes, the drop and the Ticks prefer bases the others are attacking, and Centurions near a commander count
    -- everything else fighting it.  A NEW ARMY MODULE posts and asks too (tests/check_war_state.py).
    WAR       = false,
    WAR_DEF_R = 900,     -- (enemy ground value this close to a base defends it)
}

-- the kinds the army owns from birth, wherever they come from
M.ARMY_KINDS = { gunship = true, gunship2 = true, fig = true, fig2 = true, abductor = true, cent = true, pawn = true, tick = true, scout = true,
                 rascal = true, incisor = true, pounder = true, wolverine = true, brute = true }        -- (the DUEL_v2 vehicles)
M.USE = NAMES

function M.Configure(cfg, name)
    cfg = cfg or {}
    BC.Apply("spots.army", M.CFG, cfg.core, name)
    if cfg.MODULES then
        M.USE = cfg.MODULES
        for _, n in ipairs(M.USE) do
            if not M.MODS[n] then M.MODS[n] = VFS.Include("LuaUI/Widgets/bar_framework/spots/army/" .. n .. ".lua") end
        end
    end
    for _, n in ipairs(M.USE) do
        local m = M.MODS[n]
        if m.CFG then BC.Apply("spots.army." .. n, m.CFG, cfg[n], name) end
    end
end

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

-- what a unit is, for the kill / loss ledger (the same classes as the replay study: energy, mex, bp, lab, def, army, com, other)
local CLASS = {}
local function ClassOf(def)
    local c = CLASS[def]
    if c then return c end
    local d = UnitDefs[def]
    if not d then return "other" end
    local n = d.name or ""
    local armed = #(d.weapons or {}) > 0
    local mobile = (d.speed or 0) > 0
    if d.customParams and d.customParams.iscommander then c = "com"
    elseif (d.extractsMetal or 0) > 0 then c = "mex"
    elseif (d.energyMake or 0) > 0 or (d.windGenerator or 0) > 0 or (d.tidalGenerator or 0) > 0 or n:find("solar") or n:find("makr") then c = "energy"
    elseif d.isFactory then c = "lab"
    elseif d.isBuilder then c = "bp"
    elseif armed and not mobile then c = "def"
    elseif armed or mobile then c = "army"
    else c = "other" end
    CLASS[def] = c
    return c
end
M.ClassOf = ClassOf
local LEDGER = { "energy", "mex", "bp", "lab", "def", "army", "com" }

function M.New(S)
    local C = M.CFG
    local A = { S = S, units = {}, byKind = {}, made = {}, lost = {}, kills = {}, killV = {}, lostV = {}, orders = {}, ordersF = {},
                ledK = {}, ledL = {}, ledKn = {}, ledLn = {},
                milestones = {}, flee = {}, enemyComsDead = 0, owner = {} }
    A.model = M.MODS.model
    A.D = D

    function A.Log(s) Spring.Echo("[ARMY] " .. s) end
    function A.Clock(f) return S.Clock(f or S.frame) end
    function A.Milestone(name, extra)
        if A.milestones[name] then return end
        A.milestones[name] = S.frame
        A.Log(string.format("milestone %s %s%s", name, A.Clock(), extra and (" " .. extra) or ""))
    end
    function A.Valid(u) return u and Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) end
    function A.Pos(u) local x, _, z = Spring.GetUnitPosition(u); return x, z end
    function A.HpFrac(u)
        local hp, mx = Spring.GetUnitHealth(u)
        return (hp and mx and mx > 0) and hp / mx or 0, hp or 0
    end
    function A.Ground(x, z) return Spring.GetGroundHeight(x, z) or 0 end
    -- order a unit only when its job changes (key), or again after `again` frames (a moving target)
    function A.Order(u, key, cmd, params, opts, again)
        local f = S.frame
        if A.orders[u] == key and f - (A.ordersF[u] or 0) < (again or 1e9) then return false end
        A.orders[u], A.ordersF[u] = key, f
        Spring.GiveOrderToUnit(u, cmd, params or {}, opts or {})
        return true
    end
    function A.Forget(u) A.orders[u] = nil end
    function A.MoveTo(u, key, x, z, again)
        return A.Order(u, key, CMD.MOVE, { x, A.Ground(x, z), z }, {}, again)
    end
    function A.Own(u, role)
        A.owner[u] = role
        S.tasks.Reserve(u, "army:" .. role)
    end
    function A.Release(u)
        A.owner[u] = nil
        if S.tasks.ReservedBy(u) and tostring(S.tasks.ReservedBy(u)):sub(1, 5) == "army:" then S.tasks.Unreserve(u) end
    end
    function A.List(kind)
        local out = {}
        for u in pairs(A.byKind[kind] or {}) do if A.Valid(u) then out[#out + 1] = u end end
        table.sort(out)
        return out
    end
    function A.Count(kind) local n = 0; for u in pairs(A.byKind[kind] or {}) do if A.Valid(u) then n = n + 1 end end; return n end
    function A.IsArmyLab(lab) return S.labHold[lab] == "army" end
    -- aircraft fleeing a death blast are left alone by the modules until the flee ends
    function A.Fleeing(u) return A.flee[u] and S.frame < A.flee[u] end
    function A.Value(def)
        local d = UnitDefs[def]
        return d and ((d.metalCost or 0) + (d.energyCost or 0) / 60) or 0
    end

    -- WAR: post a group's operation (units = a list); the value of one enemy place to a module because the others go there (1 = nobody, or WAR off)
    function A.Post(key, owner, domain, phase, units, tx, tz, strike)
        if not A.war then return end
        local x, z, n, v, sp, set = 0, 0, 0, 0, nil, {}
        for _, u in ipairs(units) do
            local ux, uz = A.Pos(u)
            local def = Spring.GetUnitDefID(u)
            if ux and def then
                x, z, n, v, set[u] = x + ux, z + uz, n + 1, v + A.Value(def), true
                local s = UnitDefs[def].speed or 60
                if not sp or s < sp then sp = s end
            end
        end
        if n == 0 then A.war.Drop(key); return end
        A.war.Post(key, { owner = owner, domain = domain, phase = phase, strike = strike, x = x / n, z = z / n, tx = tx, tz = tz, value = v, speed = sp, units = set }, S.frame)
    end
    function A.Pull(x, z, domain, notKey) return A.war and A.war.Pull(x, z, domain, notKey) or 1 end

    local mods = {}
    function A.Init(f)
        A.ally = Spring.GetMyAllyTeamID()
        if M.USE ~= NAMES then              -- an explicit module list (DUEL_v2): intel first, model is a library (no New)
            A.intel = M.MODS.intel.New(A); mods[#mods + 1] = A.intel
            for _, n in ipairs(M.USE) do
                local m = M.MODS[n]
                if n ~= "intel" and n ~= "model" and m and m.New then A[n] = m.New(A); mods[#mods + 1] = A[n] end
            end
            A.model.Dump(A)
            A.Log(string.format("init %s team %d ally %d modules %s", A.Clock(f), S.team, A.ally, table.concat(M.USE, ",")))
            return
        end
        A.intel = M.MODS.intel.New(A);       mods[#mods + 1] = A.intel
        A.prod  = M.MODS.production.New(A);  mods[#mods + 1] = A.prod
        A.gun   = M.MODS.gunships.New(A);    mods[#mods + 1] = A.gun
        A.ticks = M.MODS.ticks.New(A);       mods[#mods + 1] = A.ticks
        A.front = M.MODS.front.New(A);       mods[#mods + 1] = A.front
        A.drop  = M.MODS.drop.New(A);        mods[#mods + 1] = A.drop
        A.air   = M.MODS.air.New(A);         mods[#mods + 1] = A.air
        A.dgun  = M.MODS.dgun.New(A);        mods[#mods + 1] = A.dgun
        if C.WAR and S.WG then
            local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(S.WG)
            A.war = W.Setup{ teamID = S.team, cfg = type(C.WAR) == "table" and C.WAR or nil }
            -- what is worth taking: the known bases; what holds one: the enemy ground army and guns round it, its commanders at their cost
            W.Candidates("army", function()
                local out = {}
                for _, b in ipairs(A.intel.Bases()) do if b.value > 0 then out[#out + 1] = { x = b.x, z = b.z, value = b.value } end end
                return out
            end)
            W.SetDefence(function(_, x, z)
                local v = 0
                for _, r in pairs(A.intel.rec) do
                    if r.x and not r.prior and (r.armed or r.kind == "com") and not (r.st and r.st.onlyAA) and D(r.x, r.z, x, z) < C.WAR_DEF_R then v = v + A.Value(r.def) end
                end
                return v
            end)
        end
        A.model.Dump(A)
        A.Log(string.format("init %s team %d ally %d", A.Clock(f), S.team, A.ally))
    end

    local function each(fn, ...)
        for _, m in ipairs(mods) do
            local h = m[fn]
            if h then
                local ok, err = pcall(h, ...)
                if not ok then Spring.Echo(string.format("[LUAERR] army %s: %s", fn, tostring(err))) end
            end
        end
    end

    function A.UnitCreated(uid, def, builder)
        local kind = CAT.KindOf(def)
        if kind and M.ARMY_KINDS[kind] then A.Own(uid, kind) end
        each("UnitCreated", uid, def, builder, kind)
    end

    function A.UnitFinished(uid, def)
        local kind = CAT.KindOf(def)
        if kind and (M.ARMY_KINDS[kind] or A.owner[uid]) then
            A.units[uid] = { kind = kind, def = def, born = S.frame }
            A.byKind[kind] = A.byKind[kind] or {}
            A.byKind[kind][uid] = true
            A.made[kind] = (A.made[kind] or 0) + 1
        end
        each("UnitFinished", uid, def, kind)
    end

    function A.UnitDestroyed(uid, def, team, attacker, adef, ateam)
        -- the ledger: every visible enemy death and every own loss, by class (value = metal + energy / 60; commanders counted)
        do
            local own = team == S.team
            if own or Spring.GetUnitAllyTeam(uid) ~= A.ally then
                local c = ClassOf(def)
                local V, N = own and A.ledL or A.ledK, own and A.ledLn or A.ledKn
                V[c] = (V[c] or 0) + A.Value(def)
                N[c] = (N[c] or 0) + 1
            end
        end
        if team == S.team then
            local u = A.units[uid]
            if u then
                A.lost[u.kind] = (A.lost[u.kind] or 0) + 1
                A.lostV[u.kind] = (A.lostV[u.kind] or 0) + A.Value(def)
                A.byKind[u.kind][uid] = nil
                A.units[uid] = nil
            end
            A.owner[uid] = nil
            A.orders[uid], A.ordersF[uid], A.flee[uid] = nil, nil, nil
            if u then
                local x, z = A.Pos(uid)
                -- raiders: the nearest enemy commander (seen now?) and whether intel had it (2026-12-12: Ticks still die to commanders)
                local extra = ""
                if (u.kind == "tick" or u.kind == "pawn") and x then
                    local best, bd
                    for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, 900) or {}) do
                        local ed = Spring.GetUnitDefID(e)
                        if ed and Spring.GetUnitAllyTeam(e) ~= A.ally and UnitDefs[ed].customParams and UnitDefs[ed].customParams.iscommander then
                            local ex, ez = A.Pos(e)
                            local d = ex and math.sqrt((ex - x) ^ 2 + (ez - z) ^ 2)
                            if d and (not bd or d < bd) then best, bd = e, d end
                        end
                    end
                    local rec = best and A.intel and A.intel.rec[best]
                    extra = best and string.format(" | com %d at %.0f, intel %s", best, bd, rec and string.format("age %.1fs", (S.frame - rec.f) / 30) or "none")
                        or " | no commander in sight"
                end
                A.Log(string.format("lost %s %d at %.0f,%.0f by %s %s%s", u.kind, uid, x or -1, z or -1,
                    (adef and UnitDefs[adef] and UnitDefs[adef].name) or "?", A.Clock(), extra))
            end
            each("OwnDestroyed", uid, def, u and u.kind)
            return
        end
        if Spring.GetUnitAllyTeam(uid) == A.ally then return end
        local x, z = A.Pos(uid)
        local ak = attacker and A.units[attacker] and A.units[attacker].kind
            or (attacker and Spring.GetUnitTeam(attacker) == S.team and (CAT.KindOf(Spring.GetUnitDefID(attacker) or -1) or "other"))
        if ak then
            A.kills[ak] = (A.kills[ak] or 0) + 1
            A.killV[ak] = (A.killV[ak] or 0) + A.Value(def)
        end
        local ud = UnitDefs[def]
        if ud and ud.customParams and ud.customParams.iscommander then
            A.enemyComsDead = A.enemyComsDead + 1
            A.Milestone("enemycom_" .. A.enemyComsDead, string.format("by %s at %.0f,%.0f", tostring(ak), x or -1, z or -1))
            if x then A.FleeFrom(x, z) end
        end
        if ud and ud.isFactory and ak then A.Log(string.format("killed lab %s by %s %s", ud.name, ak, A.Clock())) end
        -- (user 2026-12-12: "Get as many wind and solar kills as early as you can") one row per enemy energy building killed
        -- first kill in each enemy team's base (the replay: 7 0:57, 1 1:01, 5 / 16 1:37, 6 2:00, 12 2:31, 11 3:21, 13 4:09)
        do
            local tm = team
            A.firstHit = A.firstHit or {}
            if ak and tm and not A.firstHit[tm] then
                A.firstHit[tm] = S.frame
                A.Log(string.format("basehit %s team %d %s by %s", A.Clock(), tm, ud and ud.name or "?", ak))
            end
        end
        if ak and ClassOf(def) == "energy" then A.Log(string.format("ekill %s %s by %s", A.Clock(), ud and ud.name or "?", ak)) end
        each("EnemyDestroyed", uid, def, x, z, ak)
    end

    -- a commander's death blast: our aircraft near it fly straight on (they fly over a target after firing; turning back keeps them in it)
    function A.FleeFrom(x, z)
        for u, info in pairs(A.units) do
            if A.Valid(u) and UnitDefs[info.def].canFly and not Spring.GetUnitIsTransporting(u) then
                local ux, uz = A.Pos(u)
                if ux and D(ux, uz, x, z) < C.FLEE_R then
                    local vx, _, vz = Spring.GetUnitVelocity(u)
                    local l = math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2)
                    local dx, dz
                    if l > 0.5 then dx, dz = vx / l, vz / l else
                        local dd = math.max(1, D(ux, uz, x, z)); dx, dz = (ux - x) / dd, (uz - z) / dd
                    end
                    local tx, tz = ux + dx * C.FLEE_TO, uz + dz * C.FLEE_TO
                    Spring.GiveOrderToUnit(u, CMD.MOVE, { tx, A.Ground(tx, tz), tz }, {})
                    A.orders[u] = "flee"
                    A.flee[u] = S.frame + C.FLEE_S * 30
                end
            end
        end
    end

    local function row(f)
        local parts = {}
        for _, k in ipairs({ "gunship", "tick", "cent", "pawn", "gunship2", "fig", "fig2", "abductor", "scout", "rez",
                             "rascal", "incisor", "pounder", "wolverine", "brute" }) do
            local a, m, l, kl = A.Count(k), A.made[k] or 0, A.lost[k] or 0, A.kills[k] or 0
            if m > 0 or a > 0 then parts[#parts + 1] = string.format("%s %d/%d/%d k%d v%.0f", k, a, m, l, kl, A.killV[k] or 0) end
        end
        local r = S.res
        A.Log(string.format("row %s m %.0f +%.0f e %.0f +%.0f reserve %.1f enemycoms %d | %s | %s", A.Clock(f), r.m.cur, r.m.inc, r.e.cur, r.e.inc,
            S.armyReserveM or 0, A.enemyComsDead, table.concat(parts, " | "), A.drop and A.drop.State and A.drop.State() or ""))
    end

    -- [ARMY] ledger <clock> kills energy=V/n ... | lost ...   once a minute, cumulative
    local function ledger(f)
        local function part(V, N)
            local p, eco = {}, 0
            for _, c in ipairs(LEDGER) do
                p[#p + 1] = string.format("%s=%.0f/%d", c, V[c] or 0, N[c] or 0)
                if c == "energy" or c == "mex" or c == "bp" or c == "lab" then eco = eco + (V[c] or 0) end
            end
            return string.format("eco=%.0f ", eco) .. table.concat(p, " ")
        end
        A.Log(string.format("ledger %s kills %s | lost %s", A.Clock(f), part(A.ledK, A.ledKn), part(A.ledL, A.ledLn)))
    end

    function A.Tick(f)
        if A.war and f % 30 < 15 then
            local ok, err = pcall(A.war.Step, f)          -- (before every module: they ask it)
            if not ok then Spring.Echo("[LUAERR] army war_state: " .. tostring(err)) end
        end
        each("Tick", f)
        if f % C.ROW_EVERY < 15 then row(f) end
        if f % 1800 < 15 then ledger(f) end
    end

    function A.Fast(f)
        each("Fast", f)
    end

    function A.Dodge(f)
        if A.dgun then local ok, err = pcall(A.dgun.Dodge, f); if not ok then Spring.Echo("[LUAERR] army Dodge: " .. tostring(err)) end end
    end

    return A
end

return M
