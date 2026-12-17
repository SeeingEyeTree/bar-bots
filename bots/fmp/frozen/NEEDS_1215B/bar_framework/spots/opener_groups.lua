-- bar_framework/spots/opener_groups.lua  (2026-12-11, BANSHEE_DROP: the user's spawn-group opening; same API as opener.lua)
-- From the user's game (replay 2026-12-11_19-36, Supreme Isthmus): the commanders spawn in groups and each group has one job.
--   AIR   the largest group (3): builds the T1 air plant at 0:10 and guards it all game (Banshees; a solar when energy stalls).
--   FRONT the next group of 2+: builds the T1 bot lab at 0:14 (Ticks, rez bots, the con that builds 2 nanos, Centurions); then the army's
--         front module walks them forward after the 1st / 2nd nano.
--   POST  the single commander nearest the enemy outside those: its 2 nearest mexes + 2 LLTs facing the enemy, then it joins the front.
--   the rest (the back singles) belong to the planner from the first tick (mexes, energy, nanos ...).
-- The labs and these commanders are the army's (S.labHold "army", tasks.Reserve "army:<role>"); spots/army/ reads O.groups / O.labs.
--
--   local OP = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/opener_groups.lua")
--   local O = OP.New(S)  ;  O.Init()  ;  O.Update(frame)  ;  O.UnitCreated(uid, def, builder)  ;  O.UnitFinished(uid, def)
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")

local M = {}

M.CFG = {
    GROUP_R    = 350,     -- commanders this close at the start are one group
    POST_MEXES = 2,
    POST_LLTS  = 2,
    LLT_AHEAD  = 220,     -- the POST's LLTs stand this far from it toward the enemy ...
    LLT_SPREAD = 200,     -- ... this far apart, side by side
    POST_FREE_S = 75,     -- the POST is handed to the front after this long at most (the replay walked at ~1:00)
    LAB_AHEAD  = 0.03,    -- the front lab: this share of the way from the FRONT pair toward the enemy
    -- (user 2026-12-12: "they all build the air lab and only when it is done do they make mexs then back to the lab") AIR_ALL_FIRST: every
    -- AIR commander builds the air plant from the first frame; when it is up each takes its nearest free mex, then guards the plant
    AIR_ALL_FIRST = false,
    HELPER_MEX_R = 450,   -- a lab helper with a free mex this close builds it first, then helps the lab (the user's AIR helpers: a mex each at
                          -- 0:08-0:17; user 2026-12-11: "It also is not taking any mexs really. You want to take the mexs quickly")
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(S)
    local C = M.CFG
    local O = { stage = "init", groups = { air = {}, front = {}, post = nil, rest = {} }, labs = {}, jobs = {} }

    local function pos(u) local x, _, z = Spring.GetUnitPosition(u); return x, z end

    local function startJob(kind, builder, x, z, facing, maxR)
        local def = CAT.Def(kind, Spring.GetUnitDefID(builder))
        if not def then S.log("[SUP] opener: " .. kind .. " not buildable by " .. tostring(builder)); return nil end
        local site = S.FindSite(def, x, z, { facing = facing, maxR = maxR or 600 })
        if not site then S.log("[SUP] opener: no site for " .. kind); return nil end
        local job = S.tasks.Start({ key = "opener:" .. kind .. ":" .. builder, kind = kind, def = def, x = site.x, z = site.z,
                                    facing = facing, builder = builder, method = "walk", eta = 0, build = 20, opener = true })
        S.log(string.format("[SUP] opener %s: %s by %d at %.0f,%.0f", S.Clock(S.frame), UnitDefs[def].name, builder, site.x, site.z))
        return job
    end

    -- the largest groups of commanders within GROUP_R of a member (greedy: the biggest first, its members removed)
    local function groups(coms)
        local left, out = {}, {}
        for _, c in ipairs(coms) do left[#left + 1] = c end
        while #left > 0 do
            local best
            for _, c in ipairs(left) do
                local g = {}
                for _, o in ipairs(left) do if D(c.x, c.z, o.x, o.z) <= C.GROUP_R then g[#g + 1] = o end end
                if not best or #g > #best then best = g end
            end
            local inG = {}
            for _, c in ipairs(best) do inG[c] = true end
            local rest = {}
            for _, c in ipairs(left) do if not inG[c] then rest[#rest + 1] = c end end
            left = rest
            out[#out + 1] = best
        end
        return out
    end

    local function centre(g)
        local x, z = 0, 0
        for _, c in ipairs(g) do x, z = x + c.x, z + c.z end
        return x / #g, z / #g
    end

    -- a helper's mex first: the nearest free spot within HELPER_MEX_R (not one another helper took); true when it got one
    O.helperMex, O.mexTaken = {}, {}
    function O.HelperMex(c)
        local best, bd
        for i, s in ipairs(S.map.mex) do
            if s.state == "free" and not O.mexTaken[i] then
                local d = D(c.x, c.z, s.x, s.z)
                if d < C.HELPER_MEX_R and (not bd or d < bd) then best, bd = i, d end
            end
        end
        if not best then return false end
        local s = S.map.mex[best]
        local def = CAT.Def("mex", Spring.GetUnitDefID(c.u))
        if not def then return false end
        O.mexTaken[best] = true
        O.helperMex[c.u] = S.tasks.Start({ key = "opener:mex:" .. c.u, kind = "mex", def = def, x = s.x, z = s.z, spot = s, builder = c.u,
                                           method = "walk", eta = 3, build = 5, opener = true })
        return true
    end

    function O.Init()
        local coms = {}
        for _, u in ipairs(S.byClass.commander or {}) do
            local x, z = pos(u)
            if x then coms[#coms + 1] = { u = u, x = x, z = z, f = CAT.Faction(Spring.GetUnitDefID(u)) } end
        end
        local ex, ez = S.map.ex, S.map.ez
        local gs = groups(coms)
        local air, front, post = gs[1], nil, nil
        for i = 2, #gs do if #gs[i] >= 2 and not front then front = gs[i] end end
        local used = {}
        for _, c in ipairs(air or {}) do used[c.u] = true end
        for _, c in ipairs(front or {}) do used[c.u] = true end
        local pd
        for _, c in ipairs(coms) do
            if not used[c.u] then
                local d = D(c.x, c.z, ex, ez)
                if not pd or d < pd then post, pd = c, d end
            end
        end
        if post then used[post.u] = true end
        O.groups.air, O.groups.front, O.groups.post = air or {}, front or {}, post
        for _, c in ipairs(coms) do if not used[c.u] then O.groups.rest[#O.groups.rest + 1] = c end end

        local ax, az = centre(O.groups.air)
        S.base = { x = ax, z = az }
        local roles = {}
        for _, c in ipairs(coms) do
            local r = "rest"
            for _, a in ipairs(O.groups.air) do if a == c then r = "AIR" end end
            for _, a in ipairs(O.groups.front) do if a == c then r = "FRONT" end end
            if post == c then r = "POST" end
            roles[#roles + 1] = string.format("%d:%s@%.0f,%.0f", c.u, r, c.x, c.z)
        end
        S.log("[SUP] opener roles: " .. table.concat(roles, " "))

        local facing = S.LabFacing()
        -- AIR: the air plant, everyone on it (an Armada builder: the Banshee is Armada)
        local lead = O.groups.air[1]
        for _, c in ipairs(O.groups.air) do if c.f == "arm" then lead = c; break end end
        if lead then
            O.jobs.air = startJob("airlab", lead.u, ax, az, facing)
            for _, c in ipairs(O.groups.air) do
                S.tasks.Reserve(c.u, "army:air")
                if c ~= lead and O.jobs.air and (C.AIR_ALL_FIRST or not O.HelperMex(c)) then S.tasks.Assist(O.jobs.air, c.u) end
            end
        end
        -- FRONT: the bot lab, a little toward the enemy
        if #O.groups.front > 0 then
            local fx, fz = centre(O.groups.front)
            local flead = O.groups.front[1]
            O.jobs.front = startJob("lab", flead.u, fx + (ex - fx) * C.LAB_AHEAD, fz + (ez - fz) * C.LAB_AHEAD, facing)
            for _, c in ipairs(O.groups.front) do
                S.tasks.Reserve(c.u, "army:front")
                if c ~= flead and O.jobs.front and not O.HelperMex(c) then S.tasks.Assist(O.jobs.front, c.u) end
            end
        end
        -- POST: its nearest mexes, then LLTs across the enemy's approach (raw queue: one builder, a few seconds each)
        if post then
            S.tasks.Reserve(post.u, "army:post")
            local spots = {}
            for _, s in ipairs(S.map.mex) do
                if s.state == "free" then spots[#spots + 1] = { s = s, d = D(s.x, s.z, post.x, post.z) } end
            end
            table.sort(spots, function(a, b) return a.d < b.d end)
            local first, px, pz = true, post.x, post.z
            local mexDef = CAT.Def("mex", Spring.GetUnitDefID(post.u))
            for i = 1, math.min(C.POST_MEXES, #spots) do
                local s = spots[i].s
                if mexDef then
                    Spring.GiveOrderToUnit(post.u, -mexDef, { s.x, Spring.GetGroundHeight(s.x, s.z) or 0, s.z, 0 }, first and {} or { "shift" })
                    first = false
                end
            end
            local lltDef = CAT.Def("llt", Spring.GetUnitDefID(post.u))
            local dx, dz = ex - px, ez - pz
            local l = math.max(1, math.sqrt(dx * dx + dz * dz))
            dx, dz = dx / l, dz / l
            for k = 1, C.POST_LLTS do
                local off = (k - (C.POST_LLTS + 1) / 2) * C.LLT_SPREAD
                local lx, lz = px + dx * C.LLT_AHEAD - dz * off, pz + dz * C.LLT_AHEAD + dx * off
                local site = lltDef and S.FindSite(lltDef, lx, lz, { maxR = 200, step = 32 })
                if site then
                    Spring.GiveOrderToUnit(post.u, -lltDef, { site.x, Spring.GetGroundHeight(site.x, site.z) or 0, site.z, 0 }, first and {} or { "shift" })
                    first = false
                end
            end
            O.postF = S.frame
            S.log(string.format("[SUP] opener %s: POST %d queued %d mexes + %d LLTs", S.Clock(S.frame), post.u, math.min(C.POST_MEXES, #spots), C.POST_LLTS))
        end
        O.stage = "labs"
    end

    function O.UnitCreated(uid, def, builder) end
    function O.UnitFinished(uid, def) end

    function O.Update(frame)
        if O.stage == "init" then return end
        -- helpers back onto their lab once their mex is up
        for u, j in pairs(O.helperMex) do
            if j.ended then
                O.helperMex[u] = nil
                local role = (S.tasks.ReservedBy(u) == "army:air") and "air" or "front"
                local lj = O.jobs[role]
                if O.labs[role] and Spring.ValidUnitID(u) then
                    Spring.GiveOrderToUnit(u, (CMD and CMD.GUARD) or 25, { O.labs[role] }, {})
                elseif lj and not lj.ended and Spring.ValidUnitID(u) then
                    S.tasks.Assist(lj, u)
                end
            end
        end
        for _, role in ipairs({ "air", "front" }) do
            local j = O.jobs[role]
            if j and j.state == "done" and not O.labs[role] then
                O.labs[role] = j.uid
                S.labHold[j.uid] = "army"
                S.log(string.format("[SUP] opener %s: %s lab up (%s)", S.Clock(frame), role, UnitDefs[j.def].name))
                for _, c in ipairs(O.groups[role]) do
                    if Spring.ValidUnitID(c.u) and not O.helperMex[c.u] then
                        -- AIR_ALL_FIRST: the plant is up, a mex each now (the helper loop above sends them back to guard it when done)
                        if not (role == "air" and C.AIR_ALL_FIRST and O.HelperMex(c)) then
                            Spring.GiveOrderToUnit(c.u, (CMD and CMD.GUARD) or 25, { j.uid }, {})
                        end
                    end
                end
            elseif j and j.state == "failed" and not O.labs[role] and not O.jobs[role .. "_retry"] then
                local g = O.groups[role]
                local c = g and g[1]
                if c and Spring.ValidUnitID(c.u) then
                    local x, z = pos(c.u)
                    O.jobs[role .. "_retry"] = true
                    O.jobs[role] = startJob(role == "air" and "airlab" or "lab", c.u, x, z, S.LabFacing(), 900)
                end
            end
        end
        -- the POST joins the front when its queue is done (or after POST_FREE_S)
        local post = O.groups.post
        if post and not O.postDone and Spring.ValidUnitID(post.u) and O.postF then
            local q = Spring.GetUnitCommands(post.u, 1)
            if (frame - O.postF > 60 and (not q or #q == 0)) or frame - O.postF > C.POST_FREE_S * 30 then
                O.postDone = true
                S.log(string.format("[SUP] opener %s: POST done", S.Clock(frame)))
            end
        end
        if O.labs.air and O.labs.front and not S.openerDone then
            S.openerDone = true
            S.log(string.format("[SUP] opener %s: done (air + front labs)", S.Clock(frame)))
        end
    end

    return O
end

return M
