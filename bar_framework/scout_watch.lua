-- bar_framework/scout_watch.lua  (early_pair's TOUR.WATCH; off by default)
-- User 2026-12-26 (#333): "the macro of the bot is very greedy at the start, it tries to only make units if it needs to ... I think that is good, we just need to see the units further out ... We just want to see the
-- enemy units move out from their base, and I think with enough scouts and them staying alive just at the edge that gives us all the information needed".
-- (Games 8-12: 3-4 scouts to 6:00, all at the newest building to shoot at it (scout_post.lua); the raiders of 6:00-8:00 first seen 14-51 s before they were at our base.)
--   stations  points on a line OUT outside their outermost buildings, GAP apart, the one toward our base first, then in turn to both sides; none off the map.  At most N.
--   who       the scouts of the tour groups, the nearest one to each free station; it keeps its station; what is left over is scout_post's / the tour's
--   alive     an armed ground unit nearer than its sight + SEE or its range + RNG (a Blitz sees 350, a scout 600): straight away from it, else back to the station.  Nothing is chased or shot at on purpose.
--             Their nanos the same, from NANO outside their reach.
--   way       to a station on another side: along the line, not through their base
-- From their base found to UNTIL_S.  O(scouts x armed enemies seen lately + their nanos) at 2 Hz.  [EP] rows "watch".
local M = {}
M.DEFAULTS = { N = 10, OUT = 550, GAP = 1000, SEE = 90, RNG = 180, FRESH = 90, UNTIL_S = 900, SAY_S = 30, SIDE = 0.6, EDGE = 200, NANO = 80 }

function M.New(X, cfg)
    local P = {}
    for k, v in pairs(M.DEFAULTS) do P[k] = v end
    for k, v in pairs(type(cfg) == "table" and cfg or {}) do
        if M.DEFAULTS[k] == nil then Spring.Echo("[EP] WATCH option '" .. tostring(k) .. "' is not one (typo?)") end
        P[k] = v
    end
    local EI, MM, Dist = X.EI, X.MM, X.Dist
    local line, stations, lineF = {}, {}, -1e9
    local foes, foesF = {}, -1
    local at = {}                                       -- [uid] = sector of its station
    local sayF, fled = 0, 0

    -- the line round their base (rg: early_pair's Ring, its sectors' outermost buildings) and the stations on it
    local function Line(frame, rg)
        if frame - lineF < 60 then return end
        lineF, line, stations = frame, {}, {}
        local n = X.C.TOUR.SECT
        local mx, mz = MM.MapSize()
        for i = 0, n - 1 do
            local a = (i + 0.5) / n * 2 * math.pi
            local r = math.max(X.C.TOUR.MIN_R, rg.far and rg.far[i] or 0) + P.OUT
            local x, z = rg.x + math.cos(a) * r, rg.z + math.sin(a) * r
            if x > P.EDGE and z > P.EDGE and x < mx - P.EDGE and z < mz - P.EDGE then line[i] = { x = x, z = z } end
        end
        local hx, hz = MM.Base()
        local i0 = math.floor((math.atan2(hz - rg.z, hx - rg.x) % (2 * math.pi)) / (2 * math.pi) * n)
        local taken = {}
        local function Try(i)
            local p = line[i]
            if not p or #stations >= P.N then return end
            for _, s in ipairs(stations) do if Dist(s.x, s.z, p.x, p.z) < P.GAP then return end end
            stations[#stations + 1] = { i = i, x = p.x, z = p.z }
        end
        Try(i0)
        for k = 1, math.floor(n / 2) do Try((i0 + k) % n); Try((i0 - k) % n) end
    end
    local function Foes(frame)
        if foesF == frame then return end
        foes, foesF = {}, frame
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c.hitsGnd and not c.air and not c.aaOnly and (not c.mobile or frame - rec.frame <= P.FRESH) then
                local d = UnitDefs[rec.defID] or {}
                local keep = (c.range or 0) + P.RNG
                if c.mobile and not d.canFly then keep = math.max(keep, (d.losRadius or d.sightDistance or 350) + P.SEE) end
                if not d.canFly and not c.scout then foes[#foes + 1] = { x = rec.x, z = rec.z, keep = keep } end
            end
        end
        for _, rec in ipairs(EI.EcoRecords()) do                -- (their nanos eat a scout: 6 of 12 deaths in the first game)
            local c = rec.c
            if not c.mobile and c.builder and not c.factory then foes[#foes + 1] = { x = rec.x, z = rec.z, keep = ((UnitDefs[rec.defID] or {}).buildDistance or 400) + P.NANO } end
        end
    end
    -- along the line when the station is on another side of their base
    local function Way(u, s, rg)
        local n = X.C.TOUR.SECT
        local a = math.floor((math.atan2(u.z - rg.z, u.x - rg.x) % (2 * math.pi)) / (2 * math.pi) * n)
        local k = (s.i - a) % n
        local dir = k <= n / 2 and 1 or -1
        local left = dir > 0 and k or n - k
        if left < 4 then return s.x, s.z end
        for _, d in ipairs({ dir, -dir }) do                    -- (the short way round, else -- the map's edge in it -- the other)
            local m, ok = d == dir and left or n - left, true
            for j = 1, m do if not line[(a + d * j) % n] then ok = false; break end end
            if ok then local p = line[(a + d * math.min(m, 3)) % n]; return p.x, p.z end
        end
        return s.x, s.z
    end

    -- drives the scouts that have a station; returns the ones that have none
    function P.Step(frame, units, rg, all)
        if frame > P.UNTIL_S * 30 or not rg.x then return units end
        Line(frame, rg)
        Foes(frame)
        if #stations == 0 then return units end
        for uid in pairs(at) do if not Spring.GetUnitPosition(uid) then at[uid] = nil end end
        -- (stations are asked for by sector: the line moves out with their base, the nearest station to the old one is its own)
        local held = {}
        local function Nearest(x, z, free)
            local best, bd
            for _, s in ipairs(stations) do if not (free and held[s.i]) then local d = Dist(x, z, s.x, s.z); if not bd or d < bd then best, bd = s, d end end end
            return best, bd
        end
        local order = {}
        for uid in pairs(at) do order[#order + 1] = uid end
        table.sort(order)
        for _, uid in ipairs(order) do
            local a = at[uid]
            local s, d = Nearest(a.x, a.z, true)
            if s and d < P.GAP then held[s.i] = uid; at[uid] = { x = s.x, z = s.z, i = s.i } else at[uid] = nil end
        end
        local rest = {}
        for _, s in ipairs(stations) do                         -- (the most wanted first)
            if not held[s.i] then
                local best, bd
                for _, u in ipairs(units) do if not at[u.uid] then local d = Dist(u.x, u.z, s.x, s.z); if not bd or d < bd then best, bd = u, d end end end
                if best then
                    held[s.i], at[best.uid] = best.uid, { x = s.x, z = s.z, i = s.i }
                    X.Log(frame, "watch: scout %d at %.0f,%.0f (%d stations)", best.uid, s.x, s.z, #stations)
                end
            end
        end
        for _, u in ipairs(units) do
            local s = at[u.uid]
            if not s then rest[#rest + 1] = u
            else
                local gx, gz = Way(u, s, rg)
                local ax, az, worst = 0, 0, 0
                for _, e in ipairs(foes) do
                    local d = Dist(u.x, u.z, e.x, e.z)
                    if d < e.keep then
                        local w = (e.keep - d) / math.max(1, d)
                        ax, az, worst = ax + (u.x - e.x) * w, az + (u.z - e.z) * w, math.max(worst, e.keep - d)
                    end
                end
                if worst > 0 then
                    local l = math.max(1, math.sqrt(ax * ax + az * az))
                    local tx, tz = gx - u.x, gz - u.z
                    local t = math.max(1, math.sqrt(tx * tx + tz * tz))
                    ax, az = ax / l, az / l
                    -- (away from it, sideways toward the station, never at it)
                    local side = -az * tx / t + ax * tz / t >= 0 and 1 or -1
                    gx, gz = u.x + (ax - az * side * P.SIDE) * 400, u.z + (az + ax * side * P.SIDE) * 400
                    if not s.flee then fled = fled + 1 end
                    s.flee = true
                else s.flee = nil end
                X.Move(frame, u.uid, gx, gz, worst > 0)
                X.SetTarget(u.uid, nil)
            end
        end
        if frame - sayF >= P.SAY_S * 30 then
            sayF = frame
            local n, on = 0, 0
            for uid, s in pairs(at) do n = n + 1; local x, _, z = Spring.GetUnitPosition(uid); if x and Dist(x, z, s.x, s.z) < 500 then on = on + 1 end end
            X.Log(frame, "watch: %d of %d stations have a scout, %d of them there; stepped back %d times", n, #stations, on, fled)
        end
        return rest
    end
    return P
end
return M
