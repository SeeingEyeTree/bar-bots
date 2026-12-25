-- bar_framework/shadow_net.lua  (unit_runtime SHADOW; nil = off)
-- Shadowing, 2026-12-15.  User: "you just have a scout move in the same direction the enemy units are heading and use stop commands to match
-- speed and stay out of vision of them"; "Main thing is 1 per group and to stay out of attack range of the enemy ... Get rid of the go back to
-- army at 40% hp."  (behaviors/shadow.lua, the old per-unit behaviour: stood still in its band, aimed where the enemy was, kept its own sight
-- distance, several on one enemy; no live bot used it.)
--
-- Every EVERY frames:
--   GROUPS   enemy_intel's armed ground groups (EI.Groups, seen within FRESH, worth MIN_V+).  For each: the centre and velocity of the units we
--            see now, its spread, the longest weapon range and sight among them.
--   ASSIGN   one shadow per group, at most MAX: a shadow keeps its group while one is within KEEP_R of where it was; free groups get the
--            nearest free scout (UNITS, ground scouts on no more important job: role in TAKE).  Taken scouts are reserved (army_broker
--            Reserve "SHADOW"); a scout with no group for LOST_S goes back (Unreserve / Release).
--   KEEP OFF the shadow stands at R from the group: outside its weapon range + RANGE_MARGIN (always), outside its sight + SIGHT_MARGIN when our
--            sight allows (R <= VIEW_FRAC x our sight), + the group's spread.  It holds its bearing from the group, so it rides alongside.
--   MOVE     to (where the group will be in LEAD_S) + R along that bearing.  Ahead of that spot along the group's heading by more than
--            AHEAD_STOP: it waits (MOVE onto itself) -- the speed match.
--   DANGER   any armed enemy we see whose weapon reaches within DANGER_MARGIN of the shadow: straight away from it, past its range.
--   LOST     the group is no longer seen: follow its last heading at its last speed for LOST_S, then the scout goes back.
-- No health retreat.  [SHD] rows on assignment / loss / danger.
local LOG_SHD = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("SHD")
local BC = VFS.Include("LuaUI/Widgets/bar_framework/bot_config.lua")
local M = {}

M.CFG = {
    UNITS         = { corfav = true, armfav = true },   -- the shadows (Rascal / Rover)
    MAX           = 4,
    EVERY         = 10,       -- frames between ticks (3 Hz)
    GROUP_R       = 450,      -- enemy_intel's group radius
    FRESH         = 300,      -- a group is followed only while it was seen this recently (frames)
    MIN_V         = 100,      -- a group worth less is not shadowed
    KEEP_R        = 900,      -- a shadow's group is the one within this of where it was last tick
    RANGE_MARGIN  = 120,      -- elmos kept outside the group's weapon range (always)
    SIGHT_MARGIN  = 60,       -- ... and outside its sight when our sight allows
    VIEW_FRAC     = 0.92,     -- the standoff stays within this share of our sight (so we keep seeing them)
    LEAD_S        = 2.0,      -- aim at where the group will be this many seconds on
    ORBIT_RAD_S   = 0.2,      -- (2026-12-15, user: "you want them to try and orbit the group to get an idea of the size, they were just following one
                              -- unit effectively so the bot misjudged the response needed") the bearing round the group turns this fast (radians/s);
                              -- shadows alternate direction.  0 = hold the bearing.
    AHEAD_STOP    = 60,       -- ahead of the spot along their heading by more than this: wait for them
    DANGER_MARGIN = 80,       -- an enemy whose range reaches within this of the shadow: run
    LOST_S        = 20,       -- s to follow a lost group's last heading before the scout goes back
    TAKE          = { SCOUT = true, SCOUT_CALL = true, WING = true, MUSTER = true, LINE = true, BLOB = true, HOME_GUARD = true },
    -- PARALLEL (2026-12-15, user: "Work on shadows not dying and following a group.  I think you need to take into considration the angle the
    -- scout is facing it is very fast but does not have the best turning speed so you want to try and run parrall so you can go in any direction
    -- easilly"; game t1g_35b: shadows stopped to match speed ("wait" = MOVE onto itself), the group caught up, and the shadow turned 180 degrees
    -- to run "straight away" -- and died turning):
    --   the shadow rides BESIDE the group: R out on its own side of the heading (perpendicular), level with the group's lead point, and it is
    --   always given a point FWD_LEAD ahead along the heading, so it runs parallel at speed; ahead of its spot by more than AHEAD_STOP it bends
    --   OUTWARD (OUT_BEND) instead of stopping; behind, it aims further ahead.  DANGER: of the escape directions (straight away, away +-50
    --   degrees, straight out to its side) the one nearest to where it faces now, that still opens the distance.  The orbit is off in this mode.
    --   false = the old rule.
    PARALLEL      = false,
    FWD_LEAD      = 320,      -- (cap) the point ahead along the heading ...
    FWD_S         = 1.5,
    -- LOST_PRED_S / LOST_R_MULT (2026-12-15, games t1g_37a / b: 10-12 shadows lost by 8:00 -- a lost shadow kept running down the group's last
    -- heading into it or the next one): while its group is out of sight the shadow's spot is predicted at most LOST_PRED_S on, and it keeps
    -- LOST_R_MULT x the standoff (it does not know where they are any more).
    LOST_PRED_S   = 6,
    LOST_R_MULT   = 1.5,
    -- POSTS (2026-12-15, game t1g_37b: every shadow was on the centre / south groups; 5 Incisors came down the north flank unseen until 1143 from
    -- the eco): { N = 3, FRAC = 0.42, SPREAD = 0.3 } -- free scouts (no group to shadow) hold posts on the approach lanes: FRAC of the way from
    -- our base to the enemy's, spread across the axis at -SPREAD / 0 / +SPREAD x the base distance (N of them).  A post scout is the first
    -- choice to shadow a group that shows up near it (then the post is refilled).  In danger it backs off toward home.  false = off.
    POSTS         = false,      -- ... = where our spot will be this many seconds on (the pace match: a fast scout is not sent past the group)
    OUT_BEND      = 260,
    FROM          = 0,        -- frame
    -- 2026-12-21 (studies/2026-12-21_scouting.md, user: "did the bot get the information it needs"): two games, 17 of 20 shadows died, most
    -- 0-2.5 min after taking a group 4-9k away near the enemy base; a shadow went back to its standoff spot the tick after a break-off and
    -- re-entered range again and again; the spot was measured from its own group only; five shadows sat inside one 12-Incisor blob.
    -- SAFE_SPOT { WIDE_S, WIDE_R }: after a break-off the standoff is WIDE_R wider for WIDE_S; every target point is pushed out of the range
    --   (+ RANGE_MARGIN) of every armed enemy we see, not just the shadowed group.  false = off.
    SAFE_SPOT     = false,
    -- BLOB_R: a group whose centre is this close to a shadowed group's is the same blob: no second shadow (an existing second one is freed).
    BLOB_R        = false,
    -- HOME_SKIP_R: a group this close to the enemy base is at home: not shadowed (the base walk sees it); a shadowed group that goes home
    --   frees its shadow.
    HOME_SKIP_R   = false,
    -- FIGHT_FREE { R_EXTRA, FRAC }: our armed units (not scouts) within the group's range + R_EXTRA worth FRAC x its value = our army has
    --   engaged it: the shadow's job is done, it is freed.
    FIGHT_FREE    = false,
    -- WALK { N, MARGIN, MIN_R, MAX_R, STEP }: N free scouts walk round the enemy base (first claim on free scouts, before the posts), outside
    --   every known enemy building (+ its weapon range) by MARGIN, so each lap counts their eco, labs and radar (enemy_intel remembers them).
    --   STEP = radians of bearing ahead of the walker's own.
    WALK          = false,
}
local C = M.CFG

local ARMY, EI, MM, UQ
local allyID, teamID
local CMD_MOVE = 10
local shadows = {}        -- [uid] = { g = { x, z, vx, vz }, lostF }
local posts = {}          -- POSTS: [i] = uid holding approach-lane post i
local unitDefs = {}       -- defID -> true
local nextF = 0

local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Log(frame, fmt, ...) if LOG_SHD then Spring.Echo("[SHD] " .. Clock(frame) .. " " .. string.format(fmt, ...)) end end
local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.Init(o)
    ARMY, EI, MM, UQ, allyID, teamID = o.ARMY, o.EI, o.MM, o.UQ, o.allyID, o.teamID
    BC.Apply("shadow_net", C, o.cfg, o.label)
    for name in pairs(C.UNITS) do local d = UnitDefNames and UnitDefNames[name]; if d then unitDefs[d.id] = true end end
end

local function Sight(defID)
    local d = UnitDefs[defID]
    return (d and (d.sightDistance or d.losRadius)) or 400
end
local function Range(defID) return (UQ and UQ.max_weapon_range and UQ.max_weapon_range(defID)) or 0 end

-- the live picture of one enemy_intel group: what we see of it now
local function Live(g)
    local cx, cz, vx, vz, n = 0, 0, 0, 0, 0
    local range, sight = g.range or 0, 0
    for _, uid in ipairs(g.uids or {}) do
        local x, _, z = Spring.GetUnitPosition(uid)
        local defID = Spring.GetUnitDefID(uid)
        if x and defID then
            local ux, _, uz = Spring.GetUnitVelocity(uid)
            cx, cz, n = cx + x, cz + z, n + 1
            vx, vz = vx + (ux or 0), vz + (uz or 0)
            range = math.max(range, Range(defID))
            sight = math.max(sight, Sight(defID))
        end
    end
    -- (2026-12-15, game: shadows "lost" their group a second after taking it -- the group was still in enemy_intel, just not in view):
    -- nothing of it in view -> enemy_intel's position, standing, a typical sight
    if n == 0 then
        return { x = g.x, z = g.z, vx = 0, vz = 0, n = g.n or 1, range = range, sight = math.max(sight, 350), spread = 0, value = g.value, unseen = true }
    end
    cx, cz, vx, vz = cx / n, cz / n, vx / n * 30, vz / n * 30      -- velocity in elmos per second (GetUnitVelocity is per frame)
    local spread = 0
    for _, uid in ipairs(g.uids or {}) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then spread = math.max(spread, Dist(x, z, cx, cz)) end
    end
    return { x = cx, z = cz, vx = vx, vz = vz, n = n, range = range, sight = sight, spread = spread, value = g.value }
end

-- armed enemies we see near (x, z) whose weapon reaches within DANGER_MARGIN of it: the nearest such, or nil
local function Danger(x, z)
    local worst, wd
    for _, eid in ipairs(Spring.GetUnitsInCylinder(x, z, 900, Spring.ENEMY_UNITS or -4) or {}) do
        if Spring.GetUnitAllyTeam(eid) ~= allyID then
            local defID = Spring.GetUnitDefID(eid)
            local d = defID and UnitDefs[defID]
            if d and not d.canFly and UQ.can_hit_ground and UQ.can_hit_ground(defID) then
                local ex, _, ez = Spring.GetUnitPosition(eid)
                if ex then
                    local over = Range(defID) + C.DANGER_MARGIN - Dist(x, z, ex, ez)
                    if over > 0 and (not wd or over > wd) then worst, wd = { x = ex, z = ez, r = Range(defID) }, over end
                end
            end
        end
    end
    return worst
end

-- SAFE_SPOT: (x, z) moved out of the range + RANGE_MARGIN of every armed ground enemy we see (two passes)
local function PushOut(x, z)
    for _ = 1, 2 do
        local moved = false
        for _, eid in ipairs(Spring.GetUnitsInCylinder(x, z, 900, Spring.ENEMY_UNITS or -4) or {}) do
            if Spring.GetUnitAllyTeam(eid) ~= allyID then
                local defID = Spring.GetUnitDefID(eid)
                local d = defID and UnitDefs[defID]
                if d and not d.canFly and UQ.can_hit_ground and UQ.can_hit_ground(defID) then
                    local ex, _, ez = Spring.GetUnitPosition(eid)
                    local need = Range(defID) + C.RANGE_MARGIN
                    local dd = ex and Dist(x, z, ex, ez)
                    if dd and dd < need then
                        if dd < 1 then x = x + need else x, z = ex + (x - ex) / dd * need, ez + (z - ez) / dd * need end
                        moved = true
                    end
                end
            end
        end
        if not moved then break end
    end
    return x, z
end

-- FIGHT_FREE: our armed (non-scout) value within r of (x, z)
local function OurArmedNear(x, z, r)
    local v = 0
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, teamID) or {}) do
        local defID = Spring.GetUnitDefID(uid)
        local d = defID and UnitDefs[defID]
        if d and d.weapons and #d.weapons > 0 and not d.isBuilding and not d.canFly and not (UQ.is_scout and UQ.is_scout(defID))
           and not unitDefs[defID] then v = v + (d.metalCost or 0) end
    end
    return v
end

-- WALK: how far out the base walk goes -- the farthest known enemy building from their base (+ its weapon range) + MARGIN, cached 2 s
local walkR, walkRF = nil, -1e9
local function WalkRadius(frame, fx, fz)
    local W = C.WALK
    if walkR and frame - walkRF < 60 then return walkR end
    local far = 0
    for _, rec in pairs(EI.Records and EI.Records() or {}) do
        local c = rec.c
        if c and not c.mobile and rec.x then
            local d = Dist(rec.x, rec.z, fx, fz)
            if d < (W.MAX_R or 3500) then far = math.max(far, d + (c.armed and (c.range or 0) or 0)) end
        end
    end
    walkR, walkRF = math.max(W.MIN_R or 1200, math.min(W.MAX_R or 3500, far + (W.MARGIN or 500))), frame
    return walkR
end
local walkers = {}        -- WALK: [i] = uid
local eligibleN = 0       -- groups seen last tick that a shadow may take (M.Want)

local function Order(frame, uid, x, z)
    x, z = MM.Clamp(x, z, 60)
    ARMY.Claim(ARMY.PRIO.SCOUT, uid, { role = "SHADOW", cmd = CMD_MOVE, x = x, z = z, urgent = true, route = false }, frame)
end

local function Free(uid, frame, why)
    shadows[uid] = nil
    if ARMY.Unreserve then ARMY.Unreserve(uid) end
    if ARMY.RoleOf(uid) == "SHADOW" then ARMY.Release(uid) end
    Log(frame, "scout %d back to its duties (%s)", uid, why)
end

function M.Step(frame)
    if frame < nextF or frame < C.FROM or not (EI and EI.Groups and MM and MM.Ready()) then return end
    nextF = frame + C.EVERY
    -- the groups we can see now
    local groups = {}
    for _, g in ipairs(EI.Groups(frame, C.GROUP_R, C.FRESH) or {}) do
        if not g.air and (g.armedValue or 0) >= C.MIN_V then
            local L = Live(g)
            if L then groups[#groups + 1] = L end
        end
    end
    -- the shadows keep their groups (nearest live group to where theirs was)
    local taken = {}
    for uid, sh in pairs(shadows) do
        if not Spring.GetUnitDefID(uid) then shadows[uid] = nil
        else
            local best, bd
            for i, g in ipairs(groups) do
                if not taken[i] then
                    local d = Dist(g.x, g.z, sh.g.x + sh.g.vx * C.EVERY / 30, sh.g.z + sh.g.vz * C.EVERY / 30)
                    if d <= C.KEEP_R and (not bd or d < bd) then best, bd = i, d end
                end
            end
            if best then taken[best] = uid; sh.g, sh.lostF = groups[best], nil
            elseif not sh.lostF then sh.lostF = frame; Log(frame, "scout %d lost its group at (%d, %d): follows its heading", uid, sh.g.x, sh.g.z) end
        end
    end
    -- BLOB_R / HOME_SKIP_R / FIGHT_FREE: shadows whose job is over
    local fx0, fz0 = MM.Foe()
    local kept = {}
    for uid, sh in pairs(shadows) do
        if not sh.lostF then
            local g, why = sh.g, nil
            if C.HOME_SKIP_R and fx0 and Dist(g.x, g.z, fx0, fz0) < C.HOME_SKIP_R then why = "group at their base"
            elseif C.FIGHT_FREE and OurArmedNear(g.x, g.z, (g.range or 0) + (C.FIGHT_FREE.R_EXTRA or 250)) >= (C.FIGHT_FREE.FRAC or 0.5) * (g.value or 0)
                   and (g.value or 0) > 0 then
                -- KEEP (2026-12-21, games 154030 / 154048: 67-73 frees a game, nobody on the group after the fight): the shadow keeps the
                -- group and stands KEEP_R wider while our army is on it
                if C.FIGHT_FREE.KEEP then sh.fightF = frame + 90 else why = "our army engaged it" end
            elseif C.BLOB_R then
                for ouid, og in pairs(kept) do if ouid ~= uid and Dist(g.x, g.z, og.x, og.z) < C.BLOB_R then why = "same blob as " .. ouid end end
            end
            if why then
                for i, tuid in pairs(taken) do if tuid == uid then taken[i] = nil end end
                Free(uid, frame, why)
            else kept[uid] = g end
        end
    end
    -- (M.Want) the groups a shadow may take: seen, not at their base
    eligibleN = 0
    for _, g in ipairs(groups) do
        if not (C.HOME_SKIP_R and fx0 and Dist(g.x, g.z, fx0, fz0) < C.HOME_SKIP_R) then eligibleN = eligibleN + 1 end
    end
    -- free groups get the nearest free scout
    local n = 0
    for _ in pairs(shadows) do n = n + 1 end
    if n < C.MAX then
        local pool
        for i, g in ipairs(groups) do
            if n >= C.MAX then break end
            local skip = false
            if C.HOME_SKIP_R and fx0 and Dist(g.x, g.z, fx0, fz0) < C.HOME_SKIP_R then skip = true end
            if not skip and C.BLOB_R then
                for _, og in pairs(kept) do if Dist(g.x, g.z, og.x, og.z) < C.BLOB_R then skip = true end end
                for j, tu in pairs(taken) do if j ~= i and shadows[tu] and Dist(g.x, g.z, groups[j].x, groups[j].z) < C.BLOB_R then skip = true end end
            end
            if C.FIGHT_FREE and not C.FIGHT_FREE.KEEP and not skip and (g.value or 0) > 0
               and OurArmedNear(g.x, g.z, (g.range or 0) + (C.FIGHT_FREE.R_EXTRA or 250)) >= (C.FIGHT_FREE.FRAC or 0.5) * g.value then skip = true end
            if not taken[i] and not skip then
                if not pool then
                    pool = {}
                    for _, puid in pairs(posts) do                 -- POSTS: the post scouts first in line for a group near them
                        if Spring.GetUnitDefID(puid) and not shadows[puid] then
                            local x, _, z = Spring.GetUnitPosition(puid)
                            if x then pool[#pool + 1] = { uid = puid, x = x, z = z, post = true } end
                        end
                    end
                    for defID in pairs(unitDefs) do
                        for _, uid in ipairs(Spring.GetTeamUnitsByDefs(teamID, { defID }) or {}) do
                            local role = ARMY.RoleOf(uid)
                            local isWalker = false
                            for _, wu in pairs(walkers) do if wu == uid then isWalker = true end end
                            if not shadows[uid] and not isWalker and (role == nil or C.TAKE[role]) and not (ARMY.Reserved and ARMY.Reserved(uid))
                               and not Spring.GetUnitIsBeingBuilt(uid) then
                                local x, _, z = Spring.GetUnitPosition(uid)
                                if x then pool[#pool + 1] = { uid = uid, x = x, z = z } end
                            end
                        end
                    end
                end
                local bi, bd
                for j, s in ipairs(pool) do
                    local d = Dist(s.x, s.z, g.x, g.z)
                    if not bd or d < bd then bi, bd = j, d end
                end
                if bi then
                    local s = table.remove(pool, bi)
                    if s.post then for i, puid in pairs(posts) do if puid == s.uid then posts[i] = nil end end end
                    shadows[s.uid] = { g = g }
                    taken[i] = s.uid
                    if ARMY.Reserve then ARMY.Reserve(s.uid, "SHADOW") end
                    ARMY.Release(s.uid)            -- (its old duty, whatever its priority: the reserve keeps the others off)
                    n = n + 1
                    Log(frame, "scout %d shadows a group of %d (value %.0f, range %d, sight %d) at (%d, %d), %d away", s.uid, g.n, g.value or 0,
                        g.range, g.sight, g.x, g.z, bd)
                end
            end
        end
    end
    -- WALK: free scouts walk round the enemy base (before the posts take them)
    local W = C.WALK
    if W and fx0 then
        local R = WalkRadius(frame, fx0, fz0)
        for i = 1, (W.N or 1) do
            local uid = walkers[i]
            if uid and (not Spring.GetUnitDefID(uid) or shadows[uid]) then walkers[i], uid = nil, nil end
            if not uid then
                local best, bd
                for defID in pairs(unitDefs) do
                    for _, cand in ipairs(Spring.GetTeamUnitsByDefs(teamID, { defID }) or {}) do
                        local role = ARMY.RoleOf(cand)
                        local busy = shadows[cand]
                        for _, wu in pairs(walkers) do if wu == cand then busy = true end end
                        for _, pu in pairs(posts) do if pu == cand then busy = true end end
                        if not busy and (role == nil or C.TAKE[role]) and not (ARMY.Reserved and ARMY.Reserved(cand)) and not Spring.GetUnitIsBeingBuilt(cand) then
                            local x, _, z = Spring.GetUnitPosition(cand)
                            if x then local d = Dist(x, z, fx0, fz0); if not bd or d < bd then best, bd = cand, d end end
                        end
                    end
                end
                if best then
                    walkers[i], uid = best, best
                    if ARMY.Reserve then ARMY.Reserve(best, "SHADOW") end
                    ARMY.Release(best)
                    Log(frame, "scout %d walks round their base (r %d)", best, R)
                end
            end
            if uid then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then
                    local a = math.atan2(z - fz0, x - fx0) + ((i % 2 == 1) and 1 or -1) * (W.STEP or 0.35)
                    local tx, tz = fx0 + math.cos(a) * R, fz0 + math.sin(a) * R
                    tx, tz = PushOut(tx, tz)
                    local dz = Danger(x, z)
                    if dz then tx, tz = PushOut(x + (x - dz.x), z + (z - dz.z)) end
                    Order(frame, uid, tx, tz)
                end
            end
        end
    end
    -- POSTS: free scouts hold the approach-lane posts
    local P = C.POSTS
    if P and MM.Home and MM.Axis and MM.Perp then
        local hx, hz = MM.Home()
        local ax, az = MM.Axis()
        local qx, qz = MM.Perp()
        local D = MM.Dist()
        local N = P.N or 3
        for i = 1, N do
            local off = (N == 1) and 0 or ((i - 1) / (N - 1) * 2 - 1) * (P.SPREAD or 0.3) * D
            local px, pz = MM.Clamp(hx + ax * D * (P.FRAC or 0.42) + qx * off, hz + az * D * (P.FRAC or 0.42) + qz * off, 200)
            local uid = posts[i]
            if uid and (not Spring.GetUnitDefID(uid) or shadows[uid]) then posts[i], uid = nil, nil end
            if not uid then
                local best, bd
                for defID in pairs(unitDefs) do
                    for _, cand in ipairs(Spring.GetTeamUnitsByDefs(teamID, { defID }) or {}) do
                        local role = ARMY.RoleOf(cand)
                        local isPost = false
                        for _, pu in pairs(posts) do if pu == cand then isPost = true end end
                        for _, wu in pairs(walkers) do if wu == cand then isPost = true end end
                        if not shadows[cand] and not isPost and (role == nil or C.TAKE[role]) and not (ARMY.Reserved and ARMY.Reserved(cand))
                           and not Spring.GetUnitIsBeingBuilt(cand) then
                            local x, _, z = Spring.GetUnitPosition(cand)
                            if x then local d = Dist(x, z, px, pz); if not bd or d < bd then best, bd = cand, d end end
                        end
                    end
                end
                if best then
                    posts[i], uid = best, best
                    if ARMY.Reserve then ARMY.Reserve(best, "SHADOW") end
                    ARMY.Release(best)
                    Log(frame, "scout %d holds approach post %d at (%d, %d)", best, i, px, pz)
                end
            end
            if uid then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then
                    local dz = Danger(x, z)
                    if dz then Order(frame, uid, x - ax * 500, z - az * 500)      -- back off toward home
                    elseif Dist(x, z, px, pz) > 80 then Order(frame, uid, px, pz) end
                end
            end
        end
    end
    -- orders
    for uid, sh in pairs(shadows) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then
            local g = sh.g
            local mySight = Sight(Spring.GetUnitDefID(uid))
            local dz = Danger(x, z)
            -- the way the scout faces now (its velocity; standing: its heading)
            local fx, fz
            do
                local vx, _, vz = Spring.GetUnitVelocity(uid)
                local vl = math.sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2)
                if vl > 0.3 then fx, fz = vx / vl, vz / vl
                else
                    local hd = Spring.GetUnitHeading and Spring.GetUnitHeading(uid)
                    if hd then local ang = hd / 32768 * math.pi; fx, fz = math.sin(ang), math.cos(ang) end
                end
            end
            if dz and C.PARALLEL then
                -- DANGER (PARALLEL): the escape direction that needs the least turn and still opens the distance
                local ux, uz = x - dz.x, z - dz.z
                local d = math.max(1, math.sqrt(ux * ux + uz * uz))
                ux, uz = ux / d, uz / d
                local cands = { { ux, uz } }
                for _, deg in ipairs({ 50, -50 }) do
                    local a = math.rad(deg)
                    cands[#cands + 1] = { ux * math.cos(a) - uz * math.sin(a), ux * math.sin(a) + uz * math.cos(a) }
                end
                local gl = math.sqrt(g.vx * g.vx + g.vz * g.vz)
                if gl > 5 then                                    -- straight out to its side of the group's heading
                    local hx, hz = g.vx / gl, g.vz / gl
                    local side = ((x - g.x) * -hz + (z - g.z) * hx) >= 0 and 1 or -1
                    cands[#cands + 1] = { -hz * side, hx * side }
                end
                local best, bs
                for _, c in ipairs(cands) do
                    if c[1] * ux + c[2] * uz > 0.2 then
                        local sc = fx and (c[1] * fx + c[2] * fz) or 0
                        if not bs or sc > bs then best, bs = c, sc end
                    end
                end
                best = best or cands[1]
                local want = dz.r + C.RANGE_MARGIN + 160
                Order(frame, uid, x + best[1] * want, z + best[2] * want)
                if C.SAFE_SPOT then sh.wideF = frame + (C.SAFE_SPOT.WIDE_S or 5) * 30 end
                if not sh.danger then sh.danger = true; Log(frame, "scout %d in range of an enemy (%d of %d): breaks off (turn %.0f deg)", uid, d,
                    dz.r, fx and math.deg(math.acos(math.max(-1, math.min(1, bs or 1)))) or -1) end
            elseif dz then
                -- DANGER: straight away from it, past its range
                local ux, uz = x - dz.x, z - dz.z
                local d = math.max(1, math.sqrt(ux * ux + uz * uz))
                local want = dz.r + C.RANGE_MARGIN + 60
                Order(frame, uid, dz.x + ux / d * want, dz.z + uz / d * want)
                if not sh.danger then sh.danger = true; Log(frame, "scout %d in range of an enemy (%d of %d): steps out", uid, d, dz.r) end
            else
                sh.danger = nil
                if sh.lostF and frame - sh.lostF > C.LOST_S * 30 then
                    Free(uid, frame, "group lost")
                else
                    -- where the group will be, and the standoff
                    local lostS = sh.lostF and (frame - sh.lostF) / 30 or 0
                    if C.PARALLEL then lostS = math.min(lostS, C.LOST_PRED_S or lostS) end
                    local t = C.LEAD_S + lostS
                    local px, pz = g.x + g.vx * t, g.z + g.vz * t
                    local R = math.max(g.range + C.RANGE_MARGIN, math.min(g.sight + C.SIGHT_MARGIN, mySight * C.VIEW_FRAC)) + g.spread
                    if C.PARALLEL and sh.lostF then R = R * (C.LOST_R_MULT or 1) end
                    if C.SAFE_SPOT and sh.wideF and frame < sh.wideF then R = R + (C.SAFE_SPOT.WIDE_R or 250) end
                    if C.FIGHT_FREE and C.FIGHT_FREE.KEEP and sh.fightF and frame < sh.fightF then R = R + (C.FIGHT_FREE.KEEP_R or 300) end
                    local gsp = math.sqrt(g.vx * g.vx + g.vz * g.vz)
                    if C.PARALLEL and gsp > 5 then
                        -- PARALLEL: beside the group, on our side of its heading, always moving along it
                        local hx, hz = g.vx / gsp, g.vz / gsp
                        local side = ((x - px) * -hz + (z - pz) * hx) >= 0 and 1 or -1
                        local nx, nz = -hz * side, hx * side               -- outward, on our side
                        local sx, sz = px + nx * R, pz + nz * R           -- our spot
                        local ahead = (x - sx) * hx + (z - sz) * hz       -- + = ahead of it along the heading
                        -- the pace match: aim where our spot will be FWD_S on (the group's speed, not ours), so the scout rides level with it
                        local lead = math.min(C.FWD_LEAD, gsp * (C.FWD_S or 1.5)) + 40
                        local tx, tz
                        if ahead > C.AHEAD_STOP then
                            tx, tz = sx + nx * C.OUT_BEND * 0.5, sz + nz * C.OUT_BEND * 0.5   -- ahead: drift out to the spot's side and let them come level
                        elseif ahead < -C.AHEAD_STOP then
                            tx, tz = sx + hx * lead * 2, sz + hz * lead * 2
                        else
                            tx, tz = sx + hx * lead, sz + hz * lead
                        end
                        if C.SAFE_SPOT then tx, tz = PushOut(tx, tz) end
                        Order(frame, uid, tx, tz)
                    else
                    local bx, bz = x - px, z - pz
                    local bl = math.max(1, math.sqrt(bx * bx + bz * bz))
                    -- ORBIT: the bearing turns round the group, so the shadow sees all of it, not one unit
                    local a = math.atan2(bz, bx) + ((uid % 2 == 0) and 1 or -1) * C.ORBIT_RAD_S * C.EVERY / 30 * 3
                    local tx, tz = px + math.cos(a) * R, pz + math.sin(a) * R
                    -- the speed match: ahead of the spot along their heading -> wait
                    local sp = math.sqrt(g.vx * g.vx + g.vz * g.vz)
                    local ahead = sp > 5 and ((x - tx) * g.vx + (z - tz) * g.vz) / sp or 0
                    if C.SAFE_SPOT then tx, tz = PushOut(tx, tz) end
                    if ahead > C.AHEAD_STOP then Order(frame, uid, x, z)
                    else Order(frame, uid, tx, tz) end
                    end
                end
            end
        end
    end
end

-- WANT (2026-12-21, games 153157 / 153231: the labs' scout count includes air scouts, so once the Finches were up no Rascal was built and the
-- shadows that died were not replaced -- 0-3 Rascals from 8:00, the groups moving out unseen): the ground scouts the shadows still need -- one per
-- group out (at most MAX, at least 1), the posts and the walk -- minus the ones we have (being built included).  lab_rules "shadow-scout".
function M.Want()
    local want = math.max(1, math.min(C.MAX, eligibleN)) + ((C.POSTS and (C.POSTS.N or 3)) or 0) + ((C.WALK and (C.WALK.N or 1)) or 0)
    local have = 0
    for defID in pairs(unitDefs) do have = have + #(Spring.GetTeamUnitsByDefs(teamID, { defID }) or {}) end
    return math.max(0, want - have)
end

function M.Lost(uid)
    shadows[uid] = nil
    for i, wu in pairs(walkers) do if wu == uid then walkers[i] = nil end end
end
function M.Owns(uid) return shadows[uid] ~= nil end

return M
