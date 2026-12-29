-- bar_framework/spots/army/duel_groups.lua  (2026-12-15, DUEL_v2: who does what in a normal-map 1v1 army; 2 Hz)
-- The replay study, part 2 (knowledge/bar_play/unit_control.md):
--   * groups: "1v1 armies are split into 3-4 groups from 5:00": a MAIN army (~half), a RAID group, and a HOME group of ~1/3 kept between
--     the base and the forward mexes all game ("raids that get deep are one-sided": 63-71% won by the attacker);
--   * "a local edge under 2x is a coin flip; over 2x wins big": local force = our army + LLTs within FORCE_R / the enemy's army + towers
--     there.  >= COMMIT: engage; EDGE_LOW..COMMIT: engage only with an edge (our half, our tower, our eco next to it), else hold; < LEAVE:
--     leave (back toward home);
--   * "the army is driven with MOVE, not FIGHT" (96% of orders): every order here is a MOVE; units fire at what they pass (memory:
--     no ATTACK for ground units).  Moves are line drags across the direction of travel (~40 elmos per unit);
--   * raids go where the towers are not (units in tower range live half as long) and kill mexes / cons; Rascals scout the stalest enemy
--     spots and pick off what is unguarded;
--   * answer a raid at 1.5-2x its value (the home group, the main army helping when it is deep).
-- In contact, spots/army/duel_micro.lua keeps each unit at its spacing (6 Hz) and the groups leave those units alone (micro.ctl).
-- Publishes S.frontProg (the main army's hold point, for the eco's "no expansion into the dark"), S.safePoints (where cons run to),
-- G.groups (main / home / raid: units, centroid, value, state, ratio).  Rows: [ARMY] groups ... (G.RowPart in the [DUEL] row).
local M = {}

M.CFG = {
    KINDS        = { incisor = true, pounder = true, wolverine = true, brute = true },
    SCOUT        = { rascal = true },
    HOME_FROM    = 5 * 60, HOME_FRAC = 0.33, HOME_PROG = 0.14,
    HOME_PREFER  = { pounder = 2, wolverine = 1 },          -- the home group takes these first (a riot tank holds a raid)
    RAID_FROM    = 6 * 60, RAID_N = 5, RAID_MIN_ARMY = 1500, RAID_KIND = "incisor", RAID_COOL = 60,
    FRONT_PROG   = 0.33, FRONT_MAX = 0.50, FRONT_AHEAD = 250,
    FORCE_R      = 900,
    COMMIT       = 2.0, EDGE_LOW = 0.8, LEAVE = 0.5,
    ENGAGE_R     = 1800,      -- the main army looks for enemy groups this close to it
    ATTACK_RATIO = 1.6,       -- push on enemy eco when the main army is worth this x the enemy army seen ...
    ATTACK_MIN   = { { 0, 1e9 }, { 5, 1500 }, { 8, 2500 }, { 12, 4000 }, { 18, 7000 } },   -- ... and at least this
    TARGET_W     = { mex = 3, bp = 2.5, energy = 1.2, lab = 2, def = 0.3 },
    INTRUDER_PROG = 0.5,      -- an armed enemy this little of the way across (from us) is an intruder
    ANSWER_K     = 1.5,       -- the home group answers an intruder group alone when worth this x it
    DEEP_PROG    = 0.3,       -- an intruder this deep calls the main army too
    RECENT_S     = 20,        -- mobile records fresher than this count as "there"
    ORDER_AGAIN  = 45,        -- a group move is re-sent at most this often (frames)
    SPACING      = 42, MAX_ROW = 14,
    REGROUP_R    = 700, REGROUP_FRAC = 0.35, LEG = 450,
    CORE_R       = 1500,      -- the group's centre is that of its core (units this close to the plain centre): reinforcements walking
                              -- in from the labs do not drag it back or hold the group in legs (DUEL_v1 BARb g6; eco_sim 2026-12-15)
    SCOUT_FLEE_PAD = 140, SCOUT_HIT_R = 900,
    TOWER_PAD    = 140,       -- a raid target inside an enemy tower's reach + this is skipped
    RETARGET_S   = 6,
    ROW_EVERY    = 1800,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function D2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end
local function curve(c, x)
    if x <= c[1][1] then return c[1][2] end
    for i = 2, #c do
        if x <= c[i][1] then local a, b = c[i - 1], c[i]; return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) end
    end
    return c[#c][2]
end

function M.New(A)
    local C, S = M.CFG, A.S
    local G = { role = {}, groups = {}, lastRow = -1e9, raidCoolF = -1e9, scoutGoal = {}, stats = { engage = 0, retreat = 0, push = 0 } }
    local MD = A.model

    local function clampMap(x, z) return math.max(40, math.min(S.map.W - 40, x)), math.max(40, math.min(S.map.Z - 40, z)) end
    local function axis()
        local ux, uz = S.map.ex - S.base.x, S.map.ez - S.base.z
        local l = math.max(1, math.sqrt(ux * ux + uz * uz))
        return ux / l, uz / l, l
    end
    local function along(p)                      -- the point p of the way across the start line
        local ux, uz, l = axis()
        return S.base.x + ux * l * p, S.base.z + uz * l * p
    end

    -- enemy armed records that are "there" (statics always, mobiles seen in the last RECENT_S s), commanders counted at 1000
    local function enemyArmed(f)
        local out, f0 = {}, f - C.RECENT_S * 30
        for _, r in pairs(A.intel.rec) do
            if r.armed and not r.prior and r.kind ~= "air" and (r.static or r.f >= f0) then
                out[#out + 1] = { r = r, x = r.x, z = r.z, v = (r.kind == "com") and 1000 or (r.value or 0), static = r.static }
            end
        end
        return out
    end
    local function enemyNear(list, x, z, R)
        local v, sv, R2 = 0, 0, R * R
        for _, e in ipairs(list) do
            if D2(e.x, e.z, x, z) <= R2 then v = v + e.v; if e.static then sv = sv + e.v end end
        end
        return v, sv
    end
    local function ourNear(pos, x, z, R)
        local v, R2 = 0, R * R
        for _, p in ipairs(pos) do if D2(p.x, p.z, x, z) <= R2 then v = v + p.v end end
        for u, i in pairs(S.units) do
            if i.cls == "other" and i.built and D2(i.x, i.z, x, z) <= R2 then
                local st = MD.Stats(i.def)
                if st and st.dpsG > 0 and st.static then v = v + (st.cost or 0) end
            end
        end
        return v
    end

    -- line slots across the direction of travel: unit i of n gets an offset from the goal
    local function slots(units, gx, gz, fromX, fromZ)
        local dx, dz = gx - fromX, gz - fromZ
        local l = math.sqrt(dx * dx + dz * dz)
        if l < 1 then dx, dz, l = 1, 0, 1 end
        dx, dz = dx / l, dz / l
        local px, pz = -dz, dx
        local n = #units
        local rows = math.max(1, math.ceil(n / C.MAX_ROW))
        local perRow = math.ceil(n / rows)
        -- keep units on their side of the line (sorted by their own perpendicular coordinate)
        local srt = {}
        for _, p in ipairs(units) do srt[#srt + 1] = { p = p, k = (p.x - fromX) * px + (p.z - fromZ) * pz } end
        table.sort(srt, function(a, b) return a.k < b.k end)
        local out = {}
        for i, s in ipairs(srt) do
            local row = math.floor((i - 1) / perRow)
            local col = (i - 1) % perRow
            local off = (col - (perRow - 1) / 2) * C.SPACING
            local x, z = clampMap(gx + px * off - dx * row * C.SPACING, gz + pz * off - dz * row * C.SPACING)
            out[#out + 1] = { u = s.p.u, x = x, z = z }
        end
        return out
    end

    local function moveGroup(g, gx, gz, tag, f)
        if not gx or #g.units == 0 then return end
        local free = {}
        local micro = A.duel_micro
        for _, p in ipairs(g.units) do
            if not (micro and micro.ctl[p.u] and micro.ctl[p.u] > f) then free[#free + 1] = p end
        end
        if #free == 0 then return end
        -- spread out while travelling: walk a leg toward the goal from the centroid, so the group arrives together
        local far = 0
        for _, p in ipairs(free) do
            if (not g.core or g.core[p.u]) and D2(p.x, p.z, g.cx, g.cz) > C.REGROUP_R * C.REGROUP_R then far = far + p.v end
        end
        local tx, tz = gx, gz
        if far > C.REGROUP_FRAC * (g.coreV or g.value) and D(g.cx, g.cz, gx, gz) > C.LEG then
            local d = D(g.cx, g.cz, gx, gz)
            tx, tz = g.cx + (gx - g.cx) / d * C.LEG, g.cz + (gz - g.cz) / d * C.LEG
            tag = tag .. ":leg"
        end
        local key = string.format("%s:%d:%d", tag, math.floor(tx / 150), math.floor(tz / 150))
        for _, s in ipairs(slots(free, tx, tz, g.cx, g.cz)) do
            A.MoveTo(s.u, key, s.x, s.z, C.ORDER_AGAIN)
        end
    end

    local function centroid(g)
        local sx, sz, v = 0, 0, 0
        for _, p in ipairs(g.units) do sx, sz, v = sx + p.x * p.v, sz + p.z * p.v, v + p.v end
        if v > 0 then g.cx, g.cz = sx / v, sz / v else g.cx, g.cz = S.base.x, S.base.z end
        g.value = v
        -- the core: the densest part (round the unit with the most value near it), so a stream of reinforcements does not count
        if #g.units > 3 then
            local best, bv
            for i = 1, #g.units, math.max(1, math.floor(#g.units / 12)) do
                local p = g.units[i]
                local cv = 0
                for _, q in ipairs(g.units) do if D2(p.x, p.z, q.x, q.z) <= C.CORE_R * C.CORE_R then cv = cv + q.v end end
                if not bv or cv > bv then best, bv = p, cv end
            end
            local cx2, cz2, cv2 = 0, 0, 0
            g.core = {}
            for _, q in ipairs(g.units) do
                if D2(best.x, best.z, q.x, q.z) <= C.CORE_R * C.CORE_R then
                    cx2, cz2, cv2 = cx2 + q.x * q.v, cz2 + q.z * q.v, cv2 + q.v
                    g.core[q.u] = true
                end
            end
            if cv2 > 0 then g.cx, g.cz, g.coreV = cx2 / cv2, cz2 / cv2, cv2 end
        end
    end

    -- the best enemy target worth hitting: value x W / distance, outside tower reach, without more mobile army near it than `maxDef`
    local function bestTarget(x, z, armed, maxDef, kinds)
        local best, bs
        for _, it in ipairs(A.intel.Items(kinds or C.TARGET_W)) do
            do
                local towered = false
                for _, r in ipairs(A.intel.GroundThreats(it.x, it.z, C.TOWER_PAD)) do
                    if r.static and not r.prior then towered = true; break end
                end
                if not towered then
                    local dv = enemyNear(armed, it.x, it.z, 800)
                    if dv <= maxDef then
                        local sc = it.value / (1 + D(x, z, it.x, it.z) / 2000)
                        if not bs or sc > bs then best, bs = it, sc end
                    end
                end
            end
        end
        return best
    end

    -- the main army's hold point: beside our most forward mex (to FRONT_MAX), FRONT_AHEAD further, at least FRONT_PROG across
    local function holdPoint()
        local fx, fz, fp
        for _, s in ipairs(S.map.mex) do
            if (s.state == "t1" or s.state == "t2") and s.uid and S.units[s.uid] then
                local p = S.Prog(s.x, s.z)
                if p <= C.FRONT_MAX and (not fp or p > fp) then fx, fz, fp = s.x, s.z, p end
            end
        end
        local ux, uz = axis()
        if not fx or fp < C.FRONT_PROG then
            local x, z = along(C.FRONT_PROG)
            if fx then x, z = (x + fx) / 2, (z + fz) / 2 end
            return x, z
        end
        return clampMap(fx + ux * C.FRONT_AHEAD, fz + uz * C.FRONT_AHEAD)
    end

    local function scoutTick(u, x, z, armed, f)
        -- run from anything armed that reaches us
        local th = A.intel.GroundThreats(x, z, C.SCOUT_FLEE_PAD)
        for _, r in ipairs(th) do
            if not r.prior then
                local d = math.max(1, D(x, z, r.x, r.z))
                local tx, tz = clampMap(x + (x - r.x) / d * 600, z + (z - r.z) / d * 600)
                A.MoveTo(u, "sflee", tx, tz, 20)
                G.scoutGoal[u] = nil
                return
            end
        end
        -- an unguarded con / mex / energy close by: drive onto it (it fires on the way)
        local tgt = bestTarget(x, z, armed, 0, { bp = 3, mex = 2, energy = 1 })
        if tgt and D(x, z, tgt.x, tgt.z) < C.SCOUT_HIT_R then
            A.MoveTo(u, "shit:" .. tostring(tgt.u), tgt.x, tgt.z, 30)
            return
        end
        -- else the stalest enemy area
        local gl = G.scoutGoal[u]
        if not gl or D(x, z, gl.x, gl.z) < 250 or f - gl.f > 60 * 30 then
            local avoid = {}
            for v, o in pairs(G.scoutGoal) do if v ~= u and o.key then avoid[o.key] = true end end
            local st = A.intel.Stalest(x, z, avoid, true)
            if st then gl = { x = st.x, z = st.z, key = st.key, f = f }; G.scoutGoal[u] = gl end
        end
        if gl then A.MoveTo(u, "sgo:" .. tostring(gl.key), gl.x, gl.z, 90) end
    end

    function G.Tick(f)
        local t = (f - (S.startF or 0)) / 30
        local armed = enemyArmed(f)
        -- our units and their roles
        local mine, total, pos = {}, 0, {}
        for u, info in pairs(A.units) do
            if C.KINDS[info.kind] or C.SCOUT[info.kind] then
                local x, z = A.Pos(u)
                if x then
                    local p = { u = u, x = x, z = z, v = A.Value(info.def), kind = info.kind, def = info.def }
                    mine[#mine + 1] = p
                    pos[#pos + 1] = p
                    if C.KINDS[info.kind] then total = total + p.v end
                    if not G.role[u] then G.role[u] = C.SCOUT[info.kind] and "scout" or "main" end
                end
            end
        end
        table.sort(mine, function(a, b) return a.u < b.u end)
        local byRole = { main = {}, home = {}, raid = {}, scout = {} }
        local vRole = { main = 0, home = 0, raid = 0 }
        for _, p in ipairs(mine) do
            local r = G.role[p.u]
            byRole[r][#byRole[r] + 1] = p
            if vRole[r] then vRole[r] = vRole[r] + p.v end
        end
        -- home quota
        local hx, hz = along(C.HOME_PROG)
        if t >= C.HOME_FROM then
            local want = C.HOME_FRAC * total
            if vRole.home < 0.85 * want then
                local c = {}
                for _, p in ipairs(byRole.main) do c[#c + 1] = { p = p, s = (C.HOME_PREFER[p.kind] or 0) * 10000 - D(p.x, p.z, hx, hz) } end
                table.sort(c, function(a, b) return a.s > b.s end)
                for _, e in ipairs(c) do
                    if vRole.home >= want then break end
                    G.role[e.p.u] = "home"; vRole.home = vRole.home + e.p.v; vRole.main = vRole.main - e.p.v
                end
            elseif vRole.home > 1.3 * want then
                for _, p in ipairs(byRole.home) do
                    if vRole.home <= want then break end
                    G.role[p.u] = "main"; vRole.home = vRole.home - p.v; vRole.main = vRole.main + p.v
                end
            end
        end
        -- raid group
        local nRaid = #byRole.raid
        if nRaid > 0 and nRaid < 2 then
            for _, p in ipairs(byRole.raid) do G.role[p.u] = "main" end
            G.raidCoolF = f + C.RAID_COOL * 30
        elseif t >= C.RAID_FROM and total >= C.RAID_MIN_ARMY and nRaid < C.RAID_N and f >= G.raidCoolF and nRaid == 0 then
            local c = {}
            for _, p in ipairs(byRole.main) do if p.kind == C.RAID_KIND then c[#c + 1] = p end end
            if #c >= C.RAID_N then
                local fx, fz = holdPoint()
                table.sort(c, function(a, b) return D2(a.x, a.z, fx, fz) < D2(b.x, b.z, fx, fz) end)
                for i = 1, C.RAID_N do G.role[c[i].u] = "raid" end
                G.raidTarget = nil
            end
        end
        -- rebuild the groups after the role changes
        local groups = { main = { units = {} }, home = { units = {} }, raid = { units = {} } }
        for _, p in ipairs(mine) do
            local r = G.role[p.u]
            if groups[r] then local l = groups[r].units; l[#l + 1] = p end
        end
        for name, g in pairs(groups) do g.name = name; centroid(g); g.state = "idle"; g.ratio = 1 end
        G.groups = groups

        -- scouts
        for _, p in ipairs(mine) do if G.role[p.u] == "scout" then scoutTick(p.u, p.x, p.z, armed, f) end end

        -- HOME: intruders on our side
        local intr, iv, ix, iz = nil, 0, 0, 0
        do
            local best, bs
            for _, e in ipairs(armed) do
                if not e.static and S.Prog(e.x, e.z) < C.INTRUDER_PROG then
                    local v = enemyNear(armed, e.x, e.z, 600)
                    local sc = v * (1.2 - S.Prog(e.x, e.z))
                    if not bs or sc > bs then best, bs = e, sc end
                end
            end
            if best then intr, iv = best, enemyNear(armed, best.x, best.z, 700); ix, iz = best.x, best.z end
        end
        local home = groups.home
        if #home.units > 0 then
            if intr then
                local ours = ourNear(home.units, ix, iz, C.FORCE_R + 600)
                home.ratio = ours / math.max(1, iv)
                if home.ratio >= C.ANSWER_K or (home.ratio >= C.EDGE_LOW and S.Prog(ix, iz) < 0.3) then
                    home.state = "engage"; moveGroup(home, ix, iz, "home:eng", f)
                else
                    home.state = "hold"; moveGroup(home, hx, hz, "home:hold", f)
                end
            else
                home.state = "hold"; moveGroup(home, hx, hz, "home:hold", f)
            end
        end
        S.homeCall = (intr and S.Prog(ix, iz) < C.DEEP_PROG and (home.ratio or 0) < C.ANSWER_K) and { x = ix, z = iz, v = iv } or nil

        -- MAIN
        local main = groups.main
        local fx, fz = holdPoint()
        if #main.units > 0 then
            -- the nearest enemy group to the main army
            local ne, nd
            for _, e in ipairs(armed) do
                local d = D(e.x, e.z, main.cx, main.cz)
                if d < C.ENGAGE_R and (not nd or d < nd) then ne, nd = e, d end
            end
            if S.homeCall and not ne then
                main.state = "defend"; moveGroup(main, S.homeCall.x, S.homeCall.z, "main:def", f)
            elseif ne then
                local ev = enemyNear(armed, ne.x, ne.z, C.FORCE_R)
                local ov = ourNear(main.units, ne.x, ne.z, C.FORCE_R + 400)
                main.ratio = ov / math.max(1, ev)
                local edge = S.Prog(ne.x, ne.z) < 0.5          -- our half, or (below) our eco next to it
                if not edge then
                    for _, s in ipairs(S.map.mex) do
                        if (s.state == "t1" or s.state == "t2") and D2(s.x, s.z, ne.x, ne.z) < 900 * 900 then edge = true; break end
                    end
                end
                if main.ratio >= C.COMMIT or (main.ratio >= C.EDGE_LOW and edge) then
                    main.state = "engage"; G.stats.engage = G.stats.engage + 1
                    moveGroup(main, ne.x, ne.z, "main:eng", f)
                elseif main.ratio < C.LEAVE then
                    main.state = "retreat"; G.stats.retreat = G.stats.retreat + 1
                    local d = math.max(1, D(main.cx, main.cz, ne.x, ne.z))
                    local bx, bz = main.cx + (main.cx - ne.x) / d * 700, main.cz + (main.cz - ne.z) / d * 700
                    if S.Prog(bx, bz) < S.Prog(hx, hz) then bx, bz = hx, hz end
                    moveGroup(main, bx, bz, "main:ret", f)
                else
                    main.state = "hold"; moveGroup(main, fx, fz, "main:hold", f)
                end
            else
                local P = A.duel_prod
                local enemyV = P and P.enemyV or 0
                local tgt = nil
                local strong = main.value >= C.ATTACK_RATIO * enemyV and main.value >= curve(C.ATTACK_MIN, t / 60)
                if strong then
                    tgt = G.pushTarget
                    if not tgt or f - (G.pushF or 0) > C.RETARGET_S * 30 or not A.intel.rec[tgt.u] then
                        tgt = bestTarget(main.cx, main.cz, armed, 0.5 * main.value)
                        G.pushTarget, G.pushF = tgt, f
                    end
                end
                if tgt then
                    main.state = "push"; G.stats.push = G.stats.push + 1
                    moveGroup(main, tgt.x, tgt.z, "main:push", f)
                elseif strong then
                    -- strong and nothing known to hit: go and look (the stalest enemy mex group), never just stand
                    local pr = G.probe
                    if not pr or f - pr.f > 45 * 30 or D(main.cx, main.cz, pr.x, pr.z) < 400 then
                        local st = A.intel.Stalest(main.cx, main.cz, nil, false)
                        pr = st and { x = st.x, z = st.z, f = f } or nil
                        G.probe = pr
                    end
                    if pr then
                        main.state = "probe"; G.stats.probe = (G.stats.probe or 0) + 1
                        moveGroup(main, pr.x, pr.z, "main:probe", f)
                    else
                        main.state = "hold"; moveGroup(main, fx, fz, "main:hold", f)
                    end
                else
                    main.state = "hold"; moveGroup(main, fx, fz, "main:hold", f)
                end
            end
        end
        S.frontProg = S.Prog(fx, fz)
        S.safePoints = {}
        if #main.units > 0 and main.state ~= "retreat" then S.safePoints[#S.safePoints + 1] = { x = main.cx, z = main.cz } end
        S.safePoints[#S.safePoints + 1] = { x = hx, z = hz }

        -- RAID
        local raid = groups.raid
        if #raid.units > 0 then
            local rv = ourNear(raid.units, raid.cx, raid.cz, C.FORCE_R)
            local ev = enemyNear(armed, raid.cx, raid.cz, C.FORCE_R)
            raid.ratio = rv / math.max(1, ev)
            if ev > 0 and raid.ratio < C.LEAVE then
                raid.state = "retreat"
                for _, p in ipairs(raid.units) do G.role[p.u] = "main" end
                G.raidCoolF = f + C.RAID_COOL * 30
                moveGroup(raid, fx, fz, "raid:ret", f)
            else
                local tgt = G.raidTarget
                if not tgt or f - (G.raidF or 0) > C.RETARGET_S * 30 or not A.intel.rec[tgt.u] then
                    tgt = bestTarget(raid.cx, raid.cz, armed, 0.5 * raid.value, { mex = 3, bp = 3, energy = 1 })
                    G.raidTarget, G.raidF = tgt, f
                end
                if tgt then
                    raid.state = "raid"; moveGroup(raid, tgt.x, tgt.z, "raid:go", f)
                else
                    local st = A.intel.Stalest(raid.cx, raid.cz, nil, false)
                    if st then raid.state = "look"; moveGroup(raid, st.x, st.z, "raid:look", f) end
                end
            end
        end

        if f - G.lastRow >= C.ROW_EVERY then
            G.lastRow = f
            A.Log("groups " .. A.Clock(f) .. " " .. G.RowPart())
        end
    end

    function G.RowPart()
        local p = {}
        for _, n in ipairs({ "main", "home", "raid" }) do
            local g = G.groups[n]
            if g then p[#p + 1] = string.format("%s %d v%.0f %s r%.2f p%.2f", n, #g.units, g.value or 0, g.state or "-", g.ratio or 0,
                g.cx and S.Prog(g.cx, g.cz) or 0) end
        end
        p[#p + 1] = string.format("eng %d ret %d push %d probe %d", G.stats.engage, G.stats.retreat, G.stats.push, G.stats.probe or 0)
        return table.concat(p, " | ")
    end

    function G.OwnDestroyed(uid) G.role[uid] = nil; G.scoutGoal[uid] = nil end

    return G
end

return M
