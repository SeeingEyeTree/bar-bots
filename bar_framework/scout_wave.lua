-- bar_framework/scout_wave.lua -- waves of air scouts flown in a line across the enemy base to the other side of the map (2026-12-24).
--
-- User 2026-12-23: "Add constant scout waves, just line up scouts and fly them to the other side of the map, you want to track what the enemy is
-- spending on and where their metal is."  Before: the scout wing circles 1300 outside the enemy's buildings, so nothing ever saw INTO the base
-- (game 013741: fresh_enemy 0.14 at 9:00, 0.28 at 12:00; no air scout of the wing before 11:00).
--
--   * N scouts abreast, SPACING x their sight radius apart, over the middle of the enemy's known buildings (else the enemy spawn).  They line up at the
--     front of our base, go together once N are there or the first has waited WAIT_S, and do not dodge: the wave is spent for what it sees.
--   * each wave is shifted sideways to the lanes that pass over what has not been seen for longest (Shift; game n5: every wave flew the same three lanes over
--     the middle, 20-35% of the base seen from 16:00 on, and neither side of the mirror ever saw the other's silo).
--   * ROUTE (2026-12-23, game n15: 18 of 20 scouts died short of the enemy base, to fighters over the middle of the map, in waves 13-37 s long; 0% of the base seen
--     from 14:00 on, the enemy silo of 10:53 found at 16:31, its nuke at 17:00 cost ~70k): the wave goes round.  It may leave the straight line by up to SIDE to
--     either side (inside the map), to a point AT of the way to the enemy, and crosses the base from there.  The way with the least danger is taken: our
--     scouts shot down within DIE_R of it in the last MEM_S, and the enemy anti-air known there (AA_V metal of it counts as one scout lost).
--   * the survivors come back over the gaps between the lanes they flew, line up again and are topped up; a wave leaves at most every EVERY_S.
--   * the scouts are lab-order requests ("wave:air"), from FROM at MIN_INC m/s.
--   * View(frame, s): the share of the enemy base (cells of 400 within R of its middle) seen in the last s seconds; WG.MetalBot.enemyView = { cov60, cov180 }.
--     What a rule may conclude from NOT having seen something (no anti-nuke, no AA) rests on it.
-- [WAVE] rows.  unit_runtime SCOUT_WAVE (these options); false = off.
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")
local M = {}
M.CFG = { N = 4, EVERY_S = 75, WAIT_S = 40, FROM = 5 * 60 * 30, MIN_INC = 70, SPACING = 1.5, R = 2400, CELL = 400, PAST = 900, TIER = "urgent", LINE_FWD = 400,
          ROUTE = false }   -- { SIDE = { 2500, 4500 }, AT = 0.85, DIE_R = 1300, MEM_S = 360, AA_V = 1500, LEN = 0.3 }

local spPos, spDef = Spring.GetUnitPosition, Spring.GetUnitDefID
local D, C = {}, M.CFG
local units = {}            -- [uid] = { st = "wait" | "out" | "back", k = lane }
local S = { waves = 0, lastGo = -1e9, made = 0, lost = 0, cells = nil }

local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Dist(a, b, c, d) return math.sqrt((a - c) ^ 2 + (b - d) ^ 2) end

function M.Init(deps)
    for k, v in pairs(deps) do D[k] = v end
    for k, v in pairs(type(deps.cfg) == "table" and deps.cfg or {}) do
        if C[k] == nil then Spring.Echo("[WAVE] option '" .. tostring(k) .. "' is not a scout_wave option (typo?)") end
        C[k] = v
    end
end

function M.Take(uid)
    local LO = D.WG and D.WG.LabOrders
    if not (LO and LO.Origin and LO.Origin(uid) == "wave:air") then return false end
    units[uid] = { st = "wait", f = Spring.GetGameFrame() }
    S.made = S.made + 1
    return true
end
function M.Owns(uid) return units[uid] ~= nil end
function M.Lost(uid, taken)                       -- taken: by the person (human_takeover.lua), not dead
    local u = units[uid]
    if not u then return end
    units[uid] = nil
    if taken then return end
    S.lost = S.lost + 1
    if u.st ~= "wait" and u.x then
        S.deaths = S.deaths or {}
        S.deaths[#S.deaths + 1] = { x = u.x, z = u.z, f = Spring.GetGameFrame() }
        if #S.deaths > 40 then table.remove(S.deaths, 1) end
    end
    if u.st ~= "wait" then S.waveLost = (S.waveLost or 0) + 1 end
end

-- the middle of the enemy's known buildings (labs x 3), else the enemy spawn
local function Target()
    local sx, sz, w = 0, 0, 0
    for _, rec in pairs(D.EI.Records()) do
        local c = rec.c
        if c and not c.mobile and rec.x and D.MM.Forward(rec.x, rec.z) > 0.6 * D.MM.Dist() then
            local k = c.factory and 3 or 1
            sx, sz, w = sx + rec.x * k, sz + rec.z * k, w + k
        end
    end
    if w >= 5 then return sx / w, sz / w end
    return D.MM.Foe()
end

local function UpdateView(frame)
    local x, z = Target()
    if not x then return end
    if not S.cells or Dist(x, z, S.cx, S.cz) > C.CELL then
        local old = {}
        for _, c in ipairs(S.cells or {}) do old[c.k] = c.seen end
        S.cells, S.cx, S.cz = {}, x, z
        local n = math.floor(C.R / C.CELL)
        local gx, gz = math.floor(x / C.CELL), math.floor(z / C.CELL)
        for i = -n, n do
            for j = -n, n do
                local px, pz = (gx + i + 0.5) * C.CELL, (gz + j + 0.5) * C.CELL
                if Dist(px, pz, x, z) <= C.R and px > 0 and pz > 0 and px < Game.mapSizeX and pz < Game.mapSizeZ then
                    local k = (gx + i) * 1000 + gz + j
                    S.cells[#S.cells + 1] = { x = px, z = pz, k = k, seen = old[k] or -1e9 }
                end
            end
        end
    end
    for _, c in ipairs(S.cells) do
        if Spring.IsPosInLos(c.x, Spring.GetGroundHeight(c.x, c.z) or 0, c.z, D.allyID) then c.seen = frame end
    end
end
function M.View(frame, s)
    if not S.cells or #S.cells == 0 then return 0 end
    local n = 0
    for _, c in ipairs(S.cells) do if frame - c.seen <= s * 30 then n = n + 1 end end
    return n / #S.cells
end

-- how far to one side the whole line flies: the shift whose lanes pass over the most unseen time
local function Shift(frame, n, gap, sight, hx, hz, px, pz)
    local best, bs = 0, nil
    for k = -4, 4 do
        local o, s = k * 0.5 * gap, 0
        for _, c in ipairs(S.cells or {}) do
            local l = (c.x - hx) * px + (c.z - hz) * pz
            for i = 1, n do
                if math.abs(l - o - (i - (n + 1) / 2) * gap) <= 0.8 * sight then s = s + math.min(300, (frame - c.seen) / 30); break end
            end
        end
        s = s * (1 - 0.02 * math.abs(k))
        if not bs or s > bs then best, bs = o, s end
    end
    return best
end

-- the way round with the least danger: { x, z } of the point the wave turns in at, nil = straight on
local function Route(frame, hx, hz, tx, tz, ax, az, px, pz, l)
    local O = C.ROUTE
    if type(O) ~= "table" then O = {} end
    local cand = { 0 }
    for _, s in ipairs(O.SIDE or { 2500, 4500 }) do cand[#cand + 1] = s; cand[#cand + 1] = -s end
    local best, bs, bo, s0
    local r2, mem = (O.DIE_R or 1300) ^ 2, (O.MEM_S or 360) * 30
    for _, o in ipairs(cand) do
        local at = o == 0 and 0.6 or (O.AT or 0.85)
        -- (out to the side first, then along the map's edge: a straight line to the turning point would cross the middle)
        local x0, z0 = D.MM.Clamp(hx + ax * 0.15 * l + px * o, hz + az * 0.15 * l + pz * o, 250)
        local x1, z1 = D.MM.Clamp(hx + ax * at * l + px * o, hz + az * at * l + pz * o, 250)
        local risk, n = 0, 0
        for i = 1, 10 do
            local x, z
            if i <= 7 then x, z = x0 + (x1 - x0) * i / 7, z0 + (z1 - z0) * i / 7
            else x, z = x1 + (tx - x1) * (i - 7) / 6, z1 + (tz - z1) * (i - 7) / 6 end
            for _, d in ipairs(S.deaths or {}) do
                if frame - d.f <= mem and (d.x - x) ^ 2 + (d.z - z) ^ 2 <= r2 then risk = risk + 1 - 0.5 * (frame - d.f) / mem end
            end
            risk = risk + (D.EI.ThreatAt and D.EI.ThreatAt(frame, x, z, "air") or 0) / (O.AA_V or 1500)
        end
        risk = risk + (O.LEN or 0.3) * math.abs(o) / 1000
        if o == 0 then s0 = risk end
        if not bs or risk < bs then best, bs, bo = { x0 = x0, z0 = z0, x = x1, z = z1 }, risk, o end
    end
    if bo == 0 then best = nil end
    return best, bo, bs, s0
end

local function Go(uid, x, z, frame)
    x, z = D.MM.Clamp(x, z, 100)
    D.ARMY.Claim(D.ARMY.PRIO.SCOUT, uid, { role = "WAVE", cmd = D.ARMY.CMD_MOVE, x = x, z = z }, frame)
    return x, z
end

function M.Let(uid) units[uid] = nil end      -- (the Shurikens' own scout, stun_wing.lua)

function M.Step(frame)
    local MM = D.MM
    if not (MM and MM.Ready and MM.Ready() and D.EI) or frame % 15 ~= 0 then return end
    UpdateView(frame)
    local mb = D.WG and D.WG.MetalBot
    if mb and frame % 30 == 0 then mb.enemyView = { cov60 = M.View(frame, 60), cov180 = M.View(frame, 180), frame = frame } end
    local ud = UnitDefNames[ROLES.Get("scout_air") or ""]
    if not ud then return end
    local ids, waiting = {}, 0
    for uid, u in pairs(units) do
        if not spDef(uid) then units[uid] = nil else ids[#ids + 1] = uid; if u.st == "wait" then waiting = waiting + 1 end end
    end
    table.sort(ids)
    if frame % 30 == 0 then
        local _, _, _, inc = Spring.GetTeamResources(D.teamID, "metal")
        S.on = S.on or (frame >= C.FROM and (inc or 0) >= C.MIN_INC)
        local LO = D.WG and D.WG.LabOrders
        if S.on and LO then
            LO.Request("wave:air", { picks = { ud.name }, n = math.max(0, C.N - #ids), tier = C.TIER, budget = false,
                                     require = LO.FirstLabsReady or function() return true end, free_labs = true, held_ok = true })
        end
    end
    local tx, tz = Target()
    if not tx or #ids == 0 then return end
    local hx, hz = MM.Home()
    local l = math.max(1, Dist(tx, tz, hx, hz))
    local ax, az = (tx - hx) / l, (tz - hz) / l                     -- home -> enemy
    local px, pz = -az, ax
    local sight = ud.sightDistance or ud.losRadius or 800
    local gap = C.SPACING * sight
    local function Lane(k, n) return (k - (n + 1) / 2) * gap end
    -- the line-up: in front of the base, abreast
    local bx, bz = hx + ax * C.LINE_FWD, hz + az * C.LINE_FWD
    local out, first = 0, nil
    for _, uid in ipairs(ids) do
        local u = units[uid]
        if u.st == "wait" then first = math.min(first or frame, u.f) else out = out + 1 end
    end
    if waiting > 0 and out == 0 and frame - S.lastGo >= C.EVERY_S * 30 and (waiting >= C.N or frame - first >= C.WAIT_S * 30) then
        local list = {}
        for _, uid in ipairs(ids) do
            if units[uid].st == "wait" then
                local x, _, z = spPos(uid)
                list[#list + 1] = { uid = uid, l = (x - hx) * px + (z - hz) * pz }
            end
        end
        table.sort(list, function(a, b) if a.l ~= b.l then return a.l < b.l end return a.uid < b.uid end)
        S.waves, S.lastGo, S.waveN, S.waveLost, S.seen0, S.known0 = S.waves + 1, frame, #list, 0, M.View(frame, 60), D.EI.Count()
        S.way = nil
        if C.ROUTE then
            local way, o, risk, straight = Route(frame, hx, hz, tx, tz, ax, az, px, pz, l)
            if way then
                local wl = math.max(1, Dist(tx, tz, way.x, way.z))
                way.ax, way.az, way.l = (tx - way.x) / wl, (tz - way.z) / wl, wl
                S.way = way
            end
            Spring.Echo(string.format("[WAVE] %s way: %s, danger %.1f (straight on %.1f)", Clock(frame), way and string.format("round by (%.0f, %.0f), %.0f to the side", way.x, way.z, o) or "straight on", risk, straight))
        end
        local w = S.way
        S.shift = w and Shift(frame, #list, gap, sight, w.x, w.z, -w.az, w.ax) or Shift(frame, #list, gap, sight, hx, hz, px, pz)
        for k, e in ipairs(list) do units[e.uid].st, units[e.uid].k, units[e.uid].n = "out", k, #list end
        Spring.Echo(string.format("[WAVE] %s wave %d: %d scouts abreast, %.0f apart, over (%.0f, %.0f), %.0f to the side", Clock(frame), S.waves, #list, gap, tx, tz, S.shift))
    end
    for k, uid in ipairs(ids) do
        local u = units[uid]
        local x, _, z = spPos(uid)
        u.x, u.z = x, z
        if u.st == "wait" then
            u.leg = nil
            local o = Lane(k, math.max(C.N, #ids)) * 0.5
            Go(uid, bx + px * o, bz + pz * o, frame)
        elseif u.st == "out" and S.way then
            local w, o = S.way, Lane(u.k, u.n)
            u.leg = u.leg or 1
            if u.leg == 1 then                                               -- out to the side
                Go(uid, w.x0, w.z0, frame)
                if Dist(x, z, w.x0, w.z0) < 700 then u.leg = 2 end
            elseif u.leg == 2 then                                           -- along it, spread out as far as the lanes will be
                local gx, gz = Go(uid, w.x - w.az * o, w.z + w.ax * o, frame)
                if Dist(x, z, gx, gz) < 500 then u.leg = 3 end
            else                                                             -- across the base
                o = o + (S.shift or 0)
                local gx, gz = Go(uid, w.x + w.ax * (w.l + C.R + C.PAST) - w.az * o, w.z + w.az * (w.l + C.R + C.PAST) + w.ax * o, frame)
                if Dist(x, z, gx, gz) < 350 then u.st = "back" end
            end
        elseif u.st == "out" then
            local o = Lane(u.k, u.n) + (S.shift or 0)
            local along = (x - hx) * ax + (z - hz) * az
            -- its own lane from the start, then straight on past the base to the far side
            local gx, gz = Go(uid, hx + ax * (l + C.R + C.PAST) + px * o, hz + az * (l + C.R + C.PAST) + pz * o, frame)
            if along < 0.45 * l then Go(uid, hx + ax * 0.5 * l + px * o, hz + az * 0.5 * l + pz * o, frame)
            elseif Dist(x, z, gx, gz) < 350 then u.st = "back" end
        else
            local o = Lane(u.k + (u.k <= u.n / 2 and 0.5 or -0.5), u.n) + (S.shift or 0)
            local along = (x - hx) * ax + (z - hz) * az
            if along > 0.6 * l then Go(uid, hx + ax * 0.5 * l + px * o, hz + az * 0.5 * l + pz * o, frame)
            else
                u.st, u.f = "wait", frame
            end
        end
    end
    if S.waveN and out == 0 and S.waves ~= S.logged and frame - S.lastGo > 60 then
        S.logged = S.waves
        Spring.Echo(string.format("[WAVE] %s wave %d is over in %d s: %d of %d lost; the enemy base seen %.0f%% -> %.0f%% (last 60 s), %d -> %d enemy units known (made %d, lost %d in all)",
            Clock(frame), S.waves, (frame - S.lastGo) / 30, S.waveLost, S.waveN, 100 * S.seen0, 100 * M.View(frame, 60), S.known0, D.EI.Count(), S.made, S.lost))
    end
end

return M
