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
local M = {}
local IN, SEE = 600, 500
local SPACE, COLS = 80, 12
local EMP = 600
local CMD_ATTACK, CMD_MOVE, CMD_FIGHT = CMD.ATTACK, CMD.MOVE, CMD.FIGHT
local WASP, SHURI = UnitDefNames.corape.id, UnitDefNames.corbw.id

function M.Spawn(c, sc, ca, cb)
    local dir = sc.west and 1 or -1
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
    for _, r in ipairs(c.units.a) do Spring.GiveOrderToUnit(r.uid, CMD.IDLEMODE, { 0 }, {}) end
    S.nAA, S.vAA = 0, 0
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
    local S = c.stun
    if (f - S.t0) % 6 ~= 0 then return end
    local mine, foes = Alive(c, "a"), Alive(c, "b")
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
    for _, r in ipairs(Alive(c, "b")) do if r.aa then return nil end end
    return "aa_dead"
end

function M.Row(c, f)
    local S, w, h, aa, vaa, hp = c.stun, 0, 0, 0, 0, 0
    for _, r in ipairs(Alive(c, "a")) do if r.def == SHURI then h = h + 1 else w = w + 1; hp = hp + (Spring.GetUnitHealth(r.uid) or 0) / 1560 end end
    for _, r in ipairs(Alive(c, "b")) do if r.aa then aa = aa + 1; vaa = vaa + r.s.cost end end
    return { ctl = S.name, cfg = S.cfg, foe = c.sc.foe, n = S.nW, ns = S.nS, nAA = S.nAA, vAA = S.vAA, left = w, leftS = h, hp = hp, aaLeft = aa, vLeft = vaa, won = aa == 0,
             secs = (f - (S.inW or S.t0)) / 30, firstLoss = S.firstLoss and (S.firstLoss - S.t0) / 30 or -1, firstKill = S.firstKill and (S.firstKill - S.t0) / 30 or -1, orders = S.nOrd }
end
return M
