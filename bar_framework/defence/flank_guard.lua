-- flank_guard.lua -- raids that go ROUND our army are met on their way (early_pair GUARD.FLANK; #275, user 2026-12-25: "It sees enemy units move to one side of the map but then
-- does not have units ready to go out and fight them ... You want to send as many units as you can to the enemy side of the map ... but you also want to match what ever units they
-- are sending your way").  Game B, 7:18: 18 raiders in three groups, north and south of our army; seen for a minute, forgotten when out of sight, only the nearest group answered.
--   TRACKS  every armed ground raider we have seen, with its speed; out of sight it is moved on (its last heading, turning to our base) for MEM_S, until we see it is not there.
--   GROUPS  raiders within JOIN_R of each other that come closer and are not in front of the main group (that one's own fight).
--   MATCH   each group gets its own pack, RATIO x its worth and no more (the user, game C 8:10: 30 units on 19 raiders, no eco lost): units that can be on its way before it passes; loose ones first, then the main group's (BODY_MAX of it).
--           The pack goes straight to that point (no waiting at home) and fights when it is START x as strong there, or when the raid is at our buildings.
--           A raider a pack is on stays its raider while we know of it, whichever way it turns; one at our buildings stays there: whoever is there within STAY_S comes.
--           It fights as soon as it is worth what is AWAKE there, the stunned ones first (JOIN_STRIKE).
-- The units not needed go on forward.  O(raiders + groups x units x path steps) at 2 Hz.  "[EP] flank" rows; WAR op "flank:<n>".
--   RING (nil = off; #319, user 2026-12-26: "you never want to let anything ~1300 elmos near your base for free ... you control the area around your base with what labs can make, not units at the front"):
--           raids are what is this near the base itself (its middle + radius, not the forward buildings), or RING_S from it.  They are met by what is that near too, i.e. what the labs just made, also up to
--           STAY_S late; nobody further forward is called back.  Radar dots count as the type they most likely are (enemy_intel GuessType).
--           (First version, one game: 1300 of ANY building and everybody loose: their whole army was one "raid", 56 tanks were called back from the front to meet it, the main group was one unit.)
--   FRONT (nil = off; with RING; #331, user 2026-12-26: "the front can be called back a little bit, you can take ~3 steps back to crush a raid but you can't over chase and they need to go back forward right after the
--           raid"; "you can pull units from the front if you will lose control of the 1.3k around the base"): when what can meet a raid from home is worth less than HOME x the raid, units of the front come too, the nearest
--           first, from at most OUT outside the base, at most SHARE of the front's worth.  They are let go when the raid is dead or out of the ring.  (8 of the user's games: with home tanks under 3x the raid the front came
--           4 times of 5, 1,400-2,100 back, 16-38% of it, and was forward again after 70-99 s; with 3x or more 4 times of 26.)
--   INSIDE (nil = off; #332, user 2026-12-26: "you do want to make the defenders stay between the raid and the base"; "making units to defend inside the base when it should be ... 1.3k outside"): { K = 0.8, LEAD_S = 4,
--           OUT = 1300, NEAR = 150, COL = 12 }: the pack stands on the line from where the raid will be in LEAD_S to our base, at K of the raid's distance from our buildings, at most OUT from them, and moves along the
--           inside with it (the shorter way: Incisors 85, Blitz 101); who has a raider within its range + NEAR fights, and all do once the raid is at our buildings.  (Game 12, 8:03: 13,000 ran beside 6,400 and
--           1,200-4,900 of it was in range; the meeting point, the last one's to arrive, was at the edge of our buildings.)
local M = {}
--   BIG (nil = off; with RING and a long RING_S; #334): a group of fewer raiders than this counts only from 12 s before the ring, as before.  (Game 16, RING_S 30 for all: 193 answers from 6:00 to 10:59, 36-48 before, two
--           thirds of them to 1-3 raiders; the front was 22% of our tanks at 9:00-10:59, 46-64% before, and the middle was lost.)
M.CFG = { BIG = nil, INSIDE = nil, FRONT = nil, RING = nil, RING_S = 12, MEM_S = 30, JOIN_R = 900, RATIO = 2, START = 0.9, KEEP = 0.6, EDGE = 500, FRONT_R = 1300, REACH = 0.8, ETA_S = 75, BODY_MAX = 0.5, STEP = 250, LATE_S = 4, STAY_S = 25, TURN = 1500, SEEN_S = 2.5, MIN = 5 }

-- X: early_pair's helpers { C, EI, MM, Dist, Need, HpFrac, FightStep, Move, SetTarget, Log, squads, LEADS, WAR }
function M.New(X, own)
    local F = {}
    for k, v in pairs(M.CFG) do F[k] = v end
    for k, v in pairs(type(own) == "table" and own or {}) do F[k] = v end
    local EI, MM, Dist, Need = X.EI, X.MM, X.Dist, X.Need
    local P = { units = {}, claimed = {}, packs = {} }
    local tracks, nextId, posted = {}, 1, {}
    local IN = type(F.INSIDE) == "table" and { K = F.INSIDE.K or 0.8, LEAD_S = F.INSIDE.LEAD_S or 4, OUT = F.INSIDE.OUT or 1300, NEAR = F.INSIDE.NEAR or 150, COL = F.INSIDE.COL or 12 } or nil
    local rangeOf = {}
    local function RangeOf(d)
        local r = rangeOf[d]
        if not r then
            r = 0
            for _, w in ipairs((UnitDefs[d] or {}).weapons or {}) do local wd = WeaponDefs and WeaponDefs[w.weaponDef]; if wd and (wd.range or 0) > r then r = wd.range end end
            if r <= 0 then r = 230 end
            rangeOf[d] = r
        end
        return r
    end
    -- INSIDE: where the pack stands (its middle) and the way it faces
    local function Between(g, hx, hz)
        local n = math.max(1, #g.list)
        local x, z = MM.Clamp(g.x + g.vx / n * g.sp * IN.LEAD_S, g.z + g.vz / n * g.sp * IN.LEAD_S, 80)
        local d = math.max(1, Dist(x, z, hx, hz))
        local dx, dz = (x - hx) / d, (z - hz) / d                       -- (from our base out to it)
        local want = math.max(120, math.min(IN.OUT, IN.K * MM.BaseDist(x, z)))
        local s = d
        while s > 100 and MM.BaseDist(hx + dx * s, hz + dz * s) > want do s = s - 60 end
        return hx + dx * s, hz + dz * s, dx, dz
    end

    local function Sees(x, z, a)
        local y = Spring.GetGroundHeight(x, z) or 0
        return Spring.IsPosInLos and Spring.IsPosInLos(x, y, z, a)
    end
    local function Track(frame, hx, hz)
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c.mobile and c.hitsGnd and not c.scout and not c.aaOnly and not c.commander and not c.air and not (UnitDefs[rec.defID] or {}).canFly then
                local t = tracks[rec.uid]
                if not t then
                    if frame - rec.frame <= 60 then tracks[rec.uid] = { uid = rec.uid, x = rec.x, z = rec.z, f = rec.frame, def = rec.defID, vx = 0, vz = 0 } end
                elseif rec.frame > t.f then
                    local dt = (rec.frame - t.f) / 30
                    local w = math.min(1, dt / 2)                     -- (over about 2 s: a raider's dodging is not its heading)
                    t.vx, t.vz = t.vx + ((rec.x - t.x) / dt - t.vx) * w, t.vz + ((rec.z - t.z) / dt - t.vz) * w
                    t.x, t.z, t.f, t.def = rec.x, rec.z, rec.frame, rec.defID
                end
            end
        end
        if F.RING and EI.Blips and EI.GuessType then
            for uid, b in pairs(EI.Blips()) do
                if b.moved and not b.air and frame - b.frame <= 60 then
                    local t = tracks[uid]
                    if not t then
                        local q = EI.GuessType(uid)
                        if q and q.defID then tracks[uid] = { uid = uid, x = b.x, z = b.z, f = b.frame, def = q.defID, vx = 0, vz = 0, dot = true } end
                    elseif b.frame > t.f then
                        local dt = (b.frame - t.f) / 30
                        local w = math.min(1, dt / 2)
                        t.vx, t.vz = t.vx + ((b.x - t.x) / dt - t.vx) * w, t.vz + ((b.z - t.z) / dt - t.vz) * w
                        t.x, t.z, t.f = b.x, b.z, b.frame
                    end
                end
            end
        end
        local died, ally = EI.died or {}, Spring.GetMyAllyTeamID()
        for uid, t in pairs(tracks) do
            local age = (frame - t.f) / 30
            if died[uid] or age > F.MEM_S then tracks[uid] = nil
            else
                t.age = age
                t.ex, t.ez = t.x, t.z
                local top = (UnitDefs[t.def] or {}).speed or 60
                local sp = math.sqrt(t.vx * t.vx + t.vz * t.vz)
                if sp > top then t.vx, t.vz, sp = t.vx * top / sp, t.vz * top / sp, top end
                t.sp, t.top = sp, top
                if age > 1 and sp > 10 then
                    local d = math.max(1, Dist(t.x, t.z, hx, hz))
                    local w = math.min(1, age / 20)
                    local dx, dz = t.vx / sp * (1 - w) + (hx - t.x) / d * w, t.vz / sp * (1 - w) + (hz - t.z) / d * w
                    local l = math.max(0.2, math.sqrt(dx * dx + dz * dz))
                    local go = math.min(d, sp * age)
                    t.ex, t.ez = MM.Clamp(t.x + dx / l * go, t.z + dz / l * go, 80)
                end
                -- (it should be there and is not, with the ground round it in sight: it went somewhere else)
                if age > 4 and Sees(t.ex, t.ez, ally) and Sees(t.ex + 350, t.ez, ally) and Sees(t.ex - 350, t.ez, ally) and Sees(t.ex, t.ez + 350, ally) and Sees(t.ex, t.ez - 350, ally) then
                    tracks[uid] = nil
                end
            end
        end
    end

    -- every raider known, where it should be now (raid_watch.lua)
    function P.Known()
        local out = {}
        for uid, t in pairs(tracks) do if t.ex then out[#out + 1] = { uid = uid, x = t.ex, z = t.ez, age = t.age, base = MM.BaseDist(t.ex, t.ez) } end end
        return out
    end

    -- the raids that go round the main group, the soonest first
    local function Groups(hx, hz, fx, fz, bx, bz, held)
        local L = math.max(1, Dist(hx, hz, fx, fz))
        local ax, az = (fx - hx) / L, (fz - hz) / L
        local bAlong = bx and (bx - hx) * ax + (bz - hz) * az
        local core = F.RING and MM.BaseRadius() + F.RING
        local list = {}
        for _, t in pairs(tracks) do
            local d = Dist(t.ex, t.ez, hx, hz)
            if d <= F.REACH * L then
                t.base = MM.BaseDist(t.ex, t.ez)
                local closing = t.sp > 10 and (t.vx * (hx - t.ex) + t.vz * (hz - t.ez)) / math.max(1, d) > 0.3 * t.sp
                local front = false
                if bx then
                    local ex, ez = t.ex - bx, t.ez - bz
                    front = math.sqrt(ex * ex + ez * ez) <= F.FRONT_R
                        or (t.ex - hx) * ax + (t.ez - hz) * az > bAlong and math.abs(ex * -az + ez * ax) <= F.FRONT_R
                end
                if core then
                    t.far = d > core + (closing and 12 * math.max(20, t.sp) or 0)
                    if d <= core + (closing and F.RING_S * math.max(20, t.sp) or 0) and not (front and d > Dist(bx, bz, hx, hz) - 200) then list[#list + 1] = t end
                elseif held[t.uid] or (closing or t.base <= F.EDGE) and not front and t.base / math.max(20, t.sp) <= F.ETA_S then list[#list + 1] = t end
            end
        end
        table.sort(list, function(p, q) if p.base ~= q.base then return p.base < q.base end return p.uid < q.uid end)
        local out = {}
        for _, t in ipairs(list) do
            local g
            for _, o in ipairs(out) do if Dist(t.ex, t.ez, o.x, o.z) <= F.JOIN_R then g = o; break end end
            if not g then g = { x = t.ex, z = t.ez, base = t.base, sp = 0, need = 0, vx = 0, vz = 0, list = {} }; out[#out + 1] = g end
            g.list[#g.list + 1] = t
            local v = Need(t.def) * (t.age < F.SEEN_S and X.HpFrac(t.uid) or 1)
            g.need, g.awake = g.need + v, (g.awake or 0) + v * (X.C.JOIN_STRIKE and X.Awake and t.age < F.SEEN_S and X.Awake(t.uid) or 1)      -- (what the Shurikens hold does not shoot)
            if t.sp > 10 then g.vx, g.vz = g.vx + t.vx / t.sp, g.vz + t.vz / t.sp end
            g.sp = math.max(g.sp, t.sp, 0.7 * t.top)
            g.close = g.close or not t.far
        end
        if core and F.BIG then
            local keep = {}
            for _, g in ipairs(out) do if g.close or #g.list >= F.BIG then keep[#keep + 1] = g end end
            return keep
        end
        return out
    end

    -- the points of its way to our base, and when it is at each: on along its heading first, turning to our base over TURN
    local function Way(g, hx, hz)
        local v = math.sqrt(g.vx * g.vx + g.vz * g.vz)
        local vx, vz = v > 0.1 and g.vx / v or 0, v > 0.1 and g.vz / v or 0
        local x, z, s, n = g.x, g.z, 0, 0
        g.way = {}
        while true do
            n = n + 1
            g.way[n] = { x = x, z = z, t = s / g.sp }
            local d = Dist(x, z, hx, hz)
            if d < F.STEP or MM.BaseDist(x, z) <= 150 or n >= 24 then break end
            local w = v > 0.1 and math.min(1, 0.25 + s / F.TURN) or 1
            local dx, dz = vx * (1 - w) + (hx - x) / d * w, vz * (1 - w) + (hz - z) / d * w
            local l = math.max(0.1, math.sqrt(dx * dx + dz * dz))
            x, z = MM.Clamp(x + dx / l * F.STEP, z + dz / l * F.STEP, 80)
            s = s + F.STEP
        end
    end

    function P.Step(frame, PG)
        local was = P.units
        P.units, P.claimed = {}, {}
        local old = P.packs
        P.packs = {}
        local hx, hz = MM.Base()
        local fx, fz = MM.Foe()
        if not (hx and fx) then return end
        Track(frame, hx, hz)
        local b = PG and PG.body
        local held = {}
        for _, o in ipairs(old) do for uid in pairs(o.foes) do held[uid] = true end end
        local groups = Groups(hx, hz, fx, fz, b and b.n >= 3 and b.x or nil, b and b.z, held)
        if #groups > 0 then
            local pool, inBody, frontV = {}, 0, 0
            for _, sq in ipairs(X.squads) do
                if not sq.find and not sq.via and not sq.flood and not sq.play then
                    for uid in pairs(sq.units) do
                        local x, _, z = Spring.GetUnitPosition(uid)
                        local d = x and Spring.GetUnitDefID(uid)
                        if d and X.LEADS[d] and not Spring.GetUnitIsBeingBuilt(uid) and not (PG and PG.Out(uid)) then
                            local body, fr = PG and PG.inBody[uid] or false, false
                            if F.RING and (body or Dist(x, z, hx, hz) > MM.BaseRadius() + F.RING + 300) then      -- (the front's: not called back, but for FRONT)
                                body, fr = false, true
                                frontV = frontV + Need(d) * X.HpFrac(uid)
                            end
                            if not fr or F.FRONT and Dist(x, z, hx, hz) <= MM.BaseRadius() + F.FRONT.OUT then
                                if body then inBody = inBody + 1 end
                                pool[#pool + 1] = { uid = uid, x = x, z = z, d = d, body = body, fr = fr, sp = math.max(20, (UnitDefs[d].speed or 60) * 0.85), v = Need(d) * X.HpFrac(uid) }
                            end
                        end
                    end
                end
            end
            local left, frontLeft = math.floor(inBody * F.BODY_MAX), F.FRONT and frontV * F.FRONT.SHARE or 0
            for _, g in ipairs(groups) do
                if g.need >= F.MIN then
                    Way(g, hx, hz)
                    -- (the pack that has been on these raiders keeps them: the group is known by the raider most of it knew)
                    local prev
                    for _, o in ipairs(old) do
                        if not o.used then for _, t in ipairs(g.list) do if o.foes[t.uid] then prev = o; break end end end
                        if prev then break end
                    end
                    if prev then prev.used = true end
                    local can = {}
                    for _, u in ipairs(pool) do
                        if not u.used then
                            local k, late
                            for i, w in ipairs(g.way) do
                                if math.max(0, Dist(u.x, u.z, w.x, w.z) - 250) / u.sp <= w.t + (i == #g.way and (g.base <= F.EDGE and F.STAY_S or F.LATE_S) or 0) then k = i; break end
                            end
                            local mine = prev and prev.units[u.uid]
                            if not k and F.RING and not u.body and not (mine and Dist(u.x, u.z, g.x, g.z) < 900) then      -- (a loose one comes all the same: it kills buildings there, it does not run through)
                                local w = g.way[#g.way]
                                if math.max(0, Dist(u.x, u.z, w.x, w.z) - 250) / u.sp <= w.t + F.STAY_S then k, late = #g.way, true end
                            end
                            if not k and mine and Dist(u.x, u.z, g.x, g.z) < 900 then k = 1 end      -- (right behind it: stay on it)
                            if k then
                                local w = g.way[k]
                                can[#can + 1] = { u = u, k = k, late = late, c = Dist(u.x, u.z, w.x, w.z) * (mine and 0.3 or 1) + (u.body and not mine and 900 or 0) + (late and 5e4 or 0) + (u.fr and 1e5 or 0), mine = mine }
                            end
                        end
                    end
                    table.sort(can, function(p, q) if p.c ~= q.c then return p.c < q.c end return p.u.uid < q.u.uid end)
                    local pack = { id = prev and prev.id or nextId, units = {}, foes = {}, list = {}, need = g.need, n = #g.list, x = g.x, z = g.z, was = prev and prev.mode }
                    local have, here, at, bodyN = 0, 0, 1, 0
                    for _, e in ipairs(can) do
                        if have >= F.RATIO * g.need then break end
                        local u = e.u
                        if (not u.body or left > 0) and (not u.fr or frontLeft >= u.v and (e.mine or have < F.FRONT.HOME * g.need or bodyN > 0)) then
                            if u.fr then frontLeft, bodyN = frontLeft - u.v, bodyN + 1 end
                            if u.body then left, bodyN = left - 1, bodyN + 1 end
                            u.used = true
                            have = have + u.v
                            if Dist(u.x, u.z, g.x, g.z) <= F.JOIN_R then here = here + u.v end
                            if e.k > at and not ((e.late or u.fr) and #pack.list > 0) then at = e.k end       -- (the first ones do not wait for a late one)
                            pack.units[u.uid], P.units[u.uid] = true, true
                            pack.list[#pack.list + 1] = u
                            pack.lead = u.d
                        end
                    end
                    if #pack.list > 0 then
                        if not prev then nextId = nextId + 1 end
                        local T, bd
                        for _, t in ipairs(g.list) do
                            pack.foes[t.uid], P.claimed[t.uid] = true, true
                            local k = t.base + (X.C.JOIN_STRIKE and Spring.GetUnitPosition(t.uid) and Spring.GetUnitIsStunned(t.uid) and -1e5 or 0)      -- (the stunned ones first)
                            if Spring.GetUnitPosition(t.uid) and (not bd or k < bd) then T, bd = t.uid, k end
                        end
                        local fight = T and here > 0 and (here >= g.awake * (pack.was == "fight" and F.KEEP or F.START) or g.base <= F.EDGE)
                        pack.mode, pack.target = fight and "fight" or "meet", fight and T or nil
                        P.packs[#P.packs + 1] = pack
                        local w = g.way[at] or g.way[#g.way]
                        if pack.mode ~= pack.was then
                            X.Log(frame, "flank %s %d: %d raiders worth %.0f at %.0f,%.0f (%.0f from our buildings, %d of them out of sight), %d of ours worth %.0f (%d from the front), %.0f of it there, meeting at %.0f,%.0f in %.0f s",
                                pack.mode, pack.id, #g.list, g.need, g.x, g.z, g.base, (function() local n = 0; for _, t in ipairs(g.list) do if t.age > F.SEEN_S then n = n + 1 end end return n end)(),
                                #pack.list, have, bodyN, here, w.x, w.z, w.t)
                        end
                        if IN and g.base > 150 then
                            local px, pz, dx, dz = Between(g, hx, hz)
                            local near, rest = {}, {}
                            for _, u in ipairs(pack.list) do
                                local md = 9e9
                                for _, t in ipairs(g.list) do if t.age <= F.SEEN_S then md = math.min(md, Dist(u.x, u.z, t.ex, t.ez)) end end
                                if fight and md <= RangeOf(u.d) + IN.NEAR then near[#near + 1] = u else rest[#rest + 1] = u end
                            end
                            pack.near = {}
                            for _, u in ipairs(near) do pack.near[u.uid] = true end
                            if #near > 0 then X.FightStep(frame, pack, near) end
                            -- (side by side across its way, COL to a row, in the order they stand: nobody crosses)
                            table.sort(rest, function(p, q)
                                local a, b = -p.x * dz + p.z * dx, -q.x * dz + q.z * dx
                                if a ~= b then return a < b end
                                return p.uid < q.uid
                            end)
                            local rows = math.ceil(#rest / IN.COL)
                            local cols = math.ceil(#rest / math.max(1, rows))
                            for i, u in ipairs(rest) do
                                local c, r = math.floor((i - 1) / rows), (i - 1) % rows
                                local side, back = (c - (cols - 1) / 2) * 50, r * 55
                                X.Move(frame, u.uid, px - dz * side - dx * back, pz + dx * side - dz * back)
                                X.SetTarget(u.uid, nil)
                            end
                            w = { x = px, z = pz, t = 0 }
                        elseif fight then X.FightStep(frame, pack, pack.list)
                        else
                            local d = math.max(1, Dist(g.x, g.z, hx, hz))
                            local dx, dz = (hx - g.x) / d, (hz - g.z) / d
                            for i, u in ipairs(pack.list) do
                                local side = (i - (#pack.list + 1) / 2) * 45
                                X.Move(frame, u.uid, w.x - dz * side, w.z + dx * side)
                                X.SetTarget(u.uid, nil)
                            end
                        end
                        local W = X.WAR and X.WAR()
                        if W and W.On() then
                            local x, z, v = 0, 0, 0
                            for _, u in ipairs(pack.list) do x, z, v = x + u.x, z + u.z, v + ((UnitDefs[u.d] or {}).metalCost or 0) end
                            W.Post("flank:" .. pack.id, { owner = "flank_guard", phase = fight and "fight" or "go", x = x / #pack.list, z = z / #pack.list, tx = w.x, tz = w.z, value = v, units = pack.units }, frame)
                            posted[pack.id] = true
                        end
                    else
                        if frame % 150 < X.C.EVERY then X.Log(frame, "flank: nobody can meet %d raiders worth %.0f at %.0f,%.0f in time", #g.list, g.need, g.x, g.z) end
                    end
                end
            end
        end
        local live = {}
        for _, p in ipairs(P.packs) do live[p.id] = true end
        for id in pairs(posted) do
            if not live[id] then
                posted[id] = nil
                X.Log(frame, "flank over %d", id)
                local W = X.WAR and X.WAR()
                if W and W.On() then W.Drop("flank:" .. id) end
            end
        end
        for uid in pairs(was) do if not P.units[uid] then X.SetTarget(uid, nil) end end
    end

    -- the fight orders between the decisions (MICRO.EVERY)
    function P.Fights(frame, free)
        for _, p in ipairs(P.packs) do
            if p.mode == "fight" and p.target and Spring.GetUnitPosition(p.target) then
                local list = {}
                for uid in pairs(p.units) do
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x and free(uid) and (not p.near or p.near[uid]) then list[#list + 1] = { uid = uid, x = x, z = z, d = Spring.GetUnitDefID(uid) } end
                end
                if #list > 0 then X.FightStep(frame, p, list) end
            end
        end
    end
    return P
end

return M
