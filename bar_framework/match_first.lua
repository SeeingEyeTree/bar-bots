-- bar_framework/match_first.lua -- match the enemy army we have scouted, before the T2 lab (macro_runtime option MATCH_FIRST, false = off).
-- (user 2026-12-23, game blitz1: "At 5:50 it is clear the enemy units are coming ... and a t2 lab gets placed when we have no army value ... You see many enemy units not
--  matched you need to make whatever you can to match them ... Just build a t1 lab where the t2 one goes until 5k has been spent on army then you can do the fast t2".
--  There: 14 Blitz seen by 5:00, 36 by 6:00; our one lab made 4 cons, then one Incisor per 10 s, ~12 m/s of 130 m/s income)
--   * MATCH: the ground army known (enemy_model cls.army) worth MIN and more than ON x our living ground army (scouts, aircraft and cons do not count): the T1 vehicle labs make
--     (LABS; the T2 lab's own army units get the nanos too)
--     UNIT (from BIG_INC metal income on: BIG) ahead of all else until ours is OFF x theirs; all nanos in reach guard them, labs and nanos at HIGH builder priority.
--     No new line con meanwhile once CONS of them are out (macro_runtime asks M.PauseCons).
--   * SPENT: until SPENT metal went into ground army, AHEAD units of it are kept on order in the same labs, without the nanos' help.
--   * mb.matchFirst = { on, foe, ours, spent, ready }: ready = SPENT reached and not outmatched (or past UNTIL); line_transition/t2_direct.lua AFTER_ARMY waits for it.
--   * MIX { UNITS = { { "corgator", 5 }, { "corfav", 2 } }, SHARE = 0.4, T2 = "coravp", THEN = "corraid", SHARE_THEN = 0.3 } (user 2026-12-23: "just making gators after the
--     first 4 scouts.  5 gators 2 scouts until we drop t2 lab at 7k spent into army ... keep the fighting on the enemy side to keep them busy.  Once the t2 lab is up the t1 labs
--     make brutes.  So it is brute and banisher"): once the opening pack is out the T1 vehicle labs make UNITS in that ratio, from the time a T2 lab stands THEN; the nanos in reach
--     help while less than SHARE (SHARE_THEN) of the metal made since the pack went into ground army.  ready = SPENT reached, outmatched or not.
--     FILL (nil = off; 2026-12-24, #243, game ln15m: outmatched from 6:20, AHEAD + 1 = 3 on order over three labs, each idle between two units, 23% of the metal in army of the 40% allowed): this many
--     on order per vehicle lab while outmatched and under SHARE, before the T2 lab.
--   * SLOW { STEP = 440, PAUSE_S = 30, K = 0.4, CONS = 2, CON = "corcv" } (user 2026-12-24: "If you see pounders or any other slow unit or investment in static that mean you can cut unit
--     production for a tiny bit ~30 seconds and focus on getting cons for eco"): while our side is covered and nothing fast is coming, their slow units do not count for MATCH, and each STEP more
--     metal of slow units + ground towers known (at least K of their army + towers) = PAUSE_S without army orders and with CONS more cons.  Ends at once when a threat is not covered.  Until the T2 lab.
--   * GREED { S = 40, REST_S = 20, CONS = 2, CON = "corcv", UNTIL = 14:00, CREDIT = 0.4, SHARE = 0.1 } (user 2026-12-24: "a little bit more greed with the map control"): while map_control.lua says
--     mb.mapControl.greed (nothing of theirs near us, our army on their side, units not paying now): S seconds without army orders and with CONS more cons, REST_S of army, and so on; ends at once
--     with the control.  CREDIT of the metal of those seconds counts for SPENT (the T2 lab does not come later for it).  mb.greedNow: macro_runtime's army share is SHARE at most meanwhile.
--   * SEE { UNIT = "corfav", N = 10, K = 1.2, FROM = 0, UNTIL = 12:00 } in MIX (nil = off; #333, user 2026-12-26: "lets just scout everything and only make gators at least early if we see we need them"): until the T2
--     lab, no tanks while our ground army is worth K x theirs known or more; UNIT kept at N alive all that time.
-- [MF] rows.
local M = {}
M.DEFAULTS = { UNIT = "corgator", BIG = "corraid", BIG_INC = 180, LABS = { "corvp", "coravp" }, MIN = 400, ON = 1.1, OFF = 1.2, PAUSE_S = nil, SPENT = 5000, FROM = 4 * 60 * 30, UNTIL = 10 * 60 * 30,
               AHEAD = 2, CONS = 6, MIN_COST = 60, LOG_S = 30, MIX = false, SLOW = false, GREED = false }
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")
local S = { alive = {}, spent = 0, built = {}, made = 0, high = {}, nanos = {}, on = false, logF = -1e9 }

local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function Log(f, fmt, ...) Spring.Echo("[MF] " .. Clock(f) .. " " .. string.format(fmt, ...)) end

local armyCost = {}
local function ArmyCost(C, defID)
    local c = armyCost[defID]
    if c == nil then
        local d = UnitDefs[defID]
        c = d and (d.speed or 0) > 0 and not d.canFly and (d.buildSpeed or 0) == 0 and d.weapons and #d.weapons > 0 and (d.metalCost or 0) >= C.MIN_COST and d.metalCost or false
        armyCost[defID] = c
    end
    return c
end

function M.Finished(CFG, unitID, defID)
    if not CFG then return end
    S.built[defID] = (S.built[defID] or 0) + 1
    local c = ArmyCost(S.C or M.DEFAULTS, defID)
    if c then S.alive[unitID] = c; S.spent = S.spent + c end
end

-- PAUSE_S (nil = as long as it lasts; 2026-12-24, games air2, ln2, ln2n: outmatched on and off from 5:40 to 8:15, the line stood at 6 builders the whole time and had 200-300 m/s at 10:00;
-- es1n and sw1, never paused, 20 builders at 8:00 and 430-470; user: "you can cut eco for at most a minute"): the pauses of one game together last at most this many seconds
function M.PauseCons(nCons)
    if not (S.on and S.C ~= nil and (nCons or 0) >= S.C.CONS) then return false end
    local P = S.C.PAUSE_S
    if not P then return true end
    if (S.paused or 0) >= P * 30 then return false end
    local f = Spring.GetGameFrame()
    S.paused = (S.paused or 0) + math.min(90, math.max(0, f - (S.pauseF or f)))
    S.pauseF = f
    if S.paused >= P * 30 then Log(f, "the pause for new cons is used up (%d s): cons go on, outmatched or not", P) end
    return true
end

-- MIX: what the T1 labs make now.  Returns whether the nanos help
local function MixTick(C, frame, D, LO)
    local X = C.MIX
    if not D.packDone then return false end
    if not S.mix0 then
        S.mix0, S.spent0 = {}, S.spent
        for d, n in pairs(S.built) do S.mix0[d] = n end
        Log(frame, "the opening pack is out: the mix starts (%.0f in army)", S.spent)
    end
    S.made = S.made + (D.income or 0)
    if not S.t2 then
        local d = UnitDefNames[X.T2 or "coravp"]
        for _, l in ipairs(d and Spring.GetTeamUnitsByDefs(D.teamID, { d.id }) or {}) do
            if not Spring.GetUnitIsBeingBuilt(l) then S.t2 = l; Log(frame, "the %s stands: %s from the T1 labs (%.0f in army)", d.name, X.THEN or "corraid", S.spent); break end
        end
    end
    local mbx = D.WG.MetalBot
    mbx.mixThen = S.t2 and true or nil
    local list = S.t2 and { { X.THEN or "corraid", 1 } } or X.UNITS
    -- SEE: eyes first, tanks when we know of theirs
    local E = X.SEE
    if E and not S.t2 and frame <= (E.UNTIL or 12 * 60 * 30) then
        local sd = UnitDefNames[E.UNIT or "corfav"]
        local short = sd and (E.N or 10) - #(Spring.GetTeamUnitsByDefs(D.teamID, sd.id) or {}) or 0
        if short > 0 then LO.Request("see", { picks = { sd.name }, n = math.min(short, 2), tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false }) else LO.Drop("see") end
        local enough = S.oursNow >= (E.K or 1.2) * S.foeNow
        if enough ~= S.seeHold then
            S.seeHold = enough
            Log(frame, "tanks %s: ours %.0f, theirs %.0f known", enough and "HELD (none needed)" or "ordered", S.oursNow, S.foeNow)
        end
        if enough then for _, k in ipairs({ "match", "mixvs", "mix2", "mix3", "mix4" }) do LO.Drop(k) end S.push = false; return false end
    elseif E then LO.Drop("see") end
    local lead = UnitDefNames[list[1][1]]
    -- SHARE_HOLD (nil = off; user 2026-12-24: "have the cap keep army spending at 25% till full t1"; game lu7m: 40-46% all the same): these orders are outside the labs' budget, so once the T2 lab
    -- stands they stop while the ground army has had more than its part of the metal.  Outmatched they go on for SHARE_HOLD seconds in all, as an eco cut may
    if X.SHARE_HOLD and S.t2 then
        local over = S.spent - S.spent0 > (S.fullF and X.SHARE_FULL or X.SHARE_THEN or 0.3) * S.made + (S.over and 0 or 240)
        if over and S.on then S.overS = (S.overS or 0) + 1 elseif not over then S.overS = math.max(0, (S.overS or 0) - 1 / 3) end
        local hold = over and not (S.on and S.overS <= X.SHARE_HOLD)
        if hold ~= (S.over or false) then
            S.over = hold
            Log(frame, "T1 army orders %s: %.0f of %.0f metal made went into army (%.0f%%)", hold and "HELD" or "go on", S.spent - S.spent0, S.made, 100 * (S.spent - S.spent0) / math.max(1, S.made))
        end
        if hold then for _, k in ipairs({ "match", "mixvs", "mix2", "mix3", "mix4" }) do LO.Drop(k) end S.push = false; return false end
    end
    local n1 = lead and (S.built[lead.id] or 0) - (S.mix0[lead.id] or 0) or 0
    local nOrd = S.t2 and C.AHEAD or C.AHEAD + 1
    if X.FILL and S.on and not S.t2 and S.spent - S.spent0 < (X.SHARE or 0.4) * S.made then
        local vd, k = UnitDefNames[C.LABS[1]], 0
        for _, l in ipairs(vd and Spring.GetTeamUnitsByDefs(D.teamID, { vd.id }) or {}) do if not Spring.GetUnitIsBeingBuilt(l) then k = k + 1 end end
        nOrd = math.max(nOrd, X.FILL * k)
        S.fillS = (S.fillS or 0) + 1
        if frame - (S.fillF or -1e9) >= 1800 then S.fillF = frame; Log(frame, "FILL: %d on order for %d vehicle labs (%.0f of %.0f allowed in army; %d s so far)", nOrd, k, S.spent - S.spent0, (X.SHARE or 0.4) * S.made, S.fillS) end
    end
    if lead then LO.Request("match", { picks = { lead.name }, n = nOrd, tier = S.t2 and "high" or "urgent", held_ok = true, over_cons = true, budget = false, require = false }) end
    -- MIX.VS = { [their unit] = our unit } (user 2026-12-23: never Gators into Pounders, "use brutes range and speed advantage"): one more of ours than they are known to have (VS_MAX)

    if X.VS and not S.t2 then
        local em, n, ours = mbx.enemyModel, 0, nil
        for _, e in ipairs(em and em.mix or {}) do if X.VS[e.name] then n, ours = n + e.n, X.VS[e.name] end end
        local vd = ours and UnitDefNames[ours]
        local have = vd and #(Spring.GetTeamUnitsByDefs(D.teamID, vd.id) or {}) or 0
        local short = n > 0 and math.min(X.VS_MAX or 8, n + 1) - have or 0

        if short > 0 then
            LO.Drop("match")                                           -- (in the Gators' place, not on top of them: game spt1, 40% of the metal into army at 6:00)
            LO.Request("mixvs", { picks = { vd.name }, n = math.min(short, 2), tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false })
            if frame - (S.vsF or -1e9) >= 900 then S.vsF = frame; Log(frame, "%d known that Gators cannot fight: %d %s wanted, %d there", n, short + have, vd.name, have) end
        else LO.Drop("mixvs") end
    else LO.Drop("mixvs") end
    for i = 2, #X.UNITS do
        local ud = UnitDefNames[X.UNITS[i][1]]
        -- (whole rounds: 2 scouts are owed once 5 gators are out)
        local owed = ud and not S.t2 and math.floor(n1 / list[1][2]) * X.UNITS[i][2] - ((S.built[ud.id] or 0) - (S.mix0[ud.id] or 0)) or 0
        if owed > 0 then LO.Request("mix" .. i, { picks = { ud.name }, n = math.min(owed, 2), tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false })
        else LO.Drop("mix" .. i) end
    end
    local want = (mbx.t1Full and X.SHARE_FULL or S.t2 and (X.SHARE_THEN or 0.3) or X.SHARE or 0.4) * S.made
    -- (the T2 lab is due: the nanos build it, not more army -- while the metal is spent.  Game pnd1: due 7:54, Blitz in the base at 8:39, stood 9:59 with 9.5k banked)
    if S.spent >= C.SPENT and not S.t2 then
        local bank, inc = Spring.GetTeamResources(D.teamID, "metal") or 0, math.max(1, D.income or 0)
        S.push = bank > (S.push and 2 or 4) * inc
        return S.push
    end
    if S.push then S.push = S.spent - S.spent0 < want + 240 else S.push = S.spent - S.spent0 < want end
    return S.push
end

-- SLOW: -> the army of theirs that counts, whether our orders pause now
local function SlowTick(C, frame, em, mb, foe, ours, LO)
    local X, def = C.SLOW, mb.defence
    local safe = def and frame - (def.frame or -1e9) <= 150 and def.covered and not def.incomingShort
    local slow, towers = em and em.slow or 0, em and em.cls and em.cls.def or 0
    local fast = safe and math.max(0, foe - slow) or foe
    local inv = slow + towers
    if S.pauseTill and (frame >= S.pauseTill or not safe) then
        Log(frame, "army orders again after %.0f s%s", (frame - S.pauseF) / 30, safe and "" or ": a threat is not covered")
        S.pauseTill = nil; LO.Drop("slowcon")
    end
    if not S.pauseTill and safe and not S.t2 and frame >= C.FROM and ours >= fast and inv - (S.slowSeen or 0) >= (X.STEP or 440) and inv >= (X.K or 0.4) * (foe + towers) then
        S.slowSeen, S.pauseF, S.pauseTill, S.pauses = inv, frame, frame + (X.PAUSE_S or 30) * 30, (S.pauses or 0) + 1
        local cd = UnitDefNames[X.CON or "corcv"]
        S.pauseCon = cd and (S.built[cd.id] or 0) or 0
        Log(frame, "PAUSE %d of the army orders for %d s: %.0f of theirs is slow, %.0f towers, %.0f fast (ours %.0f)", S.pauses, X.PAUSE_S or 30, slow, towers, fast, ours)
    end
    if S.pauseTill then
        for _, k in ipairs({ "match", "mixvs", "mix2", "mix3", "mix4" }) do LO.Drop(k) end
        local cd = UnitDefNames[X.CON or "corcv"]
        local n = cd and (X.CONS or 2) - ((S.built[cd.id] or 0) - S.pauseCon) or 0
        if n > 0 then LO.Request("slowcon", { picks = { cd.name }, n = 1, tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false }) else LO.Drop("slowcon") end
    end
    return fast, S.pauseTill ~= nil
end

-- GREED: -> our orders pause now
local function GreedTick(C, frame, mb, LO, income)
    local X, mc = C.GREED, mb.mapControl
    local ok = mc and frame - mc.f <= 90 and frame <= (X.UNTIL or 14 * 60 * 30)
    if S.greedTill and (frame >= S.greedTill or not (ok and mc.control)) then
        Log(frame, "GREED ends after %.0f s%s", (frame - S.greedF) / 30, ok and mc.control and "" or ": " .. tostring(mc and mc.why or "no word"))
        S.greedTill, S.greedRest = nil, frame + (X.REST_S or 20) * 30
        LO.Drop("greedcon")
    end
    local cd = UnitDefNames[X.CON or "corcv"]
    if not S.greedTill and ok and mc.greed and frame >= (S.greedRest or 0) then
        S.greedF, S.greedTill, S.greeds = frame, frame + (X.S or 40) * 30, (S.greeds or 0) + 1
        S.greedCon = cd and (S.built[cd.id] or 0) or 0
        Log(frame, "GREED %d: no army orders for %d s, %d more cons (income %.0f, ours %.0f; last minute killed %.0f lost %.0f)", S.greeds, X.S or 40, X.CONS or 2, income, mc.ours, mc.killed, mc.lost)
    end
    mb.greedNow = S.greedTill and (X.SHARE or 0.1) or nil
    if not S.greedTill then return false end
    S.credit = (S.credit or 0) + (X.CREDIT or 0.4) * income
    for _, k in ipairs({ "match", "mixvs", "mix2", "mix3", "mix4" }) do LO.Drop(k) end
    local n = cd and (X.CONS or 2) - ((S.built[cd.id] or 0) - S.greedCon) or 0
    if n > 0 then LO.Request("greedcon", { picks = { cd.name }, n = 1, tier = "urgent", held_ok = true, over_cons = true, budget = false, require = false }) else LO.Drop("greedcon") end
    return true
end

local function Release(NANO)
    for n in pairs(S.nanos) do NANO.Release(n) end
    for id in pairs(S.high) do if Spring.GetUnitDefID(id) then BPR.SetLow(id) end end
    S.nanos, S.high = {}, {}
end

function M.High(uid) return S.high[uid] == true end        -- (band_high.lua: it has it HIGH for the army)

-- D = { WG, BP, teamID, income }, once a second
function M.Tick(CFG, frame, D)
    if not S.C then
        S.C = {}
        for k, v in pairs(M.DEFAULTS) do S.C[k] = v end
        for k, v in pairs(type(CFG) == "table" and CFG or {}) do S.C[k] = v end
    end
    local C = S.C
    BPR.Tick(frame)
    if frame % 30 ~= 0 then return end
    local mb, LO, NANO = D.WG and D.WG.MetalBot, D.WG and D.WG.LabOrders, D.BP.NANO
    if not mb then return end
    local ours = 0
    for u, c in pairs(S.alive) do
        if Spring.GetUnitDefID(u) and not Spring.GetUnitIsDead(u) then ours = ours + c else S.alive[u] = nil end
    end
    local em = mb.enemyModel
    local foe = em and em.cls and em.cls.army or 0
    S.oursNow, S.foeNow = ours, foe
    local pause
    if C.SLOW and LO then foe, pause = SlowTick(C, frame, em, mb, foe, ours, LO) end
    if C.GREED and LO and not pause then pause = GreedTick(C, frame, mb, LO, D.income or 0) end
    local was = S.on
    if S.on then S.on = foe >= C.MIN and ours < C.OFF * foe else S.on = foe >= C.MIN and foe > C.ON * ours end
    local late = frame >= C.UNTIL                       -- (the T2 lab waits no longer; matching goes on: game match1, off at 10:00, ours 13k -> 18k by 14:00, theirs 9k -> 34k at half our income)
    local ready = late or S.spent + (S.credit or 0) >= C.SPENT and (C.MIX or not S.on)
    mb.matchFirst = { on = S.on, foe = foe, ours = ours, spent = S.spent, ready = ready }
    if S.on ~= was or frame - S.logF >= C.LOG_S * 30 and (S.on or S.spent < C.SPENT and frame >= C.FROM and not late) then
        S.logF = frame
        Log(frame, "%s: ours %.0f, theirs %.0f known, %.0f of %.0f spent, income %.0f", S.on and "MATCH" or "not outmatched", ours, foe, S.spent, C.SPENT, D.income or 0)
    end
    local ud = UnitDefNames[(D.income or 0) >= C.BIG_INC and C.BIG or C.UNIT]
    local push = S.on
    if pause then
        S.made = (S.made or 0) + (D.income or 0)
        push, was, S.pushWas = false, S.pushWas, false
    elseif C.MIX and LO then
        push = MixTick(C, frame, D, LO) or S.on
        was, S.pushWas = S.pushWas, push
    elseif LO and ud then
        local n = S.on and math.ceil((C.OFF * foe - ours) / ud.metalCost) or S.spent < C.SPENT and frame >= C.FROM and not late and C.AHEAD or 0
        if n > 0 then LO.Request("match", { picks = { ud.name }, n = n, tier = S.on and "urgent" or "high", held_ok = true, over_cons = true, budget = false, require = false })
        else LO.Drop("match") end
    end
    -- MIX.T2_ARMY (game plan1: one T2 lab with 11-14 nanos made a Banisher per 25 s, 10 by 14:00, while T1 labs, fusions and a silo took the metal): the T2 vehicle labs'
    -- army units have the nanos in reach and HIGH priority all the time, the T1 labs only while under the share
    -- { SHARE, E_MIN, BANK_S }: only while the army had less than SHARE of the metal made, and not while energy is the limit = under E_MIN of its storage with
    -- BANK_S seconds of income of metal unspent (low energy alone says nothing: it is always near empty) (games plan2 / plan2n: always on = income flat
    -- at 340-400 from 10:00 to 14:00, energy near empty with 5k metal banked: a Banisher takes 23k energy, and the nanos no longer built any)
    local t2Army = C.MIX and S.t2 and C.MIX.T2_ARMY
    if S.greedTill then t2Army = nil; if S.t2On then Release(NANO); S.t2On = false end end
    if type(t2Army) == "table" then
        local e, cap = Spring.GetTeamResources(D.teamID, "energy")
        -- SHARE_FULL (nil = off; user 2026-12-24): the T1 economy is built (mb.t1Full): this share, counted from that moment on
        if mb.t1Full and t2Army.SHARE_FULL and not S.fullF then S.fullF, S.made, S.spent0 = frame, 0, S.spent; Log(frame, "T1 eco full: the army's part is %.0f%% from here", 100 * t2Army.SHARE_FULL) end
        local owed = (S.fullF and t2Army.SHARE_FULL or t2Army.SHARE or 0.35) * (S.made or 0) - (S.spent - (S.spent0 or 0))
        local dry = (e or 0) < (t2Army.E_MIN or 0.15) * (cap or 0) and (Spring.GetTeamResources(D.teamID, "metal") or 0) > (t2Army.BANK_S or 5) * (D.income or 0)
        if dry then S.dryAt = frame end
        t2Army = owed > (S.t2On and -500 or 500) and not (S.dryAt and frame - S.dryAt < 300)       -- (10 s without it after the last dry second)
        if S.t2On and not t2Army and not push then Release(NANO) end
        if t2Army ~= (S.t2On or false) then Log(frame, "T2 army first: %s (owed %.0f metal, energy %.0f of %.0f)", t2Army and "on" or "off", owed, e or 0, cap or 0) end
        S.t2On = t2Army
        if frame - (S.t2Log or -9999) >= 1800 then S.t2Log = frame; Log(frame, "T2 army: %.0f in army since the pack of %.0f metal made (%.0f%%), %s%s", S.spent - (S.spent0 or 0), S.made, 100 * (S.spent - (S.spent0 or 0)) / math.max(1, S.made), t2Army and "first" or "not first", S.dryAt and frame - S.dryAt < 300 and ", energy short" or "") end
    end
    if not push then
        if was then Release(NANO) end
        if not t2Army then return end
    end
    for _, name in ipairs(push and C.LABS or { C.MIX.T2 or "coravp" }) do
        local ld = UnitDefNames[name]
        for _, lab in ipairs(ld and Spring.GetTeamUnitsByDefs(D.teamID, { ld.id }) or {}) do
            local cur = not Spring.GetUnitIsBeingBuilt(lab) and Spring.GetUnitIsBuilding(lab)
            if cur and ArmyCost(C, Spring.GetUnitDefID(cur) or -1) then
                if not S.high[lab] then S.high[lab] = true; BPR.SetHigh(lab, frame) end
                local x, _, z = Spring.GetUnitPosition(lab)
                for _, n in ipairs(D.BP.NanosInRange(x, z) or {}) do
                    if NANO.Guard(NANO.PRIO.ARMY, n, lab) then
                        S.nanos[n] = true
                        if not S.high[n] then S.high[n] = true; BPR.SetHigh(n, frame) end
                    end
                end
            end
        end
    end
end

return M
