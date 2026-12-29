-- bar_framework/open_way.lua  (the cheapest way from a place to everywhere else, round what is known of the enemy)
-- User 2026-12-24 (question #203): "You are just looking for anything exposed ... look for whatever is easiest to kill and move units on a path that might get them there."  (Game br1n 7:00: 30 Gators drove
-- at one guarded mex for two minutes, two nanos with nobody round them 2,200 away.)
--   One Dijkstra over a CELL grid gives the way's cost to every cell, so ranking 200 targets by the way there costs no more than one.
--   danger   per cell: the worth (early_pair's Need) of known armed enemies that reach it (mobile: seen in the last FRESH frames, range + MARGIN).  A cell with danger x BEAT > ours is shut; else it costs
--            1 + K x danger / ours.  The commander's circle is always shut.
--   seen     when a cell was last in our sight; not in the last SEEN_S: UNSEEN x its cost.
-- O(cells log cells) a field; the caller keeps it.  No orders, no state but `seen`.
local M = {}
M.CFG = { CELL = 320, FRESH = 600, MARGIN = 200, K = 6, BEAT = 1.2, COM = 650, SEEN_S = 60, UNSEEN = 1.6 }

function M.New(X)                                                    -- { EI, Need, allyID }
    local C, EI = M.CFG, X.EI
    local W, H
    local seen, seenF = {}, -1e9
    local O = {}
    local function Size() if not W then W, H = math.ceil(Game.mapSizeX / C.CELL), math.ceil(Game.mapSizeZ / C.CELL) end end
    local function Cell(x, z)
        local i, j = math.floor(x / C.CELL), math.floor(z / C.CELL)
        return math.max(0, math.min(W - 1, i)) + math.max(0, math.min(H - 1, j)) * W
    end
    function O.Look(frame)                                           -- once a second or so
        Size()
        if frame - seenF < 30 or not Spring.IsPosInLos then return end
        seenF = frame
        for j = 0, H - 1 do for i = 0, W - 1 do
            if Spring.IsPosInLos((i + 0.5) * C.CELL, 0, (j + 0.5) * C.CELL, X.allyID) then seen[i + j * W] = frame end
        end end
    end
    -- the field from (x, z) for a group worth `ours`
    function O.Field(frame, x, z, ours, com, wide)                   -- com: the commander is no obstacle (gator_group DIVE); wide: how far outside their range to stay of what moves (split_off WIDE)
        Size()
        local danger = {}
        local function Add(px, pz, r, v)
            local a, b = math.max(0, math.floor((px - r) / C.CELL)), math.min(W - 1, math.floor((px + r) / C.CELL))
            for j = math.max(0, math.floor((pz - r) / C.CELL)), math.min(H - 1, math.floor((pz + r) / C.CELL)) do
                for i = a, b do
                    local dx, dz = (i + 0.5) * C.CELL - px, (j + 0.5) * C.CELL - pz
                    if dx * dx + dz * dz <= r * r then local k = i + j * W; danger[k] = (danger[k] or 0) + v end
                end
            end
        end
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c.commander then if not com then Add(rec.x, rec.z, C.COM, 1e6) end
            elseif c.hitsGnd and not c.aaOnly and not c.scout and not (UnitDefs[rec.defID] or {}).canFly and (not c.mobile or frame - rec.frame <= C.FRESH) then
                Add(rec.x, rec.z, math.max(300, (c.range or 0) + (c.mobile and wide or C.MARGIN)), X.Need(rec.defID))
            end
        end
        local s = Cell(x, z)
        local dist, prev, done = { [s] = 0 }, {}, {}
        local hk, hd, n = { s }, { 0 }, 1                            -- (a binary heap)
        while n > 0 do
            local k, d = hk[1], hd[1]
            local lk, ld = hk[n], hd[n]
            hk[n], hd[n] = nil, nil; n = n - 1
            if n > 0 then
                local i = 1
                while true do
                    local c = 2 * i
                    if c > n then break end
                    if c < n and hd[c + 1] < hd[c] then c = c + 1 end
                    if hd[c] >= ld then break end
                    hk[i], hd[i] = hk[c], hd[c]; i = c
                end
                hk[i], hd[i] = lk, ld
            end
            if not done[k] then
                done[k] = true
                local ci, cj = k % W, math.floor(k / W)
                for dj = -1, 1 do for di = -1, 1 do
                    local i, j = ci + di, cj + dj
                    if (di ~= 0 or dj ~= 0) and i >= 0 and j >= 0 and i < W and j < H then
                        local q = i + j * W
                        local g = danger[q] or 0
                        if not done[q] and g * C.BEAT <= ours then
                            local step = C.CELL * ((di ~= 0 and dj ~= 0) and 1.414 or 1) * (1 + C.K * g / math.max(1, ours)) * (frame - (seen[q] or -1e9) > C.SEEN_S * 30 and C.UNSEEN or 1)
                            local nd = d + step
                            if not dist[q] or nd < dist[q] then
                                dist[q], prev[q] = nd, k
                                n = n + 1
                                local p = n
                                while p > 1 do
                                    local u = math.floor(p / 2)
                                    if hd[u] <= nd then break end
                                    hk[p], hd[p] = hk[u], hd[u]; p = u
                                end
                                hk[p], hd[p] = q, nd
                            end
                        end
                    end
                end end
            end
        end
        local F = { f = frame, x = x, z = z, ours = ours }
        -- the cost of the way to (tx, tz), or to the nearest open cell next to it; nil: no way
        local function Near(tx, tz)
            local t = Cell(tx, tz)
            if dist[t] then return t end
            local b
            for dj = -2, 2 do for di = -2, 2 do
                local i, j = t % W + di, math.floor(t / W) + dj
                if i >= 0 and j >= 0 and i < W and j < H then local q = i + j * W; if dist[q] and (not b or dist[q] < dist[b]) then b = q end end
            end end
            return b
        end
        function F.Cost(tx, tz) local q = Near(tx, tz); return q and dist[q] end
        -- the way there: points every cell from the start's side, the worst danger on it, the share of it seen lately
        function F.Way(tx, tz)
            local q = Near(tx, tz)
            if not q then return end
            local out, worst, fresh = {}, 0, 0
            while q do
                table.insert(out, 1, { x = (q % W + 0.5) * C.CELL, z = (math.floor(q / W) + 0.5) * C.CELL })
                worst = math.max(worst, danger[q] or 0)
                if frame - (seen[q] or -1e9) <= C.SEEN_S * 30 then fresh = fresh + 1 end
                q = prev[q]
            end
            return out, worst, fresh / #out
        end
        return F
    end
    return O
end
-- the point `ahead` elmos along a way from where (x, z) is on it; and whether the end is within `ahead`
function M.Ahead(way, x, z, ahead)
    local bi, bd = 1, nil
    for i, p in ipairs(way) do local d = (p.x - x) ^ 2 + (p.z - z) ^ 2; if not bd or d <= bd then bi, bd = i, d end end
    local left = ahead
    for i = bi, #way - 1 do
        left = left - math.sqrt((way[i + 1].x - way[i].x) ^ 2 + (way[i + 1].z - way[i].z) ^ 2)
        if left <= 0 then return way[i + 1].x, way[i + 1].z, false end
    end
    return way[#way].x, way[#way].z, true
end
return M
