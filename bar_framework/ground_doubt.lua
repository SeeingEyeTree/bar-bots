-- ground_doubt.lua -- how far the maps can be believed: where could the tanks be that we do NOT see?  (question #341, user 2026-12-26: "the confidence we should have in our map based on how
-- much we have seen in the past and what vision we have"; study knowledge/learning/studies/2026-12-26_air_and_trust_maps.md)   Orders nothing: it answers.
--   local D = VFS.Include(...).New{ GM = ground_math, G = grid }
--   D.Step(frame, lost, known, labs, Sees, hx, hz, tick)      every STEP_S seconds.   lost = { {uid, x, z, vx, vz, speed, strength} } where each was last seen and how it moved; known = strength of all of theirs that we
--                              have seen and that lives; labs = {{x, z}} (or where they started); Sees(x, z) = in sight or on radar now; hx, hz = our base
--   D.Hidden()                 { [cell] = strength of theirs we do not see that may be within R of the cell }
--   D.Chance(e, raid)          the chance that a raid of that strength really is there (raid nil = RAID)
--   D.groups                   the lost ones: { w, n, f (when), x, z (where last seen), p = { [cell] = share } }
-- LOST: a group drives on, stands, or every STEP_S changes its way with chance TURN, rather toward us (LEAN; of 36 recorded games' lost tanks half went further out, 1 in 6 back).  Where we look and it is not, it is not
-- (SEE of it: 96% of the tanks in sight or radar are reported).  NEVER SEEN: a flow out of their labs that moves the same way, its size NEW x what we know lives.
-- Measured on the games it was not tuned on: says 30% -> is 30%; says 60% -> is 59%.  How long ago we looked is no guide by itself (0.2-0.4, worse than a coin): the empty corners are looked at least.
local M = {}
M.P = { STEP_S = 3, TURN = 0.3, STAND = 0.1, SEE = 0.85, LEAN = 1.4, SPREAD = 180, NEW = 0.4, NEW0 = 300, NEW_V = 80, R = 700, RAID = 1000, K = 2, POW = 1.3, LEAST = 2e-4, JOIN_S = 10, JOIN_R = 600, GROUPS = 24 }
local floor, max, min, sqrt, exp, abs = math.floor, math.max, math.min, math.sqrt, math.exp, math.abs
local none = function() end
function M.New(X)
    local GM, G, P = X.GM, X.G, M.P
    local C, NX, NZ, N = GM.CELL, G.nx, G.nz, G.nx * G.nz
    local D = { groups = {}, un = {}, unW = 0 }
    local WX, WZ = {}, {}
    for d = 1, 8 do WX[d], WZ[d] = math.cos((d - 1) * math.pi / 4), math.sin((d - 1) * math.pi / 4) end
    for d = 1, 9 do D.un[d] = {} end
    local turn, turnAt = {}, nil                                          -- [d][cell]: which way they rather take
    local function Turns(hx, hz)
        if turnAt and (turnAt[1] - hx) ^ 2 + (turnAt[2] - hz) ^ 2 < 500 ^ 2 then return end
        turnAt = { hx, hz }
        for d = 1, 8 do turn[d] = turn[d] or {} end
        for c = 1, N do
            local x, z = GM.Centre(G, c)
            local l, s = max(300, sqrt((hx - x) ^ 2 + (hz - z) ^ 2)), 0
            for d = 1, 8 do local v = exp(P.LEAN * ((hx - x) * WX[d] + (hz - z) * WZ[d]) / l); turn[d][c] = v; s = s + v end
            for d = 1, 8 do turn[d][c] = turn[d][c] / s * P.TURN * (1 - P.STAND) end
        end
    end
    -- one step of a cloud h[1..9][cell] (8 ways, 9 = standing); seen[cell] = the share of the cell we look at; returns the new one and what is left of it
    local function Move(h, v, seen, tick)
        local o, tot, m = {}, {}, min(0.95, v * P.STEP_S / C)
        for d = 1, 8 do
            local q, mx, mz = {}, m * WX[d], m * WZ[d]
            local ix, iz, ax, az = mx > 0 and 1 or -1, mz > 0 and 1 or -1, abs(mx), abs(mz)
            for c, w in pairs(h[d]) do
                local i, j = floor((c - 1) / NZ), (c - 1) % NZ
                local i2, j2 = i + ix, j + iz
                if i2 < 0 or i2 >= NX then i2 = i end                       -- (the edge of the map: along it)
                if j2 < 0 or j2 >= NZ then j2 = j end
                local a, b = i * NZ + 1, i2 * NZ + 1
                q[a + j] = (q[a + j] or 0) + w * (1 - ax) * (1 - az)
                if ax > 0.01 then q[b + j] = (q[b + j] or 0) + w * ax * (1 - az) end
                if az > 0.01 then q[a + j2] = (q[a + j2] or 0) + w * (1 - ax) * az end
                if ax > 0.01 and az > 0.01 then q[b + j2] = (q[b + j2] or 0) + w * ax * az end
            end
            o[d] = q
            for c, w in pairs(q) do tot[c] = (tot[c] or 0) + w end
            tick()
        end
        o[9] = {}
        for c, w in pairs(h[9]) do o[9][c] = w; tot[c] = (tot[c] or 0) + w end
        local left, new = 0, { {}, {}, {}, {}, {}, {}, {}, {}, {} }
        for c, w in pairs(tot) do
            local k = 1 - P.SEE * (seen[c] or 0)
            if w * k > P.LEAST then
                for d = 1, 8 do local a = ((o[d][c] or 0) * (1 - P.TURN) + w * turn[d][c]) * k; new[d][c] = a; left = left + a end
                local a = ((o[9][c] or 0) * (1 - P.TURN) + w * P.TURN * P.STAND) * k; new[9][c] = a; left = left + a
            end
        end
        tick()
        return new, left
    end
    local function Scale(h, k) for d = 1, 9 do for c, w in pairs(h[d]) do h[d][c] = w * k end end end
    local function Cloud(u)                                               -- one that was just lost: round its last place, on along its way
        local h, x, z, sum = { {}, {}, {}, {}, {}, {}, {}, {}, {} }, u[2], u[3], 0
        local v, way, s = sqrt(u[4] ^ 2 + u[5] ^ 2), {}, 0
        for d = 1, 8 do way[d] = v < 15 and 1 or max(0, (u[4] * WX[d] + u[5] * WZ[d]) / v - 0.6); s = s + way[d] end
        local stand = v < 15 and 0.6 or 0.08
        local ci, cj, at = floor(x / C), floor(z / C), {}
        for i = max(0, ci - 1), min(NX - 1, ci + 1) do for j = max(0, cj - 1), min(NZ - 1, cj + 1) do
            local w = exp(-(((i + 0.5) * C - x) ^ 2 + ((j + 0.5) * C - z) ^ 2) / (2 * P.SPREAD ^ 2))
            at[i * NZ + j + 1] = w; sum = sum + w
        end end
        for c, w in pairs(at) do for d = 1, 8 do if way[d] > 0 then h[d][c] = w / sum * way[d] / s * (1 - stand) end end; h[9][c] = w / sum * stand end
        return h
    end
    local function Blend(a, wa, b, wb)                                    -- b into a, by weight
        local s = wa + wb
        for d = 1, 9 do
            for c, w in pairs(a[d]) do a[d][c] = w * wa / s end
            for c, w in pairs(b[d]) do a[d][c] = (a[d][c] or 0) + w * wb / s end
        end
    end
    local function Join(g, h, w, x, z) Blend(g.h, g.w, h, w); g.x, g.z, g.w = (g.x * g.w + x * w) / (g.w + w), (g.z * g.w + z * w) / (g.w + w), g.w + w end

    function D.Step(frame, lost, known, labs, Sees, hx, hz, tick)
        tick = tick or none
        Turns(hx, hz)
        local steps = D.f and max(1, min(5, floor((frame - D.f) / (P.STEP_S * 30) + 0.5))) or 1      -- (asked late, at a fast replay: that many steps at once)
        local seen, a, b = {}, C * 0.25, C * 0.75
        for c = 1, N do
            local x, z = GM.Centre(G, c); x, z = x - C / 2, z - C / 2
            seen[c] = ((Sees(x + a, z + a) and 1 or 0) + (Sees(x + a, z + b) and 1 or 0) + (Sees(x + b, z + a) and 1 or 0) + (Sees(x + b, z + b) and 1 or 0)) / 4
            if c % 32 == 0 then tick() end
        end
        D.seen = seen
        local is, live = {}, {}
        for _, u in ipairs(lost) do is[u[1]] = u end
        for _, g in ipairs(D.groups) do                                   -- (found again, or dead: out of its group)
            local w, n = 0, 0
            for uid in pairs(g.uids) do if is[uid] then w, n = w + is[uid][7], n + 1; is[uid] = nil else g.uids[uid] = nil end end
            g.w, g.n = w, n
            if n > 0 then live[#live + 1] = g end
        end
        for _, u in ipairs(lost) do if is[u[1]] and u[7] > 0 then
            local best, bd
            for _, g in ipairs(live) do if frame - g.f <= P.JOIN_S * 30 then local d = (g.x - u[2]) ^ 2 + (g.z - u[3]) ^ 2; if d <= P.JOIN_R ^ 2 and (not bd or d < bd) then best, bd = g, d end end end
            if best then Join(best, Cloud(u), u[7], u[2], u[3])
            else best = { h = Cloud(u), w = u[7], n = 0, f = frame, x = u[2], z = u[3], v = 0, uids = {} }; live[#live + 1] = best end
            best.uids[u[1]] = true; best.n = best.n + 1; best.v = max(best.v, u[6])
            tick()
        end end
        while #live > P.GROUPS do                                         -- (too many: the two oldest are one)
            local g, o = live[1], table.remove(live, 2)
            Join(g, o.h, o.w, o.x, o.z); for uid in pairs(o.uids) do g.uids[uid] = true end; g.n, g.v = g.n + o.n, max(g.v, o.v)
        end
        local sum = {}
        local function Add(h, w) local p = {}; for d = 1, 9 do for c, q in pairs(h[d]) do p[c] = (p[c] or 0) + q end end for c, q in pairs(p) do sum[c] = (sum[c] or 0) + q * w end return p end
        for _, g in ipairs(live) do
            local h, left = Move(g.h, g.v, seen, tick)
            for _ = 2, steps do if left > 1e-6 then Scale(h, 1 / left); h, left = Move(h, g.v, seen, tick) end end
            if left > 1e-6 then Scale(h, 1 / left); g.h = h                 -- (we looked everywhere it could be: it stays where it was thought to be)
            else local s = 0; for d = 1, 9 do for _, q in pairs(g.h[d]) do s = s + q end end; Scale(g.h, 1 / max(1e-9, s)) end
            g.p = Add(g.h, g.w)
            tick()
        end
        D.groups = live
        local un, left = Move(D.un, P.NEW_V, seen, tick)
        for _ = 2, steps do un, left = Move(un, P.NEW_V, seen, tick) end
        Scale(un, 0.985); left = left * 0.985
        for _, l in ipairs(labs) do local c = GM.CellOf(G, l[1], l[2]); un[9][c] = (un[9][c] or 0) + 0.05 / #labs; left = left + 0.05 / #labs end
        D.un, D.unW = un, max(0, P.NEW * (known + P.NEW0) - P.NEW0)
        if left > 0 then D.unP = Add(un, D.unW / left) end
        tick()
        local out, r = {}, floor(P.R / C) + 1                              -- within R of each cell
        for c = 1, N do out[c] = 0 end
        for c, w in pairs(sum) do
            local i, j = floor((c - 1) / NZ), (c - 1) % NZ
            for di = -r, r do for dj = -r, r do
                if i + di >= 0 and i + di < NX and j + dj >= 0 and j + dj < NZ and (di * di + dj * dj) * C * C <= P.R * P.R then local q = (i + di) * NZ + j + dj + 1; out[q] = out[q] + w end
            end end
            tick()
        end
        D.hidden, D.f = out, frame
    end
    function D.Hidden() return D.hidden end
    function D.Chance(e, raid) return 1 - exp(-(e / (P.K * (raid or P.RAID))) ^ P.POW) end
    return D
end
return M
