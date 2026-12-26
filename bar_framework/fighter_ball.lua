-- bar_framework/fighter_ball.lua  (fighter_screen BALL; false = off, the posts / hunt / escort of fighter_screen as before)
-- 2026-12-25, question #272: the user's own game v Blitz against the bot's.  User: "I was able to have air control the whole game just because I know
-- how to use figs".  Measured from both replays (air_study_log.lua), 10:00-13:59: alive 33 v 22, but the biggest group 25 v 7; enemy fighters shot down
-- 147 for 115 lost v 87 for 85.  The user's fighters are ONE ball that MOVES through what it fights (67% of the engaged time on a move order: it shoots
-- in passing and stays together); the bot's stood on ten posts, hunted only air-to-ground, and peeled off one by one to chase.
--
-- BALL     every free fighter is in it.  Its middle = the densest 700 cell and the ones round it.
-- JOINERS  a fighter further than JOIN_R from the ball flies to it; with the ball out past FAR_R the ones at home fly when JOIN_N of them are there
--          (a lone one is what the enemy's fighters kill).  They wait at the station, over our side: air may wait.
-- TARGET   any enemy aircraft seen in the last FRESH frames, fighters too, as clusters.  Taken when the ball is worth RATIO x the fighters there and
--          the ground AA there is under AA_MAX x the ball.  Air-to-ground near our eco or the raiders counts AG_W x; far ones cost distance.
-- WASPS    a pack of WING_N or more past WING_AXIS of the way to the enemy gets the whole ball, unless a target is within WING_LEASH of the pack.
-- SMALL    a ball that is still small stays on our side: their fighters come to it one at a time.
-- STATION  nothing to kill: over the raiders' group, else in front of our base.  Out of enemy ground AA, else back toward home.
-- One op ("fighterball") on the shared board.  O(fighters + enemy air) once a second.  [FB] rows.
local WAR = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
local M = {}

M.CFG = {
    CELL = 700, JOIN_R = 900, JOIN_N = 5, FAR_R = 3500,
    FRESH = 120, CLUSTER_R = 900, RATIO = 1.5, AA_MAX = 0.5, AG_W = 2, REACH = 4500, KEEP = 1.3,
    DEEP = 0.75,                       -- past this share of the way to the enemy base only with the Wasps
    SMALL = { N = 25, STAND = 0.22, REACH = 0.4 },   -- under N fighters in the ball: it stands at most STAND of the way to the enemy base and hunts to REACH (the user's stood at
                                       -- 0.02-0.3 until 11:00 with 5-20 fighters, then went to 0.43-1.07 with 26-31;
                                       -- the next game ~14 against as many stood at 0.14-0.25 to 16:20: 159 shot down for 64, and went over with 35-45)
    WING_N = 6, WING_AXIS = 0.4, WING_LEASH = 1500,
    PAST = 500,                        -- move orders end this far behind the target: through it, not to it
    STEP = 250,                        -- a new order only when the goal moved this much
    LOG_EVERY = 900,
    -- RAID (user 2026-12-26, questions #281, studies/2026-12-26_user_explains_fighters.md): "you hold them on the right side of the map but only send them in if the enemy responds with
    -- air to ground" / "if there is enough ground aa with the group you don't need to send the figs in" / "you don't care about losing figs as long as you kill air to ground".
    --   HOLD   the station is on the raiders' side, stepped back out of ground AA and away from more fighters than ours; small balls too
    --   HELP   air-to-ground within NEAR of the raiders (or our base) and more than AA_KILL x the AA units with the group: the ball goes when it is GO x HALF of all their aircraft there
    --          (arena, 1,400 fights: then ~80% of the Shurikens die, whoever guards them; at 1.5 x nearly all).  No limit on how deep, ground AA there under AA_MAX x the ball
    --   LEAVE  their fighters alone over nothing of ours, and air-to-ground that is on nobody (or on scouts)
    --   BOX    moves end in rows of 8, 64 apart (the engine's alt move): 16 v 10 Shurikens + 16 fighters 75% won for 5.6 lost, all to one point 38% for 11.6
    --   AIM    inside AIM_R each fighter gets its own Shuriken, two to one
    --   BALL   the ball stays the group it was (KEEP_BALL) while new ones pile up at home: the densest place was often the lab, so the front was called home and flew back and forth in
    --          ones (2026-12-26 sy1 9:38-9:49: seven shot down 3,000-4,400 from "the ball").  New ones leave the base JOIN_N at a time
    --   EVEN   it stands beside the raid only with EVEN x the most fighters of theirs seen at once in SEEN_S seconds, else at SMALL.STAND ("just use how many we have seen on the map at once")
    RAID = false,                      -- {} = { NEAR = 1200, GO = 1, AA_KILL = 1.8, AA_R = 900, AIM_R = 900, KEEP_BALL = 2, EVEN = 0.8, SEEN_S = 60, LOOSE = 200, WIDE = 6, FIGHT_R = 1500 }
    --   LOOSE  against fighters (#290, 2026-12-25, 672 arena duels): rows of WIDE, LOOSE apart, and FIGHT once theirs are within FIGHT_R of the ball.  In a box 64 apart they all shoot the same few
    --          (0 of 24 won on MOVE, 8 on FIGHT), 200 apart on FIGHT 20-24 of 24.  LOOSE = 64 and FIGHT_R = 0: the alt box as before
    -- user 2026-12-25 (#281): "you can't run away with figs ... Figs can only shoot forward and have the same move speed so if you run away they just get shot for free."
    FACE = 1300,                       -- a fighter of theirs this near the ball, or a joiner: at it and through it, whatever the odds; false = off
    FACE_DEEP = 0.4,                   -- ... as far as this share of the way to the enemy base (the Wasps' escort: anywhere).  Kills per loss 1.2 before FACE (6 games), 0.74 with it (9), 0.95 with
                                       -- this limit (3): NOT shown to help.  Most die on the enemy's side while the ball's place is at home, before FACE too: whose they are is open (#281)
    -- user 2026-12-25 (#282): "I also used the figs to try and kill air cons to slow down the expansion": air constructors are targets worth CONS x their price
    CONS = 6, CONS_DEEP = 0.6, CONS_AA = 0.1,      -- as far as CONS_DEEP of the way, under CONS_AA x the ball in ground AA; CONS = false: off
}
local C = M.CFG
local AC = VFS.Include("LuaUI/Widgets/bar_framework/air_cover.lua")
local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
local S = { goal = {}, logF = -1e9 }

local function Worth(uid)
    local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
    return d and ((d.metalCost or 0) + (d.energyCost or 0) / 70) or 0
end

-- the densest place: { x, z, n }
local function Densest(list, keep, px, pz)         -- keep: the place within 1200 of (px, pz), last time's, counts keep x
    local g, best, bn = {}, nil, 0
    for _, u in ipairs(list) do
        local k = floor(u.x / C.CELL) * 1000 + floor(u.z / C.CELL)
        local c = g[k] or { n = 0, x = 0, z = 0 }
        g[k] = c
        c.n, c.x, c.z = c.n + 1, c.x + u.x, c.z + u.z
    end
    for k in pairs(g) do
        local n, x, z = 0, 0, 0
        for i = -1, 1 do for j = -1, 1 do
            local c = g[k + i * 1000 + j]
            if c then n, x, z = n + c.n, x + c.x, z + c.z end
        end end
        x, z = x / n, z / n
        local w = keep and px and n >= 3 and (x - px) ^ 2 + (z - pz) ^ 2 <= 1200 ^ 2 and n * keep or n
        if w > bn or w == bn and k < best.k then best, bn = { k = k, x = x, z = z }, w end
    end
    return best, bn
end

-- o = { WG, ARMY, EI, MM, uids, body = fn, base = {x, z} }; every uid gets its order here.  on[uid] is set for each of them.
function M.Step(frame, o, on)
    if type(o.cfg) == "table" and not S.cfg then S.cfg = true; for k, v in pairs(o.cfg) do C[k] = v end end
    local W = WAR.Get(o.WG)
    local hx, hz = o.MM.Home()
    local ex, ez = o.MM.Foe()
    local list = {}
    for _, uid in ipairs(o.uids) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if x then list[#list + 1] = { uid = uid, x = x, z = z, v = Worth(uid) } end
    end
    if #list == 0 or not (hx and ex) then W.Drop("fighterball"); return end
    local L2 = max(1, (ex - hx) ^ 2 + (ez - hz) ^ 2)
    local function Axis(x, z) return ((x - hx) * (ex - hx) + (z - hz) * (ez - hz)) / L2 end
    local ball = Densest(list, C.RAID and (C.RAID.KEEP_BALL or 2), S.bx, S.bz)
    S.bx, S.bz = ball.x, ball.z
    local val, nb, set = 0, 0, {}
    for _, u in ipairs(list) do
        u.d = sqrt((u.x - ball.x) ^ 2 + (u.z - ball.z) ^ 2)
        if u.d <= C.JOIN_R then nb, val = nb + 1, val + u.v end
        set[u.uid] = true
    end

    -- enemy aircraft as clusters, enemy ground AA as a list
    local air, aa = {}, {}
    for _, rec in ipairs(o.EI.ArmedRecords()) do
        local c = rec.c
        if c.air then
            if frame - rec.frame <= C.FRESH then
                local hit
                for _, q in ipairs(air) do if (q.x - rec.x) ^ 2 + (q.z - rec.z) ^ 2 <= C.CLUSTER_R ^ 2 then hit = q; break end end
                if not hit and #air < 24 then hit = { x = rec.x, z = rec.z, f = 0, g = 0, n = 0, ag = {} }; air[#air + 1] = hit end
                if hit then
                    hit.n = hit.n + 1
                    if c.hitsGnd == false then hit.f = hit.f + (c.value or 0) else hit.g = hit.g + (c.value or 0); hit.ag[#hit.ag + 1] = rec end
                end
            end
        elseif c.hitsAir and (not c.mobile or frame - rec.frame <= 300) then
            aa[#aa + 1] = { x = rec.x, z = rec.z, r = (c.range or 800) + 150, w = (c.value or 0) * (c.aaOnly and 1 or 0.25) }
        end
    end
    if C.CONS then
        for _, rec in ipairs(o.EI.EcoRecords()) do
            local c = rec.c
            if c.air and c.builder and c.mobile and frame - rec.frame <= C.FRESH and #air < 24 then
                air[#air + 1] = { x = rec.x, z = rec.z, f = 0, g = (UnitDefs[rec.defID] or {}).metalCost and UnitDefs[rec.defID].metalCost * C.CONS or 0, n = 1, con = true }
            end
        end
    end
    local function AA(x, z)
        local w = 0
        for _, a in ipairs(aa) do if (a.x - x) ^ 2 + (a.z - z) ^ 2 <= a.r ^ 2 then w = w + a.w end end
        return w
    end
    local bx, bz, bn = nil, nil, 0
    if o.body then bx, bz, bn = o.body() end
    if (bn or 0) < 4 then bx = nil end

    -- the Wasps
    local wing, wx, wz = nil, nil, nil
    local ww = o.WG and o.WG.MetalBot and o.WG.MetalBot.waspWing
    if ww then
        wx, wz = ww.Cover()
        if wx and Axis(wx, wz) >= C.WING_AXIS and (ww.Count and ww.Count() or 0) >= C.WING_N then wing = true end
    end

    local small = nb < C.SMALL.N
    -- RAID: who needs the ball
    local R = C.RAID and { NEAR = C.RAID.NEAR or 1200, GO = C.RAID.GO or 1, AA_KILL = C.RAID.AA_KILL or 1.8, AA_R = C.RAID.AA_R or 900, AIM_R = C.RAID.AIM_R or 900, EVEN = C.RAID.EVEN or 0.8, SEEN_S = C.RAID.SEEN_S or 60, LOOSE = C.RAID.LOOSE or 200, WIDE = C.RAID.WIDE or 6, FIGHT_R = C.RAID.FIGHT_R or 1500 } or nil
    local groupAA = 0
    if R and bx then
        groupAA = AC.GroupAA(bx, bz, R.AA_R, Spring.GetMyTeamID())
    end
    local function Needed(t)                                    -- true: there is something of ours under it that cannot deal with it; also how many aircraft are there
        local n, all = 0, 0
        for _, q in ipairs(air) do if not q.con and (q.x - t.x) ^ 2 + (q.z - t.z) ^ 2 <= 1200 ^ 2 then n, all = n + #q.ag, all + q.n end end
        if #t.ag == 0 then return false, all end
        if wing and (t.x - wx) ^ 2 + (t.z - wz) ^ 2 <= R.NEAR ^ 2 then return true, all end
        if o.MM.BaseDist and o.MM.BaseDist(t.x, t.z) <= 1500 then return true, all end
        return bx ~= nil and (t.x - bx) ^ 2 + (t.z - bz) ^ 2 <= R.NEAR ^ 2 and n > R.AA_KILL * groupAA, all
    end
    -- the target
    local best, bs
    for _, t in ipairs(air) do
        local need, theirs = false, 0
        if R and not t.con then need, theirs = Needed(t) end
        local near = wing and sqrt((t.x - wx) ^ 2 + (t.z - wz) ^ 2) or sqrt((t.x - ball.x) ^ 2 + (t.z - ball.z) ^ 2)
        -- other fighters of theirs close by come to help it
        local f = 0
        for _, q in ipairs(air) do if (q.x - t.x) ^ 2 + (q.z - t.z) ^ 2 <= 1800 ^ 2 then f = f + q.f end end
        local ours = o.MM.BaseDist and o.MM.BaseDist(t.x, t.z) <= 1500 or bx and (t.x - bx) ^ 2 + (t.z - bz) ^ 2 <= 1800 ^ 2
        if near <= (wing and C.WING_LEASH or ours and 1e9 or C.REACH) and (wing or Axis(t.x, t.z) <= (t.con and C.CONS_DEEP or small and C.SMALL.REACH or C.DEEP)) and val >= C.RATIO * f and AA(t.x, t.z) <= (t.con and C.CONS_AA or C.AA_MAX) * val and (not R or t.con or wing)
           or need and nb >= R.GO * theirs / 2 and AA(t.x, t.z) <= C.AA_MAX * val then
            local s = (t.f + t.g * (ours and C.AG_W or 1)) / (1500 + near) * (need and 20 or 1)
            if S.tx and (t.x - S.tx) ^ 2 + (t.z - S.tz) ^ 2 <= C.CLUSTER_R ^ 2 then s = s * C.KEEP end
            if not bs or s > bs then best, bs = t, s end
        end
    end
    S.tx, S.tz = best and best.x, best and best.z

    local sx, sz = bx, bz                                       -- the station
    if not sx then
        local r = (o.MM.BaseRadius and o.MM.BaseRadius() or 0) + 600
        local d = sqrt(L2)
        sx, sz = o.base.x + (ex - hx) / d * r, o.base.z + (ez - hz) / d * r
    end
    local a = Axis(sx, sz)
    local even = false
    if R then                                                   -- (the most of their fighters seen at once lately)
        local n = 0
        for _, rec in ipairs(o.EI.ArmedRecords()) do if rec.c.air and rec.c.hitsGnd == false and frame - rec.frame <= C.FRESH then n = n + 1 end end
        if n >= (S.seen or 0) or frame - (S.seenF or -1e9) > R.SEEN_S * 30 then S.seen, S.seenF = n, frame end
        even = nb >= max(3, R.EVEN * S.seen)
    end
    if R and bx and even then                                   -- (beside the raid, not among more fighters than ours)
        for _ = 1, 16 do
            local f = 0
            for _, q in ipairs(air) do if (q.x - sx) ^ 2 + (q.z - sz) ^ 2 <= 1800 ^ 2 then f = f + q.f end end
            if f <= val then break end
            local d = max(1, sqrt((hx - sx) ^ 2 + (hz - sz) ^ 2))
            if d < 400 then break end
            sx, sz = sx + (hx - sx) / d * 300, sz + (hz - sz) / d * 300
        end
    elseif small and a > C.SMALL.STAND then                         -- back along the way to the base
        local k = C.SMALL.STAND / a
        sx, sz = hx + (sx - hx) * k, hz + (sz - hz) * k
    end
    for _ = 1, 12 do
        if AA(sx, sz) <= 0.1 * val then break end
        local d = max(1, sqrt((hx - sx) ^ 2 + (hz - sz) ^ 2))
        if d < 400 then break end
        sx, sz = sx + (hx - sx) / d * 300, sz + (hz - sz) / d * 300
    end

    local what, gx, gz = "station", sx, sz
    if best then
        local d = max(1, sqrt((best.x - ball.x) ^ 2 + (best.z - ball.z) ^ 2))
        what, gx, gz = "kill", best.x + (best.x - ball.x) / d * C.PAST, best.z + (best.z - ball.z) / d * C.PAST
        if AA(gx, gz) > C.AA_MAX * val then gx, gz = best.x, best.z end
    elseif wing then what, gx, gz = "wasps", wx, wz end

    -- their fighters are on us: never the tail to them
    local function Near(x, z)
        local q, qd
        for _, t in ipairs(air) do
            if t.f > 0 and (wing or Axis(t.x, t.z) <= C.FACE_DEEP) then local d = sqrt((t.x - x) ^ 2 + (t.z - z) ^ 2); if d <= C.FACE and (not qd or d < qd) then q, qd = t, d end end
        end
        return q
    end
    local function Through(x, z, t)
        local d = max(1, sqrt((t.x - x) ^ 2 + (t.z - z) ^ 2))
        return t.x + (t.x - x) / d * C.PAST, t.z + (t.z - z) / d * C.PAST
    end
    local face = C.FACE and Near(ball.x, ball.z)
    if face and (what ~= "kill" or best ~= face) then what, gx, gz = "face", Through(ball.x, ball.z, face) end

    -- LOOSE: their nearest fighters, if within FIGHT_R: at them on FIGHT (each turns after its own)
    local duel, dd
    if R then
        for _, t in ipairs(air) do
            local d = sqrt((t.x - ball.x) ^ 2 + (t.z - ball.z) ^ 2)
            if t.f > 0 and d <= R.FIGHT_R and (not dd or d < dd) then duel, dd = t, d end
        end
        if duel then gx, gz = duel.x, duel.z; if what ~= "kill" then what = "duel" end end
    end

    -- joiners: the ones out of the ball; far from it they collect at the station first
    local atS = 0
    for _, u in ipairs(list) do if u.d > C.JOIN_R and (u.x - sx) ^ 2 + (u.z - sz) ^ 2 <= C.JOIN_R ^ 2 then atS = atS + 1 end end
    local atH = 0
    for _, u in ipairs(list) do if R and u.d > C.JOIN_R and (o.MM.BaseDist and o.MM.BaseDist(u.x, u.z) or 1e9) <= 600 then atH = atH + 1 end end
    local out = 0
    -- BOX: rows of 8 across the way the ball flies; AIM: the Shurikens round the target, two fighters each
    local slot, aim = 0, nil
    local ux, uz = gx - ball.x, gz - ball.z
    local ul = max(1, sqrt(ux * ux + uz * uz)); ux, uz = ux / ul, uz / ul
    if R and best and #(best.ag or {}) > 0 then aim = {}; for _, q in ipairs(air) do if q.ag and (q.x - best.x) ^ 2 + (q.z - best.z) ^ 2 <= 1200 ^ 2 then for _, r in ipairs(q.ag) do aim[#aim + 1] = { uid = r.uid, x = r.x, z = r.z, n = 0 } end end end end
    for _, u in ipairs(list) do
        local x, z = gx, gz
        if R and u.d <= C.JOIN_R then
            local i, r = slot % R.WIDE, floor(slot / R.WIDE); slot = slot + 1
            local across, back = (i - (R.WIDE - 1) / 2) * R.LOOSE, r * R.LOOSE
            x, z = gx - uz * across - ux * back, gz + ux * across - uz * back
        end
        if u.d > C.JOIN_R then
            out = out + 1
            x, z = ball.x, ball.z
            if R then                                           -- (at the base until JOIN_N of them are there, or it is one of the group on its way)
                local hd = o.MM.BaseDist and o.MM.BaseDist(u.x, u.z) or 1e9
                if hd <= 600 and atH < C.JOIN_N and u.d > 1500 then x, z = o.base.x, o.base.z end
            elseif u.d > C.FAR_R and atS < C.JOIN_N then x, z = sx, sz end
            local t = C.FACE and Near(u.x, u.z)
            if t then x, z = Through(u.x, u.z, t) end
        end
        x, z = max(64, min(Game.mapSizeX - 64, x)), max(64, min(Game.mapSizeZ - 64, z))
        local g = S.goal[u.uid]
        local tgt, td
        for _, a in ipairs(aim or {}) do
            local d = (a.x - u.x) ^ 2 + (a.z - u.z) ^ 2 + (a.n >= 2 and 4e6 or 0) - (g and g.t == a.uid and 90000 or 0)
            if d <= 4e6 + R.AIM_R ^ 2 and (d < R.AIM_R ^ 2 or a.n >= 2) and (not td or d < td) then tgt, td = a, d end
        end
        if tgt and Spring.GetUnitPosition(tgt.uid) then
            tgt.n = tgt.n + 1
            if not g or g.t ~= tgt.uid or o.ARMY.RoleOf(u.uid) ~= "AIR_SCREEN" or (Spring.GetUnitCommandCount and Spring.GetUnitCommandCount(u.uid) or 1) == 0 then
                o.ARMY.Claim(o.ARMY.PRIO.HOME_GUARD, u.uid, { role = "AIR_SCREEN", cmd = CMD.ATTACK, targetID = tgt.uid, interval = 3, resend = true }, frame)
                S.goal[u.uid] = { x = tgt.x, z = tgt.z, f = frame, t = tgt.uid }
            end
            on[u.uid] = S.goal[u.uid]
        else
        if g and g.t then g = nil end
        local cmd = duel and u.d <= C.JOIN_R and CMD.FIGHT or CMD.MOVE
        if not g or g.cmd ~= cmd or o.ARMY.RoleOf(u.uid) ~= "AIR_SCREEN" or (g.x - x) ^ 2 + (g.z - z) ^ 2 > C.STEP ^ 2 or frame - g.f > 150 then
            o.ARMY.Claim(o.ARMY.PRIO.HOME_GUARD, u.uid, { role = "AIR_SCREEN", cmd = cmd, x = x, z = z }, frame)
            S.goal[u.uid] = { x = x, z = z, f = frame, cmd = cmd }
        end
        on[u.uid] = S.goal[u.uid]
        end
    end
    for uid in pairs(S.goal) do if not set[uid] then S.goal[uid] = nil end end
    W.Post("fighterball", { owner = "fighter_ball", domain = "air", phase = (best or face or duel) and "fight" or wing and "go" or "hold", x = ball.x, z = ball.z, tx = gx, tz = gz, value = val, units = set }, frame)
    if frame - S.logF >= C.LOG_EVERY or what ~= S.what and frame - S.logF >= 150 then
        S.logF, S.what = frame, what
        Spring.Echo(string.format("[FB] %d:%02d %s: %d of %d fighters together at (%d, %d), %d joining, going to (%d, %d)%s; %d enemy air group(s) seen, %d fighters at once", floor(frame / 1800), floor(frame / 30) % 60,
            what, nb, #list, ball.x, ball.z, out, gx, gz, best and string.format(" for %d aircraft (fighters %.0f, others %.0f)", best.n, best.f, best.g) or "", #air, S.seen or 0))
    end
end

return M
