-- bar_framework/line_transition/forward_crew.lua
-- FORWARD_CREW (2026-12-23, user: "Instead of making the two bombers I want to try making 3 cons and having them try and set up 3k elmos outside the enemy base ... You have the cons
-- place radar so that they are never more than 1600 elmos from the edge of radar ... They make an llt if they see enemy units moving towards them.  If the enemy units come to attack
-- them they drop lab frames around themselves to block a few shots and prevent units from moving closer.  If they get to 3k they just start making twin guards and walls on the
-- shortest rush distance"; questions #147; the user's demo 2026-12-24_02-28-38: a radar every ~550, corllt, then corlab / corap / corvp frames round it, corhllt + teeth at 3k)
--   ORDER   N cons (UNIT) from LAB once the opening pack is out, the nanos in reach on them.  They are the crew's until they die (not replaced: a small investment).
--   WALK    along the straight way to the enemy base, all three together.  A radar sees 2,100: with one at most RADAR_STEP behind them 1,600 ahead is covered (a Blitz takes 16 s for
--           that, three vehicle cons build an LLT in 9 s).  No radar of ours that near: they build one before they go on.
--   ALARM   a contact on the ground (sight or radar) that gets here within SOON_S: an LLT beside them, on his side, at once; up to LLT_MAX by what comes.  A known scout (under
--           SCOUT_M metal) does not stop them (game f1: 11 minutes of alarms for single Rascals and for contacts 50 s away, 1,000 from home).
--   BLOCK   an armed one within BLOCK_R or BLOCK_S seconds away, the LLT started: one con after the other starts a lab frame on his side and leaves it (a frame stops shots and
--           units and costs next to nothing); then they finish / repair the LLT and each other.
--   CLEAR   nothing for CLEAR_S: the frames are reclaimed (they stand in the way) and the walk goes on.
--   CREEP   once they were stopped the first time (user: "Either creep slightly forward building llts in range of existing ones or just stop trying to move forward and just make
--           twin guards and walls where they are at, sometimes you can't push further forward and just take the position you have"): no step goes further than CREEP past the
--           foremost LLT, and the next LLT is built there before the one after.
--   HOLD    HOLD_S without GAIN more ground, HOLD_N alarms in that time, or a con lost: the post is where they are.
--           At the post one standing gun is enough LLT: under attack too the next guns are Twin Guards (game c1: 28 LLTs, no Twin Guard).
--   POST    DIST from their base, or HOLD: Twin Guards and dragon's teeth across the way, in turns, out to both sides.  Our own units get gaps (contain.lua's rule).
--   REVIEW  (user 2026-12-23, game e2, #159): an LLT goes where all of them reach it without a step; a frame is only placed (UnitCreated: the con is taken off it at once, before it
--           built on at them), on ground nobody stands on, and at most two while the LLT is not up; frames not in the way are left to decay; an LLT just begun is left when the enemy
--           is gone; creeping needs LLTs only while enemies were about in the last QUIET_S; contacts our own army near can stop (ALLY x their worth within ALLY_R) are ignored.
-- MATCH: the crew is ordered only while our army is worth MATCH x the enemy army seen (user: "only if we have enough gators to match what ever we see on the field").
-- [FWD] rows.
local M = {}
M.DEFAULTS = { UNIT = "corcv", LAB = "corvp", N = 3, DIST = 3000, RADAR = "corrad", RADAR_STEP = 500, LLT = "corllt", TWIN = "corhllt", WALL = "cordrag",
               FRAMES = { "corap", "corvp", "corlab" }, FRAME_MAX = 6, SEE = 2000, COME = 25, SOON_S = 18, SCOUT_M = 60, BLOCK_R = 750, BLOCK_S = 7, LLT_PER = 220, LLT_MAX = 3, CLEAR_S = 3,
               TWIN_MAX = 6, TEETH = 8, HALF = 800, PITCH = 48, NANOS = 8, ORDER_S = 45, CREEP = 280, QUIET_S = 10, ALLY = 1.2, ALLY_R = 1000, KEEP_FRAC = 0.5, MATCH = 0.8, HOLD_S = 45, HOLD_N = 3, GAIN = 250 }

-- ADVANCE { QUIET_S, MATCH, TWINS, FROM_S, GAIN, AGAIN_S } (2026-12-23, #162, games r2 / c3: the crew sat at its post from 9:18 to 17:25, 4,700-5,100 from their base, with two cons alive and
-- our army far ahead; nothing of theirs within 1310 of a post before 16:00, so no siege can start there; user: "creep slightly forward building llts in range of existing ones"): TWINS Twin
-- Guards stand, no contact for QUIET_S and our army MATCH x theirs -> the crew walks on (radars, LLTs, as before) and makes the next post where it stops, DIST at the nearest.  Under GAIN of
-- ground won it goes back to the old post and tries again AGAIN_S later.  The old walls keep their gaps.  Off unless the bot sets it.
M.DEFAULTS.AFTER_SPENT = false
-- EYES { N, AT, R } (user 2026-12-24: "have the forward cons skip radar if we have units that give vission ahead just to get them to the frount faster ... they don't need to make so many can spread them
-- out more"; so2n: 5 radars in 1,600 elmos, ~15 s each, the first beside our base): N of our own units (no cons) within R of the point AT ahead on the way = no radar needed there.  The base's own radar
-- covers the first RADAR_STEP.  Off unless the bot sets it.
M.DEFAULTS.EYES = false
M.DEFAULTS.ADVANCE = false
-- PLAN { FIRST, STEP, NANOS, AIR_PER, AIR_MAX } (user 2026-12-24: "give the cons that walk forward high prio so they can actually build things ... thistles if we need more aa ... creep twin guards to hold
-- the postion ... nanos on the front to let them build faster and give repaire damged units ... Taking control of the middle of the map"; sw2: 16 LLTs begun, 7 left at 0-1% as no metal reached them, begun
-- again 2 s later): the cons, the lab while it makes them and the front's nanos are HIGH priority; the first post is FIRST of the way to their base; at a post a Twin Guard, a nano, a Thistle per AIR_PER
-- metal of enemy air known, a second Twin Guard, the teeth, the other nanos; ADVANCE moves it STEP at a time.  An LLT begun for the creep is finished.  mb.fwdPost = where it is (defense_crew FRONT_T2).
M.DEFAULTS.PLAN = false
-- PATTERN { SIDE, ROW, ... } (user 2026-12-24, his drawing): what the crew does at its post, and when it runs: line_transition/forward_pattern.lua.  Off unless the bot sets it.
M.DEFAULTS.PATTERN = false
-- ESCORT { UNIT, N } (user 2026-12-24: "make two pounders then the 3 cons ... Have the pounders walk forward before the cons since they are slower"): made first, in the same lab; forward_guard.lua
-- (the unit controller's FORWARD_GUARD) moves them, from what mb.fwdCrew says.  Off unless the bot sets it.
M.DEFAULTS.ESCORT = false

local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")

function M.Install(X)
    local Clock = X.Clock
    local ENEMY = Spring.ENEMY_UNITS or -4
    local MOVE, REPAIR, RECLAIM = CMD.MOVE or 10, CMD.REPAIR or 40, CMD.RECLAIM or 90
    local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
    local function Log(f, fmt, ...) Spring.Echo("[FWD] " .. Clock(f or 0) .. " " .. string.format(fmt, ...)) end
    local function Dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
    local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end
    local function Order(uid, cmd, p) Spring.GiveOrderToUnit(uid, cmd, p, {}) end

    local function State(T)
        if not T.fwd then
            local C = {}
            for k, v in pairs(M.DEFAULTS) do C[k] = v end
            for k, v in pairs(type(T.CFG.FORWARD_CREW) == "table" and T.CFG.FORWARD_CREW or {}) do C[k] = v end
            T.fwd = { C = C, men = {}, pending = 0, made = 0, seen = {}, mode = "order", radars = 0, llts = 0, frames = 0, twins = 0 }
        end
        return T.fwd
    end

    -- a free place for def, the nearest to (x, z) in rings of 32 up to r, within reach of (cx, cz)
    -- list: within reach of every one of these cons where they stand (nobody walks), else as without it;  empty: no unit on the ground there
    local function Free(def, x, z)
        local hx, hz = (def.xsize or 6) * 4 + 8, (def.zsize or 6) * 4 + 8
        return #(Spring.GetUnitsInRectangle(x - hx, z - hz, x + hx, z + hz) or {}) == 0
    end
    local function Place(T, def, x, z, r, cx, cz, reach, list, empty)
        local b, bd
        if list then
            local function All(bx, bz)
                for _, m in ipairs(list) do
                    local d = UnitDefs[Spring.GetUnitDefID(m.uid) or -1]
                    if Dist(bx, bz, m.x, m.z) > max(80, (d and d.buildDistance or 130) - 10) then return false end
                end
                return true
            end
            for k = 0, floor(r / 16) do
                for i = 0, (k == 0 and 0 or 15) do
                    local a = i * math.pi / 8
                    local bx, bz = T.BP.SnapToBuildGrid(def.id, x + math.cos(a) * k * 16, z + math.sin(a) * k * 16, 0)
                    local d = Dist(bx, bz, x, z)
                    if (not bd or d < bd) and All(bx, bz) and (Spring.TestBuildOrder(def.id, bx, Gy(bx, bz), bz, 0) or 0) >= 2 and not X.InLabWay(T, def, bx, bz) then b, bd = { bx, bz }, d end
                end
                if b then return b[1], b[2] end
            end
        end
        for k = 0, floor(r / 32) do
            for i = 0, (k == 0 and 0 or 11) do
                local a = i * math.pi / 6
                local bx, bz = T.BP.SnapToBuildGrid(def.id, x + math.cos(a) * k * 32, z + math.sin(a) * k * 32, 0)
                local d = Dist(bx, bz, x, z)
                if (not bd or d < bd) and Dist(bx, bz, cx, cz) <= reach and (Spring.TestBuildOrder(def.id, bx, Gy(bx, bz), bz, 0) or 0) ~= 0 and (not empty or Free(def, bx, bz)) and not X.InLabWay(T, def, bx, bz) then b, bd = { bx, bz }, d end
            end
            if b then return b[1], b[2] end
        end
    end
    local function Build(T, def, uids, x, z)
        for _, uid in ipairs(uids) do Order(uid, -def.id, { x, Gy(x, z), z, 0 }) end
    end
    -- ours of one of these types round (x, z): finished ones, unfinished ones
    local function Ours(T, x, z, r, names)
        local done, part = {}, {}
        for _, u in ipairs(Spring.GetUnitsInCylinder(x, z, r, T.teamID) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
            if d and names[d.name] then
                if Spring.GetUnitIsBeingBuilt(u) then part[#part + 1] = u else done[#done + 1] = u end
            end
        end
        return done, part
    end

    -- what comes: ground contacts in SEE that got closer since the last look (4 looks a second), or armed ones already in BLOCK_R
    local function Threat(T, S, cx, cz, frame)
        local C, v, near, nx, nz, n = S.C, 0, nil, nil, nil, 0
        local seen = {}
        for _, u in ipairs(Spring.GetUnitsInCylinder(cx, cz, C.SEE, ENEMY) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
            if not (d and (d.canFly or (d.speed or 0) <= 0)) then
                local x, _, z = Spring.GetUnitPosition(u)
                local dist = x and Dist(x, z, cx, cz)
                local o = S.seen[u]
                if dist then
                    local e = { d = dist, f = frame, v = o and o.v or 0 }                        -- (v: elmos a second toward us)
                    if o and frame > o.f then e.v = 0.5 * e.v + 0.5 * (o.d - dist) * 30 / (frame - o.f) end
                    seen[u] = e
                    local armed = not d or #(d.weapons or {}) > 0 and (d.metalCost or 0) >= C.SCOUT_M
                    if armed and (e.v > C.COME and (dist - 300) / e.v <= C.SOON_S or dist <= C.BLOCK_R) then
                        v, n = v + (d and d.metalCost or 110), n + 1
                        local eta = dist <= C.BLOCK_R and 0 or (dist - 300) / max(20, e.v)
                        if not near or eta < near then near, nx, nz = eta, x, z end
                    end
                end
            end
        end
        S.seen = seen
        if n > 0 then S.contactF = frame end
        -- (user: "check what allied units are around them, they don't need to react to units that are 1000 elmos away if there are allied units that can stop" them)
        if n > 0 and near > 0 then
            local own = 0
            for _, u in ipairs(Spring.GetUnitsInCylinder((cx + nx) / 2, (cz + nz) / 2, C.ALLY_R, T.teamID) or {}) do
                local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
                if d and (d.speed or 0) > 0 and not d.canFly and #(d.weapons or {}) > 0 and (d.metalCost or 0) >= C.SCOUT_M and not Spring.GetUnitIsBeingBuilt(u) then own = own + d.metalCost end
            end
            if own >= C.ALLY * v then S.covered = (S.covered or 0) + 1; return 0, 0, nil end
        end
        return v, n, near, nx, nz
    end

    local function Alive(S)
        local out = {}
        for i = #S.men, 1, -1 do
            local m = S.men[i]
            if not Spring.GetUnitDefID(m.uid) or Spring.GetUnitIsDead(m.uid) then
                table.remove(S.men, i)
                Log(Spring.GetGameFrame(), "a con is dead, %d left (%s, %.0f from their base)", #S.men, S.mode, S.togo or 0)
            end
        end
        for _, m in ipairs(S.men) do if not Spring.GetUnitIsBeingBuilt(m.uid) then out[#out + 1] = m end end
        return out
    end

    local function Idle(uid) return Spring.GetUnitCurrentCommand(uid) == nil end

    -- an attack: LLT first, frames on his side, then repairs
    local function Fight(T, S, list, uids, cx, cz, frame, v, n, eta, ex, ez)
        local C = S.C
        local ed = max(1, Dist(ex, ez, cx, cz))
        local dx, dz = (ex - cx) / ed, (ez - cz) / ed
        local ld, more = UnitDefNames[C.LLT], false
        local done, part = Ours(T, cx, cz, 300, { [C.LLT] = true, [C.TWIN] = true })
        local want = min(C.LLT_MAX, max(1, math.ceil(v / C.LLT_PER)))
        if S.wall and #done > 0 then
            local tw, tp = Ours(T, S.px, S.pz, C.HALF + 200, { [C.TWIN] = true })
            if #tw + #tp < C.TWIN_MAX then ld, more = UnitDefNames[C.TWIN], true end
        end
        if S.wall and S.mode ~= "fight" and #done >= want and eta > C.BLOCK_S + 3 then return false end      -- (at the post, covered, still far: the work goes on)
        if S.mode ~= "fight" then
            S.mode, S.fightF, S.frame0, S.stops = "fight", frame, S.frames, (S.stops or 0) + 1
            for _, m in ipairs(list) do m.framed, m.job = nil, nil end
            Log(frame, "%d contacts worth %.0f come, the first %.0f away (%.0f s)", n, v, ed, eta)
        end
        if #part == 0 and (#done < want or more) then
            if frame - (S.lltF or -1e9) >= 75 then
                local x, z = Place(T, ld, cx + dx * 60, cz + dz * 60, 128, cx, cz, 150, list)
                if x then
                    S.lltF, S.llts, S.keepGun = frame, S.llts + (more and 0 or 1), nil
                    Build(T, ld, uids, x, z)
                    for _, m in ipairs(list) do m.job = nil end
                    Log(frame, "%s %d at (%.0f, %.0f), %.0f s before they are here", more and "Twin Guard beside gun" or "LLT", more and #done or S.llts, x, z, eta)
                end
            end
            return true
        end
        -- the frames: one con at a time leaves the LLT, starts one and comes back
        local _, blocks = Ours(T, cx, cz, 330, S.isFrame)
        local away = false
        for _, q in ipairs(list) do away = away or q.job ~= nil end
        if (ed <= C.BLOCK_R or eta <= C.BLOCK_S) and #blocks < (part[1] and 2 or C.FRAME_MAX) and not (part[1] and away) and frame - (S.blockF or -1e9) >= 12 then
            local m
            for _, q in ipairs(list) do if not q.job and (not m or (q.framed or 0) < (m.framed or 0)) then m = q end end
            if m then
                local k = #blocks
                local a = math.atan2(dz, dx) + (k == 0 and 0 or (k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 0.9)
                local ux, _, uz = Spring.GetUnitPosition(m.uid)
                for i = 0, #C.FRAMES - 1 do
                    local fd = UnitDefNames[C.FRAMES[(k + i) % #C.FRAMES + 1]]
                    local r = fd and (125 + (fd.zsize or 12) * 2)
                    local x, z
                    if fd then x, z = Place(T, fd, cx + math.cos(a) * r, cz + math.sin(a) * r, 64, ux, uz, 190, nil, true) end
                    if x then
                        Order(m.uid, -fd.id, { x, Gy(x, z), z, 0 })
                        m.framed, m.job, S.blockF = frame, { f = frame, x = x, z = z }, frame
                        break
                    end
                end
            end
        end
        -- back to work: what is being built, then the damaged LLTs, then each other
        for _, m in ipairs(list) do
            if m.job then
                local _, st = Ours(T, m.job.x, m.job.z, 40, S.isFrame)
                if st[1] or frame - m.job.f > 60 then
                    Order(m.uid, CMD.STOP or 0, {})                                      -- (never built on)
                    m.job, m.fix = nil, nil
                    m.fixF = nil
                end
            end
            if not m.job and frame - (m.fixF or -1e9) >= 15 then
                m.fixF = frame
                local tgt, worst = part[1], 1
                if not tgt then
                    for _, u in ipairs(done) do
                        local hp, mhp = Spring.GetUnitHealth(u)
                        if hp and hp / mhp < min(worst, 0.95) then tgt, worst = u, hp / mhp end
                    end
                    for _, q in ipairs(list) do
                        local hp, mhp = Spring.GetUnitHealth(q.uid)
                        if q ~= m and hp and hp / mhp < min(worst, 0.9) then tgt, worst = q.uid, hp / mhp end
                    end
                end
                if tgt and m.fix ~= tgt or tgt and Idle(m.uid) then m.fix = tgt; Order(m.uid, REPAIR, { tgt })
                elseif not tgt then m.fix = nil end
            end
        end
        return true
    end

    local PAT = VFS.Include("LuaUI/Widgets/bar_framework/line_transition/forward_pattern.lua").New{ Log = Log, Place = Place, Ours = Ours, Idle = Idle, Army = function(T, k) return X.ArmyMatches(T, k) end }

    -- the wall across the way at the post, as contain.lua's gaps read it: sites from the middle outward
    local function PlanPost(T, S, cx, cz, frame)
        local C = S.C
        local W = { C = C, sites = {}, teeth = 0 }
        W.ox, W.oz = S.ax, S.az                                                        -- (toward the enemy)
        W.tx, W.tz = -S.az, S.ax
        W.cx, W.cz = floor((cx + S.ax * 220) / 16) * 16, floor((cz + S.az * 220) / 16) * 16
        local step = C.PITCH / max(math.abs(W.tx), math.abs(W.tz))
        for o = 0, C.HALF, step do
            for s = -1, 1, 2 do
                if o > 0 or s > 0 then
                    local x, z = W.cx + W.tx * o * s, W.cz + W.tz * o * s
                    if x > 64 and z > 64 and x < Game.mapSizeX - 64 and z < Game.mapSizeZ - 64 then W.sites[#W.sites + 1] = { x = x, z = z, o = o * s } end
                end
            end
        end
        S.wall, S.px, S.pz, S.mode = W, cx, cz, "post"
        Log(frame, "the post: (%.0f, %.0f), %.0f from their base; %d radars and %d LLTs on the way, %d cons", cx, cz, S.togo, S.radars, S.llts, #S.men)
    end

    -- Twin Guards and teeth in turns; one job for all three (it stands sooner)
    local function Post(T, S, list, uids, cx, cz, frame)
        local C, W = S.C, S.wall
        local busy
        for _, uid in ipairs(uids) do if not Idle(uid) then busy = true end end
        if busy and frame - (S.postF or -1e9) < 25 * 30 then return end
        S.postF = frame
        local wd, td = UnitDefNames[C.WALL], UnitDefNames[C.TWIN]
        local twins, part = Ours(T, S.px, S.pz, C.PLAN and 420 or C.HALF + 200, { [C.TWIN] = true })      -- (PLAN: this post's own, the last one is STEP behind)
        S.twins = #twins
        if part[1] then for _, uid in ipairs(uids) do Order(uid, REPAIR, { part[1] }) end; return end
        local todo, up = {}, 0
        for _, s in ipairs(W.sites) do
            local there = false
            for _, w in ipairs(Spring.GetUnitsInCylinder(s.x, s.z, 24, T.teamID) or {}) do if Spring.GetUnitDefID(w) == wd.id then there = true end end
            if there then up = up + 1
            else
                local bx, bz = T.BP.SnapToBuildGrid(wd.id, s.x, s.z, 0)
                if (Spring.TestBuildOrder(wd.id, bx, Gy(bx, bz), bz, 0) or 0) ~= 0 then todo[#todo + 1] = { bx, bz } end
            end
        end
        W.teeth = up
        if frame - (S.logF or -1e9) >= 1800 then S.logF = frame; Log(frame, "post: %d Twin Guards, %d of %d teeth, %d cons", #twins, up, #W.sites, #uids) end
        local P = C.PLAN
        if P then
            -- (behind the guns, in turns; one thing at a time, all of them on it)
            local nd, ad = UnitDefNames["cornanotc"], UnitDefNames["corrl"]
            local nn, np = Ours(T, S.px, S.pz, 420, { cornanotc = true })
            local an, ap = Ours(T, S.px, S.pz, 420, { corrl = true })
            if np[1] or ap[1] then for _, uid in ipairs(uids) do Order(uid, REPAIR, { np[1] or ap[1] }) end; return end
            S.high = S.high or {}
            for _, u in ipairs(nn) do
                if not S.high[u] then
                    S.high[u] = true
                    BPR.SetHigh(u, frame)
                    local x, _, z = Spring.GetUnitPosition(u)
                    Order(u, CMD.FIGHT or 16, { x + S.ax * 60, Gy(x, z), z + S.az * 60 })
                end
            end
            local mb = T.WG and T.WG.MetalBot
            local air = mb and mb.enemyModel and mb.enemyModel.cls and mb.enemyModel.cls.air or 0
            local wantAA = air > 0 and min(P.AIR_MAX or 3, math.ceil(air / (P.AIR_PER or 300))) or 0
            local def, back, side
            if #twins >= 1 and #nn < 1 then def, back, side = nd, 130, 0
            elseif #twins >= 1 and #an < wantAA then def, back, side = ad, 60, (#an % 2 == 0 and 1 or -1) * (110 + 90 * floor(#an / 2))
            elseif #twins == 1 then def, back, side = td, -80, 220
            elseif #twins >= 2 and up >= C.TEETH and #nn < (P.NANOS or 2) then def, back, side = nd, 130, 64 end
            if def then
                local x, z = Place(T, def, S.px - S.ax * back + W.tx * side, S.pz - S.az * back + W.tz * side, 192, S.px, S.pz, 1e9)
                if x then
                    Log(frame, "post: %s at (%.0f, %.0f): %d Twin Guards, %d nanos, %d Thistles (enemy air %.0f)", def.name, x, z, #twins, #nn, #an, air)
                    Build(T, def, uids, x, z)
                    return
                end
            end
        end
        -- a Twin Guard for every TEETH teeth, the first one first: middle, then to both sides, behind the wall
        if #twins < C.TWIN_MAX and #twins * C.TEETH <= up then
            local k = #twins
            local o = (k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 220
            local x, z = Place(T, td, S.px + W.tx * o + S.ax * 80, S.pz + W.tz * o + S.az * 80, 160, S.px, S.pz, 1e9)
            if x then Build(T, td, uids, x, z); return end
        end
        for i, uid in ipairs(uids) do                                                 -- (each con its own teeth, the next ones out)
            for k = 0, 3 do
                local q = todo[i + k * #uids]
                if q then Spring.GiveOrderToUnit(uid, -wd.id, { q[1], Gy(q[1], q[2]), q[2], 0 }, k > 0 and { "shift" } or {}) end
            end
        end
    end

    local function Walk(T, S, list, uids, cx, cz, frame)
        local C = S.C
        -- how far along the way the furthest radar stands (finished; within 400 of the line)
        local rd, ahead = UnitDefNames[C.RADAR], nil
        local along = (cx - S.hx) * S.ax + (cz - S.hz) * S.az
        for _, u in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, rd.id) or {}) do
            local x, _, z = Spring.GetUnitPosition(u)
            if x then
                local a, side = (x - S.hx) * S.ax + (z - S.hz) * S.az, math.abs(-(x - S.hx) * S.az + (z - S.hz) * S.ax)
                if side <= 700 then
                    if Spring.GetUnitIsBeingBuilt(u) then
                        if Dist(x, z, cx, cz) < 250 then
                            for _, uid in ipairs(uids) do if Idle(uid) then Order(uid, REPAIR, { u }) end end
                            return
                        end
                    elseif not ahead or a > ahead then ahead = a end
                end
            end
        end
        if C.EYES then
            ahead = max(ahead or 0, 0)
            if along - ahead >= C.RADAR_STEP - 40 then
                local E, n = C.EYES, 0
                for _, u in ipairs(Spring.GetUnitsInCylinder(cx + S.ax * (E.AT or 1300), cz + S.az * (E.AT or 1300), E.R or 1100, T.teamID) or {}) do
                    local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
                    if d and (d.speed or 0) > 0 and not d.isBuilder and not Spring.GetUnitIsBeingBuilt(u) then n = n + 1 end
                end
                if n >= (E.N or 2) then
                    ahead = along
                    if along - (S.eyesAt or -1e9) >= C.RADAR_STEP then S.eyesAt = along; S.skipped = (S.skipped or 0) + 1; Log(frame, "no radar here (%d skipped): %d of our units see ahead, %.0f from their base", S.skipped, n, S.togo) end
                end
            end
        end
        if S.togo <= max(C.DIST, S.stopAt or 0) and ahead and along - ahead < C.RADAR_STEP then PlanPost(T, S, cx, cz, frame); return end
        if not ahead or along - ahead >= C.RADAR_STEP - 40 then
            if frame - (S.radF or -1e9) >= 90 then
                local x, z
                for o = 60, 660, 100 do                                                -- (in a lab's way out: further along)
                    x, z = Place(T, rd, cx + S.ax * o, cz + S.az * o, 160, cx, cz, o + 190)
                    if x then break end
                end
                if x then
                    S.radF, S.radars = frame, S.radars + 1
                    Build(T, rd, uids, x, z)
                    Log(frame, "radar %d at (%.0f, %.0f), %.0f from their base", S.radars, x, z, S.togo)
                end
            end
            return
        end
        local go = min(ahead + C.RADAR_STEP, along + S.togo - max(C.DIST, S.stopAt or 0) + 60)            -- (never past what the radar covers)
        if S.creep and frame - (S.contactF or -1e9) <= C.QUIET_S * 30 then
            local lead                                                                 -- the foremost LLT on the way
            local ld = UnitDefNames[C.LLT]
            for _, u in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, ld.id) or {}) do
                local x, _, z = Spring.GetUnitPosition(u)
                if x and not Spring.GetUnitIsBeingBuilt(u) then
                    local a, side = (x - S.hx) * S.ax + (z - S.hz) * S.az, math.abs(-(x - S.hx) * S.az + (z - S.hz) * S.ax)
                    if side <= 400 and a <= along + 435 and (not lead or a > lead) then lead = a end
                end
            end
            if not lead or along >= lead + C.CREEP - 60 then
                if frame - (S.lltF or -1e9) >= 60 then
                    local x, z = Place(T, ld, cx + S.ax * 40, cz + S.az * 40, 128, cx, cz, 150, list)
                    if x then
                        S.lltF, S.llts, S.keepGun = frame, S.llts + 1, C.PLAN and true or nil
                        Build(T, ld, uids, x, z)
                        Log(frame, "creep: LLT %d at (%.0f, %.0f), %.0f from their base", S.llts, x, z, S.togo)
                    end
                end
                return
            end
            go = min(go, lead + C.CREEP)
        end
        if frame - (S.moveF or -1e9) < 30 then return end
        S.moveF = frame
        for i, uid in ipairs(uids) do
            local side = (i - 2) * 56
            local gx, gz = S.hx + S.ax * go - S.az * side, S.hz + S.az * go + S.ax * side
            local cmd, _, _, p1, _, p3 = Spring.GetUnitCurrentCommand(uid)
            if not (cmd == MOVE and p1 and Dist(p1, p3, gx, gz) < 60) then Order(uid, MOVE, { gx, Gy(gx, gz), gz }) end
        end
    end

    -- is our ground army worth k x the enemy army seen?  (values = the two numbers)
    function X.ArmyMatches(T, k, values)
        local mb = T.WG and T.WG.MetalBot
        local foe = mb and mb.enemyModel and mb.enemyModel.cls and mb.enemyModel.cls.army or 0
        -- (counted here: mb.armyValue leaves the raiders out -- game r1: "our army 0" at 4:54 with 4 Gators and 5 Rascals, the crew held to 7:08)
        local f = Spring.GetGameFrame()
        local Q = T.fwdArmy
        if not Q or f - Q.f >= 60 then
            Q = { f = f, v = 0 }
            for _, u in ipairs(Spring.GetTeamUnits(T.teamID) or {}) do
                local d = UnitDefs[Spring.GetUnitDefID(u) or -1]
                if d and (d.speed or 0) > 0 and not d.canFly and (d.buildSpeed or 0) == 0 and #(d.weapons or {}) > 0 and not Spring.GetUnitIsBeingBuilt(u) then Q.v = Q.v + (d.metalCost or 0) end
            end
            T.fwdArmy = Q
        end
        local own = Q.v
        if values then return own, foe end
        return own >= k * foe
    end
    -- all three of the crew are out (or there will be none)
    function X.ForwardCrewOut(T)
        if not T.CFG.FORWARD_CREW then return true end
        local S = T.fwd
        return S ~= nil and (S.over or S.made >= S.C.N or S.renewed ~= nil) or false
    end

    function X.UpdateForwardCrew(T, frame)
        if not T.CFG.FORWARD_CREW then return end
        local S = State(T)
        local C = S.C
        if (S.wall and S.wall.teeth > 0 or S.old) and frame - (S.gapF or -1e9) >= 8 then      -- (also once the crew is dead)
            S.gapF = frame
        end
        if C.PATTERN and S.over then PAT.Renew(T, S, frame) end
        if S.over or frame - (S.f or -1e9) < 8 then return end
        S.f = frame
        BPR.Tick(frame)
        local mb = T.WG and T.WG.MetalBot
        local go = S.orderF or X.ArmyMatches(T, C.MATCH)
        -- AFTER_SPENT (2026-12-23): not before this much metal went into army (match_first.lua): its 3 cons held the only lab from 3:45 to 5:07, no Gator came out
        if C.AFTER_SPENT and not S.orderF and ((mb and mb.matchFirst or {}).spent or 0) < C.AFTER_SPENT then go = false end
        if not go and T.vpGo and not T.packHold and frame - (S.holdF or -1e9) > 900 then S.holdF = frame; Log(frame, "held: our army %.0f, theirs seen %.0f", X.ArmyMatches(T, 0, true)) end
        if S.made + S.pending < C.N and T.vpGo and not T.packHold and go then                  -- the opening pack is out
            if S.orderF and frame - S.orderF > (C.ORDER_S + (S.guardN and S.guardN > 0 and 45 or 0)) * 30 then S.over = #S.men == 0; if S.over then Log(frame, "no cons: the lab is gone") end end
            local cd, ld = UnitDefNames[C.UNIT], UnitDefNames[C.LAB]
            local labs = {}
            for _, lab in ipairs(cd and ld and not S.orderF and Spring.GetTeamUnitsByDefs(T.teamID, ld.id) or {}) do labs[#labs + 1] = lab end
            if C.PLAN and #labs > 1 then                                             -- (sw2: ordered from the lab without a nano, 38 s a con)
                local n = {}
                for _, lab in ipairs(labs) do local x, _, z = Spring.GetUnitPosition(lab); n[lab] = #(T.BP.NanosInRange and T.BP.NanosInRange(x, z) or {}) end
                table.sort(labs, function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return a < b end)
            end
            for _, lab in ipairs(labs) do
                if not Spring.GetUnitIsBeingBuilt(lab) and not (T.t2dEating and T.t2dEating[lab]) then
                    local gd = C.ESCORT and UnitDefNames[C.ESCORT.UNIT or "corlevlr"]
                    local function Cons() for _ = 1, C.N do X.LT.OrderCon(T.WG, lab, cd.id, frame, true) end end
                    local function Guards() for _ = 1, gd and (C.ESCORT.N or 2) or 0 do X.LT.OrderCon(T.WG, lab, gd.id, frame, true, true) end end
                    -- (an order goes in ahead of the queue: the last one given comes out first; an empty queue takes them as given)
                    if #(Spring.GetFactoryCommands and Spring.GetFactoryCommands(lab, 5) or {}) > 0 then Cons(); Guards() else Guards(); Cons() end
                    S.guardN = gd and (C.ESCORT.N or 2) or 0
                    if gd then Log(frame, "%d %s first, to walk ahead", S.guardN, gd.name) end
                    local lbk = T.WG and T.WG.LabBroker                          -- (nothing else in this lab until they are out: f1's came 24 s apart and met the first raid one by one)
                    if lbk and lbk.lb and lbk.LB.Hold then lbk.LB.Hold(lbk.lb, lab, frame + (C.ORDER_S + (gd and 30 or 0)) * 30) end
                    S.lab, S.orderF, S.pending = lab, frame, C.N
                    if C.PLAN then BPR.SetHigh(lab, frame) end
                    Log(frame, "%d %s ordered from lab %d", C.N, C.UNIT, lab)
                    break
                end
            end
            if not S.orderF then S.askF = S.askF or frame; if frame - S.askF > C.ORDER_S * 30 then S.over = true; Log(frame, "no %s for the crew", C.LAB) end end
        end
        -- the nanos in reach on the con in the lab
        if S.pending > 0 and S.lab and T.BP.NANO and frame - (S.nanoF or -1e9) >= 24 then
            S.nanoF = frame
            local cur = Spring.GetUnitIsBuilding(S.lab)
            local x, _, z = Spring.GetUnitPosition(S.lab)
            if cur and x and (X.ForwardCrewOwns(T, cur) or S.guard and S.guard[cur]) then
                for i, nid in ipairs(T.BP.NanosInRange and T.BP.NanosInRange(x, z) or {}) do
                    if i > C.NANOS then break end
                    T.BP.NANO.Assist(T.BP.NANO.PRIO.DECOM + 0.1, nid, cur)
                end
            end
        end
        local list = Alive(S)
        if C.ESCORT and mb and S.orderF then                                          -- where the crew is and where it is going, for its escort
            local ax, az, hx, hz = S.ax, S.az, S.hx, S.hz
            if not ax then
                hx, _, hz = Spring.GetUnitPosition(S.lab)
                local fx, fz = mb.foeSeen and mb.foeBX or hx and Game.mapSizeX - hx, mb.foeSeen and mb.foeBZ or hz and Game.mapSizeZ - hz
                local l = hx and max(1, Dist(hx, hz, fx, fz))
                if hx then ax, az = (fx - hx) / l, (fz - hz) / l; S.gl = l end
            end
            if ax then
                local x, z
                for _, m in ipairs(list) do local a, _, b = Spring.GetUnitPosition(m.uid); if a and not x then x, z = a, b end end
                local l = S.fx and Dist(hx, hz, S.fx, S.fz) or S.gl or 6000
                local way = l - max(C.DIST, S.stopAt or (C.PLAN and l * (1 - (C.PLAN.FIRST or 0.5))) or 0)
                mb.fwdCrew = { f = frame, x = x, z = z, ax = ax, az = az, sx = hx + ax * way, sz = hz + az * way, px = S.wall and S.px, pz = S.wall and S.pz, flee = S.flee ~= nil,
                               front = S.wall and S.wall.rows and 80 + (S.wall.rows - 1) * 112 or 80 }
            end
        end
        if #list == 0 then
            if S.made >= C.N and #S.men == 0 then
                S.over = true
                Log(frame, "the crew is gone: %d radars, %d LLTs, %d frames, %d Twin Guards, %d teeth", S.radars, S.llts, S.frames, S.twins, S.wall and S.wall.teeth or 0)
            end
            return
        end
        if not S.isFrame then S.isFrame = {}; for _, n in ipairs(C.FRAMES) do S.isFrame[n] = true end end
        local cx, cz, uids = 0, 0, {}
        for i, m in ipairs(list) do local x, _, z = Spring.GetUnitPosition(m.uid); m.x, m.z, uids[i] = x, z, m.uid; cx, cz = cx + x, cz + z end
        cx, cz = cx / #list, cz / #list
        S.hx, S.hz = S.hx or cx, S.hz or cz
        if S.guess and not S.wall then S.fx, S.guess = nil, nil end
        if not S.wall and mb and mb.foeSeen and mb.foeBX then S.fx, S.fz = mb.foeBX, mb.foeBZ end
        if not S.fx then
            S.fx, S.fz = Game.mapSizeX - S.hx, Game.mapSizeZ - S.hz                      -- (not found yet: across the map; not kept)
            S.guess = true
        end
        if not S.wall then local l = max(1, Dist(S.hx, S.hz, S.fx, S.fz)); S.ax, S.az = (S.fx - S.hx) / l, (S.fz - S.hz) / l; if C.PLAN and not S.old then S.stopAt = l * (1 - (C.PLAN.FIRST or 0.5)) end end
        S.togo = Dist(cx, cz, S.fx, S.fz)
        local v, n, eta, ex, ez = Threat(T, S, cx, cz, frame)
        -- one enemy that stays off a standing LLT does not hold them (game e1: 7:32 to 9:01 at one spot for a single Gator): on after 12 s, small ones ignored for 10 s unless near
        if n > 0 and S.mode == "fight" and not S.wall and frame - S.fightF > 360 and Dist(ex, ez, cx, cz) > 600 and #Ours(T, cx, cz, 300, { [C.LLT] = true }) > 0 then
            S.brave, S.clearF = frame + 300, -1e9
        end
        if n > 0 and frame < (S.brave or 0) and v <= C.LLT_PER * 1.5 and Dist(ex, ez, cx, cz) > 600 then n = 0 end
        if C.PATTERN and Dist(cx, cz, S.hx, S.hz) > 250 and PAT.Flee(T, S, list, uids, cx, cz, frame) then return end
        if n > 0 and Dist(cx, cz, S.hx, S.hz) > 250 and not (C.PATTERN and S.wall) then
            if Fight(T, S, list, uids, cx, cz, frame, v, n, eta, ex, ez) then S.clearF = frame; return end
        end
        if S.mode == "fight" then
            if frame - S.clearF < C.CLEAR_S * 30 then return end
            Log(frame, "clear after %d s: %d LLTs and %d frames in it, %d cons left", floor((frame - S.fightF) / 30), S.llts, S.frames - (S.frame0 or 0), #list)
            S.mode, S.moveF, S.postF = S.wall and "post" or "walk", nil, nil
            for _, m in ipairs(list) do m.fix, m.job = nil, nil; Order(m.uid, CMD.STOP or 0, {}) end
        end
        if S.mode == "order" then S.mode = "walk" end
        local _, blocks = Ours(T, cx, cz, 330, S.isFrame)
        local way = {}                                                                  -- (only the ones across their way; the others decay and give the metal back)
        for _, b in ipairs(blocks) do
            local x, _, z = Spring.GetUnitPosition(b)
            local d = UnitDefs[Spring.GetUnitDefID(b) or -1]
            local a, side = (x - cx) * S.ax + (z - cz) * S.az, math.abs(-(x - cx) * S.az + (z - cz) * S.ax)
            if not S.wall and a > 0 and side < (d and d.xsize or 12) * 4 + 30 then way[#way + 1] = b end
        end
        if way[1] then
            for i, uid in ipairs(uids) do if Idle(uid) then Order(uid, RECLAIM, { way[(i - 1) % #way + 1] }) end end
            return
        end
        local _, half = Ours(T, cx, cz, 300, { [C.LLT] = true })                       -- (one begun is finished)
        if half[1] then
            -- (user: "skip building an llt if the enemy units are gone")
            local _, _, _, _, frac = Spring.GetUnitHealth(half[1])
            if frame - (S.contactF or -1e9) > C.CLEAR_S * 30 and (frac or 1) < C.KEEP_FRAC and not S.wall and not S.keepGun then
                if S.left ~= half[1] then
                    S.left = half[1]
                    Log(frame, "nobody comes: the LLT at %.0f%% is left", 100 * (frac or 0))
                    for _, uid in ipairs(uids) do Order(uid, CMD.STOP or 0, {}) end
                end
                half = {}
            end
        end
        if half[1] and not (C.PATTERN and S.wall) then for _, uid in ipairs(uids) do if Idle(uid) then Order(uid, REPAIR, { half[1] }) end end; return end
        if not S.wall then
            -- the ground they gained; no more of it = the post is here
            if not S.bestT or S.togo < S.bestT - C.GAIN then S.bestT, S.bestF, S.stops0 = S.togo, frame, S.stops or 0 end
            S.creep = (S.stops or 0) > 0
            local lost = #S.men < (S.men0 or S.made) and S.made >= C.N
            if S.creep and Dist(cx, cz, S.hx, S.hz) > 900 and (lost or frame - S.bestF > C.HOLD_S * 30 or (S.stops or 0) - (S.stops0 or 0) >= C.HOLD_N) then
                Log(frame, "no further: %s", lost and "a con is lost" or string.format("%d alarms, %d s for %.0f of ground", (S.stops or 0) - S.stops0, floor((frame - S.bestF) / 30), S.bestT - S.togo))
                local O = S.old and S.old[#S.old]
                local A = type(C.ADVANCE) == "table" and C.ADVANCE or {}
                if O and S.togo > O.togo - (A.GAIN or 400) then
                    S.wall, S.px, S.pz, S.mode, S.advF = O.W, O.x, O.z, "post", frame
                    S.old[#S.old] = nil
                    Log(frame, "back to the post at (%.0f, %.0f)", O.x, O.z)
                    for i, uid in ipairs(uids) do Order(uid, MOVE, { O.x + (i - 1) * 48, Gy(O.x, O.z), O.z }) end
                else PlanPost(T, S, cx, cz, frame); S.advF = frame end
            end
        end
        local A = S.wall and C.ADVANCE
        if A and S.twins >= (A.TWINS or 2) and frame >= (A.FROM_S or 540) * 30 and S.togo > C.DIST + (A.GAIN or 400) and frame - (S.contactF or -1e9) >= (A.QUIET_S or 40) * 30
           and frame - (S.advF or -1e9) >= (A.AGAIN_S or 90) * 30 and X.ArmyMatches(T, A.MATCH or 1.5) then
            local own, foe = X.ArmyMatches(T, 0, true)
            S.old = S.old or {}
            S.old[#S.old + 1] = { W = S.wall, x = S.px, z = S.pz, togo = S.togo }
            Log(frame, "the crew goes on from its post: %d Twin Guards, %d teeth, quiet for %.0f s, our army %.0f, theirs seen %.0f, %.0f from their base", S.twins, S.wall.teeth,
                math.min(9999, (frame - (S.contactF or 0)) / 30), own, foe, S.togo)
            if C.PLAN then S.stopAt = S.togo - (C.PLAN.STEP or 550) end
            S.wall, S.mode, S.stops, S.stops0, S.bestT, S.men0, S.twins, S.moveF, S.postF = nil, "walk", 0, 0, nil, #S.men, 0, nil, nil
            for _, uid in ipairs(uids) do Order(uid, CMD.STOP or 0, {}) end
        end
        if C.PLAN and S.wall and mb then mb.fwdPost = { x = S.px, z = S.pz, ax = S.ax, az = S.az, f = frame } end
        if S.wall and C.PATTERN then PAT.Step(T, S, list, uids, cx, cz, frame)
        elseif S.wall then Post(T, S, list, uids, cx, cz, frame) else Walk(T, S, list, uids, cx, cz, frame) end
    end

    function X.ForwardCrewCreated(T, uid, defID, builderID)
        local S = T.fwd
        if S and S.isFrame and builderID and S.isFrame[(UnitDefs[defID] or {}).name] then                    -- a lab frame is placed: off it at once
            for _, m in ipairs(S.men) do
                if m.uid == builderID then
                    S.frames, m.job, m.fix, m.fixF = S.frames + 1, nil, nil, nil
                    Order(m.uid, CMD.STOP or 0, {})
                    return
                end
            end
        end
        if S and (S.guardN or 0) > 0 and builderID and builderID == S.lab and (UnitDefs[defID] or {}).name == (S.C.ESCORT.UNIT or "corlevlr") then
            S.guardN = S.guardN - 1
            S.guard = S.guard or {}; S.guard[uid] = true
            local mb = T.WG and T.WG.MetalBot
            if mb then mb.fwdGuards = mb.fwdGuards or {}; mb.fwdGuards[uid] = true end
            return
        end
        if S and S.pending > 0 and builderID and builderID == S.lab and (UnitDefs[defID] or {}).name == S.C.UNIT then
            S.pending, S.made = S.pending - 1, S.made + 1
            local lbk = T.WG and T.WG.LabBroker
            if S.pending == 0 and S.C.PLAN then BPR.SetLow(builderID) end
            if S.pending == 0 and lbk and lbk.lb and lbk.LB.Release then lbk.LB.Release(lbk.lb, builderID) end
            S.men[#S.men + 1] = { uid = uid }
        end
    end
    function X.ForwardCrewOwns(T, uid)
        for _, m in ipairs(T.fwd and T.fwd.men or {}) do if m.uid == uid then return true end end
        return false
    end
    function X.ForwardCrewFinished(T, uid)
        if not X.ForwardCrewOwns(T, uid) then return end
        X.LT.AdoptCon(T, uid, "forward")
        Spring.GiveOrderToUnit(uid, CMD.STOP or 0, {}, {})
        if T.fwd.C.PLAN then BPR.SetHigh(uid, T.frame) end
        Log(T.frame, "con %d is out", uid)
    end
end

return M
