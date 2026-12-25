-- bar_framework/finish.lua
-- FINISH (questions #256; user 2026-12-24: "a 1000% av lead does not instantly win", "it just needs to kill the enemy with it"): game lu4b, 88k ground army against 3k from 16:00 on and not won
-- at 18:30.  Every group took the building nearest to it, i.e. the rim of their base, while ~90 mexes, the labs' nanos and the commander stood with nothing in front of them.
--   ON while our ground army is K x theirs (enemyModel armyEst), at least MIN, and VIEW of their base was seen in 3 minutes; OFF under K_OFF x.
--   While on, mb.finish = { f, For = function(key, x, z) }: a place in their base for the group `key` that stands at (x, z): cells of their buildings by worth (labs, build power and the
--   commander first) over the way there, less for every other group that has it, kept until it is razed.  gator_group.lua (body and side groups) and skirmish.lua (Banisher groups) ask it.
-- No waiting anywhere: a group goes from where it is.  [FIN] rows.  Off unless the bot sets FINISH (unit_runtime option).
local M = {}
M.CFG = { K = 4, K_OFF = 2.5, MIN = 15000, VIEW = 0.3, CELL = 800, LAB_W = 3, NANO_W = 4, COM_V = 15000, COM_S = 60, NEAR = 2000, SHARED = 1, STICKY = 1.5, CLAIM_S = 5 }
local C, D
local on, cells, claims, logF
local function Log(f, fmt, ...) Spring.Echo(string.format("[FIN] %d:%02d ", math.floor(f / 1800), math.floor(f / 30) % 60) .. string.format(fmt, ...)) end

function M.Init(o)
    D, C, on, cells, claims, logF = o, {}, false, {}, {}, -1e9
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CFG] finish: option '" .. tostring(k) .. "' is not an option (typo?)") end
        C[k] = v
    end
end

local function Cells(frame)
    local by, list = {}, {}
    for _, rec in ipairs(D.EI.EcoRecords()) do
        local c = rec.c
        if rec.x and not c.mobile then
            local key = math.floor(rec.x / C.CELL) * 1000 + math.floor(rec.z / C.CELL)
            local q = by[key]
            if not q then q = { x = 0, z = 0, n = 0, v = 0, key = key }; by[key] = q; list[#list + 1] = q end
            q.x, q.z, q.n = q.x + rec.x, q.z + rec.z, q.n + 1
            q.v = q.v + (c.value or 0) * (c.factory and C.LAB_W or c.builder and C.NANO_W or 1)
        end
    end
    for _, q in ipairs(list) do q.x, q.z = q.x / q.n, q.z / q.n end
    for _, rec in ipairs(D.EI.ArmedRecords()) do
        if rec.x and rec.c.commander and frame - (rec.frame or 0) <= C.COM_S * 30 then
            list[#list + 1] = { x = rec.x, z = rec.z, n = 1, v = C.COM_V, key = -1, com = rec.uid }
        end
    end
    table.sort(list, function(p, q) return p.key < q.key end)
    return list
end

-- -> { x, z, n, v, key, com } or nil (nothing of theirs known)
local function For(key, x, z)
    local f = Spring.GetGameFrame()
    local mine, held = claims[key], {}
    for k, c in pairs(claims) do
        if f - c.f > C.CLAIM_S * 30 then claims[k] = nil elseif k ~= key then held[c.key] = (held[c.key] or 0) + 1 end
    end
    local best, bs
    for _, q in ipairs(cells) do
        local s = q.v / (math.sqrt((q.x - x) ^ 2 + (q.z - z) ^ 2) + C.NEAR) / (1 + C.SHARED * (held[q.key] or 0))
        if mine and mine.key == q.key then s = s * C.STICKY end
        if not bs or s > bs then best, bs = q, s end
    end
    claims[key] = best and { key = best.key, f = f } or nil
    return best
end

function M.Step(frame)
    if not C or frame % 30 ~= 0 then return end
    local mb = D.WG and D.WG.MetalBot
    if not mb then return end
    local em, v = mb.enemyModel, mb.enemyView
    local us, foe = mb.armyGround or 0, em and (em.armyEst or em.cls and em.cls.army) or 1e9
    local now = us >= C.MIN * (on and 0.7 or 1) and us >= (on and C.K_OFF or C.K) * foe and (on or (v and v.cov180 or 0) >= C.VIEW)
    if now then cells = Cells(frame) end
    if now ~= on or now and frame - logF >= 900 then
        on, logF = now, frame
        local n = 0
        for _ in pairs(claims) do n = n + 1 end
        Log(frame, "%s: our ground army %.0f, theirs about %.0f; %d places of theirs, %d groups with one", now and "FINISH, every group at its own place" or "over", us, foe, #cells, n)
        if not now then claims = {} end
    end
    mb.finish = now and #cells > 0 and { f = frame, For = For } or nil
end
return M
