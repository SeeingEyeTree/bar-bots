-- bar_framework/spots/army/air.lua  (2026-12-11, BANSHEE_DROP: fighters and the scout)
-- User: "Make sure to build fighters as needed. Make sure to make one scout after the first 4 banshes to see if there are any air labs and
-- where all the bases are."
--   Fighters (Falcons from the T1 plant until the T2 plant is up, then Highwinds): wanted = FIG_PER_AIR x enemy aircraft seen in the last
--     minute (+ ESCORT_N while an Abductor is alive), at most FIG_MAX.  ESCORT_N guard the Abductor during a drop; the rest go after enemy
--     aircraft near our things (FIGHT), else wait at the gunships' rally.
--   The scout (Blink, production queues it after the 4th Banshee): the stalest enemy mex group, then map cells, stopping SCOUT_SHORT short
--     (a commander's laser reaches ~300) and short of known air weapons; rebuilt (at most SCOUTS_MAX) while no enemy air lab or base is known.
local M = {}

M.CFG = {
    FIG_PER_AIR = 1.0,
    FIG_MIN_SEEN = 2,       -- once any enemy aircraft is seen, at least this many fighters (game 9: enemy Avengers killed the Banshees -- even
                            -- on our side -- while the T1 plant had stopped making Falcons when the T2 plant went up)
    FIG_MAX     = 12,
    ESCORT_N    = 2,
    INTERCEPT_R = 3000,
    SCOUT_SHORT = 450,
    SCOUTS_MAX  = 3,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S = M.CFG, A.S
    local R = { goal = {}, lastScoutDeath = -1e9 }

    local function nAir()
        local n = 0
        for _ in pairs(A.intel and A.intel.air or {}) do n = n + 1 end
        return n
    end

    -- fighters wanted from a tier (1 = the T1 plant, only while there is no T2 plant; 2 = the T2 plant)
    -- fighters wanted, counted over both kinds: each plant makes them while the total (with its own queue) is short
    function R.FigWant(tier)
        local n = nAir()
        local want = math.ceil(C.FIG_PER_AIR * n)
        if n > 0 then want = math.max(want, C.FIG_MIN_SEEN) end
        if A.Count("abductor") > 0 then want = want + C.ESCORT_N end
        want = math.min(C.FIG_MAX, want)
        if tier == 1 then return want - A.Count("fig2") end
        return want - A.Count("fig")
    end

    function R.WantScout()
        if not A.intel then return false end
        if A.Count("scout") > 0 or (A.made.scout or 0) == 0 or (A.made.scout or 0) >= C.SCOUTS_MAX then return false end
        if S.frame - R.lastScoutDeath < 60 * 30 then return false end
        return A.intel.nAirLabs == 0 or #A.intel.Bases() < 3
    end

    function R.OwnDestroyed(uid, def, kind)
        if kind == "scout" then R.lastScoutDeath = S.frame end
        R.goal[uid] = nil
    end

    local function ourPoints()
        local pts = { { S.base.x, S.base.z } }
        for _, L in ipairs((A.front and A.front.lanes) or {}) do if (L.nArr or 0) > 0 then pts[#pts + 1] = { L.cx, L.cz } end end
        if A.labs and A.labs.front and A.Valid(A.labs.front) then pts[#pts + 1] = { A.Pos(A.labs.front) } end
        -- and the gunships (game 9: they died to fighters between strikes)
        local k = 0
        for _, kind in ipairs({ "gunship", "gunship2" }) do
            for _, u in ipairs(A.List(kind)) do
                k = k + 1
                if k % 2 == 1 and k <= 16 then local x, z = A.Pos(u); if x then pts[#pts + 1] = { x, z } end end
            end
        end
        return pts
    end

    local function fighters(f)
        local figs = {}
        for _, k in ipairs({ "fig2", "fig" }) do for _, u in ipairs(A.List(k)) do if not A.Fleeing(u) then figs[#figs + 1] = u end end end
        if #figs == 0 then return end
        local i = 1
        if A.drop and A.drop.Active and A.drop.Active() then
            local t = A.drop.T()
            for _ = 1, C.ESCORT_N do
                if figs[i] then A.Order(figs[i], "esc" .. t, CMD.GUARD, { t }, {}); i = i + 1 end
            end
        end
        -- enemy aircraft near our things
        local targets = {}
        local pts = ourPoints()
        for u in pairs(A.intel.air) do
            local r = A.intel.rec[u]
            local covered = false
            if r and r.x then
                for _, t in ipairs(A.intel.AirThreats(r.x, r.z, 0)) do if t.static then covered = true; break end end
            end
            if r and r.x and not covered then
                for _, p in ipairs(pts) do
                    if D(r.x, r.z, p[1], p[2]) < C.INTERCEPT_R then targets[#targets + 1] = r; break end
                end
            end
        end
        local rx, rz = S.base.x + (S.map.ex - S.base.x) * 0.25, S.base.z + (S.map.ez - S.base.z) * 0.25
        for j = i, #figs do
            local u = figs[j]
            local x, z = A.Pos(u)
            local best, bd
            for _, r in ipairs(targets) do
                local d = D(x, z, r.x, r.z)
                if not bd or d < bd then best, bd = r, d end
            end
            if best then
                A.Order(u, "fint" .. math.floor(best.x / 300) .. ":" .. math.floor(best.z / 300), CMD.FIGHT, { best.x, A.Ground(best.x, best.z), best.z }, {})
            else
                A.MoveTo(u, "fwait", rx, rz)
            end
        end
    end

    local function scouts(f)
        for _, u in ipairs(A.List("scout")) do
            if not A.Fleeing(u) then
                local x, z = A.Pos(u)
                local g = R.goal[u]
                if not (g and D(x, z, g.x, g.z) > 300 and f - g.f < 45 * 30) then
                    local avoid = {}
                    for o, og in pairs(R.goal) do if o ~= u then avoid[og.key] = true end end
                    if g then avoid[g.key] = true end
                    local allSeen = true
                    for _, gr in ipairs(A.intel.groups) do if gr.seen < 0 then allSeen = false; break end end
                    local p = A.intel.Stalest(x, z, avoid, allSeen)
                    if p then
                        local dd = math.max(1, D(x, z, p.x, p.z))
                        local k = math.max(0, dd - C.SCOUT_SHORT) / dd
                        local gx, gz = x + (p.x - x) * k, z + (p.z - z) * k
                        for _ = 1, 3 do
                            if #A.intel.AirThreats(gx, gz, 100) == 0 then break end
                            gx, gz = gx + (x - gx) * 0.3, gz + (z - gz) * 0.3
                        end
                        R.goal[u] = { x = gx, z = gz, f = f, key = p.key }
                        Spring.GiveOrderToUnit(u, CMD.MOVE, { gx, A.Ground(gx, gz), gz }, {})
                    end
                end
            end
        end
    end

    function R.Tick(f)
        if not A.intel or f % 30 >= 15 then return end
        fighters(f)
        scouts(f)
    end

    return R
end

return M
