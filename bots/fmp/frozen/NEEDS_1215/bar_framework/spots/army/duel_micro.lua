-- bar_framework/spots/army/duel_micro.lua  (2026-12-15, DUEL_v2: spacing in contact, 6 Hz; MOVE orders only)
-- The replay study, part 2 (knowledge/bar_play/unit_control.md section 2): in contact top players keep every unit moving at the edge of
-- its range, mostly sideways and back (1v1 contact moves: 53% back, 32% side, 11% forward):
--   * units are ordered at ~1.2x their own range from the nearest enemy and kill at ~0.7x (step in, fire, step out);
--   * a unit that outranges its target stays outside the target's reach (Leveler vs Incisor: 18k killed for 2.6k lost);
--   * back steps of ~500 when the enemy closes in or a unit is hurt; side steps of ~250 hold the distance;
--   * ahead by 2x or more (local force, duel_groups' g.ratio): close in to ~0.7x range.
-- A unit with an armed enemy ground unit within CONTACT x max(own range, its range) is ours for CTL_S (M.ctl[u]); duel_groups leaves it
-- alone until then.  A group in "retreat" is not micro'd (it is leaving).  Enemies come from a fogged cylinder query per group (what we can
-- see now), bucketed on a grid (PERFORMANCE.md: no O(n^2) over units).
local M = {}

M.CFG = {
    CONTACT    = 1.6,     -- in contact: the nearest armed enemy within this x the larger of the two ranges
    GAP        = 9,       -- frames between two micro orders to a unit (0.3 s; top players: 0.27 s median)
    CTL_S      = 1.2,     -- a micro'd unit stays the micro's this long after its last order
    COMMIT     = 2.0,     -- local force at which units close to CLOSE x their range
    CLOSE      = 0.7,
    EVEN       = 0.9,     -- even: hold at this x own range (firing, at the edge)
    OUTRANGE_PAD = 50,    -- outranging: stay at the enemy's range + this (at least 0.8x own)
    HURT       = 0.35,    -- under this hp share a unit backs out of the enemy's reach
    BACK_STEP  = 500, SIDE_STEP = 230, BAND = 60,
    SIDE_FLIP_S = 3,
    CELL       = 300,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S = M.CFG, A.S
    local MI = { ctl = {}, n = 0, back = 0, side = 0, fwd = 0 }
    local MD = A.model
    local ENEMY = Spring.ENEMY_UNITS or -4

    local function clampMap(x, z) return math.max(40, math.min(S.map.W - 40, x)), math.max(40, math.min(S.map.Z - 40, z)) end

    local function enemiesAround(x, z, r)
        local grid, n = {}, 0
        for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, r, ENEMY) or {}) do
            if Spring.GetUnitAllyTeam(e) ~= A.ally then
                local def = Spring.GetUnitDefID(e)
                local ud = def and UnitDefs[def]
                if ud and not ud.canFly then
                    local st = MD.Stats(def)
                    if st and st.dpsG > 0 then
                        local ex, ez = A.Pos(e)
                        if ex then
                            local k = math.floor(ex / C.CELL) .. ":" .. math.floor(ez / C.CELL)
                            local l = grid[k]; if not l then l = {}; grid[k] = l end
                            l[#l + 1] = { u = e, x = ex, z = ez, r = st.rG, static = st.static }
                            n = n + 1
                        end
                    end
                end
            end
        end
        return grid, n
    end

    local function nearest(grid, x, z, R)
        local best, bd
        local c0x, c1x = math.floor((x - R) / C.CELL), math.floor((x + R) / C.CELL)
        local c0z, c1z = math.floor((z - R) / C.CELL), math.floor((z + R) / C.CELL)
        for cx = c0x, c1x do
            for cz = c0z, c1z do
                for _, e in ipairs(grid[cx .. ":" .. cz] or {}) do
                    local d = D(x, z, e.x, e.z)
                    if d <= R and (not bd or d < bd) then best, bd = e, d end
                end
            end
        end
        return best, bd
    end

    function MI.Fast(f)
        local G = A.duel_groups
        if not G or not G.groups then return end
        for _, name in ipairs({ "main", "home", "raid" }) do
            local g = G.groups[name]
            if g and #g.units > 0 and g.state ~= "retreat" then
                local rad = 0
                for _, p in ipairs(g.units) do
                    local x, z = A.Pos(p.u)
                    if x then p.x, p.z = x, z; rad = math.max(rad, D(x, z, g.cx, g.cz)) end
                end
                local grid, n = enemiesAround(g.cx, g.cz, math.min(rad, 2500) + 900)
                if n > 0 then
                    local ratio = g.ratio or 1
                    for _, p in ipairs(g.units) do
                        local st = MD.Stats(p.def)
                        local myR = st and st.rG or 0
                        if myR > 0 and Spring.ValidUnitID(p.u) then
                            local e, d = nearest(grid, p.x, p.z, C.CONTACT * math.max(myR, 400))
                            if e and d <= C.CONTACT * math.max(myR, e.r) then
                                local want
                                local hp = A.HpFrac(p.u)
                                if hp < C.HURT then
                                    want = e.r + C.BACK_STEP * 0.5
                                elseif ratio >= C.COMMIT then
                                    want = C.CLOSE * myR
                                elseif myR > e.r + C.OUTRANGE_PAD then
                                    want = math.max(e.r + C.OUTRANGE_PAD, 0.8 * myR)
                                else
                                    want = C.EVEN * myR
                                end
                                local dd = math.max(1, d)
                                local ax, az = (p.x - e.x) / dd, (p.z - e.z) / dd       -- away from the enemy
                                local tx, tz, how
                                if d < want - C.BAND then
                                    local step = math.min(C.BACK_STEP, want - d + 200)
                                    tx, tz, how = p.x + ax * step, p.z + az * step, "back"
                                elseif d > want + C.BAND * 1.5 then
                                    tx, tz, how = e.x + ax * want, e.z + az * want, "fwd"
                                else
                                    local sgn = ((p.u + math.floor(f / (C.SIDE_FLIP_S * 30))) % 2 == 0) and 1 or -1
                                    tx, tz = p.x - az * C.SIDE_STEP * sgn, p.z + ax * C.SIDE_STEP * sgn
                                    tx, tz = tx + ax * (want - d), tz + az * (want - d)
                                    how = "side"
                                end
                                tx, tz = clampMap(tx, tz)
                                if A.Order(p.u, "mic:" .. how, CMD.MOVE, { tx, A.Ground(tx, tz), tz }, {}, C.GAP) then
                                    MI.n = MI.n + 1
                                    MI[how] = (MI[how] or 0) + 1
                                end
                                MI.ctl[p.u] = f + math.floor(C.CTL_S * 30)
                            end
                        end
                    end
                end
            end
        end
    end

    function MI.Tick(f)
        if f % 1800 < 15 then
            A.Log(string.format("micro %s orders %d back %d side %d fwd %d", A.Clock(f), MI.n, MI.back or 0, MI.side or 0, MI.fwd or 0))
        end
    end

    function MI.OwnDestroyed(uid) MI.ctl[uid] = nil end

    return MI
end

return M
