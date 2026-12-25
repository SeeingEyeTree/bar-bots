-- bar_framework/map_control.lua
-- MAP_CONTROL (user 2026-12-24: "it needs to be better at finding spots to greed and knowing when making units can make progress ... it was fighting on the enemy side so it would always have more time
-- to rush units if needed.  Try adding a little bit more greed with the map control"; questions #254)
--   Two questions, once a second, answered for everybody in mb.mapControl = { f, control, progress, greed, sinceF, why, ours, home, onOur, soon, killed, lost }:
--   CONTROL    is there time to answer an attack with units not built yet?  The enemy units known in our half are worth less than what we have on our side (or ON_OUR at most), what could be at our base
--              within SOON_S seconds is matched by what stands there, some of our army stands past the middle, and we have looked (VIEW of their base seen in 3 minutes, or units of theirs seen).
--   PROGRESS   do units pay now?  Over the last WINDOW_S our ground army killed KILL_K times what it lost, and at least KILL_MIN: then more of them is the best use of the metal.
--   greed = CONTROL for HOLD_S, no PROGRESS, and our army is not under EVEN x theirs known.  match_first.lua GREED spends it (units pause, cons and economy).
-- [MC] rows.  Off unless the bot sets MAP_CONTROL (unit_runtime option).
local M = {}
M.CFG = { ON_OUR = 500, SOON_S = 30, FWD = 0.45, FWD_MIN = 600, VIEW = 0.15, WINDOW_S = 60, KILL_K = 1.3, KILL_MIN = 1200, HOLD_S = 8, EVEN = 0.9, AGE_S = 45, FROM = 270 }
local C, D
local ev, S = {}, {}
local function Log(f, fmt, ...) Spring.Echo(string.format("[MC] %d:%02d ", math.floor(f / 1800), math.floor(f / 30) % 60) .. string.format(fmt, ...)) end

function M.Init(o)
    D, C, ev, S = o, {}, {}, { logF = -1e9, greedS = 0, controlS = 0 }
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CFG] map_control: option '" .. tostring(k) .. "' is not an option (typo?)") end
        C[k] = v
    end
end
-- a unit of ours or theirs is dead: what it was worth (theirs: everything counts, buildings too; ours: the ground army)
function M.Dead(defID, mine, byThem, frame)
    local d = C and UnitDefs[defID]
    if not d then return end
    if mine then if byThem and (d.speed or 0) > 0 and not d.canFly and #(d.weapons or {}) > 0 then ev[#ev + 1] = { f = frame, l = d.metalCost or 0, k = 0 } end
    else ev[#ev + 1] = { f = frame, k = d.metalCost or 0, l = 0 } end
end

function M.Step(frame)
    if not C or frame % 30 ~= 0 then return end
    local mb, MM, UQ = D.WG and D.WG.MetalBot, D.MM, D.UQ
    if not (mb and MM.Ready()) then return end
    local L = MM.Dist()
    local killed, lost, keep = 0, 0, {}
    for _, e in ipairs(ev) do if frame - e.f <= C.WINDOW_S * 30 then keep[#keep + 1] = e; killed, lost = killed + e.k, lost + e.l end end
    ev = keep
    -- ours: the ground army at home and past the middle
    local home, fwd = 0, 0
    local snap = UQ.snapshot(D.teamID)
    for _, uid in ipairs(snap.ids) do
        local d = UnitDefs[snap.defOf[uid]]
        if d and (d.speed or 0) > 0 and not d.canFly and (d.buildSpeed or 0) == 0 and #(d.weapons or {}) > 0 and (d.metalCost or 0) >= 60 and not Spring.GetUnitIsBeingBuilt(uid) then
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then if MM.Forward(x, z) >= C.FWD * L then fwd = fwd + d.metalCost else home = home + d.metalCost end end
        end
    end
    -- theirs: in our half, and what could be at our base soon
    local onOur, soon, seen = 0, 0, 0
    for _, rec in ipairs(D.EI.ArmedRecords()) do
        local c = rec.c
        if rec.x and c.mobile and not c.air and not c.commander and not c.scout and frame - (rec.frame or 0) <= C.AGE_S * 30 then
            local d = UnitDefs[rec.defID or -1]
            local v = c.value or 0
            seen = seen + v
            if MM.Forward(rec.x, rec.z) < 0.45 * L then onOur = onOur + v end
            local far = MM.BaseDist and MM.BaseDist(rec.x, rec.z) or MM.Forward(rec.x, rec.z)
            if (far or 1e9) / math.max(20, d and d.speed or 60) <= C.SOON_S then soon = soon + v end
        end
    end
    local em, def = mb.enemyModel, mb.defence
    local foe = em and em.cls and em.cls.army or 0
    local view = mb.enemyView and mb.enemyView.cov180 or 0
    local why
    if frame < C.FROM * 30 then why = "early"
    elseif onOur > math.max(C.ON_OUR, home) then why = "they are in our half"
    elseif soon > math.max(C.ON_OUR, home) then why = "they can be here soon"
    elseif fwd < C.FWD_MIN then why = "none of ours past the middle"
    elseif view < C.VIEW and seen <= 0 then why = "nothing seen of them"
    elseif def and frame - (def.frame or -1e9) <= 150 and (def.incomingShort or not def.covered) then why = "a threat is not covered" end
    local control = why == nil
    if not control then S.since = nil elseif not S.since then S.since = frame end
    local progress = killed >= C.KILL_MIN and killed >= C.KILL_K * lost
    if control and progress then why = "units pay" elseif control and home + fwd < C.EVEN * foe then why = "army too small" end
    local greed = why == nil and frame - S.since >= C.HOLD_S * 30
    if control then S.controlS = S.controlS + 1 end
    if greed then S.greedS = S.greedS + 1 end
    if greed ~= S.greed or frame - S.logF >= 900 then
        S.greed, S.logF = greed, frame
        Log(frame, "%s%s | ours %.0f home %.0f forward, theirs %.0f known, %.0f in our half, %.0f here within %d s | last %d s killed %.0f lost %.0f | control %d s, greed %d s so far", greed and "GREED" or control and "control" or "no control",
            why and ": " .. why or "", home, fwd, foe, onOur, soon, C.SOON_S, C.WINDOW_S, killed, lost, S.controlS, S.greedS)
    end
    mb.mapControl = { f = frame, control = control, progress = progress, greed = greed, sinceF = S.since, why = why, ours = home + fwd, home = home, onOur = onOur, soon = soon, killed = killed, lost = lost }
end

return M
