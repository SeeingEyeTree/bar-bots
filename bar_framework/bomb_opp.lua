-- bar_framework/bomb_opp.lua -- bombs on the way (bomb_pair / bomb_wave option OPP; nil = off)
-- User 2026-12-24: "Does your bombing logic have opertuiscit bombing. Ie if there is a decent target on the way it will try and drop bombs on that?"  bomb_run's OPPORTUNE had it (user
-- 2026-11-24: "You know what the reload time is and the distance to the main target"), the bomber modules written since did not.
--   O:Step(uid, frame, left, resume) -> true while it is on such a drop: a loaded bomber with a group of enemy buildings worth MIN nearly straight ahead ATTACKs it, no detour (SIDE), if it
--   is loaded again before its own target: `left` = distance still to fly.  Dropped, or MAX_S gone by: resume() gives its own order again.
-- The buildings are put in a grid once every 2 s; a check looks at the 9 cells ahead.  [BO] rows.
local M = { DEFAULTS = { MIN = 80, NEAR = 380, FAR = 950, SIDE = 130, SAFETY = 1.2, MAX_S = 6, CELL = 160 } }
local floor, sqrt, max = math.floor, math.sqrt, math.max
local function Clock(f) return string.format("%d:%02d", floor(f / 1800), floor(f / 30) % 60) end

function M.New(o)                                              -- o = { EI, cfg }
    local C = {}
    for k, v in pairs(M.DEFAULTS) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    local O, on, grid, gridF, reloadS = {}, {}, {}, -1e9, {}
    local BIG = C.CELL * 3
    local function Reload(uid)
        local id = Spring.GetUnitDefID(uid)
        if not id then return end
        if not reloadS[id] then
            local d, r = UnitDefs[id], 0
            for _, w in ipairs(d.weapons or {}) do local wd = WeaponDefs and WeaponDefs[w.weaponDef]; r = max(r, wd and wd.reload or 0) end
            reloadS[id] = r > 0 and r or 10
            Spring.Echo(string.format("[BO] %s: %.1f s to reload, %.0f a second", d.name, reloadS[id], d.speed or 0))
        end
        return reloadS[id], UnitDefs[id].speed or 230
    end
    local function Grid(frame)
        if frame - gridF < 60 then return end
        gridF, grid = frame, {}
        local cells = {}
        for _, r in ipairs(o.EI.EcoRecords()) do
            if not r.c.mobile and r.x then
                local k = floor(r.x / C.CELL) * 100003 + floor(r.z / C.CELL)
                local c = cells[k]
                if not c then c = { v = 0, x = 0, z = 0, n = 0 }; cells[k] = c end
                c.v, c.x, c.z, c.n = c.v + (r.c.value or 0), c.x + r.x, c.z + r.z, c.n + 1
            end
        end
        for _, c in pairs(cells) do
            if c.v >= C.MIN then
                c.x, c.z = c.x / c.n, c.z / c.n
                local k = floor(c.x / BIG) * 100003 + floor(c.z / BIG)
                grid[k] = grid[k] or {}
                table.insert(grid[k], c)
            end
        end
    end
    function O:Forget(uid) on[uid] = nil end
    function O:Step(uid, frame, left, resume)
        local s = on[uid]
        local rl = Spring.GetUnitWeaponState and Spring.GetUnitWeaponState(uid, 1, "reloadState") or 0
        if s then
            local drop = rl > s.rl + 5
            if drop and not s.drop then s.drop = frame end
            if s.drop and frame - s.drop >= 40 or frame - s.f > C.MAX_S * 30 then             -- (the five bombs fall 8 frames apart)
                on[uid] = nil
                Spring.Echo(string.format("[BO] %s bomber %d: %s %d buildings (%.0f) on its way", Clock(frame), uid, s.drop and "dropped on" or "did not drop on", s.n, s.v))
                resume()
                return false
            end
            return true
        end
        if (frame + uid) % 6 ~= 0 or rl > frame then return false end
        local reload, speed = Reload(uid)
        if not reload or left < reload * speed * C.SAFETY + C.FAR then return false end
        local x, _, z = Spring.GetUnitPosition(uid)
        local vx, _, vz = Spring.GetUnitVelocity(uid)
        local v = vx and sqrt(vx * vx + vz * vz) or 0
        if not x or v < 5 then return false end                                               -- (turning or taking off)
        vx, vz = vx / v, vz / v
        Grid(frame)
        local mid = (C.NEAR + C.FAR) / 2
        local gx, gz = floor((x + vx * mid) / BIG), floor((z + vz * mid) / BIG)
        local best
        for i = -1, 1 do for j = -1, 1 do
            for _, c in ipairs(grid[(gx + i) * 100003 + gz + j] or {}) do
                local a, q = (c.x - x) * vx + (c.z - z) * vz, math.abs(-(c.x - x) * vz + (c.z - z) * vx)
                if a >= C.NEAR and a <= C.FAR and q <= C.SIDE and (not best or c.v > best.v) then best = c end
            end
        end end
        if not best then return false end
        on[uid] = { f = frame, rl = rl, v = best.v, n = best.n }
        Spring.GiveOrderToUnit(uid, 20, { best.x, Spring.GetGroundHeight(best.x, best.z) or 0, best.z }, {})
        return true
    end
    return O
end
return M
