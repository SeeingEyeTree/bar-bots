-- bar_framework/spots/army/intel.lua  (2026-12-11, BANSHEE_DROP: what we know about the enemy)
-- One fogged scan a second (GetAllUnits through the team's eyes; port of LICHE_HUNT's HuntScan): a record per enemy unit we have seen, with
-- its weapon stats from model.lua.  Threats are EVERY armed record (commanders too: their lasers hit aircraft; LICHE_HUNT counted only
-- onlyTargets-vtol weapons), in a bucket grid for point queries; a mobile record's position grows uncertain with age (speed x age / 2).
-- Targets: labs, build power (cons, nanos), energy, mexes, armed buildings, commanders, enemy aircraft.  Bases = clusters of them (BASE_R).
-- Stale areas: the enemy's mex groups and map cells, by when we last saw them (for scouts and idle units).
--
--   I.Scan(f)                         (army.lua: every SCAN_EVERY frames)
--   I.AirThreats(x, z, pad) / I.GroundThreats(x, z, pad)   -> list of records whose weapon reaches (x, z)
--   I.Items(W)                        -> target items { u, def, x, z, value (x W[kind]), hp, kind } (not commanders)
--   I.Bases()                         -> { x, z, labs, bp, eco, def, coms, value, n }
--   I.Stalest(x, z, avoid)            -> { x, z, key } the area most worth a look
--   I.rec[u], I.coms, I.air (enemy aircraft seen in the last minute), I.nAirLabs, I.ver (bumped each scan)
local M = {}

M.CFG = {
    SCAN_EVERY  = 30,
    MOBILE_TTL  = 45 * 30,    -- a mobile record nobody has seen for this long is dropped
    COM_TTL     = 240 * 30,   -- ... a commander's after this (game 1: the strikes planned with 0 damage met the commanders they had forgotten)
    PRIORS      = true,       -- a commander is assumed at each enemy team's start until that team's commander is seen
    UNCERT_MAX  = 500,
    COM_UNCERT_MAX = 300,     -- (commanders stay near their base: a stale one is kept close to where it was seen)
    CELL        = 1000,       -- threat grid
    BASE_R      = 1000,
    MAP_CELL    = 1536,
    AIR_MEMORY  = 60 * 30,
}

local function D2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end

function M.New(A)
    local C, S, MD = M.CFG, A.S, A.model
    local I = { rec = {}, coms = {}, air = {}, ver = 0, grid = {}, maxR = 0, groups = {}, cells = {}, nAirLabs = 0, labsSeen = {} }

    -- enemy mex spots in groups of up to 3 (a start is a mex trio), and the map in cells
    do
        local spots = {}
        for _, s in ipairs(S.map.mex) do if not s.ours then spots[#spots + 1] = s end end
        local used = {}
        for i, sp in ipairs(spots) do
            if not used[i] then
                used[i] = true
                local g = { sp }
                for _ = 1, 2 do
                    local bj, bd
                    for j, o in ipairs(spots) do
                        if not used[j] then
                            local d = D2(sp.x, sp.z, o.x, o.z)
                            if d < 700 * 700 and (not bd or d < bd) then bj, bd = j, d end
                        end
                    end
                    if bj then used[bj] = true; g[#g + 1] = spots[bj] end
                end
                local sx, sz = 0, 0
                for _, o in ipairs(g) do sx, sz = sx + o.x, sz + o.z end
                I.groups[#I.groups + 1] = { x = sx / #g, z = sz / #g, n = #g, seen = -1e9, key = "g" .. i }
            end
        end
        local G = C.MAP_CELL
        for x = G / 2, S.map.W, G do
            for z = G / 2, S.map.Z, G do I.cells[#I.cells + 1] = { x = x, z = z, seen = -1e9, key = "c" .. x .. ":" .. z } end
        end
    end

    local function kindOf(ud)
        if ud.customParams and ud.customParams.iscommander then return "com" end
        if ud.isFactory then return "lab" end
        if ud.canFly then return (#(ud.weapons or {}) > 0) and "air" or "airu" end
        if ud.isBuilder and (ud.buildSpeed or 0) > 0 then return "bp" end
        local st = MD.Stats(ud.id)
        if (ud.speed or 0) == 0 then
            if (ud.extractsMetal or 0) > 0 then return "mex" end
            if (ud.energyMake or 0) > 0 or (ud.windGenerator or 0) > 0 or (ud.tidalGenerator or 0) > 0 then return "energy" end
            if st and (st.dpsA > 0 or st.dpsG > 0) then return "def" end
            return "bld"
        end
        if st and (st.dpsA > 0 or st.dpsG > 0) then return "unit" end
        return "unitu"
    end

    -- priors: an assumed commander at each enemy start (Spring.GetTeamStartPosition is public)
    I.starts = {}
    do
        local gaia = Spring.GetGaiaTeamID()
        for _, t in ipairs(Spring.GetTeamList() or {}) do
            local at = select(6, Spring.GetTeamInfo(t, false))
            local x, _, z = Spring.GetTeamStartPosition(t)
            if t ~= gaia and at ~= A.ally and x and x > 0 then I.starts[#I.starts + 1] = { x = x, z = z, team = t, key = "start" .. t } end
        end
    end
    if C.PRIORS then
        local cdef = UnitDefNames and UnitDefNames.armcom and UnitDefNames.armcom.id
        local gaia = Spring.GetGaiaTeamID()
        for _, t in ipairs(Spring.GetTeamList() or {}) do
            local at = select(6, Spring.GetTeamInfo(t, false))
            if t ~= gaia and at ~= A.ally and cdef then
                local x, _, z = Spring.GetTeamStartPosition(t)
                if x and x > 0 then
                    local key = "prior" .. t
                    I.rec[key] = { u = key, def = cdef, kind = "com", static = true, speed = 0, value = 0, armed = true, first = 0, f = 0,
                                   team = t, x = x, z = z, prior = true, st = MD.Stats(cdef) }
                    I.coms[key] = I.rec[key]
                end
            end
        end
    end

    function I.Uncert(r, f)
        if r.static then return 0 end
        return math.min(r.kind == "com" and C.COM_UNCERT_MAX or C.UNCERT_MAX, (r.speed or 0) * (f - r.f) / 60)
    end

    local function gridAdd(r)
        local k = math.floor(r.x / C.CELL) .. ":" .. math.floor(r.z / C.CELL)
        local l = I.grid[k]
        if not l then l = {}; I.grid[k] = l end
        l[#l + 1] = r
    end

    function I.Scan(f)
        local units = Spring.GetAllUnits() or {}
        -- (game 79: the first Banshee strike went for a critter_crab at 0:33 and never ended; every later Banshee joined it) Gaia's units
        -- (critters, map features as units) are not enemies
        I.gaiaAlly = I.gaiaAlly or (Spring.GetGaiaTeamID and select(6, Spring.GetTeamInfo(Spring.GetGaiaTeamID()))) or -99
        for _, u in ipairs(units) do
            local at = Spring.GetUnitAllyTeam(u)
            if at and at ~= A.ally and at ~= I.gaiaAlly then
                local def = Spring.GetUnitDefID(u)
                local x, _, z = Spring.GetUnitPosition(u)
                if def and UnitDefs[def] and (UnitDefs[def].name or ""):sub(1, 7) == "critter" then def = nil end
                if def and x then
                    local r = I.rec[u]
                    if not r then
                        local ud = UnitDefs[def]
                        local st = MD.Stats(def)
                        r = { u = u, def = def, kind = kindOf(ud), static = (ud.speed or 0) == 0, speed = ud.speed or 0, value = A.Value(def),
                              armed = st and (st.dpsA > 0 or st.dpsG > 0), first = f, team = Spring.GetUnitTeam(u) }
                        r.st = st
                        I.rec[u] = r
                        if r.kind == "com" then
                            I.coms[u] = r
                            local pk = "prior" .. tostring(r.team)
                            if I.rec[pk] then I.rec[pk] = nil; I.coms[pk] = nil end
                        end
                        if r.kind == "lab" and not I.labsSeen[u] then
                            I.labsSeen[u] = true
                            local air = false
                            for _, bo in ipairs(ud.buildOptions or {}) do if UnitDefs[bo] and UnitDefs[bo].canFly then air = true end end
                            r.airLab = air
                            if air then I.nAirLabs = I.nAirLabs + 1 end
                            A.Log(string.format("seen %s %s %d at %.0f,%.0f %s", air and "AIR lab" or "lab", ud.name, u, x, z, A.Clock(f)))
                        end
                    end
                    r.x, r.z, r.f = x, z, f
                    local hp = Spring.GetUnitHealth(u)
                    if hp then r.hp = hp end
                    if r.kind == "air" then I.air[u] = f end
                end
            end
        end
        -- forget what is gone: a record whose spot we can see with no unit there; mobile records after MOBILE_TTL
        for u, r in pairs(I.rec) do
            local gone = false
            if r.prior then
                -- a prior stays until the team's commander is seen (above)
            elseif r.f < f then
                if Spring.IsPosInLos(r.x, A.Ground(r.x, r.z), r.z, A.ally) and not Spring.GetUnitPosition(u) then gone = true
                elseif not r.static and f - r.f > (r.kind == "com" and C.COM_TTL or C.MOBILE_TTL) then gone = true end
            end
            if gone then I.rec[u] = nil; I.coms[u] = nil end
        end
        for u, af in pairs(I.air) do if f - af > C.AIR_MEMORY or not I.rec[u] then I.air[u] = nil end end
        for _, g in ipairs(I.groups) do if Spring.IsPosInLos(g.x, A.Ground(g.x, g.z), g.z, A.ally) then g.seen = f end end
        for _, c in ipairs(I.cells) do if Spring.IsPosInLos(c.x, A.Ground(c.x, c.z), c.z, A.ally) then c.seen = f end end
        -- the threat grid
        I.grid, I.maxR = {}, 0
        for _, r in pairs(I.rec) do
            if r.armed and r.st then
                gridAdd(r)
                I.maxR = math.max(I.maxR, r.st.rA, r.st.rG)
            end
        end
        I.ver = I.ver + 1
    end

    function I.EnemyDestroyed(uid) I.rec[uid] = nil; I.coms[uid] = nil; I.air[uid] = nil end

    local function threats(x, z, pad, air)
        local out, f = {}, S.frame
        local reach = I.maxR + pad + C.UNCERT_MAX
        local c0x, c1x = math.floor((x - reach) / C.CELL), math.floor((x + reach) / C.CELL)
        local c0z, c1z = math.floor((z - reach) / C.CELL), math.floor((z + reach) / C.CELL)
        for cx = c0x, c1x do
            for cz = c0z, c1z do
                for _, r in ipairs(I.grid[cx .. ":" .. cz] or {}) do
                    local rr = (air and r.st.rA or r.st.rG)
                    local dps = air and r.st.dpsA or r.st.dpsG
                    if dps > 0 and rr > 0 then
                        local unc = I.Uncert(r, f)
                        rr = math.max(rr, (air and r.st.dgun and r.st.dgun.range or 0)) + pad + unc
                        if D2(x, z, r.x, r.z) < rr * rr then r.unc = unc; out[#out + 1] = r end
                    end
                end
            end
        end
        return out
    end
    function I.AirThreats(x, z, pad) return threats(x, z, pad or MD.CFG.PAD, true) end
    function I.GroundThreats(x, z, pad) return threats(x, z, pad or MD.CFG.PAD, false) end

    -- target items for strikes (no commanders, no aircraft), value x W[kind]
    function I.Items(W)
        local out = {}
        for u, r in pairs(I.rec) do
            local w = W[r.kind]
            if w and w > 0 and r.x and not r.prior then
                out[#out + 1] = { u = u, def = r.def, x = r.x, z = r.z, value = r.value * w, hp = r.hp or (r.st and r.st.hp) or 100, kind = r.kind,
                                  static = r.static }
            end
        end
        return out
    end

    function I.Bases()
        local bases, R2 = {}, C.BASE_R * C.BASE_R
        for _, r in pairs(I.rec) do
            if r.static or r.kind == "com" or r.kind == "bp" then
                local home
                for _, b in ipairs(bases) do if D2(r.x, r.z, b.x, b.z) < R2 then home = b; break end end
                if not home then
                    home = { x = r.x, z = r.z, n = 0, labs = {}, bp = {}, eco = {}, def = {}, coms = {}, value = 0 }
                    bases[#bases + 1] = home
                end
                local k = r.kind
                local l = (k == "lab" and home.labs) or (k == "bp" and home.bp) or ((k == "energy" or k == "mex") and home.eco)
                    or (k == "def" and home.def) or (k == "com" and home.coms) or nil
                if l then l[#l + 1] = r end
                home.n = home.n + 1
                home.value = home.value + (k == "com" and 0 or r.value)
                home.x, home.z = home.x + (r.x - home.x) / home.n, home.z + (r.z - home.z) / home.n
            end
        end
        return bases
    end

    function I.Stalest(x, z, avoid, cellsToo)
        local f, best, bs = S.frame, nil, nil
        local function try(p)
            if avoid and avoid[p.key] then return end
            local age = math.min(f - p.seen, 180 * 30)
            local sc = age / (1 + math.sqrt(D2(x, z, p.x, p.z)) / 3000)
            if not bs or sc > bs then best, bs = p, sc end
        end
        for _, g in ipairs(I.groups) do try(g) end
        for u, r in pairs(I.coms) do
            if f - r.f > 20 * 30 then try({ x = r.x, z = r.z, seen = r.f, key = "com" .. u }) end
        end
        if cellsToo then
            for _, c in ipairs(I.cells) do
                if D2(c.x, c.z, S.base.x, S.base.z) > 3000 * 3000 then try(c) end
            end
        end
        return best
    end

    function I.Tick(f) if f % C.SCAN_EVERY < 15 then I.Scan(f) end end

    return I
end

return M
