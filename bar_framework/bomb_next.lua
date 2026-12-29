-- bar_framework/bomb_next.lua -- a bomber over the enemy base has dropped: what next? (bomb_wave option NEXT; nil = off)
-- User 2026-12-24: "they did not have a plan for what to bomb if they lived ... you just have to keep flying over the base and bomb what ever is in a short turning distance ... pick the
-- best target that can be reached in the bomb cooldown."  (question #205)
--   N:Pick(uid, frame, dmg) -> target { x, z, w, key }, claimed for this bomber; nil = nothing known
--   N:Claim(x, z, frame)       the first pass's targets, so that nobody goes for them again at once
-- REACH   the flight to a target is a turn (radius R) and a straight line; it needs LINE of straight before the bombs fall.  A target inside the turning circle costs a full loop.
-- SCORE   worth / max(flight, reload left), x the chance to live through the AA known at the target and half way (exp(-damage / health)).  Too early = one more loop
-- TARGETS known enemy buildings in cells of CELL (at most CELL_N count: what one pass kills); what a pass is not enough for counts by the share it takes off
-- CLAIM_S one bomber a cell for so long: until then the bombs have fallen and the bombers' own eyes (and the scout's) have taken the dead ones off the list
-- O(cells) per pick, one pick per bomber and pass; the cells are made once a second.
local M = { DEFAULTS = { CELL = 160, CELL_N = 6, MIN = 40, R = 330, LINE = 450, CLAIM_S = 9, FAR = 5000 } }
local floor, sqrt, max, min, pi = math.floor, math.sqrt, math.max, math.min, math.pi

-- frames to be lined up and over (tx, tz), from (x, z) flying (hx, hz) at v
function M.Flight(x, z, hx, hz, v, R, line, tx, tz)
    local s = hx * (tz - z) - hz * (tx - x) >= 0 and 1 or -1
    local cx, cz = x - s * hz * R, z + s * hx * R
    local dx, dz = tx - cx, tz - cz
    local D = sqrt(dx * dx + dz * dz)
    if D <= R then return (2 * pi * R + line) / v end
    local L = sqrt(D * D - R * R)
    local turn = (s * (math.atan2(dz, dx) - math.atan2(z - cz, x - cx)) - math.atan2(L, R)) % (2 * pi)
    return (turn * R + L) / v + (L < line and 2 * pi * R / v or 0)
end

function M.New(o)                                            -- o = { EI, AA(frame) -> { x, z, r2, dps }, Kind(defID) -> { hp, w }, cfg }
    local C = {}
    for k, v in pairs(M.DEFAULTS) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do C[k] = v end
    local N, cells, cellsF, claimed = { C = C }, {}, -1e9, {}
    local function Key(x, z) return floor(x / C.CELL) * 100003 + floor(z / C.CELL) end
    local function Cells(frame)
        if frame - cellsF < 30 then return cells end
        cellsF, cells = frame, {}
        local by = {}
        for _, r in ipairs(o.EI.EcoRecords()) do
            if not r.c.mobile and r.x then
                local key = Key(r.x, r.z)
                local c = by[key]
                if not c then c = { x = 0, z = 0, n = 0, l = {}, key = key }; by[key] = c end
                c.x, c.z, c.n = c.x + r.x, c.z + r.z, c.n + 1
                c.l[#c.l + 1] = o.Kind(r.defID)
            end
        end
        for _, c in pairs(by) do
            c.x, c.z = c.x / c.n, c.z / c.n
            cells[#cells + 1] = c
        end
        table.sort(cells, function(a, b) return a.key < b.key end)
        return cells
    end
    function N:Claim(x, z, frame) claimed[Key(x, z)] = frame end
    function N:Pick(uid, frame, dmg)
        local x, _, z = Spring.GetUnitPosition(uid)
        if not x then return end
        local vx, _, vz = Spring.GetUnitVelocity(uid)
        local v = sqrt((vx or 0) ^ 2 + (vz or 0) ^ 2)
        local d = UnitDefs[Spring.GetUnitDefID(uid)] or {}
        local v0 = max(1, (d.speed or 230) / 30)
        local hx, hz = 1, 0
        if v > 0.5 then hx, hz = vx / v, vz / v end
        local rl = (Spring.GetUnitWeaponState and Spring.GetUnitWeaponState(uid, 1, "reloadState") or 0) - frame
        local hp = max(1, Spring.GetUnitHealth(uid) or 1)
        local aa = o.AA and o.AA(frame) or {}
        local best, bs
        for _, c in ipairs(Cells(frame)) do
            local far = (c.x - x) ^ 2 + (c.z - z) ^ 2
            if far < C.FAR ^ 2 and frame - (claimed[c.key] or -1e9) > C.CLAIM_S * 30 then
                local w = 0
                for i = 1, min(#c.l, C.CELL_N) do local k = c.l[i]; w = w + k.w * min(1, (dmg or 500) / k.hp) end
                if w >= C.MIN then
                    local t = M.Flight(x, z, hx, hz, v0, C.R, C.LINE, c.x, c.z)
                    if t - C.LINE / v0 < rl then t = max(t, rl) + 2 * pi * C.R / v0 end      -- (there before it is loaded: round again)
                    local hurt = 0
                    local mx, mz = (x + c.x) / 2, (z + c.z) / 2
                    for i = 1, #aa do
                        local a = aa[i]
                        if (a.x - c.x) ^ 2 + (a.z - c.z) ^ 2 <= a.r2 then hurt = hurt + a.dps * t / 60 end
                        if (a.x - mx) ^ 2 + (a.z - mz) ^ 2 <= a.r2 then hurt = hurt + a.dps * t / 60 end
                    end
                    local s = w / (t + 60) * math.exp(-hurt / hp)
                    if not bs or s > bs then best, bs = { x = c.x, z = c.z, w = w, key = c.key, t = t, n = c.n }, s end
                end
            end
        end
        if best then claimed[best.key] = frame end
        return best
    end
    return N
end
return M
