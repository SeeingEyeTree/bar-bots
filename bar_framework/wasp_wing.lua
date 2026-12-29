-- bar_framework/wasp_wing.lua   (unit_runtime WASP_WING; nil = off)
-- Mass Wasps with their Furies (2026-12-25, questions #271).  User: "first send enough wasps to kill any raid coming for the base quickly, if no raids or they all have enough wasps ask is the
-- main army collapsing, if the army is fine find the weakest aa spot around the enemy base and try and get some base damage done ... they kill everything or they die killing nothing more
-- with air ... If nothing is safe it is fine for them to stay near heavy aa ... near where they might be able to go in when more wasps get built".
--   RULE    Wasps needed against AA = RULE_K x k ^ RULE_P, k = the AA in Furies (AA_W): arena, knowledge/learning/studies/2026-12-25_wasps_v_aa.md.  We go with MARGIN x that, STALE x when the place
--           was not looked at in the last FRESH_S.  Their fighters known beyond ours near the wing count too (FIG_W Furies each: a first guess, not measured).
--   JOBS    The enemy BASE is the main target, build power first, then eco (user 2026-12-25: "you want to kill the enemy base not enemy units ... other things are just to prevent losing").
--           1. raids (area_defence's published threats) our ground does NOT cover, near the eco: the nearest Wasps, just enough
--           2. help, the last resort: the army at the front is outweighed (COLLAPSE) AND melting: just enough
--              (either takes Wasps off a base strike that is still collecting only when the free ones are too few, and never off one that went in)
--           3. base, all that is left: the cluster of their buildings with the most value per Wasp it takes, from the side with the least AA.  They collect at a stage point outside the AA, then all go in together.
--   WAIT    no job: over the Furies behind the front, never inside known AA; hurt ones fly home to the nanos.
--   FIGHT   targets shared out (each gets the Wasps that kill it in SHOTS volleys, nearest first, AA before all), side by side, ATTACK inside SEE.  Out again when what is left of the AA beats us.
--   FURIES  (corsent, as many as mb.furyWant asks) drive BEHIND the front's middle.  fighter_screen flies FIG_PER fighters per Wasp over the wing (M.Cover).
--   LOOK    one Finch of ours flies over the place we want to hit next.
-- Posts "wasps:<job>" on the shared state.  [WW] rows.
local WAR = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
local M = {}
M.CFG = {
    UNIT = "corape", FLAK = "corsent", SCOUT = "corfink", EVERY = 15, PLAN = 30,
    RULE_K = 2.6, RULE_P = 1.4, MARGIN = 1.5, STALE = 2.0, FRESH_S = 60, FIG_W = 0.3, FIG_V = 145,
    AA_W = { corsent = 1, armyork = 1, coraak = 0.65, armaak = 0.55, corflak = 1.4, armflak = 1.4, corerad = 1.6, cormadsam = 0.5, armcir = 1.6, cormist = 0.15, corcrash = 0.15, armsam = 0.15, armjeth = 0.15,
             corrl = 0.1, armrl = 0.1, corban = 0.25 },
    AA_V = 800,            -- another dedicated AA unit: one Fury per this much metal
    AA_AGE_S = 90,         -- a mobile AA unit counts where it was last seen for this long
    RAID_V = 300, RAID_MIN = 4, RAID_MAX = 30,
    -- (first two games, 2026-12-25: 71 Wasps went out in ones and twos to 33 raids, some a single scout of 30 metal, and only once was there a pack for their base)
    -- (games wd1 / wd2: 17 raid jobs, many worth 250-800, 2 strikes; two of them took 9 of the 10 Wasps collecting for a strike and it went in with 1)
    RAID_BIG = 2500,       -- only a raid worth this much may take Wasps off a strike that is still collecting
    RAID_SKIP = 800,       -- a raid worth less is not for the Wasps
    RAID_FAR = 1000,       -- nor one this far from the eco
    RAID_NEAR = 0,         -- a raid our ground already covers gets Wasps only this near the eco (0 = never)
    RAID_PART = 0.6, RAID_PACK = 30,     -- they go when this part of what it takes can go (of at most RAID_PACK), never one by one
    COLLAPSE = 1.2, COLLAPSE_MIN = 2500, MELT = 0.75, MELT_S = 40, HELP_S = 15,
    BASE_MIN = 8, FIG_R = 4000, BASE_V = 700, BP_K = 2.5, CELL = 500, HIT_R = 650, TOP = 6, STAGE = 1500, STAGE_S = 40, BAN_S = 60,
    SEE = 500, SHOT = 122, SHOTS = 3, R = 950, BEHIND = 300, GAP = 70, HURT = 0.4, HEALED = 0.9, FIG_PER = 0.3,
}
local C, D
local units, flak, scout = {}, {}, nil      -- [uid] = { job, t, far, of, hurt }, [uid] = true
local G = {}
local floor, sqrt, max, min, ceil = math.floor, math.sqrt, math.max, math.min, math.ceil
local MOVE, ATTACK = (CMD and CMD.MOVE) or 10, (CMD and CMD.ATTACK) or 20
local function Dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end
local function Log(f, fmt, ...) Spring.Echo(string.format("[WW] %d:%02d ", floor(f / 1800), floor(f / 30) % 60) .. string.format(fmt, ...)) end
local function Count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

function M.Init(o)
    D, C, units, flak, scout = o, {}, {}, {}, nil
    G = { jobs = {}, ban = {}, look = {}, melt = {}, made = 0, lost = 0, kills = 0, aa = {}, st = { raid = 0, help = 0, base = 0, back = 0 } }
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CFG] wasp_wing: option '" .. tostring(k) .. "' is not an option (typo?)") end
        C[k] = v
    end
end
function M.Take(uid, defID)
    local d = UnitDefs[defID]
    if not (C and d) then return false end
    if d.name == C.UNIT then units[uid] = {}; G.made = G.made + 1
    elseif d.name == C.FLAK then
        local mb = D.WG and D.WG.MetalBot
        if Count(flak) >= (mb and mb.furyWant or 0) then return false end
        flak[uid] = {}
    elseif d.name == C.SCOUT and not scout and Count(units) >= 6 then scout = uid
    else return false end
    D.ARMY.Reserve(uid, "WASPS")
    return true
end
function M.Lost(uid, given)
    if units[uid] then units[uid] = nil; if not given then G.lost = G.lost + 1 end
    elseif flak[uid] then flak[uid] = nil
    elseif scout == uid then scout = nil end
end
function M.Killed(attackerID, v) if attackerID and units[attackerID] then G.kills = G.kills + (v or 0) end end
-- where fighter_screen's fighters fly for the wing: x, z, how many
function M.Count()                                          -- Wasps alive, the person's too
    local n, d = Count(units), C and UnitDefNames[C.UNIT]
    return n > 0 and n or d and #(Spring.GetTeamUnitsByDefs(D.teamID, { d.id }) or {}) or 0
end
function M.Cover()
    local n = Count(units)
    if n == 0 and C then                                    -- (the person flies them, human_takeover ALWAYS: the escort goes with the most of them together)
        local pts, d = {}, UnitDefNames[C.UNIT]
        for _, uid in ipairs(d and Spring.GetTeamUnitsByDefs(D.teamID, { d.id }) or {}) do
            local x, _, z = Spring.GetUnitPosition(uid)
            if x and not Spring.GetUnitIsBeingBuilt(uid) and #pts < 60 then pts[#pts + 1] = { x, z } end
        end
        local bn, bx, bz = 0
        for i = 1, #pts do
            local k, sx, sz = 0, 0, 0
            for j = 1, #pts do if Dist(pts[i][1], pts[i][2], pts[j][1], pts[j][2]) <= 900 then k, sx, sz = k + 1, sx + pts[j][1], sz + pts[j][2] end end
            if k > bn then bn, bx, bz = k, sx / k, sz / k end
        end
        if bn == 0 then return nil end
        return bx, bz, ceil(C.FIG_PER * #pts)
    end
    if n == 0 or not G.cx then return nil end
    return G.cx, G.cz, ceil(C.FIG_PER * n)
end

-- ── the AA known: { x, z, r, w }, once per plan ──────────────────────────────
local aaDef = {}
local function AAw(defID, c)
    local w = aaDef[defID]
    if w == nil then
        local d = UnitDefs[defID]
        w = d and (C.AA_W[d.name] or c.aaOnly and not c.air and (c.value or 0) / C.AA_V) or 0
        aaDef[defID] = w
    end
    return w
end
local function ReadAA(frame)
    local l, n = G.aa, 0
    for _, rec in ipairs(D.EI.ArmedRecords()) do
        local c = rec.c
        if rec.x and c.hitsAir and rec.defID and (not c.mobile or frame - (rec.frame or 0) <= C.AA_AGE_S * 30) then
            local w = AAw(rec.defID, c)
            if w > 0 then n = n + 1; l[n] = { x = rec.x, z = rec.z, r = (c.range or 800) + (c.mobile and 250 or 100), w = w, uid = rec.uid } end
        end
    end
    for i = #l, n + 1, -1 do l[i] = nil end
end
local function K(x, z, pad)
    local k = 0
    for i = 1, #G.aa do local a = G.aa[i]; if (a.x - x) ^ 2 + (a.z - z) ^ 2 <= (a.r + (pad or 0)) ^ 2 then k = k + a.w end end
    return k
end
local function KLine(ax, az, bx, bz)
    local n, m = max(1, ceil(Dist(ax, az, bx, bz) / 400)), 0
    for i = 0, n do local k = K(ax + (bx - ax) * i / n, az + (bz - az) * i / n); if k > m then m = k end end
    return m
end
local function Rule(k) return k > 0 and C.RULE_K * k ^ C.RULE_P or 0 end

-- ── the front: the middle of the most Banishers together, else the raiders' group ──
local function Front()
    local hx, hz = D.MM.Home()
    local fx, fz = D.MM.Foe()
    if not hx then return end
    local pts = {}
    local bd = UnitDefNames.corban
    for _, uid in ipairs(bd and D.UQ.snapshot(D.teamID).byDef[bd.id] or {}) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x and #pts < 40 then pts[#pts + 1] = { x, z } end
    end
    local bn, bx, bz = 0
    for i = 1, #pts do
        local n, sx, sz = 0, 0, 0
        for j = 1, #pts do if Dist(pts[i][1], pts[i][2], pts[j][1], pts[j][2]) <= 900 then n, sx, sz = n + 1, sx + pts[j][1], sz + pts[j][2] end end
        if n > bn then bn, bx, bz = n, sx / n, sz / n end
    end
    if bn < 3 then
        local m = D.main and D.main()
        if m and m.x then bx, bz = m.x, m.z elseif not bx then bx, bz = hx, hz end
    end
    fx, fz = fx or bx, fz or bz
    local l = max(1, Dist(bx, bz, hx, hz))
    return { x = bx, z = bz, hx = hx, hz = hz, ux = (hx - bx) / l, uz = (hz - bz) / l, l = l }
end

-- ── their fighters against ours at the wing, in Furies ───────────────────────
local function OurFigs(x, z, r)
    local v = 0
    local by = D.UQ.snapshot(D.teamID).byDef
    for _, nm in ipairs({ "corvamp", "corveng" }) do
        local d = UnitDefNames[nm]
        for _, uid in ipairs(d and by[d.id] or {}) do
            local ux, _, uz = Spring.GetUnitPosition(uid)
            if ux and Dist(ux, uz, x, z) <= r then v = v + (d.metalCost or 0) + (d.energyCost or 0) / 70 end
        end
    end
    return v
end
-- (EVERY enemy fighter known counts, wherever it is -- user 2026-12-25: "they can be anywhere on the map very quickly"; of ours those within FIG_R of the wing)
local function FigK()
    local mb = D.WG and D.WG.MetalBot
    local foe = mb and mb.enemyModel and mb.enemyModel.fighters or 0
    return max(0, foe - (G.ourFigs or 0)) / C.FIG_V * C.FIG_W
end

-- ── jobs ─────────────────────────────────────────────────────────────────────
local function Job(key, kind, frame)
    local j = G.jobs[key]
    if not j then j = { key = key, kind = kind, f = frame, phase = "go", n = 0 }; G.jobs[key] = j; G.st[kind] = G.st[kind] + 1 end
    j.seen = frame
    return j
end
local function End(j, frame, why)
    local left = 0
    for _, m in pairs(units) do if m.job == j.key then m.job, m.t = nil, nil; left = left + 1 end end
    G.jobs[j.key] = nil
    Log(frame, "%s over after %d s: %s, %d Wasps left of %d", j.key, floor((frame - j.f) / 30), why, left, j.most or 0)
end
-- the nearest free Wasps to (x, z), up to n; steal = also those of a base strike not yet in
local function Give(j, list, n, x, z, steal)
    local free = {}
    for _, u in ipairs(list) do
        local o = u.m.job and G.jobs[u.m.job]
        if not u.m.hurt and (not o or steal and o ~= j and o.kind == "base" and o.phase == "stage") then u.d = Dist(u.x, u.z, x, z); free[#free + 1] = u end
    end
    table.sort(free, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.uid < b.uid end)
    for i = 1, min(n, #free) do free[i].m.job, free[i].m.t = j.key, nil end
    return min(n, #free)
end
local function Free(list, steal)
    local n = 0
    for _, u in ipairs(list) do local o = u.m.job and G.jobs[u.m.job]; if not u.m.hurt and (not o or steal and o.kind == "base" and o.phase == "stage") then n = n + 1 end end
    return n
end

local function Raids(frame, list)
    local mb = D.WG and D.WG.MetalBot
    local def = mb and mb.defence
    if not (def and def.list and frame - (def.frame or -1e9) <= 150) then return end
    local ts = {}
    for _, t in ipairs(def.list) do if t.x and (t.v or 0) >= C.RAID_SKIP and (t.dEco or 0) <= C.RAID_FAR + (G.jobs["raid" .. t.id] and 400 or 0) and ((t.have or 0) < (t.need or 1) or (t.dEco or 0) <= C.RAID_NEAR or G.jobs["raid" .. t.id]) then ts[#ts + 1] = t end end
    table.sort(ts, function(a, b) local p, q = a.dEco or 1e9, b.dEco or 1e9; if p ~= q then return p < q end return a.id < b.id end)
    for _, t in ipairs(ts) do
        local key = "raid" .. t.id
        local aa = C.MARGIN * Rule(K(t.x, t.z))
        local need = max(C.RAID_MIN, min(C.RAID_MAX, ceil(t.v / C.RAID_V)), ceil(aa))
        local j, have = G.jobs[key], 0
        for _, u in ipairs(list) do if u.m.job == key then have = have + 1 end end
        if have < need then
            local big = t.v >= C.RAID_BIG
            local can = have + Free(list, big)
            -- (their AA takes more than we have: nobody dies for nothing)
            if have > 0 and can >= ceil(aa) or can >= max(ceil(aa), ceil(C.RAID_PART * min(need, C.RAID_PACK))) then
                if not j then Log(frame, "%s: worth %.0f, %.0f from the eco, %d Wasps wanted (%.0f for its AA), %d can go", key, t.v, t.dEco or -1, need, aa, can) end
                j = Job(key, "raid", frame)
                local got = Give(j, list, need - have, t.x, t.z)
                if big and have + got < need then Give(j, list, need - have - got, t.x, t.z, true) end
            end
        end
        if j then j.x, j.z, j.seen, j.need = t.x, t.z, frame, need end
    end
end

local function Help(frame, list, W, F)
    local mb = D.WG and D.WG.MetalBot
    local own = W.Near(F.x, F.z, 1300).ground + (W.StaticCover(F.x, F.z))
    local _, foe = W.Foe(frame, F.x, F.z, 1900, 10)
    local a = mb and mb.armyGround or 0
    G.melt[#G.melt + 1] = { f = frame, v = a }
    while G.melt[1] and frame - G.melt[1].f > C.MELT_S * 30 do table.remove(G.melt, 1) end
    local melt = a < C.MELT * (G.melt[1] and G.melt[1].v or 0)
    local bad = foe >= C.COLLAPSE_MIN and melt and foe > C.COLLAPSE * own      -- (being overrun and dying, not only outweighed)
    if bad then G.badF = frame end
    local j = G.jobs.help
    if not (G.badF and frame - G.badF <= C.HELP_S * 30) then return end
    -- (where theirs stand)
    local sx, sz, sv = 0, 0, 0
    for _, rec in ipairs(D.EI.ArmedRecords()) do
        local c = rec.c
        if c.mobile and not c.air and not c.scout and rec.x and frame - (rec.frame or 0) <= 300 and Dist(rec.x, rec.z, F.x, F.z) <= 1900 then sx, sz, sv = sx + rec.x * c.value, sz + rec.z * c.value, sv + c.value end
    end
    if sv <= 0 then return end
    local x, z = sx / sv, sz / sv
    local need = max(C.RAID_MIN, ceil(C.MARGIN * Rule(K(x, z) + FigK())))
    local have = 0
    for _, u in ipairs(list) do if u.m.job == "help" then have = have + 1 end end
    local can = have + Free(list, true)
    if can < need then
        if not j and frame - (G.helpLogF or -1e9) >= 600 then G.helpLogF = frame; Log(frame, "the army needs help (theirs %.0f near, ours %.0f%s) but its AA takes %d Wasps, %d can go", foe, own, melt and ", melting" or "", need, can) end
        return
    end
    if not j then Log(frame, "help: theirs %.0f near the front, ours %.0f%s, %d Wasps needed, %d go", foe, own, melt and ", melting" or "", need, can) end
    j = Job("help", "help", frame)
    j.x, j.z, j.need = x, z, need
    Give(j, list, need - have, x, z)
    have = 0
    for _, u in ipairs(list) do if u.m.job == "help" then have = have + 1 end end
    if have < need then Give(j, list, need - have, x, z, true) end
end

local function InLos(x, z)
    if not (Spring.IsPosInLos and x) then return false end
    return Spring.IsPosInLos(x, Gy(x, z), z, D.allyID) and true or false
end
local function Cell(x, z) return floor(x / C.CELL) * 4096 + floor(z / C.CELL) end
local function Base(frame, list, W, F)
    local free = Free(list)
    local cells, order = {}, {}
    for _, rec in ipairs(D.EI.EcoRecords()) do
        local c = rec.c
        if rec.x and not c.mobile then
            local k = Cell(rec.x, rec.z)
            local b = cells[k]
            if not b then b = { k = k, v = 0, sx = 0, sz = 0 }; cells[k] = b; order[#order + 1] = b end
            local v = (c.value or 50) * ((c.factory or (c.bp or 0) > 0) and C.BP_K or 1)
            b.v, b.sx, b.sz = b.v + v, b.sx + rec.x * v, b.sz + rec.z * v
        end
    end
    local cand = {}
    for _, b in ipairs(order) do
        if b.v >= C.BASE_V and (G.ban[b.k] or 0) < frame then
            b.x, b.z = b.sx / b.v, b.sz / b.v
            if InLos(b.x, b.z) then G.look[b.k] = frame end
            b.fresh = frame - (G.look[b.k] or -1e9) <= C.FRESH_S * 30
            b.kk, b.fk = K(b.x, b.z), FigK()
            b.s = b.v * W.Pull(b.x, b.z, "air", "wasps:base") / (10 + Rule(b.kk + b.fk))
            cand[#cand + 1] = b
        end
    end
    table.sort(cand, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.k < b.k end)
    local best, near
    for i = 1, min(C.TOP, #cand) do
        local b = cand[i]
        -- the side with the least AA
        for a = 0, 7 do
            local x, z = b.x + math.cos(a * math.pi / 4) * C.STAGE, b.z + math.sin(a * math.pi / 4) * C.STAGE
            if x > 100 and z > 100 and x < Game.mapSizeX - 100 and z < Game.mapSizeZ - 100 then
                local ks = max(KLine(F.wx, F.wz, x, z), K(x, z))
                local k = max(ks, KLine(x, z, b.x, b.z))
                local q = k * 1e5 + ks * 2e4 + Dist(F.wx, F.wz, x, z)
                if not b.q or q < b.q then b.q, b.px, b.pz, b.k2 = q, x, z, k end
            end
        end
        if b.q then
            b.need = max(C.BASE_MIN, ceil((b.fresh and C.MARGIN or C.STALE) * Rule(b.k2 + b.fk)))
            local s = b.v / (10 + b.need)
            if not near or s > near.s2 then b.s2 = s; near = b end
            if b.need <= free and (not best or s > best.s2) then b.s2 = s; best = b end
        end
    end
    G.next = near                                                            -- (where the scout looks)
    if frame - (G.baseLogF or -1e9) >= 900 and near then
        G.baseLogF = frame
        Log(frame, "their base: %d places, best (%.0f, %.0f) worth %.0f takes %d Wasps (AA %.1f Furies on the way, fighters %.1f, %s), %d free%s", #cand, near.x, near.z, near.v, near.need, near.k2, near.fk,
            near.fresh and "seen lately" or "not looked at lately", free, best and "" or ": waiting")
    end
    if not best or G.jobs.base then return end
    local j = Job("base", "base", frame)
    j.x, j.z, j.px, j.pz, j.phase, j.need, j.cell, j.v = best.x, best.z, best.px, best.pz, "stage", best.need, best.k, best.v
    Give(j, list, 1e9, j.px, j.pz)
    Log(frame, "base strike at (%.0f, %.0f): worth %.0f, AA %.1f Furies, takes %d, %d go by (%.0f, %.0f)", j.x, j.z, best.v, best.k2, best.need, free, j.px, j.pz)
end

-- ── orders ───────────────────────────────────────────────────────────────────
local function Move(frame, u, x, z, near)
    local m = u.m
    if m.gx and Dist(m.gx, m.gz, x, z) <= (near or 150) and frame - (m.of or 0) < 300 then return end
    if Dist(u.x, u.z, x, z) <= 60 then return end
    m.gx, m.gz, m.of, m.t, m.o = x, z, frame, nil, nil
    Spring.GiveOrderToUnit(u.uid, MOVE, { x, Gy(x, z), z }, {})
end
local function Ring(frame, us, x, z, near)
    for i, u in ipairs(us) do local a, r = i * 2.4, C.GAP * sqrt(i); Move(frame, u, x + math.cos(a) * r, z + math.sin(a) * r, near) end
end
-- the enemies of a job: { uid, x, z, hp, tier }
local function Targets(j, us)
    local T, seen = {}, {}
    local function Add(uid, x, z, defID)
        if seen[uid] or #T >= 40 then return end
        seen[uid] = true
        local ud = UnitDefs[defID]
        local c = D.EI.Class(defID)
        if not (ud and c) or ud.canFly then return end
        local w = c.hitsAir and AAw(defID, c) or 0
        local bp = c.factory or c.builder or (c.bp or 0) > 0
        local tier = w >= 0.1 and 1 or j.kind == "base" and (not c.mobile and (bp and 2 or c.eco and 3) or 5) or c.armed and not c.scout and 2 or 4
        T[#T + 1] = { uid = uid, x = x, z = z, hp = Spring.GetUnitHealth(uid) or ud.health or 1000, tier = tier, w = w, v = c.value or 0 }
    end
    for _, uid in ipairs(Spring.GetUnitsInCylinder(j.x, j.z, C.R) or {}) do
        local defID = Spring.GetUnitDefID(uid)
        if defID and Spring.GetUnitAllyTeam(uid) ~= D.allyID and not Spring.GetUnitIsDead(uid) then
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then Add(uid, x, z, defID) end
        end
    end
    if j.kind == "base" then
        for _, rec in ipairs(D.EI.EcoRecords()) do if rec.x and rec.defID and not rec.c.mobile and Dist(rec.x, rec.z, j.x, j.z) <= C.HIT_R then Add(rec.uid, rec.x, rec.z, rec.defID) end end
        for _, a in ipairs(G.aa) do
            if Dist(a.x, a.z, j.x, j.z) <= C.R then local r = D.EI.Records()[a.uid]; if r and r.defID then Add(a.uid, a.x, a.z, r.defID) end end
        end
    end
    local mx, mz = 0, 0
    for _, u in ipairs(us) do mx, mz = mx + u.x / #us, mz + u.z / #us end
    for _, t in ipairs(T) do t.d = Dist(t.x, t.z, mx, mz); t.cap, t.n = max(1, ceil(t.hp / (C.SHOT * C.SHOTS))), 0 end
    table.sort(T, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        if a.d ~= b.d then return a.d < b.d end
        return a.uid < b.uid end)
    return T
end
local function Hit(frame, u, t)
    local m = u.m
    local far = Dist(u.x, u.z, t.x, t.z) > C.SEE
    if m.o == t.uid and m.far == far and (far and frame - m.of < 45 or not far and (Spring.GetUnitCommandCount(u.uid) or 1) > 0) then return end
    if far then Spring.GiveOrderToUnit(u.uid, MOVE, { t.x, Gy(t.x, t.z), t.z }, {}) else Spring.GiveOrderToUnit(u.uid, ATTACK, { t.uid }, {}) end
    m.o, m.far, m.of, m.gx = t.uid, far, frame, nil
end
local function Share(frame, us, T)
    local by, free = {}, {}
    for _, t in ipairs(T) do by[t.uid] = t end
    for _, u in ipairs(us) do
        local t = by[u.m.t or -1]
        if t and t.n < t.cap then t.n = t.n + 1; u.t = t else u.t = nil; free[#free + 1] = u end
    end
    local function Fill(t, cap)
        while t.n < cap and #free > 0 do
            local bi, bd
            for i = 1, #free do local d = (free[i].x - t.x) ^ 2 + (free[i].z - t.z) ^ 2; if not bd or d < bd then bi, bd = i, d end end
            local u = table.remove(free, bi)
            u.t, t.n = t, t.n + 1
        end
    end
    for _, t in ipairs(T) do Fill(t, t.cap) end
    local r = 1
    while #free > 0 do Fill(T[r], T[r].n + 1); r = r % #T + 1 end
    for _, u in ipairs(us) do u.m.t = u.t.uid; Hit(frame, u, u.t) end
end

local function Fly(frame, j, us)
    j.most = max(j.most or 0, #us)
    if #us == 0 then return End(j, frame, "no Wasps on it") end
    if j.kind ~= "base" and frame - j.seen > 90 and (j.kind == "raid" or not j.lastT) then      -- (a raid that turned away is not chased)
        return End(j, frame, "gone") end
    if j.phase == "stage" then
        if #us < max(C.BASE_MIN * 0.75, 0.6 * (j.need or 0)) then return End(j, frame, "too few left to go in") end
        local near = 0
        for _, u in ipairs(us) do if Dist(u.x, u.z, j.px, j.pz) <= 450 then near = near + 1 end end
        if near >= 0.85 * #us or frame - j.f > C.STAGE_S * 30 and near >= 0.6 * #us then
            local need = ceil(C.MARGIN * Rule(max(KLine(j.px, j.pz, j.x, j.z), K(j.x, j.z)) + FigK()))
            if need > #us then G.ban[j.cell] = frame + C.BAN_S * 30; return End(j, frame, string.format("the AA there takes %d now", need)) end
            j.phase = "go"
            Log(frame, "base strike goes in: %d Wasps, AA takes %d", #us, need)
        else
            if frame - j.f > 2 * C.STAGE_S * 30 then return End(j, frame, "never collected") end
            return Ring(frame, us, j.px, j.pz)
        end
    end
    local T = Targets(j, us)
    -- what is left of the AA against what is left of us
    local k = 0
    for _, t in ipairs(T) do k = k + t.w end
    if Rule(k) > #us and #us < 0.7 * j.most then
        G.st.back = G.st.back + 1
        if j.cell then G.ban[j.cell] = frame + C.BAN_S * 30 end
        return End(j, frame, string.format("broken off, the AA left (%.1f Furies) takes %d", k, ceil(Rule(k))))
    end
    if #T == 0 and j.kind ~= "base" and frame - j.seen <= 90 then j.lastT = nil; return Ring(frame, us, j.x, j.z) end
    if #T == 0 or j.kind == "base" and T[1].tier >= 5 then
        local at = 0
        for _, u in ipairs(us) do if Dist(u.x, u.z, j.x, j.z) <= 500 then at = at + 1 end end
        if at >= 0.5 * #us or frame - (j.goF or frame) > 40 * 30 then return End(j, frame, "nothing left there") end
        j.goF, j.lastT = j.goF or frame, nil
        return Ring(frame, us, j.x, j.z)
    end
    j.lastT = frame
    if j.phase == "go" then
        for _, u in ipairs(us) do if Dist(u.x, u.z, T[1].x, T[1].z) <= 900 then j.phase = "fight"; break end end
    end
    Share(frame, us, T)
end

local function Scout(frame, F)
    local LO = D.WG and D.WG.LabOrders
    if LO then
        if not scout and Count(units) >= 6 then LO.Request("waspeye", { picks = { C.SCOUT }, n = 1, tier = "urgent", held_ok = true, require = false }) else LO.Drop("waspeye") end
    end
    if not scout then return end
    if not Spring.GetUnitPosition(scout) then scout = nil; return end
    local b = G.next
    local x, z = F.wx, F.wz
    if b and not b.fresh then x, z = b.x, b.z end
    if not G.sx or Dist(G.sx, G.sz, x, z) > 200 or frame - (G.sF or 0) > 300 then
        G.sx, G.sz, G.sF = x, z, frame
        Spring.GiveOrderToUnit(scout, MOVE, { x, Gy(x, z), z }, {})
    end
end

function M.Step(frame)
    if not C or frame % C.EVERY ~= 0 or not (next(units) or next(flak)) then return end
    local W = WAR.Get(D.WG)
    if not (W.On() and D.MM.Ready() and D.EI) then return end
    if frame % C.PLAN == 0 or not G.F then
        ReadAA(frame)
        local F = Front()
        if not F then return end
        -- the waiting place: behind the front, out of their AA
        local b = C.BEHIND + 200
        while b < F.l and K(F.x + F.ux * b, F.z + F.uz * b, 200) > 0 do b = b + 300 end
        b = min(b, F.l)
        F.wx, F.wz = F.x + F.ux * b, F.z + F.uz * b
        G.F = F
    end
    local F = G.F
    local list, sx, sz = {}, 0, 0
    for uid, m in pairs(units) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then
            list[#list + 1] = { uid = uid, m = m, x = x, z = z }
            local hp, mh = Spring.GetUnitHealth(uid)
            local h = hp and hp / max(1, mh) or 1
            if m.hurt then m.hurt = h < C.HEALED or nil elseif not m.job and h < C.HURT then m.hurt = true end
        else units[uid] = nil end
    end
    table.sort(list, function(a, b) return a.uid < b.uid end)
    if frame % C.PLAN == 0 and #list > 0 then
        G.ourFigs = OurFigs(G.cx or F.wx, G.cz or F.wz, C.FIG_R)
        Raids(frame, list)
        Help(frame, list, W, F)
        Base(frame, list, W, F)
        Scout(frame, F)
    end
    -- each job flies, the rest wait
    local by, idle, hurt, fly = {}, {}, {}, {}
    for _, u in ipairs(list) do
        if u.m.job and not G.jobs[u.m.job] then u.m.job = nil end
        if u.m.job then by[u.m.job] = by[u.m.job] or {}; table.insert(by[u.m.job], u) elseif u.m.hurt then hurt[#hurt + 1] = u else idle[#idle + 1] = u end
    end
    for _, j in pairs(G.jobs) do fly[#fly + 1] = j end
    table.sort(fly, function(a, b) return a.key < b.key end)
    local big = idle
    for _, j in ipairs(fly) do
        local us = by[j.key] or {}
        if #us > #big or j.kind == "base" and #us > 0 then big = us end
        Fly(frame, j, us)
        local cx, cz, set = 0, 0, {}
        for _, u in ipairs(us) do cx, cz, set[u.uid] = cx + u.x / #us, cz + u.z / #us, true end
        if G.jobs[j.key] and #us > 0 then
            W.Post("wasps:" .. j.key, { owner = "wasp_wing", domain = "air", strike = j.kind == "base", phase = j.phase == "stage" and "form" or j.phase, x = cx, z = cz, tx = j.x, tz = j.z, value = #us * 467, speed = 159,
                units = set }, frame)
        else W.Drop("wasps:" .. j.key) end
    end
    Ring(frame, idle, F.wx, F.wz, 250)
    Ring(frame, hurt, F.hx, F.hz, 400)
    if #big > 0 then for _, u in ipairs(big) do sx, sz = sx + u.x, sz + u.z end; G.cx, G.cz = sx / #big, sz / #big else G.cx = nil end
    -- the Furies behind the front's middle
    if frame % 60 == 0 then
        local ids = {}
        for uid in pairs(flak) do ids[#ids + 1] = uid end
        table.sort(ids)
        for i, uid in ipairs(ids) do
            local x, _, z = Spring.GetUnitPosition(uid)
            if not x then flak[uid] = nil
            else
                local s = (i % 2 == 0 and 1 or -1) * floor(i / 2) * 130
                Move(frame, { uid = uid, m = flak[uid], x = x, z = z }, F.x + F.ux * C.BEHIND - F.uz * s, F.z + F.uz * C.BEHIND + F.ux * s, 120)
            end
        end
    end
    if frame % 900 == 0 then
        Log(frame, "%d Wasps (%d made, %d lost), %d Furies, %d idle, %d hurt; jobs so far raid %d help %d base %d broken off %d; killed %.0f", #list, G.made, G.lost, Count(flak), #idle, #hurt, G.st.raid, G.st.help,
            G.st.base, G.st.back, G.kills)
    end
end

return M
