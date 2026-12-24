-- bar_framework/band_high.lua -- the band nanos build at HIGH priority (macro_runtime BAND_HIGH, off by default; #187)
-- User 2026-12-24: "Have the nanos in the bands be on high prio normally and only take them off high prio when the bot really needs to spend on army.
-- It staled out on eco for no reason".  BAR sets every new builder LOW, so in a metal stall the labs (normal) took everything and the bands stood still.
-- WG.PrioHome[uid] = true: at rest this nano is HIGH; build_priority.lua SetLow leaves it so.  Off (all LOW) while match_first says outmatched, and
-- OFF_S after; then the labs and their nanos (match_first sets those HIGH) come first.
local M = { DEFAULTS = { OFF_S = 10 } }
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")
local S = { set = {}, n = 0, offS = 0 }

-- D = { WG, crew, army = function(uid) -> true while match_first has it HIGH for the army }, once a second
function M.Tick(CFG, frame, D)
    BPR.Tick(frame)
    if frame % 30 ~= 0 or not (D.crew and D.crew.L and D.WG) then return end
    local mf = D.WG.MetalBot and D.WG.MetalBot.matchFirst
    if mf and mf.on then S.offF = frame end
    local on = not (S.offF and frame - S.offF < ((type(CFG) == "table" and CFG.OFF_S) or M.DEFAULTS.OFF_S) * 30)
    if on ~= S.on then
        S.on = on
        Spring.Echo(string.format("[BH] %d:%02d band nanos %s (%d)", math.floor(frame / 1800), math.floor(frame / 30) % 60, on and "HIGH" or "LOW: outmatched, the army first", S.n))
        if not on then
            D.WG.PrioHome = nil
            for uid in pairs(S.set) do if Spring.GetUnitDefID(uid) and not D.army(uid) then BPR.SetLow(uid) end end
            S.set, S.n = {}, 0
        end
    end
    if not on then S.offS = S.offS + 1; return end
    D.WG.PrioHome = S.set
    for _, s in ipairs(D.crew.L.nanos) do
        local uid = s.band and s.state == "nano" and s.unitID
        if uid and not S.set[uid] and Spring.GetUnitDefID(uid) then S.set[uid] = true; S.n = S.n + 1; BPR.SetHigh(uid, frame) end
    end
    if frame % 1800 == 0 then
        for uid in pairs(S.set) do if not Spring.GetUnitDefID(uid) then S.set[uid] = nil; S.n = S.n - 1 end end
        Spring.Echo(string.format("[BH] %d:00 %d band nanos HIGH, off %d s so far", math.floor(frame / 1800), S.n, S.offS))
    end
end

return M
