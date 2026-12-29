-- bar_framework/fighter_screen.lua  (unit_runtime FIGHTER_SCREEN; nil = off)
-- 2026-11-26, CORE_T1G_AIR, user: "You would want to make figs to prevent the bombers from getting scouted.  You have the figs spread around the
-- base to prevent scouting" ... "Don't have fighters stay as a screen when the bombing run goes out ... It is an all in you send everyone."
--
-- POSTS   POSTS points on a ring R_OUT outside the eco footprint (map_model Base / BaseRadius), FRONT_W x as dense on the half that faces
--         the enemy (map_model Foe; the home -> foe axis), clamped onto the map.
-- SCREEN  every fighter (air, dedicated AA, not a bomber) that nobody above home-guard priority holds is claimed through army_broker (role
--         "AIR_SCREEN", HOME_GUARD priority) and FIGHTs at a post -- fighters spread round-robin over the posts (stable: by unit id), so enemy
--         scouts that come to look at the bombers' bank meet a fighter.  At most MAX.
-- WAVES   bomb_run's launch takes AIR_SCREEN fighters as escort (its ESCORT_FROM, RAID priority, ALL_FIGHTERS): the whole screen goes with a
--         wave; fighters come back to the screen when the wave releases them (and new ones join it as they are built).
-- Runs every EVERY frames, O(fighters + posts).  [FS] rows on the log channel FS (off by default).
local LOG_FS = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("FS")
local M = {}
local BC = VFS.Include("LuaUI/Widgets/bar_framework/bot_config.lua")

M.CFG = {
    EVERY    = 30,
    POSTS    = 10,
    R_OUT    = 1400,     -- posts this far outside the eco footprint's radius
    FRONT_W  = 2,        -- posts on the enemy-facing half per post on the back half
    MAX      = 1000,     -- fighters on the screen at most
    REORDER_R = 500,     -- a screen fighter farther than this from its post gets its order again (else the broker's last order stands)
    MARGIN   = 200,      -- posts stay this far inside the map
    LOG_EVERY = 1800,
    -- AG_HUNT (2026-12-16, user: "Part of the issues is just not enough figs ... How you use figs is you only send them in to kill air to ground
    -- units.  The shuriken form the enemy bot got good value"): enemy air-to-ground units (armed air that hits the ground: Shurikens, gunships,
    -- bombers) seen in the last FRESH frames within BASE_R of our eco or GROUP_R of one of our attack groups are hunted: each such cluster
    -- (CLUSTER_R) gets screen fighters until they are worth RATIO x it, the best (value) first, at most TARGETS of them; a cluster whose enemy AA
    -- (enemy_intel ThreatAt air) is over AA_MAX x the fighters sent is left alone.  The rest stay on the posts.  { FRESH = 150, BASE_R = 2500,
    -- GROUP_R = 2000, CLUSTER_R = 700, RATIO = 1.5, TARGETS = 3, AA_MAX = 0.5 }
    AG_HUNT = false,
    -- COVER { N, AA_MAX } (user 2026-12-23: Tigers need "aa with them or fighter coverage"): N of the fighters not on a hunt stay over each big raid group (click_army BIG)
    -- while the enemy AA known there is under AA_MAX metal
    COVER = false,
    -- BODY (2026-12-24, question #202; game fp2: 103 of 269 Gators / Brutes died STUNNED by their Shurikens while we had 1 fighter at 8:00 of the 24 the labs' target asked for): fighters
    -- over the raiders' group (early_pair GROUP).  Known enemy air-to-ground (seen in the last SEEN frames) worth v: ceil(v x K / a fighter) of them, MIN..MAX, first call on the free ones and an
    -- urgent lab request for the rest.  They go for the air-to-ground within REACH of the group, else fly over it; BACK behind it while the AA known there is over AA_MAX x theirs.
    -- { K = 1, MIN = 3, MAX = 12, SEEN = 1800, REACH = 1500, AA_MAX = 1.0, BACK = 900 }
    -- TRUCKS (in BODY; nil = off; 2026-12-24, #240, game lk11: 59 of the 77 raiders lost 9:00-11:00 died stunned; over six games an AA truck killed 3.2 aircraft and hardly ever died, a fighter 0.66):
    -- AA trucks (UNIT) drive BACK behind the group's middle: MIN from the first FROM metal of enemy air-to-ground known, one more for every PER, MAX at most; asked of the labs ahead of the queue
    -- (they are slow, 52: the first must leave when the first Shurikens are seen)
    BODY = false,
    -- BALL (2026-12-25, #272): all free fighters as one group that kills enemy aircraft, fighters too, and goes with the Wasps (fighter_ball.lua, true or its options);
    -- then BODY only asks the labs, and the posts / hunt / covers are not used (a bomb wave still takes them)
    BALL = false,
}
M.TRUCKS = { UNIT = "cormist", MIN = 2, FROM = 100, PER = 350, MAX = 8, BACK = 120, SPREAD = 110 }
local CFG = M.CFG

local ARMY, UQ, MM, EI, GroupsFn, BodyFn
local teamID
local S = { posts = nil, postsF = -1e9, nextLog = 0, on = {} }

-- roles a screen fighter may be taken from (lower priority than HOME_GUARD, or idle); anything else (a wave, a hunt, a retreat) is left alone
local TAKE = { HOME_GUARD = true, AIR_SCREEN = true, MUSTER = true, LINE = true, BLOB = true, AIRWING = true }

function M.Init(o)
    ARMY, UQ, MM, teamID, EI, GroupsFn = o.ARMY, o.UQ, o.MM, o.teamID, o.EI, o.groups
    BodyFn = o.body
    S.WG = o.WG
    BC.Apply("fighter_screen", CFG, o.cfg, o.label)
end

local function Posts(frame)
    if S.posts and frame - S.postsF < 900 then return S.posts end
    local bx, bz = MM.Base()
    if not bx then bx, bz = MM.Home() end
    if not bx then return nil end
    local fx, fz = MM.Foe()
    local th0 = fx and math.atan2(fz - bz, fx - bx) or 0
    local r = (MM.BaseRadius() or 0) + CFG.R_OUT
    local n = math.max(2, CFG.POSTS)
    local nFront = math.max(1, math.floor(n * CFG.FRONT_W / (CFG.FRONT_W + 1) + 0.5))
    local nBack = math.max(0, n - nFront)
    local mapX, mapZ = MM.MapSize()
    local out = {}
    local function add(a)
        local x, z = bx + r * math.cos(a), bz + r * math.sin(a)
        x = math.max(CFG.MARGIN, math.min((mapX or 1e9) - CFG.MARGIN, x))
        z = math.max(CFG.MARGIN, math.min((mapZ or 1e9) - CFG.MARGIN, z))
        out[#out + 1] = { x = x, z = z }
    end
    for i = 1, nFront do add(th0 - math.pi / 2 + math.pi * (i - 0.5) / nFront) end          -- the enemy-facing half
    for i = 1, nBack do add(th0 + math.pi / 2 + math.pi * (i - 0.5) / nBack) end            -- the back half
    S.posts, S.postsF = out, frame
    return out
end

-- AG_HUNT: the enemy air-to-ground clusters worth hunting, best first: { x, z, v }
local function AgTargets(frame)
    local H = CFG.AG_HUNT
    if not (H and EI and EI.ArmedRecords) then return nil end
    if type(H) ~= "table" then H = {} end
    local fresh, baseR, groupR, cr = H.FRESH or 150, H.BASE_R or 2500, H.GROUP_R or 2000, H.CLUSTER_R or 700
    local gs = GroupsFn and GroupsFn() or {}
    local pts = {}
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.air and c.armed and c.hitsGnd ~= false and not c.scout and frame - rec.frame <= fresh then
            local ok = MM.BaseDist and MM.BaseDist(rec.x, rec.z) <= baseR
            if not ok then
                for _, g in ipairs(gs) do
                    if g.state == "attack" and g.cx and (g.cx - rec.x) ^ 2 + (g.cz - rec.z) ^ 2 <= groupR * groupR then ok = true; break end
                end
            end
            if ok then pts[#pts + 1] = { x = rec.x, z = rec.z, v = c.value or 0 } end
        end
    end
    if #pts == 0 then return nil end
    table.sort(pts, function(a, b) return a.v > b.v end)
    local out = {}
    for _, p in ipairs(pts) do
        local hit
        for _, q in ipairs(out) do if (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2 <= cr * cr then hit = q; break end end
        if hit then hit.v = hit.v + p.v elseif #out < (H.TARGETS or 3) then out[#out + 1] = { x = p.x, z = p.z, v = p.v } end
    end
    table.sort(out, function(a, b) return a.v > b.v end)
    return out, H
end

local fighterDef = {}
local function IsFighter(defID)
    local v = fighterDef[defID]
    if v == nil then
        v = UQ.is_air(defID) and UQ.is_dedicated_aa(defID) and not UQ.is_bomber(defID) and true or false
        fighterDef[defID] = v
    end
    return v
end

-- BODY TRUCKS: v = the enemy air-to-ground known; (bx, bz) the group's middle, nil without one
local function Trucks(frame, T, v, bx, bz, LO)
    if type(T) ~= "table" then T = {} end
    local function O(k) if T[k] ~= nil then return T[k] end return M.TRUCKS[k] end
    local ud = UnitDefNames and UnitDefNames[O("UNIT")]
    if not ud then return end
    local mine = UQ.snapshot(teamID).byDef[ud.id] or {}
    local want = v >= O("FROM") and math.min(O("MAX"), math.max(O("MIN"), math.ceil(v / O("PER")))) or 0
    if LO then
        if #mine < want then LO.Request("bodytruck", { picks = { ud.name }, n = want - #mine, tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false }) else LO.Drop("bodytruck") end
    end
    if not bx or #mine == 0 then return end
    local ids = {}
    for _, uid in ipairs(mine) do ids[#ids + 1] = uid end
    table.sort(ids)
    local hx, hz = MM.Home()
    local d = math.max(1, math.sqrt((hx - bx) ^ 2 + (hz - bz) ^ 2))
    local ux, uz = (hx - bx) / d, (hz - bz) / d
    local n, far, near = math.min(#ids, math.max(want, O("MIN"))), 0, 0
    for i = 1, n do
        local side = (i - (n + 1) / 2) * O("SPREAD")
        local x, z = bx + ux * O("BACK") - uz * side, bz + uz * O("BACK") + ux * side
        ARMY.Claim(ARMY.PRIO.RAID, ids[i], { role = "BODY_AA", cmd = CMD.MOVE, x = x, z = z }, frame)
        local px, _, pz = Spring.GetUnitPosition(ids[i])
        if px and (px - bx) ^ 2 + (pz - bz) ^ 2 <= 700 ^ 2 then near = near + 1 else far = far + 1 end
    end
    if frame - (S.trkLogF or -1e9) >= 900 then
        S.trkLogF = frame
        Spring.Echo(string.format("[FS] %d:%02d TRUCKS: enemy air-to-ground %.0f known, %d AA trucks wanted with the group, %d alive, %d within 700 of it, %d on the way", math.floor(frame / 1800),
            math.floor(frame / 30) % 60, v, want, #mine, near, far))
    end
end

-- BODY: takes its fighters out of the front of `list` (claims them, marks them in `on`); returns the rest
local function OverBody(frame, list, on, all)
    local B = CFG.BODY
    if type(B) ~= "table" then B = {} end
    local LO = WG and WG.LabOrders
    local bx, bz, bn = nil, nil, 0
    if BodyFn then bx, bz, bn = BodyFn() end
    local v, near, nx, nz = 0, nil, nil, nil
    for _, rec in ipairs(EI.ArmedRecords()) do
        local c = rec.c
        if c.air and c.armed and c.hitsGnd ~= false and not c.scout and frame - rec.frame <= (B.SEEN or 1800) then
            v = v + (c.value or 0)
            if bx and frame - rec.frame <= 90 then
                local d = math.sqrt((rec.x - bx) ^ 2 + (rec.z - bz) ^ 2)
                if d <= (B.REACH or 1500) and (not near or d < near) then near, nx, nz = d, rec.x, rec.z end
            end
        end
    end
    local fd = UnitDefNames and UnitDefNames.corveng
    local unit = fd and ((fd.metalCost or 0) + (fd.energyCost or 0) / 70) or 150
    local want = (v > 0 and bx and (bn or 0) >= 4) and math.max(B.MIN or 3, math.min(B.MAX or 12, math.ceil(v * (B.K or 1) / unit))) or 0
    if LO then
        if fd and #list < want and all < want + 8 then LO.Request("bodyaa", { picks = { fd.name }, n = want - #list, tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false }) else LO.Drop("bodyaa") end
    end
    if B.TRUCKS then Trucks(frame, B.TRUCKS, v, bx, bz, LO) end
    local k = CFG.BALL and 0 or math.min(want, #list)
    if frame - (S.bodyLogF or -1e9) >= 900 and want > 0 then
        S.bodyLogF = frame
        Spring.Echo(string.format("[FS] %d:%02d BODY: enemy air-to-ground %.0f known, %d fighters wanted over the group, %d alive, %d free for it, nearest enemy air %s", math.floor(frame / 1800),
            math.floor(frame / 30) % 60, v, want, all, k, near and math.floor(near) or "none"))
    end
    if k == 0 then return list end
    local gx, gz = nx or bx, nz or bz
    if EI.ThreatAt and EI.ThreatAt(frame, gx, gz, "air") > (B.AA_MAX or 1) * k * unit then
        local hx, hz = MM.Home()
        local d = math.max(1, math.sqrt((hx - bx) ^ 2 + (hz - bz) ^ 2))
        gx, gz = bx + (hx - bx) / d * (B.BACK or 900), bz + (hz - bz) / d * (B.BACK or 900)
    end
    S.body = S.body or {}
    S.body.x, S.body.z = gx, gz
    local rest = {}
    for i, uid in ipairs(list) do
        if i <= k then
            local x, _, z = Spring.GetUnitPosition(uid)
            if ARMY.RoleOf(uid) ~= "AIR_SCREEN" or S.on[uid] ~= S.body or x and (x - gx) ^ 2 + (z - gz) ^ 2 > 300 ^ 2 then
                ARMY.Claim(ARMY.PRIO.HOME_GUARD, uid, { role = "AIR_SCREEN", cmd = CMD.FIGHT, x = gx, z = gz }, frame)
            end
            on[uid] = S.body
        else rest[#rest + 1] = uid end
    end
    return rest
end

function M.Update(frame)
    if frame % CFG.EVERY ~= 0 then return end
    local posts = Posts(frame)
    if not posts or #posts == 0 then return end
    local snap = UQ.snapshot(teamID)
    local list = {}
    for defID, uids in pairs(snap.byDef) do
        if IsFighter(defID) then
            for _, uid in ipairs(uids) do
                local role = ARMY.RoleOf(uid)
                if role == nil or TAKE[role] then list[#list + 1] = uid end
            end
        end
    end
    table.sort(list)
    local on = {}
    if CFG.BODY and EI and EI.ArmedRecords then
        local all = 0
        for defID, uids in pairs(snap.byDef) do if IsFighter(defID) then all = all + #uids end end
        list = OverBody(frame, list, on, all)
    end
    if CFG.BALL and EI and EI.ArmedRecords and not (WG and WG.MetalBot and WG.MetalBot.bombWave and WG.MetalBot.bombWave.At()) then
        S.ball = S.ball or VFS.Include("LuaUI/Widgets/bar_framework/fighter_ball.lua")
        local bx, bz = MM.Base()
        if not bx then bx, bz = MM.Home() end
        S.ball.Step(frame, { WG = S.WG or WG, ARMY = ARMY, EI = EI, MM = MM, uids = list, body = BodyFn, base = { x = bx, z = bz }, cfg = CFG.BALL }, on)
        for uid in pairs(S.on) do if not on[uid] and ARMY.RoleOf(uid) == "AIR_SCREEN" then ARMY.Release(uid) end end
        S.on = on
        return
    end
    local n = math.min(#list, CFG.MAX)
    -- AG_HUNT: fighters to the air-to-ground clusters first (each until RATIO x its value), the rest on the posts
    local hunt, hunted = {}, 0
    local ag, H = AgTargets(frame)
    if CFG.AG_HUNT and frame - (S.agSumF or -1e9) >= 1800 then        -- (once a minute: what the hunt had to work with)
        S.agSumF = frame
        local busy = 0
        for defID, uids in pairs(snap.byDef) do
            if IsFighter(defID) then for _, uid in ipairs(uids) do local r = ARMY.RoleOf(uid); if r ~= nil and not TAKE[r] then busy = busy + 1 end end end
        end
        Spring.Echo(string.format("[FS] %d:%02d AG_HUNT summary: %d fighters free for the screen, %d held by others; %d air-to-ground cluster(s) in reach now",
            math.floor(frame / 1800), math.floor(frame / 30) % 60, n, busy, ag and #ag or 0))
    end
    if ag then
        local vOf = function(uid) local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]; return d and ((d.metalCost or 0) + (d.energyCost or 0) / 70) or 0 end
        local k = 1
        -- ALL_BUT (2026-12-16, user: "It is not send enough fighters to deal with enemy air ... Make sure it send most of the figs.  You want to keep
        -- the fighters toughter genrally"): every screen fighter but ALL_BUT goes, as one group, to the biggest cluster (RATIO / TARGETS then unused)
        local cap = H.ALL_BUT and math.max(0, n - H.ALL_BUT) or nil
        for ti, t in ipairs(ag) do
            if cap and ti > 1 then break end
            local sent, ids = 0, {}
            while k <= n and ((cap and #ids < cap) or (not cap and sent < (H.RATIO or 1.5) * t.v)) do
                ids[#ids + 1] = list[k]; sent = sent + vOf(list[k]); k = k + 1
            end
            -- WORTH { FRAC, DEEP } (2026-12-23, game n18: 47 fighters over the enemy's base for one 153 metal unit): far on their side only what is worth FRAC of the fighters sent
            local W = H.WORTH
            local hx, hz = MM.Home()
            local ex, ez = MM.Foe()
            local deep = W and hx and ex and ((t.x - hx) * (ex - hx) + (t.z - hz) * (ez - hz)) / math.max(1, (ex - hx) ^ 2 + (ez - hz) ^ 2) > (W.DEEP or 0.65)
            if #ids > 0 and deep and t.v < (W.FRAC or 0.2) * sent then
                k = k - #ids
            elseif #ids > 0 and EI.ThreatAt and EI.ThreatAt(frame, t.x, t.z, "air") > (H.AA_MAX or 0.5) * sent then
                k = k - #ids                                       -- too much AA there: these fighters stay for the next cluster / the posts
            elseif #ids > 0 then
                for _, uid in ipairs(ids) do
                    hunt[uid] = true
                    ARMY.Claim(ARMY.PRIO.HOME_GUARD, uid, { role = "AIR_SCREEN", cmd = CMD.FIGHT, x = t.x, z = t.z }, frame)
                    on[uid] = t
                end
                hunted = hunted + #ids
                if frame - (S.agLogF or -1e9) >= 300 then
                    S.agLogF = frame
                    Spring.Echo(string.format("[FS] %d:%02d AG_HUNT: %d fighters (value %.0f) at enemy air-to-ground %.0f at (%d,%d)",
                        math.floor(frame / 1800), math.floor(frame / 30) % 60, #ids, sent, t.v, t.x, t.z))
                end
            end
        end
        -- (the hunters are taken from the front of the list; the rest are re-dealt over the posts below)
        local rest = {}
        for i = 1, n do if not hunt[list[i]] then rest[#rest + 1] = list[i] end end
        list, n = rest, #rest
    end
    local over, nOver = {}, 0
    if CFG.COVER then
        S.cover = S.cover or {}
        for _, g in ipairs(GroupsFn and GroupsFn() or {}) do
            if g.big and g.state == "attack" and g.cx and EI.ThreatAt(frame, g.cx, g.cz, "air") <= (CFG.COVER.AA_MAX or 600) then
                local p = S.cover[g.id] or {}
                S.cover[g.id] = p
                p.x, p.z = g.cx, g.cz
                for _ = 1, CFG.COVER.N or 6 do if nOver < n then nOver = nOver + 1; over[nOver] = p end end
            end
        end
        if nOver > 0 and frame - (S.covLogF or -1e9) >= 900 then
            S.covLogF = frame
            Spring.Echo(string.format("[FS] %d:%02d COVER: %d of %d fighters over the big raid groups", math.floor(frame / 1800), math.floor(frame / 30) % 60, nOver, n))
        end
    end
    local wx, wz                                                   -- a bomb wave is out (bomb_wave.lua): all but 4 fly just ahead of it
    if WG and WG.MetalBot and WG.MetalBot.bombWave then wx, wz = WG.MetalBot.bombWave.At() end
    if wx then
        S.wave = S.wave or {}
        S.wave.x, S.wave.z = wx, wz
        for k = 1, n - 4 do over[k] = S.wave end
    elseif WG and WG.MetalBot and WG.MetalBot.waspWing then          -- the Wasps' escort (wasp_wing.lua): the newest fighters, at most all but 2
        local x, z, m = WG.MetalBot.waspWing.Cover()
        if x then
            S.wing = S.wing or {}
            S.wing.x, S.wing.z = x, z
            for k = math.max(3, n - m + 1), n do over[k] = S.wing end
        end
    end
    for k = 1, n do
        local uid = list[k]
        local p = over[k] or posts[(k - 1) % #posts + 1]
        local x, _, z = Spring.GetUnitPosition(uid)
        local far = x and ((x - p.x) ^ 2 + (z - p.z) ^ 2 > CFG.REORDER_R ^ 2)
        if ARMY.RoleOf(uid) ~= "AIR_SCREEN" or far or S.on[uid] ~= p then
            ARMY.Claim(ARMY.PRIO.HOME_GUARD, uid, { role = "AIR_SCREEN", cmd = CMD.FIGHT, x = p.x, z = p.z }, frame)
        end
        on[uid] = p
    end
    -- fighters over MAX that we held go free
    for uid in pairs(S.on) do
        if not on[uid] and ARMY.RoleOf(uid) == "AIR_SCREEN" then ARMY.Release(uid) end
    end
    S.on = on
    if LOG_FS and frame >= S.nextLog then
        S.nextLog = frame + CFG.LOG_EVERY
        Spring.Echo(string.format("[FS] %d:%02d screen: %d fighters on %d posts (r %d)", math.floor(frame / 1800), math.floor(frame / 30) % 60,
            n, #posts, math.floor((MM.BaseRadius() or 0) + CFG.R_OUT)))
    end
end

return M
