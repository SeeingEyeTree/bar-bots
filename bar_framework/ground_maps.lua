-- ground_maps.lua -- the control map and the raid map for a bot (study knowledge/learning/studies/2026-12-26_what_a_place_is_worth.md; gator_group's MAPS).  Orders nothing: it answers.
-- User 2026-12-26, after watching them over a replay: "The control and raid maps look correct" / 9:36 "the raid map sees a good path that I missed ... the bot just sends them at the labs and the
-- window closes" / "the best raid targets are always just the edges of where the enemy eco is".
--   local A = VFS.Include(...).New{ teamID =, allyID =, MM =, cfg = }
--   A.Step(frame)              EVERY frame: the clock once a second, and STEPS of the sums (a fixed number, so a game does not depend on how fast the PC is)
--   A.Dead(uid)                one of theirs died
--   A.Body(list, key)          whose raid map: { {uid =} } (the last one given counts for the next map); key (nil = "main") = one map each for several groups, made in turn
--   A.Hand(key, to)            the map made under one key goes on under another
--   A.Space(away)              what may leave for a raid (ground_math Space), without the units in away { [uid] }; nil = nothing known of them yet
--   A.Place(frame, W, com, key)   what they should go for now, or nil: { x, z, n, v, got, eta, open, key, pts (the way, timed) }.  W(x, z) = weight (war_state's Pull); com = their commander: not within COM_R.
--                              The place they have is kept while it is open unless another is KEEP x better.
--   A.Tone(x, z)               control: > 0 = ours if both sides commit there, < 0 theirs, 0 = nobody gets there / not known yet
--   A.Near(x, z, r)            the strength of their tanks we know of within r (where each is by the clock)
--   A.Front(x, z, fx, fz)      the ground that is ours nearest to (fx, fz); x, z = where they are
--   A.Threats(frame, hx, hz)   (LINE) their groups on the way to our base: { x, z = where each would come onto our ground, gx, gz = where it is, t = seconds until then, w = strength, id }
local M = {}
-- LINE (false = off; #319, user 2026-12-26: "the units on the front should always try and be right at the edge of the area we control ... respond if the enemy is trying to go around but never chase"):
-- gator_group.lua keeps the front at the edge and shifts part of it along the edge to where a group would come in (MIN metal and up).  Its other numbers: gator_group M.LINE
M.LINE = { MIN = 240, TURN = 1500, FAR_S = 45 }
M.CFG = { LINE = false, SPARE = false, RAID = false, STEPS = 60, RAID_S = 3, CONTROL_S = 6, KEEP = 1.6, COM_R = 750, TONE = 0.1, OLD_S = 12, SAME_R = 700, AWAY = 0.3 }
local DIR = "LuaUI/Widgets/bar_framework/"
local sqrt, floor = math.sqrt, math.floor
function M.New(X)
    local F = {}
    for k, v in pairs(M.CFG) do F[k] = v end
    for k, v in pairs(X.cfg or {}) do if M.CFG[k] == nil then Spring.Echo("[EP] MAPS option '" .. tostring(k) .. "' is not one (typo?)") end F[k] = v end
    local GM, UQ, AC = VFS.Include(DIR .. "ground_math.lua"), VFS.Include(DIR .. "unit_query.lua"), VFS.Include(DIR .. "air_cover.lua")
    local GP = VFS.Include(DIR .. "ground_picture.lua").New{ GM = GM, UQ = UQ, STRENGTH = VFS.Include(DIR .. "unit_strength.lua"), VW = VFS.Include(DIR .. "value_weights.lua") }
    local clock = VFS.Include(DIR .. "map_clock.lua").New{ UQ = UQ, AC = AC, MM = X.MM, teamID = X.teamID, allyID = X.allyID, Worth = function(def) return GP.Kind(def).w end }
    for k, v in pairs(F.RAID or {}) do GM.R[k] = v end                    -- (RAID = { LABS = , KEEP = }: ground_math's own numbers for the raid map; this module's copy only)
    local G = GM.Grid(Game.mapSizeX, Game.mapSizeZ)
    local A = { cost = { n = 0, s = 0 } }
    local bodies, raids, haves, ctl, job, left, last, front = {}, {}, {}, nil, nil, 0, { control = -1e9 }, nil      -- (bodies, raids, haves, last: by key)
    local function Tick() left = left - 1; if left <= 0 then coroutine.yield() end end

    local Joined
    local function DoRaid(frame, key)
        local body = bodies[key] or {}
        local mine, dive, rest, m = {}, {}, {}, 0
        for _, u in ipairs(body) do mine[u.uid] = true end
        for _, u in ipairs((GP.Ours({ X.teamID }))) do if mine[u[7]] then dive[#dive + 1] = u; m = m + u[4] else rest[#rest + 1] = u end end
        if #dive == 0 then raids[key] = nil; return end
        local pic, blds, cons = GP.Known(clock)
        local _, r = GM.Raid(G, pic, { { units = dive, rest = rest } }, Tick)
        GM.Edges(blds, Tick)
        raids[key] = { f = frame, r = r[1], places = GM.Places(G, r[1], m, blds, cons, Tick), n = #dive, known = #blds }
    end
    local function DoControl(frame)
        local own, nanos = GP.Ours({ X.teamID })
        local pic = GP.Known(clock)
        local base = F.SPARE and type(F.SPARE) == "table" and F.SPARE.SPACE and GM.Core((select(2, GP.Known(nil, { X.teamID })))) or nil
        ctl = { f = frame, cells = GM.Control(G, pic, own, nanos, Tick), pic = pic, own = own, nanos = nanos, base = base }
        if X.WG then                                                     -- (for the radar cons and the scouts that watch it: radar_ring LINE, scout_wing HUNT_N)
            local on, L = Joined(), {}
            for c = 1, G.n do if on[c] then local x, z = GM.Centre(G, c); L[#L + 1] = { x = x, z = z }; Tick() end end
            X.WG.OurGround = { f = frame, cell = GM.CELL, list = L, Ours = function(x, z) return on[GM.CellOf(G, x, z)] == true end }
        end
    end
    function A.Step(frame)
        if frame % 30 == 0 then clock.Step(frame) end
        if not job then
            local what, late, n = nil, 0, 0
            for key, body in pairs(bodies) do if #body > 0 then
                n = n + 1
                local o = frame - (last[key] or -1e9) - F.RAID_S * 30
                if o >= 0 and (not what or o > late or o == late and key < what) then what, late = key, o end
            end end
            local o = frame - last.control - F.CONTROL_S * 30
            if o >= 0 and (not what or n > 1 and o >= late) then what = "control" end      -- (one group: its map first, as ever; more: whichever waits longest)
            if not what then return end
            last[what] = frame
            job = coroutine.create(function() if what ~= "control" then DoRaid(frame, what) else DoControl(frame) end end)
        end
        left = F.STEPS
        local ok, err = coroutine.resume(job)
        if not ok then Spring.Echo("[EP] MAPS error: " .. tostring(err)) end
        if not ok or coroutine.status(job) == "dead" then job = nil end
    end
    function A.Dead(uid) clock.Dead(uid) end
    function A.Body(list, key) key = key or "main"; bodies[key] = list; if not list then raids[key], haves[key], last[key] = nil, nil, nil end end
    function A.Hand(key, to) raids[to], haves[to], last[to] = raids[key], haves[key], last[key] end           -- (the group a map was made for goes on under another key: it keeps the map, else it has none until the next one)
    function A.Space(away)
        if not (ctl and ctl.base) then return nil end
        local own = {}
        for _, u in ipairs(ctl.own) do if not away[u[7]] and Spring.ValidUnitID(u[7]) then own[#own + 1] = u end end
        return GM.Space(ctl.pic, own, ctl.nanos, ctl.base)
    end

    function A.Place(frame, W, com, key)
        key = key or "main"
        local raid, have = raids[key], haves[key]
        if not raid or frame - raid.f > F.OLD_S * 30 then haves[key] = nil; return end
        local best, bs
        for _, q in ipairs(raid.places) do
            if not (com and (q.x - com.x) ^ 2 + (q.z - com.z) ^ 2 < F.COM_R ^ 2) then
                local s = q.s * (W and W(q.x, q.z) or 1) * (have and (q.x - have.x) ^ 2 + (q.z - have.z) ^ 2 < F.SAME_R ^ 2 and F.KEEP or 1)
                if not bs or s > bs then best, bs = q, s end
            end
        end
        if best then best.pts = best.pts or GM.Way(G, raid.r, best.cell); best.f = raid.f end
        haves[key] = best
        return best
    end
    function A.Tone(x, z)
        if not ctl then return 0 end
        local c = ctl.cells[GM.CellOf(G, x, z)]
        return c.far and 0 or c.tone
    end
    function A.Known() return ctl ~= nil end
    function A.RaidN(key) local raid = raids[key or "main"]; return raid and raid.n or 0 end                  -- how many units the raid map in hand was made for
    -- LINE: the ground of ours that hangs together with the ground at our base (a patch of ours behind their base is no place to stand: the way there is theirs)
    function Joined()
        if ctl.joined then return ctl.joined end
        local hx, hz = X.MM.Base()
        local on, q, bd = {}, {}, nil
        for c = 1, G.n do
            local v = ctl.cells[c]
            if not v.far and v.tone > F.TONE then local cx, cz = GM.Centre(G, c); local d = (cx - hx) ^ 2 + (cz - hz) ^ 2; if not bd or d < bd then bd, q[1] = d, c end end
        end
        if q[1] then on[q[1]] = true end
        local n = 1
        while q[n] do
            local c = q[n]; n = n + 1
            local j = (c - 1) % G.nz
            for _, o in ipairs({ c - G.nz, c + G.nz, j > 0 and c - 1 or 0, j < G.nz - 1 and c + 1 or 0 }) do
                local v = o >= 1 and o <= G.n and not on[o] and ctl.cells[o]
                if v and not v.far and v.tone > F.TONE then on[o] = true; q[#q + 1] = o end
            end
        end
        ctl.joined = on
        return on
    end
    function A.Front(x, z, fx, fz)
        if not ctl then return end
        if front and front.f == ctl.f then return front.x, front.z end
        local bx, bz, bs
        local on = F.LINE and Joined()
        for c = 1, G.n do
            local v = ctl.cells[c]
            if not v.far and v.tone > F.TONE and (not on or on[c]) then
                local cx, cz = GM.Centre(G, c)
                local s = sqrt((cx - fx) ^ 2 + (cz - fz) ^ 2) + F.AWAY * sqrt((cx - x) ^ 2 + (cz - z) ^ 2) - (front and (cx - front.x) ^ 2 + (cz - front.z) ^ 2 < 1 and 300 or 0)
                if not bs or s < bs then bx, bz, bs = cx, cz, s end
            end
        end
        if not bx then front = nil; return end
        front = { x = bx, z = bz, f = ctl.f }
        return bx, bz
    end
    function A.FrontAt() return front end
    -- (its way: on along its heading, turning to our base over TURN, as flank_guard's)
    function A.Threats(frame, hx, hz)
        local L, out = M.LINE, {}
        if not ctl then return out end
        for _, g in ipairs(clock.Groups()) do
            local m, w, vx, vz, id, sp = 0, 0, 0, 0, nil, nil
            for _, t in ipairs(g.list) do
                if t.k.ground and not t.lost and (t.age or 0) < 20 then
                    local k = GP.Kind(t.def)
                    m, w, vx, vz = m + k.m, w + k.w, vx + t.vx, vz + t.vz
                    if not id or t.uid < id then id = t.uid end
                    if not sp or k.v < sp then sp = k.v end
                end
            end
            if m >= L.MIN then
                local x, z, d = g.x, g.z, math.max(1, sqrt((hx - g.x) ^ 2 + (hz - g.z) ^ 2))
                local v = sqrt(vx * vx + vz * vz) / #g.list
                if v > 15 and (vx * (hx - x) + vz * (hz - z)) / d / #g.list > 0.3 * v then      -- (on its way, not standing at its own line)
                    local ux, uz, s = vx / #g.list / v, vz / #g.list / v, 0
                    while s < L.FAR_S * sp do
                        if A.Tone(x, z) > F.TONE then out[#out + 1] = { x = x, z = z, gx = g.x, gz = g.z, t = s / sp, w = w, m = m, id = id, n = #g.list }; break end
                        d = sqrt((hx - x) ^ 2 + (hz - z) ^ 2)
                        if d < 400 then break end
                        local q = math.min(1, 0.25 + s / L.TURN)
                        local dx, dz = ux * (1 - q) + (hx - x) / d * q, uz * (1 - q) + (hz - z) / d * q
                        local l = math.max(0.1, sqrt(dx * dx + dz * dz))
                        x, z, s = x + dx / l * 200, z + dz / l * 200, s + 200
                    end
                end
            end
        end
        table.sort(out, function(p, q) if p.t ~= q.t then return p.t < q.t end return p.id < q.id end)
        return out
    end
    function A.W(def) return GP.Kind(def).w end
    function A.Near(x, z, r)
        local w = 0
        for _, g in ipairs(clock.Groups()) do
            if (g.x - x) ^ 2 + (g.z - z) ^ 2 <= r * r then
                for _, t in ipairs(g.list) do if t.k.ground and not t.lost then w = w + GP.Kind(t.def).w end end
            end
        end
        return w
    end
    return A
end
return M
