-- bar_framework/spots/army/ticks.lua  (2026-12-11, BANSHEE_DROP: the raiders -- Ticks and the Pawns the front is not using as chasers)
-- User: "ticks that go hunt for anything exposed anything they can it while not being in range of a commander or llt", then (2026-12-12):
--   "use a velocity based system for units that can move. If a commander is walking towards it they should run away ... they are faster and
--   can see very far" / "have the ticks try and stay in a group of two so they can stand on either side of a mex or wind to get flanking
--   damage ... Don't use attack command use set target and move to either side" / "Ticks/pawns are better than cents after the first 2-4
--   cents ... attack as many places at once" / "Ticks should only try and kill mexs and winds at least at the very start never a lab" /
--   "make the target a little sticky ... if there is something very close to them that is exposed they will try and kill that first" /
--   "as soon as it is in vision and clear they can go to the next one" / "a tick on either side of a building at max distance so they don't
--   die to a mex explosion".
-- So:
--   PAIRS: raiders of a kind pair up (the nearest free one); the pair shares one target / spot; an odd one works alone.
--   THREATS (moving ones by VELOCITY): statics seen in the last STATIC_S, real commanders seen in the last COM_S, other armed units in the
--     last FRESH_S (no assumed commanders).  A visible moving threat is judged where it will be in LOOK_S as well as where it is; one walking
--     at a raider (closing) is a danger RUN_PAD further out.  Fast (6 Hz): a raider in danger runs FLEE straight away from it.
--   TARGET (1 Hz, per pair): kept while it stands and nothing covers it (sticky); else anything exposed within STICKY_R (nearest first); else
--     the best exposed target within SEEK_R by value x W / (1 + d / 300).  W: mexes and energy only for the first EARLY_S, never labs.
--     Orders: SET_TARGET on it + MOVE to a FLANK spot -- the pair on opposite sides, each at its own range - FLANK_IN (max range: out of the
--     death blast); a lone raider on the near side.
--   SPOTS: the next enemy mex spot (nearest, safe, CLAIM per spot); a spot in sight with no enemy building on it is done at once.
local M = {}

M.CFG = {
    KINDS      = { "tick", "pawn" },
    PAD        = 120,
    LIVE_R     = 700,       -- Fast: the enemy units this close right now
    RUN_PAD    = 350,       -- a threat walking at the raider is a danger this much further out
    FLANK_ANGLES = 12,      -- flank spots are picked from this many directions round the target (user: "they can try attacking the mex only
                            -- from the top or something")
    LOOK_S     = 2.0,       -- s: where a visible moving threat will be
    FRESH_S    = 10,
    STATIC_S   = 60,
    COM_S      = 90,
    BAD_S      = 60,
    SEEK_R     = 900,
    STICKY_R   = 300,
    -- (the user's first 4 Ticks, replay 0:50-1:42: two pairs, 2-3 kills in a base, then straight on to the next base before its commander or
    -- army answers: pair A 7 -> 5, pair B 1 -> 16 -> 6; every front base hit by 1:40) after BASE_KILLS of a pair's targets in one enemy team's
    -- base, that team is skipped by the pair for BASE_COOL_S
    BASE_KILLS = 3,
    -- (user 2026-12-12: "Try and get the ticks working, they can be very hard to deal if if used correctly"; the replay's pairs never stood
    -- still: MOVE hops of 100-300 every 0.1-2 s through the mex line, 9 kills by 2:00; games 85-89 stood on flank spots and the commander
    -- walked up and lasered them from 190-300) WALK: each mate circles the target at WALK_R x its range on SET_TARGET, 3 MOVE points WALK_STEP
    -- radians apart queued (the pair in opposite directions), re-sent every WALK_AGAIN frames; points a threat reaches (+ FLEE_PAD) skipped;
    -- no safe point -> the target is dropped
    WALK       = false,
    WALK_R     = 0.85,
    WALK_STEP  = 0.7,
    WALK_AGAIN = 15,
    BASE_COOL_S = 90,
    EARLY_S    = 240,
    W_EARLY    = { mex = 1.5, energy = 1.5 },
    W_LATE     = { mex = 1.5, energy = 1.4, bp = 2, unitu = 1, bld = 0.3 },
    FLANK_IN   = 15,        -- the flank spot: the raider's range less this from the target
    PAIR_R     = 1500,      -- raiders this close pair up
    SPOT_DONE  = 120,
    SPOT_EMPTY = 90,        -- a spot in sight with no enemy building within this is done (empty)
    SPOT_COOL  = 60 * 30,
    CLAIM      = 1,         -- pairs heading for one spot at once
    MAX_ALIVE  = 8,         -- Ticks (BANSHEE_DROP: 12)
    TICK_RATIO = 0.6,
    MIN_EVAL   = 8,
    AGAIN      = 60,        -- frames: the MOVE / SET_TARGET are re-sent this often
    FLEE       = 450,
    FLEE_PAD   = nil,       -- Fast: run when a live threat's range + this reaches the raider (nil = PAD)
    -- (user 2026-12-12: "the ticks take to lager of steps back, you only want to step back a tiny bit and try and keep buildings in range")
    -- FLEE_EDGE: the step back goes to the threat's range + FLEE_EDGE from it (just outside), not FLEE straight away
    FLEE_EDGE  = nil,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local CMD_SET_TARGET = (Game and Game.CustomCommands and Game.CustomCommands.GameCMD and Game.CustomCommands.GameCMD.UNIT_SET_TARGET) or 34923

function M.New(A)
    local C, S = M.CFG, A.S
    local T = { pair = {}, tgt = {}, spot = {}, visited = {}, claim = {}, bad = {}, fleeUntil = {} }

    local function counts(t)
        if t.prior then return false end
        local age = S.frame - (t.f or 0)
        if t.kind == "com" then return age <= C.COM_S * 30 end
        if t.static then return age <= C.STATIC_S * 30 end
        return age <= C.FRESH_S * 30
    end
    -- the threat that reaches (x, z), judged by where it is and (a visible mover) where it will be in LOOK_S; closing ones RUN_PAD further
    local function threatAt(x, z, pad)
        for _, t in ipairs(A.intel.GroundThreats(x, z, pad + C.RUN_PAD)) do
            if counts(t) and t.st and t.st.dpsG > 0 and t.kind ~= "unitu" then
                local tx, tz, unc = t.x, t.z, t.unc or 0
                local px, pz = tx, tz
                if not t.static and type(t.u) == "number" then
                    local lx, _, lz = Spring.GetUnitPosition(t.u)
                    if lx then
                        tx, tz, unc = lx, lz, 0
                        local vx, _, vz = Spring.GetUnitVelocity(t.u)
                        px, pz = lx + (vx or 0) * C.LOOK_S * 30, lz + (vz or 0) * C.LOOK_S * 30
                    end
                end
                local rr = t.st.rG + pad + unc
                local dNow, dLater = D(x, z, tx, tz), D(x, z, px, pz)
                if dNow < rr or dLater < rr then return t, tx, tz end
                if dLater < dNow - 5 and dNow < rr + C.RUN_PAD then return t, tx, tz end      -- walking at us
            end
        end
    end
    T.ThreatAt = threatAt
    -- (games 49-51: Ticks still died to commanders -- intel refreshes once a second, a commander kills a Tick in a fraction of one) the
    -- enemy units within LIVE_R of the raider right now, with their velocity
    local function liveThreat(x, z, pad)
        for _, e in ipairs(Spring.GetUnitsInCylinder(x, z, C.LIVE_R) or {}) do
            if Spring.GetUnitAllyTeam(e) ~= A.ally then
                local def = Spring.GetUnitDefID(e)
                local st = def and A.model.Stats(def)
                if st and st.dpsG > 0 and not st.air then
                    local ex, _, ez = Spring.GetUnitPosition(e)
                    if ex then
                        local vx, _, vz = Spring.GetUnitVelocity(e)
                        local px, pz = ex + (vx or 0) * C.LOOK_S * 30, ez + (vz or 0) * C.LOOK_S * 30
                        local rr = st.rG + pad
                        local dNow, dLater = D(x, z, ex, ez), D(x, z, px, pz)
                        if dNow < rr or dLater < rr or (dLater < dNow - 5 and dNow < rr + C.RUN_PAD) then return { u = e }, ex, ez end
                    end
                end
            end
        end
    end

    function T.Want()
        local made, lost, kills = A.made.tick or 0, A.lost.tick or 0, A.kills.tick or 0
        if A.Count("tick") >= C.MAX_ALIVE then return false end
        if made < C.MIN_EVAL then return true end
        return kills >= C.TICK_RATIO * lost
    end

    local function raiders()
        local out = {}
        for _, k in ipairs(C.KINDS) do
            for _, u in ipairs(A.List(k)) do
                if not (A.front and A.front.chasing and A.front.chasing[u]) and not Spring.GetUnitTransporter(u) then out[#out + 1] = u end
            end
        end
        return out
    end

    local function release(u)
        local s = T.spot[u]
        if s then T.claim[s] = math.max(0, (T.claim[s] or 1) - 1) end
        T.spot[u], T.tgt[u] = nil, nil
    end

    function T.OwnDestroyed(uid)
        local p = T.pair[uid]
        if p then T.pair[p] = nil end
        T.pair[uid] = nil
        release(uid)
    end

    function T.Fast(f)
        if not A.intel then return end
        for _, u in ipairs(raiders()) do
            local x, z = A.Pos(u)
            if x then
                local t, tx, tz = liveThreat(x, z, C.FLEE_PAD or C.PAD)
                if not t then t, tx, tz = threatAt(x, z, C.FLEE_PAD or C.PAD) end
                if t then
                    local dx, dz = x - tx, z - tz
                    local l = math.max(1, math.sqrt(dx * dx + dz * dz))
                    if C.FLEE_EDGE then
                        local def = type(t.u) == "number" and Spring.GetUnitDefID(t.u)
                        local st = (t.st) or (def and A.model.Stats(def))
                        local edge = ((st and st.rG) or 300) + C.FLEE_EDGE
                        local step = math.max(40, edge - l)
                        A.MoveTo(u, "tflee" .. tostring(t.u) .. ":" .. math.floor(step / 40), x + dx / l * step, z + dz / l * step, 15)
                        T.fleeUntil[u] = f + 15
                    else
                        A.MoveTo(u, "tflee" .. tostring(t.u), x + dx / l * C.FLEE, z + dz / l * C.FLEE, 45)
                        T.fleeUntil[u] = f + 45
                    end
                    local lead = (T.pair[u] and T.pair[u] < u) and T.pair[u] or u
                    T.tgt[lead] = nil
                end
            end
        end
    end

    -- pairs: each raider with its nearest free raider of the same kind within PAIR_R
    local function pairUp(list)
        local kindOf = {}
        for _, u in ipairs(list) do kindOf[u] = A.units[u] and A.units[u].kind end
        for _, u in ipairs(list) do
            local p = T.pair[u]
            if p and (not A.Valid(p) or not kindOf[p]) then T.pair[u] = nil end
        end
        for _, u in ipairs(list) do
            if not T.pair[u] then
                local x, z = A.Pos(u)
                local best, bd
                for _, o in ipairs(list) do
                    if o ~= u and not T.pair[o] and kindOf[o] == kindOf[u] then
                        local ox, oz = A.Pos(o)
                        local d = ox and x and D(x, z, ox, oz)
                        if d and d < C.PAIR_R and (not bd or d < bd) then best, bd = o, d end
                    end
                end
                if best then T.pair[u], T.pair[best] = best, u end
            end
        end
    end

    local function rangeOf(u)
        local st = A.model.Stats(Spring.GetUnitDefID(u))
        return (st and st.rG > 0) and st.rG or 140
    end

    local function spotEmpty(i)
        local s = S.map.mex[i]
        if not Spring.IsPosInLos(s.x, A.Ground(s.x, s.z), s.z, A.ally) then return false end
        for _, r in pairs(A.intel.rec) do
            if r.static and not r.prior and r.x and D(r.x, r.z, s.x, s.z) < C.SPOT_EMPTY then return false end
        end
        return true
    end

    -- the walk-through: orbit points round the target, outside every threat; true = ordered, "drop" = nothing safe
    local function walk(mates, rec, f)
        local any = false
        for k, m in ipairs(mates) do
            if A.Valid(m) and (T.fleeUntil[m] or 0) <= f then
                local mx, mz = A.Pos(m)
                local r = rangeOf(m) * C.WALK_R
                local a0 = math.atan2(mz - rec.z, mx - rec.x)
                local pts
                for _, dir in ipairs(k == 1 and { 1, -1 } or { -1, 1 }) do
                    local p = {}
                    for j = 1, 3 do
                        local a = a0 + dir * j * C.WALK_STEP
                        local px, pz = rec.x + math.cos(a) * r, rec.z + math.sin(a) * r
                        if A.Ground(px, pz) > 0 and not threatAt(px, pz, C.FLEE_PAD or C.PAD) then p[#p + 1] = { px, pz } else break end
                    end
                    if #p > 0 then pts = p; break end
                end
                if pts then
                    any = true
                    local key = "walk" .. rec.u
                    if A.orders[m] ~= key or f - (A.ordersF[m] or 0) >= C.WALK_AGAIN then
                        A.orders[m], A.ordersF[m] = key, f
                        Spring.GiveOrderToUnit(m, CMD_SET_TARGET, { rec.u }, {})
                        for j, p in ipairs(pts) do
                            Spring.GiveOrderToUnit(m, CMD.MOVE, { p[1], A.Ground(p[1], p[2]), p[2] }, j == 1 and {} or { "shift" })
                        end
                    end
                end
            end
        end
        return any or "drop"
    end

    local function nextSpot(x, z, avoid)
        local best, bd, any, ad
        for i, s in ipairs(S.map.mex) do
            if not s.ours and i ~= avoid then
                local d = D(x, z, s.x, s.z)
                local fresh = (T.claim[i] or 0) < C.CLAIM and S.frame >= (T.visited[i] or 0)
                if (fresh and (not bd or d < bd)) or (not fresh and (not ad or d < ad)) then
                    if not threatAt(s.x, s.z, C.PAD) then
                        if fresh then best, bd = i, d else any, ad = i, d end
                    end
                end
            end
        end
        return best or any
    end

    function T.Tick(f)
        if not A.intel then return end            -- (2 Hz: the next target / spot without a long wait)
        local W = (f < C.EARLY_S * 30) and C.W_EARLY or C.W_LATE
        local items = A.intel.Items(W)
        local list = raiders()
        pairUp(list)
        local done = {}
        for _, u in ipairs(list) do
            if not done[u] then
                local p = T.pair[u]
                local lead = (p and p < u) and p or u
                local mates = { lead }
                if p then mates[2] = (lead == u) and p or u end
                done[mates[1]] = true
                if mates[2] then done[mates[2]] = true end
                -- the pair's centre (the members not running)
                local cx, cz, n = 0, 0, 0
                for _, m in ipairs(mates) do
                    if A.Valid(m) and (T.fleeUntil[m] or 0) <= f then local x, z = A.Pos(m); cx, cz, n = cx + x, cz + z, n + 1 end
                end
                if n > 0 then
                    cx, cz = cx / n, cz / n
                    -- the target: sticky, else the nearest exposed one very close, else the best exposed one in reach
                    local cur = T.tgt[lead]
                    local rec = cur and A.intel.rec[cur]
                    T.baseK = T.baseK or {}; T.baseCool = T.baseCool or {}; T.tgtTeam = T.tgtTeam or {}
                    T.baseK[lead] = T.baseK[lead] or {}; T.baseCool[lead] = T.baseCool[lead] or {}
                    if cur and not rec and T.tgtTeam[lead] then
                        -- the target is gone (killed): one more for its base; BASE_KILLS -> on to another base
                        local tm = T.tgtTeam[lead]
                        T.baseK[lead][tm] = (T.baseK[lead][tm] or 0) + 1
                        if T.baseK[lead][tm] >= C.BASE_KILLS then
                            T.baseCool[lead][tm] = f + C.BASE_COOL_S * 30; T.baseK[lead][tm] = 0
                            A.Log(string.format("ticks pair %d done with team %s's base, next base %s", lead, tostring(tm), A.Clock(f)))
                        end
                        T.tgtTeam[lead] = nil
                    end
                    if rec and (threatAt(rec.x, rec.z, C.PAD) or not W[rec.kind]) then rec = nil end
                    if not rec then
                        local near, nd, best, bs
                        for _, it in ipairs(items) do
                            local d = D(cx, cz, it.x, it.z)
                            local itr = A.intel.rec[it.u]
                            if d < C.SEEK_R and A.Ground(it.x, it.z) > 0 and f >= (T.bad[lead .. ":" .. it.u] or 0)
                                and not (itr and itr.team and f < (T.baseCool[lead][itr.team] or 0)) then
                                local sc = it.value / (1 + d / 300) * A.Pull(it.x, it.z, "raid")      -- (WAR: rather where the lanes / strikes keep the enemy busy)
                                if (d < C.STICKY_R and (not nd or d < nd)) or (not bs or sc > bs) then
                                    if not threatAt(it.x, it.z, C.PAD) then
                                        if d < C.STICKY_R and (not nd or d < nd) then near, nd = it, d end
                                        if not bs or sc > bs then best, bs = it, sc end
                                    end
                                end
                            end
                        end
                        local pick = near or best
                        rec = pick and A.intel.rec[pick.u]
                        T.tgt[lead] = pick and pick.u or nil
                        T.tgtTeam[lead] = rec and rec.team or nil
                        if pick then T.tgtF = T.tgtF or {}; T.tgtF[lead] = f end
                    end
                    if rec then
                        A.Post("tick:" .. lead, "ticks", "raid", "go", mates, rec.x, rec.z)
                        -- the flank spots: opposite sides, across the line from the pair to the target, at each raider's own max range
                        local dd = math.max(1, D(cx, cz, rec.x, rec.z))
                        local ux, uz = (cx - rec.x) / dd, (cz - rec.z) / dd
                        local px, pz = -uz, ux
                        -- (game 58: a Tick died 272 from a commander intel knew of: its flank spot, 125 to the side, was in reach) each
                        -- flank spot must be clear too: its own side, else the other side, else the near side; none -> drop the target
                        local dropIt = false
                        local walked = C.WALK and walk(mates, rec, f)
                        if walked == "drop" then dropIt = true end
                        for k, m in ipairs(walked and {} or mates) do
                            if A.Valid(m) and (T.fleeUntil[m] or 0) <= f then
                                local r = rangeOf(m) - C.FLANK_IN
                                -- every direction round the target; the safe ones; the pair takes the two furthest apart, a lone raider the
                                -- one nearest it
                                T.safeCache = T.safeCache or {}
                                local key = rec.u .. ":" .. math.floor(r)
                                local safe = T.safeCache[key]
                                if not safe or safe.f ~= f then
                                    safe = { f = f }
                                    for a = 0, C.FLANK_ANGLES - 1 do
                                        local ang = 2 * math.pi * a / C.FLANK_ANGLES
                                        local ox, oz = rec.x + math.cos(ang) * r, rec.z + math.sin(ang) * r
                                        if not threatAt(ox, oz, C.PAD) then safe[#safe + 1] = { ox, oz, a } end
                                    end
                                    T.safeCache[key] = safe
                                end
                                local sx, sz
                                if #safe > 0 then
                                    local mx, mz = A.Pos(m)
                                    if #mates == 2 then
                                        -- the pair: the two safe spots furthest apart (index 1 / 2 for the two mates)
                                        local bi, bj, bdd = 1, 1, -1
                                        for i = 1, #safe do
                                            for j = i, #safe do
                                                local d2 = D(safe[i][1], safe[i][2], safe[j][1], safe[j][2])
                                                if d2 > bdd then bi, bj, bdd = i, j, d2 end
                                            end
                                        end
                                        local pick = (k == 1) and safe[bi] or safe[bj]
                                        sx, sz = pick[1], pick[2]
                                    else
                                        local bd
                                        for _, o in ipairs(safe) do
                                            local d2 = D(mx, mz, o[1], o[2])
                                            if not bd or d2 < bd then sx, sz, bd = o[1], o[2], d2 end
                                        end
                                    end
                                end
                                if sx then
                                    A.Order(m, "rst" .. rec.u, CMD_SET_TARGET, { rec.u }, {}, C.AGAIN * 3)
                                    A.MoveTo(m, "rmv" .. rec.u .. ":" .. k .. ":" .. math.floor(sx / 40) .. ":" .. math.floor(sz / 40), sx, sz, C.AGAIN)
                                else
                                    dropIt = true
                                end
                            end
                        end
                        if dropIt then
                            T.bad[lead .. ":" .. rec.u] = f + 30 * 30
                            T.tgt[lead] = nil
                        end
                        -- a target the pair has been on for 25 s and is still standing (unreachable / not in sight): skipped for BAD_S
                        if T.tgtF and T.tgtF[lead] and f - T.tgtF[lead] > 25 * 30 then
                            T.bad[lead .. ":" .. rec.u] = f + C.BAD_S * 30
                            T.tgt[lead] = nil
                        end
                    else
                        -- the next enemy mex spot; one in sight and empty is done at once
                        local si = T.spot[lead]
                        local s = si and S.map.mex[si]
                        if s and (D(cx, cz, s.x, s.z) < C.SPOT_DONE or spotEmpty(si)) then T.visited[si] = f + C.SPOT_COOL; s = nil end
                        if s and threatAt(s.x, s.z, C.PAD) then T.visited[si] = f + C.SPOT_COOL / 2; s = nil end
                        if not s then
                            if si then T.claim[si] = math.max(0, (T.claim[si] or 1) - 1) end
                            local i = nextSpot(cx, cz, si)
                            T.spot[lead] = i
                            if i then T.claim[i] = (T.claim[i] or 0) + 1 end
                            s = i and S.map.mex[i]
                        end
                        if s then
                            for k, m in ipairs(mates) do
                                if A.Valid(m) and (T.fleeUntil[m] or 0) <= f then
                                    local off = (k == 1) and 50 or -50
                                    A.MoveTo(m, "tspot" .. tostring(T.spot[lead]) .. ":" .. k, s.x + off, s.z - off, C.AGAIN * 2)
                                end
                            end
                        else
                            local pS = A.intel.Stalest(cx, cz, nil, true)
                            if pS then for _, m in ipairs(mates) do if A.Valid(m) then A.MoveTo(m, "tlook" .. pS.key, pS.x, pS.z, C.AGAIN * 2) end end end
                        end
                    end
                end
            end
        end
    end

    return T
end

return M
