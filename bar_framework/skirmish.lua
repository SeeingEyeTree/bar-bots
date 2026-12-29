-- bar_framework/skirmish.lua  (unit_runtime SKIRMISH; nil = off)
-- Units that outrange the tanks they meet (Banishers, Demons) and keep them at the edge of their range (question #115, user 2026-12-23: "what ground units
-- to make to fight medium tanks ... demons that ... stay at the edge of range will be able to kill medium tanks very effectively").
-- Arena, knowledge/combat/medium_2026-12-23: at equal cost Banishers that back off keep 67-90% of their value against Brutes / Tigers; standing still they
-- lose to the same Brutes.  So every unit here steps back on its own, all the time, also when it defends.
--
--   * squads, every 2 s: enough of the nearest for each enemy group on our half; the rest beside the contest's main front (else the nearest enemy building);
--     along that way it goes only as far as what the enemy has within FOE_R of the point is worth at most RATIO x (the group + our army beside it).
--     Not enough yet = it stands nearer home, so nothing waits for numbers and nothing goes in alone.
--   * each unit, every EVERY frames: nearest armed ground enemy inside EDGE x range -> back to BACK x range; inside HOLD x range -> stand and shoot;
--     else on toward its place in the group's line.
--   * hurt under HURT -> home to the nanos until HEALED.
-- O(units x enemies in range) per EVERY, O(way points x armed records) per 2 s.  [SKR] rows.
local M = {}
M.CFG = {
    UNITS = { corban = true, cordemon = true, corgol = true }, EVERY = 8, EDGE = 0.85, BACK = 0.97, HOLD = 0.95, MIN_STEP = 110,
    FOE_R = 1100, OUR_R = 1200, RATIO = 1.6, STEP = 250, SEEN_S = 40, HALF = 0.55, SPREAD = 120, MOVED = 200, HURT = 0.35, HEALED = 0.85,
    -- TURN (user 2026-12-23, game e2, #160: "Right now they come in range then stay facing the enemy until they kite back ... move a tiny bit parallel to the enemy so when you decide to turn
    -- around you can go backwards much faster"): a unit in range whose hull points at the enemy (cosine over DOT) moves STEP sideways, a little back, instead of standing.  Only UNITS (tracked,
    -- slow to turn; the turret shoots any way).  { DOT = 0.35, STEP = 60, UNITS = { corban = true } }; nil = off
    TURN = nil,
    -- ALL_GUNS { [unit name] = true } (user 2026-12-23: "With shiva you want to make sure they are in range to use both weapons they have a missile and plasma cannons. Have them kite at
    -- range of the plasma cannon"): these stand and kite at their SHORTEST gun's range (a Shiva: plasma 650, missile 900), not their longest.  nil = off
    ALL_GUNS = nil,
    -- PRESS { MIN, STAND, KEEP } (2026-12-23, games r1 / r2 / s1: far ahead, their whole static defence 0.2-1.7k, and the Banishers' median stood 950-2,400 from their nearest building with a
    -- range of 800: they lined up on the contest's front, 8k of Brutes that gave way to 17k, while they were 23k themselves): from MIN units on the main group goes for the enemy building
    -- nearest to it and stands STAND x its range short of it, as far as the odds along the way allow; the target is kept until one is KEEP x as near.  nil = off
    PRESS = nil,
    -- COM { K, S } (nil = off; 2026-12-24, #235; lk3 14:35: a Banisher killed their commander, he D-guns at 250, it shoots 800): with our ground army K x theirs the first group's target is their
    -- commander where he was seen in the last S seconds, not the nearest building; the odds along the way still say how far
    COM = nil,
    -- GROUPS { UNIT, N, MAX, APART } (user 2026-12-23: "~12 banishers ... You can have 2 groups of 6 and that works pretty well"): with PRESS, from 2 N UNITs in the main group on they go as
    -- MAX groups at most of N or more, each for its own building, APART from the other's; everything else (Shivas, Catapults) is a group of its own from PRESS.MIN on.  nil = off
    GROUPS = nil,
    -- WALK = K (2026-12-24, game ln7, #234: 8-16 Banishers stood 950-1,150 from one forward nano for four minutes and never came into range: ANY armed enemy inside EDGE x range sent each of
    -- them back, a lone Blitz too, and that is twice as fast): what is in range worth K times less than our own of these units round it = no step back, no stop: on toward its place, shooting.
    -- false = always kite
    WALK = false,
    SHARE = false,       -- true: no more missiles on one tank than kill it (bar_framework/shot_share.lua; questions #130)
    -- COM_STEP { R, STAND, N, CLEAR } (nil = off; 2026-12-24, #266): their commander known within R of a Banisher's range, N of them that near: they go up to STAND x range from him (he D-guns at 250),
    -- unless a tank is within CLEAR.  Four missiles kill him.
    COM_STEP = false,
    SAFE_FIRE = false,   -- true: weigh every shot's splash (see SafeFire)
    HOME_K = 1.5, HOME_MIN = 2, HOME_FRAC = 0.5, HOME_N = 4, HOME_D = 4500, FRONT_R = 1500, ROW = 14, ROW_GAP = 130,
}
local C, ARMY, MM, EI
local units, n = {}, 0
local o_contest
local G = {}
local sqrt, spPos = math.sqrt, Spring.GetUnitPosition
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Log(f, fmt, ...) Spring.Echo("[SKR] " .. Clock(f) .. " " .. string.format(fmt, ...)) end

function M.Init(o)
    C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    ARMY, MM, EI = o.ARMY, o.MM, o.EI
    o_contest = o.CONTEST
    if C.SHARE then G.share = VFS.Include("LuaUI/Widgets/bar_framework/shot_share.lua").New(C.SHARE) end
end
function M.Units() return units end          -- (unit_runtime: they count as our army)
function M.Owns(uid) return units[uid] ~= nil end
function M.Count() return n end
function M.Take(uid, defID)
    local d = UnitDefs[defID]
    if not (C and d and C.UNITS[d.name]) then return false end
    local range, armed = 0, 0
    for _, w in ipairs(d.weapons or {}) do local wd = WeaponDefs and WeaponDefs[w.weaponDef]; if wd and (wd.range or 0) > range then range = wd.range end end
    if C.ALL_GUNS and C.ALL_GUNS[d.name] then
        for _, w in ipairs(d.weapons or {}) do
            local wd = WeaponDefs and WeaponDefs[w.weaponDef]
            if wd and (wd.range or 0) > 0 and not (w.onlyTargets and w.onlyTargets.vtol) then range = math.min(range, wd.range) end
        end
    end
    if range <= 0 then range = d.maxWeaponRange or 600 end
    local aoe = 0
    for _, w in ipairs(d.weapons or {}) do local wd = WeaponDefs and WeaponDefs[w.weaponDef]; if wd then aoe = math.max(aoe, wd.damageAreaOfEffect or 0) end end
    units[uid] = { turns = C.TURN and C.TURN.UNITS[d.name] or nil, r = range, v = d.metalCost or 1000, sp = d.speed or 50, aoe = aoe }
    n = n + 1
    ARMY.Reserve(uid, "SKIRMISH")
    Log(Spring.GetGameFrame(), "%s %d joins (%d, range %.0f)", d.name, uid, n, range)
    return true
end
function M.Lost(uid)
    if not units[uid] then return end
    units[uid], n = nil, n - 1
    ARMY.Unreserve(uid)
    Log(Spring.GetGameFrame(), "%d lost (%d left)", uid, n)
end

local function Move(uid, u, x, z, frame, tag)
    x, z = MM.Clamp(x, z, 100)
    if u.tag == tag and u.x and (u.x - x) ^ 2 + (u.z - z) ^ 2 < 40 * 40 and frame - (u.ordF or -1e9) < 90 then return end
    u.x, u.z, u.ordF, u.tag = x, z, frame, tag
    Spring.GiveOrderToUnit(uid, 10, { x, Spring.GetGroundHeight(x, z) or 0, z }, {})
end

local function Plan(frame, ids)
    local bx, bz = MM.Base()
    local fx, fz = MM.Foe()
    if not (bx and fx) then return end
    local cx, cz, val = 0, 0, 0
    for _, uid in ipairs(ids) do local x, _, z = spPos(uid); cx, cz, val = cx + x, cz + z, val + units[uid].v end
    cx, cz = cx / #ids, cz / #ids
    local foes, ours = {}, {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if not c.air and rec.x and not c.aaOnly and frame - (rec.frame or 0) <= (c.mobile and C.SEEN_S * 30 or 1e9) then
            foes[#foes + 1] = { x = rec.x, z = rec.z, v = c.commander and 3000 or c.value or 100, m = c.mobile }
        end
    end
    for _, uid in ipairs(Spring.GetTeamUnits(Spring.GetMyTeamID()) or {}) do
        if not units[uid] then
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            if d and not d.canFly and (d.speed or 0) > 0 and #(d.weapons or {}) > 0 and (d.buildSpeed or 0) == 0 then
                local x, _, z = spPos(uid)
                if x then ours[#ours + 1] = { x = x, z = z, v = d.metalCost or 0 } end
            end
        end
    end
    local L = sqrt((fx - bx) ^ 2 + (fz - bz) ^ 2)
    local MAIN = o_contest and o_contest.Main and o_contest.Main() or nil          -- the Brutes' main front: { x, z, tx, tz }
    -- SQUADS (2026-12-23; game n9: all 60 Banishers followed whichever 500-metal group stood nearest the base from flank to flank and killed 0.38 per metal,
    -- while the Brutes lost 24-33k a minute alone in the middle): each enemy group on our half gets enough of the nearest ones (HOME_K x its value, HOME_MIN at
    -- least, HOME_FRAC of all together at most); everyone else is the main group: beside the Brutes' main front, else at the nearest enemy building
    local squads, free, used, nfree = {}, {}, {}, #ids
    for _, uid in ipairs(ids) do local x, _, z = spPos(uid); free[uid] = { x = x, z = z } end
    local home = {}
    for i = 1, #foes do
        local f = foes[i]
        if f.m then
            local d = sqrt((f.x - bx) ^ 2 + (f.z - bz) ^ 2)
            if d < C.HALF * L and not (MAIN and (f.x - MAIN.x) ^ 2 + (f.z - MAIN.z) ^ 2 < C.FRONT_R ^ 2) then home[#home + 1] = { f = f, d = d, i = i } end
        end
    end
    table.sort(home, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.i < q.i end)
    local most = C.HOME_N <= 0 and 0 or math.max(C.HOME_MIN, math.floor(C.HOME_FRAC * #ids))      -- (HOME_N = 0: none of them goes home for a raid)
    for _, h in ipairs(home) do
        if #squads >= C.HOME_N or most <= 0 or nfree <= 0 then break end
        if not used[h.i] then
            local v, wx, wz = 0, 0, 0
            for _, q in ipairs(home) do
                if not used[q.i] and (q.f.x - h.f.x) ^ 2 + (q.f.z - h.f.z) ^ 2 < 360000 then used[q.i] = true; v = v + q.f.v; wx, wz = wx + q.f.x * q.f.v, wz + q.f.z * q.f.v end
            end
            if v >= 500 then
                local sq = { x = wx / v, z = wz / v, why = "army", key = "h" .. (#squads + 1), ids = {}, val = 0 }
                local near = {}
                for uid, p in pairs(free) do
                    local d = sqrt((p.x - sq.x) ^ 2 + (p.z - sq.z) ^ 2)
                    if d <= C.HOME_D then near[#near + 1] = { uid, units[uid].home and 0.6 * d or d } end         -- (who already guards keeps guarding)
                end
                table.sort(near, function(p, q) if p[2] ~= q[2] then return p[2] < q[2] end return p[1] < q[1] end)
                for _, q in ipairs(near) do
                    if (#sq.ids >= C.HOME_MIN and sq.val >= C.HOME_K * v) or most <= 0 then break end
                    sq.ids[#sq.ids + 1] = q[1]; sq.val = sq.val + units[q[1]].v
                    free[q[1]] = nil; most, nfree = most - 1, nfree - 1
                end
                if #sq.ids > 0 then squads[#squads + 1] = sq end
            end
        end
    end
    local comAt
    if C.COM then
        local mb = WG and WG.MetalBot
        local est = 0
        for i = 1, #foes do if foes[i].m then est = est + foes[i].v end end
        est = math.max(1, est, mb and mb.enemyModel and mb.enemyModel.armyEst or 0)
        if (mb and mb.armyGround or 0) >= (C.COM.K or 3) * est then
            for _, rec in ipairs(EI.ArmedRecords()) do if rec.c.commander and rec.x and frame - (rec.frame or 0) <= (C.COM.S or 90) * 30 then comAt = { x = rec.x, z = rec.z } end end
        end
        if comAt and not G.comF or comAt and frame - G.comF >= 900 then G.comF = frame; Log(frame, "first group at their commander, %.0f,%.0f (army %.0f v %.0f)", comAt.x, comAt.z, mb.armyGround or 0, est) end
    end
    -- PRESS: the building this group goes for; `key` keeps its choice, `taken` = the targets of the groups before it
    local function Press(ids, key, taken, apart)
        local P = C.PRESS
        local ax, az = 0, 0
        for _, uid in ipairs(ids) do ax, az = ax + free[uid].x, az + free[uid].z end
        ax, az = ax / #ids, az / #ids
        local fin = WG and WG.MetalBot and WG.MetalBot.finish
        if fin and frame - fin.f <= 90 then return fin.For("ban:" .. key, ax, az) end     -- (finish.lua: each group its own place)
        G.pressBy = G.pressBy or {}
        local T, best, bd, old = G.pressBy[key], nil, nil, nil
        for _, rec in ipairs(EI.EcoRecords and EI.EcoRecords() or {}) do
            if rec.x and rec.c and not rec.c.mobile then
                local ok = true
                for _, t in ipairs(taken) do if (t.x - rec.x) ^ 2 + (t.z - rec.z) ^ 2 < apart ^ 2 then ok = false; break end end
                if ok then
                    local d = sqrt((rec.x - ax) ^ 2 + (rec.z - az) ^ 2)
                    if not bd or d < bd then best, bd = rec, d end
                    if T and rec.x == T.x and rec.z == T.z then old = d end
                end
            end
        end
        if best and not (old and bd > (P.KEEP or 0.6) * old) then T = { x = best.x, z = best.z } elseif not old then T = nil end
        G.pressBy[key] = T
        return T
    end
    -- GROUPS: the main group's UNITs in MAX groups of N or more, a unit stays in its group while the sizes allow
    local function Split(ids)
        local W = C.GROUPS
        local out, ban, rest = {}, {}, {}
        for _, uid in ipairs(ids) do
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            if d and d.name == (W.UNIT or "corban") then ban[#ban + 1] = uid else rest[#rest + 1] = uid end
        end
        local k = math.min(W.MAX or 2, math.floor(#ban / (W.N or 6)))
        if k < 2 then return nil end
        local cap = math.ceil(#ban / k)
        for i = 1, k do out[i] = { key = "ban" .. i, ids = {}, val = 0 } end
        local new = {}
        for _, uid in ipairs(ban) do
            local g = out[units[uid].grp or 0]
            if g and #g.ids < cap then g.ids[#g.ids + 1] = uid else new[#new + 1] = uid end
        end
        local px, pz = -(fz - bz) / math.max(1, L), (fx - bx) / math.max(1, L)          -- (the new ones by side, so the groups start apart)
        table.sort(new, function(p, q)
            local a, b = free[p].x * px + free[p].z * pz, free[q].x * px + free[q].z * pz
            if a ~= b then return a < b end return p < q
        end)
        local i = 1
        for _, uid in ipairs(new) do
            while #out[i].ids >= cap and i < k do i = i + 1 end
            out[i].ids[#out[i].ids + 1] = uid; units[uid].grp = i
        end
        if #rest >= (C.PRESS.MIN or 4) then out[k + 1] = { key = "heavy", ids = rest, val = 0 }
        else for _, uid in ipairs(rest) do out[1].ids[#out[1].ids + 1] = uid end end
        for _, g in ipairs(out) do for _, uid in ipairs(g.ids) do g.val = g.val + units[uid].v end end
        return out
    end
    local m = { key = "main", ids = {}, val = 0 }
    for _, uid in ipairs(ids) do
        units[uid].home = free[uid] == nil or nil
        if free[uid] then m.ids[#m.ids + 1] = uid; m.val = m.val + units[uid].v end
    end
    table.sort(m.ids, function(p, q) if units[p].r ~= units[q].r then return units[p].r < units[q].r end return p < q end)      -- (the shorter range, Tzars, in the front rows)
    if #m.ids > 0 then
        local by = 0                                       -- worth of the ones standing with the front: contest.lua counts them when it picks its target
        for _, uid in ipairs(m.ids) do local p = free[uid]; if MAIN and (p.x - MAIN.x) ^ 2 + (p.z - MAIN.z) ^ 2 <= C.FRONT_R ^ 2 then by = by + units[uid].v end end
        local mb = WG and WG.MetalBot
        if mb then mb.skirmishAtFront = { v = by, frame = frame, x = MAIN and MAIN.x or cx, z = MAIN and MAIN.z or cz } end
        if MAIN then m.x, m.z, m.why = MAIN.tx or MAIN.x, MAIN.tz or MAIN.z, "front" end
        local bd
        local P = C.PRESS
        if P and #m.ids >= (P.MIN or 4) then
            local ax, az = 0, 0
            for _, uid in ipairs(m.ids) do ax, az = ax + free[uid].x, az + free[uid].z end
            ax, az = ax / #m.ids, az / #m.ids
            local T, best, old = G.press, nil, nil
            for _, rec in ipairs(EI.EcoRecords and EI.EcoRecords() or {}) do
                if rec.x and rec.c and not rec.c.mobile then
                    local d = sqrt((rec.x - ax) ^ 2 + (rec.z - az) ^ 2)
                    if not bd or d < bd then best, bd = rec, d end
                    if T and rec.x == T.x and rec.z == T.z then old = d end
                end
            end
            if best and not (old and bd > (P.KEEP or 0.6) * old) then T = { x = best.x, z = best.z }; G.press = T
            elseif not old then T = nil; G.press = nil end
            bd = nil
            if comAt then T = comAt end
            if T then m.x, m.z, m.why, m.short = T.x, T.z, "building", (P.STAND or 0.85) * units[m.ids[1]].r end
        end
        if not m.x then
            for _, rec in ipairs(EI.EcoRecords and EI.EcoRecords() or {}) do
                if rec.x and rec.c and not rec.c.mobile then
                    local d = (rec.x - cx) ^ 2 + (rec.z - cz) ^ 2
                    if not bd or d < bd then m.x, m.z, bd, m.why = rec.x, rec.z, d, "eco" end
                end
            end
        end
        if not m.x then m.x, m.z, m.why = fx, fz, "base" end
        local parts = P and C.GROUPS and m.why == "building" and Split(m.ids)
        local taken = {}
        for i, g in ipairs(parts or {}) do
            local fin = WG and WG.MetalBot and WG.MetalBot.finish
            local T = not fin and i == 1 and comAt or Press(g.ids, g.key, taken, C.GROUPS.APART or 1200) or { x = m.x, z = m.z }
            taken[#taken + 1] = T
            g.x, g.z, g.why, g.short = T.x, T.z, "building", (P.STAND or 0.85) * units[g.ids[1]].r
            squads[#squads + 1] = g
        end
        if not parts then squads[#squads + 1] = m end
    end
    -- as far along base -> target as the odds allow
    local txt = {}
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    for _, sq in ipairs(squads) do
        local D = math.max(1, sqrt((sq.x - bx) ^ 2 + (sq.z - bz) ^ 2))
        local ux, uz = (sq.x - bx) / D, (sq.z - bz) / D
        if sq.short then D = math.max(1, D - sq.short) end                    -- (PRESS: in range of it, not on it)
        local gx, gz, gd = bx + ux * math.min(500, D), bz + uz * math.min(500, D), math.min(500, D)
        for d = 500, D + C.STEP - 1, C.STEP do
            d = math.min(d, D)
            local x, z = bx + ux * d, bz + uz * d
            local e, o = 0, sq.val
            for i = 1, #foes do local r = foes[i]; if (r.x - x) ^ 2 + (r.z - z) ^ 2 <= C.FOE_R ^ 2 then e = e + r.v end end
            for i = 1, #ours do local r = ours[i]; if (r.x - x) ^ 2 + (r.z - z) ^ 2 <= C.OUR_R ^ 2 then o = o + r.v end end
            o = o + W.StaticCover(x, z)                                       -- (WAR: the forward cons' guns count)
            if e > C.RATIO * o then break end
            gx, gz, gd = x, z, d
        end
        local goal = { x = gx, z = gz, px = -uz, pz = ux, n = #sq.ids }
        for k, uid in ipairs(sq.ids) do units[uid].goal, units[uid].slot = goal, k end
        if W.On() and #sq.ids > 0 then                                       -- WAR: each group, where it stands and what it goes for
            local mx, mz, set, sp = 0, 0, {}, nil
            for _, uid in ipairs(sq.ids) do local x, _, z = spPos(uid); mx, mz, set[uid] = mx + x, mz + z, true; local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]; if d and (not sp or d.speed < sp) then sp = d.speed end end
            W.Post("banishers:" .. (sq.key or _), { owner = "skirmish", strike = sq.key ~= nil and not tostring(sq.key):find("^h%d"), phase = "go", x = mx / #sq.ids, z = mz / #sq.ids, tx = gx, tz = gz, value = sq.val, speed = sp,
                units = set }, frame)
        end
        txt[#txt + 1] = string.format("%d to the %s at (%.0f, %.0f), %.0f%% of the way", #sq.ids, sq.why, sq.x, sq.z, 100 * gd / D)
    end
    if frame - (G.logF or -1e9) >= 900 then
        G.logF = frame
        Log(frame, "%d (%.0f metal): %s; %d enemy in range steps, %d steps back, %d walked on, %d turns so far; near our own units: %d targets picked, %d held fire", #ids, val, table.concat(txt, "; "), G.holds or 0, G.backs or 0, G.walks or 0, G.turns or 0, G.picked or 0, G.held or 0)
    end
end

-- SAFE_FIRE (2026-12-23, game n13: 51k of the 137k army we lost was hit last by our own Banishers and Tzars, shooting into the Brutes' melee): a shot is worth the
-- enemy value within its splash minus OURS.  Where every enemy in range is clear of our units the unit fires at will; else it holds fire but for the target
-- worth the most, and shoots nothing while every shot would cost us more.  A target's worth is worked out once per step for all shooters of the same splash.
local CELL = 128
local own, worth = {}, {}
local function OwnGrid(frame)
    own, worth = {}, {}
    for _, uid in ipairs(Spring.GetTeamUnits(Spring.GetMyTeamID()) or {}) do
        local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if d and not d.canFly and (d.speed or 0) > 0 then
            local x, _, z = spPos(uid)
            local k = math.floor(x / CELL) * 4096 + math.floor(z / CELL)
            local c = own[k]
            if not c then c = {}; own[k] = c end
            c[#c + 1] = { x, z, d.metalCost or 0 }
        end
    end
end
local function OwnNear(x, z, r)
    local v = 0
    for i = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
        for j = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
            for _, o in ipairs(own[i * 4096 + j] or {}) do if (o[1] - x) ^ 2 + (o[2] - z) ^ 2 <= r * r then v = v + o[3] end end
        end
    end
    return v
end
local function Worth(e, ex, ez, aoe, my)
    local k = e * 1000 + math.floor(aoe)
    local w = worth[k]
    if w then return w[1], w[2] end
    local r = aoe + 24
    local mine, theirs = OwnNear(ex, ez, r), 0
    if mine > 0 then
        for _, q in ipairs(Spring.GetUnitsInCylinder(ex, ez, r, Spring.ENEMY_UNITS or -4) or {}) do
            if Spring.GetUnitAllyTeam(q) ~= my then local d = UnitDefs[Spring.GetUnitDefID(q) or -1]; theirs = theirs + (d and d.metalCost or 100) end
        end
    end
    worth[k] = { theirs - mine, mine }
    return theirs - mine, mine
end
local function FireState(uid, u, s) if u.fs ~= s then u.fs = s; Spring.GiveOrderToUnit(uid, CMD.FIRE_STATE or 45, { s }, {}) end end
local function SafeFire(uid, u, foes, my)
    local risky, best, bw = false, nil, 0
    for _, f in ipairs(foes) do
        local w, mine = Worth(f[1], f[2], f[3], u.aoe, my)
        if mine > 0 then risky = true else w = 1e5 + f[4] end          -- (a clear shot beats any other)
        if w > bw then best, bw = f[1], w end
    end
    if not risky then
        FireState(uid, u, 2)
        if u.tg then u.tg = nil; Spring.GiveOrderToUnit(uid, 34924, {}, {}) end           -- CMD_UNIT_CANCEL_TARGET
        return
    end
    FireState(uid, u, 0)
    if best ~= u.tg then
        if best then Spring.GiveOrderToUnit(uid, 34923, { best }, {}) elseif u.tg then Spring.GiveOrderToUnit(uid, 34924, {}, {}) end
        u.tg = best
    end
    if not best then G.held = (G.held or 0) + 1 else G.picked = (G.picked or 0) + 1 end
end

function M.Step(frame)
    if not C or n == 0 or frame % C.EVERY ~= 0 or not (MM and MM.Ready() and EI) then return end
    local ids = {}
    for uid in pairs(units) do if spPos(uid) then ids[#ids + 1] = uid end end
    if #ids == 0 then return end
    table.sort(ids)
    if not G.f or frame - G.f >= 60 then
        G.f = frame; Plan(frame, ids)
        if C.WALK then                                                       -- our own of these round each: 3 x 3 cells of 400
            local cell = {}
            for _, uid in ipairs(ids) do local x, _, z = spPos(uid); local k = math.floor(x / 400) * 4096 + math.floor(z / 400); units[uid].cell = k; cell[k] = (cell[k] or 0) + units[uid].v end
            for _, uid in ipairs(ids) do
                local w = 0
                for a = -1, 1 do for b = -1, 1 do w = w + (cell[units[uid].cell + a * 4096 + b] or 0) end end
                units[uid].mates = w
            end
        end
    end
    local my = Spring.GetMyAllyTeamID and Spring.GetMyAllyTeamID()
    local hx, hz = MM.Base()
    if C.SAFE_FIRE and frame % (2 * C.EVERY) == 0 then OwnGrid(frame) end
    if G.share then
        G.share.Step(frame, ids)
        if frame - (G.shareF or -1e9) >= 1800 then
            G.shareF = frame
            Log(frame, "fire sharing: %d missiles so far, %d of them at a tank already doomed; %d targets given, %d times held (every shot would hit ours)", G.share.shots, G.share.dup, G.share.given, G.share.held or 0)
        end
    end
    local cAt                                                  -- COM_STEP: their commander, where he is now (radar will do)
    if C.COM_STEP then
        for _, rec in ipairs(EI.ArmedRecords()) do
            if rec.c.commander then
                local ex, _, ez = spPos(rec.uid)
                if ex then
                    local n = 0
                    for _, uid in ipairs(ids) do local x, _, z = spPos(uid); if x and not units[uid].hurt and (x - ex) ^ 2 + (z - ez) ^ 2 <= (units[uid].r + (C.COM_STEP.R or 250)) ^ 2 then n = n + 1 end end
                    if n >= (C.COM_STEP.N or 3) then cAt = { x = ex, z = ez, n = n } end
                end
            end
        end
        if cAt and frame - (G.comStepF or -1e9) >= 300 then G.comStepF = frame; Log(frame, "their COMMANDER in reach at %.0f,%.0f: %d Banishers on him, %d missiles at him so far", cAt.x, cAt.z, cAt.n, G.share and G.share.com or 0) end
    end
    local recOf = {}                                            -- (one record per enemy and step, shared by every shooter that sees it: 0.8 GB of garbage in 16 min before)
    for i, uid in ipairs(ids) do
        local u = units[uid]
        local x, _, z = spPos(uid)
        if not Spring.GetUnitTransporter(uid) then
            local near, nd
            local ev = 0
            local seen = C.SAFE_FIRE and (i * C.EVERY + frame) % (2 * C.EVERY) == 0 and {} or nil
            for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, u.r, Spring.ENEMY_UNITS or -4) or {}) do
                if Spring.GetUnitAllyTeam(e) ~= my then
                    local d = UnitDefs[Spring.GetUnitDefID(e) or -1]
                    if seen and not (d and d.canFly) then local ex, _, ez = spPos(e); if ex then local q = recOf[e]; if not q then q = { e, ex, ez, d and d.metalCost or 100 }; recOf[e] = q end; seen[#seen + 1] = q end end
                    if not d or (not d.canFly and #(d.weapons or {}) > 0) then
                        local ex, _, ez = spPos(e)
                        local q = ex and sqrt((ex - x) ^ 2 + (ez - z) ^ 2)
                        if q then ev = ev + (d and (d.customParams and d.customParams.iscommander and 3000 or d.metalCost) or 300) end
                        if q and (not nd or q < nd) then near, nd, u.ex, u.ez = e, q, ex, ez end
                    end
                end
            end
            if seen and #seen > 0 then SafeFire(uid, u, seen, my) elseif seen and u.fs == 0 then FireState(uid, u, 2) end
            local hp, mhp = Spring.GetUnitHealth(uid)
            local f = hp and mhp and mhp > 0 and hp / mhp or 1
            if f < C.HURT then u.hurt = true elseif f >= C.HEALED then u.hurt = nil end
            local walk = C.WALK and near and not u.hurt and ev * C.WALK <= (u.mates or u.v)
            if walk and nd < C.HOLD * u.r then G.walks = (G.walks or 0) + 1 end
            local cd = cAt and not u.hurt and sqrt((cAt.x - x) ^ 2 + (cAt.z - z) ^ 2)
            local st = (C.COM_STEP and C.COM_STEP.STAND or 0.85) * u.r
            if cd and cd <= u.r + (C.COM_STEP.R or 250) and cd > st and (not near or nd >= (C.COM_STEP.CLEAR or 250)) then
                Move(uid, u, cAt.x + (x - cAt.x) / cd * st * 0.95, cAt.z + (z - cAt.z) / cd * st * 0.95, frame, "commander")
            elseif near and nd < C.EDGE * u.r and not walk and not (cd and cd <= u.r and cd > 300 and nd >= (C.COM_STEP.CLEAR or 250)) then
                local step = math.max(C.MIN_STEP, C.BACK * u.r - nd)
                local k = nd > 1 and 1 / nd or 0
                local ax, az = (x - u.ex) * k, (z - u.ez) * k
                -- (bent a little toward home: straight away from one tank can be into the next)
                local hl = math.max(1, sqrt((hx - x) ^ 2 + (hz - z) ^ 2))
                ax, az = ax + 0.35 * (hx - x) / hl, az + 0.35 * (hz - z) / hl
                local al = math.max(0.01, sqrt(ax * ax + az * az))
                Move(uid, u, x + ax / al * step, z + az / al * step, frame, "back")
                G.backs = (G.backs or 0) + 1
            elseif u.hurt then Move(uid, u, hx, hz, frame, "hurt")
            elseif near and nd < C.HOLD * u.r and not walk then
                local dx, _, dz
                if u.turns and Spring.GetUnitDirection then dx, _, dz = Spring.GetUnitDirection(uid) end
                local ax, az = (x - u.ex) / math.max(1, nd), (z - u.ez) / math.max(1, nd)
                if dx and -(dx * ax + dz * az) > C.TURN.DOT then
                    -- to the side the hull is nearer to
                    if u.tag ~= "turn" or frame - (u.ordF or -1e9) >= 45 then
                        local s = (dx * -az + dz * ax) >= 0 and 1 or -1
                        local gx, gz = MM.Clamp(x + (-az * s + 0.35 * ax) * C.TURN.STEP, z + (ax * s + 0.35 * az) * C.TURN.STEP, 100)
                        u.x, u.z, u.ordF, u.tag = gx, gz, frame, "turn"
                        Spring.GiveOrderToUnit(uid, 10, { gx, Spring.GetGroundHeight(gx, gz) or 0, gz }, {})
                        G.turns = (G.turns or 0) + 1
                    end
                elseif u.tag ~= "hold" and not (u.tag == "turn" and frame - u.ordF < 45) then u.tag = "hold"; u.tg = nil; Spring.GiveOrderToUnit(uid, CMD.STOP, {}, {}) end
                G.holds = (G.holds or 0) + 1
            else
                -- rows of ROW across the way, the next row behind
                local g = u.goal
                local tx, tz = x, z
                if g then
                    local row = math.floor((u.slot - 1) / C.ROW)
                    local inrow = math.min(C.ROW, g.n - row * C.ROW)
                    local o, back = ((u.slot - 1) % C.ROW - (inrow - 1) / 2) * C.SPREAD, row * C.ROW_GAP
                    tx, tz = g.x + g.px * o - g.pz * back, g.z + g.pz * o + g.px * back
                end
                if (tx - x) ^ 2 + (tz - z) ^ 2 > 100 * 100 then Move(uid, u, tx, tz, frame, "go") end
            end
        end
    end
end
return M
