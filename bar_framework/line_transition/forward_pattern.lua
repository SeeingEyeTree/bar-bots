-- bar_framework/line_transition/forward_pattern.lua
-- FORWARD_CREW.PATTERN (user 2026-12-24, with a drawing: "The forward cons can make a pattern like in the img when they get to the front.  They made all the twin guards very close to each other so they
-- could all die to the same aoe and they blocked each others line of sight ... They can also add the pattern forward if it is safe ... they held the position well but stopped adding on things when they
-- had plenty of time to, and they just walked into death for no reason"; "You can get rid of the 6 twin guard cap"; questions #250)
--   THE PATTERN   rows across the way, ROW apart, guns SIDE apart, every second row shifted by half (no gun stands before another, our units walk through); two walls WALL ahead of each gun.
--                 All of it is measured from the post, never from where the cons stand (before: guns 16-32 apart, and the crew drifted 400 past its own guns).
--   ORDER         a gun, a nano behind, Thistles by the enemy air known, the other guns of the rows, the walls, a nano per NANO_PER guns; then the pattern GROWS: a row further on where that ground is
--                 safe (no gun of theirs reaches it, nobody stronger near, quiet for QUIET_S), else wider (to WIDE a row).  No limit on the number of guns.
--   DANGER        a place an enemy can shoot at is not built on (their static: never; their units: when worth more than OK x our guns and units there); damaged guns are repaired first.
--   FLEE          what is near the crew is worth more than FLEE_K x our guns and units there (FLEE_MIN at least): the cons go FLEE_D back toward home and come again when it is matched.
-- What the crew does is posted on the shared state (war_state.lua, domain "static").  Off unless the bot sets PATTERN.  [FWD] rows.
local WAR = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")
local M = {}
M.DEFAULTS = { SIDE = 160, ROW = 112, FIRST = 80, WALL = 36, ROWS = 2, COLS = 3, WIDE = 7, NANO_PER = 5, NANO_MAX = 4, QUIET_S = 10, OK = 0.5, FLEE_K = 1.5, FLEE_MIN = 660, FLEE_D = 900, BAN_S = 30,
               HIGH_GUNS = 1e9, RENEW = 3, RENEW_S = 45 }
local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
local REPAIR, MOVE = CMD.REPAIR or 40, CMD.MOVE or 10
local function Dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end

-- H = the crew's helpers { Log, Place, Ours, Idle, Army }
function M.New(H)
    local P = {}

    local function Cfg(S)
        if not S.pat then
            S.pat = {}
            for k, v in pairs(M.DEFAULTS) do S.pat[k] = v end
            for k, v in pairs(type(S.C.PATTERN) == "table" and S.C.PATTERN or {}) do S.pat[k] = v end
        end
        return S.pat
    end
    local function War(T) return WAR.Get(T.WG) end
    -- what we have at (x, z): guns that reach it and ground units near
    local function Cover(T, x, z) local W = War(T); return (W.StaticCover(x, z)) + W.Near(x, z, 900).ground end
    -- may a con work at (x, z)?
    local function Safe(T, C, x, z, frame)
        local st, mo = War(T).FoeReach(frame, x, z, 100, 8)
        return st <= 0 and mo <= C.OK * Cover(T, x, z)
    end

    -- true = the crew runs (nothing else is to be done this step)
    function P.Flee(T, S, list, uids, cx, cz, frame)
        local C, W = Cfg(S), War(T)
        if not W.On() then return false end
        local F = S.flee
        local x, z = F and F.x or cx, F and F.z or cz
        local st, mo = W.Foe(frame, x, z, 1100, F and 20 or 5)
        local cover = Cover(T, x, z)
        if not F then
            if st + mo <= max(C.FLEE_MIN, C.FLEE_K * cover) then return false end
            local back = min(C.FLEE_D, max(0, (cx - S.hx) * S.ax + (cz - S.hz) * S.az))
            F = { x = cx, z = cz, gx = cx - S.ax * back, gz = cz - S.az * back, f = frame, okF = frame }
            S.flee, S.flees = F, (S.flees or 0) + 1
            H.Log(frame, "the crew goes back: %.0f near it (%.0f of it static), we have %.0f there", st + mo, st, cover)
        elseif st + mo > max(0.5 * C.FLEE_MIN, cover) then F.okF = frame
        elseif frame - F.okF >= 90 then
            H.Log(frame, "the crew comes again after %.0f s: %.0f near its place, we have %.0f", (frame - F.f) / 30, st + mo, cover)
            S.flee, S.moveF, S.postF = nil, nil, nil
            for _, m in ipairs(list) do m.key = nil end
            return false
        end
        if frame - (F.ordF or -1e9) >= 30 then
            F.ordF = frame
            -- (they come after us: on toward home, not standing where the first leg ended -- game lu1m: 86 s at one spot, all three dead there)
            local _, near = W.Foe(frame, cx, cz, 1100, 5)
            local left = (F.gx - S.hx) * S.ax + (F.gz - S.hz) * S.az
            if near > Cover(T, cx, cz) and left > 0 and Dist(cx, cz, F.gx, F.gz) < 350 then
                local b = min(C.FLEE_D, left)
                F.gx, F.gz = F.gx - S.ax * b, F.gz - S.az * b
            end
            for i, uid in ipairs(uids) do
                local gx, gz = F.gx - S.az * (i - 2) * 60, F.gz + S.ax * (i - 2) * 60
                local cmd, _, _, p1, _, p3 = Spring.GetUnitCurrentCommand(uid)
                local ux, _, uz = Spring.GetUnitPosition(uid)
                if Dist(ux, uz, gx, gz) > 80 and not (cmd == MOVE and p1 and Dist(p1, p3, gx, gz) < 60) then Spring.GiveOrderToUnit(uid, MOVE, { gx, Gy(gx, gz), gz }, {}) end
            end
        end
        for _, m in ipairs(list) do m.key = nil end
        return true
    end

    -- one con on one job; the order goes out when the job changes, or when the con stands idle
    local function Give(m, key, cmd, p, frame)
        if m.key == key and not (H.Idle(m.uid) and frame - (m.keyF or 0) >= 30) then return end
        if m.key == key then m.tries = (m.tries or 0) + 1 else m.tries = 0 end
        m.key, m.keyF = key, frame
        Spring.GiveOrderToUnit(m.uid, cmd, p, {})
    end

    -- the crew's work at its post
    function P.Step(T, S, list, uids, cx, cz, frame)
        if frame - (S.patF or -1e9) < 15 then return end
        S.patF = frame
        local C, W, B = Cfg(S), War(T), S.wall                 -- (B: this post's record; it is kept when the crew moves on)
        local td, wd, nd, ad = UnitDefNames[S.C.TWIN], UnitDefNames[S.C.WALL], UnitDefNames["cornanotc"], UnitDefNames["corrl"]
        B.rows, B.cols, B.ban = B.rows or C.ROWS, B.cols or C.COLS, B.ban or {}
        local ax, az, tx, tz = S.ax, S.az, -S.az, S.ax
        local function At(fwd, side) return S.px + ax * fwd + tx * side, S.pz + az * fwd + tz * side end
        local R = 400 + max(B.rows * C.ROW, B.cols * C.SIDE / 2)
        local twins, tpart = H.Ours(T, S.px, S.pz, R, { [td.name] = true })
        local walls, wpart = H.Ours(T, S.px, S.pz, R + 60, { [wd.name] = true })
        local nn, np = H.Ours(T, S.px, S.pz, 420, { cornanotc = true })
        local an, ap = H.Ours(T, S.px, S.pz, 420, { corrl = true })
        S.twins, B.teeth = #twins, #walls
        local function Pos(l) local o = {}; for i, u in ipairs(l) do local x, _, z = Spring.GetUnitPosition(u); o[i] = { u = u, x = x, z = z } end return o end
        local gunAt, partAt, wallAt = Pos(twins), Pos(tpart), Pos(walls)
        for _, w in ipairs(Pos(wpart)) do wallAt[#wallAt + 1] = w end
        -- the front's nanos: high priority, helping whatever is built in reach
        S.high = S.high or {}
        for _, u in ipairs(nn) do
            if not S.high[u] then
                S.high[u] = true
                BPR.SetHigh(u, frame)
                local x, _, z = Spring.GetUnitPosition(u)
                Spring.GiveOrderToUnit(u, CMD.FIGHT or 16, { x + ax * 60, Gy(x, z), z + az * 60 }, {})
            end
        end
        -- high priority (the user), for the first HIGH_GUNS guns
        local hi = #twins < C.HIGH_GUNS
        if hi ~= S.crewHigh then
            S.crewHigh = hi
            for _, uid in ipairs(uids) do if hi then BPR.SetHigh(uid, frame) else BPR.SetLow(uid) end end
        end

        -- 1. the jobs, the most urgent first: { key, cmd, params, all = everybody on it, x, z }
        local jobs = {}
        local function Repair(u, x, z, all) jobs[#jobs + 1] = { key = "fix" .. u, cmd = REPAIR, p = { u }, all = all, x = x, z = z } end
        for _, g in ipairs(gunAt) do
            local hp, mhp = Spring.GetUnitHealth(g.u)
            if hp and hp < 0.75 * mhp and Safe(T, C, g.x - ax * 60, g.z - az * 60, frame) then Repair(g.u, g.x, g.z, hp < 0.4 * mhp) end
        end
        for _, l in ipairs({ partAt, Pos(np), Pos(ap) }) do for _, q in ipairs(l) do if Safe(T, C, q.x, q.z, frame) then Repair(q.u, q.x, q.z, true) end end end
        for _, w in ipairs(Pos(wpart)) do if Safe(T, C, w.x, w.z, frame) then Repair(w.u, w.x, w.z, false) end end

        local function Try(def, key, x, z, r, all)
            local b = B.ban[key]
            if b and frame < b then return false end
            local bx, bz = H.Place(T, def, x, z, r, S.px, S.pz, 1e9)
            if not bx then B.ban[key] = frame + C.BAN_S * 30; return false end
            if not Safe(T, C, bx, bz, frame) then return nil end           -- (nil: a place in danger, not a missing one)
            jobs[#jobs + 1] = { key = key, cmd = -def.id, p = { bx, Gy(bx, bz), bz, 0 }, all = all, x = bx, z = bz, def = def }
            return true
        end
        -- the slots of the rows, the back row and the middle first
        local slots, full, danger = {}, true, 0
        for r = 0, B.rows - 1 do
            for k = 0, B.cols - 1 do
                local c = (k % 2 == 1 and -1 or 1) * math.ceil(k / 2)
                local x, z = At(C.FIRST + r * C.ROW, c * C.SIDE - (r % 2 == 1 and C.SIDE / 2 or 0))
                if x > 100 and z > 100 and x < Game.mapSizeX - 100 and z < Game.mapSizeZ - 100 then
                    local s = { r = r, c = c, x = x, z = z }
                    for _, g in ipairs(gunAt) do if Dist(g.x, g.z, x, z) <= 70 then s.gun = g end end
                    for _, g in ipairs(partAt) do if Dist(g.x, g.z, x, z) <= 70 then s.part = g end end
                    slots[#slots + 1] = s
                end
            end
        end
        local mb = T.WG and T.WG.MetalBot
        local air = mb and mb.enemyModel and mb.enemyModel.cls and mb.enemyModel.cls.air or 0
        local PL = type(S.C.PLAN) == "table" and S.C.PLAN or {}
        local wantAA = air > 0 and min(PL.AIR_MAX or 3, math.ceil(air / (PL.AIR_PER or 300))) or 0
        local wantN = min(C.NANO_MAX, 1 + floor(#twins / C.NANO_PER))
        if #jobs < #list and not (jobs[1] and jobs[1].all) and not tpart[1] then
            local done = false
            if #twins >= 1 and #nn + #np < wantN and nd then
                local k = #nn
                done = Try(nd, "nano" .. k, select(1, At(-130, (k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 64)), select(2, At(-130, (k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 64)), 160, true)
            end
            if not done and #twins >= 1 and #an + #ap < wantAA and ad then
                local x, z = At(-50, (#an % 2 == 0 and 1 or -1) * (110 + 90 * floor(#an / 2)))
                done = Try(ad, "aa" .. #an, x, z, 160, true)
            end
            -- a gun's two walls before the next gun once the first row stands (the front guns get shot at first)
            local function Walls()
                local s0 = 17 / max(math.abs(tx), math.abs(tz))
                for i = #slots, 1, -1 do
                    local s = slots[i]
                    if s.gun then
                        for _, side in ipairs({ -s0, s0 }) do
                            local x, z = s.gun.x + ax * C.WALL + tx * side, s.gun.z + az * C.WALL + tz * side
                            local there = false
                            for _, w in ipairs(wallAt) do if Dist(w.x, w.z, x, z) < 15 then there = true end end
                            if not there and #jobs < #list + 1 then if Try(wd, string.format("wall%d:%d:%d", s.r, s.c, side > 0 and 1 or 0), x, z, 0, false) then full = false end end
                        end
                    end
                end
            end
            if not done and #twins >= 3 then Walls() end
            if not done and #jobs == 0 then
                for _, s in ipairs(slots) do
                    if not s.gun and not s.part then
                        local ok = Try(td, string.format("gun%d:%d", s.r, s.c), s.x, s.z, 32, true)
                        if ok then full = false; break elseif ok == nil then danger = danger + 1 end
                    end
                end
            end
            if #jobs == 0 and #twins < 3 then Walls() end
        else full = false end

        -- 2. every slot is filled (or cannot be): the pattern grows
        local grew
        if full and #jobs == 0 and frame - (B.growF or -1e9) >= 90 then
            B.growF = frame
            local x, z = At(C.FIRST + B.rows * C.ROW, 0)
            -- (our army ahead is enough: waiting for ground without any contact never let it grow, game lu1b)
            local st, mo = W.Foe(frame, x, z, 900, C.QUIET_S)
            local own = Cover(T, x, z)
            if st <= 0 and danger == 0 and mo <= C.OK * own then B.rows = B.rows + 1; grew = "forward"
            elseif B.cols < C.WIDE then B.cols = B.cols + 2; grew = string.format("wider (ahead: %.0f static, %.0f units, ours %.0f)", st, mo, own) end
            if grew then H.Log(frame, "the pattern grows %s: %d rows of %d, %d Twin Guards, %d walls, %d nanos", grew, B.rows, B.cols, #twins, #walls, #nn) end
        end

        -- 3. who does what: the first job that is for all, else one each
        local rx, rz = At(max(0, (B.rows - 2) * C.ROW), 0)
        for i, m in ipairs(list) do
            local j = jobs[1] and jobs[1].all and jobs[1] or jobs[i] or jobs[1]
            if j then
                if (m.tries or 0) >= 3 and m.key == j.key and j.def then B.ban[j.key], m.key = frame + C.BAN_S * 30, nil
                else
                    if j.def and m.key ~= j.key and j.all and i == 1 then H.Log(frame, "%s %s at (%.0f, %.0f): %d Twin Guards, %d walls, %d nanos, %d Thistles (enemy air %.0f)", j.def.name, j.key, j.x, j.z, #twins, #walls, #nn, #an, air) end
                    Give(m, j.key, j.cmd, j.p, frame)
                end
            else                                                                -- (nothing that is safe to do: behind the last row but one)
                local gx, gz = rx + tx * (i - 2) * 60, rz + tz * (i - 2) * 60
                if Dist(m.x, m.z, gx, gz) > 120 then Give(m, "back", MOVE, { gx, Gy(gx, gz), gz }, frame) else m.key = nil end
            end
        end
        if frame - (S.logF or -1e9) >= 1800 then S.logF = frame; H.Log(frame, "post: %d Twin Guards, %d walls, %d nanos, %d Thistles, %d cons, %d rows of %d, %d places in danger", #twins, #walls, #nn, #an, #uids, B.rows, B.cols, danger) end
        -- the shared state: this ground is ours, and what is being added to it
        W.Post("fwd", { owner = "forward_crew", domain = "static", phase = "hold", x = cx, z = cz, tx = S.px, tz = S.pz, r = 550, value = (tpart[1] or jobs[1] and jobs[1].def == td) and 2 * (td.metalCost or 0) or 0 }, frame)
    end
    -- the crew is gone and its guns stand: another one, RENEW times
    function P.Renew(T, S, frame)
        local C = Cfg(S)
        if not (S.over and S.wall and S.made >= S.C.N) then return end
        S.goneF = S.goneF or frame
        if (S.renewed or 0) >= C.RENEW or frame - S.goneF < C.RENEW_S * 30 or frame - (S.renF or -1e9) < 150 then return end
        S.renF = frame
        local guns = H.Ours(T, S.px, S.pz, 900, { [S.C.TWIN] = true })
        if #guns < 2 or not H.Army(T, S.C.MATCH) then return end
        S.renewed = (S.renewed or 0) + 1
        S.over, S.orderF, S.askF, S.goneF, S.made, S.pending, S.flee, S.crewHigh, S.lab = false, nil, nil, nil, 0, 0, nil, nil, nil
        H.Log(frame, "another crew for the post at (%.0f, %.0f): %d Twin Guards stand", S.px, S.pz, #guns)
    end
    return P
end

return M
