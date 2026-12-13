-- bar_framework/spots/army/model.lua  (2026-12-11, BANSHEE_DROP: the strike model)
-- User 2026-12-11: "I lost more banshes than I think you should. Try and make some kind of model based on the hp of the banshs and hp for how
-- to kill llts or nettles."  What the replay showed (Banshee hp polled each second with the enemies near): nearly all the damage came while
-- within ~60-400 of an enemy COMMANDER (its laser hits aircraft, ~100-200 hp/s); two died to a commander's death blast; an LLT does ~11 air
-- dps (no threat), a Nettle / Thistle ~68 at 765.  So every weapon that can hit air counts, commanders above all.
--
-- A strike: n gunships fly to an attack point (their own range short of the first target), kill a list of targets in order, fly out.
--   Each enemy weapon covering the attack point does  K[class] x air dps x (time inside its range: 2 x its range / our speed, in and out
--     + the time until we kill it, or the whole time on target if we do not)
--   time on target = sum over targets of hp / (n x our dps vs it) + RETARGET_S each
--   expected losses: the damage walks our hp list weakest first (focus fire kills one at a time)
--   value = what the targets are worth (metal + energy / 60, x the caller's weights); cost = damage / hp x unit cost (damage is metal lost
--     or repair time; a loss is the whole unit)
--   accept: losses <= LOSS_CAP and value >= VALUE_BAR x cost
-- K[com | aa | mobile | other] calibrate it (army_report.py fits them from the [ARMY] strike rows: predicted vs taken).
-- Ground units (Ticks, Centurions) use the same weapon stats: Safe(x, z) = no ground weapon's range + pad covers the point.
--
--   local MD = VFS.Include(...)   (army.lua includes it once; A.model)
--   MD.Stats(def)                    -> { hp, speed, cost, dpsA, rA, dpsG, rG, cls, dgun = { wi, range, dmg, reload, energy } | nil }
--   MD.Plan(sqDef, hpList, ax, az, targets, threats) -> { dmg, losses, t, value, cost, killed }
--   MD.Accept(plan)                  -> true | false
--   MD.Incoming(threats)             -> K-weighted air dps of a threat list (the bail rule's prediction)
local M = {}

M.CFG = {
    K          = { com = 1.0, aa = 1.0, mobile = 1.0, other = 1.0 },
    PAD        = 60,      -- a threat covers a point within its range + this (+ the record's position uncertainty)
    TRAVEL_K   = 1.0,     -- time inside a threat's range on the way in and out = TRAVEL_K x 2 x range / speed
    RETARGET_S = 0.7,     -- seconds lost between two targets
    LOSS_CAP   = 0.5,     -- a strike may expect to lose at most this many units ...
    VALUE_BAR  = 2.0,     -- ... and must be worth this x what it costs
    MIN_COST   = 20,      -- (a strike that costs nothing still needs value over this x VALUE_BAR)
    KILL_FIRST_S = 6,     -- a non-commander threat covering the attack point that we kill in this long is killed first
    DGUN_PAD   = 30,     -- an enemy commander's D-gun reaches gunships too (game 2: 4 Banshees one-shot at ~-15000 hp): inside its range + this ...
    DGUN_EVERY = 2.0,     -- ... it kills one unit every this many seconds (reload ~0.9 s, energy-limited)
    T_BAIL     = 2.5,     -- bail when hp < incoming dps x this + BAIL_MARGIN (covers the ~1 s order lag)
    BAIL_MARGIN = 60,
    PRED_BAIL_FRAC = 0.6, -- the PREDICTED dps counts for a bail only under this share of hp (game 1: full-hp Banshees went home on the
                          -- prediction alone -- every threat in reach does not shoot the same unit all the time)
}

local VTOL = Game and Game.armorTypes and (Game.armorTypes.vtol or Game.armorTypes.VTOL)
local cache = {}

-- weapon stats per def: air / ground dps and range, the D-gun (manual fire) on its own
function M.Stats(def)
    local s = cache[def]
    if s ~= nil then return s or nil end
    local d = def and UnitDefs[def]
    if not d then cache[def] = false; return nil end
    local cp = d.customParams or {}
    s = { name = d.name, hp = d.health or 1, speed = d.speed or 0, cost = (d.metalCost or 0) + (d.energyCost or 0) / 60,
          dpsA = 0, rA = 0, dpsG = 0, rG = 0, air = d.canFly and true or false, static = (d.speed or 0) == 0, onlyAA = true }
    local any = false
    for wi, w in ipairs(d.weapons or {}) do
        local wd = w.weaponDef and WeaponDefs[w.weaponDef]
        if wd then
            local only = w.onlyTargets or {}
            local dm = wd.damages or {}
            local dg = dm.default or dm[0] or 0
            local da = (VTOL and dm[VTOL]) or dg
            local shots = (wd.salvoSize or 1) * (wd.projectiles or 1) / math.max(0.1, wd.reload or 1)
            local r = wd.range or 0
            if wd.manualFire or (wd.customParams and wd.customParams.manualfire) then
                s.dgun = { wi = wi, range = r, dmg = dg, reload = wd.reload or 1, energy = wd.energyCost or 0 }
            elseif not wd.paralyzer then
                local hitsAir, hitsGnd
                if only.vtol then hitsAir, hitsGnd = true, false
                else
                    hitsAir = not (only.surface or only.notair)
                    hitsGnd = wd.canAttackGround ~= false
                end
                if wd.type == "AircraftBomb" or wd.type == "TorpedoLauncher" then hitsAir = false end
                if hitsGnd then s.dpsG = s.dpsG + dg * shots; s.rG = math.max(s.rG, r); s.onlyAA = false end
                if hitsAir then s.dpsA = s.dpsA + da * shots; s.rA = math.max(s.rA, r); any = true end
            end
        end
    end
    if not any then s.onlyAA = false end
    if cp.iscommander then s.cls = "com"
    elseif s.onlyAA then s.cls = "aa"
    elseif not s.static then s.cls = "mobile"
    else s.cls = "other" end
    cache[def] = s
    return s
end

-- K-weighted air dps of the threats covering a point (threats = list of intel records with .def)
function M.Incoming(threats)
    local K, dps = M.CFG.K, 0
    for _, t in ipairs(threats) do
        local st = M.Stats(t.def)
        if st then dps = dps + (K[st.cls] or 1) * st.dpsA end
    end
    return dps
end

-- targets: ordered list of { u, def, x, z, value, hp }  (the caller's order; covering threats we can kill fast are put first here)
-- threats: intel records covering the attack point (air weapons); hpList: our units' current hp, any order
function M.Plan(sqDef, hpList, ax, az, targets, threats)
    local C, K = M.CFG, M.CFG.K
    local me = M.Stats(sqDef)
    local n = #hpList
    if not me or n == 0 or me.dpsG <= 0 then return nil end
    local dps = n * me.dpsG
    local speed = math.max(30, me.speed)
    -- the kill list: fast-killable threats covering the point (not commanders: they are never the target of a gunship strike) first
    local list, inList = {}, {}
    for _, t in ipairs(threats) do
        local st = M.Stats(t.def)
        local hp = t.hp or (st and st.hp) or 1
        if st and st.cls ~= "com" and hp / dps <= C.KILL_FIRST_S and not inList[t.u] then
            list[#list + 1] = { u = t.u, def = t.def, hp = hp, value = t.value or 0, threat = true }
            inList[t.u] = true
        end
    end
    for _, t in ipairs(targets) do
        if not inList[t.u] then list[#list + 1] = t; inList[t.u] = true end
    end
    local tAt, killAt, value = 0, {}, 0
    for _, t in ipairs(list) do
        tAt = tAt + (t.hp or 1) / dps + C.RETARGET_S
        killAt[t.u] = tAt
        value = value + (t.value or 0)
    end
    local dmg, dgunKills = 0, 0
    for _, t in ipairs(threats) do
        local st = M.Stats(t.def)
        if st and st.dpsA > 0 then
            local stay = killAt[t.u] or tAt
            -- (user 2026-12-11: "too afraid of coms ... it does not take that long to kill winds") the distance from the threat to the
            -- attack point decides: the way in / out costs only the part inside its range, the time on target only if the point is in range
            local dpt = (t.x and ax) and math.sqrt((t.x - ax) ^ 2 + (t.z - az) ^ 2) or 0
            local depth = math.max(0, st.rA + C.PAD - dpt)
            local travel = C.TRAVEL_K * 2 * math.min(depth, st.rA) / speed
            if dpt > st.rA then stay = 0 end
            dmg = dmg + (K[st.cls] or 1) * st.dpsA * (travel + stay)
            if st.dgun and t.x and ax then
                local dx, dz = t.x - ax, t.z - az
                if dx * dx + dz * dz < (st.dgun.range + C.DGUN_PAD + (t.unc or 0)) ^ 2 then
                    dgunKills = dgunKills + (stay + 2 * st.dgun.range / speed) / C.DGUN_EVERY
                end
            end
        end
    end
    dgunKills = math.min(dgunKills, n)
    dmg = dmg + dgunKills * me.hp
    -- losses: weakest first
    local hs = {}
    for i, h in ipairs(hpList) do hs[i] = h end
    table.sort(hs)
    local left, losses = dmg, 0
    for _, h in ipairs(hs) do
        if left >= h then losses = losses + 1; left = left - h
        else losses = losses + left / h; break end
    end
    local cost = dmg / math.max(1, me.hp) * me.cost
    return { dmg = dmg, losses = losses, t = tAt, value = value, cost = cost, n = n, list = list, dgun = dgunKills }
end

function M.Accept(p)
    local C = M.CFG
    return p ~= nil and p.losses <= C.LOSS_CAP and p.value >= C.VALUE_BAR * math.max(p.cost, C.MIN_COST)
end

-- the bail rule: leave when hp cannot take another T_BAIL seconds of the worse of measured and predicted incoming dps
function M.ShouldBail(hp, measured, predicted, frac)
    local C = M.CFG
    local dps = measured or 0
    if (frac or 0) < C.PRED_BAIL_FRAC then dps = math.max(dps, predicted or 0) end
    return dps > 5 and hp < dps * C.T_BAIL + C.BAIL_MARGIN
end

-- init: the numbers the model uses for the units that matter (check against the replay: corllt air 10.7 / 435, Nettle ~68 / 765)
function M.Dump(A)
    local out = {}
    for _, n in ipairs({ "armkam", "armbrawl", "armflea", "armwar", "armdfly", "armcom", "corcom", "armllt", "corllt", "armrl", "corrl",
                         "armcir", "cormadsam", "armjeth", "corcrash", "corak", "armpw", "corveng", "armfig", "corbw", "corhllt", "armbeamer" }) do
        local d = UnitDefNames and UnitDefNames[n]
        local s = d and M.Stats(d.id)
        if s then
            out[#out + 1] = string.format("%s hp%d sp%.0f los%.0f air %.0f/%.0f gnd %.0f/%.0f %s%s", n, s.hp, s.speed,
                d.losRadius or d.sightDistance or -1, s.dpsA, s.rA, s.dpsG, s.rG, s.cls,
                s.dgun and string.format(" dgun %.0f@%.0f r%.1f e%.0f", s.dgun.dmg, s.dgun.range, s.dgun.reload, s.dgun.energy) or "")
        end
    end
    A.Log("model " .. table.concat(out, " | "))
end

return M
