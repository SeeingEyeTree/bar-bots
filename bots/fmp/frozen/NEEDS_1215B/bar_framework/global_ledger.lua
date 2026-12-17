-- bar_framework/global_ledger.lua   (2026-12-13, user: "Add a global ledger and make sure no nanos are paused while metal and e are floating")
-- THE GLOBAL LEDGER: one place, read once a second, that says what the whole economy is doing -- and the one rule that follows from it.
--
-- Before this, every system kept its own idea of "floating" (the spine's FREE_ON 50% of both storages, the grid's 20% / 5 s of metal, the
-- macro's CheckFloat, the nano columns' share parking that never looked at the banks at all), and no system could see the build power of
-- the others.  eco_sim (CORE_v5_NEEDS, 2026-12-13): with both banks at 100% from 19:00, 9-19% of the nanos' time was spent PAUSED and
-- 64-87% idle -- the nano columns parked to the army share and nobody un-parked them.
--
-- What it keeps (WG.GlobalLedger, refreshed every CFG.EVERY frames):
--   L.m / L.e        { bank, storage, frac, income, pull, expense }           (this team's Spring.GetTeamResources)
--   L.mFloat / L.eFloat / L.both                                              floating, with hysteresis (CFG.*_ON / *_OFF)
--   L.cap            { count, max, frac, left }                               the unit cap
--   L.nanos          { total, building, idle, paused, park, guard, assist, reclaim, free }   every static builder of ours
--   L.labs           { total, building, idle }                                every factory of ours (finished)
--   L.acc            per-game totals: float_s, both_s, paused_float_ns (nano-seconds paused while both float), idle_float_ns, cap_full_s
-- The rule (CFG.NO_PAUSE_FLOAT): while both banks float the nano broker pauses nothing (NANO.SetHoldOff) -- a park keeps its claim but the nano
-- stays ON and auto-assists; when the float ends the parks that are still wanted are paused again.  Parks of nanos in an air transport
-- (PRIO.LIFT < 0) are kept.
--
-- USAGE (macro_runtime GLOBAL_LEDGER = {} or a table of CFG overrides):
--   GL.Install(WG, { team = myTeamID, NANO = BP_PLACER.NANO, cfg = { ... } })
--   GL.Tick(frame)                      every macro tick (it throttles itself to CFG.EVERY)
--   GL.Get(WG) -> L | nil               any widget: the last snapshot
--   GL.Floating(WG) -> both, mFloat, eFloat
-- Log rows "[GL]": a status row every CFG.LOG_EVERY, and one row when the double float starts / ends.

local M = {}

M.CFG = {
    EVERY          = 30,     -- frames between snapshots
    M_ON           = 0.50,   -- metal floats once the bank is at least this share of storage ...
    M_ON_S         = 15,     -- ... or this many seconds of income (and at least M_MIN) -- a large storage hides a big bank
    M_MIN          = 1500,
    M_OFF          = 0.30,   -- ... until it is under this share AND under M_OFF_S seconds of income
    M_OFF_S        = 8,
    E_ON           = 0.50,   -- energy floats at this share of storage ...
    E_OFF          = 0.30,   -- ... until under this
    NO_PAUSE_FLOAT = true,   -- while both float the nano broker pauses no nano (parks stay claimed but ON)
    -- FREE_ASSIST (2026-12-15, game t1g_27b: 229 nanos, 96 "free" and 87 idle at 19:00 with 81k metal banked and 31 labs): while METAL floats every
    -- free, idle nano guards the nearest busy lab in its reach (nano_broker PRIO.FLOAT, the weakest claim: any real job takes it); released when
    -- the float ends.  false = off.
    FREE_ASSIST    = false,
    LOG_EVERY      = 1800,
}

local function Clock(f) local s = math.floor((f or 0) / 30); return string.format("%d:%02d", math.floor(s / 60), s % 60) end

local S = nil      -- this widget's instance (the snapshot itself lives on WG so other widgets read it)

local NANO_DEFS, LAB_DEFS
local function Defs()
    if NANO_DEFS then return end
    NANO_DEFS, LAB_DEFS = {}, {}
    for id, d in pairs(UnitDefs) do
        local immobile = d.isImmobile or d.isBuilding or ((d.speed or 0) == 0)
        if d.isFactory then LAB_DEFS[#LAB_DEFS + 1] = id
        elseif d.isBuilder and immobile and (d.buildSpeed or 0) > 0 and not d.canFly then NANO_DEFS[#NANO_DEFS + 1] = id end
    end
end

function M.Install(WG, o)
    o = o or {}
    local K = {}
    for k, v in pairs(M.CFG) do K[k] = v end
    for k, v in pairs(o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CFG] global_ledger: option '" .. tostring(k) .. "' is not in the defaults (typo?)") end
        K[k] = v
    end
    S = { WG = WG, team = o.team or Spring.GetMyTeamID(), NANO = o.NANO, K = K, lastF = -1e9, logF = 0,
          acc = { float_s = 0, both_s = 0, paused_float_ns = 0, idle_float_ns = 0, cap_full_s = 0, waste_m = 0 } }
    if WG then WG.GlobalLedger = { frame = 0, acc = S.acc } end
    if K.NO_PAUSE_FLOAT and S.NANO and S.NANO.SetHoldOff then
        S.NANO.SetHoldOff(function() local L = WG and WG.GlobalLedger; return L ~= nil and L.both == true end)
    end
    return S
end

local function Res(team, kind)
    local ok, cur, stor, pull, inc, exp = pcall(Spring.GetTeamResources, team, kind)
    if not ok then return { bank = 0, storage = 1, frac = 0, income = 0, pull = 0, expense = 0 } end
    cur, stor = cur or 0, math.max(stor or 0, 1)
    return { bank = cur, storage = stor, frac = cur / stor, income = inc or 0, pull = pull or 0, expense = exp or 0 }
end

function M.Tick(frame)
    if not S or frame - S.lastF < S.K.EVERY then return end
    local dt = (S.lastF > 0) and (frame - S.lastF) / 30 or 0
    S.lastF = frame
    local K, WG = S.K, S.WG
    local L = (WG and WG.GlobalLedger) or {}
    local was = L.both
    L.frame = frame
    L.m, L.e = Res(S.team, "metal"), Res(S.team, "energy")
    local m, e = L.m, L.e
    -- floating with hysteresis
    local mOn = m.frac >= K.M_ON or (m.bank >= K.M_MIN and m.bank >= K.M_ON_S * math.max(m.income, 1))
    local mStay = m.frac >= K.M_OFF or (m.bank >= K.M_MIN and m.bank >= K.M_OFF_S * math.max(m.income, 1))
    L.mFloat = (L.mFloat and mStay) or mOn
    L.eFloat = (L.eFloat and e.frac >= K.E_OFF) or e.frac >= K.E_ON
    L.both = L.mFloat and L.eFloat
    -- the unit cap
    local cnt = Spring.GetTeamUnitCount and Spring.GetTeamUnitCount(S.team) or 0
    local mx = Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(S.team) or 0
    L.cap = { count = cnt, max = mx, frac = mx > 0 and cnt / mx or 0, left = mx - cnt }
    -- build power: every static builder (nano) and every factory of ours
    Defs()
    local N = { total = 0, building = 0, idle = 0, paused = 0, park = 0, guard = 0, assist = 0, reclaim = 0, free = 0 }
    local NB = S.NANO
    for _, uid in ipairs(Spring.GetTeamUnitsByDefs(S.team, NANO_DEFS) or {}) do
        local _, _, _, _, bp = Spring.GetUnitHealth(uid)
        if bp == nil or bp >= 1 then
            N.total = N.total + 1
            -- paused = switched off by the nano broker (GetUnitStates().active reads false for every nano turret in BAR, building or not)
            if Spring.GetUnitIsBuilding(uid) ~= nil then N.building = N.building + 1
            elseif NB and NB.IsPaused and NB.IsPaused(uid) then N.paused = N.paused + 1
            else N.idle = N.idle + 1 end
            local a = NB and NB.Assignment and NB.Assignment(uid)
            local mode = a and a.mode or "free"
            if mode == "defend-reclaim" then mode = "reclaim" elseif mode == "defend-repair" then mode = "assist" end
            if mode == "labassist" then N.labrep = (N.labrep or 0) + 1; mode = "guard" end     -- (nano_broker LAB_REPAIR: counted in guard, and apart)
            N[mode] = (N[mode] or 0) + 1
        end
    end
    L.nanos = N
    local B = { total = 0, building = 0, idle = 0 }
    for _, uid in ipairs(Spring.GetTeamUnitsByDefs(S.team, LAB_DEFS) or {}) do
        local _, _, _, _, bp = Spring.GetUnitHealth(uid)
        if bp == nil or bp >= 1 then
            B.total = B.total + 1
            if Spring.GetUnitIsBuilding(uid) ~= nil then B.building = B.building + 1 else B.idle = B.idle + 1 end
        end
    end
    L.labs = B
    -- FREE_ASSIST
    if S.K.FREE_ASSIST and NB and NB.Guard and NB.PRIO and NB.PRIO.FLOAT then
        S.floatAssist = S.floatAssist or {}
        if L.mFloat then
            local labs = {}
            for _, uid in ipairs(Spring.GetTeamUnitsByDefs(S.team, LAB_DEFS) or {}) do
                if Spring.GetUnitIsBuilding(uid) ~= nil then
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x then labs[#labs + 1] = { id = uid, x = x, z = z } end
                end
            end
            local n = 0
            if #labs > 0 then
                for _, nid in ipairs(Spring.GetTeamUnitsByDefs(S.team, NANO_DEFS) or {}) do
                    if not S.floatAssist[nid] and not (NB.Assignment and NB.Assignment(nid)) and Spring.GetUnitIsBuilding(nid) == nil
                       and not (NB.IsPaused and NB.IsPaused(nid)) then
                        local _, _, _, _, bp = Spring.GetUnitHealth(nid)
                        local x, _, z = Spring.GetUnitPosition(nid)
                        if x and (bp == nil or bp >= 1) then
                            local ud = UnitDefs[Spring.GetUnitDefID(nid) or -1]
                            local reach = ((ud and ud.buildDistance) or 400) + 40
                            local best, bd
                            for _, l in ipairs(labs) do
                                local d = (l.x - x) ^ 2 + (l.z - z) ^ 2
                                if d <= reach * reach and (not bd or d < bd) then best, bd = l, d end
                            end
                            if best and NB.Guard(NB.PRIO.FLOAT, nid, best.id) then S.floatAssist[nid] = best.id; n = n + 1 end
                        end
                    end
                end
            end
            if n > 0 and frame - (S.faLogF or -1e9) >= 1800 then
                S.faLogF = frame
                Spring.Echo(string.format("[GL] %s FREE_ASSIST: %d free nanos guard a busy lab in reach (metal floats)", Clock(frame), n))
            end
        elseif next(S.floatAssist) then
            for nid in pairs(S.floatAssist) do
                local a = NB.Assignment and NB.Assignment(nid)
                if a and a.prio == NB.PRIO.FLOAT and NB.Release then NB.Release(nid) end
            end
            S.floatAssist = {}
        end
        for nid in pairs(S.floatAssist) do if not Spring.GetUnitDefID(nid) then S.floatAssist[nid] = nil end end
    end
    -- per-game totals
    local A = S.acc
    if L.mFloat or L.eFloat then A.float_s = A.float_s + dt end
    if L.both then
        A.both_s = A.both_s + dt
        A.paused_float_ns = A.paused_float_ns + dt * N.paused
        A.idle_float_ns = A.idle_float_ns + dt * N.idle
    end
    if L.cap.max > 0 and L.cap.left <= 0 then A.cap_full_s = A.cap_full_s + dt end
    if m.frac >= 0.99 then A.waste_m = A.waste_m + dt * math.max(0, m.income - m.expense) end
    L.acc = A
    if WG then WG.GlobalLedger = L end
    if L.both ~= was and was ~= nil then
        Spring.Echo(string.format("[GL] %s %s: metal %.0f / %.0f (%.0f s of income), energy %.0f / %.0f; nanos %d (%d paused, %d idle); cap %d / %d",
            Clock(frame), L.both and "DOUBLE FLOAT starts -- no nano is paused" or "double float over", m.bank, m.storage,
            m.bank / math.max(m.income, 1), e.bank, e.storage, N.total, N.paused, N.idle, cnt, mx))
    end
    if frame >= S.logF then
        S.logF = frame + K.LOG_EVERY
        Spring.Echo(string.format("[GL] %s m %.0f/%.0f inc %.0f exp %.0f | e %.0f/%.0f inc %.0f exp %.0f | float m%s e%s | cap %d/%d"
            .. " | nanos %d bld %d idle %d paused %d (park %d guard %d [lab-repair %d] assist %d recl %d free %d) | labs %d bld %d idle %d"
            .. " | acc both %.0fs paused-in-float %.0f ns idle-in-float %.0f ns cap-full %.0fs waste %.0f",
            Clock(frame), m.bank, m.storage, m.income, m.expense, e.bank, e.storage, e.income, e.expense,
            L.mFloat and "+" or "-", L.eFloat and "+" or "-", cnt, mx,
            N.total, N.building, N.idle, N.paused, N.park, N.guard, N.labrep or 0, N.assist, N.reclaim, N.free, B.total, B.building, B.idle,
            A.both_s, A.paused_float_ns, A.idle_float_ns, A.cap_full_s, A.waste_m))
    end
end

function M.Get(WG) return WG and WG.GlobalLedger end
function M.Floating(WG)
    local L = WG and WG.GlobalLedger
    if not L then return false, false, false end
    return L.both == true, L.mFloat == true, L.eFloat == true
end

return M
