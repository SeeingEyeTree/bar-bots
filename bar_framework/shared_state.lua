-- bar_framework/shared_state.lua  (2026-12-25)  WG.Shared: what WE have, where it is, and what each system is doing with it.
-- User: "make sure they share state ... brutes did not know they had [banishers] with them so they did not go in ... the ground army did not go in
-- when the shurikens were going in.  Most things also don't know about the static defense that the forward cons make ... Everything is fighting
-- single battles instead of together to accomplish goals to progress the game."
-- enemy_intel.lua is the shared picture of the ENEMY.  This is the same thing for OUR side: before it, every system compared the enemy with only
-- the units it commands itself.  One instance, made by unit_runtime and published as WG.Shared (macro and lab widgets read it too).
--
-- THE RULE (CLAUDE.md "Shared state"): a system that moves, builds or targets anything PUBLISHES what it is doing (Post / SetGoal; its units and
-- buildings are picked up by themselves) and READS this before it decides (Backing, StaticAt, OpsAt, Pull) instead of counting only its own units.
--
-- 1. FORCES AND STATIC -- nobody has to register them: one walk of unit_query's snapshot every EVERY frames, so a tower a forward con made, a
--    Banisher trailing its Brutes and a unit of a system written tomorrow are all in it.
--      SS.Near(frame, x, z, r, domain, skip) -> value, n     our armed mobile units; domain "ground" | "air"; skip = { [uid] = true } or fn(uid)
--                                                            (units walking home hurt, army_broker role RETREAT, do not count)
--      SS.StaticAt(frame, x, z, channel, pad) -> value, n    our finished armed buildings whose weapon covers the point; channel "ground" | "air"
--      SS.Static(frame) -> { { uid, defID, x, z, r, g, a } }  the list itself (g / a = value vs ground / vs air)
-- 2. OPERATIONS -- every system says what it is at, each time it plans; an op not renewed for TTL frames is gone.
--      SS.Post(frame, owner, { kind, domain, x, z, cx, cz, v, n, eta, state })   owner = "raid:3", "push:1", "bomb", "def_air:main" ...
--          kind: raid | push | bomb | stun | strike | hunt | defend;  domain: "ground" | "air" (aircraft that hit the ground) | "cap" (fighters);  x, z = where it strikes;  cx, cz = where it is now;  v = its value;
--          eta = seconds until it hits (0 = in it);  state: "form" (gathering: nobody counts on it) | "go"
--      SS.Drop(owner)   SS.Ops(frame) -> { op... }
--      SS.OpsAt(frame, x, z, r, o) -> value, n               o = { skip = owner, domain, within = s, here = false (leave out ops already standing there) }
-- 3. THE GOAL -- one objective for everybody (goal_system.lua picks it).
--      SS.SetGoal(frame, { kind, x, z, value })   SS.Goal(frame) -> goal | nil
-- 4. DECISIONS -- the same arithmetic for every system.
--      SS.Backing(frame, { x, z, tx, tz, eta, owner, skip }) -> value   what fights beside a force at (x, z) that means to fight at (tx, tz):
--          at the spot (within HERE_R): every friendly ground unit near + our static covering it + air strikes landing; on the way: the operations
--          that reach the same place by the time it does.  Add it to your own value, then compare with the enemy's.
--      SS.Pull(frame, x, z, domain) -> factor >= 1           for scoring targets: closer to the goal / to where the OTHER arm ("air" | "ground") strikes
--      SS.Changed(what)                                      count a decision that came out differently because of the shared state
-- unit_runtime SHARED_STATE: nil = published, but no decision uses it (SS.on false); true or a table of CFG keys = the systems decide with it.
-- [OPS] row once a minute: the goal, the operations, and the changed decisions -- the measure (tracking_log #19).
local M = {}

M.CFG = {
    EVERY   = 15,      -- frames between walks of our units (2 Hz)
    TTL     = 120,     -- frames an op / the goal's owner may go without renewing it
    GOAL_TTL = 900,
    CELL    = 800,
    NEAR_R  = 1200,    -- Backing: friends this close to the fight are in it
    BEHIND_R = 2500,   -- click_army: a group's own units this close behind its core fight with it (Banishers trailing the Brutes)
    HERE_R  = 900,     -- Backing: a force this close to its target is at it
    OP_R    = 1000,    -- two operations with targets this close hit the same place
    LATE_S  = 12,      -- ... and one arriving this many seconds after us still counts (click_army's own KILL_S is 15)
    AIR_W   = 0.7,     -- an air strike's value in a ground fight (it stuns / kills but does not hold ground).  First guess
    STATIC_W = 2.0,    -- our static defence counts this x its cost (defence_interrupts' STATIC_WORTH)
    GOAL_W  = 0.3,     -- Pull: a target at the goal scores x(1 + this), fading to x1 at GOAL_R
    GOAL_R  = 2500,
    PULL_W  = 0.5,     -- Pull: ... where the other arm is striking, fading to x1 at PULL_R
    PULL_R  = 1800,
    DEF_STATIC_MAX = 0.6,   -- area_defence: our towers cover at most this share of a threat's need (units still come for the rest)
    LOG_EVERY = 1800,
}
M.on = false           -- decisions use it (SHARED_STATE set)

local C = M.CFG
local UQ, ARMY, teamID
local S

local function Fresh()
    return { f = -1e9, cells = {}, static = {}, ops = {}, goal = nil, changed = {}, logF = 0 }
end
S = Fresh()

function M.Init(o)
    UQ, ARMY, teamID = o.UQ, o.ARMY, o.teamID
    if type(o.cfg) == "table" then
        for k, v in pairs(o.cfg) do
            if C[k] == nil then Spring.Echo("[CFG] shared_state: '" .. tostring(k) .. "' is not an option (typo?)") end
            C[k] = v
        end
    end
    M.on = o.cfg and true or false
    S = Fresh()
end

-- ── forces and static ─────────────────────────────────────────────────────────
-- per def: nil-able record { air, static, g, a, r }; false = not a fighting unit
local info = {}
local function Info(defID)
    local i = info[defID]
    if i ~= nil then return i end
    i = false
    local d = UnitDefs[defID]
    if d and UQ.has_weapons(defID) and not UQ.is_factory(defID) and not UQ.is_commander(defID) then
        local v = (d.metalCost or 0) + (d.energyCost or 0) / 70
        local static = not UQ.is_mobile(defID)
        if static or not (UQ.is_builder(defID) or UQ.is_scout(defID)) then
            i = { static = static, air = UQ.is_air(defID) and true or false, r = UQ.max_weapon_range(defID) or 0,
                  g = UQ.can_hit_ground(defID) and v or 0, a = UQ.can_hit_air(defID) and v or 0 }
        end
    end
    info[defID] = i
    return i
end

local function Refresh(frame)
    if frame - S.f < C.EVERY and frame >= S.f then return end
    S.f = frame
    local cells, static = {}, {}
    local snap = UQ.snapshot(teamID)
    local cell = C.CELL
    for _, uid in ipairs(snap.ids) do
        local defID = snap.defOf[uid]
        local i = Info(defID)
        if i and not (Spring.GetUnitIsBeingBuilt and Spring.GetUnitIsBeingBuilt(uid)) then
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then
                if i.static then static[#static + 1] = { uid = uid, defID = defID, x = x, z = z, r = i.r, g = i.g, a = i.a }
                else
                    local k = math.floor(x / cell) * 65536 + math.floor(z / cell)
                    local l = cells[k]
                    if not l then l = {}; cells[k] = l end
                    l[#l + 1] = { uid = uid, x = x, z = z, air = i.air, v = i.g }
                end
            end
        end
    end
    S.cells, S.static = cells, static
end

function M.Near(frame, x, z, r, domain, skip)
    Refresh(frame)
    local air, fn = domain == "air", type(skip) == "function" and skip or nil
    local set = not fn and skip or nil
    local cell, r2 = C.CELL, r * r
    local v, n = 0, 0
    for ix = math.floor((x - r) / cell), math.floor((x + r) / cell) do
        for iz = math.floor((z - r) / cell), math.floor((z + r) / cell) do
            local l = S.cells[ix * 65536 + iz]
            if l then
                for q = 1, #l do
                    local u = l[q]
                    if u.air == air and u.v > 0 and (u.x - x) ^ 2 + (u.z - z) ^ 2 <= r2 and not (set and set[u.uid]) and not (fn and fn(u.uid))
                       and not (ARMY and ARMY.RoleOf(u.uid) == "RETREAT") then
                        v, n = v + u.v, n + 1
                    end
                end
            end
        end
    end
    return v, n
end

function M.Static(frame) Refresh(frame); return S.static end
function M.StaticAt(frame, x, z, channel, pad)
    Refresh(frame)
    local key, v, n = (channel == "air") and "a" or "g", 0, 0
    pad = pad or 0
    for _, t in ipairs(S.static) do
        if t[key] > 0 and (t.x - x) ^ 2 + (t.z - z) ^ 2 <= (t.r + pad) ^ 2 then v, n = v + t[key], n + 1 end
    end
    return v, n
end

-- ── operations ────────────────────────────────────────────────────────────────
function M.Post(frame, owner, op)
    if not (op and op.x and op.z) then S.ops[owner] = nil; return end
    op.owner, op.f = owner, frame
    op.state, op.domain, op.v, op.eta = op.state or "go", op.domain or "ground", op.v or 0, op.eta or 0
    S.ops[owner] = op
end
function M.Drop(owner) S.ops[owner] = nil end
local function Live(frame, op) return frame - op.f <= C.TTL and frame >= op.f end
function M.Ops(frame)
    local out = {}
    for owner, op in pairs(S.ops) do
        if Live(frame, op) then out[#out + 1] = op else S.ops[owner] = nil end
    end
    table.sort(out, function(a, b) return a.owner < b.owner end)
    return out
end
function M.OpsAt(frame, x, z, r, o)
    o = o or {}
    local v, n, r2 = 0, 0, r * r
    for _, op in pairs(S.ops) do
        if op.owner ~= o.skip and op.state ~= "form" and Live(frame, op) and (not o.domain or op.domain == o.domain)
           and (op.x - x) ^ 2 + (op.z - z) ^ 2 <= r2 and not (o.within and op.eta > o.within)
           and not (o.here == false and op.cx and (op.cx - x) ^ 2 + (op.cz - z) ^ 2 <= r2) then
            v, n = v + op.v, n + 1
        end
    end
    return v, n
end

-- ── the goal ──────────────────────────────────────────────────────────────────
function M.SetGoal(frame, g)
    if g then g.f = frame end
    S.goal = g
end
function M.Goal(frame)
    local g = S.goal
    if g and frame - g.f <= C.GOAL_TTL then return g end
    return nil
end

-- ── decisions ─────────────────────────────────────────────────────────────────
function M.Backing(frame, o)
    local tx, tz = o.tx or o.x, o.tz or o.z
    local eta = (o.eta or 0) + C.LATE_S
    local v = C.AIR_W * M.OpsAt(frame, tx, tz, C.OP_R, { skip = o.owner, domain = "air", within = eta })
    if (tx - o.x) ^ 2 + (tz - o.z) ^ 2 <= C.HERE_R * C.HERE_R then
        v = v + M.Near(frame, tx, tz, C.NEAR_R, "ground", o.skip) + C.STATIC_W * M.StaticAt(frame, tx, tz, "ground")
        v = v + M.OpsAt(frame, tx, tz, C.NEAR_R, { skip = o.owner, domain = "ground", within = eta, here = false })
    else
        v = v + M.OpsAt(frame, tx, tz, C.OP_R, { skip = o.owner, domain = "ground", within = eta })
    end
    return v
end

function M.Pull(frame, x, z, domain)
    local w = 0
    local g = M.Goal(frame)
    if g then w = C.GOAL_W * math.max(0, 1 - math.sqrt((g.x - x) ^ 2 + (g.z - z) ^ 2) / C.GOAL_R) end
    for _, op in pairs(S.ops) do
        if op.domain == domain and op.state ~= "form" and op.kind ~= "defend" and op.kind ~= "stun" and Live(frame, op) then
            w = math.max(w, C.PULL_W * math.max(0, 1 - math.sqrt((op.x - x) ^ 2 + (op.z - z) ^ 2) / C.PULL_R))
        end
    end
    return 1 + w
end

function M.Changed(what) S.changed[what] = (S.changed[what] or 0) + 1 end
function M.ChangedCounts() return S.changed end

-- ── the row ───────────────────────────────────────────────────────────────────
function M.Log(frame)
    if frame - S.logF < C.LOG_EVERY then return end
    S.logF = frame
    local parts = {}
    for _, op in ipairs(M.Ops(frame)) do
        parts[#parts + 1] = string.format("%s%s %.0f@(%d,%d) %ds", op.owner, op.state == "form" and "(form)" or "", op.v, op.x, op.z, math.floor(op.eta))
    end
    local ch, g = {}, M.Goal(frame)
    for k, n in pairs(S.changed) do ch[#ch + 1] = k .. "=" .. n end
    table.sort(ch)
    Spring.Echo(string.format("[OPS] %d:%02d %s goal %s | ops: %s | static %d | changed: %s", math.floor(frame / 1800), math.floor(frame / 30) % 60,
        M.on and "deciding" or "published only", g and string.format("%s (%d,%d)", g.kind or "?", g.x, g.z) or "-",
        #parts > 0 and table.concat(parts, ", ") or "-", #M.Static(frame), #ch > 0 and table.concat(ch, " ") or "-"))
    S.changed = {}
end

return M
