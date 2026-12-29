-- bar_framework/early_pair.lua  (unit_runtime EARLY_PAIR; nil = off)
-- The early Grunt raiders.  2026-12-14, user:
--   "Raid if they are caught lacking.  I just tried to stay out of range of any nanos and enemy units and just killed what I could."
--   "Skip the scouting part ... just go straight to raiding.  Try to keep the grunts away from mexes and wind: when they die they deal damage
--    and hurt the grunts.  Also try and have the grunts get flanking damage, attack from different angles to get more dps ... Don't use attack
--    command, use set target and move around ... ground units should never be using attack command."
--   "The extra grunts should not join the ones [already out]: they go to different spots around the base, or at least try to."
--
-- The first N units of type UNIT (CORE_v5: the starter lab's early Grunts, macro EARLY_SCOUTS: 2 at ~2:25, then 2 every 30 s to 4:00) are this
-- module's for the whole game (army_broker Reserve, role EARLY_PAIR, RAID priority).  They form SQUADS of SQUAD_N in the order they are built
-- (the first two are squad 1, the next two squad 2 ...).  Each squad, every EVERY frames:
--   1 EVADE   armed enemies in sight worth more than the squad (start FIGHT_RATIO, keep KEEP_RATIO, hp-weighted): every unit MOVEs out.
--   2 FIGHT   weaker armed enemies in sight: SET_TARGET the nearest, every unit MOVEs to its own spot round it (flanking).
--   3 RAID    the best target with safe firing spots: cons x CON_W, mexes x MEX_W, other eco x ECO_W, value over distance, no fresh armed enemy
--             within GUARD_R, and x SPREAD_W when another squad's target is within SPREAD_R (squads take different parts of the base).
--             SET_TARGET it, every unit MOVEs to its own firing spot on a ring at FIRE_FRAC x range round it, spread over the safe part of the
--             ring (different angles: flanking bonus).
--   4 GO      nothing known to raid: MOVE to a safe spot by the enemy start, each squad on its own side of it.
-- Always: a unit standing in a danger zone or a death blast steps out of it.
--   Danger zones: known enemy armed units (weapon range + SAFE, + MOBILE_EXTRA mobile, + CMD_EXTRA the commander) and enemy nano turrets (build
--   range + NANO_MARGIN).  Weak mobile units (scouts, or worth under FIGHT_RATIO x a squad) make no zone: squads fight them.
--   Death blasts: every enemy building's deathExplosion radius + BLAST_MARGIN (a dying mex / wind hurts what stands next to it).
-- Orders: MOVE through army_broker; SET_TARGET (BAR's unit_target_on_the_move) sent directly on a change.  Never ATTACK.
-- O(squads x (enemy records + ring points)) per tick.  [EP] rows when a squad's mode or target changes (log channel EP).
local LOG_EP = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/log.lua").On("EP")
local BC = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/bot_config.lua")
local M = {}

M.CFG = {
    UNIT         = "corak",
    N            = 8,        -- units the module takes in all
    SQUAD_N      = 2,        -- units per squad (in the order they are built) ...
    SQUADS       = false,    -- ... or squad sizes in order, e.g. { 2, 6 } (user 2026-12-14: "1 group of two and the rest join as a group of 6 so
                             -- they can actually fight things"); past the list, SQUAD_N
    EVERY        = 15,       -- frames between decisions (2 Hz)
    SAFE         = 120,      -- elmos kept outside an enemy weapon's range
    MOBILE_EXTRA = 150,      -- ... more for mobile units (they close in)
    CMD_EXTRA    = 250,      -- ... more for the commander (D-gun, it walks at you)
    NANO_MARGIN  = 100,      -- elmos kept outside an enemy nano turret's build range
    BLAST_MARGIN = 40,       -- elmos kept outside an enemy building's death blast (mex / wind / solar: radius 90)
    SIGHT_R      = 800,      -- armed enemies in sight within this of a squad are weighed for EVADE / FIGHT
    FIGHT_RATIO  = 0.6,      -- start a fight only while what is in sight (hp-weighted) <= this x the squad (hp-weighted) ...
    KEEP_RATIO   = 1.1,      -- ... keep fighting until it is worth more than this x ours (no fight / evade flipping)
    GUARD_R      = 700,      -- a raid target with a fresh armed enemy (not a scout) this close is not "caught lacking"
    SPREAD_R     = 500,      -- a squad picks a target at least this far from every other squad's target while there is one (squads take
                             -- different parts of the base; game 2026-12-14: with a x0.15 score penalty inside 1200 three squads took the
                             -- same con -- an early base is smaller than 1200, so the penalty hit every target alike)
    FRESH        = 450,      -- frames a mobile record's position counts as known
    FIRE_FRAC    = 0.88,     -- firing spots stand this x our weapon range from the target
    RING_N       = 24,       -- candidate spots on the ring
    CON_W = 3.0, MEX_W = 2.0, ECO_W = 1.2, OTHER_W = 0.6,
    STICKY       = 1.3,      -- a squad keeps its target unless another scores this x better
}
local C = M.CFG

local ARMY, EI, MM, UQ
local allyID
local CMD_MOVE = 10
local CMD_SET_TARGET, CMD_CANCEL_TARGET = 34923, 34924
do
    local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
    if gc then CMD_SET_TARGET, CMD_CANCEL_TARGET = gc.UNIT_SET_TARGET or CMD_SET_TARGET, gc.UNIT_CANCEL_TARGET or CMD_CANCEL_TARGET end
end
local squads = {}                   -- array of { id, units = { [uid] = true }, mode, target }
local squadOf = {}                  -- [uid] = squad
local taken = 0
local setT = {}                     -- [uid] = the target its SET_TARGET is on
local unitDefID
local blastOf = {}                  -- [defID] = death blast radius
local S = { range = 215, unitValue = 55 }

local function Log(frame, fmt, ...)
    if LOG_EP then Spring.Echo(string.format("[EP] %d:%02d " .. fmt, math.floor(frame / 1800), math.floor(frame / 30) % 60, ...)) end
end
local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.Init(o)
    ARMY, EI, MM, UQ, allyID = o.ARMY, o.EI, o.MM, o.UQ, o.allyID
    BC.Apply("early_pair", C, o.cfg, o.label)
    local ud = UnitDefNames and UnitDefNames[C.UNIT]
    if ud then
        unitDefID = ud.id
        S.range = (UQ and UQ.max_weapon_range and UQ.max_weapon_range(ud.id)) or 215
        S.unitValue = (ud.metalCost or 0) + (ud.energyCost or 0) / 70
    end
end

-- the radius a building's death explosion hurts (its deathExplosion weapon's area of effect)
local function BlastR(defID)
    local r = blastOf[defID]
    if r then return r end
    r = 0
    local d = UnitDefs[defID]
    local name = d and d.deathExplosion
    local wd = name and WeaponDefNames and WeaponDefNames[string.lower(name)]
    if wd then r = wd.damageAreaOfEffect or 0 end
    blastOf[defID] = r
    return r
end

function M.Take(uid, defID)
    if not unitDefID or defID ~= unitDefID or taken >= C.N then return false end
    taken = taken + 1
    local sq = squads[#squads]
    local size = sq and ((C.SQUADS and C.SQUADS[sq.id]) or C.SQUAD_N)
    if not sq or sq.n >= size then
        sq = { id = #squads + 1, units = {}, n = 0 }
        squads[#squads + 1] = sq
    end
    sq.units[uid], sq.n = true, sq.n + 1
    squadOf[uid] = sq
    ARMY.Reserve(uid, "EARLY_PAIR")
    Log(Spring.GetGameFrame(), "unit %d joins squad %d (%d taken of %d)", uid, sq.id, taken, C.N)
    return true
end

function M.Lost(uid)
    local sq = squadOf[uid]
    if sq then
        sq.units[uid], squadOf[uid], setT[uid] = nil, nil, nil
        if ARMY.Unreserve then ARMY.Unreserve(uid) end
        Log(Spring.GetGameFrame(), "unit %d of squad %d lost", uid, sq.id)
    end
end
function M.Owns(uid) return squadOf[uid] ~= nil end

-- danger zones { x, z, r } and death blasts { x, z, r }
local function Zones(frame, squadV)
    local zones, blasts = {}, {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        local weak = c.mobile and not c.commander and (c.scout or c.value < C.FIGHT_RATIO * squadV)
        if c.hitsGnd and not c.aaOnly and not weak and (not c.mobile or frame - rec.frame <= C.FRESH) then
            local r = (c.range or 0) + C.SAFE
            if c.mobile then r = r + C.MOBILE_EXTRA end
            if c.commander then r = math.max(r, 300 + C.SAFE) + C.CMD_EXTRA end
            zones[#zones + 1] = { x = rec.x, z = rec.z, r = r }
        end
        if not c.mobile then
            local b = BlastR(rec.defID)
            if b > 0 then blasts[#blasts + 1] = { x = rec.x, z = rec.z, r = b + C.BLAST_MARGIN } end
        end
    end
    for _, rec in ipairs(EI.EcoRecords()) do
        local c = rec.c
        if not c.mobile then
            if c.builder and not c.factory then        -- a nano turret
                local d = UnitDefs[rec.defID]
                zones[#zones + 1] = { x = rec.x, z = rec.z, r = ((d and d.buildDistance) or 400) + C.NANO_MARGIN }
            end
            local b = BlastR(rec.defID)
            if b > 0 then blasts[#blasts + 1] = { x = rec.x, z = rec.z, r = b + C.BLAST_MARGIN } end
        end
    end
    return zones, blasts
end
local function Depth(zones, x, z)
    local worst, wz = 0, nil
    for i = 1, #zones do
        local zn = zones[i]
        local d = zn.r - Dist(x, z, zn.x, zn.z)
        if d > worst then worst, wz = d, zn end
    end
    return worst, wz
end
local function Safe(zones, blasts, x, z) return Depth(zones, x, z) <= 0 and Depth(blasts, x, z) <= 0 end

local function Members(sq)
    local list, cx, cz = {}, 0, 0
    for uid in pairs(sq.units) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then list[#list + 1] = { uid = uid, x = x, z = z }; cx, cz = cx + x, cz + z else sq.units[uid] = nil end
    end
    if #list == 0 then return nil end
    return list, cx / #list, cz / #list
end

-- DETOUR (game 2026-12-14: 3 of 8 Grunts were reclaimed by enemy nanos -- the firing spots were safe, the straight walk to them was not):
-- the first danger zone the straight line from (ux, uz) to (x, z) crosses -> a point beside it, on the side the unit is on
local detourZones = {}
local function Detour(ux, uz, x, z)
    local dx, dz = x - ux, z - uz
    local len = math.sqrt(dx * dx + dz * dz)
    if len < 50 then return x, z end
    local steps = math.floor(len / 80)
    for i = 1, steps do
        local px, pz = ux + dx * i / steps, uz + dz * i / steps
        for _, zn in ipairs(detourZones) do
            if (px - zn.x) ^ 2 + (pz - zn.z) ^ 2 < zn.r * zn.r and (ux - zn.x) ^ 2 + (uz - zn.z) ^ 2 >= zn.r * zn.r then
                -- perpendicular to the path, through the zone centre, on the unit's side of the line
                local nx, nz = -dz / len, dx / len
                local side = ((ux - zn.x) * nx + (uz - zn.z) * nz) >= 0 and 1 or -1
                return zn.x + nx * side * (zn.r + 80), zn.z + nz * side * (zn.r + 80)
            end
        end
    end
    return x, z
end
local function Move(frame, uid, x, z)
    local ux, _, uz = Spring.GetUnitPosition(uid)
    if ux then x, z = Detour(ux, uz, x, z) end
    x, z = MM.Clamp(x, z, 80)
    ARMY.Claim(ARMY.PRIO.RAID, uid, { role = "EARLY_PAIR", cmd = CMD_MOVE, x = x, z = z, urgent = true, route = false }, frame)
end
local function SetTarget(uid, tid)
    if setT[uid] == tid then return end
    if tid then Spring.GiveOrderToUnit(uid, CMD_SET_TARGET, { tid }, {})
    else Spring.GiveOrderToUnit(uid, CMD_CANCEL_TARGET, {}, {}) end
    setT[uid] = tid
end

local function InSight(cx, cz)
    local v, best, bd = 0, nil, nil
    for _, eid in ipairs(Spring.GetUnitsInCylinder(cx, cz, C.SIGHT_R) or {}) do
        if Spring.GetUnitAllyTeam(eid) ~= allyID then
            local defID = Spring.GetUnitDefID(eid)
            local c = defID and EI.Class and EI.Class(defID)
            if c and c.armed and c.hitsGnd and not c.aaOnly and not (UnitDefs[defID] or {}).canFly then
                local ex, _, ez = Spring.GetUnitPosition(eid)
                if ex then
                    local hp, mhp = Spring.GetUnitHealth(eid)
                    local f = (hp and mhp and mhp > 0) and math.max(0.2, hp / mhp) or 1
                    v = v + (c.commander and 3000 or c.value * f)
                    local d = Dist(cx, cz, ex, ez)
                    if not bd or d < bd then best, bd = eid, d end
                end
            end
        end
    end
    return v, best
end

-- the safe spots on a ring of radius r round (tx, tz)
local function SafeRing(zones, blasts, tx, tz, r)
    local out = {}
    for k = 0, C.RING_N - 1 do
        local a = k * 2 * math.pi / C.RING_N
        local px, pz = MM.Clamp(tx + math.cos(a) * r, tz + math.sin(a) * r, 80)
        if Safe(zones, blasts, px, pz) then out[#out + 1] = { x = px, z = pz, a = a } end
    end
    return out
end

-- one spot per unit, as far apart in angle as the safe spots allow, each unit to the nearest free spot (flanking; no single file)
local function Spread(list, spots)
    local n = #list
    if #spots == 0 then return nil end
    local pick = {}
    if #spots <= n then
        for i = 1, n do pick[i] = spots[((i - 1) % #spots) + 1] end
    else
        local step = #spots / n
        for i = 1, n do pick[i] = spots[math.floor((i - 1) * step) + 1] end
    end
    local out, used = {}, {}
    for _, u in ipairs(list) do
        local bi, bd
        for j, p in ipairs(pick) do
            if not used[j] then
                local d = Dist(u.x, u.z, p.x, p.z)
                if not bd or d < bd then bi, bd = j, d end
            end
        end
        if not bi then bi = 1 end
        used[bi] = true
        out[u.uid] = pick[bi]
    end
    return out
end

local function TargetWeight(c)
    if c.factory or c.commander then return 0 end
    if c.builder and c.mobile then return C.CON_W end
    if c.builder then return 0 end                 -- nanos: danger zones, not targets
    if c.mex then return C.MEX_W end
    if c.eco then return C.ECO_W end
    return C.OTHER_W
end

local function StepSquad(frame, sq, zones, blasts, fresh, picks)
    local list, cx, cz = Members(sq)
    if not list then return end
    local ourV = 0
    for _, u in ipairs(list) do
        local hp, mhp = Spring.GetUnitHealth(u.uid)
        ourV = ourV + S.unitValue * ((hp and mhp and mhp > 0) and math.max(0.2, hp / mhp) or 1)
    end
    local fireR = S.range * C.FIRE_FRAC
    local mode, why, tid, tx, tz

    local seenV, nearest = InSight(cx, cz)
    local limit = (sq.mode == "fight") and C.KEEP_RATIO or C.FIGHT_RATIO
    if seenV > limit * ourV then
        -- 1 EVADE: each unit straight away from the nearest armed enemy
        local ex, _, ez = Spring.GetUnitPosition(nearest)
        for _, u in ipairs(list) do
            local ux, uz = u.x - (ex or cx), u.z - (ez or cz)
            local d = math.max(1, math.sqrt(ux * ux + uz * uz))
            Move(frame, u.uid, u.x + ux / d * (C.SIGHT_R - d + 200), u.z + uz / d * (C.SIGHT_R - d + 200))
        end
        mode, why = "evade", string.format("armed in sight %.0f vs ours %.0f", seenV, ourV)
    else
        if nearest then
            -- 2 FIGHT: a weaker armed enemy in sight
            local ex, _, ez = Spring.GetUnitPosition(nearest)
            tid, tx, tz = nearest, ex, ez
            mode, why = "fight", string.format("%s in sight (%.0f vs ours %.0f)", (UnitDefs[Spring.GetUnitDefID(nearest) or -1] or {}).name or "?", seenV, ourV)
        else
            -- 3 RAID: the best target with safe firing spots, away from the other squads' targets
            local best, bs, bestAny, bsAny       -- best away from the other squads' targets, best overall (the fallback)
            for _, rec in ipairs(EI.EcoRecords()) do
                local c = rec.c
                local w = TargetWeight(c)
                if w > 0 and (not c.mobile or frame - rec.frame <= C.FRESH) then
                    local guarded = false
                    for i = 1, #fresh do
                        if Dist(rec.x, rec.z, fresh[i].x, fresh[i].z) <= C.GUARD_R then guarded = true; break end
                    end
                    if not guarded then
                        local s = w * c.value / (Dist(cx, cz, rec.x, rec.z) + 500)
                        if rec.uid == sq.target then s = s * C.STICKY end
                        local apart = true
                        for _, t in ipairs(picks) do
                            if t.uid == rec.uid or Dist(rec.x, rec.z, t.x, t.z) < C.SPREAD_R then apart = false; break end
                        end
                        if (apart and (not bs or s > bs)) or (not bsAny or s > bsAny) then
                            if #SafeRing(zones, blasts, rec.x, rec.z, fireR) > 0 then        -- (the ring test last: the costly part)
                                if apart and (not bs or s > bs) then best, bs = rec, s end
                                if not bsAny or s > bsAny then bestAny, bsAny = rec, s end
                            end
                        end
                    end
                end
            end
            -- nothing apart from the other squads' targets: the first squad takes the overall best, the others go to their own spot round the
            -- base (GO below) and find new targets there (game 2026-12-14: the fallback had all four squads on one mex at 4:03)
            if not best and #picks == 0 then best = bestAny end
            if best then
                tid, tx, tz = best.uid, best.x, best.z
                mode, why = "raid", string.format("%s %d at %d,%d", (UnitDefs[best.defID] or {}).name or "?", best.uid, best.x, best.z)
            end
        end
        if tid then
            -- every unit to its own safe spot round the target, SET_TARGET on it (never ATTACK)
            local assign = Spread(list, SafeRing(zones, blasts, tx, tz, fireR))
            for _, u in ipairs(list) do
                local p = assign and assign[u.uid]
                if p then Move(frame, u.uid, p.x, p.z)
                else   -- (FIGHT with no safe ring spot: hold off at range on our side of it)
                    local ux, uz = u.x - tx, u.z - tz
                    local d = math.max(1, math.sqrt(ux * ux + uz * uz))
                    Move(frame, u.uid, tx + ux / d * fireR, tz + uz / d * fireR)
                end
                if Spring.GetUnitPosition(tid) then SetTarget(u.uid, tid) end
            end
            picks[#picks + 1] = { x = tx, z = tz, uid = tid }
        else
            -- 4 GO: nothing known to raid -- a safe spot by the enemy start, each squad on its own side of it
            local fx, fz = MM.Foe()
            local spots = {}
            for _, k in ipairs({ 1, 2, 3, 4, 6 }) do
                spots = SafeRing(zones, blasts, fx, fz, 500 * k)
                if #spots > 0 then break end
            end
            if #spots > 0 then
                local p = spots[((sq.id - 1) * 7) % #spots + 1]      -- (squads spread round the ring)
                for i, u in ipairs(list) do Move(frame, u.uid, p.x + (i - 1) * 60, p.z) end
            end
            for _, u in ipairs(list) do SetTarget(u.uid, nil) end
            mode, why = "go", "enemy start"
        end
    end
    -- a unit standing in a danger zone or a death blast steps out of it (whatever its squad does)
    for _, u in ipairs(list) do
        local dz, zn = Depth(zones, u.x, u.z)
        local db, bn = Depth(blasts, u.x, u.z)
        local z = (dz > 0 and zn) or (db > 0 and bn) or nil
        if z then
            local ux, uz = u.x - z.x, u.z - z.z
            local d = math.max(1, math.sqrt(ux * ux + uz * uz))
            Move(frame, u.uid, z.x + ux / d * (z.r + 60), z.z + uz / d * (z.r + 60))
        end
    end
    if mode ~= sq.mode or ((mode == "raid" or mode == "fight") and tid ~= sq.target) then
        Log(frame, "squad %d %s (%d units): %s", sq.id, mode or "-", #list, why or "")
    end
    sq.mode, sq.target = mode, tid
end

function M.Step(frame)
    if frame % C.EVERY ~= 0 or not next(squadOf) or not (EI and MM and MM.Ready()) then return end
    local zones, blasts = Zones(frame, S.unitValue * C.SQUAD_N)
    detourZones = zones
    local fresh = {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        if rec.c.mobile and not rec.c.scout and frame - rec.frame <= C.FRESH then fresh[#fresh + 1] = rec end
    end
    local picks = {}       -- the targets squads have picked this tick (the next squads spread away from them)
    for _, sq in ipairs(squads) do StepSquad(frame, sq, zones, blasts, fresh, picks) end
end

return M
