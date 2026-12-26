-- bar_framework/scout_post.lua  (early_pair's TOUR.POST; off by default)
-- User 2026-12-25 (#294): "We found out how valuable cons are and limiting expand.  Part of it is just seeing the path the units should move along" / "I know how to slow down enemy expand".
-- Their game against CORE_v5_BANDS_UPG (knowledge/learning/studies/2026-12-25_slow_the_expansion.md): two scouts stayed 55 s at the edge where the enemy was building and killed each mex half-built,
-- 13 buildings and 2 constructors; ours toured the ring (8 s a building, "no way through, round the other way") and died one by one inside the base, 3 buildings.
--   Each scout of a tour group decides for itself, while the tour's own rules (danger zones, dodge) keep it out of ranges:
--   shoot   what is nearest and worth it within REACH: constructors on the ground, buildings not finished (little health, the con has paid the walk), then what was built lately; PER scouts on one at most
--   post    nothing to shoot: a safe spot by the building that is newest and furthest out (that is where the next one goes), another scout's post APART from it; it stays until something newer is seen
--   way     to a post on another side: round the outside (ROUND sectors apart or more, within ROUND_R of the middle)
--   leave   no safe firing spot any more (an armed unit, a nano in range): the next best place
-- Until UNTIL_S of the game, then the tour as before.  O(scouts x enemy buildings) at 2 Hz.  [EP] rows "post".
local M = {}
M.DEFAULTS = { UNTIL_S = 600, REACH = 900, YOUNG_S = 90, PER = 2, APART = 900, STAND = 330, CON_W = 6, NEW_W = 5, YOUNG_W = 1.2, OLD_W = 0.5, STICKY = 1.5, GIVE_UP_S = 15, AGAIN_S = 45, OUT_K = 1, FAR_K = 0.4, SAY_S = 60, ROUND = 3, ROUND_R = 3000 }

function M.New(X, cfg)
    local P = {}
    for k, v in pairs(M.DEFAULTS) do P[k] = v end
    for k, v in pairs(type(cfg) == "table" and cfg or {}) do
        if M.DEFAULTS[k] == nil then Spring.Echo("[EP] POST option '" .. tostring(k) .. "' is not one (typo?)") end
        P[k] = v
    end
    local EI, Dist = X.EI, X.Dist
    local st, done, got = {}, {}, { con = 0, new = 0, built = 0 }
    local list, listF = {}, -1
    local sayF = 0

    -- what they have, once a tick: { rec, w, new, kind }
    local function Things(frame)
        if listF == frame then return list end
        list, listF = {}, frame
        for _, rec in ipairs(EI.EcoRecords()) do
            local c = rec.c
            local w, kind
            if c.mobile then
                if c.builder and not c.air and not c.factory and frame - rec.frame <= 90 then w, kind = P.CON_W, "con" end
            elseif not c.factory and not c.builder then
                local building = Spring.GetUnitIsBeingBuilt and Spring.GetUnitIsBeingBuilt(rec.uid)
                if building then w, kind = P.NEW_W, "new"
                else w, kind = (frame - (rec.firstFrame or 0) <= P.YOUNG_S * 30) and P.YOUNG_W or P.OLD_W, "built" end
            end
            if w then list[#list + 1] = { rec = rec, w = w, kind = kind } end
        end
        return list
    end
    local function Count(pick, but, x, z, r)
        local n = 0
        for uid, s in pairs(st) do if uid ~= but and s[pick] and Dist(s[pick].x, s[pick].z, x, z) < r then n = n + 1 end end
        return n
    end

    -- to a post on another side of their base: along the outside (the tour's ring), not through it (pb1 4:22, 4:27: both scouts of the first edge cut through to the next one and were reclaimed by nanos)
    local function Round(u, x, z, rg)
        local n = X.C.TOUR.SECT
        local a, b = math.atan2(u.z - rg.z, u.x - rg.x), math.atan2(z - rg.z, x - rg.x)
        local da = (b - a + math.pi) % (2 * math.pi) - math.pi
        local step = 2 * math.pi / n
        if math.abs(da) < P.ROUND * step or Dist(u.x, u.z, rg.x, rg.z) > P.ROUND_R then return x, z end
        local dir = da > 0 and 1 or -1
        for k = 2, math.floor(math.abs(da) / step) do
            local q = rg[math.floor(((a + dir * step * k) % (2 * math.pi)) / (2 * math.pi) * n) % n]
            if q then return q.x, q.z end
        end
        return x, z
    end
    -- true: it drove this group
    function P.Step(frame, units, zones, blasts, rg)
        if frame > P.UNTIL_S * 30 then return false end
        local things = Things(frame)
        if #things == 0 then return false end
        for uid in pairs(st) do if not Spring.GetUnitPosition(uid) then st[uid] = nil end end
        for _, u in ipairs(units) do
            local s = st[u.uid] or {}
            st[u.uid] = s
            local fireR = (X.RangeOf(u.d) or 200) * X.C.FIRE_FRAC
            -- the last target: dead?
            if s.aim then
                if not Spring.GetUnitPosition(s.aim.uid) and Spring.IsPosInLos and Spring.IsPosInLos(s.aim.x, 0, s.aim.z, X.allyID) then got[s.aim.kind] = got[s.aim.kind] + 1; done[s.aim.uid] = frame; s.aim = nil
                elseif s.aim.near and frame - s.aim.near > P.GIVE_UP_S * 30 then done[s.aim.uid] = frame; s.aim = nil end
            end
            local cand = {}
            for _, t in ipairs(things) do
                local d = Dist(u.x, u.z, t.rec.x, t.rec.z)
                if d <= P.REACH and frame - (done[t.rec.uid] or -1e9) > P.AGAIN_S * 30 then
                    cand[#cand + 1] = { t = t, s = t.w / (d + 200) * ((s.aim and s.aim.uid == t.rec.uid) and P.STICKY or 1) }
                end
            end
            table.sort(cand, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.t.rec.uid < b.t.rec.uid end)
            local go
            for i = 1, math.min(#cand, 6) do                                    -- (the ring test is the costly part)
                local t = cand[i].t
                if Count("aim", u.uid, t.rec.x, t.rec.z, 1) < P.PER then
                    local best, bd
                    for _, p in ipairs(X.SafeRing(zones, blasts, t.rec.x, t.rec.z, fireR)) do
                        local d = Dist(u.x, u.z, p.x, p.z) + Count("spot", u.uid, p.x, p.z, 60) * 200
                        if not bd or d < bd then best, bd = p, d end
                    end
                    if best then
                        go = best
                        if not s.aim or s.aim.uid ~= t.rec.uid then s.aim = { uid = t.rec.uid } end
                        s.aim.x, s.aim.z, s.aim.kind = t.rec.x, t.rec.z, t.kind == "built" and s.aim.kind or t.kind
                        if not s.aim.near and Dist(u.x, u.z, t.rec.x, t.rec.z) <= fireR + 60 then s.aim.near = frame end
                        break
                    end
                end
            end
            if go then
                s.spot, s.post = { x = go.x, z = go.z }, nil
                X.Move(frame, u.uid, go.x, go.z)
                X.SetTarget(u.uid, Spring.GetUnitPosition(s.aim.uid) and s.aim.uid or nil)
            else
                s.aim, s.spot = nil, nil
                local best, bs
                for _, t in ipairs(things) do
                    if t.kind ~= "con" then
                        local r = t.rec
                        local sc = math.max(0, 1 - (frame - (r.firstFrame or 0)) / (P.YOUNG_S * 30)) + P.OUT_K * Dist(r.x, r.z, rg.x, rg.z) / 1000
                                   - P.FAR_K * Dist(u.x, u.z, r.x, r.z) / 1000 - 2 * Count("post", u.uid, r.x, r.z, P.APART)
                        if s.post and s.post.uid == r.uid then sc = sc + 0.3 end
                        if not bs or sc > bs then
                            local spot, sd
                            for _, p in ipairs(X.SafeRing(zones, blasts, r.x, r.z, P.STAND)) do
                                local d = Dist(u.x, u.z, p.x, p.z) - Dist(p.x, p.z, rg.x, rg.z)     -- (outside of it, not on the base's side)
                                if not sd or d < sd then spot, sd = p, d end
                            end
                            if spot then best, bs = { uid = r.uid, x = r.x, z = r.z, sx = spot.x, sz = spot.z }, sc end
                        end
                    end
                end
                if not best then return false end                               -- (nowhere safe: the tour's ring)
                if not s.post or s.post.uid ~= best.uid then X.Log(frame, "post: scout %d by the newest at %.0f,%.0f", u.uid, best.x, best.z) end
                s.post = best
                local gx, gz = Round(u, best.sx, best.sz, rg)
                X.Move(frame, u.uid, gx, gz)
                X.SetTarget(u.uid, nil)
            end
        end
        if frame - sayF >= P.SAY_S * 30 then
            sayF = frame
            X.Log(frame, "post so far: %d constructors, %d unfinished, %d finished buildings dead under our scouts", got.con, got.new, got.built)
        end
        return true
    end
    -- where the group is at work: the first one's target, else its post (early_pair's sq.aim)
    function P.At(units, frame)
        local p
        for _, u in ipairs(units) do
            local s = st[u.uid]
            if s and s.aim then return { uid = s.aim.uid, x = s.aim.x, z = s.aim.z, f = frame, name = s.aim.kind } end
            p = p or s and s.post
        end
        return p and { uid = p.uid, x = p.x, z = p.z, f = frame, name = "post" } or nil
    end
    return P
end
return M
