-- bar_framework/spine_first_labs.lua -- which lab the spine MUST place first, before the comp decides (slot_spine).  Two rules, one at a time:
--   FIRST_LABS (GRID option, package A 2026-11-29; user: "the first two spine labs are vehicle labs"): a list of lab names, e.g.
--     { "corvp", "corvp" }.  Until that many labs stand (or are building) in the spine's OWN slots (the adopted line labs do not count) the
--     next name on the list is the only lab the spine places, one at a time; then Done() is true (lab_orders.FirstLabsReady, the air lab wait).
--   FIRST_VP (spine option, older): until FIRST_VP labs stand or are being placed (adopted ones too, and the expected vehicle plant), before
--     EARLY_CONS_UNTIL, the missing ones are FIRST_VP_NAME.  Not used while FIRST_LABS is set.
-- Either way the forced lab waits for FIRST_LAB_NANOS standing spine nanos.  While FIRST_LABS forces (S.firstLabsForcing), slot_spine also
-- lets a lab take the block's con, prefers the slot with the most nanos in reach (PreferSlots) and opens the next block once every T1 slot
-- has its lab started (NoFreeT1Slot).
-- State lives in slot_spine's S: firstLabsOwn, firstLabsDone, firstLabsForcing, firstLabsLogF, firstVpLogF.

local M = {}

local function Dist2(ax, az, bx, bz) return (ax - bx) ^ 2 + (az - bz) ^ 2 end

-- LOST_FRAMES (slot_spine GRID): the forced lab does not hold the others for ever -- LF.GIVE_UP_S after its job started, or LF.LOST dead lab
-- frames, and the plan's labs go up beside it (the job itself goes on)
function M.GiveUp(S, LF, FL, Log)
    if not LF or S.firstLabsDone or type(FL) ~= "table" or #FL == 0 then return end
    if not S.firstLabsStartF then
        for _, sl in ipairs(S.slots) do if sl.state == "build" and not sl.off then S.firstLabsStartF = S.frame; break end end
        if not S.firstLabsStartF then return end
    end
    local t, lost = (S.frame - S.firstLabsStartF) / 30, S.lostFrames or 0
    if t >= (LF.GIVE_UP_S or 90) or lost >= (LF.LOST or 2) then
        S.firstLabsDone, S.firstLabsOwn = S.frame, #FL
        Log("first labs: given up after %ds, %d lab frames lost; the plan's labs go up now", t, lost)
    end
end

-- the lab forced this tick: name, how many of it the plan needs (what stands + building + the missing), list (true: FIRST_LABS); nil when none
function M.Forced(S, K, FL, have, building, Alive, Log)
    if type(FL) == "table" and #FL > 0 then
        -- the spine's OWN slot labs (building or standing) in the order they were started; the adopted line labs do not count
        -- (counted when they STAND: a placed second plant let the required air lab in, which then stood first)
        local own = 0
        for _, slot in ipairs(S.slots) do
            if (slot.state == "lab" or slot.state == "clear") and slot.labName and not slot.off then own = own + 1 end
        end
        S.firstLabsOwn = math.max(S.firstLabsOwn or 0, own)        -- (never counts back down: a lab lost later is the plan's business)
        local k = S.firstLabsOwn
        if k < #FL and UnitDefNames[FL[k + 1]] then
            local name = FL[k + 1]
            return name, (have[name] or 0) + (building[name] or 0) + 1, true
        elseif k >= #FL and not S.firstLabsDone then
            S.firstLabsDone = S.frame
            Log("first labs: all %d stand (%s)", #FL, table.concat(FL, ", "))
        end
        return nil
    end
    if (K.FIRST_VP or 0) > 0 and S.frame < K.EARLY_CONS_UNTIL then
        -- labs that physically stand or are being placed (Standing() also counts the expected vehicle plant until EXPECT_UNTIL, even after it
        -- stands, which would count it twice); the expected plant counts only while no vehicle plant has been adopted yet
        local vp = K.FIRST_VP_NAME
        local total, haveVp = 0, 0
        for uid, L in pairs(S.labs) do
            if Alive(uid) and not L.leaving then
                total = total + 1
                if L.name == vp then haveVp = haveVp + 1 end
            end
        end
        for _, slot in ipairs(S.slots) do
            if slot.state == "build" then
                total = total + 1
                if slot.labName == vp then haveVp = haveVp + 1 end
            end
        end
        if haveVp == 0 and (S.expect[vp] or 0) > 0 then total = total + 1; haveVp = 1 end
        if total < K.FIRST_VP and UnitDefNames[vp] then
            return vp, (have[vp] or 0) + (building[vp] or 0) + (K.FIRST_VP - total), false
        end
    end
    return nil
end

-- FIRST_LABS: one first lab at a time (the one con and the bank go to it; four plants started together took 30-60 s each): a lab is in build
function M.OneInBuild(S)
    for _, sl in ipairs(S.slots) do if sl.state == "build" and not sl.off then return true end end
    return false
end

-- the forced lab waits until FIRST_LAB_NANOS spine nanos stand (nanos before the lab); false while it waits
function M.NanosReady(S, K, Alive, Log)
    local built = 0
    for uid in pairs(S.nanos) do if Alive(uid) and not Spring.GetUnitIsBeingBuilt(uid) then built = built + 1 end end
    if built < (K.FIRST_LAB_NANOS or 0) then
        if S.frame - (S.firstVpLogF or -1e9) >= 900 then
            S.firstVpLogF = S.frame
            Log("first vehicle plant waits for nanos: %d of %d stand", built, K.FIRST_LAB_NANOS)
        end
        return false
    end
    return true
end

-- FIRST_LABS: what the next first lab waits for, every 15 s while one is missing (so "waits forever" shows)
function M.LogWait(S, FL, name, Alive, Log)
    if S.frame - (S.firstLabsLogF or -1e9) < 450 then return end
    S.firstLabsLogF = S.frame
    local what = nil
    for _, slot in ipairs(S.slots) do
        if slot.state == "build" and slot.labName == name and not slot.off then
            local nb = 0
            for _, b in ipairs((slot.ses and slot.ses.state.builders) or {}) do if Alive(b) then nb = nb + 1 end end
            what = string.format("building in slot %d, %d con(s) on it", slot.id, nb)
        end
    end
    if not what then
        local built = 0
        for uid in pairs(S.nanos) do if Alive(uid) and not Spring.GetUnitIsBeingBuilt(uid) then built = built + 1 end end
        local free = 0
        for _, sl in ipairs(S.slots) do if sl.state == "free" and not sl.off then free = free + 1 end end
        local cons = 0
        for uid in pairs(S.cons) do if Alive(uid) then cons = cons + 1 end end
        what = string.format("waits: %d spine nanos stand, %d free slots, %d spine cons", built, free, cons)
    end
    Log("first labs: %d of %d stand; next %s %s", S.firstLabsOwn or 0, #FL, name, what)
end

-- a first lab goes in the block with the most standing spine nanos in reach (a slot in a bare block was skipped after 23 s): biases the
-- candidates' sort key e.d (list = { { s = slot, d = distance key }, ... })
function M.PreferSlots(S, list, reach, Alive)
    local R2 = reach ^ 2
    for _, e in ipairs(list) do
        local n = 0
        for uid in pairs(S.nanos) do
            if Alive(uid) and not Spring.GetUnitIsBeingBuilt(uid) then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x and Dist2(x, z, e.s.wx, e.s.wz) <= R2 then n = n + 1 end
            end
        end
        e.d = e.d - n * 1e12
    end
end

-- every main T1 slot has its lab started (the next block may open)
function M.NoFreeT1Slot(S)
    for _, sl in ipairs(S.slots) do if sl.kind == "t1" and not sl.off and sl.state == "free" then return false end end
    return true
end

-- the first labs stand (or FIRST_LABS is off)
function M.Done(S, G)
    if not (G and type(G.FIRST_LABS) == "table" and #G.FIRST_LABS > 0) then return true end
    return S ~= nil and S.firstLabsDone ~= nil
end

return M
