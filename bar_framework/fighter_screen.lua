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
}
local CFG = M.CFG

local ARMY, UQ, MM, EI, GroupsFn
local teamID
local S = { posts = nil, postsF = -1e9, nextLog = 0, on = {} }

-- roles a screen fighter may be taken from (lower priority than HOME_GUARD, or idle); anything else (a wave, a hunt, a retreat) is left alone
local TAKE = { HOME_GUARD = true, AIR_SCREEN = true, MUSTER = true, LINE = true, BLOB = true, AIRWING = true }

function M.Init(o)
    ARMY, UQ, MM, teamID, EI, GroupsFn = o.ARMY, o.UQ, o.MM, o.teamID, o.EI, o.groups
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
    local n = math.min(#list, CFG.MAX)
    local on = {}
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
            if #ids > 0 and EI.ThreatAt and EI.ThreatAt(frame, t.x, t.z, "air") > (H.AA_MAX or 0.5) * sent then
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
    for k = 1, n do
        local uid = list[k]
        local p = posts[(k - 1) % #posts + 1]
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
