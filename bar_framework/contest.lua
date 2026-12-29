-- bar_framework/contest.lua  (unit_runtime CONTEST; nil = off)
-- 2026-12-16, user: "make something new for the brutes you need to use them diffrently than pounders.  The big picture is you fight a little pull
-- back to let rezed units join max like 5 seconds then fight again, do this unitl 2x local advantage and then push further unitl critcal mass is
-- lost" -- and "You want to try and fight with everything in range to shoot but in burtst", "going in and out standing still and fight commanding
-- is not it".  The user's own contest (Mariposa 2026-12-16_07-22-36, order_log): MOVE orders only, a new one every 2-3 s a unit, units moving
-- ~80% of the time, ~650-1000 from the nearest enemy; rez bots resurrecting on the field right behind them.
--
-- ONE group of the contest units (UNITS: Brutes) that no one above MUSTER holds.  Every EVERY frames:
--   the fight     = fresh (FRESH frames) armed enemy ground units within ENGAGE_R of the group's core; L = their value (+ armed statics there),
--                   V = the core's value.  The enemy "front" is the enemy unit nearest the core, u the heading to it.
--   states
--     gather      fewer than FORM_N units: they stand on a line at the rally in front of our front lab.
--     approach    no fight: the line MOVEs on toward the target (an enemy army cell, a wreck field, a building group; the enemy start), a
--                 LEG at a time so it stays a line.  At a wreck field with nothing to fight it holds the field (the rez bots raise it).
--     burst       a fight: the line stands across u at AT x weapon range from the front -- every gun in range at once -- each unit SET_TARGETs
--                 the weakest enemy in its reach (sticky).  It lasts BURST_S, or ends early once the group lost BURST_LOSS of its value in it.
--     regroup     after a burst: the line steps back REGROUP_D (MOVE) for at most REGROUP_S -- the rezzed units and the joiners catch up --
--                 then the next burst.
--     push        V >= ADV x L: the line MOVEs THROUGH the fight toward the next target, shooting what is in reach, until critical mass is
--                 lost (V < CRIT x V at the push start, or V < LOSE x L): then regroup.
--     fall        L > V / ODDS (it cannot take this fight): the line backs off FALL_D and the target is banned for BAN_S.
--   MOVE orders only (no FIGHT, no ATTACK: ground units SET_TARGET and keep moving).  Orders through army_broker at MUSTER, role "CONTEST".
-- REZ: up to min(CAP, ceil(units / PER)) rez bots (rez_broker job "contest", lab orders "contest:rez"): one per hurt unit (REPAIR, lowest hp
--   first), the rest RESURRECT wrecks near the group and behind its front (RECLAIM instead while the reclaim mode is on: no T2 lab yet from
--   TECH_FROM and the bank under TECH_M, or PILE metal of wrecks there -- never while the group is thinning), else they wait BACK behind it.
-- [CONTEST] rows (state changes, a summary every LOG_EVERY).
local M = {}

M.CFG = {
    UNITS       = { corraid = true },
    EVERY       = 15,
    FORM_N      = 6,
    CORE_R      = 900,
    RALLY_AHEAD = 500,
    GAP         = 50,      -- line spacing (elmos between slots, rows too)
    ROW_N       = 16,      -- slots per row; more units: a second row (staggered), ...
    AT          = 0.9,     -- burst line: this x the units' weapon range from the enemy front
    LEG         = 600,     -- approach / push: each MOVE leads the line this far
    ENGAGE_R    = 1600,
    FRESH       = 90,
    BURST_S     = 10,
    BURST_LOSS  = 0.15,
    REGROUP_D   = 350,
    REGROUP_S   = 5,
    ADV         = 2.0,
    CRIT        = 0.6,
    LOSE        = 1.2,
    ODDS        = 0.8,
    FALL_D      = 900,
    BAN_S       = 90,
    STALE_S     = 20,
    TARGET      = { CELL = 800, ARMY_FRESH = 600, WRECK_MIN = 400, W_ARMY = 1.5, W_WRECK = 1.0, W_BLD = 0.6, DIST_SCALE = 2500, STICK = 1.4 },
    REZ         = { CAP = 30, PER = 3, PRIO = 96, REPAIR_BELOW = 0.9, R = 1000, BACK = 250, CLEAR = 250, TIER = "normal",
                    RECLAIM = { THIN = 0.2, TECH_FROM = 8 * 60 * 30, TECH_M = 3000, PILE = 3000, HOLD_S = 15 } },
    LOG_EVERY   = 1800,
    WRECK_R     = 40,      -- (WRECK_CLEAR) a slot this close to a feature is moved
    PRESS       = 3,       -- (PRESS) this x every known enemy army: wreck fields are not targets
    AHEAD_SLACK = nil,     -- (AHEAD) a target at most this much nearer our home than the group (beyond NEAR_R); nil = off
    NEAR_R      = 1500,
    RANGE_MIN   = nil,     -- (2026-12-21) true: a front's standoff uses the shortest weapon range of its units (Tigers with Brutes), not the first unit's
}
local C = M.CFG

local ARMY, EI, MM, RB, RC, teamID
local CMD_MOVE, CMD_REPAIR, CMD_RECLAIM = 10, 40, 90
local CMD_RESURRECT = (CMD and CMD.RESURRECT) or 125
local CMD_SET_TARGET = 34923
local defs = {}
local G = { members = {}, state = "gather", sinceF = 0, target = nil, ban = {}, vh = {} }
local focus = {}          -- [uid] = enemy uid (the set target)
local rezBots = {}        -- [uid] = true (adopted)
local assign = {}         -- [rez bot uid] = army_broker spec
local rezDef = nil
local logF = -1e9

local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function Alive(uid) return uid and Spring.GetUnitDefID(uid) ~= nil end
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Echo(frame, fmt, ...) Spring.Echo("[CONTEST] " .. Clock(frame) .. " " .. string.format(fmt, ...)) end
local function Cost(defID) local d = UnitDefs[defID or -1]; return d and ((d.metalCost or 0) + (d.energyCost or 0) / 70) or 0 end

function M.Init(o)
    ARMY, EI, MM, RB, RC, teamID = o.ARMY, o.EI, o.MM, o.RB, o.RC, o.teamID
    for k, v in pairs(o.cfg or {}) do
        if type(v) == "table" and type(C[k]) == "table" and k ~= "UNITS" then for k2, v2 in pairs(v) do C[k][k2] = v2 end
        else C[k] = v end
    end
    defs = {}
    for name in pairs(C.UNITS) do local d = UnitDefNames[name]; if d then defs[d.id] = true end end
    local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")
    local rd = UnitDefNames[(ROLES.Get and ROLES.Get("rez_bot")) or "cornecro"] or UnitDefNames["cornecro"]
    rezDef = rd and rd.id
    if RB and RB.AddJob and C.REZ then
        if RB.RemoveJob then RB.RemoveJob("contest") end
        RB.AddJob{ name = "contest", prio = C.REZ.PRIO, urgent = true,
            find = function(bot) if assign[bot.uid] and RB.ClearR(bot.x, bot.z, C.REZ.CLEAR) then return { fid = bot.uid } end end,
            valid = function(bot, st) return assign[bot.uid] ~= nil and RB.ClearR(bot.x, bot.z, C.REZ.CLEAR) end,
            claim = function(bot, st) return assign[bot.uid] end }
    end
end

local FREE = { BLOB = true, LINE = true, CONTEST = true, MUSTER = true, PUSH = true }
local function Mine(uid)
    local HT = HUMAN_TAKEOVER
    if HT and HT.owned[uid] then return false end
    local r = ARMY.RoleOf(uid)
    return r == nil or FREE[r]
end
local function Claim(frame, uid, x, z)
    x, z = MM.Clamp(x, z, 100)
    ARMY.Claim(ARMY.PRIO.MUSTER, uid, { role = "CONTEST", cmd = CMD_MOVE, x = x, z = z, eps = 60 }, frame)
end

-- the rally: in front of the lab nearest the enemy
local function Rally()
    local fx, fz = MM.Foe()
    local best, bd
    for _, uid in ipairs(Spring.GetTeamUnits(teamID) or {}) do
        local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
        if d and d.isFactory then
            local x, _, z = Spring.GetUnitPosition(uid)
            local dd = x and Dist(x, z, fx, fz)
            if dd and (not bd or dd < bd) then best, bd = { x = x, z = z }, dd end
        end
    end
    if not best then local hx, hz = MM.Home(); best = { x = hx, z = hz } end
    local d = math.max(1, Dist(best.x, best.z, fx, fz))
    return best.x + (fx - best.x) / d * C.RALLY_AHEAD, best.z + (fz - best.z) / d * C.RALLY_AHEAD
end

-- line slots: n units on rows of ROW_N across the heading (ux, uz), centred on (lx, lz); row r is r x GAP behind, staggered
-- one line of m units: rows of at most `width` across, staggered, centred on (lx, lz), facing (ux, uz); appended to `out`
local function LineSlots(out, m, lx, lz, ux, uz, width, depth)
    local px, pz = -uz, ux
    local rows = math.max(1, math.ceil(m / width))
    if depth then rows = math.min(rows, depth) end
    local per = math.ceil(m / rows)
    for i = 1, m do
        local r, c = math.floor((i - 1) / per), (i - 1) % per
        local inRow = math.min(per, m - r * per)
        local off = (c - (inRow - 1) / 2 + (r % 2) * 0.5) * C.GAP
        out[#out + 1] = { x = lx + px * off - ux * r * C.GAP, z = lz + pz * off - uz * r * C.GAP }
    end
end
-- WINGS (2026-12-16, user: "spread the brutes out over a larger area so they don't get stuck on each other as much I would say max 4 deep"):
-- a line is at most MAX_WIDTH across and MAX_DEPTH deep; more units make more LINES (wings) side by side, WING_GAP apart, each turned to face a
-- pivot PIVOT ahead of the group's line centre (the outer wings come in at an angle from the flanks).  At most MAX_WINGS (then the lines widen).
-- (A 300-unit single row would be ~4.5k wide: its ends out of the fight and outside the core radius.)
-- All slots are returned sorted by their sideways position across the heading, so the i-th unit from the left (ByLateral) gets the i-th slot
-- from the left: no unit crosses another to reach its slot.  (Before, slots ran row by row: with 2+ rows the right half of the group crossed
-- over to fill the back row from its left end.)
local function Slots(n, lx, lz, ux, uz)
    local out = {}
    local W, Dp = C.MAX_WIDTH or C.ROW_N, C.MAX_DEPTH
    local px, pz = -uz, ux
    local wings = 1
    if C.MAX_WIDTH and Dp then wings = math.min(C.MAX_WINGS or 5, math.max(1, math.ceil(n / (W * Dp)))) end
    if wings == 1 then
        LineSlots(out, n, lx, lz, ux, uz, W, Dp)
    else
        local piv = C.PIVOT or 1200
        local pvx, pvz = lx + ux * piv, lz + uz * piv
        local base, extra = math.floor(n / wings), n % wings
        local widths, total = {}, 0
        for w = 1, wings do
            local m = base + ((w <= extra) and 1 or 0)
            local rows = math.max(1, math.min(Dp, math.ceil(m / W)))
            local per = math.ceil(m / rows)
            widths[w] = { m = m, span = (per - 1) * C.GAP }
            total = total + widths[w].span + ((w > 1) and (C.WING_GAP or 200) or 0)
        end
        local at = -total / 2
        for w = 1, wings do
            local lat = at + widths[w].span / 2
            at = at + widths[w].span + (C.WING_GAP or 200)
            local ccx, ccz = lx + px * lat, lz + pz * lat                   -- side by side across the heading
            local dx, dz = pvx - ccx, pvz - ccz                             -- each wing faces the pivot
            local dd = math.max(1, math.sqrt(dx * dx + dz * dz))
            LineSlots(out, widths[w].m, ccx, ccz, dx / dd, dz / dd, math.max(W, math.ceil(widths[w].m / Dp)), Dp)
        end
    end
    -- sideways order (the units are matched to slots left to right)
    for _, p in ipairs(out) do p.lat = (p.x - lx) * px + (p.z - lz) * pz end
    table.sort(out, function(a, b) return a.lat < b.lat end)
    return out
end

-- units in sideways order (so slots do not cross)
local function ByLateral(units, cx, cz, ux, uz)
    local px, pz = -uz, ux
    table.sort(units, function(a, b)
        local la, lb = (a.x - cx) * px + (a.z - cz) * pz, (b.x - cx) * px + (b.z - cz) * pz
        if la ~= lb then return la < lb end
        return a.uid < b.uid
    end)
end
-- WRECK_CLEAR (2026-12-16, user: "make sure that the brutes consider wrecks when pathing.  They are getting stuck on wrecks a lot"): a slot on a
-- wreck (a feature within WRECK_R) moves sideways / back by up to 2 x GAP to the first clear spot
local function ClearSlot(x, z, ux, uz)
    local R = C.WRECK_R or 0
    if R <= 0 or not Spring.GetFeaturesInCylinder then return x, z end
    local px, pz = -uz, ux
    local tries = { { 0, 0 }, { 0.5, 0 }, { -0.5, 0 }, { 1, 0 }, { -1, 0 }, { 0, -0.7 }, { 0.7, -0.7 }, { -0.7, -0.7 }, { 0, -1.4 } }
    for _, t in ipairs(tries) do
        local sx, sz = x + px * t[1] * C.GAP - ux * t[2] * C.GAP, z + pz * t[1] * C.GAP - uz * t[2] * C.GAP
        if #(Spring.GetFeaturesInCylinder(sx, sz, R) or {}) == 0 then return sx, sz end
    end
    return x, z
end
local function LineTo(frame, units, cx, cz, lx, lz, ux, uz)
    ByLateral(units, cx, cz, ux, uz)
    local sl = Slots(#units, lx, lz, ux, uz)
    for _, p in ipairs(sl) do p.x, p.z = ClearSlot(p.x, p.z, ux, uz) end
    for i, u in ipairs(units) do Claim(frame, u.uid, sl[i].x, sl[i].z) end
end

-- the fight near (cx, cz): fresh armed enemy ground units within ENGAGE_R; their value, the nearest one, the list
local function Fight(frame, cx, cz)
    local L, near, nd, list = 0, nil, nil, {}
    local R2 = C.ENGAGE_R * C.ENGAGE_R
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.armed and not c.air and c.hitsGnd ~= false and not c.scout and (not c.mobile or true) then
            local fresh = (not c.mobile) or frame - rec.frame <= C.FRESH
            local d2 = (rec.x - cx) ^ 2 + (rec.z - cz) ^ 2
            if fresh and d2 <= R2 then
                L = L + (c.value or 0) * (c.mobile and 1 or 2)
                list[#list + 1] = rec
                if not nd or d2 < nd then near, nd = rec, d2 end
            end
        end
    end
    return L, near, list
end

-- the target when there is no fight: enemy army cells, wreck fields, building groups (value over distance), banned ones skipped
local function Grid(cell, pts)
    local cells, out = {}, {}
    for _, p in ipairs(pts) do
        local key = math.floor(p.x / cell) * 100003 + math.floor(p.z / cell)
        local e = cells[key]
        if not e then e = { key = key, v = 0, sx = 0, sz = 0 }; cells[key] = e end
        e.v, e.sx, e.sz = e.v + p.v, e.sx + p.x * p.v, e.sz + p.z * p.v
    end
    for _, e in pairs(cells) do if e.v > 0 then out[#out + 1] = { key = e.key, x = e.sx / e.v, z = e.sz / e.v, v = e.v } end end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end
-- the enemy GROUND threat at (x, z): armed ground units (no aircraft -- 2026-12-16, user: "I saw the brutes get stoped by shurkien ... there were
-- plenty of fighters": EI.ThreatAt's "ground" channel counts Shurikens; the fighters answer those), mobile ones seen in the last FRESH_S
local function GroundThreat(frame, x, z)
    local t = 0
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.armed and not c.air and c.hitsGnd ~= false and not c.scout then
            local reach
            if c.mobile then if frame - rec.frame <= (C.THREAT_FRESH_S or 30) * 30 then reach = (c.range or 0) + 400 end
            else reach = (c.range or 0) + 250 end
            if reach and (rec.x - x) ^ 2 + (rec.z - z) ^ 2 <= reach * reach then t = t + (c.value or 0) * (c.mobile and 1 or 2) end
        end
    end
    return t
end

-- DEFENCE IN TIME (2026-12-16, game t1g_48i: from 7:39 a 17-33 Brute group "pushed" into the middle of the enemy base -- nothing was near it,
-- the whole army came -- and lost 28k for 16.8k by 11:00; the group never rebuilt): the enemy that can fight at (x, z) by the time the group is
-- there: armed ground units seen in the last THREAT_FRESH_S that can close to range within eta + KILL_S at their own speed, plus statics in range
-- (x 2).  Aircraft are the fighters' job.
local function DefenceAt(frame, x, z, eta)
    local t = 0
    local win = eta + (C.KILL_S or 15)
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.armed and not c.air and c.hitsGnd ~= false and not c.scout then
            local dd = math.sqrt((rec.x - x) ^ 2 + (rec.z - z) ^ 2)
            if c.mobile then
                if frame - rec.frame <= (C.THREAT_FRESH_S or 30) * 30 then
                    local ud = rec.defID and UnitDefs[rec.defID]
                    local sp = math.max(1, (ud and ud.speed) or 40)
                    if (dd - (c.range or 0)) / sp <= win then t = t + (c.value or 0) end
                end
            elseif dd <= (c.range or 0) + 250 then
                t = t + (c.value or 0) * 2
            end
        end
    end
    return t
end
M.DefenceAt = DefenceAt

local function PickTarget(frame, cx, cz, V, press)
    local K = C.TARGET
    local cands = {}
    local army, wl, bl = {}, {}, {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.mobile and not c.air and c.armed and not c.scout and frame - rec.frame <= K.ARMY_FRESH then army[#army + 1] = { x = rec.x, z = rec.z, v = c.value or 0 } end
    end
    for _, w in ipairs((RB and RB.AllWrecks and RB.AllWrecks()) or {}) do if w.x and (w.metal or 0) > 0 then wl[#wl + 1] = { x = w.x, z = w.z, v = w.metal } end end
    for _, rec in ipairs(EI.EcoRecords()) do
        local c = rec.c
        if c and not c.mobile and rec.x then bl[#bl + 1] = { x = rec.x, z = rec.z, v = math.max(1, c.value or 0) } end
    end
    for _, e in ipairs(Grid(K.CELL, army)) do cands[#cands + 1] = { kind = "army", key = "a" .. e.key, x = e.x, z = e.z, v = e.v, w = e.v * K.W_ARMY } end
    -- PRESS (2026-12-16, tracking_log #24, user: "If you have an advantage you always need to press it"; game t1g_47a: the group held a wreck
    -- field 13:37-17:37 with a 4-9x lead): pushing, or PRESS x every known enemy army cell, it skips the wreck fields (the rez bots keep them)
    for _, e in ipairs(press and {} or Grid(K.CELL, wl)) do if e.v >= K.WRECK_MIN then cands[#cands + 1] = { kind = "wrecks", key = "w" .. e.key, x = e.x, z = e.z, v = e.v, w = e.v * K.W_WRECK } end end
    for _, e in ipairs(Grid(K.CELL, bl)) do cands[#cands + 1] = { kind = "buildings", key = "b" .. e.key, x = e.x, z = e.z, v = e.v, w = e.v * K.W_BLD } end
    local best, bs, cur, cs
    local t = G.target
    -- AHEAD (2026-12-16, user: "Brutes still too hesitent ... they are steping back for no reason"; t1g_48f 8:48: it turned for an enemy army cell on
    -- OUR half 1.5k behind it): a candidate must not be more than AHEAD_SLACK nearer our home than the group (along home -> foe) unless it is
    -- within NEAR_R of the group, and no enemy army cell on our own half unless within NEAR_R (the base defends itself)
    local gF = MM.Forward and MM.Forward(cx, cz) or 0
    local D = MM.Dist and MM.Dist() or 1e9
    for _, cd in ipairs(cands) do
        local ok = true
        -- WRECK_FWD (nil = off; 2026-12-24, game fix1 11:19-14:19: 41-75 Brutes, 11-20k, stood in our own base with wreck fields there as their target): a wreck field nearer our home
        -- than this part of the way is the rez bots', not the front's
        if C.WRECK_FWD and cd.kind == "wrecks" and MM.Forward and MM.Forward(cd.x, cd.z) < C.WRECK_FWD * D then ok = false end
        if MM.Forward and C.AHEAD_SLACK then
            local f = MM.Forward(cd.x, cd.z)
            local near = Dist(cx, cz, cd.x, cd.z) <= (C.NEAR_R or 1500)
            if not near and (f < gF - C.AHEAD_SLACK or (cd.kind == "army" and f < 0.5 * D)) then ok = false end
            -- CHASE_MIN (off by default; user 2026-12-23: "just defend with reinforce we don't want to chase to our side of the map"): an army cell on our own half worth less
            -- than this x the group is the base's, near or not (game hi1, 8:29-9:24: 17-31 Brutes followed raiders worth 800-1200 from the middle into our base)
            if C.CHASE_MIN and cd.kind == "army" and f < 0.5 * D and cd.v < C.CHASE_MIN * V then ok = false; G.left = (G.left or 0) + 1 end
        end
        if ok and not (G.ban[cd.key] and frame < G.ban[cd.key]) then
            local threat = C.TARGET_ODDS and DefenceAt(frame, cd.x, cd.z, Dist(cx, cz, cd.x, cd.z) / (C.SPEED or 60)) or GroundThreat(frame, cd.x, cd.z)
            if (C.TARGET_ODDS and V >= C.TARGET_ODDS * threat) or (not C.TARGET_ODDS and threat <= V / C.ODDS) then
                local sc = cd.w / (1 + Dist(cx, cz, cd.x, cd.z) / K.DIST_SCALE)
                if t and t.key == cd.key then cur, cs = cd, sc end
                if not bs or sc > bs then best, bs = cd, sc end
            end
        end
    end
    if cur and best ~= cur and bs < K.STICK * cs then best = cur end
    if not best then
        -- HOLD_FRAC (2026-12-16, t1g_48i: "nothing it can take on" sent the group to the enemy START -- into their base): it holds HOLD_FRAC of the
        -- way to the enemy (the rez bots and the new units build it up) until a target passes
        if C.HOLD_FRAC and MM.PointAt and MM.Dist then
            local hx, hz = MM.PointAt(C.HOLD_FRAC * MM.Dist(), 0)
            return { kind = "hold", key = "hold", x = hx, z = hz, v = 0 }
        end
        local fx, fz = MM.Foe(); return { kind = "start", key = "start", x = fx, z = fz, v = 0 }
    end
    return best
end

-- ── rez bots ────────────────────────────────────────────────────────────────
local t2Defs = nil
local function ReclaimMode(frame, V, wMetal)
    local fl = RB and RB.Floating and RB.Floating()        -- (rez_broker FLOAT: raise only while metal floats)
    if fl ~= nil then return not fl end
    local K = C.REZ.RECLAIM
    if not K then return false end
    G.vh[#G.vh + 1] = { f = frame, v = V }
    while #G.vh > 1 and frame - G.vh[1].f > 1800 do table.remove(G.vh, 1) end
    local thinning = V < (1 - K.THIN) * G.vh[1].v
    local why
    if not thinning then
        if not t2Defs then
            t2Defs = {}
            for did, d in pairs(UnitDefs) do if d.isFactory and tonumber((d.customParams or {}).techlevel or 1) == 2 then t2Defs[#t2Defs + 1] = did end end
        end
        local cur = Spring.GetTeamResources(teamID, "metal")
        local noT2 = #t2Defs > 0 and #(Spring.GetTeamUnitsByDefs(teamID, t2Defs) or {}) == 0
        if noT2 and frame >= K.TECH_FROM and (cur or 0) < K.TECH_M then why = "tech" elseif wMetal >= K.PILE then why = "pile" end
    end
    local want = why ~= nil
    if G.rcMode ~= nil and want ~= G.rcMode and frame - (G.rcF or -1e9) < K.HOLD_S * 30 then return G.rcMode end
    if want ~= G.rcMode then
        G.rcMode, G.rcF = want, frame
        Echo(frame, "rez bots %s (%s; group %.0f, 60 s ago %.0f, wrecks %.0f)", want and "RECLAIM" or "resurrect", why or (thinning and "thinning" or "nothing to pay for"),
            V, G.vh[1].v, wMetal)
    end
    return want
end

local function RezStep(frame, core, cx, cz, ux, uz, front, V)
    local Z = C.REZ
    assign = {}
    if not (Z and RC and RB) then return end
    local want = math.min(Z.CAP, math.ceil(#core / Z.PER))
    -- adopt / release
    local LO = WG and WG.LabOrders
    local mine = {}
    for uid in pairs(rezBots) do if Alive(uid) then mine[#mine + 1] = uid else rezBots[uid] = nil end end
    if #mine < want then
        local cand = {}
        for _, uid in ipairs(RC.Members() or {}) do
            if not rezBots[uid] then
                local st = RB.State and RB.State(uid)
                if not (st and (st.job == "patient" or st.job == "push")) then
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x then cand[#cand + 1] = { uid = uid, d = Dist(x, z, cx, cz) - ((LO and LO.Origin and LO.Origin(uid) == "contest:rez") and 1e6 or 0) } end
                end
            end
        end
        table.sort(cand, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.uid < b.uid end)
        for _, c in ipairs(cand) do if #mine >= want then break end; rezBots[c.uid] = true; mine[#mine + 1] = c.uid end
    end
    while #mine > want do rezBots[table.remove(mine)] = nil end
    if LO and rezDef then
        local short = want - #mine
        if short > 0 then LO.Request("contest:rez", { picks = { UnitDefs[rezDef].name }, n = short, tier = Z.TIER, require = false })
        else LO.Drop("contest:rez") end
    end
    local mb = WG and WG.MetalBot
    if mb then mb.push = mb.push or {}; mb.push.rezWant, mb.push.rezHave, mb.push.frame = 0, #mine, frame end
    if #mine == 0 then return end
    -- jobs: hurt units (lowest hp first), wrecks near the group and not past its front
    local hurt = {}
    for _, u in ipairs(core) do
        local hp, mx = Spring.GetUnitHealth(u.uid)
        if hp and mx and mx > 0 and hp / mx < Z.REPAIR_BELOW then hurt[#hurt + 1] = { uid = u.uid, x = u.x, z = u.z, h = hp / mx } end
    end
    table.sort(hurt, function(a, b) return a.h < b.h end)
    local wr, wMetal = {}, 0
    for _, w in ipairs((RB.AllWrecks and RB.AllWrecks()) or {}) do
        if w.x and Dist(w.x, w.z, cx, cz) <= Z.R and (w.x - cx) * ux + (w.z - cz) * uz <= front and RB.ClearR(w.x, w.z, Z.CLEAR) then
            wr[#wr + 1] = w; wMetal = wMetal + (w.metal or 0)
        end
    end
    local reclaim = ReclaimMode(frame, V, wMetal)
    -- AREA_REZ (2026-12-16, user: "Still saw rez bots repaire insted of rezing first just use the inbuilt area rez if you can that works well"):
    -- every bot gets the engine's AREA RESURRECT round a point AREA_BACK behind the group's centre, radius AREA_R (re-given only when the point
    -- moved > 200); no repair or per-wreck jobs
    if Z.AREA_R then
        -- AREA_CELLS (2026-12-16, user: "The rez bots were not used well ... standing there doing nothing ... Just make sure the rezing is
        -- happening"): the area command went round a fixed point AREA_BACK behind the group; with no wreck in that circle it ended at once and
        -- was not re-given until the point moved 200 -- the bots stood.  Now: wreck cells (CELL_R) with metal to raise within AREA_FIND of the
        -- group and not past its front + AREA_AHEAD, best metal / distance first; each bot takes a different cell (round robin); no cell -> the
        -- old point behind the group.
        local cells = {}
        local CR = Z.CELL_R or 400
        for _, w in ipairs((RB.AllWrecks and RB.AllWrecks()) or {}) do
            if w.x and (w.metal or 0) > 0 and Dist(w.x, w.z, cx, cz) <= (Z.AREA_FIND or 1600)
               and (w.x - cx) * ux + (w.z - cz) * uz <= front + (Z.AREA_AHEAD or 150) then
                local k = math.floor(w.x / CR) * 100003 + math.floor(w.z / CR)
                local e = cells[k]
                if not e then e = { m = 0, sx = 0, sz = 0 }; cells[k] = e end
                e.m, e.sx, e.sz = e.m + w.metal, e.sx + w.x * w.metal, e.sz + w.z * w.metal
            end
        end
        local list = {}
        for _, e in pairs(cells) do
            if e.m >= (Z.CELL_MIN or 60) then
                local x, z = e.sx / e.m, e.sz / e.m
                list[#list + 1] = { x = x, z = z, s = e.m / (1 + Dist(x, z, cx, cz) / 1000) }
            end
        end
        table.sort(list, function(p, q) return p.s > q.s end)
        local ax, az = cx - ux * (Z.AREA_BACK or 150), cz - uz * (Z.AREA_BACK or 150)
        for i, uid in ipairs(mine) do
            local c = list[#list > 0 and ((i - 1) % #list) + 1 or 0]
            assign[uid] = { role = "REZ", cmd = reclaim and CMD_RECLAIM or CMD_RESURRECT, x = c and c.x or ax, z = c and c.z or az,
                            radius = c and math.max(Z.AREA_R, CR) or Z.AREA_R, eps = 120 }
        end
        return
    end
    local mu = Game and Game.maxUnits or 32000
    local free = {}
    for _, uid in ipairs(mine) do local x, _, z = Spring.GetUnitPosition(uid); if x then free[#free + 1] = { uid = uid, x = x, z = z } end end
    local function Take(x, z)
        local bi, bd
        for i, b in ipairs(free) do local d = Dist(b.x, b.z, x, z); if not bd or d < bd then bi, bd = i, d end end
        return bi and table.remove(free, bi)
    end
    for _, h in ipairs(hurt) do
        local b = Take(h.x, h.z)
        if not b then break end
        assign[b.uid] = { role = "REZ", cmd = CMD_REPAIR, targetID = h.uid }
    end
    local busy = {}
    for _, w in ipairs(wr) do
        if #free == 0 then break end
        local name = Spring.GetFeatureResurrect and Spring.GetFeatureResurrect(w.fid)
        local raise = not reclaim and name and name ~= "" and UnitDefNames[name]
        local b = Take(w.x, w.z)
        if b then assign[b.uid] = { role = "REZ", cmd = raise and CMD_RESURRECT or CMD_RECLAIM, targetID = w.fid + mu }; busy[w.fid] = true end
    end
    for i, b in ipairs(free) do
        local off = (i - (#free + 1) / 2) * 60
        assign[b.uid] = { role = "REZ", cmd = CMD_MOVE, x = cx - ux * Z.BACK - uz * off, z = cz - uz * Z.BACK + ux * off, eps = 80 }
    end
end

-- focus fire: each unit with a foe in reach SET_TARGETs the weakest one in its reach (kept while it lives and is in reach)
local function Focus(core, list)
    if #list == 0 then return end
    local hpOf = {}
    for _, rec in ipairs(list) do if rec.c.mobile then hpOf[rec.uid] = Spring.GetUnitHealth(rec.uid) end end
    for _, u in ipairs(core) do
        local d = UnitDefs[u.defID]
        local r = (d and d.maxWeaponRange or 300) + 20
        local cur = focus[u.uid]
        local keep = false
        if cur and hpOf[cur] then
            local x, _, z = Spring.GetUnitPosition(cur)
            keep = x and Dist(x, z, u.x, u.z) <= r
        end
        if not keep then
            local best, bh
            for _, rec in ipairs(list) do
                local h = hpOf[rec.uid]
                if h and Dist(rec.x, rec.z, u.x, u.z) <= r and (not bh or h < bh) then best, bh = rec.uid, h end
            end
            if best and best ~= cur then Spring.GiveOrderToUnit(u.uid, CMD_SET_TARGET, { best }, {}); focus[u.uid] = best
            elseif not best then focus[u.uid] = nil end
        end
    end
end

local function SetState(frame, s, why)
    if G.state ~= s then
        Echo(frame, "%s -> %s (%s)", G.state, s, why or "")
        G.state, G.sinceF = s, frame
    end
end

-- ── FRONTS (2026-12-16; nil = off: the burst / regroup machine below) ─────────────────────────────────────────────────────────────────────────
-- user 2026-12-16: "The way to attack an enemy that holds is to go around ... If you have 2x-3x army value keep 1.5x in front of where they are
-- holding and send the rest to attack somewhere else.  This is part of combat width ... you push as far up as the enemy will let you, the units
-- don't hold then advance ... Holding implies slow, you almost never want to be slow."  Arena (knowledge/learning/studies/2026-12-16_*): a
-- concave that follows the enemy's front, back row in reach, spaced, gives ground where out-gunned, closes in only when far ahead.
--   fronts   the contest units belong to one of up to MAX fronts; front 1 is the main push (PickTarget's targets).  Every RESIZE frames each
--            front's NEED = SIZE x the enemy that can fight it in time (DefenceAt at its core, eta 0 -- KILL_S of reach -- or the fight's
--            value); new units go to the front most short of its need.  Front 1's surplus over its need, once >= OPEN_MIN, opens a new front at
--            the enemy's eco (an eco cell >= SEP from the other fronts that the surplus beats OPEN_ODDS x counting the defence in time) -- its
--            units are front 1's nearest to that target.  A front that is empty, out-gunned (V < FALL x L) or out of targets merges into front 1.
--   per front, always moving (no timed burst / regroup):  no enemy near -> ADVANCE: a LEG at a time toward its target.  In a fight (fresh
--            enemies within ENGAGE_R; ratio = V / L with hysteresis):  ENGAGE (GIVE..PRESS): the concave at the standoff where the back row
--            reaches;  PRESS (>= PRESS): the concave at DIVE_AT x range -- close in;  GIVE (< GIVE): the concave just outside their reach, still
--            facing them;  FALL (< FALL): back FALL_D, the target banned.
--   concave  row 0 follows the enemy's front edge (per lateral strip, the enemy nearest us) at the standoff; horns wrap its ends (<= HORN deg);
--            DEPTH_MIN rows, more when the hull is full; slots matched to units in lateral order; slots moved off wrecks (ClearSlot).
local function Core(us)
    if #us == 0 then return {}, {}, nil, nil, 0 end
    local xs, zs = {}, {}
    for i, u in ipairs(us) do xs[i], zs[i] = u.x, u.z end
    table.sort(xs); table.sort(zs)
    local mx, mz = xs[math.ceil(#xs / 2)], zs[math.ceil(#zs / 2)]
    local core, far, cx, cz, V = {}, {}, 0, 0, 0
    local R = C.FRONTS.CORE_R or C.CORE_R
    for _, u in ipairs(us) do
        if Dist(u.x, u.z, mx, mz) <= R then core[#core + 1] = u; cx, cz, V = cx + u.x, cz + u.z, V + Cost(u.defID) else far[#far + 1] = u end
    end
    if #core == 0 then
        core, far, cx, cz, V = us, {}, 0, 0, 0
        for _, u in ipairs(us) do cx, cz, V = cx + u.x, cz + u.z, V + Cost(u.defID) end
    end
    local Vall = V
    for _, u in ipairs(far) do Vall = Vall + Cost(u.defID) end
    return core, far, cx / #core, cz / #core, V, Vall
end

-- the shortest weapon range among the units (2026-12-21: Tigers 410 join Brutes 350 -- the standoff must keep the shorter guns in reach; it was
-- the first core unit's range).  Opt-in: C.RANGE_MIN (nil = the first core unit's range, as before).
local function MinRange(units)
    if not C.RANGE_MIN then local d0 = units[1] and UnitDefs[units[1].defID]; return (d0 and d0.maxWeaponRange) or 300 end
    local r
    for _, u in ipairs(units) do
        local d = UnitDefs[u.defID]
        local w = d and d.maxWeaponRange
        if w and w > 0 and (not r or w < r) then r = w end
    end
    return r or 300
end

local function ConcaveTo(frame, units, list, cx, cz, range, stand)
    local F = C.FRONTS
    local gap = G.gapNow or F.GAP or C.GAP
    local ex, ez, n = 0, 0, 0
    for _, rec in ipairs(list) do ex, ez, n = ex + rec.x, ez + rec.z, n + 1 end
    if n == 0 or #units == 0 then return end
    ex, ez = ex / n, ez / n
    local vx, vz = cx - ex, cz - ez
    local vd = math.max(1, math.sqrt(vx * vx + vz * vz))
    vx, vz = vx / vd, vz / vd
    local px, pz = -vz, vx
    local BIN = math.max(gap, 60)
    local front, Lmin, Lmax = {}, 1e9, -1e9
    for _, rec in ipairs(list) do
        local a, l = (rec.x - ex) * vx + (rec.z - ez) * vz, (rec.x - ex) * px + (rec.z - ez) * pz
        local k = math.floor(l / BIN)
        if not front[k] or a > front[k] then front[k] = a end
        if l < Lmin then Lmin = l end
        if l > Lmax then Lmax = l end
    end
    local function FrontAt(l)
        local k = math.floor(l / BIN)
        local best
        for j = k - 1, k + 1 do if front[j] and (not best or front[j] > best) then best = front[j] end end
        if best then return best end
        local near, nd
        for j, a in pairs(front) do local d = math.abs(j - k); if not nd or d < nd then near, nd = a, d end end
        return near or 0
    end
    local N = #units
    local depth = F.DEPTH_MIN or 2
    local function Stand0(dp) return math.max(0.5 * range, range - (dp - 1) * gap - 20) end
    local st0 = stand or Stand0(depth)
    local nMid = math.max(1, math.floor((Lmax - Lmin) / gap) + 1)
    local hornMax = (F.HORN or 100) * math.pi / 180
    local hornSlots = math.max(0, math.floor(hornMax * st0 / gap))
    local cap = nMid + 2 * hornSlots
    if math.ceil(N / depth) > cap then
        depth = math.ceil(N / cap)                         -- more rows rather than wrapping behind them
        if not stand then st0 = Stand0(math.min(depth, F.DEPTH_REACH or 3)) end
    end
    local nPer = math.ceil(N / depth)
    local ts = {}
    local mid = (Lmin + Lmax) / 2
    if nPer <= nMid then
        for j = 1, nPer do ts[j] = { kind = "m", l = mid + (j - (nPer + 1) / 2) * gap } end
    else
        local h = math.min(2 * hornSlots, nPer - nMid)
        local hl, hr = math.floor(h / 2), h - math.floor(h / 2)
        local midN = nPer - h
        for j = hl, 1, -1 do ts[#ts + 1] = { kind = "L", th = j * gap / st0 } end
        for j = 1, midN do ts[#ts + 1] = { kind = "m", l = mid + (j - (midN + 1) / 2) * gap } end
        for j = 1, hr do ts[#ts + 1] = { kind = "R", th = j * gap / st0 } end
    end
    local fL, fR = FrontAt(Lmin), FrontAt(Lmax)
    local function SlotPos(t, row)
        local sd = st0 + row * gap
        if t.kind == "m" then
            local a = FrontAt(t.l)
            return ex + px * t.l + vx * (a + sd), ez + pz * t.l + vz * (a + sd)
        end
        local sg, l0, a0 = (t.kind == "R") and 1 or -1, (t.kind == "R") and Lmax or Lmin, (t.kind == "R") and fR or fL
        local hx, hz = ex + px * l0 + vx * a0, ez + pz * l0 + vz * a0
        local th = t.th * st0 / math.max(1, sd)
        local c_, s_ = math.cos(th), math.sin(th)
        return hx + sd * (vx * c_ + sg * px * s_), hz + sd * (vz * c_ + sg * pz * s_)
    end
    -- units in lateral order; per column the one nearest the enemy takes row 0
    table.sort(units, function(a, b)
        local la, lb = (a.x - ex) * px + (a.z - ez) * pz, (b.x - ex) * px + (b.z - ez) * pz
        if la ~= lb then return la < lb end
        return a.uid < b.uid
    end)
    local ui = 1
    for j, t in ipairs(ts) do
        local grp = {}
        local left = N - ui + 1
        local take = math.min(depth, math.max(1, math.ceil(left / (#ts - j + 1))))
        for _ = 1, take do if units[ui] then grp[#grp + 1] = units[ui]; ui = ui + 1 end end
        table.sort(grp, function(a, b) return ((a.x - ex) * vx + (a.z - ez) * vz) < ((b.x - ex) * vx + (b.z - ez) * vz) end)
        for row, u in ipairs(grp) do
            local sx, sz = SlotPos(t, row - 1)
            sx, sz = ClearSlot(sx, sz, -vx, -vz)
            Claim(frame, u.uid, sx, sz)
        end
    end
end

-- an eco cell for a new front: enemy eco >= SEP from every front's core and target, beaten OPEN_ODDS x by `V` counting the defence in time
local function OpenTarget(frame, fromX, fromZ, V, avoid, ban)
    local F, K = C.FRONTS, C.TARGET
    local bl = {}
    for _, rec in ipairs(EI.EcoRecords()) do
        local c = rec.c
        if c and not c.mobile and rec.x then bl[#bl + 1] = { x = rec.x, z = rec.z, v = math.max(1, c.value or 0) } end
    end
    local best, bs
    local D = MM.Dist and MM.Dist() or 1e9
    for _, e in ipairs(Grid(K.CELL, bl)) do
        local key = "e" .. e.key
        local ok = not (ban[key] and frame < ban[key])
        if ok and MM.Forward and MM.Forward(e.x, e.z) < 0.5 * D then ok = false end
        if ok then for _, p in ipairs(avoid) do if Dist(e.x, e.z, p[1], p[2]) < (F.SEP or 1800) then ok = false; break end end end
        if ok then
            local d = Dist(fromX, fromZ, e.x, e.z)
            local def = DefenceAt(frame, e.x, e.z, d / (C.SPEED or 60))
            if V >= (F.OPEN_ODDS or 1.5) * def then
                local sc = e.v / (1 + d / K.DIST_SCALE)
                if not bs or sc > bs then best, bs = { kind = "eco", key = key, x = e.x, z = e.z, v = e.v, def = def }, sc end
            end
        end
    end
    return best
end

-- LOCAL (FRONTS option, nil = off; user 2026-12-24: "take a look at the contest logic again ... it just loses the plot a little bit in the mid game"; questions #192): what each
-- side has AT the fight: value within its own weapon range + S seconds of its own speed of the contact point (the enemy nearest the front).  The states weighed everything within
-- CORE_R (2200) of our middle, 91% of the Brutes, while 56% were within 700 of it (9 games): "press at 1.7x" was about 1x where the shots fall
local function LocalOdds(fr)
    local S, at = C.FRONTS.LOCAL.S or 6, fr.near
    local ours, foe = 0, 0
    for _, u in ipairs(fr.core) do
        local d = UnitDefs[u.defID] or {}
        if Dist(u.x, u.z, at.x, at.z) <= (d.maxWeaponRange or 300) + S * (d.speed or 60) then ours = ours + Cost(u.defID) end
    end
    for _, rec in ipairs(fr.list) do
        local d = UnitDefs[rec.defID or -1] or {}
        if Dist(rec.x, rec.z, at.x, at.z) <= (rec.c.range or 0) + (rec.c.mobile and S * (d.speed or 60) or 0) then foe = foe + (rec.c.value or 0) * (rec.c.mobile and 1 or 2) end
    end
    return ours, foe
end

local function FrontsUpdate(frame, units)
    local F = C.FRONTS
    if not G.fr then G.fr, G.of, G.nextId = { { id = 1 } }, {}, 2 end
    local idx = {}
    for _, fr in ipairs(G.fr) do fr.us = {}; idx[fr.id] = fr end
    local loose = {}
    for _, u in ipairs(units) do
        local fr = idx[G.of[u.uid] or -1]
        if fr then fr.us[#fr.us + 1] = u else loose[#loose + 1] = u end
    end
    -- ATTRITION / REINFORCEMENT (user 2026-12-16, fronts game 2 11:14: "it opens a new front ... but it almost completely abandons the first
    -- and it slowly dies out and loses critical mass, since it is not getting reinforcements ... track the attrition rate and the reinforce
    -- rate ... first keep the fronts that do exist strong while tracking how fast they are attriting and send extra units past that to a new
    -- front"): a member that died is value lost by its front; a new unit is value gained; both as rates over RATE_S
    G.mem = G.mem or {}
    local now = {}
    for _, u in ipairs(units) do now[u.uid] = true end
    for uid, m in pairs(G.mem) do
        if not now[uid] then
            local fr = idx[m.fid]
            if fr and Spring.GetUnitDefID(uid) == nil then fr.lost = fr.lost or {}; fr.lost[#fr.lost + 1] = { f = frame, v = m.v } end
            G.mem[uid] = nil
        end
    end
    local W = (F.RATE_S or 60) * 30
    for _, fr in ipairs(G.fr) do
        for _, key in ipairs({ "lost", "gain" }) do
            local q = fr[key] or {}
            while #q > 0 and frame - q[1].f > W do table.remove(q, 1) end
            fr[key] = q
        end
        local a, g = 0, 0
        for _, e in ipairs(fr.lost) do a = a + e.v end
        for _, e in ipairs(fr.gain) do g = g + e.v end
        fr.A, fr.R = a / (W / 30), g / (W / 30)          -- value per second
    end
    for i, fr in ipairs(G.fr) do
        fr.core, fr.far, fr.cx, fr.cz, fr.V, fr.Vall = Core(fr.us)
        if fr.cx then fr.L, fr.near, fr.list = Fight(frame, fr.cx, fr.cz) else fr.L, fr.near, fr.list = 0, nil, {} end
        -- (game 2026-12-16 20:52: front 2 walked into front 1's fight and the two fronts became one) a flank front does not count the enemies
        -- of front 1's fight (within ENGAGE_R of front 1's core): it goes around them, fighting only what is in its own way
        local m = G.fr[1]
        if i > 1 and fr.cx and m.cx and #fr.list > 0 then
            local keep, L, near, nd = {}, 0, nil, nil
            for _, rec in ipairs(fr.list) do
                if Dist(rec.x, rec.z, m.cx, m.cz) > C.ENGAGE_R then
                    keep[#keep + 1] = rec
                    L = L + (rec.c.value or 0) * (rec.c.mobile and 1 or 2)
                    local d2 = (rec.x - fr.cx) ^ 2 + (rec.z - fr.cz) ^ 2
                    if not nd or d2 < nd then near, nd = rec, d2 end
                end
            end
            fr.list, fr.L, fr.near = keep, L, near
        end
        -- BEHIND (2026-12-17, user: "the contest units are only pulled in to defend as a last resort, the scouting and gators we make with area
        -- defense should be handling the defence ... use the contest units to push, and limit over chasing"): enemies behind the front (nearer
        -- our home than the front by BEHIND_SLACK) are area defence's; the front counts them only as a LAST RESORT -- area defence's margin
        -- (built / need of its worst threat) under LAST_RESORT
        if fr.cx and #fr.list > 0 and MM.Forward then
            local mb = WG and WG.MetalBot
            local margin = mb and mb.defence and mb.defence.margin or 99
            G.lastResort = margin < (F.LAST_RESORT or 0.5)
            if not G.lastResort then
                local ff = MM.Forward(fr.cx, fr.cz) - (F.BEHIND_SLACK or 300)
                local keep, L, near, nd = {}, 0, nil, nil
                for _, rec in ipairs(fr.list) do
                    if MM.Forward(rec.x, rec.z) >= ff then
                        keep[#keep + 1] = rec
                        L = L + (rec.c.value or 0) * (rec.c.mobile and 1 or 2)
                        local d2 = (rec.x - fr.cx) ^ 2 + (rec.z - fr.cz) ^ 2
                        if not nd or d2 < nd then near, nd = rec, d2 end
                    end
                end
                fr.list, fr.L, fr.near = keep, L, near
            end
        end
        -- (#9: the enemy value near a front swings with every death and sighting; the state rules read it smoothed)
        fr.Ls = fr.Ls and (0.75 * fr.Ls + 0.25 * fr.L) or fr.L
        if fr.L == 0 and fr.Ls < 1 then fr.Ls = 0 end
        fr.need = math.max(F.MIN_V or 0, (F.SIZE or 1.8) * math.max(fr.L, fr.cx and DefenceAt(frame, fr.cx, fr.cz, 0) or 0))
            + (fr.A or 0) * (F.HOLD_S or 45)               -- what it will lose before reinforcements arrive
        -- FIELD (user: "There is almost 9k reclaim there you need to always maintain a strong position there while the reclaim is still there")
        fr.field = 0
        if fr.cx and RB and RB.AllWrecks then
            for _, w in ipairs(RB.AllWrecks() or {}) do if w.x and Dist(w.x, w.z, fr.cx, fr.cz) <= (F.FIELD_R or 1000) then fr.field = fr.field + (w.metal or 0) end end
        end
        if fr.field >= (F.FIELD_M or 3000) then fr.need = fr.need * (F.FIELD_K or 1.3) end
    end
    -- published for the needs (macro side): the main front's wreck field (user 2026-12-17: "less raiding ... when there are large reclaim fields")
    do
        local mb = WG and WG.MetalBot
        local m = G.fr[1]
        if mb and m then mb.contest = mb.contest or {}; mb.contest.field, mb.contest.frame = m.field or 0, frame end
    end
    -- new units: to the front most short of its need (front 1 on ties); they walk to its rear this tick
    for _, u in ipairs(loose) do
        local best, bd
        for _, fr in ipairs(G.fr) do
            local d = fr.need - (fr.Vall or 0)
            if fr.cx and (not bd or d > bd + 1) then best, bd = fr, d end
        end
        best = best or G.fr[1]
        G.of[u.uid] = best.id
        best.gain = best.gain or {}
        best.gain[#best.gain + 1] = { f = frame, v = Cost(u.defID) }
        best.us[#best.us + 1] = u
        best.far[#best.far + 1] = u
        best.Vall = (best.Vall or 0) + Cost(u.defID)
    end
    for _, fr in ipairs(G.fr) do for _, u in ipairs(fr.us) do G.mem[u.uid] = { fid = fr.id, v = Cost(u.defID) } end end
    local main = G.fr[1]
    if frame - (G.resizeF or -1e9) >= (F.RESIZE or 150) then
        G.resizeF = frame
        for i = #G.fr, 2, -1 do
            local fr = G.fr[i]
            local why = (#fr.us == 0 and "empty") or (fr.L > 0 and fr.V < (F.FALL or 0.5) * fr.L and string.format("out-gunned %.0f vs %.0f", fr.V, fr.L))
                        or (fr.target == nil and "no target")
            if why then
                for _, u in ipairs(fr.us) do G.of[u.uid] = main.id end
                Echo(frame, "front %d closed (%s): %d units back to front 1", fr.id, why, #fr.us)
                table.remove(G.fr, i)
            end
        end
        -- RECALL (#6, game 3b 12:37-13:47: after front 2 opened, front 1 fell to 6.1k vs a need of 12.8k, losing 5.9k/min with 3.8k/min coming in,
        -- and nothing called the flank back): front 1 under RECALL_K of its need and losing faster than it is reinforced -> the flank front with
        -- no contact (the smallest) merges back
        if main.cx and (main.Vall or 0) < (F.RECALL_K or 0.8) * main.need and (main.A or 0) > (main.R or 0) and #G.fr > 1 then
            local pick
            for i = 2, #G.fr do local fr = G.fr[i]; if (fr.L or 0) == 0 and (not pick or (fr.Vall or 0) < (pick.Vall or 0)) then pick = fr end end
            if pick then
                for _, u in ipairs(pick.us or {}) do G.of[u.uid] = main.id end
                Echo(frame, "front %d recalled to feed front 1 (%.0f vs its need %.0f, losing %.0f/min, reinforced %.0f/min): %d units", pick.id, main.Vall or 0,
                    main.need, (main.A or 0) * 60, (main.R or 0) * 60, #(pick.us or {}))
                for i = #G.fr, 2, -1 do if G.fr[i] == pick then table.remove(G.fr, i) end end
            end
        end
        -- front 1 keeps its need and at least KEEP of the contest (it is the main push even when nothing is seen near it)
        local spare = (main.Vall or 0) - math.max(main.need, (F.KEEP or 0.5) * (main.Vall or 0),
                                                 (main.field >= (F.FIELD_M or 3000)) and 0.9 * (main.Vall or 0) or 0)
        -- the reinforcement flow must at least cover what the fronts lose now, unless the spare is large
        local Atot, Rtot = 0, 0
        for _, fr in ipairs(G.fr) do Atot, Rtot = Atot + (fr.A or 0), Rtot + (fr.R or 0) end
        local flowOK = Rtot >= Atot or spare >= 2 * (F.OPEN_MIN or 2500)
        if #G.fr < (F.MAX or 3) and main.cx and spare >= (F.OPEN_MIN or 2500) and flowOK then
            local avoid = {}
            for _, fr in ipairs(G.fr) do
                if fr.cx then avoid[#avoid + 1] = { fr.cx, fr.cz } end
                local t = (fr == main) and G.target or fr.target
                if t then avoid[#avoid + 1] = { t.x, t.z } end
            end
            G.fban = G.fban or {}
            local t = OpenTarget(frame, main.cx, main.cz, spare, avoid, G.fban)
            if t then
                local cand = {}
                for _, u in ipairs(main.us) do cand[#cand + 1] = { u = u, d = Dist(u.x, u.z, t.x, t.z) } end
                table.sort(cand, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.u.uid < b.u.uid end)
                local nf = { id = G.nextId, target = t, us = {}, openF = frame }
                G.nextId = G.nextId + 1
                local took, n = 0, 0
                for _, c in ipairs(cand) do
                    if took >= spare then break end
                    G.of[c.u.uid] = nf.id; took, n = took + Cost(c.u.defID), n + 1
                end
                G.fr[#G.fr + 1] = nf
                Echo(frame, "front %d opened: %s (%.0f) at (%d,%d), defence in time %.0f; %d units (%.0f) of front 1's %.0f (it needs %.0f: enemy %.0f, losing %.0f/min, field %.0f; all fronts losing %.0f/min, reinforced %.0f/min)",
                    nf.id, t.kind, t.v, t.x, t.z, t.def, n, took, main.Vall or 0, main.need, main.L, (main.A or 0) * 60, main.field or 0, Atot * 60, Rtot * 60)
                return
            end
        end
    end
    local fx, fz = MM.Foe()
    for i, fr in ipairs(G.fr) do
        if fr.cx and #fr.core > 0 then
            local range = MinRange(fr.core)
            -- targets: front 1 = PickTarget (as the old approach); other fronts keep their eco target, re-picked once it is spent
            if i == 1 then
                if not G.target or frame - (G.tf or -1e9) >= 150 then
                    local maxArmy = 0
                    for _, rec in ipairs(EI.ArmedRecords()) do
                        if rec.c.mobile and not rec.c.air and rec.c.armed and frame - rec.frame <= 1800 then maxArmy = maxArmy + (rec.c.value or 0) end
                    end
                    local sk = WG and WG.MetalBot and WG.MetalBot.skirmishAtFront
                    local V = fr.V + M.Beside(frame, fr, sk and frame - sk.frame <= 150 and sk.v or 0)              -- (the Banishers with it count: skirmish.lua; WAR: everything beside it)
                    local t = PickTarget(frame, fr.cx, fr.cz, V, V >= (C.PRESS or 3) * maxArmy)
                    if t.kind == "army" and MM.Forward and not G.lastResort and MM.Forward(t.x, t.z) < MM.Forward(fr.cx, fr.cz) - (F.BEHIND_SLACK or 300) then
                        G.ban[t.key] = frame + 30 * 30                  -- an enemy army cell behind the front: area defence's (BEHIND)
                        t = { kind = "hold", key = "hold", x = fr.cx, z = fr.cz, v = 0 }
                    end
                    -- LEAST (user 2026-12-24: "make sure units try and move towards the enemy base as much as they can get away with", 2026-12-23: "find the least defended area and
                    -- try and make them defend it"): nothing passes the odds -> the enemy eco with the best odds for its worth.  It was the NEAREST ENEMY ARMY at any odds: 57% of
                    -- the time in 9 games, and the worst trades but for buildings
                    if F.LEAST and not G.lastResort and (t.kind == "hold" or t.kind == "start") then
                        local bl, D = {}, MM.Dist and MM.Dist() or 0
                        for _, rec in ipairs(EI.EcoRecords()) do local c = rec.c; if c and not c.mobile and rec.x then bl[#bl + 1] = { x = rec.x, z = rec.z, v = math.max(1, c.value or 0) } end end
                        local best, bs, bo
                        for _, e in ipairs(Grid(C.TARGET.CELL, bl)) do
                            local key = "b" .. e.key
                            if not (G.ban[key] and frame < G.ban[key]) and MM.Forward and MM.Forward(e.x, e.z) >= 0.5 * D then
                                local d = Dist(fr.cx, fr.cz, e.x, e.z)
                                local o = math.min(1, V / math.max(1, (C.TARGET_ODDS or 1) * DefenceAt(frame, e.x, e.z, d / (C.SPEED or 60))))
                                local s = o * o * math.min(e.v, F.LEAST.CAP or 1500) / (1 + d / C.TARGET.DIST_SCALE)
                                if G.target and G.target.key == key then s = s * C.TARGET.STICK end
                                if not bs or s > bs then best, bs, bo = e, s, o end
                            end
                        end
                        if best then t = { kind = "least", key = "b" .. best.key, x = best.x, z = best.z, v = best.v, odds = bo } end
                    end
                    if t.kind == "hold" or t.kind == "start" then
                        -- (user: "you push as far up as the enemy will let you"): nothing passes the odds -> advance on the nearest enemy army
                        -- cell; the contact states (engage / give / fall) decide how far it gets
                        local pts = {}
                        for _, rec in ipairs(EI.ArmedRecords()) do
                            local c = rec.c
                            if c.mobile and not c.air and c.armed and not c.scout and frame - rec.frame <= C.TARGET.ARMY_FRESH then pts[#pts + 1] = { x = rec.x, z = rec.z, v = c.value or 0 } end
                        end
                        local best, bd
                        local ff = MM.Forward and (MM.Forward(fr.cx, fr.cz) - (F.BEHIND_SLACK or 300)) or -1e9
                        for _, e in ipairs(Grid(C.TARGET.CELL, pts)) do
                            local d = Dist(fr.cx, fr.cz, e.x, e.z)
                            local ahead = G.lastResort or not MM.Forward or MM.Forward(e.x, e.z) >= ff
                            if C.CHASE_MIN and not G.lastResort and MM.Forward and e.v < C.CHASE_MIN * fr.V and MM.Forward(e.x, e.z) < 0.5 * (MM.Dist and MM.Dist() or 0) then ahead = false end
                            if ahead and (not bd or d < bd) then best, bd = e, d end
                        end
                        if best then t = { kind = "front", key = "front", x = best.x, z = best.z, v = best.v } end
                    end
                    if not G.target or t.key ~= G.target.key then Echo(frame, "front 1 target %s (%.0f) at (%d,%d), %dm [%d units, %.0f]", t.kind, t.v, t.x, t.z, Dist(fr.cx, fr.cz, t.x, t.z), #fr.us, fr.V) end
                    G.target, G.tf = t, frame
                end
                fr.target = G.target
            elseif fr.target and Dist(fr.cx, fr.cz, fr.target.x, fr.target.z) <= 500 and fr.L == 0 then
                fr.quietF = fr.quietF or frame
                if frame - fr.quietF >= (C.STALE_S or 20) * 30 then
                    G.fban = G.fban or {}
                    G.fban[fr.target.key] = frame + C.BAN_S * 30
                    local avoid = {}
                    for _, o in ipairs(G.fr) do if o ~= fr and o.cx then avoid[#avoid + 1] = { o.cx, o.cz } end end
                    local nt = OpenTarget(frame, fr.cx, fr.cz, fr.Vall or fr.V, avoid, G.fban)
                    Echo(frame, "front %d: %s at (%d,%d) done -> %s", fr.id, fr.target.kind, fr.target.x, fr.target.z, nt and string.format("eco (%d,%d)", nt.x, nt.z) or "nothing left (merges)")
                    fr.target, fr.quietF = nt, nil
                end
            else fr.quietF = nil end
            -- RECHECK for flank fronts (game 2026-12-16 22:05 vs CORE_1121, corner spawns: fronts 2-3 were opened on eco inside a base whose army
            -- had not been seen, never measured it again, walked into ~54k at home and lost 185k for 76k): every RECHECK frames the target's
            -- defence in time again; under OPEN_ODDS x -> banned, another eco cell (or none: the front closes at the next resize)
            -- (game 22:35 vs CORE_T1G_CLOAK: 8 fronts opened, most dropped 1-60 s later -- opened at 1.5x, dropped under the same 1.5x by a
            -- noisy estimate): drop only under DROP_ODDS (1.1), and not in the first GRACE_S (20) after the front opened
            fr.openF = fr.openF or frame
            if i > 1 and fr.target and frame - fr.openF >= (F.GRACE_S or 20) * 30 and frame - (fr.rcF or -1e9) >= (C.RECHECK or 90) then
                fr.rcF = frame
                local dT = Dist(fr.cx, fr.cz, fr.target.x, fr.target.z)
                local def = DefenceAt(frame, fr.target.x, fr.target.z, dT / (C.SPEED or 60))
                if (fr.Vall or fr.V) < (F.DROP_ODDS or 1.1) * def then
                    G.fban = G.fban or {}
                    G.fban[fr.target.key] = frame + C.BAN_S * 30
                    local avoid = {}
                    for _, o in ipairs(G.fr) do if o ~= fr and o.cx then avoid[#avoid + 1] = { o.cx, o.cz } end end
                    local nt = OpenTarget(frame, fr.cx, fr.cz, fr.Vall or fr.V, avoid, G.fban)
                    Echo(frame, "front %d: target %s at (%d,%d) dropped -- defence in time %.0f vs front %.0f (keeps it above %.1fx) -> %s", fr.id, fr.target.kind,
                        fr.target.x, fr.target.z, def, fr.Vall or fr.V, F.DROP_ODDS or 1.1, nt and string.format("eco (%d,%d)", nt.x, nt.z) or "none (merges)")
                    fr.target = nt
                end
            end
            local tgt = fr.target
            local hx, hz = (fr.near and fr.near.x) or (tgt and tgt.x) or fx, (fr.near and fr.near.z) or (tgt and tgt.z) or fz
            local dd = math.max(1, Dist(fr.cx, fr.cz, hx, hz))
            local ux, uz = (hx - fr.cx) / dd, (hz - fr.cz) / dd
            for _, u in ipairs(fr.far) do Claim(frame, u.uid, fr.cx - ux * 200, fr.cz - uz * 200) end
            -- the state, with hysteresis.  (User 2026-12-16, game 21:02 14:00-14:54: a front "stands still ... when there are clear targets" and
            -- "pulling back for some reason": a lone Incisor (136) within ENGAGE_R made a 70-100 unit front re-form a concave round it.)  Contact
            -- counts only from IGNORE x the front's value (it scales with the front: 15% in CORE_v5_NEEDS -- 10 Incisors are 10% of 50 Brutes); below that it keeps advancing and its units shoot what they pass (Focus).
            local st = "advance"
            local contact = fr.L > 0 and #fr.list > 0 and fr.Ls >= (F.IGNORE or 0.08) * fr.V
            -- FAST FOES (#11, Blitz dives: the spread fronts traded 1.3): value-weighted enemy speed vs ours; a faster enemy is not kited
            -- (giving ground to a faster unit only gives it free shots) and the concave is tighter (GAP_FAST)
            local fast = false
            if contact then
                local sv, sw = 0, 0
                for _, rec in ipairs(fr.list) do
                    local ud = rec.defID and UnitDefs[rec.defID]
                    if ud and rec.c.mobile then local w = rec.c.value or 0; sv, sw = sv + (ud.speed or 0) * w, sw + w end
                end
                local my = UnitDefs[fr.core[1].defID]
                fast = sw > 0 and my and sv / sw > (F.FAST_K or 1.15) * (my.speed or 60)
            end
            fr.fast = fast
            -- COMMANDER (user 2026-12-16: "I also don't know if the fronts have the same override to try and kill the enemy commander if it is
            -- seen exposed"): the enemy commander seen in the last CMDR_FRESH s within CMDR_R of the front, and the front >= CMDR_ODDS x what can
            -- defend it in time -> the front goes for it (an arc round it, every unit in range sets it as its target)
            local ccx, ccz, ccf, cuid                -- (not `EI.Commander and EI.Commander()`: `a and f()` keeps one return value)
            if EI.Commander then ccx, ccz, ccf, cuid = EI.Commander() end
            local cmdr = false
            -- FINISH (2026-12-23, game n10: the enemy army was gone at 16:00 and the commander alive at 20:00): our fronts worth FINISH x (and 10k more than) every
            -- enemy ground unit seen in the last 2 min -> any front goes for the commander from any distance, on a sighting up to 90 s old
            if F.FINISH and frame - (G.finF or -1e9) >= 150 then
                G.finF = frame
                local a, us = 0, 0
                for _, rec in ipairs(EI.ArmedRecords()) do local c = rec.c; if c.mobile and not c.air and c.armed and not c.scout and frame - rec.frame <= 3600 then a = a + (c.value or 0) end end
                for _, o in ipairs(G.fr) do us = us + (o.Vall or o.V or 0) end
                local fin = us >= F.FINISH * a and us >= a + 10000
                if fin ~= (G.finish or false) then Echo(frame, "finish %s: our fronts %.0f, enemy ground army seen in 2 min %.0f", fin and "ON" or "off", us, a) end
                G.finish = fin
            end
            local fin = F.FINISH and G.finish
            if ccx and frame - ccf <= (fin and 90 or F.CMDR_FRESH or 20) * 30 and Dist(fr.cx, fr.cz, ccx, ccz) <= (fin and 1e9 or F.CMDR_R or 2500) then
                local def = DefenceAt(frame, ccx, ccz, Dist(fr.cx, fr.cz, ccx, ccz) / (C.SPEED or 60))
                -- enter at CMDR_ODDS x its defence in time, stay while >= CMDR_STAY x (game 18:34 vs Blitz: in and out every few seconds at 1.5x)
                fr.cmDef = def
                local sk = i == 1 and WG and WG.MetalBot and WG.MetalBot.skirmishAtFront
                fr.cmV = fr.V + M.Beside(frame, fr, sk and frame - sk.frame <= 150 and sk.v or 0)               -- (the Banishers behind front 1 count)
                cmdr = fr.cmV >= ((fr.st == "commander") and (F.CMDR_STAY or 1.0) or (F.CMDR_ODDS or 1.5)) * def
                if cmdr and frame - (fr.cmLog or -1e9) >= 150 then
                    -- (game 18:34: during the override no Brute was within 350 of the commander -- measure it here: the front's own units)
                    local ds, nin = {}, 0
                    local qx, _, qz = Spring.GetUnitPosition(cuid)
                    qx, qz = qx or ccx, qz or ccz
                    for _, u in ipairs(fr.core) do local d = Dist(u.x, u.z, qx, qz); ds[#ds + 1] = d; if d <= 350 then nin = nin + 1 end end
                    table.sort(ds)
                    Echo(frame, "front %d goes for the commander at (%d,%d)%s: %.0f vs defence in time %.0f; %d units, median %d away, %d within 350",
                        fr.id, qx, qz, Spring.GetUnitPosition(cuid) and "" or " (last seen)", fr.V, def, #fr.core, ds[math.ceil(#ds / 2)] or -1, nin)
                    fr.cmLog = frame
                end
            end
            if contact then
                -- SK_STATE (2026-12-23, game n36): the share of the Banishers / Tzars standing with front 1 that counts here too.  Without it the front weighed its own 17k of Brutes against
                -- 13-17k near it, press <-> give at the middle of the map from 14:00 to 18:00, with 46 of them (50k) beside it, who walk where the front walks
                local skS = F.SK_STATE and i == 1 and WG and WG.MetalBot and WG.MetalBot.skirmishAtFront
                local r = (fr.V + (skS and frame - skS.frame <= 150 and F.SK_STATE * (skS.v or 0) or 0)) / math.max(1, fr.Ls)
                if F.LOCAL and fr.near then
                    local a, b = LocalOdds(fr)
                    if skS and frame - skS.frame <= 150 then a = a + (F.SK_STATE or 0) * (skS.v or 0) end
                    local q = a / math.max(1, b)
                    fr.lr = fr.lr and frame - (fr.lrF or 0) <= 60 and 0.6 * fr.lr + 0.4 * q or q
                    fr.lrF, fr.lV, fr.lL = frame, a, b
                    r = math.min(r, fr.lr)                               -- (not braver than before: only where the whole front would do and the part that is there would not)
                end
                local p = fr.st
                if r < (F.FALL or 0.5) or (p == "fall" and r < (F.FALL or 0.5) * 1.4) then st = "fall"
                elseif r < (F.GIVE or 0.9) or (p == "give" and r < 1.15) then st = "give"
                elseif r >= (F.PRESS or 1.7) or (p == "press" and r >= 1.25) then st = "press"
                else st = "engage" end
                if st == "give" and fast then st = "engage" end
            end
            -- (game 20:52: engage <-> press flipped ~75 times) a state holds at least MIN_S (3 s) unless it is a fall
            if fr.st and st ~= fr.st and st ~= "fall" and fr.stF and frame - fr.stF < (F.MIN_S or 5) * 30
               and (fr.st ~= "commander" or ccx) then st = fr.st end        -- (no commander known any more, it just died: nothing to hold that state for; games n77, n84: Dist(nil))
            if cmdr then st = "commander" end
            if st ~= fr.st then
                if frame - (fr.logF or -1e9) >= 90 then Echo(frame, "front %d: %s -> %s (%d units %.0f vs enemy %.0f)%s", fr.id, fr.st or "-", st, #fr.core, fr.V, fr.L, contact and fr.lV and string.format(" at the contact %.0f vs %.0f", fr.lV, fr.lL) or ""); fr.logF = frame end
                fr.st, fr.stF = st, frame
            end
            if st == "commander" then
                -- (user 2026-12-17: "I don't think it keeps the units in range to shoot the commander and does not step forward enough ... it should not
                -- take 3 minutes to kill a commander"; game 00:57 vs Blitz: commander <-> advance every ~10 s from 13:15 to ~16:00): the arc went round
                -- EI's LAST position (up to CMDR_FRESH old) at 0.8 x range -- a moving commander was soon elsewhere.  Now: its live position while
                -- in sight, led CMDR_LEAD_S by its velocity; the arc CMDR_IN inside our range
                local px, pz = ccx, ccz
                local lx, _, lz = Spring.GetUnitPosition(cuid)
                if lx then
                    local vx, _, vz = Spring.GetUnitVelocity(cuid)
                    local lead = (F.CMDR_LEAD_S or 1.5) * 30
                    px, pz = lx + (vx or 0) * lead, lz + (vz or 0) * lead
                end
                -- STEP FORWARD (game 2026-12-17 10:50 vs Blitz, 18:30-19:40: 144-199 units "going for" a commander inside its base, median 1900-2200
                -- away for 70 s, 0-5 within 350 -- the arc slots were behind the escort and nothing fought through it): while the front's median
                -- distance is over range + CMDR_REACH and enemies stand in contact, it PRESSES through (the dive concave at DIVE_AT on the escort and
                -- the commander together, focus fire); within reach, the arc round the commander
                local ds = {}
                for _, u in ipairs(fr.core) do ds[#ds + 1] = Dist(u.x, u.z, px, pz) end
                table.sort(ds)
                local med = ds[math.ceil(#ds / 2)] or 0
                -- CMDR_RUSH (2026-12-23, game n10: 80-155 Brutes at 3-12 x the odds stayed 1,500-2,100 from the commander for 5 minutes, forming an arc round every
                -- straggler on the way): from these odds each unit drives at the commander, to a ring round where it will be, and shoots on the way
                local rush = F.CMDR_RUSH and (fr.cmV or fr.V) >= F.CMDR_RUSH * math.max(1, fr.cmDef or 0)
                if rush then
                    local vx, vz = 0, 0
                    if lx then local a, _, b = Spring.GetUnitVelocity(cuid); vx, vz = a or 0, b or 0 end
                    for k, u in ipairs(fr.core) do
                        local d = Dist(u.x, u.z, ccx, ccz)
                        local lead = math.min(180, d / math.max(30, C.SPEED or 60) * 30 * 0.5)
                        local ang = k * 2.4
                        local r = math.min(0.5 * range, 60 + 10 * math.sqrt(k) * 4)
                        Claim(frame, u.uid, (lx or ccx) + vx * lead + r * math.cos(ang), (lz or ccz) + vz * lead + r * math.sin(ang))
                    end
                    if #fr.list > 0 then Focus(fr.core, fr.list) end
                elseif med > range + (F.CMDR_REACH or 200) and #fr.list > 0 then
                    local lst = { { x = px, z = pz, c = { range = 0 } } }
                    for _, rec in ipairs(fr.list) do lst[#lst + 1] = rec end
                    ConcaveTo(frame, fr.core, lst, fr.cx, fr.cz, range, (F.DIVE_AT or 0.4) * range)
                    Focus(fr.core, fr.list)
                else
                    ConcaveTo(frame, fr.core, { { x = px, z = pz, c = { range = 0 } } }, fr.cx, fr.cz, range, math.max(150, range - (F.CMDR_IN or 40)))
                end
                for _, u in ipairs(fr.core) do
                    if focus[u.uid] ~= cuid and Dist(u.x, u.z, ccx, ccz) <= range + 20 then
                        Spring.GiveOrderToUnit(u.uid, CMD_SET_TARGET, { cuid }, {}); focus[u.uid] = cuid
                    end
                end
            elseif st == "fall" then
                -- BAN_ONCE (2026-12-24, 9 games): the target was banned and cleared every 15 frames of a fall, the next pick with it: up to 22 targets gone for 90 s in one fall
                if tgt and not (F.BAN_ONCE and fr.fellF and frame - fr.fellF <= C.EVERY) then
                    if i == 1 then G.ban[tgt.key] = frame + C.BAN_S * 30; G.target = nil
                    else G.fban = G.fban or {}; G.fban[tgt.key] = frame + C.BAN_S * 30 end
                end
                fr.fellF = frame
                LineTo(frame, fr.core, fr.cx, fr.cz, fr.cx - ux * C.FALL_D, fr.cz - uz * C.FALL_D, ux, uz)
                Focus(fr.core, fr.list)
            elseif st == "advance" then
                if tgt then
                    -- GO AROUND (flank fronts): if the straight way to the target passes within AROUND_R of front 1's fight, aim at a waypoint
                    -- beside that fight on the target's side first
                    local m = G.fr[1]
                    if i > 1 and m.cx and m.list and #m.list > 0 then
                        local ex, ez = 0, 0
                        for _, rec in ipairs(m.list) do ex, ez = ex + rec.x, ez + rec.z end
                        ex, ez = ex / #m.list, ez / #m.list
                        local ax, az = tgt.x - fr.cx, tgt.z - fr.cz
                        local L2 = math.max(1, ax * ax + az * az)
                        local tt = math.max(0, math.min(1, ((ex - fr.cx) * ax + (ez - fr.cz) * az) / L2))
                        local qx, qz = fr.cx + ax * tt, fr.cz + az * tt
                        local AR = F.AROUND_R or 1600
                        if Dist(qx, qz, ex, ez) < AR and tt > 0 and tt < 1 then
                            local sx, sz = qx - ex, qz - ez
                            local sd = math.sqrt(sx * sx + sz * sz)
                            if sd < 1 then sx, sz = -az, ax; sd = math.sqrt(L2) end
                            tgt = { x = ex + sx / sd * (AR + 400), z = ez + sz / sd * (AR + 400), kind = fr.target.kind, key = fr.target.key }
                            if frame - (fr.wpLog or -1e9) >= 900 then Echo(frame, "front %d goes around front 1's fight via (%d,%d)", fr.id, tgt.x, tgt.z); fr.wpLog = frame end
                        end
                    end
                    local d = Dist(fr.cx, fr.cz, tgt.x, tgt.z)
                    local nx, nz = (tgt.x - fr.cx) / math.max(1, d), (tgt.z - fr.cz) / math.max(1, d)
                    local front = 0
                    for _, u in ipairs(fr.core) do local a = (u.x - fr.cx) * nx + (u.z - fr.cz) * nz; if a > front then front = a end end
                    local step = math.min(d, front + C.LEG)
                    LineTo(frame, fr.core, fr.cx, fr.cz, fr.cx + nx * step, fr.cz + nz * step, nx, nz)
                end
                if #fr.list > 0 then Focus(fr.core, fr.list) end      -- shoot what it passes, keep walking
            else
                local erng = 0
                for _, rec in ipairs(fr.list) do if (rec.c.range or 0) > erng then erng = rec.c.range end end
                local stand = (st == "press" and (F.DIVE_AT or 0.4) * range) or (st == "give" and math.max(0.9 * range, erng + 60)) or nil
                -- AOE_STAND { UNITS, SHARE, PAD } (user 2026-12-23: Pounders are killed with "brutes range and speed advantage"): "press" went to 0.4 x our range = 140, into a
                -- Pounder's 315; while SHARE of what is near are awake ones of UNITS and we outrange them, the front stands PAD outside their range, whatever state it is in
                local AS = F.AOE_STAND
                if AS then
                    local av, all, ar = 0, 0, 0
                    for _, rec in ipairs(fr.list) do
                        local d, v = UnitDefs[rec.defID or -1], rec.c.value or 0
                        all = all + v
                        if d and AS.UNITS[d.name] and not (Spring.GetUnitPosition(rec.uid) and Spring.GetUnitIsStunned and Spring.GetUnitIsStunned(rec.uid)) then av, ar = av + v, math.max(ar, rec.c.range or 0) end
                    end
                    if av > 0 and av >= (AS.SHARE or 0.25) * all and ar + (AS.PAD or 22) < range then stand = math.max(stand or 0, ar + (AS.PAD or 22)) end
                end
                G.gapNow = fast and (F.GAP_FAST or 40) or nil
                ConcaveTo(frame, fr.core, fr.list, fr.cx, fr.cz, range, stand)
                G.gapNow = nil
                Focus(fr.core, fr.list)
            end
        end
    end
    if main.cx then
        local dd = math.max(1, Dist(main.cx, main.cz, fx, fz))
        local mux, muz = (fx - main.cx) / dd, (fz - main.cz) / dd
        local mfront = 0                                  -- the main front's forward edge (the rez bots work up to it)
        for _, u in ipairs(main.core) do local a = (u.x - main.cx) * mux + (u.z - main.cz) * muz; if a > mfront then mfront = a end end
        RezStep(frame, main.core, main.cx, main.cz, mux, muz, mfront, main.V)
    end
    if frame - logF >= C.LOG_EVERY then
        logF = frame
        for _, fr in ipairs(G.fr) do
            Echo(frame, "summary: front %d %s, %d units (%d in the core, %.0f of %.0f), needs %.0f, enemy near %.0f, lost %.0f/min, in %.0f/min, field %.0f, target %s", fr.id, fr.st or "-", #fr.us,
                #(fr.core or {}), fr.V or 0, fr.Vall or 0, fr.need or 0, fr.L or 0, (fr.A or 0) * 60, (fr.R or 0) * 60, fr.field or 0,
                fr.target and string.format("%s (%d,%d)", fr.target.kind, fr.target.x, fr.target.z) or "-")
        end
    end
end

function M.Update(frame)
    if frame % C.EVERY ~= 0 then return end
    -- members: every contest unit that is ours to command
    local units = {}
    for did in pairs(defs) do
        for _, uid in ipairs(Spring.GetTeamUnitsByDefs(teamID, { did }) or {}) do
            if not Spring.GetUnitIsBeingBuilt(uid) and Mine(uid) then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then units[#units + 1] = { uid = uid, defID = did, x = x, z = z } end
            end
        end
    end
    if #units == 0 then assign = {}; return end
    if C.FRONTS then return FrontsUpdate(frame, units) end
    -- the core: within CORE_R of the median position
    local xs, zs = {}, {}
    for i, u in ipairs(units) do xs[i], zs[i] = u.x, u.z end
    table.sort(xs); table.sort(zs)
    local mx, mz = xs[math.ceil(#xs / 2)], zs[math.ceil(#zs / 2)]
    local core, far = {}, {}
    local cx, cz, V = 0, 0, 0
    for _, u in ipairs(units) do
        if Dist(u.x, u.z, mx, mz) <= C.CORE_R then core[#core + 1] = u; cx, cz, V = cx + u.x, cz + u.z, V + Cost(u.defID) else far[#far + 1] = u end
    end
    if #core == 0 then core, far = units, {}; for _, u in ipairs(units) do cx, cz, V = cx + u.x, cz + u.z, V + Cost(u.defID) end end
    cx, cz = cx / #core, cz / #core
    local range = MinRange(core)
    -- joiners: MOVE to the core's rear
    local fx, fz = MM.Foe()
    local L, near, list = Fight(frame, cx, cz)
    local hx, hz = (near and near.x or (G.target and G.target.x) or fx), (near and near.z or (G.target and G.target.z) or fz)
    local dd = math.max(1, Dist(cx, cz, hx, hz))
    local ux, uz = (hx - cx) / dd, (hz - cz) / dd
    for _, u in ipairs(far) do Claim(frame, u.uid, cx - ux * 200, cz - uz * 200) end
    -- the state machine
    local s = G.state
    if #units < C.FORM_N and s == "gather" then
        local rx, rz = Rally()
        LineTo(frame, units, cx, cz, rx, rz, (fx - rx) / math.max(1, Dist(rx, rz, fx, fz)), (fz - rz) / math.max(1, Dist(rx, rz, fx, fz)))
        RezStep(frame, core, cx, cz, ux, uz, 0, V)
        return
    end
    if s == "gather" then SetState(frame, "approach", string.format("%d units", #units)); s = G.state end
    if L > 0 then
        if L > V / C.ODDS and s ~= "push" then
            if s ~= "fall" then
                if G.target then G.ban[G.target.key] = frame + C.BAN_S * 30 end
                G.target = nil
                SetState(frame, "fall", string.format("enemy %.0f vs group %.0f", L, V))
            end
        elseif s == "approach" or (s == "fall" and frame - G.sinceF >= 90) then
            G.burstV = V; SetState(frame, "burst", string.format("enemy %.0f vs group %.0f", L, V))
        end
    elseif s == "burst" or s == "regroup" or s == "fall" then
        SetState(frame, "approach", "the fight is over")
    end
    s = G.state
    if s == "burst" then
        if V >= C.ADV * L then G.pushV = V; SetState(frame, "push", string.format("group %.0f >= %.1fx enemy %.0f", V, C.ADV, L))
        elseif frame - G.sinceF >= C.BURST_S * 30 or V < (1 - C.BURST_LOSS) * (G.burstV or V) then
            SetState(frame, "regroup", string.format("group %.0f (burst start %.0f), enemy %.0f", V, G.burstV or V, L))
        end
    elseif s == "regroup" then
        if frame - G.sinceF >= C.REGROUP_S * 30 then G.burstV = V; SetState(frame, "burst", string.format("regrouped: group %.0f vs %.0f", V, L)) end
    elseif s == "push" then
        if V < C.CRIT * (G.pushV or V) or (L > 0 and V < C.LOSE * L) then SetState(frame, "regroup", string.format("critical mass lost: group %.0f (push start %.0f), enemy %.0f", V, G.pushV or V, L)) end
    end
    s = G.state
    -- orders
    local front = 0
    for _, u in ipairs(core) do local a = (u.x - cx) * ux + (u.z - cz) * uz; if a > front then front = a end end
    if s == "burst" and near then
        local sx, sz = near.x - ux * C.AT * range, near.z - uz * C.AT * range
        LineTo(frame, core, cx, cz, sx, sz, ux, uz)
        Focus(core, list)
    elseif s == "regroup" or s == "fall" then
        local back = (s == "fall") and C.FALL_D or C.REGROUP_D
        if not G.backX or frame - G.sinceF < C.EVERY then G.backX, G.backZ = cx - ux * back, cz - uz * back end
        LineTo(frame, core, cx, cz, G.backX, G.backZ, ux, uz)
        Focus(core, list)
    else
        -- approach / push: on toward the target, a LEG at a time
        if not G.target or frame - (G.tf or -1e9) >= 150 then
            local maxArmy = 0
            for _, rec in ipairs(EI.ArmedRecords()) do
                if rec.c.mobile and not rec.c.air and rec.c.armed and frame - rec.frame <= 1800 then maxArmy = maxArmy + (rec.c.value or 0) end
            end
            local press = (s == "push") or V >= (C.PRESS or 3) * maxArmy
            local t = PickTarget(frame, cx, cz, V, press)
            if not G.target or t.key ~= G.target.key then Echo(frame, "target %s (%.0f) at (%d,%d), %dm [group %d units, %.0f]", t.kind, t.v, t.x, t.z, Dist(cx, cz, t.x, t.z), #units, V) end
            G.target, G.tf = t, frame
        end
        local t = G.target
        -- RECHECK: on the way (approach / push) the target's defence in time is measured again every RECHECK frames; a target the group no
        -- longer beats by TARGET_ODDS is banned and dropped and another picked -- it does not walk into the reinforcements
        if C.TARGET_ODDS and t.kind ~= "hold" and frame - (G.rcF2 or -1e9) >= (C.RECHECK or 90) then
            G.rcF2 = frame
            local def = DefenceAt(frame, t.x, t.z, Dist(cx, cz, t.x, t.z) / (C.SPEED or 60))
            if V < C.TARGET_ODDS * def then
                G.ban[t.key] = frame + C.BAN_S * 30
                Echo(frame, "target %s at (%d,%d) dropped: defence in time %.0f vs group %.0f (needs %.1fx) -- banned %ds", t.kind, t.x, t.z, def, V, C.TARGET_ODDS, C.BAN_S)
                t = PickTarget(frame, cx, cz, V, s == "push")
                G.target, G.tf = t, frame
                Echo(frame, "target %s (%.0f) at (%d,%d), %dm [group %d units, %.0f]", t.kind, t.v, t.x, t.z, Dist(cx, cz, t.x, t.z), #units, V)
            end
        end
        local d = Dist(cx, cz, t.x, t.z)
        local tx, tz = t.x - cx, t.z - cz
        local nx, nz = tx / math.max(1, d), tz / math.max(1, d)
        if d <= 400 then
            -- at the target: a wreck field is held (the rez bots work it); anything else, nothing to fight there for STALE_S -> banned
            if t.kind ~= "hold" and (t.kind ~= "wrecks" or #((RB and RB.AllWrecks and RB.AllWrecks()) or {}) == 0) then
                G.quietF = G.quietF or frame
                if frame - G.quietF >= C.STALE_S * 30 then
                    G.ban[t.key] = frame + C.BAN_S * 30
                    Echo(frame, "target %s at (%d,%d): nothing to fight for %ds -- banned %ds", t.kind, t.x, t.z, C.STALE_S, C.BAN_S)
                    G.target, G.quietF = nil, nil
                end
            end
            LineTo(frame, core, cx, cz, t.x, t.z, nx, nz)
        else
            G.quietF = nil
            local step = math.min(d, front + C.LEG)
            LineTo(frame, core, cx, cz, cx + nx * step, cz + nz * step, nx, nz)
        end
        if s == "push" then Focus(core, list) end
    end
    RezStep(frame, core, cx, cz, ux, uz, front, V)
    if frame - logF >= C.LOG_EVERY then
        logF = frame
        local nb = 0; for _ in pairs(rezBots) do nb = nb + 1 end
        Echo(frame, "summary: %s, %d units (%d in the core, %.0f), enemy near %.0f, rez bots %d, target %s", s, #units, #core, V, L, nb,
            G.target and string.format("%s (%d,%d)", G.target.kind, G.target.x, G.target.z) or "-")
    end
end

-- WAR (war_state.lua; off: `else_`): what of ours fights beside the front, whoever owns it, and our guns there
function M.Beside(frame, fr, else_)
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    if not W.On() then return else_ end
    local _, p = W.Allies(frame, { key = "front:" .. fr.id, x = fr.cx, z = fr.cz, mine = M.Owns })
    return math.max(else_, p.near + p.static)
end
function M.Tell(frame)
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    if not W.On() then return end
    for i, fr in ipairs(G.fr or {}) do
        if fr.cx and #(fr.core or {}) > 0 then
            local units = {}
            for _, u in ipairs(fr.core) do units[u.uid] = true end
            local t = fr.near or i == 1 and G.target or fr.target
            local at = t and t.x and t or { x = fr.cx, z = fr.cz }
            W.Post("front:" .. fr.id, { owner = "contest", strike = true, phase = fr.st == "fall" and "back" or fr.near and "fight" or "go", x = fr.cx, z = fr.cz, tx = at.x, tz = at.z, value = fr.V or 0, speed = C.SPEED, units = units }, frame)
        end
    end
end

-- a unit is in the contest (click_army / area_defence can ask)
function M.Owns(uid) return defs[Spring.GetUnitDefID(uid) or -1] == true end
-- the main front: its middle and what it fights or walks to (skirmish.lua's main group goes there); nil while there is none
function M.Main()
    local fr = G.fr and G.fr[1]
    if not (fr and fr.cx and #(fr.core or {}) >= 5) then return nil end
    local t = fr.near or fr.target
    return { x = fr.cx, z = fr.cz, tx = t and t.x or fr.cx, tz = t and t.z or fr.cz }
end
function M.OwnsDef(defID) return defs[defID] == true end

return M
