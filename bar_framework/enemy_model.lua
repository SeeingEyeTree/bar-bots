-- bar_framework/enemy_model.lua -- where the enemy's metal is, and what it is being spent on (2026-12-24).
--
-- User 2026-12-23: "How you win a game is by seeing where your enemy is putting their metal and preventing that from dealing damage to you and then
-- seeing what openings they have to try and kill them."  A summary over enemy_intel's records; gives no orders.
--
--   Update(frame) (every 5 s) -> WG.MetalBot.enemyModel = {
--     cls = { army, air, bomber, aaMob, aaFix, def, eco, bp, labs, strat }   metal value known now (mobile units: seen in the last 5 min)
--     new = the same classes: value first seen in the last WINDOW_S            what the spending goes into
--     mix = { { name, n, value, share } ... }  the ground army by type, the biggest first;  top = its first name
--     medium / raider / heavy = shares of the ground army (by a unit's value: under 260, 260-1500, above)
--     slow = value of the ground army slower than SLOW (Pounders), not in reach of anything of ours for a while
--     fighters = value of the air-only aircraft among cls.air;  antiNuke, silos, labs1, labs2, labs3, inc = metal/s of the mexes known, view = enemyView.cov180 }
-- [EM] rows every 60 s.  unit_runtime ENEMY_MODEL.
local M = {}
M.CFG = { EVERY = 150, WINDOW_S = 180, LOG_S = 60, RAIDER = 200, HEAVY = 1500, SLOW = 50, MEX1 = 2.4, MEX2 = 9.5 }
-- UNSEEN = { EARLY, LATE, FROM_MIN, TO_MIN } (nil = 1; 2026-12-23, 15 games n50-n64 against the enemy's own tracker: the army known is 0.48 of the real one from 9:00 to 14:00 and 0.70
-- from 15:00 on, x 1.45 either way): m.armyEst = the army known x EARLY until FROM_MIN, falling to x LATE at TO_MIN.  For "how far ahead are we", not for what they have.
-- UNSEEN.FIT = { A, K, V } (2026-12-23, 110 games, 1,622 samples from 8:00 to 18:00 against the enemy's own tracker; error of ln(real) on games not fitted 0.29, a constant factor
-- 0.38): armyEst = e^A x known^K x e^(-V x view), view = the share of their base seen in 3 minutes.  Our income or army next to it added nothing.
local D, C = {}, M.CFG
local S = { last = -1e9, log = -1e9 }
local KEYS = { "army", "air", "aaMob", "aaFix", "def", "eco", "bp", "labs", "strat" }

function M.Init(deps) for k, v in pairs(deps) do D[k] = v end; for k, v in pairs(type(deps.cfg) == "table" and deps.cfg or {}) do C[k] = v end
    if C.VANISH and D.EI then D.EI.VANISH = C.VANISH end end            -- (enemy_intel.lua VANISH)

local function ClassOf(c)
    if c.commander or c.scout then return nil end
    if c.silo or (c.interceptor or 0) > 0 then return "strat" end
    if c.factory then return "labs" end
    if c.builder then return "bp" end
    if c.mobile then
        if not c.armed then return nil end
        if c.aaOnly and not c.air then return "aaMob" end
        return c.air and "air" or "army"
    end
    if c.armed then return c.aaOnly and "aaFix" or "def" end
    if c.eco then return "eco" end
    return nil
end

local airLab = {}
local function AirLab(defID)                                    -- (a factory whose units fly)
    local a = airLab[defID]
    if a == nil then
        a = false
        for _, b in ipairs((UnitDefs[defID] or {}).buildOptions or {}) do if UnitDefs[b] and UnitDefs[b].canFly then a = true; break end end
        airLab[defID] = a
    end
    return a
end
function M.Get() return S.m end

function M.Update(frame)
    if frame - S.last < C.EVERY or not D.EI then return S.m end
    S.last = frame
    local m = { frame = frame, cls = {}, new = {}, mix = {}, antiNuke = 0, fighters = 0, silos = 0, airLabs = 0, labs1 = 0, labs2 = 0, labs3 = 0, t3 = 0, inc = 0, slow = 0, raider = 0, medium = 0, heavy = 0 }
    for _, k in ipairs(KEYS) do m.cls[k], m.new[k] = 0, 0 end
    local by = {}
    for _, rec in pairs(D.EI.Records()) do
        local c = rec.c
        local k = c and ClassOf(c)
        if k then
            m.cls[k] = m.cls[k] + c.value
            if k == "air" and c.aaOnly then m.fighters = m.fighters + c.value end
            if frame - (rec.firstFrame or frame) <= C.WINDOW_S * 30 then m.new[k] = m.new[k] + c.value end
            if (c.interceptor or 0) > 0 then m.antiNuke = m.antiNuke + 1 end
            if c.silo then m.silos = m.silos + 1 end
            if c.mex then m.inc = m.inc + (c.tech >= 2 and C.MEX2 or C.MEX1) end
            if c.factory then local t = "labs" .. math.min(3, math.max(1, c.tech)); m[t] = m[t] + 1; if AirLab(rec.defID) then m.airLabs = m.airLabs + 1 end end
            if c.mobile and c.tech >= 3 and not c.commander then m.t3 = m.t3 + 1 end
            if k == "army" then
                local d = UnitDefs[rec.defID]
                local e = by[rec.defID]
                if not e then e = { name = d and d.name or "?", n = 0, value = 0 }; by[rec.defID] = e; m.mix[#m.mix + 1] = e end
                e.n, e.value = e.n + 1, e.value + c.value
                if d and (d.speed or 0) < C.SLOW then m.slow = m.slow + c.value end
                local w = c.value < C.RAIDER and "raider" or c.value < C.HEAVY and "medium" or "heavy"
                m[w] = m[w] + c.value
            end
        end
    end
    local tot = math.max(1, m.cls.army)
    for _, e in ipairs(m.mix) do e.share = e.value / tot end
    m.raider, m.medium, m.heavy = m.raider / tot, m.medium / tot, m.heavy / tot
    table.sort(m.mix, function(a, b) if a.value ~= b.value then return a.value > b.value end return a.name < b.name end)
    m.top = m.mix[1] and m.mix[1].name
    local N, min = C.UNSEEN, frame / 1800
    m.armyEst = m.cls.army * (N and N.LATE + (N.EARLY - N.LATE) * math.max(0, math.min(1, (N.TO_MIN - min) / (N.TO_MIN - N.FROM_MIN))) or 1)
    local mb = D.WG and D.WG.MetalBot
    m.view = mb and mb.enemyView and mb.enemyView.cov180 or 0
    local F = N and N.FIT
    if F and min >= 8 and m.cls.army >= 1000 then m.armyEst = math.max(m.cls.army, math.exp(F.A - F.V * m.view) * m.cls.army ^ F.K) end
    if mb then mb.enemyModel = m end
    S.m = m
    if frame - S.log >= C.LOG_S * 30 then
        S.log = frame
        local mx, a, b = {}, {}, {}
        for i = 1, math.min(4, #m.mix) do local e = m.mix[i]; mx[i] = string.format("%s %d (%.0f%%)", e.name, e.n, 100 * e.share) end
        for _, k in ipairs(KEYS) do a[#a + 1] = string.format("%s %.1f", k, m.cls[k] / 1000); if m.new[k] > 0 then b[#b + 1] = string.format("%s %.1f", k, m.new[k] / 1000) end end
        if C.VANISH then Spring.Echo(string.format("[EM] %d:%02d enemy units written off so far, gone from ground we cover: %d", math.floor(frame / 1800), math.floor(frame / 30) % 60, D.EI.vanished or 0)) end
        Spring.Echo(string.format("[EM] %d:%02d known (k): %s | new in %d s: %s | army: %s | labs T1 %d T2 %d T3 %d, anti-nukes %d, silos %d, income ~%.0f | base seen in 180 s %.0f%% | army about %.1f",
            math.floor(frame / 1800), math.floor(frame / 30) % 60, table.concat(a, ", "), C.WINDOW_S, table.concat(b, ", "), table.concat(mx, ", "),
            m.labs1, m.labs2, m.labs3, m.antiNuke, m.silos, m.inc, 100 * m.view, m.armyEst / 1000))
    end
    return m
end

return M
