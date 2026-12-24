-- combat_arena/referee.lua -- the arena referee (combat_arena.py injects ARENA below and loads this widget UNSHIMMED, so it has
-- the spectator host's full view and, with godmode, orders both teams' units).
--
-- The map is split into ARENA.cells; each cell runs scenarios one after another from one shared queue:
--   idle -> spawn (/give both sides; a round waits while the game holds > max_units units) -> settle (2 s)
--        -> fight (orders by level; ends when a side is gone, neither side can hurt the other, eco is gone, or fight_s)
--        -> log -> clear (remove every unit: select + /remove leaves no wreck; then air cons area-RECLAIM every wreck,
--           until the cell holds only the features it had at start; the cons are removed the same way) -> idle.
--   A cell that will not clear in CLEAR_LIMIT_S is dead: a {"kind":"dirty"} row, no more rounds there.
-- Kind "field" (2026-12-17): a reclaim-field contest with income, reinforcements, persistent wrecks and rez bots -- combat_arena/field.lua,
--   injected at __FIELD__; `combat_arena.py run --set field --pol ... --pairs ...`.
-- Commanders: the game is neverend and they start in the gap; they are removed on frame 10.
-- Power: without a commander a team has no energy, and energy weapons (Sumo lasers, ...) stop firing after a few shots.  Each team gets
-- POWER (advanced fusions + an energy storage) at ARENA.power -- the point in the gap farthest from every cell (>= ~1800 elmos from any
-- leashed unit; the longest ground weapon in the pool is the Tremor's 1470).  A power building that dies is logged ([ARS] POWER LOST).
--
-- Levels (the same logic drives both sides):
--   1  plain FIGHT at the enemy (attackers in an eco scenario: at the eco), re-issued every 3 s.
--   2  the bot's behaviours through behavior_host (one host per team): range_kite for armed ground units, demon_press for Demons;
--      units no behaviour claims FIGHT as in level 1; plus focus fire (SET_TARGET the lowest-hp enemy in reach, no more units on one
--      target than kill it in ~2 s).
--   3  TOOLS (tools/*.lua, `--set tools|counters`): each unit runs the behaviours its side spec names (spec.beh[name] = {behaviors,
--      cfg}) on a behaviour host of its own cell and team, with a cell-local ctx (NewHost: the calls the behaviours read -- Rank,
--      ThreatAt, Home, ...); units no behaviour claims FIGHT as in level 1; plus focus fire as in level 2.
--      The row also carries the scenario's set / tool_a / tool_b / ref / claim, and each side's beh_claims = {behaviour: units it ever
--      claimed} (0 = the behaviour never acted in the arena).
--
-- Rows (JSON after the tag, parsed by combat_arena.py):
--   [ARD] {"name", "cost", "hp", "speed", "air", "range", "dps_g", "dps_a", "para", "aoe", "vel", "acc", "turn", "mass",
--          "radius", "sight", "wtype", "static"}      per unit type, once
--   [ARENA] {"id", "kind", "level", "cell", "west", "secs", "reason", "a": SIDE, "b": SIDE}
--          SIDE = {"units": {name: n}, "alive": {name: n}, "hp": {name: sum of hp fractions alive}, "cost0", "cost1", "hpcost1",
--                  "static0", "static1", "eco0", "eco1", "dmg_taken", "dmg_dealt"}
--          (cost = metal + energy/70 of mobile units; static = armed buildings; eco = value_weights value of the eco buildings)
--   [ARENA] {"kind": "skip"|"dirty", ...}
--   [ARS] text progress lines.
function widget:GetInfo()
    return { name = "Combat Arena", desc = "arena referee (combat_arena.py)", layer = 100, enabled = true }
end

--[[__ARENA_CONFIG__]]
ARENA = ARENA or { cells = { { 144, 144, 5144, 5144 } }, fight_s = 120, max_units = 2600, scenarios = {} }

local CLEAR_LIMIT_S = 240     -- a cell that is not clean after this long is dead
local SETTLE_F = 60           -- frames between /give and the first order
local ORDER_EVERY = 90        -- level 1 FIGHT refresh
local HOST_EVERY = 10         -- level 2 behaviour tick
local FOCUS_EVERY = 15
local OVERKILL_S = 2
local LEASH_IN = 300          -- units this far inside the cell edge get pulled back
local MARGIN = 500            -- clear / count units and wrecks this far outside the cell too
local MAX_PER_TYPE = 400      -- units of one type on one side (the unit cap)
local CLEANER, CLEANERS = "coraca", 8
local CMD_SET_TARGET = 34923
-- (CONTROL MODES, see ModeOrders: declared here because AssignBehaviours reads it)
local STICKY_K = { sticky2 = 2, sticky6 = 6, sticky_nocap = 1e9, sticky_near = 6 }
local MODES = { move_through = true, move_stop = true, ring_hold = true, move_far_st = true, fight_st = true,
                fight_switch = true, fight_nofocus = true, spread_line = true, holdfire = true, dyn_concave = true, sticky2 = true, sticky6 = true, sticky_nocap = true,
                sticky_near = true }
local STUN                    -- Shurikens against a raid (combat_arena/stun.lua), assigned where __STUN__ is injected below
local SKIRM                   -- small Rascal fights (combat_arena/skirm.lua), assigned where __SKIRM__ is injected below
local FIELD                   -- the reclaim-field contest (combat_arena/field.lua), assigned where __FIELD__ is injected below
local POWER = { corafus = 4, coruwadves = 1 }
local power = {}              -- [uid] = true
local ECO_NAMES = { cormex = true, corwin = true, corvp = true, cornanotc = true, corsolar = true, coradvsol = true,
                    cormoho = true, corfus = true, corlab = true, corap = true }

local VW
do
    local ok, mod = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/value_weights.lua")
    if ok and mod then VW = mod.New() end
end
local BH
do
    local ok, mod = pcall(VFS.Include, "LuaUI/Widgets/bar_framework/behavior_host.lua")
    if ok and mod then BH = mod end
end

-- ---- small helpers --------------------------------------------------------------------------------------------------
local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
local function Say(fmt, ...) Spring.Echo(string.format("[ARS] " .. fmt, ...)) end
local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end

local function J(v)
    local t = type(v)
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "0" end
        if v == floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
        return string.format("%.4g", v)
    elseif t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
    elseif t == "boolean" then return v and "true" or "false"
    elseif t == "table" then
        if #v > 0 or next(v) == nil then
            if next(v) == nil then return "{}" end
            local o = {}
            for i = 1, #v do o[i] = J(v[i]) end
            return "[" .. table.concat(o, ",") .. "]"
        end
        local ks = {}
        for k in pairs(v) do ks[#ks + 1] = tostring(k) end
        table.sort(ks)
        local o = {}
        for _, k in ipairs(ks) do o[#o + 1] = J(k) .. ":" .. J(v[k] == nil and v[tonumber(k)] or v[k]) end
        return "{" .. table.concat(o, ",") .. "}"
    end
    return "null"
end
local function Row(t) Spring.Echo("[ARENA] " .. J(t)) end

local function RemoveUnits(list)
    if #list == 0 then return end
    Spring.SelectUnitArray(list)
    Spring.SendCommands("remove")
    Spring.SelectUnitArray({})
end

-- ---- unit stats -----------------------------------------------------------------------------------------------------
local VTOL_ARMOR = Game and Game.armorTypes and (Game.armorTypes.vtol or Game.armorTypes.VTOL)
local MEQ_E = (ARENA.meq and ARENA.meq.energy_per_metal) or 70      -- metal equivalent (meq.py): energy per metal, build time per metal
local MEQ_BT = (ARENA.meq and ARENA.meq.bt_per_metal) or 1e18
local info = {}            -- [defID] = stats
local said = {}

local function Info(defID)
    local s = info[defID]
    if s then return s end
    local d = UnitDefs[defID]
    if not d then return nil end
    s = { name = d.name, cost = (d.metalCost or 0) + (d.energyCost or 0) / MEQ_E + (d.buildTime or 0) / MEQ_BT, cost70 = (d.metalCost or 0) + (d.energyCost or 0) / 70, hp = d.health or 0,
          speed = d.speed or 0, air = d.canFly and true or false, static = not (d.canMove and (d.speed or 0) > 0),
          range = 0, range_g = 0, range_a = 0, dps_g = 0, dps_a = 0, para = 0, aoe = 0, vel = 0, acc = 0,
          turn = d.turnRate or 0, mass = d.mass or 0, radius = d.radius or 0, sight = d.sightDistance or d.losRadius or 0,
          wtype = "", builder = (d.isBuilder and (d.buildSpeed or 0) > 0) or false, eco = ECO_NAMES[d.name] or false }
    local bestDps = 0
    for _, w in ipairs(d.weapons or {}) do
        local wd = w.weaponDef and WeaponDefs[w.weaponDef]
        if wd then
            local only = w.onlyTargets or {}
            local hitsAir, hitsGnd
            if only.vtol then hitsAir = true else
                hitsAir = not (only.surface or only.notair)
                hitsGnd = wd.canAttackGround ~= false
            end
            if wd.type == "AircraftBomb" or wd.type == "TorpedoLauncher" then hitsAir = false end
            local dm = wd.damages or {}
            local dg = dm.default or dm[0] or 0
            local da = (VTOL_ARMOR and dm[VTOL_ARMOR]) or dg
            local shots = (wd.salvoSize or 1) * (wd.projectiles or 1) / max(0.1, wd.reload or 1)
            local r = wd.range or 0
            if wd.paralyzer then
                s.para = s.para + dg * shots
            else
                if hitsGnd then s.dps_g = s.dps_g + dg * shots; s.range_g = max(s.range_g, r) end
                if hitsAir then s.dps_a = s.dps_a + da * shots; s.range_a = max(s.range_a, r) end
            end
            s.range = max(s.range, r)
            local dps = dg * shots
            if dps > bestDps then
                bestDps = dps
                s.aoe, s.vel, s.acc, s.wtype = wd.damageAreaOfEffect or 0, wd.projectilespeed or 0, wd.accuracy or 0, wd.type or ""
                s.shot = dg
            end
        end
    end
    s.armed = (s.dps_g + s.dps_a + s.para) > 0
    info[defID] = s
    return s
end

local function Announce(defID)
    local s = Info(defID)
    if s and not said[s.name] then
        said[s.name] = true
        Spring.Echo("[ARD] " .. J({ name = s.name, cost = s.cost70, meq = s.cost, hp = s.hp, speed = s.speed, air = s.air, range = s.range,
            range_g = s.range_g, range_a = s.range_a, dps_g = s.dps_g, dps_a = s.dps_a, para = s.para, aoe = s.aoe,
            vel = s.vel, acc = s.acc, turn = s.turn, mass = s.mass, radius = s.radius, sight = s.sight, wtype = s.wtype,
            static = s.static }))
    end
end

-- can a unit of stats s hurt a unit of stats t?
local function CanHurt(s, t)
    if t.air then return s.dps_a > 0 or (s.para > 0) end
    return s.dps_g > 0 or s.para > 0
end

-- ---- cells and scenarios -----------------------------------------------------------------------------------------------
local cells = {}
for i, c in ipairs(ARENA.cells) do
    cells[i] = { i = i, x0 = c[1], z0 = c[2], x1 = c[3], z1 = c[4], cx = (c[1] + c[3]) / 2, cz = (c[2] + c[4]) / 2,
                 state = "boot", base = {} }
end
local queue, qi, finished = ARENA.scenarios or {}, 1, false
local unitCell, unitSide = {}, {}     -- [uid] = cell, "a" | "b"   (fighters only, while a fight runs)
local unitDmg = {}                    -- [uid] = damage taken this fight (capped at max hp)
local hosts = {}
local nFights, startClock = 0, nil

local function CellOf(x, z)
    for _, c in ipairs(cells) do
        if x >= c.x0 - MARGIN and x <= c.x1 + MARGIN and z >= c.z0 - MARGIN and z <= c.z1 + MARGIN then return c end
    end
end
local function UnitsIn(c) return Spring.GetUnitsInRectangle(c.x0 - MARGIN, c.z0 - MARGIN, c.x1 + MARGIN, c.z1 + MARGIN) or {} end
local function FeaturesIn(c)
    local out = {}
    for _, f in ipairs(Spring.GetFeaturesInRectangle(c.x0 - MARGIN, c.z0 - MARGIN, c.x1 + MARGIN, c.z1 + MARGIN) or {}) do
        if not c.base[f] then out[#out + 1] = f end
    end
    return out
end
local function Clamp(c, x, z)
    return max(c.x0 + LEASH_IN, min(c.x1 - LEASH_IN, x)), max(c.z0 + LEASH_IN, min(c.z1 - LEASH_IN, z))
end

-- {name: count} for a side spec {budget, of} (or {units = {...}})
local function Comp(spec)
    if not spec then return {}, nil end
    if spec.units then return spec.units end
    if spec.shares then
        -- a tool side: budget x share / cost of each unit (tool_loader.Comp's rounding)
        local out, any = {}, false
        if (spec.budget or 0) <= 0 then return out end
        for name, share in pairs(spec.shares) do
            local ud = UnitDefNames[name]
            if not ud then return nil, "unknown unit " .. name end
            local n = floor(spec.budget * share / max(1, Info(ud.id).cost) + 0.5)
            if n >= 1 then out[name] = min(MAX_PER_TYPE, n); any = true end
        end
        if not any then return nil, string.format("budget %.0f buys no unit of the tool", spec.budget) end
        return out
    end
    local out, of = {}, spec.of or {}
    if #of == 0 or (spec.budget or 0) <= 0 then return out end
    local share = spec.budget / #of
    for _, name in ipairs(of) do
        local ud = UnitDefNames[name]
        if not ud then return nil, "unknown unit " .. name end
        local s = Info(ud.id)
        local n = floor(share / max(1, s.cost) + 0.5)
        if n < 1 then return nil, string.format("%s costs %.0f > share %.0f", name, s.cost, share) end
        out[name] = (out[name] or 0) + min(MAX_PER_TYPE, n)
    end
    return out
end

local function Count(t) local n = 0; for _, v in pairs(t or {}) do n = n + v end; return n end

local function Give(name, n, team, x, z)
    Spring.SendCommands(string.format("give %d %s %d @%d,%d,%d", n, name, team, x, Gy(x, z), z))
end

-- structures one at a time on a grid (a /give of N buildings stacks them)
local function GiveGrid(comp, team, x, z, dirx, spacing, cols)
    local k = 0
    cols = cols or 8
    local names = {}
    for name in pairs(comp) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        for _ = 1, comp[name] do
            local r, cidx = floor(k / cols), k % cols
            Give(name, 1, team, x + dirx * r * spacing, z + (cidx - (cols - 1) / 2) * spacing)
            k = k + 1
        end
    end
end

local function GiveSide(comp, team, x, z)
    local names = {}
    for name in pairs(comp) do names[#names + 1] = name end
    table.sort(names)
    for i, name in ipairs(names) do
        local off = (i - (#names + 1) / 2) * 500
        Give(name, comp[name], team, x, z + off)
    end
end

local function SideRange(comp)
    local r = 0
    for name in pairs(comp) do
        local ud = UnitDefNames[name]
        if ud then r = max(r, Info(ud.id).range) end
    end
    return r
end

local function Spawn(c, sc)
    if sc.kind == "field" then
        if not FIELD then Row({ kind = "skip", id = sc.id, why = "no field module" }); return false end
        if #Spring.GetAllUnits() + (sc.max_units_per or 500) + CLEANERS > ARENA.max_units then return nil end   -- wait for room
        return FIELD.Spawn(c, sc)
    end
    local ca, ea = Comp(sc.a)
    local cb, eb = Comp(sc.b)
    local sa, ea2 = Comp(sc.a and sc.a.statics)
    local sb, eb2 = Comp(sc.b and sc.b.statics)
    local err = ea or eb or ea2 or eb2
    if not ca or not cb or not sa or not sb then
        Row({ kind = "skip", id = sc.id, why = err or "bad side" })
        return false
    end
    local eco = (sc.b and sc.b.eco) or {}
    local total = Count(ca) + Count(cb) + Count(sa) + Count(sb) + Count(eco)
    if total == 0 then Row({ kind = "skip", id = sc.id, why = "empty" }); return false end
    if #Spring.GetAllUnits() + total + CLEANERS > ARENA.max_units then return nil end   -- wait for room
    for _, comp in ipairs({ ca, cb, sa, sb, eco }) do
        for name in pairs(comp) do
            if not UnitDefNames[name] then Row({ kind = "skip", id = sc.id, why = "unknown unit " .. name }); return false end
            Announce(UnitDefNames[name].id)
        end
    end
    local sep = min(3600, max(SideRange(ca), SideRange(cb), SideRange(sa), SideRange(sb)) + 600)
    local dir = sc.west and 1 or -1          -- a's side is west (x smaller) when dir = 1
    local ax, bx = c.cx - dir * sep / 2, c.cx + dir * sep / 2
    if sc.kind == "sead" then
        -- the flak block (rows along x, away from the air) round the cell centre; the air starts sc.air_dist out
        local sp, rows = sc.b.spacing or 200, sc.b.rows or 4
        bx = c.cx - dir * (rows - 1) * sp / 2
        ax = c.cx - dir * (sc.air_dist or 3200)
        GiveGrid(sb, 1, bx, c.cz, dir, sp, sc.b.cols or 5)
    end
    if sc.kind == "eco" or sc.kind == "static" then
        -- the defender (b) holds the middle; its eco sits behind its statics
        bx = c.cx + dir * 400
        ax = bx - dir * sep
        GiveGrid(sb, 1, bx, c.cz, dir, 150)
        GiveGrid(eco, 1, bx + dir * 700, c.cz, dir, 170)
    end
    if sc.kind == "stun" then
        c.sc, c.comp = sc, { a = ca, b = cb, sa = sa, sb = sb, eco = eco }
        STUN.Spawn(c, sc, ca, cb)
        return true
    end
    if sc.kind == "skirm" then
        c.sc, c.comp = sc, { a = ca, b = cb, sa = sa, sb = sb, eco = eco }
        SKIRM.Spawn(c, sc, ca, cb)
        return true
    end
    GiveSide(ca, 0, ax, c.cz)
    GiveSide(cb, 1, bx + ((sc.kind == "eco" or sc.kind == "static") and dir * 250 or 0), c.cz)
    GiveGrid(sa, 0, ax, c.cz, -dir, 150)
    c.sc, c.comp = sc, { a = ca, b = cb, sa = sa, sb = sb, eco = eco }
    c.ax, c.bx = ax, bx
    return true
end

-- ---- fight bookkeeping ---------------------------------------------------------------------------------------------------
local SIDE_TEAM = { a = 0, b = 1 }

local function Collect(c)
    c.units = { a = {}, b = {} }
    c.start = {}
    for _, uid in ipairs(UnitsIn(c)) do
        local team = Spring.GetUnitTeam(uid)
        local side = team == 0 and "a" or "b"
        local def = Spring.GetUnitDefID(uid)
        local s = def and Info(def)
        if s then
            local rec = { uid = uid, def = def, s = s, side = side }
            c.units[side][#c.units[side] + 1] = rec
            unitCell[uid], unitSide[uid], unitDmg[uid] = c, side, 0
            -- fire at will, manoeuvre (BAR's stock widgets put bombers on hold fire)
            Spring.GiveOrderToUnit(uid, CMD.FIRE_STATE, { 2 }, {})
            if not s.static then Spring.GiveOrderToUnit(uid, CMD.MOVE_STATE, { 2 }, {}) end
        end
    end
end

local function SideSummary(c, side, final)
    local out = { units = {}, alive = {}, hp = {}, cost0 = 0, cost1 = 0, hpcost1 = 0, static0 = 0, static1 = 0,
                  eco0 = 0, eco1 = 0, dmg_taken = 0, statics = {}, ecos = {} }
    local fd = c.fire and c.fire[side]
    out.fire_n, out.fire_hit = fd and fd.n or 0, fd and fd.hit or 0
    out.fire_duty = (fd and fd.n > 0) and fd.hit / fd.n or 0
    out.fire_notgt, out.fire_blocked, out.fire_aim = fd and fd.notgt or 0, fd and fd.blocked or 0, fd and fd.aim or 0
    out.fire_all = fd and fd.all or 0
    out.line_orders = c.orders and c.orders[side] or 0
    if c.dynStat and c.dynStat[side] then out.dyn = c.dynStat[side] end
    out.mv, out.rev, out.path = fd and fd.mv or 0, fd and fd.rev or 0, fd and fd.path or 0
    local S = c.shotStat and c.shotStat[side]
    if S then out.hits_taken, out.full_taken, out.splash_dmg_taken, out.raw_taken, out.eff_taken = S.hits, S.full, S.splash_dmg, S.raw, S.eff end
    out.active = (fd and fd.all > 0) and fd.hit / fd.all or 0
    if fd and next(fd.rows) then
        out.fire_rows = {}
        for k, rw in pairs(fd.rows) do out.fire_rows[tostring(k)] = { all = rw.all, inr = rw.inr, hit = rw.hit } end
    end
    for _, r in ipairs(c.units[side]) do
        local s = r.s
        local alive = Spring.GetUnitDefID(r.uid) ~= nil and not Spring.GetUnitIsDead(r.uid)
        local frac = 0
        if alive then
            local hp, mhp = Spring.GetUnitHealth(r.uid)
            frac = (hp and mhp and mhp > 0) and max(0, hp / mhp) or 0
        end
        out.dmg_taken = out.dmg_taken + (unitDmg[r.uid] or 0)
        if s.eco then
            out.ecos[s.name] = (out.ecos[s.name] or 0) + 1
            local v = VW and VW.Value(r.def) or s.cost
            out.eco0 = out.eco0 + v
            if alive then out.eco1 = out.eco1 + v end
        elseif s.static then
            out.statics[s.name] = (out.statics[s.name] or 0) + 1
            out.static0 = out.static0 + s.cost
            if alive then out.static1 = out.static1 + s.cost * frac end
        else
            out.units[s.name] = (out.units[s.name] or 0) + 1
            out.cost0 = out.cost0 + s.cost
            if alive then
                out.alive[s.name] = (out.alive[s.name] or 0) + 1
                out.hp[s.name] = (out.hp[s.name] or 0) + frac
                out.cost1 = out.cost1 + s.cost
                out.hpcost1 = out.hpcost1 + s.cost * frac
            end
        end
    end
    return out
end

local function Alive(c, side)
    local out = {}
    for _, r in ipairs(c.units[side]) do
        if Spring.GetUnitDefID(r.uid) and not Spring.GetUnitIsDead(r.uid) then out[#out + 1] = r end
    end
    return out
end

local function Centroid(list, filter)
    local sx, sz, n = 0, 0, 0
    for _, r in ipairs(list) do
        if not filter or filter(r) then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x then sx, sz, n = sx + x, sz + z, n + 1 end
        end
    end
    if n == 0 then return nil end
    return sx / n, sz / n
end

local function AnyHurts(from, to)
    local hitA, hitG, hasA, hasG = false, false, false, false
    for _, r in ipairs(from) do
        local s = r.s
        if s.dps_a > 0 or s.para > 0 then hitA = true end
        if s.dps_g > 0 or s.para > 0 then hitG = true end
    end
    for _, t in ipairs(to) do
        if t.s.air then hasA = true else hasG = true end
    end
    return (hitA and hasA) or (hitG and hasG)
end

-- ---- orders --------------------------------------------------------------------------------------------------------------
local function TargetFor(c, side, aliveA, aliveB)
    local mine, foe = side == "a" and aliveA or aliveB, side == "a" and aliveB or aliveA
    if (c.sc.kind == "eco") and side == "a" then
        local x, z = Centroid(foe, function(r) return r.s.eco end)
        if x then return x, z end
    end
    if (c.sc.kind == "eco" or c.sc.kind == "static") and side == "b" then
        -- defenders answer attackers near what they defend, else hold in front of it
        local ax, az = Centroid(foe, function(r) return not r.s.static end)
        if ax and math.abs(ax - c.bx) < 2500 then return ax, az end
        return c.bx - (c.sc.west and 1 or -1) * 300, c.cz
    end
    return Centroid(foe, function(r) return true end)
end

local function Fight(uid, x, z)
    Spring.GiveOrderToUnit(uid, CMD.FIGHT, { x, Gy(x, z), z }, {})
end

local function Leash(c, list, f)
    for _, r in ipairs(list) do
        if not r.s.static then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x and (x < c.x0 + LEASH_IN or x > c.x1 - LEASH_IN or z < c.z0 + LEASH_IN or z > c.z1 - LEASH_IN) then
                local tx, tz = Clamp(c, x, z)
                tx, tz = tx + (c.cx - tx) * 0.2, tz + (c.cz - tz) * 0.2
                Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                r.leashF = f
            end
        end
    end
end

local function Level1(c, f, aliveA, aliveB)
    for _, side in ipairs({ "a", "b" }) do
        local x, z = TargetFor(c, side, aliveA, aliveB)
        if x then
            for _, r in ipairs(side == "a" and aliveA or aliveB) do
                if not r.s.static and r.s.armed and (not r.leashF or f - r.leashF > 60) then Fight(r.uid, x, z) end
            end
        end
    end
end

-- level 2: behaviour hosts (one per team) + focus fire
local function EnemyList(team, x, z, r)
    local out = {}
    for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r) or {}) do
        if Spring.GetUnitTeam(uid) ~= team and unitSide[uid] then
            local def = Spring.GetUnitDefID(uid)
            local s = def and Info(def)
            if s then
                local ex, _, ez = Spring.GetUnitPosition(uid)
                local vx, _, vz = Spring.GetUnitVelocity(uid)
                out[#out + 1] = { uid = uid, x = ex, z = ez, range = s.range_g > 0 and s.range_g or s.range, value = s.cost,
                                  mobile = not s.static, vx = (vx or 0) * 30, vz = (vz or 0) * 30, speed = s.speed, s = s }
            end
        end
    end
    return out
end

local function HostFor(team)
    local h = hosts[team]
    if h or not BH then return h end
    h = BH.New({})
    local ctx = {
        EnemiesNear = function(x, z, r) return EnemyList(team, x, z, r) end,
        Clamp = function(x, z)
            local c = CellOf(x, z)
            if not c then return x, z end
            return Clamp(c, x, z)
        end,
        Range = function(def) local s = Info(def); return s and (s.range_g > 0 and s.range_g or s.range) or 0 end,
        Speed = function(def) local s = Info(def); return s and s.speed or 0 end,
        Value = function(def) local s = Info(def); return s and s.cost or 0 end,
    }
    hosts[team] = { host = h, ctx = ctx }
    return hosts[team]
end

local function AssignBehaviours(c)
    if not BH then return end
    for _, side in ipairs({ "a", "b" }) do
        local H = HostFor(SIDE_TEAM[side])
        for _, r in ipairs(c.units[side]) do
            local s = r.s
            if not s.static and not s.air and s.armed and s.dps_g > 0 then
                local beh = (s.name == "cordemon") and "demon_press" or "range_kite"
                local ctl = c.sc.ctl and c.sc.ctl[side]       -- scenario ctl = {a = "group_kite" | {name=, cfg=}, b = "fight"}; "fight" = no behaviour
                if ctl then beh = type(ctl) == "table" and ctl.name or ctl end
                if beh ~= "fight" and not MODES[beh] then
                    H.host:Assign(r.uid, beh, type(ctl) == "table" and ctl.cfg and { [beh] = ctl.cfg } or nil)
                    r.beh = beh
                end
            end
        end
    end
end

-- level 3: a behaviour host per cell and team, with a ctx built from what is in the cell (the bot's ctx calls, cell-local:
-- the arena has no enemy_intel, click_army or map model).  Calls a behaviour needs that are not here make it fail (logged [BH]).
local function Pos(uid) local x, _, z = Spring.GetUnitPosition(uid); return x, z end
local function NewHost(c, team, side)
    local foeSide = side == "a" and "b" or "a"
    local function Foes() return Alive(c, foeSide) end
    local function ThreatAt(x, z, air)
        local t = 0
        for _, r in ipairs(Foes()) do
            local s = r.s
            if s.armed and ((air and s.dps_a > 0) or (not air and s.dps_g > 0)) then
                local ex, ez = Pos(r.uid)
                local reach = (air and s.range_a or s.range_g) + (s.static and 100 or 300)
                if ex and (ex - x) ^ 2 + (ez - z) ^ 2 <= reach * reach then t = t + s.cost end
            end
        end
        return t
    end
    local function Home() return (side == "a" and c.ax or c.bx), c.cz end
    local function FoeAt()
        local x, z = Centroid(Foes())
        if x then return x, z end
        return (side == "a" and c.bx or c.ax), c.cz
    end
    -- targets as click_army's Rank returns them: {uid, x, z, value, mobile, defID}, best value / (distance + 600) first
    local function Rank(frame, x, z, k, value, avoid)
        local out = {}
        for _, r in ipairs(Foes()) do
            local ex, ez = Pos(r.uid)
            if ex and r.uid ~= avoid then
                local v = (VW and r.s.eco and VW.Value(r.def)) or r.s.cost
                out[#out + 1] = { uid = r.uid, x = ex, z = ez, value = v, mobile = not r.s.static, defID = r.def,
                                  eco = r.s.eco, factory = false, score = v / (sqrt((ex - (x or ex)) ^ 2 + (ez - (z or ez)) ^ 2) + 600) }
            end
        end
        table.sort(out, function(p, q) if p.score ~= q.score then return p.score > q.score end return p.uid < q.uid end)
        while k and #out > k do table.remove(out) end
        return out
    end
    local ctx = {
        shared = {},
        EnemiesNear = function(x, z, r) return EnemyList(team, x, z, r) end,
        Clamp = function(x, z) return Clamp(c, x, z) end,
        Range = function(def) local s = Info(def); return s and (s.range_g > 0 and s.range_g or s.range) or 0 end,
        Speed = function(def) local s = Info(def); return s and s.speed or 0 end,
        Sight = function(def) local s = Info(def); return s and s.sight or 0 end,
        Axis = function()
            local hx = Home()
            local ex = FoeAt()
            return (ex >= hx) and 1 or -1, 0
        end,
        Home = Home,
        Foe = FoeAt,
        EnemyBase = FoeAt,
        Rank = Rank,
        TopTargets = function(frame, x, z, k, avoid) return Rank(frame, x, z, k, nil, avoid) end,
        Commander = function() return nil end,
        ThreatAt = function(frame, x, z) return ThreatAt(x, z, false) end,
        AirThreatAt = function(frame, x, z) return ThreatAt(x, z, true) end,
        ArmedValueNear = function(frame, x, z, r, skip)
            local t = 0
            for _, e in ipairs(Foes()) do
                if e.s.armed and e.uid ~= skip then
                    local ex, ez = Pos(e.uid)
                    if ex and (ex - x) ^ 2 + (ez - z) ^ 2 <= r * r then t = t + e.s.cost end
                end
            end
            return t
        end,
        Cluster = function()
            local sx, sz, v = 0, 0, 0
            for _, e in ipairs(Foes()) do
                if e.s.armed and not e.s.static then
                    local ex, ez = Pos(e.uid)
                    if ex then sx, sz, v = sx + ex * e.s.cost, sz + ez * e.s.cost, v + e.s.cost end
                end
            end
            if v <= 0 then return nil end
            return sx / v, sz / v, v
        end,
        TargetsNear = function(x, z, r)
            local out = {}
            for _, e in ipairs(EnemyList(team, x, z, r)) do
                if e.mobile then
                    local hp, mhp, para = Spring.GetUnitHealth(e.uid)
                    out[#out + 1] = { id = e.uid, hp = hp or 0, mhp = mhp or 1, para = para or 0, value = e.value }
                end
            end
            return out
        end,
        Friends = function()
            local out = {}
            for _, r in ipairs(Alive(c, side)) do
                if r.s.armed and not r.s.static then
                    local x, z = Pos(r.uid)
                    if x then out[#out + 1] = { uid = r.uid, x = x, z = z, value = r.s.cost } end
                end
            end
            return out
        end,
        BlipsNear = function() return {} end,
        Alive = function(uid) return Spring.GetUnitDefID(uid) ~= nil and not Spring.GetUnitIsDead(uid) end,
        Release = function() end,
        Hunting = function() return false end,
        Defending = function() return false end,
        RoleOf = function() return "arena" end,
        Log = function(frame, fmt, ...) Say("cell %d %s: " .. fmt, c.i, side, ...) end,
    }
    return { host = BH.New({}), ctx = ctx }
end

local function AssignTool(c)
    c.hosts, c.claimed = {}, { a = {}, b = {} }
    if not BH then return end
    for _, side in ipairs({ "a", "b" }) do
        local beh = (c.sc[side] or {}).beh
        if beh and next(beh) then
            local team = SIDE_TEAM[side]
            local H = NewHost(c, team, side)
            c.hosts[team] = H
            for _, r in ipairs(c.units[side]) do
                local b = beh[r.s.name]
                if b and b.behaviors and #b.behaviors > 0 and H.host:Assign(r.uid, b.behaviors, b.cfg) then r.beh = b.behaviors[1] end
            end
        end
    end
end

local function Focus(c, f, list, foes)
    -- foes sorted by hp left; each unit takes the weakest it can hurt in reach, not past the overkill cap
    local fl = {}
    for _, e in ipairs(foes) do
        local hp = Spring.GetUnitHealth(e.uid)
        local x, _, z = Spring.GetUnitPosition(e.uid)
        if hp and x then fl[#fl + 1] = { r = e, hp = hp, x = x, z = z, dps = 0 } end
    end
    table.sort(fl, function(p, q) return p.hp < q.hp end)
    for _, r in ipairs(list) do
        local s = r.s
        if s.armed and not s.static then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x then
                local pick
                for _, e in ipairs(fl) do
                    local reach = (e.r.s.air and s.range_a or s.range_g) + 30
                    if CanHurt(s, e.r.s) and e.dps * OVERKILL_S < e.hp
                        and (x - e.x) ^ 2 + (z - e.z) ^ 2 <= reach * reach then
                        pick = e
                        break
                    end
                end
                if pick then
                    pick.dps = pick.dps + (pick.r.s.air and s.dps_a or s.dps_g)
                    if r.focus ~= pick.r.uid then
                        Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { pick.r.uid }, {})
                        r.focus = pick.r.uid
                    end
                end
            end
        end
    end
end

-- FIRE DUTY (2026-12-16; the tracker's fire_duty in the arena): every FIRE_EVERY frames each armed mobile unit with an enemy within its ground
-- (or air) range is a sample, "firing" when its first weapon is reloading (reloadFrame after now).  Per side: c.fire[side] = { n, hit }.
local FIRE_EVERY = 15
local function SampleFire(c, f, list, side)
    c.fire = c.fire or { a = { n = 0, hit = 0, notgt = 0, blocked = 0, aim = 0, all = 0, rows = {} },
                         b = { n = 0, hit = 0, notgt = 0, blocked = 0, aim = 0, all = 0, rows = {} } }
    local fd = c.fire[side]
    for _, r in ipairs(list) do
        local s = r.s
        if s.armed and not s.static then
            -- (2026-12-16, combat width study) every armed unit is a sample for the ACTIVE share (firing / all), in range or not; per row when a
            -- line mode set r.row (1 = front)
            fd.all = fd.all + 1
            -- (2026-12-16, user: "re-issuing MOVE every 0.5 s ... the unit will constantly be moving in spot and changing directions") motion:
            -- a step = the move since the last sample (0.5 s); moving if > 4 elmos; a reversal = a moving step turned > 90 deg from the last one
            local ux_, _, uz_ = Spring.GetUnitPosition(r.uid)
            if ux_ then
                if r.mpx then
                    local sx, sz = ux_ - r.mpx, uz_ - r.mpz
                    local st = sqrt(sx * sx + sz * sz)
                    fd.path = (fd.path or 0) + st
                    if st > 4 then
                        fd.mv = (fd.mv or 0) + 1
                        if r.msx and (sx * r.msx + sz * r.msz) < 0 then fd.rev = (fd.rev or 0) + 1 end
                        r.msx, r.msz = sx, sz
                    end
                else r.m0x, r.m0z = ux_, uz_ end
                r.mpx, r.mpz = ux_, uz_
            end
            local rw = r.row and fd.rows[r.row]
            if r.row and not rw then rw = { all = 0, inr = 0, hit = 0 }; fd.rows[r.row] = rw end
            if rw then rw.all = rw.all + 1 end
            local rng = max(s.range_g or 0, s.range_a or 0)
            local e = rng > 0 and Spring.GetUnitNearestEnemy(r.uid, rng, false)
            if e then
                fd.n = fd.n + 1
                if rw then rw.inr = rw.inr + 1 end
                local rf = Spring.GetUnitWeaponState(r.uid, 1, "reloadFrame")
                if rf and rf > f then fd.hit = fd.hit + 1; if rw then rw.hit = rw.hit + 1 end
                else
                    -- why not: no target picked / the line of fire is blocked (friends, ground) / it has a clear shot and is aiming (turret turn)
                    local okT, tt, _, tgt = pcall(Spring.GetUnitWeaponTarget, r.uid, 1)
                    if not okT or not tt or tt == 0 then fd.notgt = fd.notgt + 1
                    else
                        local okF, free
                        if tt == 1 then okF, free = pcall(Spring.GetUnitWeaponHaveFreeLineOfFire, r.uid, 1, tgt)
                        else okF, free = true, true end
                        if okF and free == false then fd.blocked = fd.blocked + 1 else fd.aim = fd.aim + 1 end
                    end
                end
            end
        end
    end
end

-- CONTROL MODES (2026-12-16, user: "getting that fire rate up to at least 70% ... Do some testes in combat sim"): a scenario ctl naming one of
-- these drives that side from the referee (no behaviour host), with focus fire as level 2.  They copy click_army's raid orders:
--   move_through  MOVE to LEAD (600) past the foe centre from each unit (LEG_LEAD / NO_ATTACK_BEYOND: "keep moving, SET_TARGET shoots")
--   move_stop     MOVE at the foe centre; a unit with a foe in range MOVEs to where it stands (stops) and shoots
--   ring_hold     MOVE to ring spots round a point 500 short of the foe centre, re-issued every tick (the HOLD_LOW / hold ring)
--   move_far_st   move_through, but each unit's SET_TARGET is the FARTHEST foe (a set target out of reach: does it still shoot the near ones?)
--   fight_st      FIGHT at the foe centre + focus fire (level 2's FIGHT, no kite)
local MODE_EVERY = 15
-- RESERVE (2026-12-16, dynamic concave study): cfg.reserve = share of the side held back (900 behind, facing away from the foe) until
-- cfg.reserve_s (default 8) seconds after first contact -- reinforcements arriving mid-fight.  Returns the units the mode should drive.
local function ApplyReserve(c, f, mine, foes, cfg)
    if not cfg.reserve or #mine == 0 then return mine end
    c.res = c.res or {}
    local R = c.res[cfg]
    if not R or R.t0 ~= c.t0 then
        R = { t0 = c.t0, set = {}, released = false }
        c.res[cfg] = R
        local k = math.floor(#mine * cfg.reserve)
        local mx, mz = Centroid(mine, function(r) return not r.s.static end)
        local fx, fz = Centroid(foes, function() return true end)
        if mx and fx then
            local dx, dz = mx - fx, mz - fz
            local d = max(1, sqrt(dx * dx + dz * dz))
            for i = #mine - k + 1, #mine do
                local r = mine[i]
                R.set[r.uid] = true
                local tx, tz = Clamp(c, mx + dx / d * 900 + (i % 6) * 40, mz + dz / d * 900 + math.floor(i / 6) * 40)
                Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
            end
        end
    end
    if R.released then return mine end
    local out = {}
    for _, r in ipairs(mine) do
        if not R.set[r.uid] then
            out[#out + 1] = r
            if not R.contactF then
                local s = r.s
                if Spring.GetUnitNearestEnemy(r.uid, s.range_g > 0 and s.range_g or s.range, false) then R.contactF = f end
            end
        end
    end
    if R.contactF and f - R.contactF >= (cfg.reserve_s or 8) * 30 then R.released = true; return mine end
    return out
end

-- DYNAMIC CONCAVE (2026-12-16, user: "good dynamic concave logic, parts of the line that can move forward do, parts that can't kite back a
-- little bit, and in a real game would get the reinforcing units ... kite back into a better formation if it drops and re-engage with a good
-- angle.  Just try to apply things learned").  Every MODE_EVERY frames:
--   frame: v = from the foe centre toward us (smoothed), p = across.  The foe's FRONT: per lateral strip (BIN), the foe unit nearest us.
--   shape: row 0 follows that front at a standoff; beyond the foe's ends the row wraps round each end on an arc (the horns, up to cfg.horn
--     deg, default 120).  Never wider than the foe's front + horns (combat width cap 3); fewer units -> the middle part only.
--   depth: cfg.depth (2) rows; more (up to cfg.max_depth, 3) only when the hull is full.  Standoff: the back row just in reach of the foe's
--     front (range - (depth-1) x gap - 20, at least 0.5 x range).  Spacing cfg.gap.  No stagger (no gain measured).
--   segments (cfg.seg slots wide, default 5): our hp vs the foe hp near the segment; >= cfg.push (1.6) -> step in 0.25 x range, <= cfg.kite
--     (0.7) -> step back to just outside the foe's reach; the standoff moves at most 30 a tick, so segments slide.
--   slots: members are matched to slots in lateral order (no crossing); late units (reinforcements, cfg.reserve) take the back-row slots of the
--     weakest segments first.  MOVE only when the slot moved > cfg.deadband (25) from the last order.
--   reform: our in-range share < 0.3 while theirs > 0.5, or the mean slot error > 3 gaps, for 2 s -> the whole formation stands off out of the
--     foe's reach and re-forms facing them, at most 5 s (the user's rule), 10 s apart; then engage again.
-- v2 (2026-12-16, user: "How much counts as nearby ... I saw 6+ brutes running from one, you want to dive as soon as it will be favorable"):
--   strength = sum hp x sum dps (Lanchester) everywhere; a segment's odds count OUR units in the same radius as theirs (v1 counted only the
--   segment's own slots); the whole fight >= cfg.dive (3; 2 was too early) x -> "dive": every slot at cfg.dive_at (0.4) x range, out again below 1.5 x;
--   reform only when their in-range strength > 1.5 x ours AND we are not ahead overall (v1 used in-range SHARES: one enemy left = 100%);
--   defaults after the arena sweeps (2026-12-16, directional only): dive 3, segment push off (99), segment kite below 1.3 -- in an even fight
--   giving ground beat pressing in (Brutes 0.83 vs 0.62); vs a foe that HOLDS every setting stalled (open).
--   stat.retreat_ahead counts segment kites / reforms while ahead overall (>= 1.2 x).  cfg.autogap = k: spacing from the foe's median splash.
local function DynConcave(c, f, mine, foes, cfg)
    local side = mine[1] and unitSide[mine[1].uid]
    if not side then return end
    c.dyn = c.dyn or {}
    local D = c.dyn[side]
    if not D or D.t0 ~= c.t0 then
        D = { t0 = c.t0, phase = "engage", segM = {}, stat = { ticks = 0, push = 0, kite = 0, regroups = 0, reform_ticks = 0, joiners = 0,
                                                             dive_ticks = 0, dives = 0, retreat_ahead = 0 } }
        c.dyn[side] = D
        c.dynStat = c.dynStat or {}
        c.dynStat[side] = D.stat
    end
    local U, E = {}, {}
    local mx, mz, fx, fz = 0, 0, 0, 0
    -- SPAM (2026-12-17, spam study): with cfg.spam, units worth under SPAM_K of the side's dearest unit are spam -- not in the formation, driven by
    -- SpamStep below (held behind, released through the formation's gaps)
    local spamU = {}
    local maxCost = 0
    if cfg.spam then for _, r in ipairs(mine) do if r.s.cost > maxCost then maxCost = r.s.cost end end end
    for _, r in ipairs(mine) do
        if r.s.armed and not r.s.static then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x then
                if cfg.spam and r.s.cost < (cfg.spam_k or 0.45) * maxCost then spamU[#spamU + 1] = { r = r, x = x, z = z }
                else U[#U + 1] = { r = r, x = x, z = z, hp = Spring.GetUnitHealth(r.uid) or 0, dps = r.s.dps_g or 0 }; mx, mz = mx + x, mz + z end
            end
        end
    end
    local erng = 0
    for _, e in ipairs(foes) do
        local x, _, z = Spring.GetUnitPosition(e.uid)
        if x then
            E[#E + 1] = { r = e, x = x, z = z, hp = Spring.GetUnitHealth(e.uid) or 0, dps = e.s.dps_g or 0 }; fx, fz = fx + x, fz + z
            erng = max(erng, e.s.range_g or 0)
        end
    end
    if #U == 0 or #E == 0 then return end
    mx, mz, fx, fz = mx / #U, mz / #U, fx / #E, fz / #E
    local s0 = U[1].r.s
    local rng = s0.range_g > 0 and s0.range_g or s0.range
    local gap = cfg.gap or 55
    if cfg.autogap then
        -- (user 2026-12-16: "check the majority weapon type of the enemy ... smaller spacing vs little to no aoe, larger vs aoe") spacing from
        -- the foe's MEDIAN splash radius: 2 x our radius + autogap x splash, at least 12 clear
        local ao = {}
        for _, e in ipairs(E) do ao[#ao + 1] = e.r.s.aoe or 0 end
        table.sort(ao)
        local med = ao[math.floor((#ao + 1) / 2)] or 0
        local r2 = 2 * (s0.radius or 20)
        gap = max(r2 + 12, r2 + cfg.autogap * med)
    end
    D.stat.gap = gap
    D.stat.ticks = D.stat.ticks + 1
    -- frame (smoothed so the formation does not spin)
    local vx, vz = mx - fx, mz - fz
    local vd = max(1, sqrt(vx * vx + vz * vz))
    vx, vz = vx / vd, vz / vd
    if D.vx then
        vx, vz = 0.7 * D.vx + 0.3 * vx, 0.7 * D.vz + 0.3 * vz
        vd = max(1e-6, sqrt(vx * vx + vz * vz)); vx, vz = vx / vd, vz / vd
    end
    D.vx, D.vz = vx, vz
    local px, pz = -vz, vx
    -- the foe's front profile
    local BIN = max(gap, 60)
    local front, Lmin, Lmax = {}, 1e9, -1e9
    for _, e in ipairs(E) do
        local a, l = (e.x - fx) * vx + (e.z - fz) * vz, (e.x - fx) * px + (e.z - fz) * pz
        e.a, e.l = a, l
        local k = math.floor(l / BIN)
        if not front[k] or a > front[k] then front[k] = a end
        Lmin, Lmax = min(Lmin, l), max(Lmax, l)
    end
    local function FrontAt(l)
        local k = math.floor(l / BIN)
        local best
        for j = k - 1, k + 1 do if front[j] and (not best or front[j] > best) then best = front[j] end end
        if best then return best end
        local near, nd
        for j, a in pairs(front) do local d = math.abs(j - k); if not nd or d < nd then near, nd = a, d end end
        return near or 0
    end
    -- slots: count, depth
    local depth, maxDepth = cfg.depth or 2, cfg.max_depth or 3
    local stand0 = cfg.at and cfg.at * rng or max(0.5 * rng, rng - (depth - 1) * gap - 20)
    local nMid = max(1, math.floor((Lmax - Lmin) / gap) + 1)
    local hornMax = (cfg.horn or 120) * math.pi / 180
    local hornSlots = math.floor(hornMax * stand0 / gap)
    local nPer = math.ceil(#U / depth)
    -- MAXPER (2026-12-17, saturation test, user: "can we fit more power in the same area to win a reclaim field"): at most cfg.maxper per row
    -- -- a fixed frontage; more units stack deeper (rows that may be out of reach)
    if cfg.maxper and nPer > cfg.maxper then depth = math.ceil(#U / cfg.maxper); nPer = math.ceil(#U / depth); maxDepth = math.max(maxDepth, depth) end
    if nPer > nMid + 2 * hornSlots and depth < maxDepth then
        depth = min(maxDepth, math.ceil(#U / (nMid + 2 * hornSlots)))
        stand0 = cfg.at and cfg.at * rng or max(0.5 * rng, rng - (depth - 1) * gap - 20)
        hornSlots = math.floor(hornMax * stand0 / gap)
        nPer = math.ceil(#U / depth)
    end
    if cfg.maxper and nPer > cfg.maxper then
        depth = math.ceil(#U / cfg.maxper); nPer = math.ceil(#U / depth)
        stand0 = cfg.at and cfg.at * rng or max(0.5 * rng, rng - (math.min(depth, 3) - 1) * gap - 20)
        hornSlots = math.floor(hornMax * stand0 / gap)
    end
    -- the curvilinear positions t of row-0 slots: horns at both ends, the middle in between (or a central part of the middle)
    local ts = {}
    local mid = (Lmin + Lmax) / 2
    if nPer <= nMid then
        for j = 1, nPer do ts[j] = { kind = "m", l = mid + (j - (nPer + 1) / 2) * gap } end
    else
        local h = nPer - nMid
        local hl, hr = math.floor(h / 2), h - math.floor(h / 2)
        for j = hl, 1, -1 do ts[#ts + 1] = { kind = "L", th = j * gap / stand0 } end
        for j = 1, nMid do ts[#ts + 1] = { kind = "m", l = Lmin + (j - 1) * gap + ((Lmax - Lmin) - (nMid - 1) * gap) / 2 } end
        for j = 1, hr do ts[#ts + 1] = { kind = "R", th = j * gap / stand0 } end
    end
    local segW = cfg.seg or 5
    local nSeg = math.ceil(#ts / segW)
    -- the whole fight's odds (Lanchester: sum hp x sum dps), and the dive: close in when >= cfg.dive (2) x, out again below 1.5 x
    local function Str(list) local h, d = 0, 0; for _, q in ipairs(list) do h, d = h + q.hp, d + q.dps end; return h * d end
    local G = Str(U) / max(1, Str(E))
    D.G = G
    if cfg.debug and D.stat.ticks % 20 == 1 then Say("DYNDBG %s G=%.2f U=%d E=%d strU=%.3g strE=%.3g u1dps=%s e1dps=%s e1hp=%s", side, G, #U, #E, Str(U), Str(E), tostring(U[1].dps), tostring(E[1].dps), tostring(E[1].hp)) end
    -- cfg.dive default 3 (2026-12-16 arena: 2 was too early -- Brutes 0.56 vs 0.64-0.66 at 3 / off)
    if D.phase == "engage" and G >= (cfg.dive or 3) then D.phase = "dive"; D.stat.dives = D.stat.dives + 1
    elseif D.phase == "dive" and G < 1.5 then D.phase = "engage" end
    local diving = D.phase == "dive"
    if diving then D.stat.dive_ticks = D.stat.dive_ticks + 1 end
    local reform = D.phase == "reform"
    local reformStand = max(erng, rng) + 120
    local frontL, frontR = FrontAt(Lmin), FrontAt(Lmax)
    local function SlotPos(t, row, seg)
        local st = (reform and reformStand or (diving and (cfg.dive_at or 0.4) * rng) or (stand0 + (D.segM[seg] or 0))) + row * gap
        if t.kind == "m" then
            local a = FrontAt(t.l)
            return fx + px * t.l + vx * (a + st), fz + pz * t.l + vz * (a + st)
        end
        local sgn, l0, a0 = (t.kind == "R") and 1 or -1, (t.kind == "R") and Lmax or Lmin, (t.kind == "R") and frontR or frontL
        local ex, ez = fx + px * l0 + vx * a0, fz + pz * l0 + vz * a0
        local th = t.th * stand0 / max(1, st)        -- keep the arc spacing ~gap on outer rows
        local ct, sn = math.cos(th), math.sin(th)
        return ex + st * (vx * ct + sgn * px * sn), ez + st * (vz * ct + sgn * pz * sn)
    end
    -- segment strength (our hp on its slots vs foe hp near its centre) -> the standoff modifier
    local slots = {}
    for row = 0, depth - 1 do
        for j, t in ipairs(ts) do
            local seg = math.ceil(j / segW)
            local x, z = SlotPos(t, row, seg)
            x, z = Clamp(c, x, z)
            slots[#slots + 1] = { x = x, z = z, row = row, j = j, seg = seg }
        end
    end
    -- members vs joiners
    local members, joiners = {}, {}
    local anyMember = false
    for _, u in ipairs(U) do if u.r.dcMember then anyMember = true; break end end
    for _, u in ipairs(U) do
        u.t = (u.x - fx) * px + (u.z - fz) * pz
        if u.r.dcMember or not anyMember then u.r.dcMember = true; members[#members + 1] = u else joiners[#joiners + 1] = u end
    end
    -- weakest segments first for the joiners: rank by last tick's ratio
    local segRank = {}
    for g = 1, nSeg do segRank[g] = g end
    table.sort(segRank, function(p, q) return (D.segR and D.segR[p] or 1) < (D.segR and D.segR[q] or 1) end)
    local taken = {}
    local nJ = min(#joiners, #slots)
    if nJ > 0 then
        local pickJ = {}
        for _, g in ipairs(segRank) do
            for row = depth - 1, 0, -1 do
                for i, sl in ipairs(slots) do
                    if #pickJ < nJ and sl.seg == g and sl.row == row and not taken[i] then taken[i] = true; pickJ[#pickJ + 1] = i end
                end
            end
            if #pickJ >= nJ then break end
        end
        for _, ju in ipairs(joiners) do
            local best, bd
            for _, i in ipairs(pickJ) do
                local sl = slots[i]
                if not sl.u then local d2 = (sl.x - ju.x) ^ 2 + (sl.z - ju.z) ^ 2; if not bd or d2 < bd then best, bd = sl, d2 end end
            end
            if best then best.u = ju end
        end
    end
    -- members: lateral order onto the remaining slots, by column (front row to the member nearest the foe)
    table.sort(members, function(p, q) return p.t < q.t end)
    local cols = {}
    for i, sl in ipairs(slots) do
        if not taken[i] then cols[sl.j] = cols[sl.j] or {}; local cl = cols[sl.j]; cl[#cl + 1] = sl end
    end
    local order = {}
    for j = 1, #ts do if cols[j] then table.sort(cols[j], function(p, q) return p.row < q.row end); order[#order + 1] = cols[j] end end
    local mi = 1
    for _, cl in ipairs(order) do
        local grp = {}
        for _ = 1, #cl do if members[mi] then grp[#grp + 1] = members[mi]; mi = mi + 1 end end
        table.sort(grp, function(p, q) return ((p.x - fx) * vx + (p.z - fz) * vz) < ((q.x - fx) * vx + (q.z - fz) * vz) end)
        for k, u in ipairs(grp) do cl[k].u = u end
    end
    -- segment ratios for the next tick, in-range shares, slot error
    local segOurs, segC = {}, {}
    local err, nErr = 0, 0
    for _, sl in ipairs(slots) do
        if sl.u then
            segOurs[sl.seg] = (segOurs[sl.seg] or 0) + sl.u.hp
            local d = sqrt((sl.x - sl.u.x) ^ 2 + (sl.z - sl.u.z) ^ 2)
            err, nErr = err + d, nErr + 1
            if not sl.u.r.dcMember and d < 2 * gap then sl.u.r.dcJoined = true end   -- a joiner that reached its slot
        end
        if sl.row == 0 then local cc = segC[sl.seg] or { x = 0, z = 0, n = 0 }; cc.x, cc.z, cc.n = cc.x + sl.x, cc.z + sl.z, cc.n + 1; segC[sl.seg] = cc end
    end
    D.segR = {}
    local reach = rng * 1.3 + segW * gap / 2
    for g = 1, nSeg do
        local cc = segC[g]
        if cc and cc.n > 0 then
            local cx, cz = cc.x / cc.n, cc.z / cc.n
            local eh, ed, oh, od = 0, 0, 0, 0
            for _, e in ipairs(E) do if (e.x - cx) ^ 2 + (e.z - cz) ^ 2 <= reach * reach then eh, ed = eh + e.hp, ed + e.dps end end
            for _, u in ipairs(U) do if (u.x - cx) ^ 2 + (u.z - cz) ^ 2 <= reach * reach then oh, od = oh + u.hp, od + u.dps end end
            local th_ = eh * ed
            local ratio = (oh * od) / max(1, th_)
            D.segR[g] = ratio
            local want = 0
            if diving then want = 0      -- the dive sets every slot; segment push / kite would be ignored (and was counted as a retreat)
            elseif th_ > 0 and ratio >= (cfg.push or 99) then want = -0.25 * rng; D.stat.push = D.stat.push + 1
            elseif th_ > 0 and ratio <= (cfg.kite or 1.3) then
                want = max(0, erng + 30 - stand0); D.stat.kite = D.stat.kite + 1
                if G >= 1.2 then D.stat.retreat_ahead = D.stat.retreat_ahead + 1 end
            end
            local m = D.segM[g] or 0
            D.segM[g] = m + max(-30, min(30, want - m))
        end
    end
    local uIn, eIn = {}, {}
    for _, u in ipairs(U) do if Spring.GetUnitNearestEnemy(u.r.uid, rng, false) then uIn[#uIn + 1] = u end end
    for _, e in ipairs(E) do
        local er = e.r.s.range_g or 0
        if er > 0 and Spring.GetUnitNearestEnemy(e.r.uid, er, false) then eIn[#eIn + 1] = e end
    end
    local ourIn = #uIn / #U
    local outgunned = Str(eIn) > 1.5 * Str(uIn)
    local meanErr = nErr > 0 and err / nErr or 0
    -- reform
    if D.phase == "engage" then
        -- out-gunned where the guns are (their in-range strength > 1.5 x ours), or the shape broken -- and never while ahead overall
        local bad = G < 1.2 and (outgunned or (meanErr > 3 * gap and ourIn > 0))
        if bad then D.badF = D.badF or f else D.badF = nil end
        if D.badF and f - D.badF >= 60 and (not D.lastReform or f - D.lastReform >= 300) then
            D.phase, D.reformF, D.lastReform, D.badF = "reform", f, f, nil
            D.stat.regroups = D.stat.regroups + 1
            if G >= 1.2 then D.stat.retreat_ahead = D.stat.retreat_ahead + 1 end
        end
    elseif D.phase == "reform" then
        D.stat.reform_ticks = D.stat.reform_ticks + 1
        if f - D.reformF >= 150 or (f - D.reformF >= 45 and meanErr < 1.2 * gap) then D.phase = "engage" end
    end
    -- orders (deadband) + rows for the fire sampler
    local db = cfg.deadband or 25
    for _, sl in ipairs(slots) do
        local u = sl.u
        if u then
            local r = u.r
            r.row = sl.row + 1
            if not r.ox or (sl.x - r.ox) ^ 2 + (sl.z - r.oz) ^ 2 > db * db then
                Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { sl.x, Gy(sl.x, sl.z), sl.z }, {})
                r.ox, r.oz = sl.x, sl.z
                c.orders = c.orders or { a = 0, b = 0 }
                c.orders[side] = c.orders[side] + 1
            end
        end
    end
    for _, ju in ipairs(joiners) do if ju.r.dcJoined then ju.r.dcMember = true end end
    D.stat.joiners = max(D.stat.joiners, #joiners)
    if cfg.spam and #spamU > 0 then
        -- SPAM STEP: the gaps between neighbouring row-0 slots (midpoints); cfg.gaps of them (evenly spread) each release one held spam unit
        -- every cfg.interval s (0 = all at once): MOVE through its gap, then (queued) to SPAM_PAST beyond the enemy centre, then FIGHT the
        -- enemy centre.  Held spam waits SPAM_BACK behind the formation centre.
        D.sp = D.sp or { next = {} }
        local row0 = {}
        for _, sl in ipairs(slots) do if sl.row == 0 then row0[#row0 + 1] = sl end end
        table.sort(row0, function(p, q) return p.j < q.j end)
        local gaps = {}
        for k = 1, #row0 - 1 do gaps[#gaps + 1] = { x = (row0[k].x + row0[k + 1].x) / 2, z = (row0[k].z + row0[k + 1].z) / 2 } end
        if #gaps == 0 and #row0 > 0 then gaps[1] = { x = row0[1].x, z = row0[1].z } end
        local nG = max(1, math.floor((cfg.gaps or 0.3) * #gaps + 0.5))
        local chosen = {}
        for k = 1, nG do chosen[#chosen + 1] = gaps[math.max(1, math.min(#gaps, math.floor((k - 0.5) * #gaps / nG + 0.5)))] end
        local held = {}
        for _, su in ipairs(spamU) do if not su.r.spGo then held[#held + 1] = su end end
        local bx, bz = mx + vx * (cfg.spam_back or 300), mz + vz * (cfg.spam_back or 300)
        for _, su in ipairs(held) do
            if not su.r.spHeld then
                local hx, hz = Clamp(c, bx + (math.random() - 0.5) * 300, bz + (math.random() - 0.5) * 300)
                Spring.GiveOrderToUnit(su.r.uid, CMD.MOVE, { hx, Gy(hx, hz), hz }, {}); su.r.spHeld = true
            end
        end
        local interval = cfg.interval or 2
        -- movement patterns (user 2026-12-17: "You also need to try different movement patterns.  How does the spam move and what does it do if
        -- it gets on top of enemy units or past them"), cfg.pat:
        --   0 through  gap -> SPAM_PAST beyond the enemy centre -> turn and FIGHT back into them (from behind)
        --   1 stick    gap -> the nearest enemy, then STAY ON TOP of it: every tick a MOVE to a point 40-90 round it + SET_TARGET it; next one when it dies
        --   2 flank    gap -> round the nearer end of the enemy front (out beyond their width) -> behind them -> FIGHT into their back
        --   3 front    gap -> the enemy front edge and FIGHT there (no going through)
        local pat = cfg.pat or 0
        local function Release(su, g)
            su.r.spGo = f
            local u = su.r.uid
            Spring.GiveOrderToUnit(u, CMD.MOVE, { g.x, Gy(g.x, g.z), g.z }, {})
            if pat == 0 then
                local px, pz = Clamp(c, fx - vx * (cfg.spam_past or 500), fz - vz * (cfg.spam_past or 500))
                Spring.GiveOrderToUnit(u, CMD.MOVE, { px, Gy(px, pz), pz }, { "shift" })
                Spring.GiveOrderToUnit(u, CMD.FIGHT, { fx, Gy(fx, fz), fz }, { "shift" })
            elseif pat == 2 then
                local gl = (g.x - fx) * px + (g.z - fz) * pz
                local sgn = gl >= 0 and 1 or -1
                local edge = (sgn > 0 and Lmax or -Lmin) + 250
                local wx, wz = Clamp(c, fx + px * sgn * edge, fz + pz * sgn * edge)
                local bx2, bz2 = Clamp(c, fx - vx * 350 + px * sgn * 100, fz - vz * 350 + pz * sgn * 100)
                Spring.GiveOrderToUnit(u, CMD.MOVE, { wx, Gy(wx, wz), wz }, { "shift" })
                Spring.GiveOrderToUnit(u, CMD.MOVE, { bx2, Gy(bx2, bz2), bz2 }, { "shift" })
                Spring.GiveOrderToUnit(u, CMD.FIGHT, { fx, Gy(fx, fz), fz }, { "shift" })
            elseif pat == 3 then
                local ex2, ez2 = fx + vx * (FrontAt(0) or 0), fz + vz * (FrontAt(0) or 0)
                Spring.GiveOrderToUnit(u, CMD.FIGHT, { ex2, Gy(ex2, ez2), ez2 }, { "shift" })
            end
            D.stat.spam_out = (D.stat.spam_out or 0) + 1
        end
        if interval <= 0 then
            for i, su in ipairs(held) do Release(su, chosen[((i - 1) % #chosen) + 1]) end
        else
            for k, g in ipairs(chosen) do
                if #held == 0 then break end
                if not D.sp.next[k] or f >= D.sp.next[k] then
                    local bi, bd
                    for i, su in ipairs(held) do local d2 = (su.x - g.x) ^ 2 + (su.z - g.z) ^ 2; if not bd or d2 < bd then bi, bd = i, d2 end end
                    Release(table.remove(held, bi), g)
                    D.sp.next[k] = f + interval * 30
                end
            end
        end
        for _, su in ipairs(spamU) do
            if su.r.spGo and pat == 4 and (f - su.r.spGo > 60 or (Spring.GetUnitCommands(su.r.uid, 0) or 0) == 0) then
                -- ZIGZAG (user 2026-12-17, sketch: legs of length H at angle theta either side of the way to go, "unit naturally try to lead
                -- their shots so if you are going one direction but then swap there is a higher chance of them missing"): toward the nearest
                -- enemy in legs of zz_len at zz_deg off the direct line, alternating sides; within ZZ_STICK of it -> stick (as pat 1)
                local best, bd
                for _, e in ipairs(E) do local d2 = (e.x - su.x) ^ 2 + (e.z - su.z) ^ 2; if not bd or d2 < bd then best, bd = e, d2 end end
                if best then
                    local dd = math.sqrt(bd)
                    if dd <= (cfg.zz_stick or 150) then
                        local a = (su.r.uid % 7) * 0.9 + f * 0.02
                        local rr = 40 + (su.r.uid % 5) * 12
                        local tx, tz = Clamp(c, best.x + math.cos(a) * rr, best.z + math.sin(a) * rr)
                        Spring.GiveOrderToUnit(su.r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                    else
                        local wx, wz = su.r.zzX, su.r.zzZ
                        local reached = wx and (su.x - wx) ^ 2 + (su.z - wz) ^ 2 < 40 * 40
                        local stale = su.r.zzF and f - su.r.zzF > 90
                        if not wx or reached or stale then
                            local ux_, uz_ = (best.x - su.x) / dd, (best.z - su.z) / dd
                            su.r.zzS = -(su.r.zzS or (su.r.uid % 2 == 0 and 1 or -1))
                            local th = (cfg.zz_deg or 45) * math.pi / 180
                            local L = math.min(cfg.zz_len or 150, dd)
                            local ct, st = math.cos(th), math.sin(th) * su.r.zzS
                            local nx, nz = Clamp(c, su.x + L * (ct * ux_ - st * uz_), su.z + L * (ct * uz_ + st * ux_))
                            Spring.GiveOrderToUnit(su.r.uid, CMD.MOVE, { nx, Gy(nx, nz), nz }, {})
                            su.r.zzX, su.r.zzZ, su.r.zzF = nx, nz, f
                        end
                    end
                    if su.r.spT ~= best.r.uid then Spring.GiveOrderToUnit(su.r.uid, CMD_SET_TARGET, { best.r.uid }, {}); su.r.spT = best.r.uid end
                end
            elseif su.r.spGo and pat == 1 then
                -- STICK: once through its gap (or after 4 s), sit on the nearest enemy
                local gone = f - su.r.spGo
                local cmds = Spring.GetUnitCommands(su.r.uid, 0) or 0
                if gone > 120 or cmds == 0 then
                    local best, bd
                    for _, e in ipairs(E) do local d2 = (e.x - su.x) ^ 2 + (e.z - su.z) ^ 2; if not bd or d2 < bd then best, bd = e, d2 end end
                    if best then
                        local a = (su.r.uid % 7) * 0.9 + f * 0.02
                        local rr = 40 + (su.r.uid % 5) * 12
                        local tx, tz = Clamp(c, best.x + math.cos(a) * rr, best.z + math.sin(a) * rr)
                        Spring.GiveOrderToUnit(su.r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                        if su.r.spT ~= best.r.uid then Spring.GiveOrderToUnit(su.r.uid, CMD_SET_TARGET, { best.r.uid }, {}); su.r.spT = best.r.uid end
                    end
                end
            elseif su.r.spGo and pat ~= 4 and f - su.r.spGo > 90 and (Spring.GetUnitCommands(su.r.uid, 0) or 0) == 0 then
                -- released spam that has run dry of orders: FIGHT the enemy centre again
                Spring.GiveOrderToUnit(su.r.uid, CMD.FIGHT, { fx, Gy(fx, fz), fz }, {})
            end
        end
    end
end

local function ModeOrders(c, f, mode, mine, foes, cfg)
    cfg = cfg or {}
    mine = ApplyReserve(c, f, mine, foes, cfg)
    if mode == "dyn_concave" then DynConcave(c, f, mine, foes, cfg); return end
    local fx, fz = Centroid(foes, function() return true end)
    if not fx then return end
    local mx, mz = Centroid(mine, function(r) return not r.s.static end)
    local nearX, nearZ
    if mode == "spread_line" and cfg.near and mx then
        local bd
        for _, e in ipairs(foes) do
            local ex, _, ez = Spring.GetUnitPosition(e.uid)
            if ex then local d2 = (ex - mx) ^ 2 + (ez - mz) ^ 2; if not bd or d2 < bd then bd, nearX, nearZ = d2, ex, ez end end
        end
    end
    for i, r in ipairs(mine) do
        local s = r.s
        if mode == "holdfire" and not r.held then
            -- (exposure study) never shoot, stand: everything this side's foe takes is then the foe's own doing (friendly fire, death blasts)
            Spring.GiveOrderToUnit(r.uid, CMD.FIRE_STATE, { 0 }, {}); Spring.GiveOrderToUnit(r.uid, CMD.STOP, {}, {}); r.held = true
        end
        if mode ~= "holdfire" and s.armed and not s.static and (not r.leashF or f - r.leashF > 60) then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x then
                if mode == "move_through" or mode == "move_far_st" then
                    local dx, dz = fx - x, fz - z
                    local d = max(1, sqrt(dx * dx + dz * dz))
                    local tx, tz = Clamp(c, fx + dx / d * 600, fz + dz / d * 600)
                    Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                    if mode == "move_far_st" then
                        local far, fd2
                        for _, e in ipairs(foes) do
                            local ex, _, ez = Spring.GetUnitPosition(e.uid)
                            if ex then local d2 = (ex - x) ^ 2 + (ez - z) ^ 2; if not fd2 or d2 > fd2 then far, fd2 = e, d2 end end
                        end
                        if far and r.focus ~= far.uid then Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { far.uid }, {}); r.focus = far.uid end
                    end
                elseif mode == "move_stop" then
                    local rng = s.range_g > 0 and s.range_g or s.range
                    if Spring.GetUnitNearestEnemy(r.uid, rng, false) then
                        if not r.stopped then Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { x, Gy(x, z), z }, {}); r.stopped = true end
                    else
                        r.stopped = false
                        Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { fx, Gy(fx, fz), fz }, {})
                    end
                elseif mode == "ring_hold" then
                    local dx, dz = fx - (mx or x), fz - (mz or z)
                    local d = max(1, sqrt(dx * dx + dz * dz))
                    local hx, hz = fx - dx / d * 500, fz - dz / d * 500
                    local a, rr = i * 2.399963, 40 * sqrt(i)
                    local tx, tz = Clamp(c, hx + math.cos(a) * rr, hz + math.sin(a) * rr)
                    Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                elseif mode == "fight_st" or mode == "fight_nofocus" or STICKY_K[mode] then
                    if not r.lastFight or f - r.lastFight >= ORDER_EVERY then Fight(r.uid, fx, fz); r.lastFight = f end
                elseif mode == "fight_switch" then
                    -- FIGHT, and every tick a SET_TARGET on a RANDOM foe in reach (the turret must turn each time)
                    if not r.lastFight or f - r.lastFight >= ORDER_EVERY then Fight(r.uid, fx, fz); r.lastFight = f end
                    local rng = s.range_g > 0 and s.range_g or s.range
                    local cand = {}
                    for _, e in ipairs(foes) do
                        local ex, _, ez = Spring.GetUnitPosition(e.uid)
                        if ex and (ex - x) ^ 2 + (ez - z) ^ 2 <= rng * rng then cand[#cand + 1] = e end
                    end
                    if #cand > 0 then Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { cand[math.random(#cand)].uid }, {}) end
                elseif mode == "spread_line" then
                    -- rows abreast facing the foe (no stacking: every gun has a lane).  cfg (2026-12-16, combat width study):
                    --   depth (rows), gap (spacing), at (front row at at x range from the foe point), stagger (odd rows shifted half a gap),
                    --   fixed (hold where we started: front-row centre on our starting centre; the foe walks in -- no kite),
                    --   near (the foe point is the foe unit nearest our centre, not the foe centre: an advancing line),
                    --   turn (degrees, fixed only: rotate the facing -- 90 = the line's long axis points at the foe), react (s: after first
                    --   contact, pivot to face the foe), concave (degrees: bend each row into an arc of that span, ends toward the foe)
                    local px, pz = fx, fz
                    if cfg.near and nearX then px, pz = nearX, nearZ end
                    local dx, dz = px - (mx or x), pz - (mz or z)
                    local d = max(1, sqrt(dx * dx + dz * dz))
                    local ux, uz = dx / d, dz / d
                    local rng = s.range_g > 0 and s.range_g or s.range
                    local depth, gap, at = cfg.depth or 3, cfg.gap or 70, cfg.at or 0.8
                    local nPer = max(1, math.ceil(#mine / depth))
                    local row, col = math.floor((i - 1) / nPer), (i - 1) % nPer
                    r.row = row + 1
                    local fcx, fcz = px - ux * at * rng, pz - uz * at * rng     -- front-row centre
                    if cfg.fixed then
                        c.lineAt = c.lineAt or {}
                        local A = c.lineAt[cfg]
                        if not A or A.t0 ~= c.t0 then A = { x = mx or x, z = mz or z, ux = ux, uz = uz, t0 = c.t0 }; c.lineAt[cfg] = A end
                        if cfg.react and not A.contactF and Spring.GetUnitNearestEnemy(r.uid, rng, false) then A.contactF = f end
                        fcx, fcz = A.x, A.z
                        local turned = cfg.turn and not (cfg.react and A.contactF and f - A.contactF >= cfg.react * 30)
                        if turned then
                            local t = cfg.turn * math.pi / 180
                            ux, uz = A.ux * math.cos(t) - A.uz * math.sin(t), A.ux * math.sin(t) + A.uz * math.cos(t)
                        elseif cfg.turn then
                            local ex, ez = px - A.x, pz - A.z
                            local e = max(1, sqrt(ex * ex + ez * ez))
                            ux, uz = ex / e, ez / e
                        else
                            ux, uz = A.ux, A.uz
                        end
                    end
                    local tx, tz
                    local sh = (cfg.stagger and row % 2 == 1) and gap / 2 or 0
                    if cfg.concave then
                        local span = max(0.1, cfg.concave * math.pi / 180)
                        local rad0 = max(at * rng, max(gap, (nPer - 1) * gap) / span)
                        local acx, acz = fcx + ux * rad0, fcz + uz * rad0          -- the arc's centre, ahead of the front-row centre
                        local rr = rad0 + row * gap
                        local th = ((col - (nPer - 1) / 2) * gap + sh) / rr
                        local ct, st = math.cos(th), math.sin(th)
                        tx, tz = acx - rr * (ct * ux - st * uz), acz - rr * (ct * uz + st * ux)
                    else
                        local off = (col - (nPer - 1) / 2) * gap + sh
                        local bx, bz = fcx - ux * row * gap, fcz - uz * row * gap
                        tx, tz = bx - uz * off, bz + ux * off
                    end
                    tx, tz = Clamp(c, tx, tz)
                    -- deadband (user 2026-12-16): re-order only when the slot moved more than cfg.deadband from the last order
                    if not cfg.deadband or not r.ox or (tx - r.ox) ^ 2 + (tz - r.oz) ^ 2 > cfg.deadband * cfg.deadband then
                        Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                        r.ox, r.oz = tx, tz
                        c.orders = c.orders or { a = 0, b = 0 }
                        local sd = unitSide[r.uid]; if sd then c.orders[sd] = c.orders[sd] + 1 end
                    end
                end
            end
        end
    end
end

-- STICKY FOCUS (2026-12-16, arena batch 2: "in range but no target" was 25-34% of the samples in 100-unit blobs and the level-2 focus re-picked
-- the weakest every 15 frames -- a switch each time): every 5 frames a unit KEEPS its set target while it lives and is within reach (range + 30);
-- only a unit without one gets a new one: the weakest (sticky2 / 6 / nocap: hp first) or the nearest (sticky_near) foe in reach whose assigned
-- dps x K s is still under its hp (K = 2 / 6 / no cap).
local function FocusSticky(c, f, list, foes, mode)
    local K = STICKY_K[mode]
    local fl, byUid = {}, {}
    for _, e in ipairs(foes) do
        local hp = Spring.GetUnitHealth(e.uid)
        local x, _, z = Spring.GetUnitPosition(e.uid)
        if hp and x then local q = { r = e, hp = hp, x = x, z = z, dps = 0 }; fl[#fl + 1] = q; byUid[e.uid] = q end
    end
    table.sort(fl, function(p, q) return p.hp < q.hp end)
    -- the targets kept count first
    local need = {}
    for _, r in ipairs(list) do
        local s = r.s
        if s.armed and not s.static then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            local q = r.focus and byUid[r.focus]
            local reach = q and ((q.r.s.air and s.range_a or s.range_g) + 30)
            if x and q and (x - q.x) ^ 2 + (z - q.z) ^ 2 <= reach * reach then
                q.dps = q.dps + (q.r.s.air and s.dps_a or s.dps_g)
            elseif x then need[#need + 1] = { r = r, x = x, z = z } end
        end
    end
    for _, n in ipairs(need) do
        local r, s = n.r, n.r.s
        local pick, pd
        for _, e in ipairs(fl) do
            local reach = (e.r.s.air and s.range_a or s.range_g) + 30
            local d2 = (n.x - e.x) ^ 2 + (n.z - e.z) ^ 2
            if CanHurt(s, e.r.s) and e.dps * K < e.hp and d2 <= reach * reach then
                if mode ~= "sticky_near" then pick = e; break end
                if not pd or d2 < pd then pick, pd = e, d2 end
            end
        end
        if pick then
            pick.dps = pick.dps + (pick.r.s.air and s.dps_a or s.dps_g)
            Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { pick.r.uid }, {})
            r.focus = pick.r.uid
        else
            r.focus = nil
        end
    end
end

-- TURRET-AWARE FOCUS (2026-12-17, user: "See if you can get the aiming share lower ... it is a trade off"): a unit keeps its set target while it
-- lives and is within reach; a new one is the foe in reach closest to where its first weapon points now (Spring.GetUnitWeaponVectors), so the
-- turret turns as little as possible
-- (focus=4) a new target is the foe in reach with the least CROSSING speed -- velocity across the line from the gun to it (a slow shell leads a
-- crossing target most); kept while it lives and is in reach
local function FocusCross(c, f, list, foes)
    local fl, byUid = {}, {}
    for _, e in ipairs(foes) do
        local x, _, z = Spring.GetUnitPosition(e.uid)
        local vx, _, vz = Spring.GetUnitVelocity(e.uid)
        if x then local q = { r = e, x = x, z = z, vx = vx or 0, vz = vz or 0 }; fl[#fl + 1] = q; byUid[e.uid] = q end
    end
    for _, r in ipairs(list) do
        local s = r.s
        if s.armed and not s.static then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x then
                local q = r.focus and byUid[r.focus]
                local reach = s.range_g + 30
                if not (q and (x - q.x) ^ 2 + (z - q.z) ^ 2 <= reach * reach) then
                    local pick, best
                    for _, e in ipairs(fl) do
                        local ex, ez = e.x - x, e.z - z
                        local d2 = ex * ex + ez * ez
                        if d2 <= reach * reach and CanHurt(s, e.r.s) then
                            local d = math.max(1, math.sqrt(d2))
                            local cross = math.abs((e.vx * ez - e.vz * ex) / d)
                            if not best or cross < best then pick, best = e, cross end
                        end
                    end
                    if pick then Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { pick.r.uid }, {}); r.focus = pick.r.uid else r.focus = nil end
                end
            end
        end
    end
end

local function FocusTurret(c, f, list, foes)
    local fl, byUid = {}, {}
    for _, e in ipairs(foes) do
        local x, _, z = Spring.GetUnitPosition(e.uid)
        if x then local q = { r = e, x = x, z = z }; fl[#fl + 1] = q; byUid[e.uid] = q end
    end
    for _, r in ipairs(list) do
        local s = r.s
        if s.armed and not s.static then
            local x, _, z = Spring.GetUnitPosition(r.uid)
            if x then
                local q = r.focus and byUid[r.focus]
                local reach = s.range_g + 30
                if not (q and (x - q.x) ^ 2 + (z - q.z) ^ 2 <= reach * reach) then
                    local _, _, _, dx, _, dz = Spring.GetUnitWeaponVectors(r.uid, 1)
                    if not dx then local h = Spring.GetUnitHeading(r.uid) or 0; local a = h * math.pi / 32768; dx, dz = math.sin(a), math.cos(a) end
                    local dl = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
                    dx, dz = dx / dl, dz / dl
                    local pick, best
                    for _, e in ipairs(fl) do
                        local ex, ez = e.x - x, e.z - z
                        local d2 = ex * ex + ez * ez
                        if d2 <= reach * reach and CanHurt(s, e.r.s) then
                            local d = math.sqrt(d2)
                            local cosv = d > 0 and (ex * dx + ez * dz) / d or 1
                            if not best or cosv > best then pick, best = e, cosv end
                        end
                    end
                    if pick then Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { pick.r.uid }, {}); r.focus = pick.r.uid else r.focus = nil end
                end
            end
        end
    end
end

local function Level2(c, f, aliveA, aliveB, hostTick)
    local hs = c.hosts or hosts
    local modeOf = {}
    for _, side in ipairs({ "a", "b" }) do
        local ctl = c.sc.ctl and c.sc.ctl[side]
        local nm = type(ctl) == "table" and ctl.name or ctl
        if nm and MODES[nm] then modeOf[side] = nm end
    end
    if (f - c.t0) % MODE_EVERY == 0 then
        local cfgOf = function(side) local ct = c.sc.ctl and c.sc.ctl[side]; return type(ct) == "table" and ct.cfg or nil end
        if modeOf.a then ModeOrders(c, f, modeOf.a, aliveA, aliveB, cfgOf("a")) end
        if modeOf.b then ModeOrders(c, f, modeOf.b, aliveB, aliveA, cfgOf("b")) end
    end
    if (f - c.t0) % 5 == 0 then
        if STICKY_K[modeOf.a or ""] then FocusSticky(c, f, aliveA, aliveB, modeOf.a) end
        if STICKY_K[modeOf.b or ""] then FocusSticky(c, f, aliveB, aliveA, modeOf.b) end
    end
    if hostTick then
        local acted = {}
        for team, H in pairs(hs) do
            for uid, name in pairs(H.host:Update(f, H.ctx) or {}) do acted[uid] = name end
        end
        if c.claimed then
            for uid, name in pairs(acted) do
                local side = unitSide[uid]
                if side then
                    local t = c.claimed[side][name] or {}
                    c.claimed[side][name] = t
                    t[uid] = true
                end
            end
        end
        for _, side in ipairs({ "a", "b" }) do
            local x, z = TargetFor(c, side, aliveA, aliveB)
            for _, r in ipairs((not modeOf[side]) and (side == "a" and aliveA or aliveB) or {}) do
                if not r.s.static and r.s.armed then
                    if acted[r.uid] then
                        r.kited = true
                    elseif x and (r.kited or not r.lastFight or f - r.lastFight >= ORDER_EVERY)
                        and (not r.leashF or f - r.leashF > 60) then
                        Fight(r.uid, x, z)
                        r.kited, r.lastFight = false, f
                    end
                end
            end
        end
    else
        for _, H in pairs(hs) do H.host:Update(f, H.ctx, true) end
    end
    if f % 8 == 0 then                                             -- cfg.focus 5: bar_framework/shot_share.lua (2026-12-23, questions #130)
        for _, side in ipairs({ "a", "b" }) do
            local ct = c.sc.ctl and c.sc.ctl[side]
            if type(ct) == "table" and ct.cfg and (ct.cfg.focus == 5 or ct.cfg.focus == 6) then        -- (6: 5 with our own units in the blast counted, OWN = 2)
                c.share = c.share or {}
                if not c.share[side] then
                    c.share[side] = VFS.Include("LuaUI/Widgets/bar_framework/shot_share.lua").New(ct.cfg.focus == 6 and { OWN = ct.cfg.own or 2 } or nil)
                    local _, _, _, _, _, ally = Spring.GetTeamInfo(SIDE_TEAM[side], false)
                    c.share[side].ally = ally
                end
                local ids = {}
                for _, r in ipairs(side == "a" and aliveA or aliveB) do if r.s.armed and not r.s.static then ids[#ids + 1] = r.uid end end
                c.share[side].Step(f, ids)
            end
        end
    end
    if f % FOCUS_EVERY == 0 then
        local noF = { holdfire = true, move_far_st = true, fight_switch = true, fight_nofocus = true, sticky2 = true, sticky6 = true, sticky_nocap = true, sticky_near = true }
        -- cfg.focus on a mode side (2026-12-17, aiming study): 0 none (engine targeting), 1 sticky weakest (the bot's contest focus), 2 sticky
        -- nearest, 3 turret-aware sticky; absent = Focus (the weakest in reach, re-picked every FOCUS_EVERY)
        for _, side in ipairs({ "a", "b" }) do
            local ct = c.sc.ctl and c.sc.ctl[side]
            local fc = type(ct) == "table" and ct.cfg and ct.cfg.focus
            local mine, foes = (side == "a") and aliveA or aliveB, (side == "a") and aliveB or aliveA
            if fc then
                if fc == 1 then FocusSticky(c, f, mine, foes, "sticky_nocap")
                elseif fc == 2 then FocusSticky(c, f, mine, foes, "sticky_near")
                elseif fc == 3 then FocusTurret(c, f, mine, foes)
                elseif fc == 4 then FocusCross(c, f, mine, foes) end      -- (5: shot_share, below; 0: engine targeting)
            elseif not noF[modeOf[side] or ""] then Focus(c, f, mine, foes) end
        end
    end
end

-- ---- the cell state machine ----------------------------------------------------------------------------------------------
local SEAD --[[__SEAD__]]

local function EndFight(c, f, reason)
    local row = { id = c.sc.id, kind = c.sc.kind, level = c.sc.level, cell = c.i, west = c.sc.west,
                  secs = (f - c.t0) / 30, f0 = c.t0, f1 = f, cx = c.cx, cz = c.cz, reason = reason, a = SideSummary(c, "a"), b = SideSummary(c, "b") }
    row.a.dmg_dealt, row.b.dmg_dealt = row.b.dmg_taken, row.a.dmg_taken
    for _, k in ipairs({ "set", "tool_a", "tool_b", "ref", "claim", "variant", "mult", "flak", "rep", "mix" }) do row[k] = c.sc[k] end
    if c.sead then row.sead = SEAD.Row(c, f); SEAD.Stop(c) end
    if c.field then row.field = FIELD.Row(c, f) end
    if c.skirm then row.skirm = SKIRM.Row(c, f); c.skirm = nil end
    if c.stun then row.stun = STUN.Row(c, f); c.stun = nil end
    if c.claimed then
        for _, side in ipairs({ "a", "b" }) do
            local bc = {}
            for _, names in pairs((c.sc[side] or {}).beh or {}) do
                for _, n in ipairs(names.behaviors or {}) do bc[n] = 0 end
            end
            for name, set in pairs(c.claimed[side]) do
                local n = 0
                for _ in pairs(set) do n = n + 1 end
                bc[name] = n
            end
            row[side].beh_claims = bc
        end
    end
    Row(row)
    for side, S in pairs(c.share or {}) do Spring.Echo(string.format("[SHARE1] %s side %s shots %d at a doomed target %d orders %d", tostring(c.sc.id), side, S.shots, S.dup, S.given)) end
    c.share = nil
    c.hosts, c.claimed = nil, nil
    nFights = nFights + 1
    for _, side in ipairs({ "a", "b" }) do
        for _, r in ipairs(c.units[side]) do
            unitCell[r.uid], unitSide[r.uid], unitDmg[r.uid] = nil, nil, nil
            for _, H in pairs(hosts) do if H.host:Has(r.uid) then H.host:Remove(r.uid) end end
        end
    end
    c.state, c.t0 = "clear", f
    c.cleaners = nil
end

local function StepFight(c, f)
    local aliveA, aliveB = Alive(c, "a"), Alive(c, "b")
    local lvl = c.sc.level or 1
    if f % 30 == 0 then
        local reason
        local armedB = false
        for _, r in ipairs(aliveB) do if r.s.armed then armedB = true end end
        local ecoLeft = false
        for _, r in ipairs(aliveB) do if r.s.eco then ecoLeft = true end end
        if #aliveA == 0 then reason = "a_dead"
        elseif #aliveB == 0 then reason = "b_dead"
        elseif c.sc.kind == "eco" and not ecoLeft and not armedB then reason = "b_dead"
        elseif not AnyHurts(aliveA, aliveB) and not AnyHurts(aliveB, aliveA) then reason = "stalemate"
        elseif f - c.t0 >= (c.sc.fight_s or ARENA.fight_s) * 30 then reason = "timeout"
        elseif c.sead then reason = SEAD.Done(c, f)
        elseif c.stun then reason = STUN.Done(c, f) end
        if reason then EndFight(c, f, reason); return end
        if c.sc.kind ~= "sead" and c.sc.kind ~= "stun" and c.sc.kind ~= "skirm" then
            Leash(c, aliveA, f)
            Leash(c, aliveB, f)
        end
    end
    if (f - c.t0) % FIRE_EVERY == 0 then SampleFire(c, f, aliveA, "a"); SampleFire(c, f, aliveB, "b") end
    if c.stun then STUN.Step(c, f); return end
    if c.skirm then SKIRM.Step(c, f); return end
    if c.sead then SEAD.Step(c, f) end
    if c.sead and c.sead.active then
        -- side a is the SEAD controller's; side b is static
    elseif lvl == 1 then
        if (f - c.t0) % ORDER_EVERY == 0 then Level1(c, f, aliveA, aliveB) end
    else
        Level2(c, f, aliveA, aliveB, (f - c.t0) % HOST_EVERY == 0)
    end
end

FIELD = nil --[[__FIELD__]]
STUN = nil --[[__STUN__]]
SKIRM = nil --[[__SKIRM__]]

local function StepClear(c, f)
    local dt = f - c.t0
    if dt == 1 then
        local list = UnitsIn(c)
        -- and this fight's units that left the cell (aircraft)
        local seen = {}
        for _, uid in ipairs(list) do seen[uid] = true end
        for _, side in ipairs({ "a", "b" }) do
            for _, r in ipairs((c.units or {})[side] or {}) do
                if not seen[r.uid] and Spring.GetUnitDefID(r.uid) and not Spring.GetUnitIsDead(r.uid) then list[#list + 1] = r.uid end
            end
        end
        RemoveUnits(list)
        return
    end
    if dt < 20 or dt % 30 ~= 0 then return end
    local feats = FeaturesIn(c)
    local units = UnitsIn(c)
    if #feats == 0 then
        if #units > 0 then RemoveUnits(units); return end
        Say("cell %d clean after %.0fs%s", c.i, dt / 30, c.cleaners and " (wrecks reclaimed)" or "")
        c.state, c.cleaners = "idle", nil
        return
    end
    if dt > CLEAR_LIMIT_S * 30 then
        local names = {}
        for _, ft in ipairs(feats) do
            local fd = FeatureDefs[Spring.GetFeatureDefID(ft) or -1]
            local n = fd and fd.name or "?"
            names[n] = (names[n] or 0) + 1
        end
        Row({ kind = "dirty", cell = c.i, features = #feats, names = names, id = c.sc and c.sc.id })
        RemoveUnits(units)
        c.state = "dead"
        Say("cell %d DEAD: %d features left after %ds", c.i, #feats, CLEAR_LIMIT_S)
        return
    end
    if not c.cleaners then
        Give(CLEANER, CLEANERS, 0, c.cx, c.cz)
        c.cleaners = f
        return
    end
    if (f - c.cleaners) % 300 == 30 then
        local r = sqrt(2) * ((c.x1 - c.x0) / 2 + MARGIN) + 50
        local cl = {}
        for _, uid in ipairs(units) do
            local s = Info(Spring.GetUnitDefID(uid) or -1)
            if s and s.builder then cl[#cl + 1] = uid end
        end
        if f - c.cleaners < 60 * 30 then
            for _, uid in ipairs(cl) do Spring.GiveOrderToUnit(uid, CMD.RECLAIM, { c.cx, Gy(c.cx, c.cz), c.cz, r }, {}) end
        else
            -- area reclaim leaves some features (BAR's smart area reclaim filters by type): reclaim each one by id
            for i, ft in ipairs(feats) do
                local uid = cl[(i - 1) % max(1, #cl) + 1]
                if uid then
                    Spring.GiveOrderToUnit(uid, CMD.RECLAIM, { ft + Game.maxUnits }, i <= #cl and {} or { "shift" })
                end
            end
        end
    end
end

local function NextScenario(c, f)
    if qi > #queue then return end
    local sc = queue[qi]
    local ok = Spawn(c, sc)
    if ok == nil then return end           -- no room yet
    qi = qi + 1
    if ok then c.state, c.t0 = "settle", f end
end

function widget:GameFrame(f)
    if finished then return end
    if f == 10 then
        RemoveUnits(Spring.GetAllUnits() or {})       -- the commanders
        -- the arena tweakdefs (tweakdefs/arena_t2_aircon.lua): one row so a log shows whether they took
        for _, n in ipairs({ "armaca", "coraca", "legaca", "leghaca" }) do
            local d = UnitDefNames[n]
            if d then Say("tweak check %s buildSpeed=%s buildDistance=%s", n, tostring(d.buildSpeed), tostring(d.buildDistance)) end
        end
        return
    end
    if f == 12 then
        local px, pz = (ARENA.power or {})[1] or 6144, (ARENA.power or {})[2] or 6144
        for team = 0, 1 do
            local k = 0
            for _, name in ipairs({ "corafus", "coruwadves" }) do
                for _ = 1, POWER[name] do
                    local x = px + (team == 0 and -1 or 1) * (80 + 130 * (k % 2))
                    local z = pz + (floor(k / 2) - 1) * 130
                    Give(name, 1, team, x, z)
                    k = k + 1
                end
            end
        end
        return
    end
    if f == 40 then
        for _, uid in ipairs(Spring.GetAllUnits() or {}) do power[uid] = true end
        local e0 = select(1, Spring.GetTeamResources(0, "energy")) or 0
        Say("power: %d buildings, team 0 energy %.0f", #Spring.GetAllUnits(), e0)
        for _, c in ipairs(cells) do
            for _, ft in ipairs(Spring.GetFeaturesInRectangle(c.x0 - MARGIN, c.z0 - MARGIN, c.x1 + MARGIN, c.z1 + MARGIN) or {}) do
                c.base[ft] = true
            end
            c.state = "idle"
        end
        startClock = Spring.GetTimer()
        Say("arena: %d cells, %d scenarios, %d units left after commander removal", #cells, #queue, #Spring.GetAllUnits())
        return
    end
    if f < 40 then return end
    local busy = false
    for _, c in ipairs(cells) do
        if c.state == "idle" then NextScenario(c, f)
        elseif c.state == "settle" then
            if f - c.t0 >= SETTLE_F then
                Collect(c)
                if (c.sc.level or 1) == 2 then AssignBehaviours(c) end
                if (c.sc.level or 1) == 3 then AssignTool(c) end
                c.state, c.t0 = "fight", f
                c.fire, c.lineAt, c.shotStat, c.orders, c.dyn, c.dynStat, c.res = nil, nil, nil, nil, nil, nil, nil   -- per fight (2026-12-16: c.fire was per CELL, so every fight's fire stats included the earlier fights in that cell)
                if SEAD and c.sc.kind == "sead" then SEAD.Start(c, f) end
                if c.sc.kind == "stun" then STUN.Start(c, f) end
                if c.sc.kind == "skirm" then SKIRM.Start(c, f) end
                local aliveA, aliveB = Alive(c, "a"), Alive(c, "b")
                if (c.sc.level or 1) == 1 and not c.stun and not c.skirm and not (c.sead and c.sead.active) then Level1(c, f, aliveA, aliveB) end
            end
        elseif c.state == "fight" then if c.field then FIELD.Step(c, f) else StepFight(c, f) end
        elseif c.state == "clear" then StepClear(c, f) end
        if c.state ~= "idle" and c.state ~= "dead" then busy = true end
    end
    if f % 1800 == 0 then
        Say("frame %d: %d/%d scenarios started, %d fights logged, %d units, %.0fs wall", f, qi - 1, #queue, nFights,
            #Spring.GetAllUnits(), startClock and Spring.DiffTimers(Spring.GetTimer(), startClock) or 0)
    end
    local alive = false
    for _, c in ipairs(cells) do if c.state ~= "dead" then alive = true end end
    if not alive and not finished then
        for i = qi, #queue do Row({ kind = "skip", id = queue[i].id, why = "every cell is dead" }) end
        qi = #queue + 1
    end
    if qi > #queue and not busy then
        finished = true
        Say("DONE: %d fights in %d frames", nFights, f)
        Spring.SendCommands("quitforce")
    end
end

function widget:UnitCommand(uid, defID, team, cmdID)
    if SKIRM then SKIRM.Command(uid, cmdID) end
end

function widget:UnitDestroyed(uid, defID, team)
    if SEAD then SEAD.Destroyed(uid) end
    if power[uid] then
        power[uid] = nil
        Say("POWER LOST: %s of team %d", (UnitDefs[defID] or {}).name or "?", team)
    end
end

function widget:UnitDamaged(uid, defID, team, damage, paralyzer, weaponDefID, projectileID, attackerID, attackerDefID)
    if SEAD then SEAD.Damaged(uid, defID, team, damage, paralyzer, weaponDefID, projectileID, attackerID, attackerDefID) end
    if paralyzer or not unitSide[uid] then return end
    local s = Info(defID)
    local cur = unitDmg[uid] or 0
    unitDmg[uid] = min(s and s.hp or 1e9, cur + (damage or 0))
    -- (2026-12-16, exposure study) per side HIT.  Widgets get no weapon / projectile / attacker, so a hit is classed by its size: >= half the
    -- attacker's shell damage (the other side's first unit's best weapon, s.shot -- single-unit sides) = a shell that landed on this unit,
    -- smaller = splash (or a grazing hit).  Units hit per shell ~ hits / full.  eff = damage that counted (capped at the hp left).
    local c, vSide = unitCell[uid], unitSide[uid]
    if c and c.skirm then SKIRM.Damaged(c, vSide, damage or 0, attackerID) end
    if c and (damage or 0) > 0 and c.units then
        local att = c.units[vSide == "a" and "b" or "a"][1]
        local shot = att and att.s.shot or 0
        c.shotStat = c.shotStat or {}
        local S = c.shotStat[vSide]
        if not S then S = { hits = 0, full = 0, splash_dmg = 0, raw = 0, eff = 0 }; c.shotStat[vSide] = S end
        S.hits, S.raw, S.eff = S.hits + 1, S.raw + damage, S.eff + min(damage, max(0, (s and s.hp or 1e9) - cur))
        if shot > 0 and damage >= 0.5 * shot then S.full = S.full + 1 else S.splash_dmg = S.splash_dmg + damage end
    end
end
