-- combat_arena/wasp.lua -- how many Wasps break a group of AA?  (`combat_arena.py run --set wasp`; question #271, study 2026-12-25_wasps_v_aa)
-- Takes the place of combat_arena/stun.lua in referee.lua (the scenarios are of kind "stun"), so it sees Info, Gy, Give, GiveGrid, Alive, Say.
--
-- Side a = Wasps (corape), with or without Shurikens (corbw).  Side b = AA (and whatever it guards), standing still, free to fire.
-- The fight ends when no AA is left ("aa_dead": won), side a is dead, or after fight_s.
-- Side a's control (sc.ctl.a):
--   "fight"  plain FIGHT at the AA's middle, every 3 s
--   "focus"  side by side until IN from the AA, then ATTACK: the nearest AA first, each one given the Wasps that kill it in cfg.shots salvos, the rest go to the next
--            cfg.shots (3); cfg.all = everybody on one; cfg.near = every Wasp its own nearest AA; cfg.raid = every enemy counts as a target, not only the AA
--            Shurikens: the shots each AA unit still needs to be stunned, those not stunned first; cfg.lag = the Wasps start this many seconds after them
--            cfg.run (2026-12-27, user: "if you see the enemy units 3k out but you don't want to let them get within 1.3k you need enough wasps to kill them in 1.7k of the units' travel time"): side b starts 3000 from
--            the Wasps and drives at them, firing on the way.  The row: adv = how far the furthest one that lived got, t = seconds till the last died, over = how many were alive at 1700, hpo = their health share then
--   "park"   (user 2026-12-25: "if you have wasps land inside walls they are much harder to kill") side a waits, side b = fighters that come after HOLD s: cfg.land = landed (else in the air),
--            cfg.wall = nil | 1 (one ring of teeth round the block) | 2 (a tooth line round each Wasp), cfg.pitch = between Wasps (96), cfg.first = the walls stand before they land
--   "figs"   (2026-12-26, #281, user: "I mostly count Shurikens and accept losing figs") side a = fighters that come from FIG_D away to a raid of ours (Gators, holding fire) that side b's
--            Shurikens stun with fighters over them.  cfg.go = 1 (Shurikens first, ATTACK) | 2 (their fighters first) | 3 (FIGHT at the middle) | 4 (MOVE through the Shurikens' middle and back, all to one point)
--            | 5 (the same in the engine's alt-move box: rows of 8, 64 apart, facing the way they go; the user's 124 alt moves of one game).  Ends when no Shuriken is left.
--            cfg.duel = 1: fighters against fighters only (user 2026-12-25: "I gave both sides the same figs but most of the time one side was able to win ... I have no idea why"), side b on FIGHT.
--            cfg.col / sp and bcol / bsp = columns and spacing a side comes in (8 / 64 = the alt box, 3 / 200 = strung out).  go = 1 (each target two fighters, nearest first) | 3 (FIGHT) | 4 | 5
--            | 6 (alt box, FIGHT from 1000 on) | 8 (one line abreast, through)
--            cfg.even = both sides as a block that wide over its depth, cfg.sp apart, mixes spread evenly; cfg.rad = a radar for each side, 2700 to the side (T1 v T2 at scale, knowledge/combat/figs_2026-12-27/scale.py)
--   "fly"    (2026-12-27, #351, user: "a few time to kills for gta for t1 vs t2 figs as well as range you might be able to live and just fly out") side a = fighters on a MOVE straight past side b's AA:
--            cfg.off = how far to the side (share of its range), cfg.d = from how far off (2300).  The row: for each fighter, seconds in range, to the first hit, to its death, health left
local M = {}
local FIG_D = 2000
local HOLD, WCOLS = 15, 5
local function ParkSpot(c, i, p) return c.ax + ((i - 1) % WCOLS - (WCOLS - 1) / 2) * p, c.cz + (floor((i - 1) / WCOLS) - 0.5) * p end
local function Teeth(c, n, cfg)
    local p, rows, k, done = cfg.pitch or 96, math.ceil(n / WCOLS), 0, {}
    local x0, z0 = c.ax - WCOLS / 2 * p, c.cz - p
    local W, H = WCOLS * p, rows * p
    local function T(x, z)
        x, z = floor(x / 32 + 0.5) * 32, floor(z / 32 + 0.5) * 32
        local key = x * 1e5 + z
        if not done[key] then done[key] = true; k = k + 1; Give(cfg.fort and "corfort" or "cordrag", 1, 0, x, z) end
    end
    for i = 0, WCOLS do if cfg.wall == 2 or i == 0 or i == WCOLS then for d = 0, H, 32 do T(x0 + i * p, z0 + d) end end end
    for i = 0, rows do if cfg.wall == 2 or i == 0 or i == rows then for d = 0, W, 32 do T(x0 + d, z0 + i * p) end end end
    return k
end
local IN, SEE = 600, 500
local SPACE, COLS = 80, 12
local EMP = 600
local CMD_ATTACK, CMD_MOVE, CMD_FIGHT = CMD.ATTACK, CMD.MOVE, CMD.FIGHT
local WASP, SHURI = UnitDefNames.corape.id, UnitDefNames.corbw.id

function M.Spawn(c, sc, ca, cb)
    local ctl = (sc.ctl or {}).a
    c.teeth = nil
    if type(ctl) == "table" and ctl.name == "park" then
        c.ax, c.bx = floor(c.cx / 32) * 32, c.cx + 1500
        for i = 1, ca.corape do local x, z = ParkSpot(c, i, ctl.cfg.pitch or 96); Give("corape", 1, 0, x, z) end
        GiveGrid(cb, 1, c.bx, c.cz, 1, SPACE, COLS)
        if ctl.cfg.wall and ctl.cfg.first then c.teeth = Teeth(c, ca.corape, ctl.cfg) end
        return
    end
    local dir = sc.west and 1 or -1
    if type(ctl) == "table" and ctl.name == "figs" then
        local K = ctl.cfg
        if K.duel then
            c.ax, c.bx = c.cx - dir * 1700, c.cx + dir * 1700
            if K.even then                                                       -- (2026-12-27, T1 v T2 at scale: mixes spread evenly through the block, even = its width over its depth)
                for t, comp in ipairs({ ca, cb }) do
                    local names, n, had, x = {}, 0, {}, t == 1 and c.ax or c.bx
                    for name, k in pairs(comp) do names[#names + 1] = name; n = n + k; had[name] = 0 end
                    table.sort(names)
                    local cols = max(1, math.ceil(math.sqrt(n * K.even)))
                    for i = 1, n do
                        local best, lag
                        for _, name in ipairs(names) do local l = comp[name] * i / n - had[name]; if had[name] < comp[name] and (not lag or l > lag) then best, lag = name, l end end
                        had[best] = had[best] + 1
                        Give(best, 1, t - 1, x + (t == 1 and -dir or dir) * floor((i - 1) / cols) * K.sp, c.cz + ((i - 1) % cols - (cols - 1) / 2) * K.sp)
                    end
                end
                if K.rad then for t = 0, 1 do Give("corarad", 1, t, c.cx, c.cz + (t == 0 and 2700 or -2700)) end end      -- (radar for both, far enough to the side that it does not SEE the fight: who is stealthy matters)
                return
            end
            GiveGrid(ca, 0, c.ax, c.cz, -dir, K.sp or 64, K.col or 8)
            GiveGrid(cb, 1, c.bx, c.cz, dir, K.bsp or 64, K.bcol or 8)
            return
        end
        local raid, figs, shu, foe = {}, {}, {}, {}
        for name, n in pairs(ca) do if UnitDefNames[name].canFly then figs[name] = n else raid[name] = n end end
        for name, n in pairs(cb) do if name == "corbw" then shu[name] = n else foe[name] = n end end
        c.ax, c.bx = c.cx, c.cx + dir * 700
        GiveGrid(figs, 0, c.cx - dir * FIG_D, c.cz, -dir, SPACE, COLS)
        if next(raid) then GiveGrid(raid, 0, c.cx, c.cz, -dir, 90, 4) end
        GiveGrid(shu, 1, c.bx, c.cz, dir, SPACE, COLS)
        if next(foe) then GiveGrid(foe, 1, c.bx + dir * 250, c.cz, dir, SPACE, COLS) end
        return
    end
    if type(ctl) == "table" and ctl.name == "fly" then
        local R, D = 0, ctl.cfg.d or 2300
        for name in pairs(cb) do R = math.max(R, Info(UnitDefNames[name].id).range_a) end
        c.fly = { R = R, x = c.cx + dir * D, z = c.cz + (ctl.cfg.off or 0) * R }
        c.ax, c.bx = c.cx - dir * D, c.cx
        GiveGrid(ca, 0, c.ax, c.fly.z, -dir, 100, 5)
        GiveGrid(cb, 1, c.bx, c.cz, dir, 130, 3)
        return
    end
    if type(ctl) == "table" and ctl.cfg and ctl.cfg.run then
        c.ax, c.bx, c.dir = c.cx - dir * 1500, c.cx + dir * 1500, dir
        GiveGrid(ca, 0, c.ax, c.cz, -dir, SPACE, COLS)
        GiveGrid(cb, 1, c.bx, c.cz, dir, 100, 5)
        return
    end
    c.ax, c.bx = c.cx - dir * 1100, c.cx + dir * 900
    GiveGrid(ca, 0, c.ax, c.cz, -dir, SPACE, COLS)
    local aa, rest = {}, {}
    for name, n in pairs(cb) do local s = Info(UnitDefNames[name].id); if s.dps_a > 0 and s.dps_a > (s.dps_g or 0) then aa[name] = n else rest[name] = n end end
    GiveGrid(aa, 1, c.bx, c.cz, dir, 130, 5)
    if next(rest) then GiveGrid(rest, 1, c.bx - dir * 250, c.cz, -dir, 110, 6) end
end

function M.Start(c, f)
    local S = { t0 = f, ctl = (c.sc.ctl or {}).a or "focus", tgt = {}, ord = {}, nOrd = 0 }
    S.cfg = type(S.ctl) == "table" and S.ctl.cfg or {}
    S.name = type(S.ctl) == "table" and S.ctl.name or S.ctl
    c.stun = S
    if S.name == "park" then
        S.W, S.n0 = {}, 0
        for _, r in ipairs(c.units.a) do
            if r.def == WASP then
                S.W[#S.W + 1] = r
                local x, z = ParkSpot(c, #S.W, S.cfg.pitch or 96)
                Spring.GiveOrderToUnit(r.uid, CMD.IDLEMODE, { S.cfg.land and 1 or 0 }, {})
                Spring.GiveOrderToUnit(r.uid, CMD_MOVE, { x, Gy(x, z), z }, {})
            end
        end
        S.n0 = #S.W
        for _, r in ipairs(c.units.b) do Spring.GiveOrderToUnit(r.uid, CMD.FIRE_STATE, { 0 }, {}) end
        S.nAA, S.vAA, S.nW, S.nS, S.at = #c.units.b, 0, #S.W, 0, {}
        return
    end
    for _, r in ipairs(c.units.a) do Spring.GiveOrderToUnit(r.uid, CMD.IDLEMODE, { 0 }, {}) end
    if S.name == "fly" then
        S.F, S.nAA, S.vAA, S.nW, S.nS = {}, #c.units.b, 0, #c.units.a, 0
        for _, r in ipairs(c.units.b) do Spring.GiveOrderToUnit(r.uid, CMD.MOVE_STATE, { 0 }, {}); r.bx, _, r.bz = Spring.GetUnitPosition(r.uid) end
        for _, r in ipairs(c.units.a) do S.F[#S.F + 1] = { r = r, inR = 0, hits = 0, hp = 1, max = select(2, Spring.GetUnitHealth(r.uid)) }; local x, _, z = Spring.GetUnitPosition(r.uid); Spring.GiveOrderToUnit(r.uid, CMD_MOVE, { c.fly.x, Gy(c.fly.x, z), z }, {}) end
        return
    end
    if S.name == "figs" then
        S.nAA, S.vAA, S.nW, S.nS, S.foes = 0, 0, 0, 0, 0
        for _, r in ipairs(c.units.b) do r.aa = r.def == SHURI or S.cfg.duel ~= nil and UnitDefs[r.def].canFly; if r.aa then S.nAA = S.nAA + 1 else S.foes = S.foes + 1 end end
        for _, r in ipairs(c.units.a) do r.fig = UnitDefs[r.def].canFly; if r.fig then S.nW = S.nW + 1 else Spring.GiveOrderToUnit(r.uid, CMD.FIRE_STATE, { 0 }, {}) end end
        return
    end
    S.nAA, S.vAA = 0, 0
    if S.cfg.run then
        S.adv, S.over, S.hpo, S.hp0 = 0, 0, 0, 0
        for _, r in ipairs(c.units.b) do
            local x, _, z = Spring.GetUnitPosition(r.uid)
            r.x0 = x; S.hp0 = S.hp0 + (Spring.GetUnitHealth(r.uid) or 0)
            Spring.GiveOrderToUnit(r.uid, CMD_MOVE, { c.cx - c.dir * 1900, Gy(c.cx - c.dir * 1900, z), z }, {})
        end
    end
    for _, r in ipairs(c.units.b) do
        r.aa = S.cfg.raid and true or r.s.dps_a > 0 and r.s.dps_a > (r.s.dps_g or 0)
        if r.aa then S.nAA, S.vAA = S.nAA + 1, S.vAA + r.s.cost end
    end
    S.nW, S.nS = 0, 0
    for _, r in ipairs(c.units.a) do if r.def == SHURI then S.nS = S.nS + 1 else S.nW = S.nW + 1 end end
end

local function Go(S, f, u, t)
    local o = S.ord[u.uid]
    local far = (u.x - t.x) ^ 2 + (u.z - t.z) ^ 2 > SEE * SEE
    if o and o.t == t.uid and o.far == far and (far and f - o.f < 30 or not far and (Spring.GetUnitCommandCount(u.uid) or 1) > 0) then return end
    if far then Spring.GiveOrderToUnit(u.uid, CMD_MOVE, { t.x, Gy(t.x, t.z), t.z }, {}) else Spring.GiveOrderToUnit(u.uid, CMD_ATTACK, { t.uid }, {}) end
    S.ord[u.uid] = { t = t.uid, far = far, f = f }
    S.nOrd = S.nOrd + 1
end

-- hand `us` out over the targets T (sorted, most wanted first): t.cap units each, what is left goes round again; a unit keeps its target while that has room
local function Share(S, f, us, T)
    if #T == 0 then return end
    local by, free = {}, {}
    for _, t in ipairs(T) do by[t.uid] = t; t.n = 0 end
    for _, u in ipairs(us) do
        local t = by[S.tgt[u.uid] or -1]
        if t and t.n < t.cap then t.n = t.n + 1; u.t = t else u.t = nil; free[#free + 1] = u end
    end
    local function Fill(t, cap)
        while t.n < cap and #free > 0 do
            local bi, bd
            for i, u in ipairs(free) do local d = (u.x - t.x) ^ 2 + (u.z - t.z) ^ 2; if not bd or d < bd then bi, bd = i, d end end
            local u = table.remove(free, bi); u.t = t; t.n = t.n + 1
        end
    end
    for _, t in ipairs(T) do Fill(t, t.cap) end
    while #free > 0 do for _, t in ipairs(T) do Fill(t, t.n + 1) end end
    for _, u in ipairs(us) do S.tgt[u.uid] = u.t.uid; Go(S, f, u, u.t) end
end

function M.Step(c, f)
    if c.stun.name == "fly" then
        local S, busy = c.stun, false
        for _, F in ipairs(S.F) do if not F.dead and not F.out then
            local hp = Spring.GetUnitHealth(F.r.uid)
            if not hp or hp <= 0 or Spring.GetUnitIsDead(F.r.uid) then F.dead = f; F.hits = F.hits + 1; F.hp = 0
            else
                local x, _, z = Spring.GetUnitPosition(F.r.uid)
                local near = 1e9
                for _, q in ipairs(c.units.b) do near = min(near, sqrt((x - q.bx) ^ 2 + (z - q.bz) ^ 2)) end
                if near <= c.fly.R then F.t0 = F.t0 or f; F.inR = F.inR + 1; F.near = min(F.near or 1e9, near) end
                if hp < F.hp * F.max - 1 then F.hits = F.hits + 1; F.hit = F.hit or f end
                F.hp = hp / F.max
                if (x - c.fly.x) ^ 2 + (z - c.fly.z) ^ 2 < 400 ^ 2 or F.t0 and near > c.fly.R + 700 then F.out = f else busy = true end
            end
        end end
        S.over = not busy
        return
    end
    local S = c.stun
    if S.name == "park" then
        local t = f - S.t0
        if S.cfg.wall and not S.cfg.first and not c.teeth and t >= 10 * 30 then c.teeth = Teeth(c, S.n0, S.cfg) end
        if t % 15 ~= 0 then return end
        local n, hp, down = 0, 0, 0
        for _, r in ipairs(S.W) do
            local x, y, z = Spring.GetUnitPosition(r.uid)
            if x and not Spring.GetUnitIsDead(r.uid) then n, hp = n + 1, hp + (Spring.GetUnitHealth(r.uid) or 0); if y - Gy(x, z) < 20 then down = down + 1 end end
        end
        S.left, S.hpl = n, hp
        if t == HOLD * 30 then
            local d, k = UnitDefNames[S.cfg.fort and "corfort" or "cordrag"], 0
            for _, u in ipairs(d and Spring.GetUnitsInCylinder(c.ax, c.cz, 500) or {}) do if Spring.GetUnitDefID(u) == d.id then k = k + 1 end end
            S.stood, S.toothM = k, d and d.metalCost
        end
        if t == HOLD * 30 then
            S.down = down
            for _, r in ipairs(c.units.b) do Spring.GiveOrderToUnit(r.uid, CMD.FIRE_STATE, { 2 }, {}) end
        end
        if t >= HOLD * 30 and (t - HOLD * 30) % 90 == 0 then for _, r in ipairs(Alive(c, "b")) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { c.ax, Gy(c.ax, c.cz), c.cz }, {}) end end
        if hp < 1560 * S.n0 - 1 and not S.hit then S.hit = f end
        if n <= S.n0 / 2 and not S.half then S.half = f end
        if n == 0 and not S.dead then S.dead = f end
        if S.hit then for _, s in ipairs({ 5, 10, 20, 40 }) do if not S.at[s] and f - S.hit >= s * 30 then S.at[s] = hp end end end
        return
    end
    if S.name == "figs" then
        if (f - S.t0) % 6 ~= 0 then return end
        local A, B, sh, fo = {}, Alive(c, "b"), {}, {}
        for _, r in ipairs(Alive(c, "a")) do r.x, _, r.z = Spring.GetUnitPosition(r.uid); if r.fig then A[#A + 1] = r end end
        for _, r in ipairs(B) do r.x, _, r.z = Spring.GetUnitPosition(r.uid); if r.aa then sh[#sh + 1] = r else fo[#fo + 1] = r end end
        if S.cfg.rad and #A > 0 and #sh > 0 then                                   -- how far off is the nearest enemy, and what does each side have on its screen?
            local n = { 0, 0 }
            for t, l in ipairs({ sh, A }) do for _, r in ipairs(l) do local st = Spring.GetUnitLosState(r.uid, t - 1); if st and (st.los or st.radar) then n[t] = n[t] + 1 end end end
            local d = 1e9
            for _, p in ipairs(A) do for _, q in ipairs(sh) do d = math.min(d, (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2) end end
            d = math.sqrt(d)
            local step = d < 600 and 4 or d < 700 and 3 or d < 850 and 2 or d < 1300 and 1 or 0
            if step > (S.near1 or 0) then S.near1 = step; Say("sees at %.0f: a (%s) %d of %d, b (%s) %d of %d", d, UnitDefs[A[1].def].name, n[1], #sh, UnitDefs[sh[1].def].name, n[2], #A) end
        end
        if S.cfg.duel and #A > 0 and #sh > 0 then
            local x, z, tx, tz = 0, 0, 0, 0
            for _, r in ipairs(A) do x, z = x + r.x / #A, z + r.z / #A end
            for _, r in ipairs(sh) do tx, tz = tx + r.x / #sh, tz + r.z / #sh end
            local d = math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2)
            local go = S.cfg.go
            if (f - S.t0) % 90 == 0 then
                for _, r in ipairs(sh) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { x, Gy(x, z), z }, {}) end
                if go == 3 or go == 6 and S.near then for _, r in ipairs(A) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { tx, Gy(tx, tz), tz }, {}) end end
            end
            if go == 6 and not S.near and d < 1000 then S.near = true; for _, r in ipairs(A) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { tx, Gy(tx, tz), tz }, {}) end end
            if go == 1 then
                for _, t in ipairs(sh) do t.cap = 2; t.d = (t.x - x) ^ 2 + (t.z - z) ^ 2 end
                table.sort(sh, function(p, q) return p.d ~= q.d and p.d < q.d or p.d == q.d and p.uid < q.uid end)
                Share(S, f, A, sh)
            end
            if go == 3 or go == 1 or S.near then return end
        end
        if (f - S.t0) % 90 == 0 and not S.cfg.duel then
            for _, r in ipairs(sh) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { c.cx, Gy(c.cx, c.cz), c.cz }, {}) end
            for _, r in ipairs(fo) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { c.cx, Gy(c.cx, c.cz), c.cz }, {}) end
            if S.cfg.go == 3 then for _, r in ipairs(A) do Spring.GiveOrderToUnit(r.uid, CMD_FIGHT, { c.cx, Gy(c.cx, c.cz), c.cz }, {}) end end
        end
        if S.cfg.go >= 4 and #A > 0 and #sh > 0 then            -- through them, turn, through them again
            local x, z, tx, tz = 0, 0, 0, 0
            for _, r in ipairs(A) do x, z = x + r.x / #A, z + r.z / #A end
            for _, r in ipairs(sh) do tx, tz = tx + r.x / #sh, tz + r.z / #sh end
            local d = math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2)
            if not S.gx or (S.gx - x) ^ 2 + (S.gz - z) ^ 2 < 250 ^ 2 or f - S.gf > 120 or (d > 900 and f - S.gf > 30) then
                local ux, uz = (tx - x) / max(1, d), (tz - z) / max(1, d)
                S.gx, S.gz, S.gf = tx + ux * 500, tz + uz * 500, f
                table.sort(A, function(p, q) return p.uid < q.uid end)
                for i, r in ipairs(A) do
                    local a, b = 0, 0
                    if S.cfg.go == 8 then a = (i - (#A + 1) / 2) * 64 elseif S.cfg.go >= 5 then a, b = ((i - 1) % 8 - 3.5) * 64, floor((i - 1) / 8) * 64 end
                    local gx, gz = S.gx - uz * a - ux * b, S.gz + ux * a - uz * b
                    Spring.GiveOrderToUnit(r.uid, CMD_MOVE, { gx, Gy(gx, gz), gz }, {})
                end
            end
        end
        if S.cfg.go < 3 and #A > 0 and not S.cfg.duel then
            local T = (S.cfg.go == 2 and #fo > 0) and fo or sh
            for _, t in ipairs(T) do t.cap = 2 end
            table.sort(T, function(p, q) return p.uid < q.uid end)
            Share(S, f, A, T)
        end
        return
    end
    if (f - S.t0) % 6 ~= 0 then return end
    local mine, foes = Alive(c, "a"), Alive(c, "b")
    if S.cfg.run then
        for _, r in ipairs(foes) do
            local x, _, z = Spring.GetUnitPosition(r.uid)
            local d = (r.x0 - x) * c.dir
            S.adv = max(S.adv, d)
            if d >= 1700 and not r.over then r.over = true; S.over = S.over + 1; S.hpo = S.hpo + (Spring.GetUnitHealth(r.uid) or 0) / S.hp0 end
        end
    end
    if #mine == 0 or #foes == 0 then return end
    local AA, bx, bz = {}, 0, 0
    for _, r in ipairs(foes) do
        local x, _, z = Spring.GetUnitPosition(r.uid)
        r.x, r.z = x, z
        if r.aa then AA[#AA + 1] = r; bx, bz = bx + x, bz + z end
    end
    if #AA == 0 then return end
    bx, bz = bx / #AA, bz / #AA
    if #mine < #c.units.a and not S.firstLoss then S.firstLoss = f end
    if #AA < S.nAA and not S.firstKill then S.firstKill = f end
    if S.name == "fight" then
        if (f - S.t0) % 90 == 0 then for _, u in ipairs(mine) do Spring.GiveOrderToUnit(u.uid, CMD_FIGHT, { bx, Gy(bx, bz), bz }, {}) end end
        return
    end
    local W, H, mx, mz = {}, {}, 0, 0
    for _, u in ipairs(mine) do
        u.x, _, u.z = Spring.GetUnitPosition(u.uid)
        mx, mz = mx + u.x, mz + u.z
        if u.def == SHURI then H[#H + 1] = u else W[#W + 1] = u end
    end
    mx, mz = mx / #mine, mz / #mine
    if S.nS > 0 and f - S.t0 < (S.cfg.lag or 0) * 30 then W = {} end
    -- the way in: side by side, straight ahead (x), until the first is IN from an AA unit
    local function Way(us, key)
        if S[key] or #us == 0 then return true end
        local edge
        for _, a in ipairs(AA) do for _, u in ipairs(us) do local d = (a.x - u.x) ^ 2 + (a.z - u.z) ^ 2; if not edge or d < edge then edge = d end end end
        if edge < IN * IN then S[key] = f; return true end
        if not S[key .. "o"] then
            S[key .. "o"] = true
            for _, u in ipairs(us) do Spring.GiveOrderToUnit(u.uid, CMD_MOVE, { bx, Gy(bx, u.z), u.z }, {}) end
        end
        return false
    end
    local function Sorted() table.sort(AA, function(p, q)
        local dp, dq = (p.x - mx) ^ 2 + (p.z - mz) ^ 2, (q.x - mx) ^ 2 + (q.z - mz) ^ 2
        if dp ~= dq then return dp < dq end
        return p.uid < q.uid end) end
    if #H > 0 and Way(H, "inH") then
        for _, a in ipairs(AA) do
            local _, mhp, emp = Spring.GetUnitHealth(a.uid)
            a.left = (emp or 0) / (mhp or 1)
            a.cap = max(1, math.ceil(((mhp or 1) - (emp or 0) + 1) / EMP))
        end
        table.sort(AA, function(p, q) if (p.left >= 1) ~= (q.left >= 1) then return q.left >= 1 end if p.left ~= q.left and p.left >= 1 then return p.left < q.left end return p.uid < q.uid end)
        Share(S, f, H, AA)
    end
    if #W > 0 and Way(W, "inW") then
        Sorted()
        if S.cfg.near then
            for _, u in ipairs(W) do
                local b, bd
                for _, a in ipairs(AA) do local d = (a.x - u.x) ^ 2 + (a.z - u.z) ^ 2; if not bd or d < bd then b, bd = a, d end end
                Go(S, f, u, b)
            end
        else
            for i, a in ipairs(AA) do
                a.cap = S.cfg.all and (i == 1 and 1e9 or 0) or max(1, math.ceil((Spring.GetUnitHealth(a.uid) or 1) / (122 * (S.cfg.shots or 3))))
            end
            Share(S, f, W, S.cfg.all and { AA[1] } or AA)
        end
    end
end

function M.Done(c, f)
    if c.stun.name == "park" then return c.stun.dead and "wasps_dead" or nil end
    if c.stun.name == "fly" then return c.stun.over and "flown" or nil end
    local own = not (c.stun.cfg or {}).rad
    if not own then for _, r in ipairs(Alive(c, "a")) do if r.fig then own = true; break end end end
    if not own then return "a_dead" end
    if (c.stun.adv or 0) >= 2600 then return "through" end
    for _, r in ipairs(Alive(c, "b")) do if r.aa then return nil end end
    return "aa_dead"
end

function M.Row(c, f)
    local S, w, h, aa, vaa, hp = c.stun, 0, 0, 0, 0, 0
    if S.name == "park" then
        local full, at = 1560 * S.n0, {}
        for s, v in pairs(S.at) do at["s" .. s] = v / full end
        return { ctl = "park", ok = c.teeth and true or false, cfg = S.cfg, foe = c.sc.foe, n = S.n0, down = S.down, teeth = S.stood or 0, toothM = S.toothM, left = S.left, hp = (S.hpl or 0) / full, hpAt = at,
                 half = S.half and S.hit and (S.half - S.hit) / 30 or -1, dead = S.dead and S.hit and (S.dead - S.hit) / 30 or -1, hit = S.hit and (S.hit - S.t0) / 30 or -1, figs = #Alive(c, "b") }
    end
    if S.name == "fly" then
        local L = {}
        for i, F in ipairs(S.F) do L[i] = { inR = F.inR / 30, near = F.near or -1, hits = F.hits, hp = F.hp, hit = F.hit and F.t0 and (F.hit - F.t0) / 30 or -1, dead = F.dead and (F.dead - (F.t0 or F.dead)) / 30 or -1 } end
        return { ctl = "fly", cfg = S.cfg, foe = c.sc.foe, us = c.sc.us, R = c.fly.R, F = L }
    end
    if S.name == "figs" then
        local own, raid, sh, fo = 0, 0, 0, 0
        for _, r in ipairs(Alive(c, "a")) do if r.fig then own = own + 1 else raid = raid + 1 end end
        for _, r in ipairs(Alive(c, "b")) do if r.aa then sh = sh + 1 else fo = fo + 1 end end
        return { ctl = "figs", cfg = S.cfg, foe = c.sc.foe, n = S.nW, ns = S.nAA, nf = S.foes, left = own, raid = raid, sLeft = sh, fLeft = fo, won = sh == 0, secs = (f - S.t0) / 30 }
    end
    for _, r in ipairs(Alive(c, "a")) do if r.def == SHURI then h = h + 1 else w = w + 1; hp = hp + (Spring.GetUnitHealth(r.uid) or 0) / 1560 end end
    for _, r in ipairs(Alive(c, "b")) do if r.aa then aa = aa + 1; vaa = vaa + r.s.cost end end
    return { ctl = S.name, cfg = S.cfg, foe = c.sc.foe, n = S.nW, ns = S.nS, nAA = S.nAA, vAA = S.vAA, left = w, leftS = h, hp = hp, aaLeft = aa, vLeft = vaa, won = aa == 0,
             secs = (f - (S.inW or S.t0)) / 30, firstLoss = S.firstLoss and (S.firstLoss - S.t0) / 30 or -1, firstKill = S.firstKill and (S.firstKill - S.t0) / 30 or -1, orders = S.nOrd,
             adv = S.adv, over = S.over, hpo = S.hpo, hp0 = S.hp0, t = (f - S.t0) / 30 }
end
return M
