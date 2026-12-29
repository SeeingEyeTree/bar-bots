-- bar_framework/needs/urgent.lua -- the overdraw: HIGH builder priority while a deadline need is being built (2026-11-26).
--
-- User 2026-11-26: "I think the easiest way to do overdraw is just to set the nanos or cons working on it to high prio when they are doing the job."
-- Every tick: the labs of live deadline needs (needs with `deadline` and `labs`, still short), at most URGENT_LABS of them (earliest deadline first),
-- that are building something now, and the spine nanos within NANO_R of each, go to HIGH builder priority (build_priority.lua: BAR's stall rule then
-- feeds them first); a lab / nano that leaves the set goes back to LOW.  [NEED] rows count the switches.
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")

local M = {}
M.CFG = { URGENT_LABS = 3, NANO_R = 450, HOLD_S = 10 }   -- HOLD_S: a unit stays HIGH this long after it was last wanted (game 2: ~3000 switches as labs went idle between units)

-- OWED (needs.lua option; nil = off; 2026-12-24, game lk5n: army allowed 45% of the income, 16-28% spent, 7-29k of budget unspent, metal stalled: ~100 band nanos at HIGH ate first,
-- the labs at LOW got what was left): while the army's budget holds more than ON seconds of its rate, the labs building an armed unit and the nanos helping on one are HIGH too, until
-- it is under OFF.  The budget still says how much; this only lets it be spent.  { ON = 10, OFF = 3, HOLD_S = 5 }
-- OWED.AFTER = "coravp" (2026-12-24): only from the first finished one of these on: the T1 economy keeps its first call on the metal before (user: greedy T1, never stop scaling).
-- OWED.FIRST { unit = true } (2026-12-24, 4 games 10:00-20:00: Banishers killed 5-41x the metal they lost, Brutes 0.9-1.3x; the T2 lab ran at 11-22% of its 1,600-1,900 build power 9:00-12:00
-- and made ~1 a minute of the ~4 it could): the lab building one of these and the nanos on it are HIGH always, budget or not.
local UQ = VFS.Include("LuaUI/Widgets/bar_framework/unit_query.lua")
local owed = { high = {}, on = false, s = 0, f = 0 }
local function Armed(uid)
    local d = uid and UnitDefs[Spring.GetUnitDefID(uid) or -1]
    return d and not d.isBuilder and (d.speed or 0) > 0 and #(d.weapons or {}) > 0
end

local high = {}           -- [uid] = the frame it was last wanted: what we set HIGH
local switches = 0

-- needs = needs.lua's List(); SS = slot_spine (NanoIDs)
function M.Step(frame, needs, SS)
    local C = M.CFG
    local cands = {}
    for _, n in pairs(needs) do
        if n.deadline and n.labs and (n.short or 0) > 0 then
            for lid in pairs(n.labs) do cands[#cands + 1] = { uid = lid, dl = n.deadline } end
        end
    end
    table.sort(cands, function(a, b) if a.dl ~= b.dl then return a.dl < b.dl end; return a.uid < b.uid end)
    local want, nl = {}, 0
    for _, c in ipairs(cands) do
        if nl >= C.URGENT_LABS then break end
        if not want[c.uid] and Spring.GetUnitDefID(c.uid) then
            local _, target = Spring.GetUnitWorkerTask and Spring.GetUnitWorkerTask(c.uid)
            local q = Spring.GetFactoryCommands and Spring.GetFactoryCommands(c.uid, 1)
            if target or (type(q) == "table" and #q > 0) then
                want[c.uid] = true
                nl = nl + 1
            end
        end
    end
    if nl > 0 and SS and SS.NanoIDs then
        local r2 = C.NANO_R * C.NANO_R
        local labs = {}
        for lid in pairs(want) do local x, _, z = Spring.GetUnitPosition(lid); if x then labs[#labs + 1] = { x, z } end end
        for _, nid in ipairs(SS.NanoIDs()) do
            local x, _, z = Spring.GetUnitPosition(nid)
            if x then
                for _, l in ipairs(labs) do
                    if (x - l[1]) ^ 2 + (z - l[2]) ^ 2 <= r2 then want[nid] = true; break end
                end
            end
        end
    end
    for uid in pairs(want) do
        if not high[uid] then BPR.SetHigh(uid, frame); switches = switches + 1 end
        high[uid] = frame
    end
    for uid, f in pairs(high) do
        if not want[uid] and (frame - f >= C.HOLD_S * 30 or not Spring.GetUnitDefID(uid)) then
            high[uid] = nil
            if Spring.GetUnitDefID(uid) then BPR.SetLow(uid) end
        end
    end
    BPR.Tick(frame)
    return nl
end

function M.Owed(frame, O)
    if frame - owed.f < 30 then return end
    local dt = (frame - owed.f) / 30
    owed.f = frame
    local mb = WG and WG.MetalBot
    local s = mb and mb.armyOwedS or 0
    if O.AFTER and not owed.open then
        local ad = UnitDefNames[O.AFTER]
        for _, u in ipairs(ad and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), { ad.id }) or {}) do if not Spring.GetUnitIsBeingBuilt(u) then owed.open = true end end
        if not owed.open then return end
    end
    local on = s >= (owed.on and (O.OFF or 3) or (O.ON or 10))
    if on ~= owed.on then
        owed.on = on
        if frame - (owed.sayF or -1e9) >= 600 then
            owed.sayF = frame
            Spring.Echo(string.format("[OWED] %d:%02d army labs %s: %.0f s of army budget unspent (%.0f s HIGH so far)", math.floor(frame / 1800), math.floor(frame / 30) % 60, on and "HIGH" or "back to LOW", s, owed.s))
        end
    end
    if on then owed.s = owed.s + dt end
    if on or O.FIRST then
        for _, uid in ipairs(UQ.snapshot(Spring.GetMyTeamID()).ids) do
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            local what = d and d.isBuilder and (d.speed or 0) == 0 and Spring.GetUnitIsBuilding(uid) or nil
            local wd = what and UnitDefs[Spring.GetUnitDefID(what) or -1]
            if wd and (O.FIRST and O.FIRST[wd.name] or on and Armed(what)) then
                if not owed.high[uid] or frame - owed.high[uid].sent >= 300 then
                    owed.high[uid] = { sent = frame }              -- (sent again every 10 s: other owners set theirs back to LOW)
                    if d.isFactory or not (WG.PrioHome and WG.PrioHome[uid]) then BPR.SetHigh(uid, frame) end
                end
                owed.high[uid].f = frame
            end
        end
    end
    for uid, h in pairs(owed.high) do
        if frame - (h.f or 0) >= (O.HOLD_S or 5) * 30 then
            owed.high[uid] = nil
            if Spring.GetUnitDefID(uid) and not high[uid] then BPR.SetLow(uid) end
        end
    end
end

function M.Count() local c = 0; for _ in pairs(high) do c = c + 1 end; return c, switches end

return M
