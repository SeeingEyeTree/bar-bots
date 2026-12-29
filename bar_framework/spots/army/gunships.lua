-- bar_framework/spots/army/gunships.lua  (2026-12-11, BANSHEE_DROP: Banshee and Roughneck strikes)
-- User: "The banshes try and kill any energy prodcution they can find, or bp mexs" ... "Com drop into t2 gunships that kill energy".
-- Every second the free gunships of a kind (Banshees = "gunship", Roughnecks = "gunship2") look at clusters of known enemy targets (value x
-- W[kind], energy first), and for the best CANDS the strike model (model.lua) finds the smallest squad n whose expected losses and value
-- pass (Accept).  A squad gathers at a stage point out of reach, then attacks its list in order (fast-killable threats first), ATTACK when
-- the target is in sight, MOVE to its last spot when not (never FIGHT: it stops for anything on the way).  When the list is done it plans
-- again from where it is; it aborts when it has taken ABORT_K x the predicted damage.
-- Fast tick (6 Hz): each gunship's incoming dps (measured from its hp, and predicted from the threats around it): a unit that would not
-- survive T_BAIL more seconds, or under REPAIR_FRAC, flies home to the air plant (the AIR group repairs it) until REPAIRED.
-- Rows: "[ARMY] strike <id> <kind> n pred_dmg pred_loss value cost -> ..." and "[ARMY] strike_end <id> taken lost killV why".
local M = {}

M.CFG = {
    W = {
        gunship  = { energy = 3, bp = 2, lab = 1.2, mex = 1.2, def = 0.4, bld = 0.3, unitu = 0.5 },
        -- the first EARLY_S (user: "try and kill winds don't bother with mexs since at the start there is plenty of metal and not enough e")
        gunship_early = { energy = 5, bp = 1.0, lab = 0.2, mex = 0.2, def = 0.2, bld = 0.1, unitu = 0.5 },
        gunship2 = { energy = 3, bp = 2.5, lab = 2, mex = 1, def = 0.6, bld = 0.3, com = 0.4, unitu = 0.5 },
    },
    CLUSTER_R  = 400,
    CANDS      = 12,
    DIST_SCALE = 5000,
    N_MIN      = { gunship = 2, gunship2 = 2 },   -- (user 2026-12-12: "only wait for the second one and just have the new ones join a group as
                                                  -- they are attacking ... Flying back and forth to wait for new banshes is a terrible waste")
    JOIN       = { gunship = true, gunship2 = true }, -- a free gunship joins the nearest squad that is attacking (up to JOIN_MAX)
    JOIN_MAX   = 10,
    EARLY_S    = 240,
    HUNT_GROUP = { gunship = true },              -- the free ones hunt as ONE group (one spot for all), not in pairs
    LOSS_CAP   = { gunship = 1.0, gunship2 = 0.6 }, -- a strike may expect to lose this many units ...
    VALUE_BAR  = { gunship = 1.0, gunship2 = 1.5 }, -- ... and must be worth this x its cost (model.lua's 0.5 / 2.0 left them waiting)
    N_MAX      = 8,
    ITEMS_MAX  = 10,
    -- (user 2026-12-12: "The banshes are getting tripped up on commanders too much. Just try ignoring them and just queueing up attack commands
    -- all energy buildings. They are spending most of their time dodging nothing rather than just killing things and moving on" / "give it at
    -- least two orders deep so it always has something to do instantly")
    -- (user 2026-12-12: "They are useless if they are not killing things ... better to kill something and die then be alive and do nothing.
    -- You are mesureing and optmizing for the wrong thing. Get as many wind and solar kills as early as you can not as many basnshes alive")
    -- SPEND: no loss / value gate on a strike (the best value per second, losses not counted), no abort, no bail, no retreat, the hunt
    -- ignores commanders. A commander is never a Banshee target (arena 2026-12-12: 8 kill one in ~16 s, its death blast kills all 8).
    SPEND      = { gunship = true },
    -- (game 81, playback: Banshees parked over winds beside BARb commanders, laser 100 hp/s then a D-gun for 10.9k; 10 lost for 9 energy kills
    -- by 3:00) user: "either want to try and find things that are not in range of a commander or just commit to trying to kill a commander.
    -- Dancing around a commander loses a lot of time".  SPEND kinds never pick a target / hunt spot within a commander's reach (max of its air
    -- range and D-gun range + COM_AVOID_PAD) of where it was seen in the last COM_FRESH_S; a squad's next target is chosen the same way (no
    -- dodging while on a target)
    COM_FRESH_S = 20,
    COM_AVOID_PAD = 120,
    -- (2026-12-12, the user's first 1:05 + the D-gun drill tests/engine/dgun_test.py) OFF for Banshees again: the user killed team 7's 3 winds
    -- right over its commander; the laser is ~37 hp/s and a D-gun needs 500 energy the enemy rarely has early (team 7: 4 shots in 15 s).  In
    -- the drill hover-ATTACK killed the winds fastest and moving did not dodge (the shot leads).  So: straight on the winds
    COM_AVOID  = { gunship = false },
    -- hurt Banshees (user: "Just try and find things for it to do where it does not trade hp ... You can't every fully pull back"): under
    -- HURT_FRAC a Banshee leaves its squad and takes only EXPOSED targets (no air weapon, commanders included, within EXPOSED_PAD of reach)
    HURT_FRAC  = 0.35,
    EXPOSED_PAD = 100,
    -- dedicated AA (static or mobile, seen in the last AA_FRESH_S) covering a target: skipped while the free Banshees are fewer than AA_OK_N
    AA_OK_N    = 6,
    AA_FRESH_S = 30,
    AA_PAD     = 60,
    -- a Banshee still in the factory gets a MOVE to the nearest attacking squad (the user ordered unfinished Banshees at 0:33: no wait)
    ORDER_UNBUILT = true,
    -- (game 85: strike 1 sat on one base from 0:40 to 2:52; every new Banshee joined it and died to that base's commander, 10 lost for 8 kills.
    -- The user killed team 7's 3 winds and left: no one commander gets many D-gun shots, and each costs it 500 energy) after BASE_KILLS kills in
    -- one enemy team's base, a squad leaves it (that base skipped by SPEND squads for BASE_COOL_S)
    BASE_KILLS = { gunship = 3 },
    BASE_COOL_S = 60,
    IGNORE_COMS = { gunship = true },   -- commanders are not in a Banshee strike's threats (no D-gun / laser cost, no aborts, no dodges)
    QUEUE_N    = 6,                     -- a squad's ATTACK orders queued at once (the current target + the next ones)
    CHAIN_LEFT = 1,                     -- with this many targets left, the next cluster within 2500 is appended to the list
    STAGE_BACK = 400,      -- the stage point: this far back from the attack point (toward the squad) when dedicated AA covers it (was 900, any
                           -- threat: flying out and back)
    GATHER_R   = 450,
    GATHER_S   = 6,
    ABORT_K    = 1.6,
    ABORT_MIN  = 0.5,      -- (2026-12-12: 0.3 -> 0.5, kill things and move on) ... plus this share of the squad's hp (game 1: a flat 250 aborted every Roughneck strike)
    RETREAT_S  = 3,        -- a bailed unit still over RETREAT_HP waits this long at the rally, then is free again
    RETREAT_HP = 0.7,
    REPAIR_FRAC = 0.4,
    REPAIRED   = 0.95,
    RALLY_FRAC = 0.45,     -- retreating gunships wait this share of the way from our base toward the enemy (if no air threat covers it)
    HUNT       = true,     -- free gunships with no strike that passes fly over the enemy's mex spots (out of fresh commanders' reach): the
                           -- strike planner picks up what they find the next second (the replay: Banshees moving 85-98% of the time)
    HUNT_PAIR  = 2,        -- gunships per hunted spot
    HUNT_COOL  = 45 * 30,  -- a hunted spot is skipped this long after a visit
    FRESH_S    = 10,
    HUNT_PAD   = 100,      -- a hunted spot is unsafe inside a commander's D-gun / an AA's air range + this
    PATH_PAD   = 40,
    DODGE_PAD  = 40,
    SIDESTEP_EDGE = 90,
    SIDESTEP_S = 1.5,       -- (dodge inside the D-gun's range + this; the laser is taken, the bail rule watches hp)
    COM_PATH_S = 90,       -- commanders seen this recently block a strike / hunt path (only with PATH_CHECK)
    PATH_CHECK = false,
    ANGLES     = 1,        -- (8 = least-fire side: games 63-70 kills by 3:00 fell to ~1k from ~2k, longer flights round targets) a strike's attack point: the direction round the target with the least air fire on it (ties: nearest the squad)
    N_FREE_MIN = 2,
    SMALL_COM_R = 700,     -- fewer than N_MIN_SAFE Banshees never strike within this of a commander record
    N_MIN_SAFE = 4,        -- Banshees: fewer than N_MIN may strike, from this many, a target no known weapon covers
    STUCK_S    = 25,       -- a strike target still standing after this long is dropped (and skipped for BLOCK_S)
    BLOCK_S    = 30,       -- a cluster a strike aborted on (a commander on the way) is skipped this long      -- a gunship dodges a fresh commander inside its air range + this (or the D-gun's range + DGUN_PAD)      -- a strike or hunt is only flown when the straight path to it stays this far outside every known commander's air
    PATH_STEP  = 200,      -- range (game 7: dodge, re-sent through the same commander 3 s later, closer each time -- 13 Banshees lost by 5:00,
                           -- none in a strike)
    PROBE_MIN  = 3,        -- with nothing known, a pool this big looks at the stalest enemy mex group ...
    PROBE_SHORT = 550,     -- ... stopping this far short (a commander's laser reaches ~300)
    DPS_TAU    = 1.0,      -- s: measured incoming dps smoothing
    SQUAD_T0   = 8,        -- s added to every strike's time (gathering, turning)
    N_PENALTY  = 0.04,     -- a bigger squad ties up more units: score / (1 + n x this)
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S, MD = M.CFG, A.S, A.model
    local G = { squads = {}, nextId = 1, inSq = {}, home = {}, hpLast = {}, dps = {}, targeted = {}, rally = nil, blocked = {}, sidestep = {}, baseCool = {} }

    local function rally()
        local bx, bz = S.base.x, S.base.z
        local rx, rz = bx + (S.map.ex - bx) * C.RALLY_FRAC, bz + (S.map.ez - bz) * C.RALLY_FRAC
        if A.intel and #A.intel.AirThreats(rx, rz, 200) > 0 then
            local lab = A.labs and A.labs.air
            if lab and A.Valid(lab) then return A.Pos(lab) end
            return bx, bz
        end
        return rx, rz
    end

    local function centre(units)
        local x, z, n = 0, 0, 0
        for _, u in ipairs(units) do local ux, uz = A.Pos(u); if ux then x, z, n = x + ux, z + uz, n + 1 end end
        if n == 0 then return nil end
        return x / n, z / n
    end

    local function hpOf(u) local _, hp = A.HpFrac(u); return math.max(0, hp) end

    -- a real commander seen in the last COM_FRESH_S reaches (x, z) (its air range or D-gun + COM_AVOID_PAD)
    local function comReach(x, z, kind)
        if kind and not C.COM_AVOID[kind] then return false end
        for _, r in pairs(A.intel.coms) do
            if not r.prior and r.x and S.frame - (r.f or 0) <= C.COM_FRESH_S * 30 then
                local st = r.st
                local reach = math.max(st and st.rA or 300, st and st.dgun and st.dgun.range or 250) + C.COM_AVOID_PAD
                if D(x, z, r.x, r.z) < reach then return true end
            end
        end
        return false
    end
    G.ComReach = comReach

    -- dedicated AA (cls "aa": static or mobile) seen recently whose air range + AA_PAD covers (x, z)
    local function aaCovered(x, z)
        for _, t in ipairs(A.intel.AirThreats(x, z, C.AA_PAD)) do
            if not t.prior and t.st and (t.st.cls == "aa" or (t.static and t.st.dpsA > 20)) and S.frame - (t.f or 0) <= C.AA_FRESH_S * 30 then return true end
        end
        return false
    end
    -- nothing that hits air (commanders, LLTs, AA, armed units) reaches (x, z) + EXPOSED_PAD
    local function exposed(x, z)
        for _, t in ipairs(A.intel.AirThreats(x, z, C.EXPOSED_PAD)) do
            if not t.prior and S.frame - (t.f or 0) <= C.COM_FRESH_S * 30 then return false end
        end
        return true
    end

    -- the straight flight (x0, z0) -> (x1, z1) stays clear of every commander record (assumed and stale ones too)
    -- (game 26: 6 strikes at 1:24-1:53 all aborted within seconds, 0 kills: the ASSUMED commanders at the enemy starts blocked every path
    -- toward a base) only commanders actually seen, in the last maxAge frames (COM_PATH_S; a strike in flight aborts on FRESH ones only)
    local function pathClear(x0, z0, x1, z1, maxAge)
        -- (user 2026-12-12: "You can have banshes just fly over a commander. You can attack things from different angles") off by default
        if not C.PATH_CHECK then return true end
        maxAge = maxAge or C.COM_PATH_S * 30
        local d = D(x0, z0, x1, z1)
        local n = math.max(1, math.floor(d / C.PATH_STEP))
        for i = 0, n do
            local k = i / n
            local px, pz = x0 + (x1 - x0) * k, z0 + (z1 - z0) * k
            for _, t in ipairs(A.intel.AirThreats(px, pz, C.PATH_PAD)) do
                -- (user 2026-12-11: "too afraid of coms. They can attack things in range of a com for a little bit, it does not take that long
                -- to kill winds") only the D-gun's reach blocks a path: the laser is the model's cost, not a wall
                local r = (t.st.dgun and t.st.dgun.range or t.st.rA) + C.PATH_PAD
                if t.kind == "com" and not t.prior and S.frame - (t.f or 0) <= maxAge
                    and D(px, pz, t.x, t.z) < r + math.min(t.unc or 0, 150) then return false end
            end
        end
        return true
    end
    G.PathClear = pathClear

    local function endSquad(sq, why)
        local taken = 0
        for _, u in ipairs(sq.all) do
            if A.Valid(u) then taken = taken + math.max(0, (sq.hp0[u] or 0) - hpOf(u)) else taken = taken + (sq.hp0[u] or 0) end
        end
        local lost = 0
        for _, u in ipairs(sq.all) do if not A.Valid(u) then lost = lost + 1 end end
        A.Log(string.format("strike_end %d %s taken %.0f lost %d killV %.0f kills %d why %s %s (pred %.0f / %.2f)", sq.id, sq.kind, taken, lost,
            sq.killV, sq.kills, why, A.Clock(), sq.plan.dmg, sq.plan.losses))
        for _, u in ipairs(sq.members) do G.inSq[u] = nil; A.Forget(u) end
        for _, it in ipairs(sq.plan.list) do if G.targeted[it.u] == sq.id then G.targeted[it.u] = nil end end
        G.squads[sq.id] = nil
        if A.war then A.war.Drop("strike:" .. sq.id) end
    end

    -- the best strike for these free units of one kind, or nil
    local function planFor(kind, free, items, sx, sz, nearOnly, exposedOnly)
        local W = (kind == "gunship" and S.frame < C.EARLY_S * 30 and C.W.gunship_early) or C.W[kind]
        local nmin = C.N_MIN[kind] or 2
        -- (game 27: Banshees idle 82% in 1:00-1:30 waiting at the rally for 4) 2-3 may strike a target no known weapon covers
        local nmin0 = (kind == "gunship") and C.N_MIN_SAFE or nmin
        if kind == "gunship" then nmin = math.min(nmin, C.N_FREE_MIN) end
        if exposedOnly then nmin = 1 end
        if #free < nmin then return nil end
        local def = Spring.GetUnitDefID(free[1])
        local me = MD.Stats(def)
        if not me then return nil end
        -- clusters: value within CLUSTER_R of each item
        local cands = {}
        if C.SPEND[kind] or exposedOnly then
            local aaFilter = #free < C.AA_OK_N
            local ok = {}
            for _, it in ipairs(items) do
                local r = A.intel.rec[it.u]
                local cooled = r and r.team and S.frame < (G.baseCool[r.team] or 0)
                if not cooled and not comReach(it.x, it.z, kind) and not (aaFilter and aaCovered(it.x, it.z)) and not (exposedOnly and not exposed(it.x, it.z)) then ok[#ok + 1] = it end
            end
            items = ok
        end
        for _, it in ipairs(items) do
            if not G.targeted[it.u] and S.frame >= (G.blocked[it.u] or 0) then
                local v = 0
                for _, o in ipairs(items) do if not G.targeted[o.u] and D(o.x, o.z, it.x, it.z) < C.CLUSTER_R then v = v + o.value end end
                local d = D(sx, sz, it.x, it.z)
                if not nearOnly or d < nearOnly then cands[#cands + 1] = { it = it, v = v, d = d,
                    sc = v / (1 + d / C.DIST_SCALE) * A.Pull(it.x, it.z, "air") } end      -- (WAR: rather where the lanes / the drop go in)
            end
        end
        table.sort(cands, function(a, b) return a.sc > b.sc end)
        local chosen, best, bs = {}, nil, nil
        for _, c in ipairs(cands) do
            if #chosen >= C.CANDS then break end
            local dup = false
            for _, o in ipairs(chosen) do if D(o.it.x, o.it.z, c.it.x, c.it.z) < C.CLUSTER_R then dup = true; break end end
            if not dup then
                chosen[#chosen + 1] = c
                local cx, cz = c.it.x, c.it.z
                local dd = math.max(1, D(sx, sz, cx, cz))
                local ux0, uz0 = (sx - cx) / dd, (sz - cz) / dd
                -- the attack direction with the least known air fire on the attack point (ties: the one facing the squad)
                local ux, uz, ax, az, threats, bestFire
                for k = 0, C.ANGLES - 1 do
                    local a = 2 * math.pi * k / C.ANGLES
                    local vx = ux0 * math.cos(a) - uz0 * math.sin(a)
                    local vz = ux0 * math.sin(a) + uz0 * math.cos(a)
                    local px, pz = cx + vx * me.rG * 0.9, cz + vz * me.rG * 0.9
                    local th = {}
                    for _, t in ipairs(A.intel.AirThreats(px, pz)) do
                        if not t.prior and not (C.IGNORE_COMS[kind] and t.kind == "com") then th[#th + 1] = t end
                    end
                    local fire = MD.Incoming(th) + 0.01 * math.min(k, C.ANGLES - k)
                    if not bestFire or fire < bestFire then ux, uz, ax, az, threats, bestFire = vx, vz, px, pz, th, fire end
                end
                if not pathClear(sx, sz, ax, az) then threats = nil end
                -- any commander record (assumed ones too) by the cluster: no small strikes there
                local comNear = false
                for _, r in pairs(A.intel.coms) do if r.x and D(r.x, r.z, cx, cz) < C.SMALL_COM_R then comNear = true; break end end
                local tl = {}
                for _, o in ipairs(items) do
                    if not G.targeted[o.u] and D(o.x, o.z, cx, cz) < C.CLUSTER_R then tl[#tl + 1] = o end
                end
                -- SPEND: the quickest kills first, value per hp (game 76: strikes 2-5 put the corlab first, 56 s on one lab while its winds
                -- stood); otherwise the most valuable first
                if C.SPEND[kind] then
                    local function vph(o) local d = UnitDefs[o.def]; return o.value / math.max(50, d and d.health or 1000) end
                    table.sort(tl, function(a, b) return vph(a) > vph(b) end)
                else
                    table.sort(tl, function(a, b) return a.value > b.value end)
                end
                while #tl > C.ITEMS_MAX do tl[#tl] = nil end
                -- the free units nearest the cluster, healthiest first among equals
                local byD = {}
                for _, u in ipairs(free) do local x, z = A.Pos(u); if x then byD[#byD + 1] = { u = u, d = D(x, z, cx, cz), hp = hpOf(u) } end end
                table.sort(byD, function(a, b) return a.d < b.d end)
                -- every squad size: the best value per second on target and on the way (game 3: the smallest that passed left 2
                -- Banshees 64 s on a lab), less what it costs
                local sp = math.max(50, me.speed)
                for n = nmin, threats and math.min(#byD, C.N_MAX) or 0 do
                    local hps, us = {}, {}
                    for i = 1, n do hps[i] = byD[i].hp; us[i] = byD[i].u end
                    local p = MD.Plan(def, hps, ax, az, tl, threats)
                    local spend = C.SPEND[kind]
                    if p and not spend and n < nmin0 and (p.dmg > 0 or (comNear and not C.IGNORE_COMS[kind])) then p = nil end
                    if p and (spend and p.value > 0 or not spend and p.losses <= (C.LOSS_CAP[kind] or 0.5) and p.value >= (C.VALUE_BAR[kind] or 2) * math.max(p.cost, MD.CFG.MIN_COST)) then
                        local sc = (spend and p.value or (p.value - (C.VALUE_BAR[kind] or 2) * p.cost)) / (p.t + c.d / sp + C.SQUAD_T0) / (1 + n * C.N_PENALTY)
                        sc = sc * A.Pull(cx, cz, "air")
                        if not bs or sc > bs then
                            local aa = 0
                            for _, t in ipairs(threats) do if t.st and t.st.cls == "aa" then aa = aa + 1 end end
                            best, bs = { plan = p, units = us, ax = ax, az = az, cx = cx, cz = cz, ux = ux, uz = uz, threats = #threats, aa = aa }, sc
                        end
                    end
                end
            end
        end
        return best
    end

    local function launch(kind, b)
        local id = G.nextId; G.nextId = G.nextId + 1
        local sq = { id = id, kind = kind, members = {}, all = {}, hp0 = {}, plan = b.plan, ax = b.ax, az = b.az, state = "go", t0 = S.frame,
                     killV = 0, kills = 0, dropped = {} }
        local back = (b.aa or 0) > 0 and C.STAGE_BACK or 0
        sq.sx, sq.sz = b.ax + b.ux * back, b.az + b.uz * back
        if back == 0 then sq.state = "attack" end          -- no dedicated AA: straight in, no gathering
        for _, u in ipairs(b.units) do
            sq.members[#sq.members + 1] = u; sq.all[#sq.all + 1] = u
            sq.hp0[u] = hpOf(u); G.inSq[u] = id
        end
        for _, it in ipairs(b.plan.list) do G.targeted[it.u] = id end
        G.squads[id] = sq
        local names = {}
        for i, it in ipairs(b.plan.list) do if i <= 4 then names[#names + 1] = UnitDefs[it.def].name end end
        A.Log(string.format("strike %d %s n %d pred_dmg %.0f pred_loss %.2f value %.0f cost %.0f t %.1f threats %d at %.0f,%.0f [%s] %s", id, kind,
            #b.units, b.plan.dmg, b.plan.losses, b.plan.value, b.plan.cost, b.plan.t, b.threats, b.cx, b.cz, table.concat(names, ","), A.Clock()))
        return sq
    end

    local function free(kind)
        local out = {}
        for _, u in ipairs(A.List(kind)) do
            if not G.inSq[u] and not G.home[u] and not A.Fleeing(u) and not (A.drop and A.drop.Escort and A.drop.Escort(u)) then out[#out + 1] = u end
        end
        return out
    end

    local function stepSquad(sq, f)
        local alive = {}
        for _, u in ipairs(sq.members) do
            if A.Valid(u) and G.inSq[u] == sq.id then
                if C.SPEND[sq.kind] and C.HURT_FRAC and not sq.hurt and A.HpFrac(u) < C.HURT_FRAC then
                    G.inSq[u] = nil; A.Forget(u)                 -- hurt: free, the planner gives it exposed targets only
                    A.Log(string.format("hurt %s %d leaves strike %d (%.0f%%) %s", sq.kind, u, sq.id, A.HpFrac(u) * 100, A.Clock(f)))
                else
                    alive[#alive + 1] = u
                end
            end
        end
        sq.members = alive
        if #alive == 0 then endSquad(sq, "no units"); return end
        A.Post("strike:" .. sq.id, "gunships", "air", sq.state == "attack" and "fight" or "go", alive, sq.ax, sq.az, true)
        -- abort: far more damage than predicted
        local taken = 0
        for _, u in ipairs(sq.all) do
            if A.Valid(u) then taken = taken + math.max(0, (sq.hp0[u] or 0) - hpOf(u)) else taken = taken + (sq.hp0[u] or 0) end
        end
        local hpSum = 0
        for _, u in ipairs(sq.all) do hpSum = hpSum + (sq.hp0[u] or 0) end
        if not C.SPEND[sq.kind] and taken > C.ABORT_K * sq.plan.dmg + C.ABORT_MIN * hpSum then
            local hx, hz = rally()
            for _, u in ipairs(alive) do A.MoveTo(u, "abort", hx, hz) end
            endSquad(sq, "abort"); return
        end
        -- a commander seen on the way or covering the attack point since the plan (game 8): abort, the planner finds another strike
        do
            local cx, cz = centre(alive)
            if cx and sq.state == "go" and not C.SPEND[sq.kind] and not pathClear(cx, cz, sq.ax, sq.az, C.FRESH_S * 30) then
                for _, u in ipairs(alive) do A.Forget(u) end
                -- (game 26-28: 11-12 strikes a game re-chose the same blocked cluster) skip its targets for BLOCK_S
                for _, it in ipairs(sq.plan.list) do G.blocked[it.u] = f + C.BLOCK_S * 30 end
                endSquad(sq, "commander"); return
            end
        end
        if sq.state == "go" then
            local all = true
            for _, u in ipairs(alive) do
                local x, z = A.Pos(u)
                if D(x, z, sq.sx, sq.sz) > C.GATHER_R then all = false end
                A.MoveTo(u, "sq" .. sq.id .. "s", sq.sx, sq.sz)
            end
            if all or f - sq.t0 > C.GATHER_S * 30 + (D(sq.sx, sq.sz, centre(alive)) / 150) * 30 then sq.state = "attack" end
            return
        end
        -- attack: the first item still there (one held over STUCK_S is dropped and skipped for BLOCK_S: game 79's strike 1 sat on one
        -- target from 0:33 to the end)
        local cur
        local spend = C.SPEND[sq.kind]
        local function usable(it)
            local r = A.intel.rec[it.u]
            return r and not sq.dropped[it.u] and not (spend and it.u ~= sq.curU and comReach(r.x, r.z, sq.kind))
        end
        for _, it in ipairs(sq.plan.list) do
            if usable(it) then cur = it; break end
        end
        if cur then
            if sq.curU ~= cur.u then sq.curU, sq.curF = cur.u, f
            elseif f - sq.curF > C.STUCK_S * 30 then
                sq.dropped[cur.u] = true; G.blocked[cur.u] = f + C.BLOCK_S * 30
                if G.targeted[cur.u] == sq.id then G.targeted[cur.u] = nil end
                A.Log(string.format("strike %d drops %s after %d s %s", sq.id, UnitDefs[cur.def] and UnitDefs[cur.def].name or "?", C.STUCK_S, A.Clock()))
                return
            end
        end
        if not cur then
            local cx, cz = centre(alive)
            local Wk = (sq.kind == "gunship" and f < C.EARLY_S * 30 and C.W.gunship_early) or C.W[sq.kind]
            local b = cx and planFor(sq.kind, alive, A.intel.Items(Wk), cx, cz, 2500, sq.hurt)
            if b then
                for _, it in ipairs(sq.plan.list) do if G.targeted[it.u] == sq.id then G.targeted[it.u] = nil end end
                sq.plan, sq.ax, sq.az = b.plan, b.ax, b.az
                for _, it in ipairs(b.plan.list) do G.targeted[it.u] = sq.id end
                A.Log(string.format("strike %d %s next: n %d pred_dmg %.0f pred_loss %.2f value %.0f at %.0f,%.0f %s", sq.id, sq.kind, #alive, b.plan.dmg,
                    b.plan.losses, b.plan.value, b.cx, b.cz, A.Clock()))
                return
            end
            endSquad(sq, "done"); return                           -- (free again: the next strike or the hunt, from where they are)
        end
        -- the list's remaining targets; near its end, the next cluster is appended (always something queued)
        local rest = {}
        for _, it in ipairs(sq.plan.list) do if usable(it) then rest[#rest + 1] = it end end
        if #rest <= C.CHAIN_LEFT and not sq.chainF or (sq.chainF and f - sq.chainF > 60 and #rest <= C.CHAIN_LEFT) then
            sq.chainF = f
            local r = A.intel.rec[cur.u]
            local Wk = (sq.kind == "gunship" and f < C.EARLY_S * 30 and C.W.gunship_early) or C.W[sq.kind]
            local b = r and planFor(sq.kind, alive, A.intel.Items(Wk), r.x, r.z, 2500, sq.hurt)
            if b then
                for _, it in ipairs(b.plan.list) do
                    if not G.targeted[it.u] then sq.plan.list[#sq.plan.list + 1] = it; G.targeted[it.u] = sq.id; rest[#rest + 1] = it end
                end
            end
        end
        -- orders: ATTACK the current target, then the next ones queued (shift); a target out of sight is a MOVE to where it was
        local key = "sqq" .. sq.id .. ":" .. cur.u .. ":" .. math.min(#rest, C.QUEUE_N)
        for _, u in ipairs(alive) do
          if S.frame >= (G.sidestep[u] or 0) and A.orders[u] ~= key then
            A.orders[u], A.ordersF[u] = key, f
            for i = 1, math.min(#rest, C.QUEUE_N) do
                local it = rest[i]
                local opts = (i == 1) and {} or { "shift" }
                if Spring.GetUnitPosition(it.u) then Spring.GiveOrderToUnit(u, CMD.ATTACK, { it.u }, opts)
                else
                    local r = A.intel.rec[it.u]
                    if r then Spring.GiveOrderToUnit(u, CMD.MOVE, { r.x, A.Ground(r.x, r.z), r.z }, opts) end
                end
            end
          end
        end
    end

    function G.EnemyDestroyed(uid, def, x, z, ak)
        local id = G.targeted[uid]
        local sq = id and G.squads[id]
        if sq then
            sq.killV = sq.killV + A.Value(def); sq.kills = sq.kills + 1
            local tm = Spring.GetUnitTeam(uid)
            local bk = C.BASE_KILLS[sq.kind]
            if tm and bk then
                sq.baseK = sq.baseK or {}
                sq.baseK[tm] = (sq.baseK[tm] or 0) + 1
                if sq.baseK[tm] >= bk then
                    -- on to another base: this base's targets dropped from the list, the base skipped for BASE_COOL_S
                    G.baseCool[tm] = S.frame + C.BASE_COOL_S * 30
                    sq.baseK[tm] = 0
                    for _, it in ipairs(sq.plan.list) do
                        local r = A.intel.rec[it.u]
                        if r and r.team == tm then sq.dropped[it.u] = true; if G.targeted[it.u] == sq.id then G.targeted[it.u] = nil end end
                    end
                    A.Log(string.format("strike %d done with team %d's base (%d kills), next base %s", sq.id, tm, bk, A.Clock()))
                end
            end
        end
        G.targeted[uid] = nil
    end

    function G.UnitCreated(uid, def, builder, kind)
        if not C.ORDER_UNBUILT or kind ~= "gunship" then return end
        local bx, bz = A.Pos(uid)
        if not bx then return end
        local best, bd
        for _, sq in pairs(G.squads) do
            if sq.kind == kind and sq.state == "attack" and not sq.hurt then
                local d = D(bx, bz, sq.ax, sq.az)
                if not bd or d < bd then best, bd = sq, d end
            end
        end
        local tx, tz
        if best then tx, tz = best.ax, best.az
        elseif G.group and G.group[kind] and S.map.mex[G.group[kind]] then local sp = S.map.mex[G.group[kind]]; tx, tz = sp.x, sp.z end
        if tx then Spring.GiveOrderToUnit(uid, CMD.MOVE, { tx, A.Ground(tx, tz), tz }, {}) end
    end

    function G.OwnDestroyed(uid)
        G.home[uid], G.hpLast[uid], G.dps[uid] = nil, nil, nil
    end

    function G.Tick(f)
        if not A.intel then return end
        for _, sq in pairs(G.squads) do stepSquad(sq, f) end
        -- home: back in the pool once repaired
        for u, hf in pairs(G.home) do
            if not A.Valid(u) then G.home[u] = nil
            elseif A.HpFrac(u) >= C.REPAIRED or (type(hf) == "number" and f >= hf and A.HpFrac(u) >= C.RETREAT_HP) then G.home[u] = nil; A.Forget(u)
            elseif type(hf) == "number" and f >= hf then
                G.home[u] = true                                   -- still hurt after the retreat: home for repair
            elseif type(hf) == "number" then
                local rx, rz = rally()
                A.MoveTo(u, "retreat", rx, rz)
            else
                local lab = A.labs and (A.labs.air2 or A.labs.air)
                if lab and A.Valid(lab) then local x, z = A.Pos(lab); A.MoveTo(u, "home", x + 100, z + 100) end
            end
        end
        if f % 30 >= 15 then return end           -- plan at 1 Hz
        for _, kind in ipairs({ "gunship", "gunship2" }) do
            local fr = free(kind)
            -- hurt ones: exposed targets only (each its own strike), else the nearest exposed enemy mex spot
            if C.SPEND[kind] and C.HURT_FRAC then
                local ok, hurt = {}, {}
                for _, u in ipairs(fr) do if A.HpFrac(u) < C.HURT_FRAC then hurt[#hurt + 1] = u else ok[#ok + 1] = u end end
                fr = ok
                if #hurt > 0 then
                    local Wk = (kind == "gunship" and f < C.EARLY_S * 30 and C.W.gunship_early) or C.W[kind]
                    local items = A.intel.Items(Wk)
                    for _, u in ipairs(hurt) do
                        local x, z = A.Pos(u)
                        local b = x and planFor(kind, { u }, items, x, z, nil, true)
                        if b then local sq = launch(kind, b); sq.hurt = true
                        elseif x then
                            G.huntCool = G.huntCool or {}
                            local best, bd
                            for i, sp in ipairs(S.map.mex) do
                                if not sp.ours and f >= (G.huntCool[i] or 0) and exposed(sp.x, sp.z) then
                                    local d = D(x, z, sp.x, sp.z)
                                    if not bd or d < bd then best, bd = i, d end
                                end
                            end
                            if best then
                                local sp = S.map.mex[best]
                                if bd < 250 then G.huntCool[best] = f + C.HUNT_COOL end
                                A.MoveTo(u, "hhunt" .. best, sp.x, sp.z)
                            end
                        end
                    end
                end
            end
            -- free ones join the nearest squad of their kind that is attacking (reinforcements, not a new wait)
            if C.JOIN[kind] and #fr > 0 then
                local left = {}
                for _, u in ipairs(fr) do
                    local x, z = A.Pos(u)
                    local best, bd
                    for _, sq in pairs(G.squads) do
                        if sq.kind == kind and sq.state == "attack" and not sq.hurt and #sq.members < C.JOIN_MAX then
                            local d = D(x, z, sq.ax, sq.az)
                            if not bd or d < bd then best, bd = sq, d end
                        end
                    end
                    if best then
                        best.members[#best.members + 1] = u; best.all[#best.all + 1] = u
                        best.hp0[u] = hpOf(u); G.inSq[u] = best.id
                    else
                        left[#left + 1] = u
                    end
                end
                fr = left
            end
            if #fr > 0 then
                local items = A.intel.Items((kind == "gunship" and f < C.EARLY_S * 30 and C.W.gunship_early) or C.W[kind])
                local sx, sz = centre(fr)
                local launched = 0
                while sx and #fr >= (C.N_MIN[kind] or 2) and launched < 3 do
                    local b = planFor(kind, fr, items, sx, sz)
                    if not b then break end
                    launch(kind, b)
                    launched = launched + 1
                    fr = free(kind)
                end
                -- the rest hunt: pairs over the enemy's mex spots nearest them, out of reach of a fresh commander / AA
                G.huntCool = G.huntCool or {}
                -- (user 2026-12-11: "they flip flop too much and are too afraid of coms") a spot is unsafe for a real commander seen in the
                -- last COM_PATH_S whose D-gun reaches it (+ HUNT_PAD), static AA, or mobile AA seen in the last FRESH_S -- not for assumed
                -- commanders or a laser in reach
                local function spotSafe(i, x, z)
                    local sp = S.map.mex[i]
                    if C.SPEND[kind] then return not comReach(sp.x, sp.z, kind) and not aaCovered(sp.x, sp.z) end
                    for _, t in ipairs(A.intel.AirThreats(sp.x, sp.z, C.HUNT_PAD)) do
                        if t.kind == "com" then
                            if not t.prior and f - (t.f or 0) <= C.COM_PATH_S * 30 and t.st.dgun
                                and D(sp.x, sp.z, t.x, t.z) < t.st.dgun.range + C.HUNT_PAD then return false end
                        elseif (t.static and t.st and t.st.dpsA > 20) or (t.st and t.st.cls == "aa" and f - (t.f or 0) <= C.FRESH_S * 30) then
                            return false
                        end
                    end
                    return pathClear(x, z, sp.x, sp.z)
                end
                if C.HUNT and C.HUNT_GROUP[kind] and #fr > 0 then
                    -- ONE group: too few -> gather at the rally; spread out -> close up on the centre; else all to one spot
                    local cx, cz = centre(fr)
                    local spread = 0
                    for _, u in ipairs(fr) do local x, z = A.Pos(u); spread = math.max(spread, D(x, z, cx, cz)) end
                    G.group = G.group or {}
                    local gi = G.group[kind]
                    if gi and D(cx, cz, S.map.mex[gi].x, S.map.mex[gi].z) < 250 then G.huntCool[gi] = f + C.HUNT_COOL; gi = nil end
                    if gi and not spotSafe(gi, cx, cz) then G.huntCool[gi] = f + C.HUNT_COOL / 3; gi = nil end
                    -- (game 29: Banshees idle 69% in 1:00-1:30 waiting for 4, nothing known to strike) from N_FREE_MIN they hunt together
                    -- (2026-12-12: no close-up step: they meet on the way to the spot)
                    if #fr < math.min(C.N_MIN[kind] or 1, C.N_FREE_MIN) then
                        local hx, hz = rally()
                        for _, u in ipairs(fr) do A.MoveTo(u, "gather", hx, hz) end
                    else
                        if not gi then
                            local cands = {}
                            for i, sp in ipairs(S.map.mex) do
                                if not sp.ours and f >= (G.huntCool[i] or 0) then cands[#cands + 1] = { i = i, d = D(cx, cz, sp.x, sp.z) } end
                            end
                            table.sort(cands, function(a, b) return a.d < b.d end)
                            for k, c in ipairs(cands) do
                                if k > 12 then break end
                                if spotSafe(c.i, cx, cz) then gi = c.i; break end
                            end
                        end
                        G.group[kind] = gi
                        if gi then
                            local sp = S.map.mex[gi]
                            for _, u in ipairs(fr) do A.MoveTo(u, "ghunt" .. gi, sp.x, sp.z) end
                        else
                            local hx, hz = rally()
                            for _, u in ipairs(fr) do A.MoveTo(u, "idle", hx, hz) end
                        end
                    end
                elseif C.HUNT then
                    local taken = {}
                    for _, u in ipairs(fr) do
                        local x, z = A.Pos(u)
                        local cur = G.hunt and G.hunt[u]
                        local s = cur and S.map.mex[cur]
                        if s and x and D(x, z, s.x, s.z) < 250 then G.huntCool[cur] = f + C.HUNT_COOL; s = nil end
                        -- (game 8) re-checked every second: a commander seen on the way or at the spot -> another spot
                        if s and x and not pathClear(x, z, s.x, s.z) then G.huntCool[cur] = f + C.HUNT_COOL / 3; s = nil end
                        if not s and x then
                            -- the nearest spot that is safe and reached by a clear path (spots sorted by distance, the first good one)
                            local cands = {}
                            for i, sp in ipairs(S.map.mex) do
                                if not sp.ours and f >= (G.huntCool[i] or 0) and (taken[i] or 0) < C.HUNT_PAIR then
                                    cands[#cands + 1] = { i = i, sp = sp, d = D(x, z, sp.x, sp.z) }
                                end
                            end
                            table.sort(cands, function(a, b) return a.d < b.d end)
                            local best
                            for k, c in ipairs(cands) do
                                if k > 12 then break end
                                local unsafe = false
                                -- (game 5: all 16 Banshees died hunting, none in a strike: commanders nobody had seen yet) any
                                -- commander record, assumed ones too, and static AA; mobile AA when seen in the last FRESH_S
                                for _, t in ipairs(A.intel.AirThreats(c.sp.x, c.sp.z, C.HUNT_PAD)) do
                                    if t.kind == "com" or (t.static and t.st and t.st.dpsA > 20)
                                        or (t.st and t.st.cls == "aa" and f - (t.f or 0) <= C.FRESH_S * 30) then unsafe = true; break end
                                end
                                if not unsafe and pathClear(x, z, c.sp.x, c.sp.z) then best = c.i; break end
                            end
                            G.hunt = G.hunt or {}
                            G.hunt[u] = best
                            s = best and S.map.mex[best]
                        end
                        if s then
                            taken[G.hunt[u]] = (taken[G.hunt[u]] or 0) + 1
                            A.MoveTo(u, "hunt" .. G.hunt[u], s.x, s.z)
                        else
                            local hx, hz = rally()
                            A.MoveTo(u, "idle", hx, hz)
                        end
                    end
                else
                    local hx, hz = rally()
                    for _, u in ipairs(fr) do A.MoveTo(u, "idle", hx, hz) end
                end
            end
        end
    end

    -- bail: measured and predicted incoming dps
    function G.Fast(f)
        if not A.intel then return end
        for _, kind in ipairs({ "gunship", "gunship2" }) do
            for _, u in ipairs(A.List(kind)) do
                local fr, hp = A.HpFrac(u)
                local last = G.hpLast[u]
                if last then
                    local dt = math.max(1, f - last.f) / 30
                    local inst = math.max(0, (last.hp - hp) / dt)
                    local a = math.min(1, dt / C.DPS_TAU)
                    G.dps[u] = (G.dps[u] or 0) * (1 - a) + inst * a
                end
                G.hpLast[u] = { f = f, hp = hp }
                if not G.home[u] and not A.Fleeing(u) then
                    local x, z = A.Pos(u)
                    -- a known commander's D-gun reach: out at once (it one-shots a gunship)
                    local dgunNear
                    for _, t in ipairs(A.intel.AirThreats(x, z, 0)) do
                        local st = t.st
                        -- seen in the last 2 s only (game 3: 60 dodges from stale records whose uncertainty reached 500 broke the squads up)
                        if st and st.dgun and not t.prior and f - (t.f or 0) <= 60 then
                            local dx, dz = t.x - x, t.z - z
                            -- (game 8: dodging at the D-gun's 250 + 120 was already inside the laser's 300; most died ~3 s after a dodge)
                            local r = st.dgun.range + C.DODGE_PAD
                            if dx * dx + dz * dz < r * r then dgunNear = t; break end
                        end
                    end
                    if dgunNear and f >= (G.sidestep[u] or 0) and not C.IGNORE_COMS[kind] then
                        -- a SIDESTEP (game 35: 139 dodges that each left the squad for the rally): out to the D-gun's range + SIDESTEP_EDGE,
                        -- still in the squad; the squad's orders resume after SIDESTEP_S
                        local dx, dz = x - dgunNear.x, z - dgunNear.z
                        local l = math.max(1, math.sqrt(dx * dx + dz * dz))
                        local edge = dgunNear.st.dgun.range + C.SIDESTEP_EDGE
                        local ox, oz = dgunNear.x + dx / l * edge, dgunNear.z + dz / l * edge
                        Spring.GiveOrderToUnit(u, CMD.MOVE, { ox, A.Ground(ox, oz), oz }, {})
                        A.Forget(u)
                        G.sidestep[u] = f + C.SIDESTEP_S * 30
                        G.dodges = (G.dodges or 0) + 1
                        if G.dodges % 10 == 1 then
                            A.Log(string.format("dgun sidestep %s %d from commander %s at %.0f (%d so far) %s", kind, u, tostring(dgunNear.u), l, G.dodges, A.Clock(f)))
                        end
                    end
                end
                if not G.home[u] and not A.Fleeing(u) and not C.SPEND[kind] then
                    local x, z = A.Pos(u)
                    local pred = 0
                    if (G.dps[u] or 0) > 1 or G.inSq[u] then pred = MD.Incoming(A.intel.AirThreats(x, z, 0)) end
                    if fr < C.REPAIR_FRAC or MD.ShouldBail(hp, G.dps[u], pred, fr) then
                        -- still healthy: back to the rally for a few seconds; hurt: home to be repaired
                        G.home[u] = (fr >= C.RETREAT_HP) and (f + C.RETREAT_S * 30) or true
                        local id = G.inSq[u]
                        G.inSq[u] = nil
                        A.Log(string.format("bail %s %d hp %.0f (%.0f%%) dps %.0f pred %.0f squad %s %s", kind, u, hp, fr * 100, G.dps[u] or 0, pred,
                            tostring(id), A.Clock(f)))
                        if G.home[u] == true then
                            local lab = A.labs and (A.labs.air2 or A.labs.air)
                            if lab and A.Valid(lab) then local lx, lz = A.Pos(lab); A.MoveTo(u, "home", lx + 100, lz + 100) end
                        else
                            local rx, rz = rally()
                            A.MoveTo(u, "retreat", rx, rz)
                        end
                    end
                end
            end
        end
    end

    return G
end

return M
