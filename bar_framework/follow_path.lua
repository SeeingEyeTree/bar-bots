-- bar_framework/follow_path.lua  (early_pair's FOLLOW: a few raiders to whatever stands exposed, round the enemy; off by default)
-- User 2026-12-24 (question #201): "The scouts seem to be very good at finding paths that are completely open but then nothing follows up on it ... at 8:50 4 gators are not really that much and they
-- could follow the path the scouts took around the enemy ... you just don't want to lose too much army value so you can fight ... It only really takes a few units that go uncontested."  (#203): "You are
-- just looking for anything exposed ... look for whatever is easiest to kill and move units on a path that might get them there."
--   where   every known enemy eco building / nano: worth x W over the way there (open_way.lua, a field for a squad this size), only with a way nothing known reaches (CLEAR of the squad's worth at most) and
--           SEEN of it seen in the last minute, and what is known within DEF_R beaten GO x over.
--           (Games fp1n / fp2 / fp3n: over a scout's own trail nearly every way was refused, its last points are always near something; three squads, one kill.)
--   who     N Gators' worth of the group's units (one type, Gators first), at most SHARE of all lead units' worth out at once, MAX squads; never while the group itself is losing.
--   going   the way is looked for again every AGAIN_S; none that is open: back.  Only what is within PASS_R counts on the way (game ow1n: the enemy front they set out from, within 900, sent six squads back in 6-17 s).
--   there   kill it, then the next exposed one within HOP by the same rule.  Theirs known within LEAVE_R worth LEAVE x the squad, or nothing left: back to the group.
-- [EP] "follow" rows, with what each squad killed and lost.
local OW = VFS.Include("LuaUI/Widgets/bar_framework/open_way.lua")
local M = {}
M.DEFAULTS = { N = 4, SHARE = 0.2, MAX = 2, EVERY_S = 20, CLEAR = 0.3, SEEN = 0.5, MAX_COST = 9000, DEF_R = 800, GO = 4, LEAVE = 0.8, LEAVE_R = 900, PASS_R = 450, AGAIN_S = 3, HOP = 2500, IDLE_S = 40, APART = 1200, NEAR = 700 }

-- X: early_pair's helpers { C, EI, Dist, Need, HpFrac, SafeRing, Spread, Move, SetTarget, TargetWeight, Soft, Log, squads, squadOf, guards, LEADS, OWAY };  PG: gator_group
function M.New(X, PG, cfg)
    local F = {}
    for k, v in pairs(M.DEFAULTS) do F[k] = v end
    for k, v in pairs(type(cfg) == "table" and cfg or {}) do
        if M.DEFAULTS[k] == nil then Spring.Echo("[EP] FOLLOW option '" .. tostring(k) .. "' is not one (typo?)") end
        F[k] = v
    end
    local EI, Dist = X.EI, X.Dist
    local out, last, sayF, tryF = {}, -1e9, -1e9, -1e9
    local P = {}
    local function Known(frame, x, z, r, age)
        local n = 0
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c.hitsGnd and not c.aaOnly and not c.scout and not (UnitDefs[rec.defID] or {}).canFly and (not c.mobile or frame - rec.frame <= (age or 600)) and Dist(rec.x, rec.z, x, z) <= r then
                n = n + (c.commander and 1000 or X.Need(rec.defID))
            end
        end
        return n
    end
    local function Worth(uid) local d = Spring.GetUnitDefID(uid); return d and Spring.GetUnitPosition(uid) and X.Need(d) * X.HpFrac(uid) or 0 end
    -- the best exposed thing for a squad worth `ours` at (x, z)
    local function Prey(frame, x, z, ours, zones, blasts, maxCost, me)
        local fld = X.OWAY.Field(frame, x, z, ours)
        local cand = {}
        for _, rec in ipairs(EI.EcoRecords()) do
            local w = not rec.c.mobile and X.TargetWeight(rec.c, true) or 0
            if w > 0 then
                local cost = fld.Cost(rec.x, rec.z)
                local taken = false
                for _, o in ipairs(out) do if o ~= me and Dist(o.x, o.z, rec.x, rec.z) < F.APART then taken = true end end
                if cost and cost <= maxCost and not taken then cand[#cand + 1] = { rec = rec, cost = cost, s = w * (rec.c.value or 0) / (cost + 1000) } end
            end
        end
        table.sort(cand, function(p, q) if p.s ~= q.s then return p.s > q.s end return p.rec.uid < q.rec.uid end)
        local why = { def = 0, way = 0, unseen = 0, spot = 0 }
        local soft = X.Soft(zones, ours)
        for i = 1, math.min(#cand, 40) do
            local c = cand[i]
            local def = Known(frame, c.rec.x, c.rec.z, F.DEF_R)
            if def * F.GO > ours then why.def = why.def + 1
            else
                local way, worst, fresh = fld.Way(c.rec.x, c.rec.z)
                if worst > F.CLEAR * ours then why.way = why.way + 1
                elseif fresh < F.SEEN then why.unseen = why.unseen + 1
                elseif #X.SafeRing(soft, blasts, c.rec.x, c.rec.z, 200) == 0 then why.spot = why.spot + 1
                else return c.rec, way, def, c.cost, fresh end
            end
        end
        return nil, #cand, why
    end
    local function Home(sq, o)
        for uid in pairs(sq.units) do
            local home = o.home[uid]
            if home then home.units[uid], X.squadOf[uid] = true, home; sq.units[uid] = nil end
        end
    end

    local function Out(frame)
        local worth = 0
        for i = #out, 1, -1 do
            local o = out[i]
            local sq, n, cx, cz, ours = o.sq, 0, 0, 0, 0
            for uid in pairs(sq.units) do
                local w, x, _, z = Worth(uid), Spring.GetUnitPosition(uid)
                if x and w > 0 then n, cx, cz, ours = n + 1, cx + x, cz + z, ours + w end
            end
            worth = worth + ours
            sq.worth = ours
            local why = n == 0 and "all lost" or o.over or frame - o.f > 150 and Known(frame, cx / n, cz / n, o.t and Dist(cx / n, cz / n, o.t.x, o.t.z) > F.NEAR and F.PASS_R or F.LEAVE_R, 150) >= F.LEAVE * ours and "they came" or nil
            if why then
                X.Log(frame, "follow squad %d over (%s): %d of %d left, %d killed worth %.0f, %d s", sq.id, why, n, o.n, o.kills, o.metal, math.floor((frame - o.f) / 30))
                Home(sq, o)
                table.remove(out, i)
            end
        end
        return worth
    end

    -- early_pair StepSquad: this module's squads drive here (true: done)
    function P.Drive(frame, sq, list, cx, cz, zones, blasts)
        local o
        for _, q in ipairs(out) do if q.sq == sq then o = q end end
        if not o or o.over then return false end
        for _, rec in ipairs(EI.ArmedRecords()) do                    -- (somebody on top of them: early_pair's fight)
            if rec.c.mobile and rec.c.hitsGnd and not rec.c.scout and not rec.c.aaOnly and not rec.c.commander and frame - rec.frame <= 15 and not (UnitDefs[rec.defID] or {}).canFly
               and Dist(rec.x, rec.z, cx, cz) <= 420 then return false end
        end
        local ours = 0
        for _, u in ipairs(list) do ours = ours + Worth(u.uid) end
        if o.t then
            local alive = Spring.GetUnitPosition(o.t.uid) or not Spring.IsPosInLos(o.t.x, 0, o.t.z, Spring.GetMyAllyTeamID())
            if not alive then
                o.kills, o.metal = o.kills + 1, o.metal + o.t.m
                o.t = nil
            elseif frame - o.tf > 90 * 30 then o.t = nil end
        end
        if not o.t then
            if frame - (o.lookF or -1e9) < 30 then return true end
            o.lookF = frame
            local rec, way = Prey(frame, cx, cz, ours, zones, blasts, F.HOP * 1.6, o)
            if not rec then o.over = "nothing exposed left near"; return true end
            o.t, o.way, o.tf = { uid = rec.uid, x = rec.x, z = rec.z, m = (UnitDefs[rec.defID] or {}).metalCost or 0 }, way, frame
            o.x, o.z = rec.x, rec.z
        end
        if Dist(cx, cz, o.t.x, o.t.z) > F.NEAR then
            if frame - (o.wayF or o.tf) >= F.AGAIN_S * 30 then
                o.wayF = frame
                local way, worst = X.OWAY.Field(frame, cx, cz, ours).Way(o.t.x, o.t.z)
                if not way or worst > 2 * F.CLEAR * ours then o.over = "the way is shut"; return true end
                o.way = way
            end
            local gx, gz = OW.Ahead(o.way, cx, cz, 700)
            for i, u in ipairs(list) do X.Move(frame, u.uid, gx + ((i - 1) % 2) * 70, gz + math.floor((i - 1) / 2) * 70); X.SetTarget(u.uid, nil) end
        else
            local spots = X.SafeRing(X.Soft(zones, ours), blasts, o.t.x, o.t.z, 200)
            if #spots == 0 then o.t = nil; return true end
            local a = X.Spread(list, spots)
            for _, u in ipairs(list) do
                X.Move(frame, u.uid, a[u.uid].x, a[u.uid].z)
                if Spring.GetUnitPosition(o.t.uid) then X.SetTarget(u.uid, o.t.uid) end
            end
        end
        sq.mode, sq.target = "follow", nil
        return true
    end

    function P.Step(frame, zones, blasts)
        if frame % 30 ~= 0 then return end
        local gone = Out(frame)
        local b = PG.body
        if not b or #out >= F.MAX or frame - last < F.EVERY_S * 30 or frame - tryF < 90 or PG.mode == "back" then return end
        local all, by = gone, {}
        for _, sq in ipairs(X.squads) do
            if sq.lead and not sq.play and not sq.solo then
                for uid in pairs(sq.units) do
                    local x, _, z = Spring.GetUnitPosition(uid)
                    local d = x and Spring.GetUnitDefID(uid)
                    if d and X.LEADS[d] then
                        local w = Worth(uid)
                        all = all + w
                        if not X.guards.units[uid] and X.HpFrac(uid) > 0.6 and Dist(x, z, b.x, b.z) <= 900 then
                            by[d] = by[d] or {}
                            by[d][#by[d] + 1] = { uid = uid, x = x, z = z, w = w, sq = sq }
                        end
                    end
                end
            end
        end
        local size = F.N * 7                                           -- (a Gator is 7 in Rascals)
        if gone + size > F.SHARE * all then return end
        local kind
        for d in pairs(by) do if #by[d] * X.Need(d) >= size and (not kind or X.Need(d) < X.Need(kind)) then kind = d end end
        if not kind then return end
        if PG.needNow and (PG.worth or 0) - size < 1.5 * PG.needNow then return end
        tryF = frame
        local rec, way, def, cost, fresh = Prey(frame, b.x, b.z, size, zones, blasts, F.MAX_COST)
        if not rec then
            if frame - sayF >= 900 then sayF = frame; X.Log(frame, "follow: nothing exposed with a way to it (%d reachable; defended %d, way in reach of something %d, way not seen %d, no safe spot %d)", way, def.def, def.way, def.unseen, def.spot) end
            return
        end
        local list = by[kind]
        local p0 = way[math.min(3, #way)]
        table.sort(list, function(p, q) local a, c = Dist(p.x, p.z, p0.x, p0.z), Dist(q.x, q.z, p0.x, p0.z); if a ~= c then return a < c end return p.uid < q.uid end)
        local sq = { units = {}, n = 0, left = {}, lead = kind, play = "follow", dir = 1 }
        for i, s in ipairs(X.squads) do if s.play == "follow" and not next(s.units) then sq.id = i; X.squads[i] = sq; break end end      -- (an old one's place)
        if not sq.id then sq.id = #X.squads + 1; X.squads[sq.id] = sq end
        local o = { sq = sq, home = {}, f = frame, tf = frame, kills = 0, metal = 0, x = rec.x, z = rec.z, way = way, t = { uid = rec.uid, x = rec.x, z = rec.z, m = (UnitDefs[rec.defID] or {}).metalCost or 0 } }
        local w = 0
        for _, u in ipairs(list) do
            if w >= size - 1 then break end
            w = w + u.w
            u.sq.units[u.uid] = nil
            o.home[u.uid] = u.sq
            sq.units[u.uid], sq.n, X.squadOf[u.uid] = true, sq.n + 1, sq
        end
        o.n, sq.worth = sq.n, w
        out[#out + 1] = o
        last = frame
        X.Log(frame, "follow squad %d: %d %s to %s at %.0f,%.0f (way cost %.0f, %.0f%% of it seen, %.0f known there), %.0f of %.0f lead worth out", sq.id, sq.n, UnitDefs[kind].name,
            (UnitDefs[rec.defID] or {}).name or "?", rec.x, rec.z, cost, 100 * fresh, def, gone + w, all)
    end
    return P
end
return M
