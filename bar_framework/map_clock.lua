-- map_clock.lua -- who can be at a place, with how much, in how many seconds, each unit at its own speed; ground and air (question #304, user 2026-12-26: "The clock is a good idea
-- just look at how it plays when the units move at 3x the speed").  It ORDERS NOTHING and posts nothing: it answers.  Plan: knowledge/plans/raid_system_2026-12-26.md.
--   local C = MC.New{ UQ =, AC =, MM =, Worth = fn(defID), teamID =, allyID =, cfg = }     C.Step(frame) once a second     C.Dead(uid) from UnitDestroyed (enemy units)
--   C.tracks[uid]              every enemy mover we have seen: x, z (where we think it is), seen (in sight or on radar now), age (s unseen), lost (it is not where it should be), sure (0-1)
--   C.Groups()                 their ground groups: { x, z, w, n, age, aa, list }
--   C.At(x, z, secs, r)        ours, theirs: ground strength that can be within r of (x, z) in secs, their guns there included
--   C.Outgunned(x, z, w, secs) seconds until they can have more than w there (secs = where to stop looking); nil = not in that time
--   C.AA(x, z, secs, sees)     their AA over a place, in T1 AA units: what stands there, and the trucks that can get there in secs
--   C.AirNeed(x, z, secs)      need, careful, late: Shurikens for that place: AIR.AA per AA unit + AIR.TANK per tank there + AIR.MIN; fewer is worse than none.  careful = with what we may not have
--                              seen: + AIR.BLIND, reached as the last look gets old (AIR.BLIND_S).  late = AA that could still get there (it hardly ever does)
--   C.Viewed(x, z)            seconds since the place was in sight (nil = never)
--   C.Pools()                  { shuri =, figs =, foeShuri =, foeFigs = }: ours now; theirs seen within AIR.SEEN_S (seen, not predicted)
--   C.Doors(n, secs)           their buildings we know, in 500 cells: { x, z, m, v (metal + ECO_S of the mexes' income), eta, shut (s until the group is outgunned), need, careful (Shurikens), looked (s ago) }
--                              n = our n nearest tanks, or the group that would really go: { x, z, w, speed }  (#306: 5 tanks find 2 of 23 places open where the user's 22 find 22)
-- STUNNED (#306): seen stunned now = it is not in a fight for STUN_S more (it "arrives" that much later wherever it stands).
-- WHERE AN UNSEEN UNIT IS: it moves with the units it was with (MATE_R) while we see any of those; alone, on along its heading, the push dying off over TAU s; if we look at that spot and
-- it is empty it is "lost": put back on its way where we do not look, or dropped.  Cost: O(units) a step with a grid; every question O(their groups + buildings near).
local M = {}
M.CFG = { MEM_S = 120, V_S = 3, PUSH = 7.2, RISE = 0.75, FADE_S = 20, FADE_LEN = 15, HIDE = 900, MATE_W = 0.3, MATE_R = 500, MATES = 6, JOIN_R = 450, SURE_S = 30, ROAD = 1.15, STUN_S = 5, ECO_S = 60, MEX = 2.4,
          AIR = { AA = 2.5, TANK = 1.1, MIN = 4, R = 900, TANK_R = 700, SEEN_S = 60, SPEED = 270, BLIND = 13.5, BLIND_S = 120 } }
local sqrt, max, min, atan2, floor, huge = math.sqrt, math.max, math.min, math.atan2, math.floor, math.huge
local function Copy(d, o) local t = {}; for k, v in pairs(d) do t[k] = type(v) == "table" and Copy(v, type(o) == "table" and o[k]) or v end; for k, v in pairs(o or {}) do if type(v) ~= "table" or type(t[k]) ~= "table" then t[k] = v end end return t end
local GRID = 500
local function Key(x, z) return floor(x / GRID) * 1000 + floor(z / GRID) end

function M.New(X)
    local F = Copy(M.CFG, X.cfg)
    local UQ, AC, Worth, ally = X.UQ, X.AC, X.Worth, X.allyID
    local C = { CFG = F, tracks = {}, builds = {} }
    local tracks, builds, now = C.tracks, C.builds, 0
    local kinds = {}
    local function Kind(defID)
        local k = kinds[defID]
        if k then return k end
        local d = UnitDefs[defID] or {}
        local air, still = d.canFly == true, (d.speed or 0) == 0
        local gnd = UQ.has_weapons(defID) and UQ.can_hit_ground(defID)
        k = { name = d.name, air = air, static = still and not air, speed = max(20, d.speed or 60), aa = air and 0 or AC.AAUnits(defID), fig = air and AC.IsFig(defID), a2g = air and gnd and not UQ.is_bomber(defID),
              com = UQ.is_commander(defID), m = d.metalCost or 0, v = (d.metalCost or 0) + ((d.extractsMetal or 0) > 0 and F.ECO_S * F.MEX or 0), range = UQ.max_weapon_range(defID) }
        k.ground = gnd and not air and not still and not k.com and not UQ.is_scout(defID)                        -- an army unit on the ground
        k.w = gnd and not air and not k.com and not UQ.is_scout(defID) and Worth(defID) or 0
        kinds[defID] = k
        return k
    end
    C.Kind = Kind

    local spLos, spRad, spH = Spring.IsPosInLos, Spring.IsPosInRadar, Spring.GetGroundHeight
    local function Look(x, z) local y = spH(x, z) or 0; return spLos(x, y, z, ally) or spRad(x, y, z, ally) end
    local function Empty(x, z) return Look(x, z) and Look(x - 200, z) and Look(x + 200, z) and Look(x, z - 200) and Look(x, z + 200) end    -- (it would be seen there)
    C.Empty = Empty

    function C.Dead(uid) tracks[uid], builds[uid] = nil, nil end

    -- the units it was with when we lost it: where they were then
    local function Mates(t, grid)
        local near = {}
        local cx, cz = floor(t.x / GRID), floor(t.z / GRID)
        for i = -1, 1 do for j = -1, 1 do
            for _, o in ipairs(grid[(cx + i) * 1000 + cz + j] or {}) do
                if o ~= t then local d = (o.px - t.x) ^ 2 + (o.pz - t.z) ^ 2; if d <= F.MATE_R ^ 2 then near[#near + 1] = { t = o, d = d, x = o.px, z = o.pz } end end
            end
        end end
        table.sort(near, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.t.uid < b.t.uid end)
        for i = #near, F.MATES + 1, -1 do near[i] = nil end
        return near
    end

    -- seconds since we last had the place in SIGHT (radar shows no buildings and no types); nil = never
    local VC, views, mx, mz = 512, {}, floor(Game.mapSizeX / 512), floor(Game.mapSizeZ / 512)
    local function View(frame)
        for i = 0, mx - 1 do for j = 0, mz - 1 do
            local x, z = (i + 0.5) * VC, (j + 0.5) * VC
            if spLos(x, spH(x, z) or 0, z, ally) then views[i * 1000 + j] = frame end
        end end
    end
    function C.Viewed(x, z)
        local f = views[max(0, min(mx - 1, floor(x / VC))) * 1000 + max(0, min(mz - 1, floor(z / VC)))]
        return f and (now - f) / 30
    end

    function C.Step(frame)
        now = frame
        View(frame)
        local seenNow, gone = {}, {}
        for _, uid in ipairs(UQ.enemies(X.teamID, ally)) do
            local x, _, z = Spring.GetUnitPosition(uid)
            local def = Spring.GetUnitDefID(uid)
            local k = def and Kind(def)
            if x and k and k.static then
                if not builds[uid] then builds[uid] = { uid = uid, def = def, k = k, x = x, z = z } end
                builds[uid].seen = frame
            elseif x and not builds[uid] then
                local t = tracks[uid]
                if not t then t = { uid = uid, x = x, z = z, px = x, pz = z, f = frame, vx = 0, vz = 0, n = 0, first = frame }; tracks[uid] = t end
                if k then t.def, t.k = def, k end
                local dt = (frame - t.f) / 30
                if dt > 0 then
                    if dt <= 4 then                                              -- (a longer gap says where it went, not how it moves now)
                        local w = min(1, dt / F.V_S)
                        t.vx, t.vz = t.vx + ((x - t.sx) / dt - t.vx) * w, t.vz + ((z - t.sz) / dt - t.vz) * w
                    else t.vx, t.vz = 0, 0 end
                end
                t.px, t.pz = t.seen and t.x or x, t.seen and t.z or z            -- (a step ago: what its mates are measured from)
                t.x, t.z, t.sx, t.sz, t.f, t.age, t.seen, t.lost, t.mates = x, z, x, z, frame, 0, true, nil, nil
                t.stun = Spring.GetUnitIsStunned(uid) and frame or nil
                seenNow[uid] = true
            end
        end
        local grid
        for uid, t in pairs(tracks) do if not seenNow[uid] then gone[#gone + 1] = t end end
        table.sort(gone, function(a, b) return a.uid < b.uid end)
        for _, t in ipairs(gone) do if t.seen then
            if not grid then grid = {}; for _, o in pairs(tracks) do if o.k and not o.k.air and o.px and (o.age or 0) < 10 then local q = Key(o.px, o.pz); grid[q] = grid[q] or {}; table.insert(grid[q], o) end end end
            t.mates = F.MATE_W > 0 and t.k and not t.k.air and Mates(t, grid) or {}
        end end
        for _, t in ipairs(gone) do
            t.seen = false
            t.age = (frame - t.f) / 30
            if t.age > F.MEM_S then tracks[t.uid] = nil
            else
                local dx, dz, w = 0, 0, 0
                for _, m in ipairs(t.mates) do
                    if tracks[m.t.uid] == m.t and (m.t.seen or false) then local q = 1 / (200 + sqrt(m.d)); dx, dz, w = dx + (m.t.x - m.x) * q, dz + (m.t.z - m.z) * q, w + q end
                end
                local go = min(t.age * F.RISE, F.PUSH) * max(0, min(1, 1 - (t.age - F.FADE_S) / F.FADE_LEN))
                local ex, ez = t.sx + t.vx * go, t.sz + t.vz * go
                if w > 0 and F.MATE_W > 0 then ex, ez = ex + (t.sx + dx / w - ex) * F.MATE_W, ez + (t.sz + dz / w - ez) * F.MATE_W end
                if t.k and t.k.air then ex, ez = t.sx, t.sz end                                                                                 -- (aircraft circle)
                if X.MM then ex, ez = X.MM.Clamp(ex, ez, 80) end
                t.lost = nil
                if t.age > 2 and F.HIDE > 0 and not (t.k and t.k.air) and Look(ex, ez) then                                                     -- we look there and it is not: the nearest place we do not look
                    t.lost = true
                    local a0 = atan2(ez - t.sz, ex - t.sx)
                    for rr = 150, F.HIDE, 150 do
                        for q = 0, 11 do
                            local a = a0 + (q % 2 == 0 and q / 2 or -(q + 1) / 2) * 0.5236
                            local qx, qz = ex + math.cos(a) * rr, ez + math.sin(a) * rr
                            if X.MM then qx, qz = X.MM.Clamp(qx, qz, 80) end
                            if not Look(qx, qz) then ex, ez, t.lost = qx, qz, false; break end
                        end
                        if t.lost == false then break end
                    end
                end
                t.x, t.z = ex, ez
            end
            t.sure = max(0, 1 - (t.age or 0) / (2 * F.SURE_S)) * (t.lost and 0.5 or 1)
        end
        for uid, b in pairs(builds) do
            if b.seen ~= frame then local y = spH(b.x, b.z) or 0; if spLos(b.x, y, b.z, ally) then builds[uid] = nil end end
        end
        C.groups = nil
    end

    function C.Groups()
        if C.groups then return C.groups end
        local list, cell, out, done = {}, {}, {}, {}
        for _, t in pairs(tracks) do if t.k and (t.k.ground or t.k.aa > 0 and not t.k.air) then list[#list + 1] = t end end
        table.sort(list, function(a, b) return a.uid < b.uid end)
        for _, t in ipairs(list) do local q = Key(t.x, t.z); cell[q] = cell[q] or {}; table.insert(cell[q], t) end
        for _, s in ipairs(list) do if not done[s.uid] then
            local g, st = { list = {}, w = 0, aa = 0, n = 0, age = huge, x = 0, z = 0 }, { s }
            done[s.uid] = true
            while #st > 0 do
                local t = table.remove(st)
                g.n = g.n + 1; g.list[g.n] = t; g.w, g.aa, g.age, g.x, g.z = g.w + t.k.w, g.aa + t.k.aa, min(g.age, t.age or 0), g.x + t.x, g.z + t.z
                local cx, cz = floor(t.x / GRID), floor(t.z / GRID)
                for i = -1, 1 do for j = -1, 1 do for _, o in ipairs(cell[(cx + i) * 1000 + cz + j] or {}) do
                    if not done[o.uid] and (o.x - t.x) ^ 2 + (o.z - t.z) ^ 2 <= F.JOIN_R ^ 2 then done[o.uid] = true; st[#st + 1] = o end
                end end end
            end
            g.x, g.z = g.x / g.n, g.z / g.n
            out[#out + 1] = g
        end end
        C.groups = out
        return out
    end

    -- { seconds, strength } of every unit of theirs for a place, the soonest first (its own ground speed, ROAD x the straight way)
    local function Coming(x, z, r)
        local out, fix = {}, 0
        for _, t in pairs(tracks) do if t.k and t.k.w > 0 and not t.k.air then out[#out + 1] = { max(0, sqrt((t.x - x) ^ 2 + (t.z - z) ^ 2) - r) * F.ROAD / t.k.speed + (t.stun and now - t.stun <= 60 and F.STUN_S or 0), t.k.w } end end
        for _, b in pairs(builds) do if b.k.w > 0 and (b.x - x) ^ 2 + (b.z - z) ^ 2 <= (b.k.range + 200) ^ 2 then fix = fix + b.k.w end end
        return out, fix
    end
    function C.Ours()                                                              -- our army on the ground, once a frame
        if C.oursF == now then return C.ours end
        local out = {}
        for _, uid in ipairs(UQ.snapshot(X.teamID).ids) do
            local def = Spring.GetUnitDefID(uid); local k = def and Kind(def)
            if k and k.ground then local x, _, z = Spring.GetUnitPosition(uid); if x then out[#out + 1] = { uid = uid, x = x, z = z, k = k } end end
        end
        C.ours, C.oursF = out, now
        return out
    end
    function C.At(x, z, secs, r)
        r = r or 900
        local a, b = 0, 0
        for _, u in ipairs(C.Ours()) do if max(0, sqrt((u.x - x) ^ 2 + (u.z - z) ^ 2) - r) * F.ROAD <= secs * u.k.speed then a = a + u.k.w end end
        local list, fix = Coming(x, z, r)
        for _, q in ipairs(list) do if q[1] <= secs then b = b + q[2] end end
        return a, b + fix
    end
    function C.Outgunned(x, z, w, secs)
        local list, sum = Coming(x, z, 300)
        if sum > w then return 0 end
        table.sort(list, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
        for _, q in ipairs(list) do
            if q[1] > secs then return nil end
            sum = sum + q[2]
            if sum > w then return q[1] end
        end
        return nil
    end

    function C.AA(x, z, secs)
        local R, n, late = F.AIR.R, 0, 0
        for _, b in pairs(builds) do if b.k.aa > 0 and (b.x - x) ^ 2 + (b.z - z) ^ 2 <= R * R then n = n + b.k.aa end end
        for _, t in pairs(tracks) do if t.k and t.k.aa > 0 then
            local d = sqrt((t.x - x) ^ 2 + (t.z - z) ^ 2)
            if d <= R then n = n + t.k.aa elseif d - R <= (secs or 0) * t.k.speed / F.ROAD then late = late + t.k.aa end
        end end
        return n, late
    end
    function C.Tanks(x, z, r)
        local n = 0
        for _, t in pairs(tracks) do if t.k and t.k.ground and t.k.aa == 0 and (t.x - x) ^ 2 + (t.z - z) ^ 2 <= r * r then n = n + 1 end end
        return n
    end
    function C.AirNeed(x, z, secs)
        local A = F.AIR
        local n, late = C.AA(x, z, secs)
        local need, v = A.AA * n + A.TANK * C.Tanks(x, z, A.TANK_R) + A.MIN, C.Viewed(x, z)
        return need, need + A.BLIND * (v and 1 - math.exp(-v / A.BLIND_S) or 1), late
    end

    function C.Pools()
        local p = { shuri = 0, figs = 0, foeShuri = 0, foeFigs = 0 }
        for _, uid in ipairs(UQ.snapshot(X.teamID).ids) do
            local def = Spring.GetUnitDefID(uid); local k = def and Kind(def)
            if k and k.air then if k.fig then p.figs = p.figs + 1 elseif k.a2g then p.shuri = p.shuri + 1 end end
        end
        for _, t in pairs(tracks) do if t.k and t.k.air and (t.age or 0) <= F.AIR.SEEN_S then if t.k.fig then p.foeFigs = p.foeFigs + 1 elseif t.k.a2g then p.foeShuri = p.foeShuri + 1 end end end
        return p
    end

    function C.Doors(n, secs)
        local cells, out = {}, {}
        for _, b in pairs(builds) do if b.k.w == 0 and b.k.aa == 0 then
            local q = Key(b.x, b.z); local c = cells[q]
            if not c then c = { x = 0, z = 0, m = 0, v = 0, q = q }; cells[q] = c; out[#out + 1] = c end
            local m = max(1, b.k.m); c.m, c.v, c.x, c.z = c.m + m, c.v + b.k.v, c.x + b.x * m, c.z + b.z * m
        end end
        table.sort(out, function(a, b) return a.q < b.q end)
        local ours = C.Ours()
        for _, c in ipairs(out) do
            c.x, c.z = c.x / c.m, c.z / c.m
            local d = {}
            if type(n) == "table" then c.w, c.eta = n.w, max(0, sqrt((n.x - c.x) ^ 2 + (n.z - c.z) ^ 2) - 250) * F.ROAD / n.speed
            else for i, u in ipairs(ours) do d[i] = { (u.x - c.x) ^ 2 + (u.z - c.z) ^ 2, u.k.w, u.k.speed } end end
            table.sort(d, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
            if type(n) == "number" then c.w, c.eta = 0, 0 end
            for i = 1, type(n) == "number" and min(n, #d) or 0 do c.w = c.w + d[i][2]; c.eta = max(c.eta, max(0, sqrt(d[i][1]) - 250) * F.ROAD / d[i][3]) end
            c.shut = C.Outgunned(c.x, c.z, c.w, secs)
            c.need, c.careful = C.AirNeed(c.x, c.z, 0)
            c.looked = C.Viewed(c.x, c.z)
        end
        return out
    end
    return C
end
return M
