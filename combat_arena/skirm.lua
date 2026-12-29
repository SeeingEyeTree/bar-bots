-- combat_arena/skirm.lua -- small fights with Rascals: approach, flanking, order rate (`combat_arena.py run --set skirm`; study 2026-12-22_rascal_micro)
-- combat_arena.py inlines this file into referee.lua as `SKIRM = (function() <this file> end)()`: it sees Info, Gy, Give, Alive, Say.
--
-- FLANKING (engine, BAR modrules flankingBonus defaultMode 1): a unit keeps a direction D it is "facing the fire"; a hit from D does 0.9x, from the opposite
-- side 1.9x, from the side 1.4x.  Each hit first turns D toward the attacker, by more the longer the unit was not hit.  Spring.GetUnitFlanking reads it.
--
-- Side a's control (sc.ctl.a = { name, cfg }):
--   "fight"   plain FIGHT at the nearest enemy
--   "ring"    early_pair's fight until 2026-12-22: SET_TARGET the nearest, every unit straight to its own spot on a ring round it
--   "pincer"  user 2026-12-22: "get the one gator to get in range of the enemies and then the scouts come in and give flanking damage":
--             the lead units (not corfav; or cfg.decoy Rascals) walk in; the Rascals wait outside every enemy's range on the far side, go in together
--             once the lead is under fire, on the side opposite the target's flanking direction
--   "pile"    the Gator / Brute group's fight until 2026-12-24: all at the nearest, each on its own bearing at 0.85 x its range
--   "line"    bar_framework/battle_line.lua (cfg = its options): a line along their front, each at its nearest
--   "swarm"   no lead, no waiting: everyone straight at one target at once, each to its own spot r_in from it; until the first hit all round it, then
--             (aware = 1) spread over `arc` on the side opposite its flanking direction
-- cfg: hz = frames between decisions; hold = elmos outside the enemy's range while waiting; r_in = distance from the target once in; orbit = 1 keep
--   moving; hurt = 1 a hit Rascal pulls out; decoy = n Rascals act as the lead (no Gator); wait_s = longest wait; delay = frames after the lead is in
--   contact; arc = degrees the Rascals spread over; aware = 1 reads the flanking direction, 0 = just opposite the lead; kite = 1 the lead backs off
--   follow = 1 (the user's own fight, replay 2026-12-23_04-57-54): no waiting on the far side -- the Rascals stay 50 behind the lead, then drive through
--   to the far side as it makes contact; circle = degrees a second everyone goes round the target, lead and Rascals opposite each other
--   "run"     (dodge.lua) every Rascal runs back and forth between a point each side of the enemy; cfg.dodge = 1 steers round their ranges
--             (cfg M, LAG, HORIZON), 0 = straight MOVE.  Row: trips made, alive, seconds in their range
--   "bomb"    side a = bombers, side b = buildings: ATTACK the nearest; cfg.stop = frames after its first bomb the bomber gets a STOP (nil = none),
--             cfg.len = frames until it is told to MOVE on.  Row: health taken off side b by each pass
--   "wing"    side a's Shurikens (corbw) are the bot's stun wing with STRIKE (bar_framework/defence/stun_wing.lua), the ground units play cfg.g
--             (none = "swarm", 1 = plain FIGHT); cfg.hold0 = 1: the Shurikens stay out (the control); other cfg keys in capitals go to STRIKE
-- Side b (sc.foe_ctl): "fight" = FIGHT at the nearest enemy every second; "hold" = stands.
local M = {}
local CMD_ATTACK, CMD_MOVE, CMD_FIGHT, CMD_ST = CMD.ATTACK, CMD.MOVE, CMD.FIGHT, 34923
local PI = math.pi
local function Wrap(a) while a > PI do a = a - 2 * PI end while a < -PI do a = a + 2 * PI end return a end

function M.Spawn(c, sc, ca, cb)
    local dir = sc.west and 1 or -1
    c.ax, c.bx = c.cx - dir * 450, c.cx + dir * 450
    if ca.corshad or ca.armthund then c.ax, c.bx = c.cx - dir * (((type(sc.ctl.a) == "table" and sc.ctl.a.cfg) or {}).from or 1000), c.cx + dir * 300 end
    if (sc.ctl.a or {}).name == "run" then c.ax, c.bx = c.cx - dir * 700, c.cx end
    if (sc.ctl.a or {}).name == "bsweep" then c.bx = dir > 0 and c.x1 - 60 or c.x0 + 60 end      -- (one mex out of the way: a fight needs a side b)
    local function Put(comp, team, x, dx)
        local names, k = {}, 0
        for n in pairs(comp) do names[#names + 1] = n end
        table.sort(names)
        for _, n in ipairs(names) do for i = 1, comp[n] do
            if n == "cormex" or n == "corwin" or n == "cornanotc" then local s = 64; Give(n, 1, team, x + dx * floor(k / 6) * s, c.cz + ((k % 6) - 2.5) * s); k = k + 1
            else Give(n, 1, team, x + dx * floor(k / 6) * 60 + (n == "corfav" and dx * 80 or 0) + math.random(-25, 25), c.cz + ((k % 6) - 2.5) * 60 + math.random(-25, 25)); k = k + 1 end
        end end
    end
    Put(ca, 0, c.ax, -dir); Put(cb, 1, c.bx, dir)
end

function M.Start(c, f)
    local ctl = (c.sc.ctl or {}).a or "fight"
    local S = { t0 = f, name = type(ctl) == "table" and ctl.name or ctl, cfg = type(ctl) == "table" and ctl.cfg or {}, ord = {}, nOrd = 0, lagN = 0, lagS = 0,
                shots = {}, mult = 0, multN = 0, multS = 0, multSN = 0, multL = 0, multLN = 0 }
    c.skirm = S
    M.lag = M.lag or {}
    local lead = {}
    for _, r in ipairs(c.units.a) do if r.s.name ~= "corfav" then lead[r.uid] = true end end
    local k = S.cfg.decoy or 0
    for _, r in ipairs(c.units.a) do if k > 0 and r.s.name == "corfav" then lead[r.uid] = true; k = k - 1 end end
    S.lead = lead
end

local function Order(c, f, uid, cmd, x, z, tid)
    local S = c.skirm
    local o = S.ord[uid]
    if o and o.cmd == cmd and o.tid == tid and (not x or (math.abs(o.x - x) + math.abs(o.z - z) < 14 and f - o.f < 45)) then return end
    if x then
        x, z = max(c.x0 - 200, min(c.x1 + 200, x)), max(c.z0 - 200, min(c.z1 + 200, z))
        Spring.GiveOrderToUnit(uid, cmd, { x, Gy(x, z), z }, {})
        if cmd == CMD_MOVE then M.lag[uid] = M.lag[uid] or { f = f, c = c } end
        S.nOrd = S.nOrd + 1
    end
    S.ord[uid] = { cmd = cmd, x = x, z = z, tid = tid, f = f }
end
local function Target(S, uid, tid)
    S.st = S.st or {}
    if S.st[uid] ~= tid then S.st[uid] = tid; Spring.GiveOrderToUnit(uid, CMD_ST, { tid }, {}) end
end
-- (referee's widget:UnitCommand) frames from GiveOrder to the order reaching the unit
function M.Command(uid, cmd)
    local B = M.bombOf and M.bombOf[uid]
    if B and M.dbg then Say("BC %d f=%d cmd=%d", uid, Spring.GetGameFrame(), cmd) end
    if B and B.drop and cmd == 0 then B.arr = Spring.GetGameFrame() - B.drop end
    if B and B.drop and cmd == CMD_MOVE and B.arr then B.arrM = Spring.GetGameFrame() - B.drop end
    local L = M.lag and M.lag[uid]
    if L and cmd == CMD_MOVE then
        M.lag[uid] = nil
        local S = L.c.skirm
        if S then S.lagN, S.lagS = S.lagN + 1, S.lagS + (Spring.GetGameFrame() - L.f) end
    end
end
-- damage multiplier of a hit on side b.  A beam lands as one damage event per frame: a Rascal 6 x 5.83, a Gator 3 x 25; x flanking (0.9 .. 1.9) x range
-- falloff (1 close, ~0.7 at full range), so the two never overlap
function M.Damaged(c, side, damage, att)
    local S = c.skirm
    if not S or side ~= "b" then return end
    if damage >= 3 and damage < 12 then S.multS, S.multSN = S.multS + damage / 5.833, S.multSN + 1
    elseif damage >= 14 and damage < 48 then S.multL, S.multLN = S.multL + damage / 25, S.multLN + 1 end
end

-- a step round (cx, cz) at radius R toward angle ga (never through the middle)
local function Around(x, z, cx, cz, R, ga)
    local a = math.atan2(z - cz, x - cx)
    local d = Wrap(ga - a)
    if math.abs(d) > 0.6 then
        local n = a + (d > 0 and 0.6 or -0.6)
        return cx + math.cos(n) * R * 1.08, cz + math.sin(n) * R * 1.08, false
    end
    return cx + math.cos(ga) * R, cz + math.sin(ga) * R, math.abs(d) < 0.35 and math.abs(sqrt((x - cx) ^ 2 + (z - cz) ^ 2) - R) < 70
end

local function Pincer(c, f, S, mine, foes)
    local g = S.cfg
    local hold, rIn, arc = g.hold or 60, g.r_in or 110, (g.arc or 100) * PI / 180
    local lagF = S.lagN > 0 and S.lagS / S.lagN or 4
    local ex, ez, er = 0, 0, 0
    for _, e in ipairs(foes) do
        local vx, _, vz = Spring.GetUnitVelocity(e.uid)
        e.px, e.pz = e.x + (vx or 0) * lagF, e.z + (vz or 0) * lagF            -- where it is when the order arrives
        ex, ez, er = ex + e.px, ez + e.pz, max(er, e.s.range_g)
    end
    ex, ez = ex / #foes, ez / #foes
    local spread = 0
    for _, e in ipairs(foes) do spread = max(spread, sqrt((e.px - ex) ^ 2 + (e.pz - ez) ^ 2)) end
    local leads, sc = {}, {}
    for _, u in ipairs(mine) do if S.lead[u.uid] then leads[#leads + 1] = u else sc[#sc + 1] = u end end
    -- the target: kept until dead; the nearest to the lead (to the Rascals without one), a hurt one first
    local lx, lz, n = 0, 0, 0
    for _, u in ipairs(#leads > 0 and leads or sc) do lx, lz, n = lx + u.x, lz + u.z, n + 1 end
    lx, lz = lx / n, lz / n
    local T
    for _, e in ipairs(foes) do if e.uid == S.tid then T = e end end
    if not T then
        local bs
        for _, e in ipairs(foes) do
            local hp = Spring.GetUnitHealth(e.uid) or 1
            local s = sqrt((e.px - lx) ^ 2 + (e.pz - lz) ^ 2) + 0.4 * hp
            if not bs or s < bs then T, bs = e, s end
        end
        S.tid = T.uid
    end
    -- contact: the lead is in an enemy's range
    if not S.go then
        for _, u in ipairs(leads) do
            for _, e in ipairs(foes) do
                local d = sqrt((u.x - e.x) ^ 2 + (u.z - e.z) ^ 2)
                if d <= max(u.s.range_g * 0.98, e.s.range_g) then S.touch = S.touch or f end
            end
            if (Spring.GetUnitHealth(u.uid) or 0) < u.s.hp - 1 then S.touch = S.touch or f end
        end
        if S.touch and f - S.touch >= (g.delay or 0) then S.go = f end
        if (#leads == 0 and S.ready) or f - S.t0 > (g.wait_s or 20) * 30 then S.go = S.go or f end
    end
    local fa = math.atan2(lz - T.pz, lx - T.px)                                  -- the angle the lead is at, seen from the target
    if (g.aware or 1) == 1 and S.go then
        local _, _, _, _, dx, _, dz = Spring.GetUnitFlanking(T.uid)
        if dx and dx * dx + dz * dz > 0.01 then fa = math.atan2(dz, dx) end
    end
    if S.go and (g.circle or 0) > 0 then S.fa0 = S.fa0 or math.atan2(lz - T.pz, lx - T.px); fa = S.fa0 + (f - S.go) / 30 * g.circle * PI / 180 end
    local back = fa + PI
    for _, u in ipairs(leads) do
        Target(S, u.uid, T.uid)
        local a = math.atan2(u.z - T.pz, u.x - T.px)
        if S.go and (g.circle or 0) > 0 then a = a + max(-0.9, min(0.9, Wrap(fa + 0.5 - a))) end
        local r = u.s.range_g * (u.s.name == "corfav" and 0.8 or 0.85)
        if (g.kite or 0) == 1 and u.s.range_g > T.s.range_g then r = u.s.range_g * 0.97 end
        if #sc > 0 and not S.go and not S.ready and u.s.name == "corfav" then r = er + hold end    -- a decoy waits for the others to be round
        Order(c, f, u.uid, CMD_MOVE, T.px + math.cos(a) * r, T.pz + math.sin(a) * r)
    end
    local all = true
    table.sort(sc, function(p, q) return p.uid < q.uid end)
    for i, u in ipairs(sc) do
        local off = #sc > 1 and (i - 1) / (#sc - 1) * arc - arc / 2 or 0
        if not S.go then
            local R = er + hold + spread
            local cx, cz = ex, ez
            if (g.follow or 0) == 1 and #leads > 0 then
                local dx, dz = lx - ex, lz - ez
                local d = max(1, sqrt(dx * dx + dz * dz)); dx, dz = dx / d, dz / d
                local side = (i - (#sc + 1) / 2) * 32
                Order(c, f, u.uid, CMD_MOVE, lx + dx * (g.behind or 50) - dz * side, lz + dz * (g.behind or 50) + dx * side)
            else
            local ga = math.atan2(lz - ez, lx - ex) + PI
            if #leads == 0 then ga, off = 0, (i - 1) / #sc * 2 * PI end           -- no lead: all round
            -- each on its own side, as far round as (arc) asks
            local x, z, there = Around(u.x, u.z, cx, cz, R, ga + off)
            if not there then all = false end
            Order(c, f, u.uid, CMD_MOVE, x, z)
            end
        else
            local hp = Spring.GetUnitHealth(u.uid) or 0
            if (g.hurt or 0) == 1 and hp < u.s.hp * 0.9 and #sc > 1 then
                local a = math.atan2(u.z - ez, u.x - ex)
                Order(c, f, u.uid, CMD_MOVE, ex + math.cos(a) * (er + hold + spread + 120), ez + math.sin(a) * (er + hold + spread + 120))
            else
                Target(S, u.uid, T.uid)
                local ga = back + off
                if #leads == 0 and (g.aware or 1) == 0 then ga = (i - 1) / #sc * 2 * PI end
                if (g.orbit or 0) == 1 then ga = ga + 0.5 * math.sin((f - S.go) / 12 + i) end
                local d = sqrt((u.x - T.px) ^ 2 + (u.z - T.pz) ^ 2)
                local x, z
                if d > rIn * 1.6 then x, z = Around(u.x, u.z, T.px, T.pz, max(rIn, min(d - 60, u.s.range_g * 0.9)), ga)
                else x, z = Around(u.x, u.z, T.px, T.pz, rIn, ga) end
                Order(c, f, u.uid, CMD_MOVE, x, z)
            end
        end
    end
    S.ready = S.ready or (#sc > 0 and all)
end

local function Ring(c, f, S, mine, foes)
    local cx, cz = 0, 0
    for _, u in ipairs(mine) do cx, cz = cx + u.x, cz + u.z end
    cx, cz = cx / #mine, cz / #mine
    local T, bd
    for _, e in ipairs(foes) do local d = (e.x - cx) ^ 2 + (e.z - cz) ^ 2; if not bd or d < bd then T, bd = e, d end end
    local r = 1e9
    for _, u in ipairs(mine) do r = min(r, u.s.range_g * 0.88) end
    local used = {}
    for _, u in ipairs(mine) do
        local bi, b2
        for i = 1, #mine do if not used[i] then
            local a = (i - 1) / #mine * 2 * PI
            local d = (T.x + math.cos(a) * r - u.x) ^ 2 + (T.z + math.sin(a) * r - u.z) ^ 2
            if not b2 or d < b2 then bi, b2 = i, d end
        end end
        used[bi] = true
        local a = (bi - 1) / #mine * 2 * PI
        Order(c, f, u.uid, CMD_MOVE, T.x + math.cos(a) * r, T.z + math.sin(a) * r)
        Target(S, u.uid, T.uid)
    end
end

local function Pile(c, f, S, mine, foes)
    local cx, cz = 0, 0
    for _, u in ipairs(mine) do cx, cz = cx + u.x / #mine, cz + u.z / #mine end
    local T, bd
    for _, e in ipairs(foes) do local d = (e.x - cx) ^ 2 + (e.z - cz) ^ 2; if not bd or d < bd then T, bd = e, d end end
    -- cfg.back (user 2026-12-26: "pull the low health one back a tiny step so that ... the high hp ones get shot first", all keep firing): a unit under cfg.hp of its health, and cfg.gap below the
    -- healthiest, stands at back x its range instead of 0.85 x; cfg.rank = 1: everybody by health, the healthiest at 0.80 x, the weakest at back x
    local B, best, worst = S.cfg.back, 0, 1
    if B then for _, u in ipairs(mine) do local h, m = Spring.GetUnitHealth(u.uid); u.h = h / m; best, worst = max(best, u.h), min(worst, u.h) end end
    for _, u in ipairs(mine) do
        local k = 0.85
        if B and S.cfg.rank == 1 then k = best - worst > 0.1 and 0.80 + (B - 0.80) * (best - u.h) / (best - worst) or 0.85
        elseif B and u.h < (S.cfg.hp or 0.6) and best - u.h > (S.cfg.gap or 0.2) then k = B end
        local a, r = math.atan2(u.z - T.z, u.x - T.x), u.s.range_g * k
        Order(c, f, u.uid, CMD_MOVE, T.x + math.cos(a) * r, T.z + math.sin(a) * r)
        Target(S, u.uid, T.uid)
    end
end
local function Line(c, f, S, mine, foes)
    M.BL = M.BL or VFS.Include("LuaUI/Widgets/bar_framework/battle_line.lua")
    if not S.lc then S.lc, S.ls = {}, {}; for k, v in pairs(M.BL.CFG) do S.lc[k] = S.cfg[k] or v end end
    local us, fo = {}, {}
    for _, u in ipairs(mine) do us[#us + 1] = { uid = u.uid, x = u.x, z = u.z, r = u.s.range_g } end
    for _, e in ipairs(foes) do fo[#fo + 1] = { uid = e.uid, x = e.x, z = e.z } end
    for uid, p in pairs(M.BL.Plan(us, fo, S.lc, S.ls)) do Order(c, f, uid, CMD_MOVE, p.x, p.z); Target(S, uid, p.tid) end
end

local function Swarm(c, f, S, mine, foes)
    local g = S.cfg
    local rIn, arc = g.r_in or 100, (g.arc or 200) * PI / 180
    local lagF = S.lagN > 0 and S.lagS / S.lagN or 4
    local cx, cz = 0, 0
    for _, u in ipairs(mine) do cx, cz = cx + u.x, cz + u.z end
    cx, cz = cx / #mine, cz / #mine
    local T, bs
    for _, e in ipairs(foes) do
        local vx, _, vz = Spring.GetUnitVelocity(e.uid)
        e.px, e.pz = e.x + (vx or 0) * lagF, e.z + (vz or 0) * lagF
        if e.uid == S.tid then T = e end
    end
    if not T then
        for _, e in ipairs(foes) do
            local s = sqrt((e.px - cx) ^ 2 + (e.pz - cz) ^ 2) + 0.4 * (Spring.GetUnitHealth(e.uid) or 1)
            if not bs or s < bs then T, bs = e, s end
        end
        S.tid = T.uid
    end
    local hit = (Spring.GetUnitHealth(T.uid) or 1) < T.s.hp - 1
    local base, wide = math.atan2(cz - T.pz, cx - T.px), 2 * PI * (1 - 1 / #mine)
    if hit and (g.aware or 1) == 1 then
        local _, _, _, _, dx, _, dz = Spring.GetUnitFlanking(T.uid)
        if dx and dx * dx + dz * dz > 0.01 then base, wide = math.atan2(-dz, -dx), arc end
    end
    local L = {}
    for _, u in ipairs(mine) do L[#L + 1] = { u = u, a = Wrap(math.atan2(u.z - T.pz, u.x - T.px) - base) } end
    table.sort(L, function(p, q) if p.a ~= q.a then return p.a < q.a end return p.u.uid < q.u.uid end)      -- (in angle order: nobody crosses)
    for i, q in ipairs(L) do
        local u = q.u
        Target(S, u.uid, T.uid)
        local ga = base + (#L > 1 and (i - 1) / (#L - 1) * wide - wide / 2 or 0)
        if (g.orbit or 0) == 1 then ga = ga + 0.5 * math.sin(f / 12 + i) end
        local x, z
        local hp = Spring.GetUnitHealth(u.uid) or 0
        if (g.hurt or 0) == 1 and hp < u.s.hp * 0.9 and #mine > 2 then
            local a = math.atan2(u.z - T.pz, u.x - T.px)
            x, z = T.px + math.cos(a) * (T.s.range_g + 150), T.pz + math.sin(a) * (T.s.range_g + 150)
        elseif sqrt((u.x - T.px) ^ 2 + (u.z - T.pz) ^ 2) > rIn + 120 then x, z = T.px + math.cos(ga) * rIn, T.pz + math.sin(ga) * rIn
        else x, z = Around(u.x, u.z, T.px, T.pz, rIn, ga) end
        Order(c, f, u.uid, CMD_MOVE, x, z)
    end
end

local function Run(c, f, S, mine, foes)
    M.D = M.D or VFS.Include("LuaUI/Widgets/bar_framework/dodge.lua")
    S.side, S.trips, S.inR = S.side or {}, S.trips or 0, S.inR or 0
    local fl = {}
    for _, e in ipairs(foes) do
        local vx, _, vz = Spring.GetUnitVelocity(e.uid)
        fl[#fl + 1] = { x = e.x, z = e.z, vx = vx or 0, vz = vz or 0, r = e.s.range_g, v = e.s.speed }
    end
    for _, u in ipairs(mine) do
        local side = S.side[u.uid] or (u.x < c.cx and 1 or -1)
        local gx, gz = c.cx + side * 700, c.cz
        if S.cfg.at then gx, gz = 0, 0; for _, e in ipairs(foes) do gx, gz = gx + e.x / #foes, gz + e.z / #foes end end      -- (cfg.at: the goal is the enemy itself)
        if math.abs(u.x - gx) < 150 and math.abs(u.z - gz) < 400 then S.trips = S.trips + 1; side = -side; gx = c.cx + side * 700 end
        S.side[u.uid] = side
        for _, e in ipairs(foes) do if (u.x - e.x) ^ 2 + (u.z - e.z) ^ 2 < e.s.range_g ^ 2 then S.inR = S.inR + (S.cfg.hz or 3) / 30; break end end
        local x, z
        if (S.cfg.dodge or 1) == 1 then
            local vx, _, vz = Spring.GetUnitVelocity(u.uid)
            local hx, _, hz = Spring.GetUnitDirection(u.uid)
            S.prev = S.prev or {}
            x, z, S.prev[u.uid] = M.D.Steer({ prev = S.prev[u.uid], x = u.x, z = u.z, hx = hx or 1, hz = hz or 0, v = u.s.speed }, gx, gz, fl, S.cfg)
        end
        Order(c, f, u.uid, CMD_MOVE, x or gx, z or gz)
    end
end
local function Bomb(c, f, S, mine, foes)
    S.b, S.passes = S.b or {}, S.passes or {}
    if not M.bombSaid then
        M.bombSaid = true
        local w = WeaponDefs[UnitDefs[mine[1].def].weapons[1].weaponDef]
        Say("BOMB facts: dmg %s burst %s rate %s salvo-delay %s projectiles %s aoe %s edge %s reload %s", tostring(w.damages[0]), tostring(w.salvoSize), tostring(w.burstRate),
            tostring(w.salvoDelay), tostring(w.projectiles), tostring(w.damageAreaOfEffect), tostring(w.edgeEffectiveness), tostring(w.reload))
    end
    for i, u in ipairs(mine) do
        local b = S.b[u.uid] or { n = 0 }
        S.b[u.uid] = b
        if not b.idle then b.idle = true; Spring.GiveOrderToUnit(u.uid, CMD.FIRE_STATE, { S.cfg.fire or 0 }, {}); Spring.GiveOrderToUnit(u.uid, CMD.IDLEMODE, { S.cfg.land or 1 }, {}) end   -- (hold fire: on fire at will an idle bomber attacks again by itself a few frames after the STOP and never brakes; land when idle: it brakes)
        M.bombOf = M.bombOf or {}; M.bombOf[u.uid] = b
        M.dbg = S.cfg.dbg
        if M.dbg and b.drop and (f - b.drop) % 6 == 0 then local vx, _, vz = Spring.GetUnitVelocity(u.uid); local x, y, z = Spring.GetUnitPosition(u.uid); Say("BV %d f=%d +%d v=%.2f y=%.0f n=%d", u.uid, f, f - b.drop, sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2), y, (Spring.GetUnitCurrentCommand and Spring.GetUnitCurrentCommand(u.uid)) or -1) end
        if b.drop and f - b.drop == 40 then local vx, _, vz = Spring.GetUnitVelocity(u.uid); b.v40 = sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2) end
        local T
        for _, e in ipairs(foes) do local d = (e.x - u.x) ^ 2 + (e.z - u.z) ^ 2; if not T or d < T.d then T = { e = e, d = d } end end
        local hpB = 0
        for _, e in ipairs(foes) do hpB = hpB + (Spring.GetUnitHealth(e.uid) or 0) end
        local _, ready, reload = Spring.GetUnitWeaponState(u.uid, 1)
        if b.reload and reload and reload > b.reload + 5 then                       -- (its bombs are falling)
            b.drop, b.n, b.hp0 = f, b.n + 1, hpB; b.vd = 0
            local vx, _, vz = Spring.GetUnitVelocity(u.uid)
            Say("BOMB %s drop f=%d reload=%d dist=%.0f v=%.1f", S.cfg.stop and "stop" or "plain", f - S.t0, reload - f, sqrt(T.d), sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2))
        end
        b.reload = reload
        local s = S.cfg.stop
        if b.drop and s and not b.stopped and f >= b.drop + s then
            Spring.GiveOrderToUnit(u.uid, CMD.STOP, {}, {}); b.stopped = f
        elseif b.drop and f - b.drop >= (s and s + (S.cfg.len or 4) or 60) and not b.moved then
            local vx, _, vz = Spring.GetUnitVelocity(u.uid)
            local x, z = u.x + (u.x - (b.sx or c.ax)) * 0.5, u.z
            Spring.GiveOrderToUnit(u.uid, CMD_MOVE, { x, Gy(x, z), z }, {}); b.moved = f
        elseif b.drop and f - b.drop >= 90 then
            S.passes[#S.passes + 1] = math.floor(b.hp0 - hpB + 0.5)
            S.arr = S.arr or {}; S.arr[#S.arr + 1] = string.format("%s-%s v%.1f", tostring(b.arr), tostring(b.arrM), b.v40 or 0); b.arr, b.arrM = nil, nil
            b.drop, b.stopped, b.moved, b.t = nil, nil, nil, nil
        elseif not b.drop and b.t ~= T.e.uid then
            b.t, b.sx = T.e.uid, u.x
            Spring.GiveOrderToUnit(u.uid, CMD_ATTACK, { T.e.x, Gy(T.e.x, T.e.z), T.e.z }, {})
        end
    end
end

-- "bmic": the bot's own pass (bar_framework/bomb_micro.lua): cfg.stop, cfg.dir (degrees off the straight line in; nil = straight), cfg.arrive; every bomber at the
-- same target (cfg.same = 1) or each its own.  One pass each, then again.  Row passes = side b buildings killed + health taken, per round
local function Bmic(c, f, S, mine, foes)
    M.BM = M.BM or VFS.Include("LuaUI/Widgets/bar_framework/bomb_micro.lua")
    if not S.bm then
        S.bm = M.BM.New{ cfg = { ARRIVE = S.cfg.arrive, HOLD = S.cfg.hold, RUNUP = S.cfg.runup, AIM = S.cfg.aim }, log = function(uid, r, fr)
            S.arr = S.arr or {}; S.arr[#S.arr + 1] = string.format("v%.1f lag%.0f stop%+d d%.0f/%.0f", r.vd or 0, S.bm.lag, r.stopF and r.drop and r.stopF - r.drop or 99, r.dd or -1, (r.vd or 0) * 66.6 + 45) end }
        S.passes, S.kills = {}, {}
    end
    local hp = 0
    for _, e in ipairs(foes) do hp = hp + (Spring.GetUnitHealth(e.uid) or 0) end
    local busy = false
    for _, u in ipairs(mine) do if S.bm:Busy(u.uid) then busy = true end end
    if not busy and f >= (S.next or 0) then
        if S.hp0 then S.passes[#S.passes + 1] = math.floor(S.hp0 - hp + 0.5); S.kills[#S.kills + 1] = S.n0 - #foes end
        S.hp0, S.n0 = hp, #foes
        local mx, mz = 0, 0
        for _, e in ipairs(foes) do mx, mz = mx + e.x, mz + e.z end
        mx, mz = mx / #foes, mz / #foes
        for i, u in ipairs(mine) do
            local T, bd                                                       -- the building nearest the middle of what is left
            for _, e in ipairs(foes) do local d = (e.x - mx) ^ 2 + (e.z - mz) ^ 2 + e.uid * 1e-4; if not bd or d < bd then T, bd = e, d end end
            local tx, tz, hx, hz = T.x, T.z, nil, nil
            S.tx0, S.tz0 = S.tx0 or mx, S.tz0 or mz
            if S.cfg.dir then
                if #foes > 2 then tx, tz = mx, mz end                              -- the middle of the block
                local a = math.atan2(tz - u.z, tx - u.x); a = (math.cos(a) > 0 and 0 or PI) + S.cfg.dir * PI / 180
                hx, hz = math.cos(a), math.sin(a)
            end
            S.bm:Go(u.uid, tx, tz, { hx = hx, hz = hz, stop = S.cfg.stop == 1 })
        end
    elseif busy then S.next = f + 150 end
    S.bm:Step(f)
    -- where each bomb of the first pass lands: along the flight line from the middle of the block
    S.pr, S.land = S.pr or {}, S.land or {}
    if #S.passes == 0 and Spring.GetProjectilesInRectangle then
        local now = {}
        for _, p in ipairs(Spring.GetProjectilesInRectangle(c.x0, c.z0, c.x1, c.z1, false, true) or {}) do
            local x, y, z = Spring.GetProjectilePosition(p)
            if x then now[p] = { x, z, y } end
        end
        for p, q in pairs(S.pr) do
            if not now[p] then S.land[#S.land + 1] = string.format("%d,%d", floor((q[1] - S.tx0) * (c.sc.west and 1 or -1) + 0.5), floor(q[2] - S.tz0 + 0.5)); S.lf0 = S.lf0 or f end
        end
        S.pr = now
    end
end

-- "bsweep" (#185, user 2026-12-24: "bomber coming in from a bunch of diffrent directions to see how consistently it works"): one bomber, already in flight, flies
-- pass after pass at the empty middle of the cell with the bot's own bomb_micro.  Before each pass it is sent to a random point (650-1900 out) and starts from
-- there with the heading it happens to have.  cfg.mode 0 = straight at it (a "single"), 1 = along a given line (a "row"), nil = both in turn; cfg.stop 0 = no stop.
-- One "BSW" row per pass: tt = how far off its nose the target was, wa = world direction of the run (degrees), bombs = along,across from the target
local function Bsweep(c, f, S, u)
    M.BM = M.BM or VFS.Include("LuaUI/Widgets/bar_framework/bomb_micro.lua")
    local x, _, z = Spring.GetUnitPosition(u.uid)
    local vx, _, vz = Spring.GetUnitVelocity(u.uid)
    local h = math.atan2(vz, vx)
    if not S.bm then
        S.bm = M.BM.New{ cfg = { ARRIVE = S.cfg.arrive, HOLD = S.cfg.hold, RUNUP = S.cfg.runup, AIM = S.cfg.aim, LINED = S.cfg.lined }, log = function(uid, r, fr) if S.p then S.p.r = r end end }
        S.pr, S.n = {}, 0
        S.bm:Hold(u.uid)
    end
    local p = S.p
    if not p then
        if not S.wp then
            local a, d = math.random() * 2 * PI, 650 + math.random() * 1250
            S.wp = { x = c.cx + math.cos(a) * d, z = c.cz + math.sin(a) * d, f = f }
            Spring.GiveOrderToUnit(u.uid, CMD_MOVE, { S.wp.x, Gy(S.wp.x, S.wp.z), S.wp.z }, {})
        end
        local rl = Spring.GetUnitWeaponState(u.uid, 1, "reloadState") or 0
        if ((S.wp.x - x) ^ 2 + (S.wp.z - z) ^ 2 < 250 ^ 2 or f - S.wp.f > 600) and rl <= f then
            S.n = S.n + 1
            local mode = S.cfg.mode or S.n % 2
            local to = math.atan2(c.cz - z, c.cx - x)
            local wa = mode == 1 and math.random() * 2 * PI or to
            p = { f = f, mode = mode, wa = wa, tt = Wrap(to - h) * 180 / PI, d = sqrt((c.cx - x) ^ 2 + (c.cz - z) ^ 2), v = sqrt(vx * vx + vz * vz), land = {} }
            S.p, S.wp = p, nil
            S.bm:Go(u.uid, c.cx, c.cz, { hx = mode == 1 and math.cos(wa) or nil, hz = mode == 1 and math.sin(wa) or nil, stop = S.cfg.stop ~= 0 })
        end
    end
    S.bm:Step(f)
    if p then                                                            -- the drop, and when it really slows down after it
        local rl = Spring.GetUnitWeaponState(u.uid, 1, "reloadState") or 0
        local v = sqrt(vx * vx + vz * vz)
        if not p.dropF and p.rl and rl > p.rl + 5 then p.dropF, p.dv, p.dh, p.dx, p.dz = f, v, h, x, z; p.turn = p.lh and Wrap(h - p.lh) * 180 / PI or 0 end
        if p.dropF and not p.brake and v < 0.85 * p.dv then p.brake = f - p.dropF end
        if p.dropF and f - p.dropF == 32 then p.v32 = v end
        p.rl, p.lh = rl, h
    end
    local now = {}
    for _, q in ipairs(Spring.GetProjectilesInRectangle(c.x0, c.z0, c.x1, c.z1, false, true) or {}) do
        local qx, qy, qz = Spring.GetProjectilePosition(q)
        if qx then now[q] = { qx, qz } end
    end
    if p then
        if p.r and p.r.drop and not p.wr then p.wr = math.atan2(vz, vx) end
        for q, l in pairs(S.pr) do if not now[q] then p.land[#p.land + 1] = l end end
        if p.r and not p.done and f - (p.r.stopF or p.r.drop or f) > 100 then p.done = true end
        if not S.bm:Busy(u.uid) and not p.r then p.lost = p.lost or f end      -- (timeout: no log)
        if (p.done and not next(now)) or (p.lost and f - p.lost > 60) then
            local r, l = p.r or {}, {}
            for i, b in ipairs(p.land) do
                local dx, dz = b[1] - c.cx, b[2] - c.cz
                l[i] = string.format("%.0f,%.0f", dx * math.cos(p.wa) + dz * math.sin(p.wa), -dx * math.sin(p.wa) + dz * math.cos(p.wa))
            end
            Say("BSW brake=%d v32=%.1f dir=%.0f turn=%.2f dd=%.0f mode=%d wa=%.0f tt=%.0f d0=%.0f v0=%.1f t=%d stop=%s vd=%.1f lag=%.0f end=%s land=%s", p.brake or 99, p.v32 or -1, (p.dh or 0) * 180 / PI % 360, p.turn or 0, p.dx and sqrt((p.dx - c.cx) ^ 2 + (p.dz - c.cz) ^ 2) or -1, p.mode, p.wa * 180 / PI % 360, p.tt, p.d, p.v, f - p.f,
                r.stopF and r.drop and tostring(r.stopF - r.drop) or "none", r.vd or 0, S.bm.lag, p.lost and "timeout" or "ok", table.concat(l, ";"))
            S.p = nil
        end
    end
    S.pr = now
end

-- the bot's wing through the real army_broker; what it knows = every enemy (the arena shows all)
local function Wing(c, f, S, bw, foes)
    if not S.sw then
        M.broker = M.broker or VFS.Include("LuaUI/Widgets/bar_framework/army_broker.lua")
        local st = {}
        for k, v in pairs(S.cfg) do if k:upper() == k then st[k] = v end end
        local function AA(d) local s = Info(d); return s.dps_a > 0 and s.range_a > 500 end
        local recs = {}
        S.recs = recs
        S.sw = VFS.Include("LuaUI/Widgets/bar_framework/defence/stun_wing.lua").New{ ARMY = M.broker, raidAt = function()
                local x, z, n = 0, 0, 0
                for _, u in ipairs(Alive(c, "a")) do if u.s.name ~= "corbw" then local ux, _, uz = Spring.GetUnitPosition(u.uid); x, z, n = x + ux, z + uz, n + 1 end end
                if n > 0 then return x / n, z / n end
            end, allyID = Spring.GetUnitAllyTeam(bw[1].uid),
            EI = { ArmedRecords = function() return S.recs end, Records = function() return {} end }, cfg = { STRIKE = st },
            UQ = { is_mobile = function(d) return not Info(d).static end, is_dedicated_aa = AA } }
    end
    if (f - S.t0) % 15 == 0 then
        S.recs = {}
        for i, e in ipairs(foes) do
            local d = UnitDefs[e.def]
            S.recs[i] = { uid = e.uid, defID = e.def, x = e.x, z = e.z, frame = f, c = { mobile = not e.s.static, air = d.canFly, hitsAir = e.s.dps_a > 0, value = (d.metalCost or 0) + (d.energyCost or 0) / 70 } }
        end
        local ids = {}
        for i, u in ipairs(bw) do ids[i] = u.uid end
        S.sw.Plan(f, ids, {}, c.ax, c.cz)
        for _, u in ipairs(bw) do
            if not S.sw.Out(u.uid) then M.broker.Claim(M.broker.PRIO.HOME_GUARD, u.uid, { role = "DEF_AIR", cmd = CMD_MOVE, x = (S.sw.follow[u.uid] or {}).x or c.ax, z = (S.sw.follow[u.uid] or {}).z or c.cz }, f) end
        end
    end
    S.sw.Fly(f)
end

function M.Step(c, f)
    local S = c.skirm
    local mine, foes = Alive(c, "a"), Alive(c, "b")
    if #mine == 0 or #foes == 0 then return end
    for _, l in ipairs({ mine, foes }) do for _, u in ipairs(l) do local x, _, z = Spring.GetUnitPosition(u.uid); u.x, u.z = x, z end end
    local function Near(u, l)
        local b, bd
        for _, e in ipairs(l) do local d = (e.x - u.x) ^ 2 + (e.z - u.z) ^ 2; if not bd or d < bd then b, bd = e, d end end
        return b
    end
    if S.name == "wing" then                                           -- (the Shurikens apart from the ground units)
        local bw, gr = {}, {}
        for _, u in ipairs(mine) do if u.s.name == "corbw" then bw[#bw + 1] = u else gr[#gr + 1] = u end end
        local n = 0
        for _, e in ipairs(foes) do if Spring.GetUnitIsStunned(e.uid) then n = n + 1 end end
        S.stunS = (S.stunS or 0) + n / #foes / 30
        if not S.quiet then S.quiet = true; for _, u in ipairs(bw) do Spring.GiveOrderToUnit(u.uid, CMD.FIRE_STATE, { 0 }, {}) end end      -- (they stun only what they are sent at)
        if #bw > 0 and S.cfg.hold0 ~= 1 then Wing(c, f, S, bw, foes) end
        mine = gr
        if #gr == 0 then return end
    end
    if (f - S.t0) % 30 == 0 and c.sc.foe_ctl ~= "hold" then
        for _, e in ipairs(foes) do local u = Near(e, mine); Order(c, f, e.uid, CMD_FIGHT, u.x, u.z) end      -- (the same order rule as ours)
    end
    if S.name == "wing" and S.cfg.g == 1 then
        if (f - S.t0) % 30 == 0 then for _, u in ipairs(mine) do local e = Near(u, foes); Order(c, f, u.uid, CMD_FIGHT, e.x, e.z) end end
        return
    end
    if (f - S.t0) % (S.cfg.hz or ((S.name == "bomb" or S.name == "bmic" or S.name == "bsweep") and 1) or (S.name == "ring" and 15) or ((S.name == "pile" or S.name == "line") and 6) or (S.name == "fight" and 30) or 3) ~= 0 then return end
    if S.name == "run" then Run(c, f, S, mine, foes)
    elseif S.name == "bsweep" then Bsweep(c, f, S, mine[1])
    elseif S.name == "bmic" then Bmic(c, f, S, mine, foes)
    elseif S.name == "bomb" then Bomb(c, f, S, mine, foes)
    elseif S.name == "fight" then for _, u in ipairs(mine) do local e = Near(u, foes); Order(c, f, u.uid, CMD_FIGHT, e.x, e.z) end
    elseif S.name == "ring" then Ring(c, f, S, mine, foes)
    elseif S.name == "pile" then Pile(c, f, S, mine, foes)
    elseif S.name == "line" then Line(c, f, S, mine, foes)
    elseif S.name == "swarm" or (S.name == "wing" and S.cfg.g ~= 1) then Swarm(c, f, S, mine, foes)
    else Pincer(c, f, S, mine, foes) end
end

function M.Row(c, f)
    local S = c.skirm
    local nB = 0; for _ in pairs(S.passes or {}) do nB = nB + 1 end
    return { npass = nB, ctl = S.name, cfg = S.cfg, us = c.sc.us, foe = c.sc.foe, go = S.go and (S.go - S.t0) / 30 or -1, orders = S.nOrd, lag = S.lagN > 0 and S.lagS / S.lagN or -1,
             mult_s = S.multSN > 0 and S.multS / S.multSN or 0, hits_s = S.multSN, mult_l = S.multLN > 0 and S.multL / S.multLN or 0, hits_l = S.multLN,
             trips = S.trips, in_range_s = S.inR, passes = S.passes, arr = S.arr, kills = S.kills, land = S.land, stun_s = S.stunS, wing = S.sw and S.sw.Stats() or nil, alive_b = #Alive(c, "b"), hp0 = S.hp0 }
end
return M
