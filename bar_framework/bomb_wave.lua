-- bar_framework/bomb_wave.lua  (unit_runtime BOMB_WAVE; nil = off)
-- T2 bombers (Hailstorms) as one carpet (user 2026-12-23: "Bombing runs want to carpet bomb as much as they can ... come in from a side with the least aa, and that goes over the
-- least bp. You want to target energy, and spread the bombers out ... Bombers come in as a rectangle and task just enough bombers to each target"; questions #135, #148).
--   TARGETS  known enemy buildings, energy counted ENERGY_W x; each gets health / DMG bombers (x SPARE), the most worth per bomber first
--            small ones (SMALL_HP: one bomb kills it, winds and mexes) count by cells of CELL, at most CELL_N of them, one bomber a cell (user: "1 bomber can kill ~6 wind/mex in
--            1 pass"); alone they are under SEEN_MIN, so game c2 never saw the winds and bombed a lab
--   PLAY     T1 bombers (user 2026-12-24: "For the bombing play I think t1 bombers are better than t2 ones ... At least early"): 2.7 Whirlwinds for the price of one Hailstorm, and a
--            wind / mex cell takes one bomber of either.  Only those the play makes (mb.playBomb: its pad); the lone early bombers stay bomb_pair's.  Damage a pass from the weapon
--   MEX_W    mexes count this many times their metal, as ENERGY_W for energy (user: "you are just trying to kill mexs and wind mostly")
--   FIGHTERS what the enemy's known fighters are worth over ours, in bombers' health lost (FIG_HP per FIG_M metal): not flown into, however long they waited (c2: 13 of 13 lost)
--   SIDE     of 24 flight directions the one with the least AA on the lane and on the way to its start (bomb_pair's AA map and route), then the least build power under it
--   FORM     every bomber to its slot on a line RUN before the first target, beside its own target's lane; off when 80% are there, FORM_S after the first at the latest
--   PASS     all in one direction (bomb_micro, no stop: the bombs should spread), then out; loaded again they form up for the next pass from where they are
--   GO       nothing joined for JOIN_S, MIN of them, and the AA on the lane is expected to do under LOSS of their health (after WAIT_S without a pass: whatever it is)
-- NEXT     (user 2026-12-24, #205: "you just have to keep flying over the base and bomb what ever is in a short turning distance"; until then a bomber flew on 1100 after its drop and LANDED there,
--            inside their base, until the last one was done) every bomber picks its next target the moment it has dropped (bomb_next.lua) and flies until it is dead or nothing is left to bomb
-- FIGS     (same message: "bring all of the figs") every finished fighter but KEEP, whoever has it, is the wave's from the launch: the same way in, AHEAD of the line, then FIGHT ahead of
--            the bombers over the base.  The wave's snapshots of 2026-12-24 had 0 fighters within 1500 of the bombers in 6 games of 6, with up to 22 alive
-- EYES     (same: "you want a scout to be able to pick the best targets") N air scouts with it: over the targets when it starts its run, then round them, so NEXT picks from what is seen
-- WAY_S    the time to form up is the length of its own way + this (FLY_S alone sent waves off with 0 of 30 in line: the quiet way round takes longer than 60 s)
-- M.At() = where the wave is, for the fighters (fighter_screen).  O(targets log targets + 24 x AA) per wave.  [BW] rows.
local M = {}
M.CFG = { UNITS = { corhurc = true, armpnix = true }, PLAY = { corshad = true, armthund = true }, MEX_W = 2.5, MIN = 4, AGAIN = 3, JOIN_S = 8, DMG = 900, SPARE = 1.2, ENERGY_W = 2.5, RUN = 2400, FORM_S = 12, SLOT_R = 450, LOSS = 0.6,
          WAIT_S = 60, SEEN_MIN = 200, SMALL_HP = 333, CELL = 200, CELL_N = 6, FIG_M = 145, FIG_HP = 1000, FIGHTERS = { "corveng", "corvamp", "armfig", "armhawk" }, OUT = 1500, BP_K = 0.05, GAP = 60, FLY_S = 60, WAY_S = false, NEXT = false,
          FIGS = false,      -- { KEEP = 0, AHEAD = 500, SHORT = 1.2, MAX = 20 }: no wave while the known enemy fighters are worth over SHORT x ours; up to MAX ordered to get there
          EYES = false }     -- { N = 2, UNIT = "corfink" }
local C, D, BM, OPP, NX
local Kind
local men, n, S = {}, 0, { st = "idle", joinF = -1e9, tryF = -1e9 }
local sqrt, max, min, floor = math.sqrt, math.max, math.min, math.floor
local spPos = Spring.GetUnitPosition
local function Clock(f) return string.format("%d:%02d", floor(f / 1800), floor(f / 30) % 60) end
local function Log(f, fmt, ...) Spring.Echo("[BW] " .. Clock(f) .. " " .. string.format(fmt, ...)) end
local function Move(u, x, z, q) Spring.GiveOrderToUnit(u, 10, { x, Spring.GetGroundHeight(x, z) or 0, z }, q and { "shift" } or {}) end

function M.Init(o)
    C, D = {}, o
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    BM = VFS.Include("LuaUI/Widgets/bar_framework/bomb_micro.lua").New{}
    NX = C.NEXT and VFS.Include("LuaUI/Widgets/bar_framework/bomb_next.lua").New{ EI = o.EI, AA = o.BP.AA, Kind = function(id) return Kind(id) end, cfg = C.NEXT } or nil
    OPP = C.OPP and VFS.Include("LuaUI/Widgets/bar_framework/bomb_opp.lua").New{ EI = o.EI, cfg = C.OPP } or nil      -- (OPP option: bombs on the way to its line and home)
end
-- what one pass of a bomber drops (T2: DMG, as tuned)
local passDmg = {}
local function PassDmg(d)
    if C.UNITS[d.name] then return C.DMG end
    if not passDmg[d.name] then
        local wd = WeaponDefs and d.weapons and d.weapons[1] and WeaponDefs[d.weapons[1].weaponDef]
        local one = wd and wd.damages and wd.damages[0] or 100
        passDmg[d.name] = max(100, one * max(1, wd and wd.salvoSize or 5) * max(1, wd and wd.projectiles or 1))
        Log(Spring.GetGameFrame(), "a %s drops %.0f a pass", d.name, passDmg[d.name])
    end
    return passDmg[d.name]
end
local function OfPlay(uid, d)
    local p = C.PLAY[d.name] and D.WG and D.WG.MetalBot and D.WG.MetalBot.playBomb
    local x, _, z = spPos(uid)
    return p and x and p.unit == d.name and (x - p.x) ^ 2 + (z - p.z) ^ 2 <= 200 * 200 or false
end
function M.Take(uid, defID)
    local d = UnitDefs[defID]
    if not (C and d and (C.UNITS[d.name] or OfPlay(uid, d))) then return false end
    men[uid] = { hp = d.health or 1500, dmg = PassDmg(d) }
    n, S.joinF = n + 1, Spring.GetGameFrame()
    D.ARMY.Reserve(uid, "BOMB_WAVE")
    BM:Hold(uid)
    return true
end
function M.Lost(uid)
    if not men[uid] then return end
    men[uid], n = nil, n - 1
    BM:Drop(uid)
    D.ARMY.Unreserve(uid)
end
function M.Count() return n end
function M.At()
    if S.st == "idle" then return end
    local x, z, k = 0, 0, 0
    for u, m in pairs(men) do local a, _, b = spPos(u); if a and (m.fly or not NX) then x, z, k = x + a, z + b, k + 1 end end
    if k > 0 then return x / k + S.hx * 500, z / k + S.hz * 500 end
end

local kind = {}
function Kind(id)                                    -- { health, worth, energy? }
    local k = kind[id]
    if not k then
        local d = UnitDefs[id] or {}
        local wind = d.windGenerator or 0
        local e = (d.energyMake or 0) >= 15 or wind > 0 or tonumber((d.customParams or {}).solar or 0) ~= 0 or (d.customParams or {}).energyconv_capacity ~= nil
        k = { hp = d.health or 1000, w = (d.metalCost or 0) * (e and C.ENERGY_W or (d.extractsMetal or 0) > 0 and C.MEX_W or 1), e = e }
        kind[id] = k
    end
    return k
end
-- what the bot knows it could bomb: metal worth of the energy buildings (the play chooser asks this)
function M.EnergyKnown()
    local v = 0
    for _, r in ipairs(D and D.EI.EcoRecords() or {}) do if not r.c.mobile and Kind(r.defID).e then v = v + (r.c.value or 0) end end
    return v
end

-- the enemy's fighters over ours, as bombers' health they would take
local function Fighters()
    local mb = D.WG and D.WG.MetalBot
    local foe, ours = mb and mb.enemyModel and mb.enemyModel.fighters or 0, 0
    if foe <= 0 then return 0, 0, 0 end
    for _, u in ipairs(C.FIGHTERS) do
        local d = UnitDefNames[u]
        if d then ours = ours + #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), d.id) or {}) * (d.metalCost or 0) end
    end
    return max(0, foe - ours) / C.FIG_M * C.FIG_HP, foe, ours
end

local function Plan(frame, list)
    local tg, cells = {}, {}
    local dmg1 = 0                                         -- (a pass of the mean bomber here)
    for _, u in ipairs(list) do dmg1 = dmg1 + (men[u].dmg or C.DMG) / #list end
    for _, r in ipairs(D.EI.EcoRecords()) do
        if not r.c.mobile then
            local k = Kind(r.defID)
            if k.hp <= C.SMALL_HP then
                local key = floor(r.x / C.CELL) * 1000 + floor(r.z / C.CELL)
                local c = cells[key]
                if not c then c = { x = 0, z = 0, w = 0, n = 0, id = r.uid }; cells[key] = c end
                if c.n < C.CELL_N then c.x, c.z, c.w, c.n, c.e, c.id = c.x + r.x, c.z + r.z, c.w + k.w, c.n + 1, c.e or k.e, min(c.id, r.uid) end
            elseif k.w >= C.SEEN_MIN then
                local need = math.ceil(k.hp * C.SPARE / dmg1)
                tg[#tg + 1] = { x = r.x, z = r.z, need = need, s = k.w / need, id = r.uid, e = k.e, w = k.w }
            end
        end
    end
    for _, c in pairs(cells) do
        if c.w >= C.SEEN_MIN then tg[#tg + 1] = { x = c.x / c.n, z = c.z / c.n, need = 1, s = c.w, id = c.id, e = c.e, w = c.w } end
    end
    if #tg == 0 then return nil, "no target known" end
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    for _, t in ipairs(tg) do t.s = t.s * W.Pull(t.x, t.z, "air", "bombwave") end      -- (WAR: where the ground goes in)
    table.sort(tg, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.id < b.id end)
    -- one carpet: the targets within reach of the best one, until the bombers are given out
    local pick, left, cx, cz, w = {}, #list, 0, 0, 0
    for _, t in ipairs(tg) do
        if left <= 0 then break end
        if (not pick[1] or (t.x - pick[1].x) ^ 2 + (t.z - pick[1].z) ^ 2 < 2200 * 2200) and (t.need <= left or not pick[1]) then
            t.n = min(t.need, left)
            left = left - t.n
            pick[#pick + 1], cx, cz, w = t, cx + t.x * t.n, cz + t.z * t.n, w + t.w
        end
    end
    for i = 1, left do local t = pick[(i - 1) % #pick + 1]; t.n = t.n + 1 end
    cx, cz = cx / #list, cz / #list
    local aa = D.BP.AA(frame)
    local sx, _, sz = spPos(list[1])
    local to = D.BP.Routes(aa, sx, sz)
    local bps = {}
    for _, r in ipairs(D.EI.EcoRecords()) do if (r.c.bp or 0) > 0 then bps[#bps + 1] = r end end
    local best
    for k = 0, 23 do
        local a = k * math.pi / 12
        local hx, hz = math.cos(a), math.sin(a)
        local lo, hi, near = 1e9, -1e9, 1e9
        for _, t in ipairs(pick) do
            local l, q = (t.x - cx) * hx + (t.z - cz) * hz, -(t.x - cx) * hz + (t.z - cz) * hx
            near, lo, hi = min(near, l), min(lo, q), max(hi, q)
        end
        local fx, fz = cx + hx * (near - C.RUN), cz + hz * (near - C.RUN)
        if fx > 150 and fz > 150 and fx < Game.mapSizeX - 150 and fz < Game.mapSizeZ - 150 then
            local dmg = to(fx, fz)
            for i = 1, #aa do                                -- how long the lane's middle is in its range
                local A = aa[i]
                local l, q = (A.x - fx) * hx + (A.z - fz) * hz, -(A.x - fx) * hz + (A.z - fz) * hx
                q = q < lo and lo - q or q > hi and q - hi or 0
                if q * q < A.r2 then
                    local c = sqrt(A.r2 - q * q)
                    dmg = dmg + max(0, min(C.RUN - near + C.OUT, l + c) - max(0, l - c)) / 248 * A.dps
                end
            end
            local bp = 0
            for _, r in ipairs(bps) do
                local l, q = (r.x - fx) * hx + (r.z - fz) * hz, -(r.x - fx) * hz + (r.z - fz) * hx
                if l > 0 and l < C.RUN and q > lo - 300 and q < hi + 300 then bp = bp + (r.c.bp or 0) end
            end
            local s = dmg + C.BP_K * bp + 0.02 * sqrt((fx - sx) ^ 2 + (fz - sz) ^ 2)
            if not best or s < best.s then best = { s = s, hx = hx, hz = hz, near = near, dmg = dmg, bp = bp, fx = fx, fz = fz } end
        end
    end
    if not best then return nil, "no lane fits the map" end
    local _, way = to(best.fx, best.fz, true)
    best.pick, best.cx, best.cz, best.way, best.w = pick, cx, cz, way or {}, w
    return best
end

-- FIGS / EYES: once a second while a wave is out; given back when it is over
local figs, eyes = {}, {}
local function Give(t, role) for u in pairs(t) do if D.ARMY.Reserved(u) == role then D.ARMY.Unreserve(u) end; if D.ARMY.RoleOf(u) == role then D.ARMY.Release(u) end; t[u] = nil end end
local function Finished(name)
    local d, out = UnitDefNames[name], {}
    for _, u in ipairs(d and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), d.id) or {}) do if not Spring.GetUnitIsBeingBuilt(u) then out[#out + 1] = u end end
    table.sort(out)
    return out
end
local function Send(u, role, cmd, x, z, frame)
    x, z = max(100, min(Game.mapSizeX - 100, x)), max(100, min(Game.mapSizeZ - 100, z))
    D.ARMY.Reserve(u, role)
    D.ARMY.Claim(D.ARMY.PRIO.RAID, u, { role = role, cmd = cmd, x = x, z = z, eps = 150, route = false }, frame)
end
-- on the way in: the next point of the wave's way, by the unit's own progress; then its place
local function Along(t, u, px, pz)
    local x, _, z = spPos(u)
    if not x then return px, pz end
    local i = t[u] or 1
    while S.way and S.way[i] and (S.way[i].x - x) ^ 2 + (S.way[i].z - z) ^ 2 < 500 * 500 do i = i + 1 end
    t[u] = i
    local p = S.way and S.way[i]
    if p then return p.x, p.z end
    return px, pz
end
local Cover
local function Company(frame)
    if C.EYES then
        local E, k = C.EYES, 0
        for u in pairs(eyes) do if Spring.GetUnitDefID(u) then k = k + 1 else eyes[u] = nil end end
        for _, u in ipairs(Finished(E.UNIT or "corfink")) do
            if k >= (E.N or 2) then break end
            if not eyes[u] and not D.ARMY.Reserved(u) then eyes[u] = 1; k = k + 1 end
        end
        local i = 0
        for u in pairs(eyes) do
            i = i + 1
            local x, z
            if S.st == "form" then x, z = Along(eyes, u, S.fx, S.fz)
            else local a = frame / 30 / 5 + i * math.pi; x, z = S.cx + math.cos(a) * 900, S.cz + math.sin(a) * 900 end
            Send(u, "BOMB_EYES", 10, x, z, frame)
        end
    end
    if C.FIGS then
        local all = {}
        for _, name in ipairs(C.FIGHTERS) do for _, u in ipairs(Finished(name)) do all[#all + 1] = u end end
        if C.FIGS.COVER and Cover(frame, all) then return end
        local mx, mz = M.At()
        local nF, near = 0, 0
        for i, u in ipairs(all) do
            local r = D.ARMY.Reserved(u)
            if (figs[u] or i > (C.FIGS.KEEP or 0)) and (r == nil or r == "BOMB_FIGS") then
                figs[u] = figs[u] or 1
                nF = nF + 1
                local q = ((nF - 1) % 7 - 3) * 160
                if S.st == "form" then
                    local x, z = Along(figs, u, S.fx + S.hx * (C.FIGS.AHEAD or 500) - S.hz * q, S.fz + S.hz * (C.FIGS.AHEAD or 500) + S.hx * q)
                    Send(u, "BOMB_FIGS", 10, x, z, frame)
                elseif mx then Send(u, "BOMB_FIGS", 16, mx - S.hz * q, mz + S.hx * q, frame) end
                local x, _, z = spPos(u)
                if mx and x and (x - mx) ^ 2 + (z - mz) ^ 2 < 1500 * 1500 then near = near + 1 end
            end
        end
        if frame - (S.figLogF or -1e9) >= 450 then S.figLogF = frame; Log(frame, "%s: %d of %d fighters with it, %d within 1500 of the bombers", S.st, nF, #all, near) end
    end
end

-- FIGS.COVER (user 2026-12-24: "Figs move faster than bombers so if you send them on the same path they will go ahead ... You want to move the figs on top of or around the bombers"; fr1: 1-3 of 17 fighters
-- near the bombers until the line, 12 of 30 bombers lost there): each fighter flies on a bomber of its own, LEAD_S seconds ahead of where that one is, SIDE beside it.  Enemy aircraft in sight within MEET of
-- the bombers: as many fighters as MEET_K x those, the nearest first, go at them; next second they are back.
function Cover(frame, all)
    local F, bs, fs = C.FIGS, {}, {}
    for u, m in pairs(men) do
        if m.fly then local x, _, z = spPos(u); if x then local vx, _, vz = Spring.GetUnitVelocity(u); bs[#bs + 1] = { u = u, x = x, z = z, vx = (vx or 0) * 30, vz = (vz or 0) * 30 } end end
    end
    if #bs == 0 then return false end
    table.sort(bs, function(p, q) return p.u < q.u end)
    for i, u in ipairs(all) do
        local r = D.ARMY.Reserved(u)
        if (figs[u] or i > (F.KEEP or 0)) and (r == nil or r == "BOMB_FIGS") then
            local x, _, z = spPos(u)
            if x then figs[u] = figs[u] or 1; fs[#fs + 1] = { u = u, x = x, z = z } end
        end
    end
    local cx, cz = 0, 0
    for _, b in ipairs(bs) do cx, cz = cx + b.x / #bs, cz + b.z / #bs end
    local foes = {}
    for _, e in ipairs(Spring.GetUnitsInCylinder(cx, cz, F.MEET or 1200, Spring.ENEMY_UNITS or -4) or {}) do
        local ud = UnitDefs[Spring.GetUnitDefID(e) or -1]
        if ud and ud.canFly and #(ud.weapons or {}) > 0 then local x, _, z = spPos(e); if x then foes[#foes + 1] = { x = x, z = z } end end
    end
    local busy, want = {}, math.min(#fs, math.ceil(#foes * (F.MEET_K or 1.5)))
    for k = 1, want do
        local e, best, bd = foes[(k - 1) % #foes + 1], nil, nil
        for _, f in ipairs(fs) do if not busy[f.u] then local d = (f.x - e.x) ^ 2 + (f.z - e.z) ^ 2; if not bd or d < bd then best, bd = f, d end end end
        busy[best.u] = true
        Send(best.u, "BOMB_FIGS", 16, e.x, e.z, frame)
    end
    local k, near = 0, 0
    for _, f in ipairs(fs) do
        local b = bs[k % #bs + 1]
        if not busy[f.u] then
            local a = k * 2.4                                                    -- (the second round of fighters stands on another side of the same bomber)
            Send(f.u, "BOMB_FIGS", 10, b.x + b.vx * (F.LEAD_S or 1.5) + math.cos(a) * (F.SIDE or 120), b.z + b.vz * (F.LEAD_S or 1.5) + math.sin(a) * (F.SIDE or 120), frame)
        end
        k = k + 1
    end
    if frame - (S.figLogF or -1e9) >= 300 then
        S.figLogF = frame
        for _, b in ipairs(bs) do for _, f in ipairs(fs) do if (f.x - b.x) ^ 2 + (f.z - b.z) ^ 2 < 600 * 600 then near = near + 1; break end end end
        Log(frame, "%s: %d of %d bombers have a fighter within 600, %d fighters with them, %d enemy aircraft in sight near", S.st, near, #bs, #fs, #foes)
    end
    return true
end

function M.Step(frame)
    if not C or n == 0 then
        if S.st ~= "idle" then Log(frame, "wave %d is over: none left, %d drops", S.waves or 0, S.drops or 0) end
        S.st = "idle"
        if next(figs) then Give(figs, "BOMB_FIGS") end
        if next(eyes) then Give(eyes, "BOMB_EYES") end
        return
    end
    if C.EYES and frame % 60 == 0 and WG and WG.LabOrders then                      -- (asked for as soon as there is a wave to be; it does not wait for them)
        local short = n >= C.MIN and (C.EYES.N or 2) - #Finished(C.EYES.UNIT or "corfink") or 0
        if short > 0 then WG.LabOrders.Request("bombeyes", { picks = { C.EYES.UNIT or "corfink" }, n = short, tier = "high", budget = false, require = false }) else WG.LabOrders.Drop("bombeyes") end
    end
    if frame % 30 == 0 then
        if S.st ~= "idle" then Company(frame) else
            if next(figs) then Give(figs, "BOMB_FIGS") end
            if next(eyes) then Give(eyes, "BOMB_EYES") end
        end
    end
    BM:Step(frame)
    if NX and S.st == "pass" then
        for u, m in pairs(men) do
            if m.fly and not BM:Busy(u) then                                     -- it has dropped: the next one, at once
                m.k = (m.k or 0) + 1
                if m.k > 1 then S.drops = (S.drops or 0) + 1 end
                local t = NX:Pick(u, frame, m.dmg)
                if t then BM:Go(u, t.x, t.z) else m.fly = nil; local hx, hz = D.MM.Home(); Move(u, hx, hz) end
            end
        end
    end
    if OPP and frame % 2 == 0 then
        for u, m in pairs(men) do
            if S.st == "form" and m.x then
                local x, _, z = spPos(u)
                if x then OPP:Step(u, frame, sqrt((m.x - x) ^ 2 + (m.z - z) ^ 2) + C.RUN, function() if S.st == "form" and m.x then Move(u, m.x, m.z) end end) end
            elseif S.st == "idle" and S.overF and frame - S.overF < 40 * 30 then              -- (on the way home, loaded again)
                OPP:Step(u, frame, 1e9, function() if S.st == "idle" then local hx, hz = D.MM.Home(); Move(u, hx, hz) end end)
            end
        end
    end
    if frame % 15 ~= 0 then return end
    local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)
    if S.st ~= "idle" and W.On() and M.At then                               -- WAR: the wave, where it is and what it bombs
        local x, z = M.At()
        if x then W.Post("bombwave", { owner = "bomb_wave", domain = "air", strike = true, phase = S.st == "pass" and "fight" or "go", x = x, z = z, tx = S.cx, tz = S.cz, value = 130 * n, speed = 215 }, frame) end
    end
    local list, hp, loaded = {}, 0, 0
    for u, m in pairs(men) do
        if frame % 60 == 0 then BM:Hold(u, frame) end
        if not Spring.GetUnitIsBeingBuilt(u) then
            list[#list + 1] = u
            hp = hp + (Spring.GetUnitHealth(u) or 0)
            if (Spring.GetUnitWeaponState and Spring.GetUnitWeaponState(u, 1, "reloadState") or 0) <= frame + 60 then loaded = loaded + 1 end
        end
    end
    table.sort(list)
    if S.st == "idle" then
        if frame - S.joinF < C.JOIN_S * 30 or #list < (S.waves and C.AGAIN or C.MIN) or loaded < 0.9 * #list or frame - S.tryF < 90 or not D.MM.Ready() then return end
        S.tryF, S.wantF = frame, S.wantF or frame
        local P, why = Plan(frame, list)
        local fig, foe, ours = Fighters()
        if C.FIGS then                                                       -- (bw1n: 18 bombers and 7 fighters into theirs, none got to its line)
            local k, unit = C.FIGS.SHORT or 1.2, UnitDefNames[C.FIGHTERS[1]]
            local short = unit and math.ceil((foe / k - ours) / max(1, unit.metalCost or 100)) or 0
            local LO = WG and WG.LabOrders
            if LO then if short > 0 then LO.Request("bombfigs", { picks = { unit.name }, n = min(short, C.FIGS.MAX or 20), tier = "urgent", over_cons = true, budget = false, require = false }) else LO.Drop("bombfigs") end end
            if P and foe > k * ours then P, why = nil, string.format("%.0f of enemy fighters known, ours %.0f", foe, ours) end
        end
        if P and fig > C.LOSS * hp then P, why = nil, string.format("%.0f of enemy fighters known, ours %.0f", foe, ours) end
        if not P or P.dmg > C.LOSS * hp and frame - S.wantF < C.WAIT_S * 30 then
            if frame - (S.whyF or -1e9) >= 600 then S.whyF = frame; Log(frame, "%d bombers wait: %s", #list, why or string.format("the best lane costs %.0f of their %.0f health", P.dmg, hp)) end
            return
        end
        S.wantF = nil
        S.st, S.t0, S.launchF, S.hx, S.hz, S.firstF = "form", frame, frame, P.hx, P.hz, nil
        S.waves, S.n0, S.drops = (S.waves or 0) + 1, #list, 0
        S.way, S.cx, S.cz = P.way, P.cx, P.cz
        S.fx, S.fz = P.cx + P.hx * (P.near - C.RUN), P.cz + P.hz * (P.near - C.RUN)
        S.flyF = C.FLY_S * 30
        if C.WAY_S then
            local x, _, z = spPos(list[1])
            local len = 0
            for _, p in ipairs(P.way) do len = len + sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2); x, z = p.x, p.z end
            len = len + sqrt((S.fx - x) ^ 2 + (S.fz - z) ^ 2)
            S.flyF = max(S.flyF, floor((len / 215 + C.WAY_S) * 30))                       -- (Whirlwind 234 elmos a second)
        end
        for _, u in ipairs(list) do men[u].fly, men[u].k = true, 0 end
        -- slots: beside its own target's lane, GAP apart; each takes the next bomber
        local k, txt = 0, {}
        for _, t in ipairs(P.pick) do
            txt[#txt + 1] = string.format("%d on %s", t.n, (UnitDefs[(D.EI.Records()[t.id] or {}).defID or -1] or {}).name or "?")
            for i = 1, t.n do
                k = k + 1
                local m = men[list[k]]
                local o = (i - (t.n + 1) / 2)
                local row = o * C.GAP
                local q = -(t.x - P.cx) * P.hz + (t.z - P.cz) * P.hx + row
                m.x = P.cx + P.hx * (P.near - C.RUN) - P.hz * q
                m.z = P.cz + P.hz * (P.near - C.RUN) + P.hx * q
                m.x, m.z = max(100, min(Game.mapSizeX - 100, m.x)), max(100, min(Game.mapSizeZ - 100, m.z))
                local o2 = max(-40, min(40, row))              -- (the lanes close up on the target: the footprint is ~80 wide)
                m.tx, m.tz = t.x - P.hz * o2, t.z + P.hx * o2
                for j, p in ipairs(P.way) do Move(list[k], p.x, p.z, j > 1) end
                Move(list[k], m.x, m.z, #P.way > 0)
            end
        end
        Log(frame, "wave %d: %d bombers at %d targets worth %.0f (%s), direction (%.1f, %.1f), AA on the way %.0f of %.0f health, %.0f build power under it", S.waves, #list, #P.pick, P.w,
            table.concat(txt, ", ", 1, min(8, #txt)), P.hx, P.hz, P.dmg, hp, P.bp)
    elseif S.st == "form" then
        local there, nl = 0, 0
        for _, u in ipairs(list) do
            if men[u].x then nl = nl + 1 end                                     -- (those built since then stay home: they have no slot)
            local m, x, _, z = men[u], spPos(u)
            if m.x and x and (x - m.x) ^ 2 + (z - m.z) ^ 2 < C.SLOT_R ^ 2 then there = there + 1 end
        end
        if there > 0 then S.firstF = S.firstF or frame end
        if there >= 0.8 * nl or S.firstF and frame - S.firstF >= C.FORM_S * 30 or frame - S.t0 > S.flyF then
            S.st, S.t0 = "pass", frame
            for _, u in ipairs(list) do local m = men[u]; if OPP then OPP:Forget(u) end; if m.tx then BM:Go(u, m.tx, m.tz, { hx = S.hx, hz = S.hz }); m.k = 1; if NX then NX:Claim(m.tx, m.tz, frame) end end end
            if nl == 0 then Log(frame, "wave %d: all %d lost on the way to its line", S.waves, S.n0) end
            Log(frame, "off: %d of %d in line (%d set out) after %.0f s", there, nl, S.n0 or 0, (frame - (S.launchF or frame)) / 30)
        end
    elseif S.st == "pass" then
        local busy = false
        for _, u in ipairs(list) do if BM:Busy(u) or NX and men[u].fly then busy = true end end
        if not busy or not NX and frame - S.t0 > C.FLY_S * 30 then
            local hx, hz = D.MM.Home()
            for _, u in ipairs(list) do BM:Drop(u); men[u].x, men[u].tx, men[u].fly = nil, nil, nil; Move(u, hx, hz) end
            Log(frame, "wave %d is over: %d of %d left, %d drops", S.waves, #list, S.n0, S.drops)
            S.st, S.overF = "idle", frame
        end
    end
end

return M
