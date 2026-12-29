-- bar_framework/split_off.lua  (gator_group's SPLIT: small teams off the one big group; off by default)
-- User 2026-12-24 (question #213): "it also does not know how to split off small groups of units to kill a thing.  You want one big group but you can split off 4 to go kill 1 llt if it is there or 1
-- unit to go kill a mex with nothing around it.  Right now it can only attack one place really but if it can split off small groups of units it can attack more and pull the enemy further apart, you
-- want to be 'attacking' from as many angles as you can even if it is just 1-4 units depending on how far along the game is."
--   what    their known buildings by CELL x CELL, and towers on their own.  A place's guard = K x its towers and slow units within DEF_R (they are there to stay) + what else moves there + COME of what moves
--           within COME_R (a Gator gets away from those) + NANO per nano; who stands within BUSY_R of the big group is busy with it.  None near their commander.
--   way     round what is known (open_way.lua), looked for again every AGAIN_S; a place without one is no place.
--   how many   the guard in units, one at least; more where more stands (one per RICH metal); not over MAX_N (4; one more per GROW units we have over 20, to 8), else the place is left alone.
--   who     the nearest units, the big group's own ones last (BODY_FAR), at most SHARE of all (HOLD_SHARE while the big group cannot go in where it wants to).  None while the big group is losing a fight.
--   where   worth over the way there, x less the nearer its angle round their base is to a team's (or the big group's) that is out already: ANGLE.
--           Not from further away than the big group is (+ BEHIND): what comes from home would have to go through the front (game so1n).
--   met on the way    more than it can take, but not at the place itself (ROUND_R): back a little and round it, TRIES times.
--   there   the building shot from all sides, then the next one within HOP.  What meets it: fought when beaten START x over, else off, back past the nearest of ours, and the place left alone AVOID_S.
-- [SPLIT] rows: every team out and home, and a minute's sum (teams out, buildings and metal killed, units and metal lost).
local M = {}
M.DEFAULTS = { CELL = 500, DEF_R = 700, COME_R = 1600, COME = 0.25, BUSY_R = 1300, AGAIN_S = 3, NANO = 10, K = 1.8, RICH = 300, MAX_N = 4, GROW = 10, TEAMS = 8, SHARE = 0.35, HOLD_SHARE = 0.7, BODY_FAR = 900, FAR = 7000, ANGLE = 60, HOP = 1800,
               START = 1.2, AVOID_S = 40, EVERY = 30, IDLE_S = 45, REACH = 600, COM_R = 900, COM_S = 60, APART = 700, TOWER = 90, TRIES = 3, ROUND_R = 1500, BEHIND = 600,
               WIDE = false,    -- N: the way stays N outside the range of what moves, and only units no army of theirs is within N + 300 of go, from home too (2026-12-25, #279: teams
                                -- taken from the front group met the enemy's army within seconds: 7 teams, 3 buildings; the user's 8 Gators went round by the edge farthest from the army)
               MIN_N = 1, ECO_ONLY = false,   -- no team smaller than MIN_N; ECO_ONLY: no teams at a tower alone
               STAY_R = false,  -- N: within N of its building a team shoots it whatever comes, up to STAY_K x its worth (#279: teams that got there turned back at 17 v 20 and were shot running: same speed)
               STAY_K = 4,
               CONS = false }   -- N: ground constructors seen in the last 10 s are targets, worth N x their price (#280: killed at 4:00 one costs the enemy ~14 x its price by 8:00)

-- X: early_pair's helpers (gator_group's X);  H: { FallBack, G };  returns { Step, Has, Count }
function M.New(X, H, cfg)
    local F = {}
    for k, v in pairs(M.DEFAULTS) do F[k] = v end
    for k, v in pairs(type(cfg) == "table" and cfg or {}) do
        if M.DEFAULTS[k] == nil then Spring.Echo("[SPLIT] option '" .. tostring(k) .. "' is not one (typo?)") end
        F[k] = v
    end
    local C, EI, Dist, Need, HpFrac = X.C, X.EI, X.Dist, X.Need, X.HpFrac
    local S = {}
    local teams, teamOf, avoid, nextId, tryF, sumF = {}, {}, {}, 1, -1e9, nil
    local tot = { n = 0, v = 0, lost = 0, lostV = 0, sent = 0, max = 0 }
    function S.Has(uid) return teamOf[uid] ~= nil end
    function S.Count() local n = 0; for _ in pairs(teamOf) do n = n + 1 end; return n end
    local function Cost(defID) return (UnitDefs[defID or -1] or {}).metalCost or 0 end
    local function Slow(defID) return ((UnitDefs[defID] or {}).speed or 0) < 50 end
    local function Say(frame, ...) Spring.Echo(string.format("[SPLIT] %d:%02d ", math.floor(frame / 1800), math.floor(frame / 30) % 60) .. string.format(...)) end

    local OW = VFS.Include("LuaUI/Widgets/bar_framework/open_way.lua")
    -- what guards a place: every armed thing known, once a look
    local function Armed(frame, body)
        local out = {}
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c.hitsGnd and not c.aaOnly and not c.scout and not c.commander and not (UnitDefs[rec.defID] or {}).canFly and (not c.mobile or frame - rec.frame <= 600)
               and not (c.mobile and body and Dist(rec.x, rec.z, body.x, body.z) <= F.BUSY_R) then
                out[#out + 1] = { uid = rec.uid, x = rec.x, z = rec.z, n = Need(rec.defID), mobile = c.mobile, slow = c.mobile and Slow(rec.defID), rec = rec }
            end
        end
        return out
    end
    local function Guard(armed, x, z)
        local n = 0
        for _, a in ipairs(armed) do
            local d = Dist(a.x, a.z, x, z)
            if d <= F.DEF_R then n = n + a.n * ((not a.mobile or a.slow) and F.K or 1) elseif a.mobile and not a.slow and d <= F.COME_R then n = n + F.COME * a.n end
        end
        return n
    end
    -- { x, z, v, n, guard, jobs = { rec... } } of every place a team could go to
    local function Places(frame, com, body)
        local armed, cells, out = Armed(frame, body), {}, {}
        local nanos, now = {}, frame
        for _, r in ipairs(EI.EcoRecords()) do
            local con = F.CONS and r.c.mobile and r.c.builder and not r.c.air and now - r.frame <= 300
            if not r.c.mobile or con then
                local w = X.TargetWeight(r.c, true)
                if r.c.builder and not r.c.factory and not con then nanos[#nanos + 1] = r end
                if w > 0 then
                    local key = math.floor(r.x / F.CELL) * 1000 + math.floor(r.z / F.CELL)
                    local q = cells[key]
                    if not q then q = { x = 0, z = 0, v = 0, jobs = {} }; cells[key] = q; out[#out + 1] = q end
                    q.x, q.z, q.v = q.x + r.x, q.z + r.z, q.v + (con and Cost(r.defID) * F.CONS or (r.c.value or 0) * math.min(2, w))
                    q.jobs[#q.jobs + 1] = { uid = r.uid, x = r.x, z = r.z, def = r.defID }
                end
            end
        end
        for _, q in ipairs(out) do q.x, q.z = q.x / #q.jobs, q.z / #q.jobs end
        for _, a in ipairs(armed) do
            if not a.mobile and not F.ECO_ONLY then out[#out + 1] = { x = a.x, z = a.z, v = F.TOWER + Cost(a.rec.defID), tower = true, jobs = { { uid = a.uid, x = a.x, z = a.z, def = a.rec.defID } } } end
        end
        local ok = {}
        for _, q in ipairs(out) do
            local shut = com and frame - com.f <= F.COM_S * 30 and Dist(q.x, q.z, com.x, com.z) < F.COM_R
            for i = #avoid, 1, -1 do if frame > avoid[i].till then table.remove(avoid, i) elseif Dist(avoid[i].x, avoid[i].z, q.x, q.z) < F.APART then shut = true end end
            if not shut then
                q.guard = Guard(armed, q.x, q.z)
                for _, r in ipairs(nanos) do if Dist(r.x, r.z, q.x, q.z) <= 550 then q.guard = q.guard + F.NANO end end
                ok[#ok + 1] = q
            end
        end
        table.sort(ok, function(p, q) if p.x ~= q.x then return p.x < q.x end return p.z < q.z end)
        return ok
    end
    local function Taken(q, me)
        for _, t in ipairs(teams) do if t ~= me and t.at and Dist(t.at.x, t.at.z, q.x, q.z) < F.APART then return true end end
        return false
    end
    -- how much another angle counts: 0.3 beside a team that is out, 1 from ANGLE degrees on
    local function Angle(q, bx, bz, body, me)
        local a, m = math.atan2(q.z - bz, q.x - bx), 1
        local function One(x, z)
            local d = math.abs((math.atan2(z - bz, x - bx) - a + math.pi) % (2 * math.pi) - math.pi) * 180 / math.pi
            m = math.min(m, 0.3 + 0.7 * math.min(1, d / F.ANGLE))
        end
        for _, t in ipairs(teams) do if t ~= me and t.at then One(t.at.x, t.at.z) end end
        if body then One(body.x, body.z) end
        return m
    end
    local function Drop(frame, t, why)
        for _, uid in ipairs(t.uids) do teamOf[uid] = nil end
        for i, o in ipairs(teams) do if o == t then table.remove(teams, i); break end end
        Say(frame, "team %d home (%s): %d buildings worth %.0f killed, %d of %d units lost, out %.0f s", t.id, why, t.kills, t.killV, t.lost, t.n0, (frame - t.f0) / 30)
    end
    -- the next job in the place, the nearest first; a dead one counts as the team's when it was near
    local function Job(t, x, z)
        local best, bd
        for i = #t.at.jobs, 1, -1 do
            local j = t.at.jobs[i]
            local rec = EI.Records()[j.uid]
            if rec and rec.c.mobile then j.x, j.z = rec.x, rec.z end    -- (a constructor drives on)
            if rec and rec.c.mobile and Spring.GetGameFrame() - rec.frame > 300 then table.remove(t.at.jobs, i)
            elseif not rec then
                if Dist(x, z, j.x, j.z) <= F.REACH then t.kills, t.killV, tot.n, tot.v = t.kills + 1, t.killV + Cost(j.def), tot.n + 1, tot.v + Cost(j.def) end
                table.remove(t.at.jobs, i)
            else
                local d = Dist(x, z, j.x, j.z)
                if not bd or d < bd then best, bd = j, d end
            end
        end
        return best, bd
    end
    local function Size(q, unitN, maxN)                                 -- how many units of unitN worth a place needs, nil: too many
        local n = math.max(1, math.ceil(q.guard / unitN))
        if n > maxN then return nil end
        return math.min(maxN, math.max(n, F.MIN_N, math.ceil(q.v / F.RICH)))
    end

    -- all: the clusters (the picked units are taken out of them), body one of them; mode: what the big group did last; near / ours: what it met and its worth
    function S.Step(frame, all, body, mode, losing, zones, blasts, fights, com)
        local ring = X.Ring(frame, zones)
        local bx, bz = ring.x, ring.z
        if not bx then return end
        -- the teams that are out
        local places
        for i = #teams, 1, -1 do
            local t = teams[i]
            local list, x, z = {}, 0, 0
            for k = #t.uids, 1, -1 do
                local uid = t.uids[k]
                local ux, _, uz = Spring.GetUnitPosition(uid)
                if not ux or Spring.GetUnitIsDead(uid) then
                    t.lost, tot.lost, tot.lostV = t.lost + 1, tot.lost + 1, tot.lostV + Cost(t.def); teamOf[uid] = nil; table.remove(t.uids, k)
                elseif X.guards.units[uid] then teamOf[uid] = nil; table.remove(t.uids, k)
                else list[#list + 1] = { uid = uid, x = ux, z = uz, d = Spring.GetUnitDefID(uid) }; x, z = x + ux, z + uz end
            end
            if #list == 0 then Drop(frame, t, "all gone")
            else
                x, z = x / #list, z / #list
                t.x, t.z, t.list = x, z, list
                local foes, need, ours = X.Weigh({ allHalf = true, outrange = X.Outranges(list[1].d) }, list, x, z, {})
                local T, W = nil, nil                                   -- (the nearest that moves; the nearest tower)
                for _, e in ipairs(foes) do if e.mobile then T = T or e else W = W or e end end
                local E = T and T.d <= T.r + 450 and T or W and W.d <= W.r + 120 and W or nil
                local job, jd = Job(t, x, z)
                if jd and (t.farF ~= t.at or jd > t.far) then t.far, t.farF = jd, t.at end      -- (how far the drive to this place is)
                local mate = body and Dist(x, z, body.x, body.z) <= 1000 and (H.worth or 0) or 0      -- (beside the big group it is not alone)
                local stay = F.STAY_R and job and jd <= F.STAY_R and need <= F.STAY_K * ours
                if E and not stay and need * F.START > ours + mate then -- more than it can take: off, past the nearest of ours
                    local new = frame - (t.runF or -1e9) > 90
                    if new then t.tries = (t.tries or 0) + 1 end
                    local round = Dist(E.x, E.z, t.at.x, t.at.z) > F.ROUND_R and t.tries <= F.TRIES
                    if not round then avoid[#avoid + 1] = { x = t.at.x, z = t.at.z, till = frame + F.AVOID_S * 30 } end
                    if frame - (t.runF or -1e9) > 300 then Say(frame, "team %d off %.0f,%.0f: %.0f against %.0f%s", t.id, x, z, ours, need, round and ", then round it" or "") end
                    t.runF, t.seenF = frame, frame
                    H.FallBack(frame, t, all, E.x, E.z, H.hx, H.hz)
                    t.fx, t.fz = E.x, E.z
                    t.way = nil
                    if not round then t.at.jobs = {} end
                elseif t.runF and not stay and frame - t.runF < 60 then
                    H.FallBack(frame, t, all, t.fx or bx, t.fz or bz, H.hx, H.hz)
                elseif T and T.d <= 700 and need <= ours + mate and mate == 0 and not stay then
                    t.target, t.mode, t.seenF = T.uid, "fight", frame
                    X.FightStep(frame, t, list)
                    fights[#fights + 1] = t
                elseif job then
                    t.mode = "job"
                    if jd < 700 then t.seenF = frame end
                    local straight = jd <= F.REACH + 200
                    local assign = straight and X.Spread(list, X.SafeRing({}, blasts, job.x, job.z, 230 * C.FIRE_FRAC))
                    local wx, wz = job.x, job.z
                    if not straight and X.Way() then
                        if not t.way or t.wayJ ~= job.uid or frame - t.wayF >= F.AGAIN_S * 30 then
                            local way = X.Way().Field(frame, x, z, ours, nil, F.WIDE or nil).Way(job.x, job.z)
                            t.way, t.wayJ, t.wayF = way or t.way, job.uid, frame
                        end
                        if t.way then local ax, az, last = OW.Ahead(t.way, x, z, 700); if not last then wx, wz = ax, az end end
                    end
                    for _, u in ipairs(list) do
                        local p = assign and assign[u.uid] or { x = wx, z = wz }
                        X.Move(frame, u.uid, p.x, p.z, straight)
                        X.SetTarget(u.uid, straight and Spring.GetUnitPosition(job.uid) and job.uid or nil)
                    end
                else                                                    -- the place is done: the next one near
                    places = places or Places(frame, com, body)
                    local un = Need(t.def)
                    local best, bs
                    for _, q in ipairs(places) do
                        local d = Dist(x, z, q.x, q.z)
                        local n = d <= F.HOP and not Taken(q, t) and Size(q, un, #list)
                        if n then local s = q.v / (d + 800) * Angle(q, bx, bz, nil, t); if not bs or s > bs then best, bs = q, s end end
                    end
                    if best then t.at = best; t.hops = t.hops + 1
                    else Drop(frame, t, "nothing left near") end
                end
                if teamOf[list[1].uid] and frame - t.seenF > F.IDLE_S * 30 + (F.WIDE and (t.far or 0) / math.max(30, (UnitDefs[t.def] or {}).speed or 60) * 50 or 0) then Drop(frame, t, "never got there") end
            end
        end
        -- new ones
        if frame - tryF >= F.EVERY and not losing and #teams < F.TEAMS then
            tryF = frame
            local pool, total = {}, S.Count()
            for _, c in ipairs(all) do
                total = total + #c.list
                local shut = false
                if F.WIDE and #c.list > 0 then
                    local v = 0
                    for _, r in ipairs(EI.ArmedRecords()) do
                        if r.c.mobile and r.c.hitsGnd and not r.c.air and not r.c.scout and frame - r.frame <= 600 and Dist(r.x, r.z, c.x, c.z) <= F.WIDE + 300 then v = v + Need(r.defID) end
                    end
                    shut = v > 2 * Need(c.list[1].d)
                end
                for _, u in ipairs(c.list) do
                    if HpFrac(u.uid) >= 0.4 and not shut and not (c == body and (mode == "fight" or mode == "back")) then pool[#pool + 1] = { u = u, c = c } end
                end
            end
            local room = math.floor(total * ((mode == "hold off" or mode == "regroup") and F.HOLD_SHARE or F.SHARE)) - S.Count()
            if room >= F.MIN_N and #pool >= 1 then
                local maxN = math.min(room, 8, F.MAX_N + math.max(0, math.floor((total - 20) / F.GROW)))
                places = places or Places(frame, com, body)
                local cand = {}
                for _, q in ipairs(places) do
                    if not Taken(q) and not (body and body.aim and Dist(body.aim.x, body.aim.z, q.x, q.z) < F.APART) then
                        local near, nd                                  -- (the nearest unit says how far it is and what comes)
                        for _, p in ipairs(pool) do local d = Dist(p.u.x, p.u.z, q.x, q.z) + (p.c == body and F.BODY_FAR or 0); if not nd or d < nd then near, nd = p, d end end
                        local from = body and Dist(body.x, body.z, q.x, q.z) + F.BEHIND or F.FAR
                        local n = (F.WIDE or near.c == body or nd <= from) and nd <= F.FAR and Size(q, Need(near.u.d), maxN)
                        if n then
                            local s = q.v / (nd + 1500) / math.sqrt(n) * Angle(q, bx, bz, body)
                            cand[#cand + 1] = { q = q, s = s, n = n, near = near.u }
                        end
                    end
                end
                table.sort(cand, function(p, q) if p.s ~= q.s then return p.s > q.s end return p.q.x < q.q.x end)
                local best, bn, bd, bway
                for i = 1, math.min(3, #cand) do                        -- (the best three: one with a way round what is known)
                    local k = cand[i]
                    local fld = X.Way() and X.Way().Field(frame, k.near.x, k.near.z, k.n * Need(k.near.d), nil, F.WIDE or nil)
                    if not fld or fld.Cost(k.q.x, k.q.z) then best, bn, bd, bway = k.q, k.n, k.near.d, fld and fld.Way(k.q.x, k.q.z); break end
                end
                if #cand == 0 then
                    local g, a
                    for _, q in ipairs(places) do if not g or q.guard < g then g, a = q.guard, q end end
                    tot.least = string.format("%d places, the least guarded %.0f at %.0f,%.0f, room for %d", #places, g or -1, a and a.x or 0, a and a.z or 0, maxN)
                end
                if #cand == 0 or not best then tot.none = (tot.none or 0) + 1; tot.why = #cand == 0 and "every place too well guarded" or "no way round to any" end
                if best then
                    for _, p in ipairs(pool) do p.d = Dist(p.u.x, p.u.z, best.x, best.z) + (p.c == body and F.BODY_FAR or 0) end
                    table.sort(pool, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.u.uid < q.u.uid end)
                    local t = { id = nextId, uids = {}, at = best, f0 = frame, seenF = frame, kills = 0, killV = 0, lost = 0, hops = 0, way = bway, wayF = frame, def = bd, lead = bd, list = {}, x = 0, z = 0 }
                    local far = pool[1].d + 1200                        -- (nobody is waited for: only who stands near the first one)
                    for _, p in ipairs(pool) do
                        if #t.uids < bn and p.d <= far and p.u.d == bd and #p.c.list > 1 then
                            for k, u in ipairs(p.c.list) do if u.uid == p.u.uid then table.remove(p.c.list, k); break end end
                            t.uids[#t.uids + 1] = p.u.uid; teamOf[p.u.uid] = t
                        end
                    end
                    if #t.uids * Need(bd) < best.guard or #t.uids == 0 or #t.uids < F.MIN_N then
                        for _, uid in ipairs(t.uids) do teamOf[uid] = nil end    -- (too few near: they are in no cluster this one step, back in the next)
                    else
                        t.n0 = #t.uids; nextId = nextId + 1; teams[#teams + 1] = t
                        tot.sent = tot.sent + t.n0
                        Say(frame, "team %d: %d %s to %d buildings%s worth %.0f at %.0f,%.0f, guard %.0f, %.0f away (%d teams out, %d of %d units; the group: %s)", t.id, t.n0, (UnitDefs[bd] or {}).name or "?", #best.jobs,
                            best.tower and " (a tower)" or "", best.v, best.x, best.z, best.guard, pool[1].d, #teams, S.Count(), total, tostring(mode))
                    end
                end
            end
        end
        tot.max = math.max(tot.max, #teams)
        sumF = sumF or frame
        if frame - sumF >= 1800 then
            sumF = frame
            Say(frame, "so far: %d units sent, at most %d teams at once, %d buildings worth %.0f killed, %d units worth %.0f lost; looked in vain %d times (last: %s; %s)", tot.sent, tot.max, tot.n, tot.v, tot.lost, tot.lostV, tot.none or 0, tot.why or "-", tot.least or "-")
        end
    end
    return S
end
return M
