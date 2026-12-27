-- combat_arena/stun.lua -- how many Shurikens stun a ground group?  (`combat_arena.py run --set stun`; study 2026-12-22_shuriken_stun)
-- combat_arena.py inlines this file into referee.lua as `local STUN = (function() <this file> end)()`: it sees Info, Gy, Give, GiveGrid, Alive, Say.
--
-- Side a = n Shurikens (corbw).  Side b = a raid: it MOVEs at a point DEST behind side a, firing on the way (sc.foe_ctl "fight" = FIGHT); units faster
-- than its AA wait for the AA (PACE) while an AA unit is awake.  The fight ends SC.hold_s after the first EMP hit / loss.
-- Side a's control (sc.ctl.a):
--   "fight"   plain FIGHT at the raid's middle, every 3 s
--   "bot"     the bot's own rule: defence/air_micro.lua AssignStuns, with area_defence's options (AA first, a keeper on each stunned unit), every 15 frames
--   "wing"    the bot's Shuriken force since 2026-12-22 (defence/stun_wing.lua through the real army_broker): waits until there are enough, forms a line, goes in
--             cfg.scatter (any control): the Shurikens start in 5 clumps spread this far instead of one block
--   "wave"    the user's rule (2026-12-22): "stune aa first then units and only come back to stuned units when everything is stuned".  Shots are counted:
--             a target gets the Shurikens its missing EMP needs, and each leaves for the next target the moment its own is stunned.
--             cfg.aa_over: Shurikens per AA unit as a multiple of what it needs (99 = everyone on the AA until it is stunned)
--             cfg.aa_keep: s of stun left at which an AA unit is hit again before the units still moving (0 = the user's rule to the letter)
--             cfg.stand: > 0 = a Shuriken nearer than this to an awake short-range enemy (range < 220) backs off between shots
--             cfg.fan: > 0 = fly in as a line abreast, this far apart, until 620 from the raid
--             cfg.flee: the pack leaves when under this share of it is alive (0 = never)
--
-- SWING (2026-12-26, #304, user: "a 2.5k vs 5k ground position can very quickly be turned into a ground win"): side a has ground units too (--units 'corgator:8+corraid:4').  Both
-- grounds FIGHT at each other's middle, AA trucks 220 behind their tanks; the Shurikens start 800 behind ours and go in when the grounds are cfg.gap (700) apart.
-- Ends when one ground army is dead.  Row: ga0 / ga1 / gb0 / gb1 = metal of ours / theirs at the start / end, sh1 = Shurikens left.
local M = {}
local AA_RANGE = 500                       -- a ground unit that shoots air from further than this is AA
local PACE = 200
local EMP = 600                            -- corbw's shot (read from the weapon at the first Start)
local STUN_S, DECLINE = 7, 40
local CMD_ATTACK, CMD_MOVE, CMD_FIGHT = CMD.ATTACK, CMD.MOVE, CMD.FIGHT

local function Foe(u)                      -- emp, max health, stunned, seconds of stun left
    local _, mhp, emp = Spring.GetUnitHealth(u.uid)
    mhp, emp = mhp or 1, emp or 0
    local st = (Spring.GetUnitIsStunned(u.uid) and true) or emp >= mhp
    return emp, mhp, st, st and max(0, (emp / mhp - 1) * DECLINE) or 0
end

-- one Shuriken onto one target.  An ATTACK on a unit the team does not see is dropped by the engine (the Shuriken then stands idle), and it sees only 430:
-- MOVE at it until SEE, then ATTACK, sent again when the queue is empty
local SEE, FAN_IN = 400, 620
local function Go(S, f, uid, tid)
    local x, _, z = Spring.GetUnitPosition(uid)
    local tx, _, tz = Spring.GetUnitPosition(tid)
    if not (x and tx) then return end
    local far = (x - tx) ^ 2 + (z - tz) ^ 2 > SEE * SEE
    local o = S.ord[uid]
    if far then
        local L = S.lane and S.lane[uid]                            -- (cfg.fan: line abreast -- its own lane until FAN_IN from the target)
        if L and math.abs(x - tx) > FAN_IN then tz = S.bz + L; tx = tx + (x > tx and 1 or -1) * (FAN_IN - 60) end
        if o and o.far and o.t == tid and f - o.f < 15 then return end
        Spring.GiveOrderToUnit(uid, CMD_MOVE, { tx, Gy(tx, tz), tz }, {})
    else
        if o and not o.far and o.t == tid and (f - o.f < 9 or (Spring.GetUnitCommandCount(uid) or 1) > 0) then return end
        Spring.GiveOrderToUnit(uid, CMD_ATTACK, { tid }, {})
    end
    S.nOrd = (S.nOrd or 0) + 1
    S.ord[uid] = { t = tid, far = far, f = f }
end

function M.Spawn(c, sc, ca, cb)
    local dir = sc.west and 1 or -1        -- side b drives toward -dir
    c.ax, c.bx = c.cx - dir * 500, c.cx + dir * 1700
    local gnd, shu = {}, {}
    for name, n in pairs(ca) do if name == "corbw" then shu[name] = n else gnd[name] = n end end
    if next(gnd) then
        local tk, aa = {}, {}
        for name, n in pairs(cb) do local s = Info(UnitDefNames[name].id); if s.dps_a > 0 and s.range_a > AA_RANGE then aa[name] = n else tk[name] = n end end
        c.ax, c.bx = c.cx - dir * 700, c.cx + dir * 700
        GiveGrid(gnd, 0, c.ax, c.cz, -dir, 90, 8); GiveGrid(tk, 1, c.bx, c.cz, dir, 90, 8)
        if next(aa) then GiveGrid(aa, 1, c.bx + dir * 380, c.cz, dir, 130, 6) end
        if next(shu) then GiveGrid(shu, 0, c.ax - dir * 800, c.cz, -dir, 70, 10) end
        return
    end
    local ctl = (sc.ctl or {}).a
    local scat = type(ctl) == "table" and ctl.cfg and ctl.cfg.scatter
    if scat then
        for name, n in pairs(ca) do
            for i = 1, 5 do
                local k = floor(n / 5) + (i <= n % 5 and 1 or 0)
                if k > 0 then GiveGrid({ [name] = k }, 0, c.ax - dir * scat * ({ 0, 0.5, 1, 0.3, 0.8 })[i], c.cz + scat * ({ 0, 0.8, -0.3, -0.9, 0.4 })[i], -dir, 70, 5) end
            end
        end
    else GiveGrid(ca, 0, c.ax, c.cz, -dir, 70, 10) end
    for name, n in pairs(cb) do
        local s = Info(UnitDefNames[name].id)
        Give(name, n, 1, c.bx + ((s.dps_a > 0 and s.range_a > AA_RANGE) and dir * 120 or 0), c.cz)
    end
end

function M.Start(c, f)
    local S = { t0 = f, dir = c.sc.west and 1 or -1, ctl = (c.sc.ctl or {}).a or "wave", series = {}, tgt = {}, ord = {}, dN = 0, dSum = 0, hitDrop = 0,
                emps = 0, over = 0, hold = 0, best = 0 }
    S.cfg = type(S.ctl) == "table" and S.ctl.cfg or {}
    S.name = type(S.ctl) == "table" and S.ctl.name or S.ctl
    S.dest = c.cx - S.dir * 2100
    c.stun = S
    for _, r in ipairs(c.units.a) do
        Spring.GiveOrderToUnit(r.uid, CMD.IDLEMODE, { 0 }, {})
        local wd = UnitDefs[r.def].weapons[1] and WeaponDefs[UnitDefs[r.def].weapons[1].weaponDef]
        if wd and not M.said then
            M.said = true
            Say("STUN facts: range %s reload %s para %s time %s decline %s", tostring(wd.range), tostring(wd.reload), tostring(wd.damages and wd.damages[0]),
                tostring(wd.damages and wd.damages.paralyzeDamageTime), tostring(Game.paralyzeDeclineRate))
        end
    end
    if (S.cfg.fan or 0) > 0 then            -- the ones ahead take the outer lanes (the longer way), the ones behind the middle: all arrive together
        local L = {}
        for _, u in ipairs(c.units.a) do local x, _, z = Spring.GetUnitPosition(u.uid); L[#L + 1] = { id = u.uid, k = x * S.dir, z = z } end
        table.sort(L, function(p, q) if math.abs(p.k - q.k) > 10 then return p.k < q.k end return math.abs(p.z - c.cz) < math.abs(q.z - c.cz) end)
        S.lane = {}
        local lo, hi = {}, {}                -- (rows from the back: each row's halves outward from the middle)
        for i, q in ipairs(L) do
            local t = q.z < c.cz and lo or hi
            if #lo >= #L / 2 then t = hi elseif #hi >= #L / 2 then t = lo end
            t[#t + 1] = q; S.lane[q.id] = (t == lo and -1 or 1) * (#t - 0.5) * S.cfg.fan
        end
    end
    for _, r in ipairs(c.units.b) do r.aa = r.s.dps_a > 0 and r.s.range_a > AA_RANGE end
    for _, r in ipairs(c.units.a) do if UnitDefs[r.def].name ~= "corbw" then S.ground = true end end
    if S.ground then S.g0 = { a = M.Metal(Alive(c, "a")), b = M.Metal(Alive(c, "b")) } end
    if S.name == "wing" then
        M.broker = M.broker or VFS.Include("LuaUI/Widgets/bar_framework/army_broker.lua")
        local cfg = {}
        for k, v in pairs(S.cfg) do if k ~= "scatter" then cfg[k] = v end end
        S.sw = VFS.Include("LuaUI/Widgets/bar_framework/defence/stun_wing.lua").New{ ARMY = M.broker, allyID = Spring.GetUnitAllyTeam(c.units.a[1].uid), cfg = cfg,
            UQ = { is_mobile = function(d) return not Info(d).static end, is_dedicated_aa = function(d) local s = Info(d); return s.dps_a > 0 and s.range_a > AA_RANGE end } }
    end
    if S.name == "bot" then
        S.am = VFS.Include("LuaUI/Widgets/bar_framework/defence/air_micro.lua").New{
            ARMY = { PRIO = { RESPOND = 1 }, Claim = function(_, uid, o)
                if o.targetID then
                    S.tgt[uid] = o.targetID; Go(S, S.now, uid, o.targetID)
                else S.tgt[uid] = nil; Spring.GiveOrderToUnit(uid, o.cmd, { o.x, Gy(o.x, o.z), o.z }, {}) end
            end },
            UQ = { is_mobile = function(d) return not Info(d).static end, is_dedicated_aa = function(d) local s = Info(d); return s.dps_a > 0 and s.range_a > AA_RANGE end },
            allyID = Spring.GetUnitAllyTeam(c.units.a[1].uid), base = function() return c.ax, c.cz end,
            groupOf = function() return { x = S.bx or c.bx, z = S.bz or c.cz } end }
    end
end

function M.Metal(list) local v = 0; for _, r in ipairs(list) do local d = UnitDefs[r.def]; if not d.canFly then v = v + (d.metalCost or 0) end end return v end
-- both grounds FIGHT at the middle of the other's tanks, AA trucks stay behind their own; returns the gap between the two middles
local function Grounds(c, S, f, own, foes)
    local function Mid(l) local x, z, n = 0, 0, 0; for _, r in ipairs(l) do if not r.aa then local a, _, b = Spring.GetUnitPosition(r.uid); x, z, n = x + a, z + b, n + 1 end end if n > 0 then return x / n, z / n end end
    local ax, az = Mid(own); local bx, bz = Mid(foes)
    if (f - S.t0) % 30 == 0 then
        for _, q in ipairs({ { own, bx, bz }, { foes, ax, az } }) do
            if q[2] then for _, r in ipairs(q[1]) do
                if r.aa and bx then Spring.GiveOrderToUnit(r.uid, CMD_MOVE, { bx + S.dir * 220, Gy(bx, bz), bz }, {})
                elseif not r.aa then Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { q[2], Gy(q[2], q[3]), q[3] }, {}) end
            end end
        end
    end
    return ax and bx and sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) or 0
end

local function DriveB(c, S, f, foes)
    local ax, n = 0, 0
    for _, r in ipairs(foes) do
        if r.aa and not r.st then local x = Spring.GetUnitPosition(r.uid); ax, n = ax + x, n + 1 end
    end
    for _, r in ipairs(foes) do
        local gx = S.dest
        if n > 0 and not r.aa then
            local lim = ax / n - S.dir * PACE                          -- (dir = +1: they drive toward -x)
            if (lim - gx) * S.dir > 0 then gx = lim end
        end
        if not r.gx or math.abs(gx - r.gx) > 60 then
            r.gx = gx
            r.lz = r.lz or select(3, Spring.GetUnitPosition(r.uid)) or c.cz
            Spring.GiveOrderToUnit(r.uid, c.sc.foe_ctl == "fight" and CMD_FIGHT or CMD_MOVE, { gx, Gy(gx, r.lz), r.lz }, {})
        end
    end
end

-- the user's rule
local function Wave(c, S, f, mine, foes)
    local cfg = S.cfg
    local over, keep, stand = cfg.aa_over or 2, cfg.aa_keep or 0, cfg.stand or 0
    local T, byId = {}, {}
    local allDown = true
    for _, r in ipairs(foes) do
        local t = { r = r, id = r.uid, x = r.x, z = r.z, need = 0, have = {} }
        if not r.st then
            allDown = false
            t.tier = r.aa and 1 or 2
            t.need = max(1, math.ceil((r.mhp - r.emp + 1) / EMP))
            if r.aa then t.cap = math.ceil(t.need * over) else t.cap = t.need end
        elseif r.aa and keep > 0 and r.left < keep then t.tier, t.need, t.cap = 1, 1, 1
        else t.tier, t.need, t.cap = 3, 1, 1 end
        T[#T + 1], byId[r.uid] = t, t
    end
    -- everything is stunned: come back, the unit that wakes first gets the next free Shuriken
    local free = {}
    for _, u in ipairs(mine) do
        local t = byId[S.tgt[u.uid] or -1]
        if t and (t.tier < 3 or allDown) and #t.have < t.cap then t.have[#t.have + 1] = u
        else free[#free + 1] = u end
    end
    local function Take(t, want)
        while #t.have < want and #free > 0 do
            local bi, bd
            for i, u in ipairs(free) do
                local d = (u.x - t.x) ^ 2 + (u.z - t.z) ^ 2
                if not bd or d < bd then bi, bd = i, d end
            end
            t.have[#t.have + 1] = table.remove(free, bi)
        end
    end
    local mx, mz = 0, 0
    for _, u in ipairs(mine) do mx, mz = mx + u.x, mz + u.z end
    mx, mz = mx / #mine, mz / #mine
    table.sort(T, function(p, q)
        if p.tier ~= q.tier then return p.tier < q.tier end
        if p.tier == 3 and math.abs(p.r.left - q.r.left) > 0.1 then return p.r.left < q.r.left end
        local dp, dq = (p.x - mx) ^ 2 + (p.z - mz) ^ 2, (q.x - mx) ^ 2 + (q.z - mz) ^ 2
        if dp ~= dq then return dp < dq end
        return p.id < q.id
    end)
    for _, t in ipairs(T) do if t.tier == 1 then Take(t, t.need) end end
    for _, t in ipairs(T) do if t.tier == 1 then Take(t, t.cap) end end
    for _, t in ipairs(T) do if t.tier == 2 then Take(t, t.need) end end
    if #free > 0 then                                                     -- spare ones: a second look at whoever still moves, else top up the stunned
        if allDown then for _, t in ipairs(T) do Take(t, 1) end end
        local mv = {}
        for _, t in ipairs(T) do if t.tier < 3 then mv[#mv + 1] = t end end
        local k = 0
        while #free > 0 and #mv > 0 do k = k % #mv + 1; Take(mv[k], #mv[k].have + 1) end
    end
    for _, t in ipairs(T) do
        for _, u in ipairs(t.have) do
            local back = false
            if stand > 0 then
                for _, r in ipairs(foes) do
                    if not r.st and r.s.range_a > 0 and r.s.range_a < 215 then
                        local dx, dz = u.x - r.x, u.z - r.z
                        local d2 = dx * dx + dz * dz
                        if d2 < stand * stand then
                            local rf = Spring.GetUnitWeaponState(u.uid, 1, "reloadFrame") or 0
                            if rf > f + 6 then
                                local d = max(1, sqrt(d2)); back = true
                                local gx, gz = r.x + dx / d * (stand + 60), r.z + dz / d * (stand + 60)
                                Spring.GiveOrderToUnit(u.uid, CMD_MOVE, { gx, Gy(gx, gz), gz }, {}); S.tgt[u.uid], S.ord[u.uid] = nil, nil
                            end
                            break
                        end
                    end
                end
            end
            if not back then S.tgt[u.uid] = t.id; Go(S, f, u.uid, t.id) end
        end
    end
    for _, u in ipairs(free) do S.tgt[u.uid] = nil end
end

function M.Step(c, f)
    local S = c.stun
    if (f - S.t0) % 3 ~= 0 then return end
    S.now = f
    local mine, foes = Alive(c, "a"), Alive(c, "b")
    if S.ground then
        local own, air = {}, {}
        for _, r in ipairs(mine) do if UnitDefs[r.def].canFly then air[#air + 1] = r else own[#own + 1] = r end end
        local gap = Grounds(c, S, f, own, foes)
        if gap <= (S.cfg.gap or 700) then S.go = true end
        if not S.go then return end
        mine = air
    end
    if #mine == 0 or #foes == 0 then return end
    local nSt, vSt, v, bx, bz, aaN, aaSt = 0, 0, 0, 0, 0, 0, 0
    for _, r in ipairs(foes) do
        r.emp, r.mhp, r.st, r.left = Foe(r)
        local x, _, z = Spring.GetUnitPosition(r.uid)
        r.x, r.z = x, z
        bx, bz, v = bx + x, bz + z, v + r.s.cost
        if r.st then nSt, vSt = nSt + 1, vSt + r.s.cost end
        if r.aa then aaN = aaN + 1; if r.st then aaSt = aaSt + 1 end end
        if r.emp > 0 and not S.contact then S.contact = f end
    end
    S.bx, S.bz = bx / #foes, bz / #foes
    if #mine < #c.units.a and not S.firstLoss then S.firstLoss = f; S.contact = S.contact or f end
    for _, u in ipairs(mine) do
        local x, _, z = Spring.GetUnitPosition(u.uid); u.x, u.z = x, z
        local t = S.tgt[u.uid]
        if t and S.contact then local tx, _, tz = Spring.GetUnitPosition(t)
            if tx then local d = sqrt((tx - x) ^ 2 + (tz - z) ^ 2); if d < 300 then S.dN, S.dSum = S.dN + 1, S.dSum + d end end end
    end
    if (f - S.t0) % 15 == 0 and not S.ground then DriveB(c, S, f, foes) end
    if S.name == "fight" then
        if (f - S.t0) % 90 == 0 then for _, u in ipairs(mine) do Spring.GiveOrderToUnit(u.uid, CMD_FIGHT, { S.bx, Gy(S.bx, S.bz), S.bz }, {}) end end
    elseif S.name == "wing" then
        if (f - S.t0) % 30 == 0 then
            local ids, fo, v = {}, {}, 0
            for i, u in ipairs(mine) do ids[i] = u.uid end
            for i, r in ipairs(foes) do fo[i] = r.uid; v = v + r.s.cost end
            S.sw.Plan(f, ids, { { id = 1, x = S.bx, z = S.bz, ids = fo, v = v, dEco = S.cfg.deco or math.abs(S.bx - c.ax) } }, c.ax, c.cz)      -- (the eco = where they wait)
            for _, u in ipairs(mine) do
                if not S.sw.Out(u.uid) and S.sw.waitX then
                    M.broker.Claim(M.broker.PRIO.HOME_GUARD, u.uid, { role = "DEF_AIR", cmd = CMD_MOVE, x = S.sw.waitX, z = S.sw.waitZ }, f)
                end
            end
        end
        S.sw.Fly(f)
    elseif S.name == "bot" then
        if (f - S.t0) % 15 == 0 then
            local ids = {}
            for i, u in ipairs(mine) do ids[i] = u.uid end
            S.am.AssignStuns(f, ids, S.am.STUN, S.bx, S.bz, { aaFirst = true, stunCheck = true, keepR = 1800, holdFrac = 0.9 })
        end
    elseif not S.fled then
        if (S.cfg.flee or 0) > 0 and #mine < S.cfg.flee * #c.units.a then
            S.fled = f
            for _, u in ipairs(mine) do Spring.GiveOrderToUnit(u.uid, CMD_MOVE, { S.dest, Gy(S.dest, c.cz), c.cz }, {}) end
        else Wave(c, S, f, mine, foes) end
    end
    if S.contact then
        local fr = nSt / #c.units.b
        local dt = f - S.contact
        if fr > S.best then S.best = fr end
        for _, p in ipairs({ 50, 90, 100 }) do
            if fr >= p / 100 - 1e-6 and not S["t" .. p] then S["t" .. p] = dt / 30; S["loss" .. p] = #c.units.a - #mine end
        end
        if aaN > 0 and aaSt == aaN and not S.tAA then S.tAA, S.lossAA = dt / 30, #c.units.a - #mine end
        if not S.x0 then S.x0 = S.bx end
        S.nAll = (S.nAll or 0) + 1
        if dt >= 240 then S.n2, S.s2 = (S.n2 or 0) + 1, (S.s2 or 0) + fr end        -- from 8 s after contact on: how much of it is held
        if dt % 60 < 3 then S.series[#S.series + 1] = floor(fr * 100 + 0.5); S.series[#S.series + 1] = #mine end
    end
end

function M.Done(c, f)
    local S = c.stun
    if S.ground then
        local a, b = M.Metal(Alive(c, "a")), 0
        for _, r in ipairs(Alive(c, "b")) do if not r.aa then b = b + 1 end end
        return a == 0 and "ground_lost" or b == 0 and "ground_won" or nil
    end
    if S.contact and f - S.contact >= (c.sc.hold_s or 25) * 30 then return "held_time" end
    if f - S.t0 > 60 * 30 then return "no_contact" end
end

function M.Row(c, f)
    local S = c.stun
    if S.ground then
        local sh, sh0 = 0, 0
        for _, r in ipairs(Alive(c, "a")) do if UnitDefs[r.def].canFly then sh = sh + 1 end end
        for _, r in ipairs(c.units.a) do if UnitDefs[r.def].canFly then sh0 = sh0 + 1 end end
        return { ctl = S.name, cfg = S.cfg, foe = c.sc.foe, us = c.sc.us, n = sh0, sh1 = sh, ga0 = S.g0.a, gb0 = S.g0.b, ga1 = M.Metal(Alive(c, "a")), gb1 = M.Metal(Alive(c, "b")), best = S.best, held = S.n2 and S.s2 / S.n2 or 0, series = S.series }
    end
    return { ctl = S.name, cfg = S.cfg, foe = c.sc.foe, n = #c.units.a, nb = #c.units.b, foe_ctl = c.sc.foe_ctl or "move", contact = S.contact and (S.contact - S.t0) / 30 or -1,
             best = S.best, t50 = S.t50 or -1, t90 = S.t90 or -1, t100 = S.t100 or -1, tAA = S.tAA or -1, lossAA = S.lossAA or -1, loss90 = S.loss90 or -1,
             loss = #c.units.a - #Alive(c, "a"), held = S.n2 and S.s2 / S.n2 or 0, dist = S.dN > 0 and S.dSum / S.dN or 0,
             orders = S.nOrd or 0, drove = S.x0 and math.abs((S.bx or S.x0) - S.x0) or 0, series = S.series }
end
return M
