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
        if MM.Forward and C.AHEAD_SLACK then
            local f = MM.Forward(cd.x, cd.z)
            local near = Dist(cx, cz, cd.x, cd.z) <= (C.NEAR_R or 1500)
            if not near and (f < gF - C.AHEAD_SLACK or (cd.kind == "army" and f < 0.5 * D)) then ok = false end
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
        local ax, az = cx - ux * (Z.AREA_BACK or 150), cz - uz * (Z.AREA_BACK or 150)
        for i, uid in ipairs(mine) do
            assign[uid] = { role = "REZ", cmd = reclaim and CMD_RECLAIM or CMD_RESURRECT, x = ax, z = az, radius = Z.AREA_R, eps = 200 }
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
    local range = 300
    do local d = UnitDefs[core[1].defID]; range = (d and d.maxWeaponRange) or 300 end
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

-- a unit is in the contest (click_army / area_defence can ask)
function M.Owns(uid) return defs[Spring.GetUnitDefID(uid) or -1] == true end
function M.OwnsDef(defID) return defs[defID] == true end

return M
