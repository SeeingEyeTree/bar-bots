-- bar_framework/war_state.lua  (2026-12-25: the shared picture of our own side, the operations board, and the one go / wait / no decision)
-- User: "make sure they share state ... brutes did not know they had [Banishers] with them so they did not go in ... the ground army did not go in
-- when the shurikens were going in.  Most things also don't know about the static defense that the forward cons make.  The decision making process
-- for everything needs to be shared ... Everything is fighting single battles instead of together."
-- Before this every system judged a fight by the units it owns.  Three parts, one instance per team (state in WG.WarState, so every widget shares it):
--   1. FORCES   every finished armed unit of ours, WHOEVER owns it (read from the engine, so a new system's units are in it by themselves): ground,
--               air, static (the forward cons' included), commander; value, place, where its owner is sending it (army_broker).
--   2. OPS      the operations board: each fighting system posts what it is doing (W.Post) and drops it when done; a post dies by itself after TTL.
--   3. DECIDE   W.Allies = who fights beside me there, in time; W.Decide = "go" (we win with what is there in time), "wait" (we win once the others
--               committed to it arrive), "no".  W.Objective() = the one target the strike forces lean on.
--
-- THE RULE FOR A NEW SYSTEM (tests/check_war_state.py fails without it): a system that sends fighting units POSTS an op while it does, and asks
-- W.Allies / W.Decide (never its own units' value alone) before it goes in, holds or turns away.
--
--   local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)     -- the widget's WG, passed in: a module has no bare WG in a real game
--   W.Setup{ teamID, ARMY, EI, UQ, cfg }   W.Step(frame)                           -- one widget does this (unit_runtime WAR / spots army.lua)
--   W.On() -> true once Setup ran (an off bot: every query below answers "nobody there")
--   W.Post(key, { owner, domain = "ground"|"air"|"static", phase = "form"|"go"|"fight"|"hold"|"back", x, z, tx, tz, value, speed, units = {[uid]=..} }, frame)
--   W.Drop(key)     W.Ops() -> { [key] = op }
--   W.Near(x, z, r) -> { ground, air, static, staticAA, com }  (values)
--   W.StaticCover(x, z) -> value of our ground-hitting static whose guns reach (x, z), and what is being put up there
--   W.Allies(frame, { key, mine = fn(uid), x, z, tx, tz, eta }) -> value, { near, coming, static, air, airIn, committed }
--   W.Decide(frame, { ... Allies' fields, value, def, ratio }) -> "go"|"wait"|"no", total, parts
--   W.Pull(x, z, domain) -> x a target is worth because others go there     W.StrikeNear(x, z, r) -> value of ground strikes there
--   W.Objective() -> { x, z, value, def, joint, f } or nil    W.OnObjective(x, z) -> bool
local LOG = VFS.Include("LuaUI/Widgets/bar_framework/log.lua")

local M = {}

M.CFG = {
    TTL        = 90,      -- frames a post lives without being posted again
    CELL       = 512,     -- bucket grid
    NEAR_R     = 900,     -- units this close to a group fight beside it (when they are not going somewhere else)
    FIGHT_R    = 900,     -- a target this close to them: units that hold a post fight there too
    AWAY       = 600,     -- a unit whose operation's target is this much further from the target than the unit is now is leaving
    TOWARD     = 150,     -- a unit with no operation counts only while its own order takes it at least this much nearer the target ...
    ESCORT     = "^SUP_", -- ... or its role says it goes with a group (army_groups' support elements: Banishers, Tzars, Lashers)
    JOIN_R     = 1100,    -- ops whose targets are this close together are one attack
    JOIN_S     = 10,      -- s: an ally that arrives at most this much after us is there in time
    STATIC_K   = 2.0,     -- metal value of static x this (defence_interrupts STATIC_WORTH)
    STATIC_PAD = 100, STATIC_FAR = 3000,     -- a gun covers a point its range + this reaches
    AIR_K      = 0.5,     -- value of an air strike landing on the same target (it stuns / kills, it does not hold ground)
    RATIO      = 1.3,     -- W.Decide: go at RATIO x the defence (click_army TIME_DEF RATIO)
    HOLD_ROLES = { DEF_WALL = true, ANCHOR = true, HOME_GUARD = true, HOME_RETURN = true, LINE = true, MUSTER = true, RETREAT = true, COVER = true, SUP_T1STOP = true,
                   AA_SCREEN = true, RADAR = true, PICKET = true },    -- army_broker roles that stay at a post / go home: allies only right at the target
    -- the shared objective
    OBJ_W      = 2.0,     -- a target at the shared objective is worth this x to every strike force
    ARM_W      = 1.5,     -- a target the other arm (air / ground) is striking now is worth this x
    OBJ_EVERY  = 150,     -- frames between looks
    OBJ_REACH  = 6000,    -- strike ops within this of a candidate could join
    OBJ_HOLD_S = 60,      -- an objective is kept this long while it can be won (no flip-flop)
    OBJ_FAIL_S = 60,      -- an objective that was given up is not taken again for this long
    OBJ_MAX_S  = 180,     -- nothing came of it after this long: give it up
    OBJ_SWITCH = 1.5,     -- another candidate must score this much better to replace a held one
    LOG_EVERY  = 900,
}

local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
M.Dist = Dist

local function New()
    local C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    local W = { cfg = C }
    local E = nil                                        -- Setup's environment
    local ops, opOf, opF = {}, {}, -1                    -- [key] = op; [uid] = op (rebuilt with the picture)
    local list, grid, pool = {}, {}, {}
    local objective, failed = nil, {}
    local defOf = {}                                     -- [defID] = { kind, v, r, sp } or false
    local candFns = {}
    local lastLog = -1e9

    -- what a def is to a fight: a worker, a scout without a gun ... = false
    local function DefRec(defID)
        local r = defOf[defID]
        if r ~= nil then return r end
        local d, UQ = UnitDefs[defID], E.UQ
        r = false
        if d and not (d.customParams and d.customParams.iscommander) then
            local gnd, air = UQ.can_hit_ground(defID), UQ.can_hit_air(defID)
            if gnd or air then
                local range = 0
                for _, w in ipairs(d.weapons or {}) do
                    local wd = WeaponDefs and w.weaponDef and WeaponDefs[w.weaponDef]
                    if wd then range = math.max(range, wd.range or 0) end
                end
                local v = (d.metalCost or 0) + (d.energyCost or 0) / 70
                local kind
                if (d.speed or 0) <= 0 then kind = gnd and not UQ.is_dedicated_aa(defID) and "static" or "staticAA"
                elseif UQ.is_air(defID) then kind = "air"
                else kind = gnd and not UQ.is_dedicated_aa(defID) and "ground" or "groundAA" end
                if kind == "static" then v = (d.metalCost or 0) * C.STATIC_K end
                r = { kind = kind, v = v, r = math.max(range, d.maxWeaponRange or 0), sp = math.max(1, d.speed or 1) }
                -- (a nuke silo "reaches" every raid on the map: it counted as guns over each one, so fewer units answered, and made Each scan 72,000 elmos of cells -- 2026-12-24)
                if (d.speed or 0) <= 0 and r.r > C.STATIC_FAR then r = false end
            end
        elseif d then
            r = { kind = "com", v = (d.metalCost or 0) + (d.energyCost or 0) / 70, r = d.maxWeaponRange or 0, sp = math.max(1, d.speed or 1) }
        end
        defOf[defID] = r
        return r
    end

    local function Key(x, z) return math.floor(x / C.CELL) * 4096 + math.floor(z / C.CELL) end

    function W.On() return E ~= nil end

    function W.Setup(o)
        for k, v in pairs(o.cfg or {}) do
            if M.CFG[k] == nil then Spring.Echo("[CFG] war_state: option '" .. tostring(k) .. "' is not an option (typo?)") end
            C[k] = v
        end
        E = { teamID = o.teamID, ARMY = o.ARMY, EI = o.EI, UQ = o.UQ or VFS.Include("LuaUI/Widgets/bar_framework/unit_query.lua"), WG = o.WG }
        defOf = {}
        return W
    end

    -- ── 1. forces ─────────────────────────────────────────────────────────────
    local maxStaticR = 0
    local function Rebuild(frame)
        opOf = {}
        for _, op in pairs(ops) do if op.units then for uid in pairs(op.units) do opOf[uid] = op end end end
        for _, b in pairs(grid) do for i = #b, 1, -1 do b[i] = nil end end
        for i = #list, 1, -1 do list[i] = nil end
        maxStaticR = 0
        local snap = E.UQ.snapshot(E.teamID)
        for _, uid in ipairs(snap.ids) do
            local dr = DefRec(snap.defOf[uid])
            if dr then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x and not Spring.GetUnitIsBeingBuilt(uid) then
                    local e = pool[uid]
                    if not e then e = { uid = uid }; pool[uid] = e end
                    e.x, e.z, e.kind, e.v, e.r, e.sp, e.f = x, z, dr.kind, dr.v, dr.r, dr.sp, frame
                    local duty = E.ARMY and E.ARMY.Duty and E.ARMY.Duty(uid)
                    e.role, e.tx, e.tz = duty and duty.role, duty and duty.tx, duty and duty.tz
                    e.op = opOf[uid]
                    list[#list + 1] = e
                    if e.kind == "static" and e.r > maxStaticR then maxStaticR = e.r end
                    local k = Key(x, z)
                    local b = grid[k]
                    if not b then b = {}; grid[k] = b end
                    b[#b + 1] = e
                end
            end
        end
        for uid, e in pairs(pool) do if e.f ~= frame then pool[uid] = nil end end
        W.frame = frame
    end

    -- calls fn(entry, distance) for every unit of ours within r
    local function Each(x, z, r, fn)
        local r2 = r * r
        for i = math.floor((x - r) / C.CELL), math.floor((x + r) / C.CELL) do
            for j = math.floor((z - r) / C.CELL), math.floor((z + r) / C.CELL) do
                local b = grid[i * 4096 + j]
                if b then
                    for n = 1, #b do
                        local e = b[n]
                        local dx, dz = e.x - x, e.z - z
                        local d2 = dx * dx + dz * dz
                        if d2 <= r2 then fn(e, math.sqrt(d2)) end
                    end
                end
            end
        end
    end
    W.Each = Each

    function W.Near(x, z, r)
        local s = { ground = 0, groundAA = 0, air = 0, static = 0, staticAA = 0, com = 0 }
        if E and x then Each(x, z, r, function(e) s[e.kind] = s[e.kind] + e.v end) end
        return s
    end

    -- our ground-hitting static whose guns reach (x, z), + what a system posted as going up there ("static" ops)
    function W.StaticCover(x, z)
        if not (E and x) then return 0, 0 end
        local v, coming = 0, 0
        if maxStaticR > 0 then
            Each(x, z, maxStaticR + C.STATIC_PAD, function(e, d) if e.kind == "static" and d <= e.r + C.STATIC_PAD then v = v + e.v end end)
        end
        for _, op in pairs(ops) do
            if op.domain == "static" and Dist(op.tx, op.tz, x, z) <= (op.r or 550) then coming = coming + (op.value or 0) end
        end
        return v, coming
    end

    -- known enemy ground strength at (x, z): static = guns whose range reaches it (x STATIC_K), mobile = units seen in the last `age` s within r
    function W.Foe(frame, x, z, r, age)
        local st, mo = 0, 0
        if not (E and x and E.EI and E.EI.ArmedRecords) then return 0, 0 end
        for _, rec in ipairs(E.EI.ArmedRecords()) do
            local c = rec.c
            if rec.x and c.hitsGnd ~= false and not c.air and not c.aaOnly then
                local d = Dist(rec.x, rec.z, x, z)
                if not c.mobile then if d <= (c.range or 0) + C.STATIC_PAD then st = st + (c.value or 0) * C.STATIC_K end
                elseif not c.scout and d <= r and frame - (rec.frame or 0) <= (age or 20) * 30 then mo = mo + (c.value or 0) end
            end
        end
        return st, mo
    end

    -- known enemy ground strength that can shoot at (x, z), `pad` spare: static (x STATIC_K), units seen in the last `age` s
    function W.FoeReach(frame, x, z, pad, age)
        local st, mo = 0, 0
        if not (E and x and E.EI and E.EI.ArmedRecords) then return 0, 0 end
        for _, rec in ipairs(E.EI.ArmedRecords()) do
            local c = rec.c
            if rec.x and c.hitsGnd ~= false and not c.air and not c.aaOnly and Dist(rec.x, rec.z, x, z) <= (c.range or 0) + (pad or 0) then
                if not c.mobile then st = st + (c.value or 0) * C.STATIC_K
                elseif not c.scout and frame - (rec.frame or 0) <= (age or 20) * 30 then mo = mo + (c.value or 0) end
            end
        end
        return st, mo
    end

    -- ── 2. the operations board ───────────────────────────────────────────────
    function W.Post(key, op, frame)
        if not E then return end
        op.key, op.f, op.x, op.z = key, frame, op.x or op.tx, op.z or op.tz
        op.tx, op.tz = op.tx or op.x, op.tz or op.z
        if not op.x then return end
        op.domain, op.phase, op.value = op.domain or "ground", op.phase or "go", op.value or 0
        ops[key] = op
    end
    function W.Drop(key) ops[key] = nil end
    function W.Ops() return ops end
    local function Going(op) return op.phase == "go" or op.phase == "fight" end

    -- ── 3. decide ─────────────────────────────────────────────────────────────
    -- is this unit beside us part of the attack on (tx, tz)?  Not when it holds a post elsewhere or its owner sends it away from there.
    local function Fights(e, tx, tz)
        local d = Dist(e.x, e.z, tx, tz)
        if d <= C.FIGHT_R then return not (e.op and e.op.phase == "back") and e.role ~= "RETREAT" end
        local eop = e.op and (ops[e.op.key] or e.op)       -- (an operation posted again this tick is a new table)
        if eop then
            if not Going(eop) and eop.phase ~= "form" then return false end
            return Dist(eop.tx, eop.tz, tx, tz) <= d + C.AWAY
        end
        if e.role and C.HOLD_ROLES[e.role] then return false end
        if e.role and e.role:find(C.ESCORT) then return true end
        return e.tx ~= nil and Dist(e.tx, e.tz, tx, tz) <= d - C.TOWARD      -- (a unit standing at the stage or a post is not coming along)
    end

    function W.Allies(frame, q)
        local p = { near = 0, coming = 0, static = 0, air = 0, airIn = false, committed = 0 }
        if not (E and q.x) then return 0, p end
        local tx, tz = q.tx or q.x, q.tz or q.z
        -- q.seen = the parts of an earlier call this tick: who is beside us is the same for every target we weigh
        local counted = q.seen and q.seen.counted or {}    -- [op key] = value already counted beside us
        p.counted = counted
        if q.seen then p.near = q.seen.near else Each(q.x, q.z, C.NEAR_R, function(e)
            if e.kind == "ground" and not (q.mine and q.mine(e.uid)) and not (e.op and e.op.key == q.key) and Fights(e, tx, tz) then
                p.near = p.near + e.v
                if e.op then counted[e.op.key] = (counted[e.op.key] or 0) + e.v end
            end
        end) end
        local eta = q.eta or 0
        for key, op in pairs(ops) do
            if key ~= q.key and Going(op) and op.domain ~= "static" and Dist(op.tx, op.tz, tx, tz) <= C.JOIN_R then
                local left = math.max(0, op.value - (counted[key] or 0))
                local inTime = Dist(op.x, op.z, op.tx, op.tz) / math.max(20, op.speed or 60) <= eta + C.JOIN_S
                if op.domain == "air" then
                    if inTime then p.air, p.airIn = p.air + op.value * C.AIR_K, true end
                else
                    if inTime then p.coming = p.coming + left end
                    p.committed = p.committed + left
                end
            end
        end
        p.static = W.StaticCover(tx, tz)
        return p.near + p.coming + p.static + p.air, p
    end

    function W.Decide(frame, q)
        local v, p = W.Allies(frame, q)
        local need = (q.ratio or C.RATIO) * (q.def or 0)
        local total = (q.value or 0) + v
        if total >= need then return "go", total, p end
        if total - p.coming + p.committed >= need then return "wait", total, p end
        return "no", total, p
    end

    -- how much more a target at (x, z) is worth to a system of `domain` because the others are going there: the shared objective, and (ground <-> air)
    -- a strike of the other arm on its way there.  1 = nobody.
    -- notKey: the asking system's own operation, which does not pull itself
    function W.Pull(x, z, domain, notKey)
        local k = W.OnObjective(x, z) and C.OBJ_W or 1
        for key, op in pairs(ops) do
            if key ~= notKey and op.strike and Going(op) and op.domain ~= (domain or "ground") and Dist(op.tx, op.tz, x, z) <= C.JOIN_R then return k * C.ARM_W end
        end
        return k
    end
    -- Pull for many places at once: the strikes are looked up once -> fn(x, z), good for this step only
    function W.Puller(domain, notKey)
        local at = {}
        for key, op in pairs(ops) do
            if key ~= notKey and op.strike and Going(op) and op.domain ~= (domain or "ground") then at[#at + 1] = op end
        end
        return function(x, z)
            local k = W.OnObjective(x, z) and C.OBJ_W or 1
            for i = 1, #at do if Dist(at[i].tx, at[i].tz, x, z) <= C.JOIN_R then return k * C.ARM_W end end
            return k
        end
    end
    -- the strike forces near (x, z): value of the ground operations fighting there or on their way through (area_defence: a raid is met by them too)
    function W.StrikeNear(x, z, r)
        local v = 0
        for _, op in pairs(ops) do if op.strike and op.domain == "ground" and Going(op) and Dist(op.x, op.z, x, z) <= r then v = v + op.value end end
        return v
    end

    -- ── the shared objective ──────────────────────────────────────────────────
    -- fn(frame) -> { { x, z, value } ... }: a system's idea of what is worth taking (click_army: its best eco / build power targets)
    function W.Candidates(owner, fn) candFns[owner] = fn end
    -- fn(frame, x, z, eta) -> enemy ground defence there (click_army's defence in time; else enemy_intel's threat)
    function W.SetDefence(fn) W.defenceFn = fn end
    local function Defence(frame, x, z, eta)
        if W.defenceFn then return W.defenceFn(frame, x, z, eta) or 0 end
        return E.EI and E.EI.ThreatAt and E.EI.ThreatAt(frame, x, z, "ground") or 0
    end

    local function Score(frame, x, z, value)
        local joint, wd, n = 0, 0, 0
        for _, op in pairs(ops) do
            -- (busy: a strike that will not change its target, e.g. a commander dive, counts only where it goes)
            if op.domain == "ground" and op.strike and op.phase ~= "back" and not (op.busy and Dist(op.tx, op.tz, x, z) > C.JOIN_R) then
                local d = Dist(op.x, op.z, x, z)
                if d <= C.OBJ_REACH then joint, wd, n = joint + op.value, wd + d * op.value, n + 1 end
            end
        end
        if joint <= 0 then return nil end
        local d = wd / joint
        local def = Defence(frame, x, z, d / 60)
        if joint < C.RATIO * def then return nil, joint, def end
        return value / (1 + d / 4000) / (1 + def / joint), joint, def, n
    end

    local function Bad(frame, x, z)
        for i = #failed, 1, -1 do
            local b = failed[i]
            if frame > b.untilF then table.remove(failed, i) elseif Dist(b.x, b.z, x, z) <= C.JOIN_R then return true end
        end
        return false
    end
    -- the objective is given up (its attackers found it cannot be won / it is dead): not again for OBJ_FAIL_S
    function W.Fail(frame, why)
        if not objective then return end
        failed[#failed + 1] = { x = objective.x, z = objective.z, untilF = frame + C.OBJ_FAIL_S * 30 }
        Spring.Echo(string.format("[WAR] %d:%02d objective (%d,%d) given up: %s", math.floor(frame / 1800), math.floor(frame / 30) % 60, objective.x, objective.z, why or "?"))
        objective = nil
    end

    local function PickObjective(frame)
        local o = objective
        local cur
        if o then
            if frame - o.f > C.OBJ_MAX_S * 30 then W.Fail(frame, "too long"); o = nil
            else
                cur, o.joint, o.def = Score(frame, o.x, o.z, o.value)
                if not cur then W.Fail(frame, "no longer winnable together"); o = nil
                elseif frame - o.f < C.OBJ_HOLD_S * 30 and not (E.EI and o.uid and E.EI.Records and not E.EI.Records()[o.uid]) then return end
            end
        end
        local best, bs
        for owner, fn in pairs(candFns) do
            for _, c in ipairs(fn(frame) or {}) do
                if c.x and not Bad(frame, c.x, c.z) then
                    local s, joint, def, n = Score(frame, c.x, c.z, c.value or 1)
                    -- (ties: the position decides, so a run is repeatable)
                    if s and (not bs or s > bs or (s == bs and c.x < best.x)) then
                        best, bs = { x = c.x, z = c.z, value = c.value or 1, uid = c.uid, owner = owner, joint = joint, def = def, n = n, f = frame }, s
                    end
                end
            end
        end
        if not best then objective = nil; return end
        local same = o and Dist(o.x, o.z, best.x, best.z) <= C.JOIN_R
        if o and not same and cur and bs < C.OBJ_SWITCH * cur and E.EI and E.EI.Records and (not o.uid or E.EI.Records()[o.uid]) then return end
        if same then best.f = o.f else
            Spring.Echo(string.format("[WAR] %d:%02d objective (%d,%d) from %s: value %.0f, defence %.0f, %d strike forces worth %.0f", math.floor(frame / 1800),
                math.floor(frame / 30) % 60, best.x, best.z, best.owner, best.value, best.def, best.n, best.joint))
        end
        objective = best
    end
    function W.Objective() return objective end
    function W.OnObjective(x, z) return objective ~= nil and x ~= nil and Dist(objective.x, objective.z, x, z) <= C.JOIN_R end

    function W.Step(frame)
        if not E then return end
        for key, op in pairs(ops) do if frame - op.f > C.TTL then ops[key] = nil end end
        Rebuild(frame)
        if frame % C.OBJ_EVERY < 30 and frame ~= (W.objF or -1) then W.objF = frame; PickObjective(frame) end
        if LOG.On("WAR") and frame - lastLog >= C.LOG_EVERY then
            lastLog = frame
            local t = { ground = 0, groundAA = 0, air = 0, static = 0, staticAA = 0, com = 0 }
            for _, e in ipairs(list) do t[e.kind] = t[e.kind] + e.v end
            local rows = {}
            for k, op in pairs(ops) do rows[#rows + 1] = string.format("%s:%s/%.0f>%d,%d", k, op.phase, op.value, op.tx, op.tz) end
            table.sort(rows)
            -- together: the share of the strike value that goes where another strike goes too ("fighting single battles" = 0)
            local all, tog = 0, 0
            for k, a in pairs(ops) do
                if a.strike and Going(a) then
                    all = all + a.value
                    for k2, b in pairs(ops) do
                        if k2 ~= k and b.strike and Going(b) and Dist(a.tx, a.tz, b.tx, b.tz) <= C.JOIN_R then tog = tog + a.value; break end
                    end
                end
            end
            Spring.Echo(string.format("[WAR] %d:%02d together %.0f%% | ground %.0f air %.0f static %.0f | ops %s", math.floor(frame / 1800), math.floor(frame / 30) % 60,
                all > 0 and 100 * tog / all or 0, t.ground, t.air, t.static, #rows > 0 and table.concat(rows, " ") or "none"))
        end
    end
    return W
end

-- the team's one war state (WG = the widget's own, passed in); without a WG: a private, switched-off one (every query answers "nobody there")
function M.Get(WG)
    if not WG then return New() end
    local W = rawget(WG, "WarState")                       -- (rawget: in --server single a team's WG falls through to the real one)
    if not W then W = New(); WG.WarState = W end
    return W
end

return M
