-- bar_framework/bomb_pair.lua  (unit_runtime BOMB_PAIR; nil = off)
-- The opening's two bombers (user 2026-12-22): "The bombers should never try and bomb units you group them up as two and then just target what ever the best
-- target is ... You either kill mexs and wind, if you do that you can do two diffrent targets with stop micro or nanos the bombers need to target the same
-- nano"; "The bombers did not repick a target once they killed the nano" (click_army's bomber run: one target, then 90 s of cooldown).
--
-- Bombers join in twos.  Whenever a pair is loaded it takes the best of (buildings only, under the AA cap; arena numbers, study 2026-12-22_bomber_stop_micro):
--   NANO    both on one nano, stop micro: dead in one pass (4 of 4; without the stop 0 of 4)
--   ROW     each bomber along its own row of mexes / winds, stop micro: ~3-4 of a 2 x 6 block a pass from cruise speed (without the stop 0)
--   SINGLE  each on its own mex / wind, stop micro
-- Score = metal worth of what should die / flight distance x the chance to get there.  THERE IS ALWAYS A PASS (user 2026-12-23: "They can go through aa you just
-- want to take the path with the least of it, if they die and kill ~6 wind/mex that is worth and better than doing nothing"; DMG_MAX, which kept them waiting
-- outside, is gone): the way in is the least-AA route over a grid (Routes: Dijkstra, distance + PATH_K x damage), planned again every REROUTE frames.  (Game 20261222_223432: both were sent home after the drop, across
-- the 4 Thistles they had flown past on the way in; dead in 4 s.)
-- After the drop (user 2026-12-22: "should always be looking for the next target and the path after they drop their bombs"): the way out with the least AA that
-- leads to the next target, a new pick every RETRY frames; nothing to bomb: they keep flying outside the AA near the enemy's buildings, home after IDLE_S.
-- SCOUT (user: "make 1 air scout that goes just ahead of them to find good bombing targets"): the first air scout finished flies to the next target ahead of
-- them, else over the part of the enemy's base not seen for longest that is clear of AA.
-- Flying is bar_framework/bomb_micro.lua.  O(targets) per pick, a pick at most every RETRY frames.  [BP2] rows.
local M = {}
M.CFG = {
    MIN      = 2,          -- bombers before the first run (a lone survivor still bombs mexes and winds)
    NANO_W   = 3.0,        -- a nano is worth this x its metal (ledger: build power 3 x cost)
    MEX_S    = 60,         -- a mex / wind is worth its metal + this many seconds of what it makes
    LOSS     = 0.1,        -- the share of its health the whole flight should cost x its price x this comes off the score (only settles equal targets)
    AA_HALF  = 2,
    PATH_K   = 20,         -- the way in: one expected damage is worth a detour of this many elmos
    CELL     = 320,        -- ... on a grid this coarse
    REROUTE  = 90,         -- frames between two looks at the way in
    AA_SEEN  = 90,         -- s a mobile AA unit is remembered (a building: until seen gone)
    AA_DPS   = 0.3, AA_DPS_GEN = 0.1,          -- damage a second per metal of a dedicated AA unit / anything else that hits air (Thistle: 189 metal, 48-57)
    AA_PAD   = 60,
    SCOUT_S  = 120,        -- a lost scout is replaced after this long at the earliest
    AA_CREEP = 100,        -- ... and a mobile one may come this much nearer while they fly in (game 20261222_231044: Thistles drove at them)
    LAB_DPS  = 12,         -- an enemy lab counts as this much AA round it, seen or not (half a Thistle)
    TRY      = 8,          -- the best this many passes are flown through the AA
    OUT      = 1400,
    HINT     = 0.03,       -- way out: health a unit of distance to the next target is worth
    IDLE_S   = 60,
    SCOUT    = "corfink", SCOUT_CELL = 600, SCOUT_R = 3000, SCOUT_AHEAD = 500,
    ROW_L    = 80, ROW_W = 60,       -- a pass kills what stands within these of its middle, along / across the flight line
    APART    = 150,        -- the two bombers' own targets at least this far apart
    AGAIN    = 300,        -- frames a target just bombed is left alone (its record may outlive it)
    RETRY    = 45,
    TOP      = 25,         -- targets looked at as the middle of a row
    DIST     = 5000,
    MICRO    = nil,        -- bomb_micro CFG overrides
}
local C, ARMY, EI, MM, BM, allyID
local pairsOf, pairOf = {}, {}
local hit = {}
local scout, cells, hint, claimT = nil, nil, nil, nil      -- hint = { x, z }: where the next target should be
local cos, sin, pi, abs, sqrt = math.cos, math.sin, math.pi, math.abs, math.sqrt
local function Dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Log(f, fmt, ...) Spring.Echo("[BP2] " .. Clock(f) .. " " .. string.format(fmt, ...)) end

function M.Init(o)
    C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    ARMY, EI, MM, allyID = o.ARMY, o.EI, o.MM, o.allyID
    BM = VFS.Include("LuaUI/Widgets/bar_framework/bomb_micro.lua").New{ cfg = C.MICRO, opp = C.OPP and VFS.Include("LuaUI/Widgets/bar_framework/bomb_opp.lua").New{ EI = o.EI, cfg = C.OPP } or nil, log = function(uid, r, f)
        Log(f, "%d %s pass at (%.0f, %.0f): order lag %.0f, stop %s after its first bomb", uid, r.stop and "stop" or "row", r.x, r.z, BM.lag,
            r.stopF and r.drop and tostring(r.stopF - r.drop) or "-") end }
end

-- ── the AA we know of, and a flight through it ──────────────────────────────
local aaF, aaL = -1e9, {}
local function AA(frame)
    if frame - aaF < 15 then return aaL end
    aaF, aaL = frame, {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        local age = frame - (rec.frame or 0)
        if c.hitsAir and not c.air and not (UnitDefs[rec.defID] or {}).canFly and (not c.mobile or age <= C.AA_SEEN * 30) then
            local d = UnitDefs[rec.defID] or {}
            local R = (c.range or 700) + C.AA_PAD + (c.mobile and C.AA_CREEP + math.min(300, (d.speed or 0) * age / 60) or 0)
            aaL[#aaL + 1] = { x = rec.x, z = rec.z, r2 = R * R, dps = (c.value or 100) * (c.aaOnly and C.AA_DPS or C.AA_DPS_GEN) }
        end
    end
    -- a lab: Thistles come out of it (game 20261222_230643: 252 damage expected when the pass was picked, 1210 when it got there 30 s later)
    if C.LAB_DPS > 0 then
        for _, rec in ipairs(EI.EcoRecords()) do
            if rec.c.factory then aaL[#aaL + 1] = { x = rec.x, z = rec.z, r2 = 700 * 700, dps = C.LAB_DPS } end
        end
    end
    return aaL
end
-- a plane at (x, z) heading h flies to (wx, wz): expected damage, and where it is then.  Turn 0.02 a frame, 7.6 a frame (trace of game 223432)
local DT = 10
local function Sim(aa, x, z, h, wx, wz, tmax)
    local dmg = 0
    for _ = 1, math.floor((tmax or 900) / DT) do
        if (wx - x) ^ 2 + (wz - z) ^ 2 < 150 * 150 then break end
        local da = (math.atan2(wz - z, wx - x) - h + pi) % (2 * pi) - pi
        h = h + math.max(-0.02 * DT, math.min(0.02 * DT, da))
        x, z = x + cos(h) * 7.6 * DT, z + sin(h) * 7.6 * DT
        for i = 1, #aa do local a = aa[i]; if (a.x - x) ^ 2 + (a.z - z) ^ 2 <= a.r2 then dmg = dmg + a.dps * DT / 30 end end
    end
    return dmg, x, z, h
end
-- the least-AA way from (x, z) to everywhere: To(gx, gz) -> damage on the way, the points to fly through
local function Routes(aa, x0, z0)
    local S = C.CELL
    local nx, nz = math.ceil(Game.mapSizeX / S), math.ceil(Game.mapSizeZ / S)
    local function Cell(x, z) return math.max(0, math.min(nx - 1, math.floor(x / S))), math.max(0, math.min(nz - 1, math.floor(z / S))) end
    local dps = {}
    for i = 1, #aa do
        local a = aa[i]
        local r = sqrt(a.r2)
        local i0, j0 = Cell(a.x - r, a.z - r)
        local i1, j1 = Cell(a.x + r, a.z + r)
        for ci = i0, i1 do for cj = j0, j1 do
            if ((ci + 0.5) * S - a.x) ^ 2 + ((cj + 0.5) * S - a.z) ^ 2 <= a.r2 then local k = cj * nx + ci; dps[k] = (dps[k] or 0) + a.dps end
        end end
    end
    local cost, dmg, prev, done = {}, {}, {}, {}
    local hk, hc, hn = {}, {}, 0                                  -- a binary heap: cell, cost
    local function Push(k, c)
        hn = hn + 1
        local i = hn
        while i > 1 do
            local p = math.floor(i / 2)
            if hc[p] <= c then break end
            hk[i], hc[i] = hk[p], hc[p]; i = p
        end
        hk[i], hc[i] = k, c
    end
    local function Pop()
        local k, lk, lc = hk[1], hk[hn], hc[hn]
        hn = hn - 1
        local i = 1
        while i * 2 <= hn do
            local c = i * 2
            if c < hn and hc[c + 1] < hc[c] then c = c + 1 end
            if hc[c] >= lc then break end
            hk[i], hc[i] = hk[c], hc[c]; i = c
        end
        if hn > 0 then hk[i], hc[i] = lk, lc end
        return k
    end
    local si, sj = Cell(x0, z0)
    local s = sj * nx + si
    cost[s], dmg[s] = 0, 0
    Push(s, 0)
    while hn > 0 do
        local k = Pop()
        if not done[k] then
            done[k] = true
            local ci, cj = k % nx, math.floor(k / nx)
            for di = -1, 1 do for dj = -1, 1 do
                local ni, nj = ci + di, cj + dj
                if (di ~= 0 or dj ~= 0) and ni >= 0 and nj >= 0 and ni < nx and nj < nz then
                    local q = nj * nx + ni
                    if not done[q] then
                        local len = S * ((di ~= 0 and dj ~= 0) and 1.414 or 1)
                        local d = ((dps[k] or 0) + (dps[q] or 0)) / 2 * len / 228                  -- (7.6 elmos a frame)
                        local c = cost[k] + len + C.PATH_K * d
                        if not cost[q] or c < cost[q] then cost[q], dmg[q], prev[q] = c, dmg[k] + d, k; Push(q, c) end
                    end
                end
            end end
        end
    end
    return function(gx, gz, points)
        local i, j = Cell(gx, gz)
        local k = j * nx + i
        if not points then return dmg[k] or 0 end
        local l, k2 = {}, prev[k]
        while k2 and k2 ~= s do table.insert(l, 1, k2); k2 = prev[k2] end
        local out = {}                                             -- only where it turns
        for n = 1, #l do
            local a, b, c = l[n - 1] or s, l[n], l[n + 1] or k
            if b - a ~= c - b then out[#out + 1] = { x = (b % nx + 0.5) * S, z = (math.floor(b / nx) + 0.5) * S } end
        end
        return dmg[k] or 0, out
    end
end
M.AA, M.Routes = AA, Routes                                  -- (bomb_wave.lua)
local function State(u)
    local x, _, z = Spring.GetUnitPosition(u)
    if not x then return end
    local vx, _, vz = Spring.GetUnitVelocity(u)
    if (vx or 0) ^ 2 + (vz or 0) ^ 2 < 1 then return x, z, nil end
    return x, z, math.atan2(vz, vx)
end
-- the way out from (x, z) heading h: least damage, then toward the hint
local function Exit(frame, x, z, h, tx, tz)
    local aa, best, bs, bd = AA(frame), nil, nil, 0
    tx, tz = tx or (hint and hint.x), tz or (hint and hint.z)
    if not tx then tx, tz = MM.Home() end
    for k = 0, 11 do
        local a = k * pi / 6
        local wx, wz = MM.Clamp(x + cos(a) * C.OUT, z + sin(a) * C.OUT, 150)
        local d = Sim(aa, x, z, h or a, wx, wz, 270)
        for i = 1, #aa do if (aa[i].x - wx) ^ 2 + (aa[i].z - wz) ^ 2 <= aa[i].r2 then d = d + aa[i].dps * 2 end end      -- (still in its range at the end)
        local s = d + C.HINT * Dist(wx, wz, tx, tz)
        if not bs or s < bs then best, bs, bd = { x = wx, z = wz }, s, d end
    end
    return best, bd
end
local function MoveTo(u, x, z) Spring.GiveOrderToUnit(u, 10, { x, Spring.GetGroundHeight(x, z) or 0, z }, {}) end

-- ── the scout ──────────────────────────────────────────────────────────────
function M.TakeScout(uid, defID)
    if not C or scout or (UnitDefs[defID] or {}).name ~= C.SCOUT or #pairsOf == 0 then return false end
    -- not one after the other: game 20261222_232606 fed it 12 scouts, 10 of them for one bomber or none
    local full = false
    for _, p in ipairs(pairsOf) do if #p.u >= C.MIN then full = true end end
    if not full or Spring.GetGameFrame() - (M.scoutF or -1e9) < C.SCOUT_S * 30 then return false end
    M.scoutF = Spring.GetGameFrame()
    scout = uid
    ARMY.Reserve(uid, "BOMB_PAIR")
    Log(Spring.GetGameFrame(), "air scout %d flies ahead of the bombers", uid)
    return true
end
local function ScoutStep(frame)
    local x, z, h = State(scout)
    if not x then return end
    local fx, fz = MM.Foe()
    if not fx then return end
    if not cells or Dist(cells.x, cells.z, fx, fz) > 900 then
        cells = { x = fx, z = fz }
        local n = math.floor(C.SCOUT_R / C.SCOUT_CELL)
        for i = -n, n do for j = -n, n do
            local cx, cz = fx + i * C.SCOUT_CELL, fz + j * C.SCOUT_CELL
            local mx, mz = MM.Clamp(cx, cz, 100)
            if i * i + j * j <= n * n and mx == cx and mz == cz then cells[#cells + 1] = { x = cx, z = cz, f = -3600 } end
        end end
    end
    for _, q in ipairs(cells) do if Spring.IsPosInLos(q.x, Spring.GetGroundHeight(q.x, q.z) or 0, q.z, allyID) then q.f = frame end end
    local aa = AA(frame)
    local bx, bz
    for _, P in ipairs(pairsOf) do for _, u in ipairs(P.u) do bx, _, bz = Spring.GetUnitPosition(u); if bx then break end end if bx then break end end
    local best, bs
    local function Try(gx, gz, s)
        for i = 1, #aa do if (aa[i].x - gx) ^ 2 + (aa[i].z - gz) ^ 2 <= aa[i].r2 then return end end
        s = s - 25 * Sim(aa, x, z, h or 0, gx, gz, 600)
        if not bs or s > bs then best, bs = { x = gx, z = gz }, s end
    end
    if claimT and bx and Dist(x, z, claimT.x, claimT.z) > 400 and frame - claimT.f < 900 and Dist(bx, bz, claimT.x, claimT.z) > 900 then
        Try(claimT.x, claimT.z, 4000)                                          -- over the next target before they are there
    end
    for _, q in ipairs(cells) do
        if frame - q.f > 300 then Try(q.x, q.z, math.min(3600, frame - q.f) - 0.35 * Dist(x, z, q.x, q.z) - (bx and 0.35 * Dist(bx, bz, q.x, q.z) or 0)) end
    end
    if not best then best = Exit(frame, x, z, h, bx, bz) end
    if best then MoveTo(scout, best.x, best.z) end
end

function M.Take(uid)
    local P
    for _, p in ipairs(pairsOf) do if #p.u < 2 and not p.flown then P = p end end
    if not P then P = { u = {}, next = 0 }; pairsOf[#pairsOf + 1] = P end
    P.u[#P.u + 1] = uid
    pairOf[uid] = P
    ARMY.Reserve(uid, "BOMB_PAIR")
    BM:Hold(uid)
    return true
end
function M.Owns(uid) return pairOf[uid] ~= nil or uid == scout end
function M.Lost(uid)
    if uid == scout then scout = nil; ARMY.Unreserve(uid); Log(Spring.GetGameFrame(), "the air scout is lost") return end
    local P = pairOf[uid]
    if not P then return end
    pairOf[uid] = nil
    BM:Drop(uid)
    for i, u in ipairs(P.u) do if u == uid then table.remove(P.u, i); break end end
    if #P.u == 0 then for i, p in ipairs(pairsOf) do if p == P then table.remove(pairsOf, i); break end end end
    ARMY.Unreserve(uid)
    Log(Spring.GetGameFrame(), "bomber %d lost", uid)
end

local worth = {}
local function Worth(defID)
    local w = worth[defID]
    if w then return w end
    local d = UnitDefs[defID] or {}
    local e = (d.energyMake or 0) + ((d.windGenerator or 0) > 0 and 12 or 0)
    w = (d.metalCost or 0) + (d.energyCost or 0) / 70 + C.MEX_S * (((d.extractsMetal or 0) > 0 and 2.4 or 0) + e / 70)
    worth[defID] = w
    return w
end

local function Pick(frame, P)
    local bx, bz, n, hp, price, ux, uz, uh = 0, 0, 0, 1e9, 200, nil, nil, nil
    for _, u in ipairs(P.u) do
        local x, z, h = State(u)
        if x then
            bx, bz, n = bx + x, bz + z, n + 1
            hp = math.min(hp, Spring.GetUnitHealth(u) or 1e9)
            ux, uz, uh = ux or x, uz or z, uh or h
        end
    end
    if n == 0 then return end
    bx, bz = bx / n, bz / n
    local aa = AA(frame)
    local at = {}
    for _, u in ipairs(P.u) do
        local x, z, h = State(u)
        if x then
            local o = at[1]                                            -- (side by side: one map of routes does for both)
            at[#at + 1] = { x, z, h, to = o and Dist(x, z, o[1], o[2]) < 1200 and o.to or #aa > 0 and Routes(aa, x, z) or nil }
        end
    end
    -- the whole flight: in (over the run-up point), the pass, the best way out -> what it should cost, off its score
    local function Fly(t)
        if #aa == 0 then return t.s end
        local d, all = 0, 0
        for _, b in ipairs(at) do                                      -- the worst of the two: they come from different sides (game 20261222_231225)
            local d1, x, z, h = 0, b[1], b[2], b[3] or math.atan2(t.z - b[2], t.x - b[1])
            if t.hx then x, z, h = t.x - t.hx * 950, t.z - t.hz * 950, math.atan2(t.hz, t.hx); d1 = b.to(x, z) end
            local d2; d2, x, z, h = Sim(aa, x, z, h, t.x, t.z)
            local _, d3 = Exit(frame, x, z, h)
            d, all = math.max(d, d1 + d2), math.max(all, d1 + d2 + d3)
        end
        t.dmg, t.all = d, all
        -- the chance to get to the drop: a half when that costs AA_HALF x its health, never 0 (game 20261223_001317: both dropped with
        -- 2.0 and 1.3 thousand damage expected on 620 health; the AA seen is not all in range or loaded at once)
        return math.max(0.01, t.s / (1 + d / (C.AA_HALF * hp)) - C.LOSS * price * math.min(1, all / hp))
    end
    local small, nano = {}, nil
    for _, rec in ipairs(EI.EcoRecords()) do
        local c = rec.c
        if not c.mobile and not c.factory and not c.commander and (not hit[rec.uid] or frame - hit[rec.uid] > C.AGAIN) then
            local near = 1 + Dist(bx, bz, rec.x, rec.z) / C.DIST
            local d = UnitDefs[rec.defID] or {}
            if c.builder then
                local s = n >= 2 and (d.metalCost or 0) * C.NANO_W / near or 0
                if s > 0 and (not nano or s > nano.s) then local ns = Fly({ x = rec.x, z = rec.z, s = s }); if ns and ns > 0 and (not nano or ns > nano.s) then nano = { rec = rec, s = ns } end end
            elseif (d.extractsMetal or 0) > 0 or (d.health or 1e9) <= 300 then
                small[#small + 1] = { rec = rec, w = Worth(rec.defID), near = near, x = rec.x, z = rec.z }
            end
        end
    end
    -- the best passes over mexes and winds: middle x heading
    table.sort(small, function(a, b) local p, q = a.w / a.near, b.w / b.near; if p ~= q then return p > q end return a.rec.uid < b.rec.uid end)
    local cand = {}
    for i = 1, math.min(C.TOP, #small) do
        local t = small[i]
        local a0 = math.atan2(t.z - bz, t.x - bx)
        local best
        for k = -4, 4 do
            local a = a0 + k * pi / 8
            local hx, hz = cos(a), sin(a)
            local s, l = 0, {}
            for _, q in ipairs(small) do
                local dx, dz = q.x - t.x, q.z - t.z
                if abs(dx * hx + dz * hz) <= C.ROW_L and abs(dz * hx - dx * hz) <= C.ROW_W then s = s + q.w; l[#l + 1] = q.rec.uid end
            end
            s = s * (1 - 0.03 * abs(k))
            if not best or s > best.s then best = { s = s, hx = hx, hz = hz, l = l, x = t.x, z = t.z } end
        end
        if #best.l < 2 then best.s, best.l = t.w, { t.rec.uid } end
        best.s = best.s / t.near
        cand[#cand + 1] = best
    end
    table.sort(cand, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.l[1] < b.l[1] end)
    local ok = {}
    for i = 1, math.min(C.TRY, #cand) do
        local q = cand[i]
        local s0 = q.s
        local best = Fly(q)
        if q.hx and #aa > 0 then                                           -- (the same row from the other end)
            local b2 = Fly({ x = q.x, z = q.z, hx = -q.hx, hz = -q.hz, s = s0 })
            if b2 and (not best or b2 > best) then best, q.hx, q.hz = b2, -q.hx, -q.hz end
        end
        if best and best > 0 then q.s = best; ok[#ok + 1] = q end
    end
    table.sort(ok, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.l[1] < b.l[1] end)
    local got = {}
    for _, c in ipairs(ok) do
        local apart = true
        for _, g in ipairs(got) do if Dist(g.x, g.z, c.x, c.z) < C.APART then apart = false end end
        if apart then if #got < n then got[#got + 1] = c else hint = { x = c.x, z = c.z }; break end end
    end
    -- a nano too gets a line and a run-up: straight from where they were, slow and turning, the STOP came before the bombs (game 20261222_231044: 5 passes, no drop)
    if nano then
        local r, best = nano.rec, nil
        for k = 0, 7 do
            local a = k * pi / 4
            local q = { x = r.x, z = r.z, hx = cos(a), hz = sin(a), s = nano.s }
            local ns = Fly(q)
            local s = ns and ns - 0.02 * Dist(ux, uz, r.x - q.hx * 950, r.z - q.hz * 950)
            if s and (not best or s > best.v) then best = q; best.v = s end
        end
        nano = best and { rec = r, s = best.s, q = best } or nil
    end
    local s = 0
    for _, g in ipairs(got) do s = s + g.s end
    if nano and nano.s >= s then
        local r = nano.rec
        local q = nano.q
        local function T() return { x = r.x, z = r.z, hx = q.hx, hz = q.hz, l = { r.uid }, nano = true, s = nano.s, dmg = q.dmg, all = q.all } end
        return { T(), T() }
    end
    if #got > 0 then return got end
end

function M.Step(frame)
    if #pairsOf == 0 then return end
    BM:Step(frame)
    if frame % 15 ~= 0 or not (EI and MM and MM.Ready()) then return end
    if scout and frame % 30 == 0 then ScoutStep(frame) end
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    for i, P in ipairs(pairsOf) do                                         -- WAR: where each pair is going
        local u = P.u[1]
        local t = u and P.t and P.t[u]
        local x, z
        if t and BM:Busy(u) then x, z = State(u) end
        if x then W.Post("bombpair:" .. i, { owner = "bomb_pair", domain = "air", strike = true, phase = "go", x = x, z = z, tx = t.x, tz = t.z, value = 130 * #P.u, speed = 215 }, frame) end
    end
    for _, P in ipairs(pairsOf) do
        local busy, loaded = false, true
        for _, u in ipairs(P.u) do
            if BM:Busy(u) then busy = true end
            if frame % 60 == 0 then BM:Hold(u, frame) end
            local rl = Spring.GetUnitWeaponState and Spring.GetUnitWeaponState(u, 1, "reloadState") or 0
            if rl > frame + 60 then loaded = false end
        end
        -- on the way in: round the AA seen since.  They never turn back; only a target that is gone already is given up
        if busy and frame % C.REROUTE == 0 then
            local recs = EI.Records and EI.Records()
            for _, u in ipairs(P.u) do
                local t = P.t and P.t[u]
                local x, z = State(u)
                if t and x and BM:OnWay(u) and t.hx then
                    local left = not recs
                    for _, id in ipairs(t.l) do if recs and recs[id] then left = true end end
                    if not left then
                        Log(frame, "%d: its target is gone, a new one", u)
                        BM:Drop(u); P.t[u] = nil; P.next = frame
                    else
                        local _, l = Routes(AA(frame), x, z)(t.x - t.hx * 950, t.z - t.hz * 950, true)
                        BM:Via(u, l)
                    end
                end
            end
        end
        if not busy and loaded and frame >= P.next and (P.flown or #P.u >= C.MIN) then
            P.next = frame + C.RETRY
            local T = Pick(frame, P)
            if T then
                P.flown, P.idle, P.home = true, nil, nil
                claimT = { x = T[1].x, z = T[1].z, f = frame }
                for i, u in ipairs(P.u) do
                    local t = T[i] or T[1]
                    for _, id in ipairs(t.l) do hit[id] = frame end
                    P.t = P.t or {}; P.t[u] = t
                    local ux, uz = State(u)
                    local via
                    if ux and t.hx and #AA(frame) > 0 then local _, l = Routes(AA(frame), ux, uz)(t.x - t.hx * 950, t.z - t.hz * 950, true); via = l end
                    BM:Go(u, t.x, t.z, { hx = t.hx, hz = t.hz, via = via, stop = true, exit = function(x, z, vx, vz, f)
                        local e, d = Exit(f, x, z, math.atan2(vz, vx))
                        Log(f, "%d out to (%.0f, %.0f), %.0f damage expected", u, e.x, e.z, d)
                        return e.x, e.z
                    end })
                    Log(frame, "%d -> %s (%d buildings, worth %.0f) at (%.0f, %.0f), over %d points, damage expected %.0f to the drop, %.0f in all", u, t.nano and "nano" or t.hx and "row" or "single", #t.l, t.s, t.x, t.z,
                        via and #via or 0, t.dmg or 0, t.all or 0)
                end
            else
                if P.flown then P.idle = P.idle or frame end
                if frame - (P.noF or -1e9) > 450 then P.noF = frame; Log(frame, "no enemy mex, wind or nano known") end
            end
        end
        -- between two passes: never still, outside the AA, near where the next target should be
        if P.flown and frame % 45 == 0 then
            for i, u in ipairs(P.u) do
                if not BM:Busy(u) then
                    local x, z, h = State(u)
                    if x then
                        if P.idle and frame - P.idle > C.IDLE_S * 30 then
                            if not P.home then local hx, hz = MM.Home(); MoveTo(u, hx + i * 80, hz); Log(frame, "%d: no target for %d s, home", u, C.IDLE_S); if i == #P.u then P.home = true end end
                        else
                            local fx, fz = MM.Foe()
                            local e = Exit(frame, x, z, h, not hint and fx or nil, not hint and fz or nil)
                            MoveTo(u, e.x, e.z)
                        end
                    end
                end
            end
        end
    end
end

return M
