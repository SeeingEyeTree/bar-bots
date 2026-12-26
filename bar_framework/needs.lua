-- bar_framework/needs.lua -- NEEDS: production by need instead of by stance (2026-11-26).
--
-- User 2026-11-26: "I want to move to a system where you give the spine a need and it tries to use all the systems to meet that need ... Moving to
-- needs base system that captures locality and priority ... You would add on new units by giving them a priority, and category.  The first need is
-- just mass."  A stance was fixed shares of army spend forever; a need says WHAT is missing (a category and a size), how urgent it is (prio), and
-- optionally WHERE and BY WHEN.  The army budget (the share machine's share x income) is spent on the needs by prio; mass takes the rest.
--
-- How it plugs in (nothing else changes): macro_runtime (CFG.NEEDS) builds ONE stance, the doctrine (needs.Doctrine: every category unit with
-- its behaviours, the bot's plan fields, the extras), and hands this module to strategy as its SOURCE (strategy:SetSource).  Strategy then asks
-- this module for the pick (lab_rules' StancePick -> strategy:Pick), the comp the spine plans its labs from (UnitList), and the ledger notes.
-- Every reader of WG.Strategy (plan fields, behaviours, the spine) keeps working.
--
--   Needs built in here:
--     mass      (prio 9)  the raider category: count first, quality as the budget over HORIZON_S allows (needs/mass.lua)
--     fighters  (prio 3)  while the goal system's air is not open: fighters worth FIGHTER_RATIO x the enemy's, up to FIGHTER_MAX_FRAC of the spend
--     bombers   (prio 4)  after fighters: the goal's bomb wave (bombNeed, e.g. 33 Whirlwinds for a commander one-shot) from BOMB_FROM_INCOME,
--                         up to BOMBER_MAX_FRAC of the spend
--   Needs from other modules (N.Set from guard / eco sources, phase 3): a located / deadline need becomes a WG.LabOrders request; see Set.
--
--   N.Set(key, { prio, cat | picks, want, unit = "n" | "value", have = fn, where = {x, z, r}, deadline = frame, after = {keys}, ttl })
--   N.Drop(key)   N.List()   N.Mix() -> the shares this tick   N.Last() -> a plain summary for WG.MetalBot.needs
-- Logs one [NEED] row every LOG_EVERY frames (the needs, the mass mix, the shares); detail rows on the NEED log channel (off by default).

local CAT = VFS.Include("LuaUI/Widgets/bar_framework/needs/categories.lua")
local MASS = VFS.Include("LuaUI/Widgets/bar_framework/needs/mass.lua")
local BT = VFS.Include("LuaUI/Widgets/bar_framework/build_tree.lua")
local GU = VFS.Include("LuaUI/Widgets/bar_framework/needs/guard.lua")
local PF = VFS.Include("LuaUI/Widgets/bar_framework/needs/portfolio.lua")
local UR = VFS.Include("LuaUI/Widgets/bar_framework/needs/urgent.lua")
local LOG_NEED = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("NEED")

local M = {}
local WG = WG   -- the widget's WG, passed in by Init: a module's bare WG is nil in a real game (2026-12-25)
function M.SetWG(w) WG = w or WG end

M.CFG = {
    MASS_N          = 500,     -- user: "keep the highest quality ~500 (this number is arbitrary) raiding units on the field"
    MASS_CAP_FRAC   = 0.6,     -- ... at most this share of the unit cap
    -- TRADE { MIN, RATIO, TAU_S, HOLD_S, FROM, HOLDERS } (2026-12-23, mirror n70: 75k of Brutes killed 6k, 47-54k of them lost on either side -- into Banishers, from T1
    -- labs that KEEP BUSY (Pick) with the best raider they can make): our T1 raiders' losses and kills are counted (fading over TAU_S); with MIN metal lost and
    -- under RATIO killed per metal the labs' standing order for them stops for HOLD_S, while HOLDERS Banishers hold the ground.  Located needs still get them.
    TRADE           = false,
    HORIZON_S       = 120,     -- user: "Give it like 120 second horizon"
    FLOOR_FRAC      = 0.1,     -- at the target (D = 0) losses keep being replaced: the mix is solved for at least this share of MASS_N
    MASS_MIN_FRAC   = 0.3,     -- the other needs never take more than 1 - this of the army spend
    MIN_SHARE       = 0.06,    -- a mass level under this share of the mass spend is not shown to the spine (no lab for a 1% sliver)
    Q_HOLD_S        = 30,      -- a quality level enters the spine's comp after the mix has wanted it this long ...
    Q_DROP_S        = 300,     -- ... and leaves only after the mix has not wanted it this long (game 1 vs CORE_v5, 2026-11-27: the raider count swings as
                               -- units die, the Tiger level flipped, 24 T2 vehicle plants were built and reclaimed: 62k metal)
    D_TAU_S         = 60,      -- the solver works on the missing count smoothed with this time constant (same game)
    LEDGER_TAU_S    = 90,      -- the pick ledger forgets with this time constant (the shares move every tick; a stance's ledger never forgot)
    FIRST_RAIDER_ONLY = false, -- (2026-12-15) the doctrine's placeholder shares (before the first Tick): the first mass level only (else every unit 1)
    FIGHTERS        = true,
    FIGHTER_RATIO   = 1.5,     -- fighters worth this x the enemy's (the goal system's AIR_RATIO rule)
    FIGHTER_MAX_FRAC = 0.5,
    BOMB_FROM_INCOME = 300,    -- (the old t1_air ramp node: income >= 300)
    BOMBER_MAX_FRAC = 0.6,
    BOMB_FILL_S     = 45,      -- the wave is sized to be built in this long (game 2 vs CORE_T1G, 2026-11-27: sized over the 120 s mass horizon at 2k m/s it
                               -- got 1-5% of the spend and 5 Whirlwinds by 20:00); the same for the fighters
    BOMBER_RAMP_S   = 360,     -- the bomber share eases in over this long (the old ramp_s 360: "a ramp works better ... would still allow the ground army to do its job")
    HEAVY_FRONT     = nil,     -- 0..1 (2026-11-27, user: "build heavy units/labs at the edge of the spine so there is less travel time"): heavy units are picked
                               -- only in this share of the spine labs that can build them, the ones nearest the enemy (nil = anywhere)
    PORTFOLIO       = nil,     -- needs/portfolio.lua's options (HEAVY_N, WAVE_MIN, WAVE_INCOME_S, BIAS, ...): the flow of army spending
    GUARD           = true,    -- needs/guard.lua: guard:<block> anchors, guard_air, eco:<threat> (from area_defence's threat list); a table = its
                               -- CFG keys (ECO = false: no eco guards) + AIR = false (no guard_air), like macro_runtime GUARDS' guard_runner
    WASPS           = false,        -- (2026-12-22, user: "t2 air faster that lets it make wasps that can kill ground units") while a T2 air lab of ours stands: this many Wasps { N, PER_INC }
    STUN_FLOOR      = false,        -- (2026-12-23) { N, PER_INC, FROM }: a Shuriken per PER_INC m/s, at most N, whatever raid is on
    HOLDERS         = false,        -- (2026-12-22, unit_runtime HOLDERS) Mammoths while a T2 bot lab of ours stands: one per PER_INC m/s, at most MAX { PER_INC, MAX }
    -- SHIVA { ARMY, INC, KEEP_INC, HOLD_S, MATCH, SHARE, PER_CAT, PER_INC, MIN, MAX } (user 2026-12-23: "Try swapping over to Shivas when the bot has space for it. They are very good
    -- fighting units in mass. After banisher have the comp be 5 shiva 1 Catapult ... Have the follow up after the tiger banisher phase be shiva Catapult"): ARMY metal of Banishers + Tigers
    -- alive, INC m/s (20 s mean) and our army MATCH x theirs for HOLD_S -> SHARE of the ground army's metal is PER_CAT Shivas to one Catapult (the spine plans gantries for it), the assault
    -- need asks for them instead of Tigers, Banishers only as many as hold.  Stays on until the income falls under KEEP_INC.  mb.shivaPhase for the strategic pad.  [REACT] rows.
    -- SHIVA.FROM_N, FROM_INC (user 2026-12-23: "~12 banishers on the field is the number to swap over to t3 ... After that just mass shiva"): on at FROM_N Banishers alive and FROM_INC m/s for
    -- HOLD_S, whatever ARMY / INC / MATCH say; Banishers then only up to FROM_N.
    SHIVA           = false,
    -- AIR2 { FROM_N, LABS, FULL_BP, NEXT_FED, OWED_S, FIGS_FIRST, FIGS_PER, FIG_K, FURY_PER, FURY_MAX, N, E_MIN, SHURI } (user 2026-12-25, #271: "banisher into T2 air added on top and then t3"): from
    -- FROM_N Banishers with a T2 air lab: Hawks first (FIGS_FIRST), then Wasps with FIGS_PER Hawks (FIG_K x their fighters known if that is more) and FURY_PER Furies each; up to LABS T2 air labs, the
    -- next one (mb.airLabsWanted, t2_direct.lua WHEN.AIR) when those there use NEXT_FED of FULL_BP each and OWED_S seconds of the army's metal lie unspent; Shurikens then only up to SHURI.
    -- fed = the build power on all of them / (LABS x FULL_BP), a 30 s mean.  Takes the place of WASPS.  [AIR2] rows.
    AIR2            = false,
    SKIRMISH        = false,        -- (2026-12-23, unit_runtime SKIRMISH; questions #115) Banishers while a T2 vehicle lab of ours stands: K x the enemy ground army known
                                    -- (enemy_model), at least one per BASE_INC m/s, at most one per PER_INC m/s and MAX { UNIT, LAB, K, BASE_INC, PER_INC, MAX }
    ANTINUKE        = false,        -- (2026-12-23, questions #120) mobile anti-nukes (cormabm) from any T2 vehicle lab, not only the spine's: a silo of theirs known -> as many
                                    -- as defense_crew's cover plan asks (tier urgent); their base not seen for 3 min (view < BLIND) and BLIND_INC m/s -> BLIND_N; PART: some of it unseen -> a few by income; else none
    BOMB_OPEN       = false,        -- (2026-12-23, questions #112) bombers while the scouted enemy has little that shoots at aircraft: { VIEW = 0.5 of its base seen in 3 min,
                                    -- AA = 900 + AA_K x our bombers' worth at most of AA + fighters known, UNIT, PER_INC, MIN, MAX }; bomb_pair flies them
    FIGS            = false,
    MASS_ONLY       = nil,     -- (2026-12-21) a unit name: from MASS_ONLY_FROM (frame) the whole mass share is that unit (a machinery test)
    MASS_ONLY_FROM  = nil,
    -- (2026-12-21, user: "relatively smoothly adding in tigers instead of brutes ... finding the game state where the lab and bp are not to costly,
    -- and they would actually be helpful"; studies/2026-12-21_tigers_in_mass.md).  All nil = as before.
    LAB_BP          = nil,     -- { NANOS = 12, NANO = "cornanotc", TECH = 2 }: a missing lab of tech >= TECH also costs NANOS nanos (the spine's T2 ring
                               -- beyond the pair's own 8) -- the build power a new tier needs before it spends
    LAB_PAY         = nil,     -- a missing level enters the mass mix only once the metal left buys >= this x its lab (+ LAB_BP) (mass.lua labPay)
    MASS_CAP_ROOM   = nil,     -- { HEAD = 150 }: the mass count asks at most for the free unit slots minus HEAD -- near the cap the count stops growing
                               -- and the budget upgrades the mix instead (Brutes -> Tigers: more metal per slot)
    ARMY_SLOTS      = nil,     -- (user: "rebalance how much is give to eco based on how many unit slots are needed to spend it have 150 head room and
                               -- then a unit living for ~200 seconds") { LIFE_S = 200, HEAD = 150, TAU_S = 60 }: publishes mb.armySlots = { need =
                               -- HEAD + army m/s (smoothed) x LIFE_S / metal per unit of the current mix, alive, ... }; cap_mode ARMY_SLOTS reads it
    CONTEST         = false,   -- (2026-12-16) { UNIT, RAID_FRAC, FROM_FRAME }: the contest group's unit from the eco window on (see Tick)   -- (2026-12-16) fighters vs the enemy air-to-ground units seen (see Tick)
    URGENT          = true,    -- needs/urgent.lua: HIGH builder priority on the labs + nanos building a deadline need (the user's overdraw)
    OWED            = nil,     -- needs/urgent.lua Owed: { ON = 10, OFF = 3 }: the army's labs at HIGH priority while its budget lies unspent
    PLAN            = nil,     -- the doctrine stance's plan fields (army = "raid", raid_groups, batch, bomb_bank, ...): the bot's config
    LOG_EVERY       = 900,
}

local S = { needs = {}, order = {}, frame = 0, ledger = { total = 0, byDef = {} }, shares = {}, qSince = {}, qOut = {}, shown = {} }
local byCat

local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function NameOf(d) local u = UnitDefs[d]; return u and u.name or tostring(d) end
local function Team() return Spring.GetMyTeamID() end
local function Count(defID) return (Spring.GetTeamUnitDefCount and Spring.GetTeamUnitDefCount(Team(), defID)) or 0 end
local function Cost(d) d = UnitDefs[d] or d; return d and ((d.metalCost or 0) + (d.energyCost or 0) / 70) or 0 end

function M.Configure(cfg) for k, v in pairs(cfg or {}) do M.CFG[k] = v end end

-- ── the doctrine stance ─────────────────────────────────────────────────────
-- Every category unit (placeholder shares: the source sets the real ones each tick), the extras, the bot's plan fields.
function M.Doctrine(cfg)
    M.Configure(cfg)
    local units, seen = {}, {}
    for _, u in ipairs(CAT.UNITS) do
        if not seen[u.n] then
            seen[u.n] = true
            -- FIRST_RAIDER_ONLY (2026-12-15, user: "both sides seem to be making 1 brute for no apparent reason"): the placeholder comp before the
            -- first Tick is the first mass level alone (every unit at share 1 let a lab / the spine pick a Brute -- [STRAT] "corraid 7%")
            local sh = 1
            -- (1e-6, not 0: stance_loader.Prepare DROPS a unit with share 0, so with 0 here every unit but the Incisor left the doctrine for good
            --  and the needs' later shares -- Brutes, the CONTEST unit -- were never built: game t1g_46b, 614 Incisors and 0 Brutes at 13:00)
            if M.CFG.FIRST_RAIDER_ONLY then sh = (u.cat == "raider" and (u.q or 1) == 1) and 1 or 1e-6 end
            units[#units + 1] = { n = u.n, share = sh, behaviors = u.behaviors, cfg = u.cfg, note = "needs: " .. u.cat }
        end
    end
    if type(M.CFG.SKIRMISH) == "table" and M.CFG.SKIRMISH.SHARE and not seen[M.CFG.SKIRMISH.UNIT or "corban"] then
        units[#units + 1] = { n = M.CFG.SKIRMISH.UNIT or "corban", share = 1e-6, note = "needs: SKIRMISH" }
        if M.CFG.SKIRMISH.FRONT then units[#units + 1] = { n = M.CFG.SKIRMISH.FRONT.UNIT or "corgol", share = 1e-6, note = "needs: SKIRMISH.FRONT" } end
    end
    -- MASS_ONLY's unit must be in the doctrine too (2026-12-22: corfav is in no category -- its 100% share was written to no stance unit and the
    -- labs built Brutes)
    if M.CFG.MASS_ONLY and not seen[M.CFG.MASS_ONLY] then
        units[#units + 1] = { n = M.CFG.MASS_ONLY, share = 1e-6, note = "needs: MASS_ONLY" }
    end
    return { name = "needs", intent = "production by need (bar_framework/needs.lua)", control = "the bot's unit runtime",
             plan = M.CFG.PLAN or { army = "raid" }, units = units, extras = CAT.EXTRAS }
end

-- ── the registry (needs from other modules) ─────────────────────────────────
function M.Set(key, spec)
    if spec.kind == "air" and type(M.CFG.GUARD) == "table" and M.CFG.GUARD.AIR == false then return end   -- (GUARD = { AIR = false }: no guard_air)
    local n = S.needs[key]
    if not n then
        n = { key = key, since = S.frame }
        S.needs[key] = n
        S.order[#S.order + 1] = key
    end
    for k, v in pairs(spec) do n[k] = v end
    n.renewed = S.frame
    return n
end
function M.Drop(key)
    if not S.needs[key] then return end
    S.needs[key] = nil
    for i, k in ipairs(S.order) do if k == key then table.remove(S.order, i); break end end
    if WG and WG.LabOrders then WG.LabOrders.Drop("need:" .. key) end
end
function M.List() return S.needs end

-- ── lab cost: what a unit costs before the first one can be made ────────────
-- 0 while one of its labs stands; else its cheapest lab + the enabler labs (BT.Prereq) we do not have.  Cached per tick.
local labCostCache, labCostF = {}, -1
local function LabCost(defID)
    if labCostF ~= S.frame then labCostCache, labCostF = {}, S.frame end
    local c = labCostCache[defID]
    if c then return c end
    local labs = BT.LabsFor(defID)
    c = 0
    local have = false
    -- (the SPINE's standing labs: the picks are spine-lab orders.  Game 3, 2026-11-27: the nano columns' T2 air lab made T2 fighters look free, the
    -- spine then planned T2 air labs for them -- user: "It made a bunch of t2 air labs")
    for _, l in ipairs(labs) do
        if (S.spineLabs and (S.spineLabs[l.name] or 0) > 0) or (not S.spineLabs and Count(l.id) > 0) then have = true; break end
    end
    if not have and labs[1] then
        c = Cost(labs[1])
        for _, e in ipairs(BT.Prereq(labs[1])) do if Count(e.id) == 0 then c = c + Cost(e) end end
        local LB = M.CFG.LAB_BP
        if LB then
            local tl = tonumber(labs[1].customParams and labs[1].customParams.techlevel) or 1
            local nd = UnitDefNames[LB.NANO or "cornanotc"]
            if tl >= (LB.TECH or 2) and nd then c = c + (LB.NANOS or 12) * Cost(nd) end
        end
    end
    labCostCache[defID] = c
    return c
end
M.LabCost = LabCost

-- ── the built-in needs ──────────────────────────────────────────────────────
local function CatValue(cat)
    local v = 0
    for _, r in ipairs(byCat[cat] or {}) do v = v + Count(r.defID) * r.cost end
    return v
end
local function CatCount(cat)
    local n = 0
    for _, r in ipairs(byCat[cat] or {}) do n = n + Count(r.defID) end
    return n
end
-- MIX -> SHARES, per class: the hysteresis (a level reaches the spine after Q_HOLD_S, leaves after Q_DROP_S) and the bridge (make before break: a
-- level whose planned labs are not up yet keeps that share on the best level that can be built now) -- both added for mass on 2026-11-26/27.
local function MixToShares(rows, mix, frac, shares, stat)
    local C = M.CFG
    local frame = S.frame
    local ms = MASS.Shares(rows, mix)
    for _, r in ipairs(rows) do
        local want = (ms[r.defID] or 0) >= C.MIN_SHARE or r == rows[1]
        if want then
            S.qSince[r.defID] = S.qSince[r.defID] or frame
            S.qOut[r.defID] = nil
            if frame - S.qSince[r.defID] >= 30 * C.Q_HOLD_S or r == rows[1] then S.shown[r.defID] = true end
        else
            S.qOut[r.defID] = S.qOut[r.defID] or frame
            S.qSince[r.defID] = nil
            if S.shown[r.defID] and frame - S.qOut[r.defID] >= 30 * C.Q_DROP_S then S.shown[r.defID] = nil end
        end
    end
    local standing = {}
    for _, sl in ipairs(stat and stat.slots or {}) do if sl.state == "lab" and sl.lab then standing[sl.lab] = (standing[sl.lab] or 0) + 1 end end
    local bridge = {}
    for k, r in ipairs(rows) do
        local sh = ms[r.defID]
        if sh and sh > 0 and S.shown[r.defID] and k > 1 then
            local stand, plan = 0, 0
            for _, l in ipairs(BT.LabsFor(r.defID)) do
                stand = stand + (standing[l.name] or 0)
                plan = plan + ((stat and stat.need and stat.need[l.name]) or 0)
            end
            local done = (LabCost(r.defID) == 0) and math.min(1, stand / math.max(1, plan)) or 0
            if done < 1 then
                for kk = k - 1, 1, -1 do
                    local lo = rows[kk]
                    if LabCost(lo.defID) == 0 then bridge[lo.defID] = (bridge[lo.defID] or 0) + sh * (1 - done); break end
                end
            end
        end
    end
    for d, b in pairs(bridge) do ms[d] = (ms[d] or 0) + b; S.shown[d] = true end
    local msum = 0
    for d, x in pairs(ms) do if S.shown[d] then msum = msum + x end end
    if msum <= 0 and rows[1] then ms, msum = { [rows[1].defID] = 1 }, 1 end
    for d, x in pairs(ms) do
        if S.shown[d] or msum == 1 then shares[d] = (shares[d] or 0) + frac * x / msum end
    end
end

-- ── the source interface (strategy:SetSource) ───────────────────────────────
-- Tick: after strategy has the share.  Writes the shares into the doctrine stance's units (st = strat.current).
function M.Tick(frame, state, strat)
    local C = M.CFG
    S.frame = frame
    byCat = byCat or CAT.ByCat()
    local st = strat and strat.current
    if not st then return end
    -- the ledger forgets
    local dt = S.lastTick and (frame - S.lastTick) / 30 or 0
    S.lastTick = frame
    if dt > 0 then
        local k = math.exp(-dt / C.LEDGER_TAU_S)
        S.ledger.total = S.ledger.total * k
        for d, v in pairs(S.ledger.byDef) do S.ledger.byDef[d] = v * k end
    end
    -- stale needs from other modules out
    for i = #S.order, 1, -1 do
        local n = S.needs[S.order[i]]
        if n and frame - (n.renewed or 0) > (n.ttl or 300) then M.Drop(n.key) end
    end
    -- the spine's standing labs by name (LabCost: what the picks can actually be built in)
    do
        local SS0 = strat.slotSpine
        local st0 = SS0 and SS0.Status and SS0.Status()
        if st0 then
            S.spineLabs = {}
            for _, sl in ipairs(st0.slots or {}) do if sl.state == "lab" and sl.lab then S.spineLabs[sl.lab] = (S.spineLabs[sl.lab] or 0) + 1 end end
        end
    end
    local income = state.metal and state.metal.income or 0
    local rate = income * (strat.share or 0)                   -- army metal per second
    local H = C.HORIZON_S
    local shares = {}
    if C.PORTFOLIO and not S.pfCfg then S.pfCfg = true; for k, v in pairs(C.PORTFOLIO) do PF.CFG[k] = v end end
    -- mass's missing count (smoothed: the count swings as units die -- game 1, 2026-11-27)
    local rows = byCat.raider or {}
    local cap = state.cap or 3000
    local target = math.min(C.MASS_N, math.floor(C.MASS_CAP_FRAC * cap))
    local alive = CatCount("raider")
    local D = target - alive
    -- MASS_CAP_ROOM: no more count than there are free slots (minus the headroom)
    if C.MASS_CAP_ROOM and state.units then
        local room = math.max(0, cap - state.units - ((type(C.MASS_CAP_ROOM) == "table" and C.MASS_CAP_ROOM.HEAD) or 150))
        if room < D then D = room end
    end
    local kd = dt > 0 and math.exp(-dt / C.D_TAU_S) or 0
    S.Dsm = S.Dsm and (S.Dsm * kd + D * (1 - kd)) or D
    local Dsolve = math.max(math.floor(S.Dsm + 0.5), math.ceil(C.FLOOR_FRAC * target))
    -- THE FLOW (needs/portfolio.lua): mass first; once it can be met, the extra over the bombing run / the heavy push / Dragons by the ladder
    local mb = WG and WG.MetalBot
    local P = PF.Step{ frame = frame, rate = rate, income = income, bank = state.metal and state.metal.cur or 0, H = H, byCat = byCat,
                       LabCost = LabCost, Count = Count, CatCount = CatCount, Dmass = Dsolve, goal = state.goal or (mb and mb.goal),
                       bomb = state.bomb or (mb and mb.bomb), pushTrade = mb and mb.pushTrade, massTarget = target,
                       dragonLabs = S.dragonLabs and #S.dragonLabs or 0, capFrac = state.capFrac, Dfloor = math.ceil(C.FLOOR_FRAC * target),
                       labPay = C.LAB_PAY }
    S.plan = P
    local SS = strat.slotSpine
    local stat = SS and SS.Status and SS.Status()
    S.labNeed = stat and stat.need or nil          -- (the [NEED] row: the spine's lab plan against what stands)
    -- the spine's standing labs nearest the enemy first: HEAVY_FRONT's front labs and the Dragon labs (lab_rules SPINE_DECOYS)
    do
        local fx, fz = mb and mb.enemyBP and mb.enemyBP.x, mb and mb.enemyBP and mb.enemyBP.z
        if not fx and mb then fx, fz = mb.foeX, mb.foeZ end
        local noFoe = not fx
        if noFoe and mb and mb.homeX then fx, fz = mb.homeX, mb.homeZ end          -- (no enemy known: the Dragon labs are still listed; no front)
        local all = (SS and SS.LabsNear and fx) and SS.LabsNear(fx, fz, 1e6) or {}
        S.front, S.dragonLabs = nil, {}
        local dragonLab = {}
        for _, d in ipairs(byCat.dragon or {}) do for _, l in ipairs(BT.LabsFor(d.defID)) do dragonLab[l.name] = true end end
        for _, L in ipairs(all) do if dragonLab[L.name] then S.dragonLabs[#S.dragonLabs + 1] = L.uid end end
        if C.HEAVY_FRONT and #all > 0 and not noFoe then
            local heavyLab = {}
            for _, h in ipairs(byCat.heavy or {}) do for _, l in ipairs(BT.LabsFor(h.defID)) do heavyLab[l.name] = true end end
            local list = {}
            for _, L in ipairs(all) do if heavyLab[L.name] then list[#list + 1] = L.uid end end
            S.front = {}
            for k = 1, math.max(1, math.ceil(C.HEAVY_FRONT * #list)) do if list[k] then S.front[list[k]] = true end end
        end
    end
    MixToShares(P.mass.rows, P.mass.mix, P.mass.frac, shares, stat)
    if P.heavy then MixToShares(P.heavy.rows, P.heavy.mix, P.heavy.frac, shares, stat) end
    for _, part in ipairs(P.parts) do shares[part.defID] = (shares[part.defID] or 0) + part.frac end
    -- CONTEST (2026-12-16, user: "For the needs we need to differentiate between raids and reclaim contests ... You create a new need that starts
    -- when the window opens.  In the window you make contesting units brutes for t1, and use them as the death ball, swap mass to raiding and lower
    -- the raiding share to ~20% of army spending"): from the first time the eco window opens (mb.ecoWindow) -- or FROM_FRAME -- the raider shares
    -- (every raider-category unit but UNIT) are scaled to RAID_FRAC of what they were and UNIT (the contest unit, heavy_push's squad) takes the rest.
    -- { UNIT = "corraid", RAID_FRAC = 0.2, FROM_FRAME = nil }
    if C.CONTEST then
        local K = type(C.CONTEST) == "table" and C.CONTEST or {}
        local w = mb and mb.ecoWindow
        -- START = "window" (2026-12-16, user: "Brutes are being made way to early there is still the early raid and defend stage ... look for the
        -- window ... when most things are defend and there is at least on raid on the other side"): the threats on our side covered by built units
        -- (area_defence's def.covered) for COVER_S and at least RAIDS of our raid groups past the middle of the map (unit_runtime mb.raidsOut),
        -- not before MIN_FRAME (a floor only); MAX_FRAME starts it anyway.  START = "eco_window" (the first eco window) was the first rule.
        local start, why = false, nil
        if K.START == "window" then
            local def, ro = mb and mb.defence, mb and mb.raidsOut
            local covered = def and frame - (def.frame or -1e9) <= 150 and def.covered and not def.incomingShort
            if covered then S.coverSince = S.coverSince or frame else S.coverSince = nil end
            local raids = ro and frame - (ro.frame or -1e9) <= 150 and (ro.n or 0) or 0
            if frame >= (K.MIN_FRAME or 0) and S.coverSince and frame - S.coverSince >= (K.COVER_S or 20) * 30 and raids >= (K.RAIDS or 1) then
                start, why = true, string.format("defended %ds, %d raid(s) on their side", math.floor((frame - S.coverSince) / 30), raids)
            elseif K.MAX_FRAME and frame >= K.MAX_FRAME then start, why = true, "MAX_FRAME" end
        else
            if (w and w.since) then start, why = true, "the eco window" elseif K.FROM_FRAME and frame >= K.FROM_FRAME then start, why = true, "FROM_FRAME" end
        end
        -- SHURI = { N, RAID_FRAC } (2026-12-22, user: "Once shuriken are up in good number the bot can swap to brutes insted of gators.  It was staying on
        -- gators for too long, you just need them until shuriken can cover things"): N Shurikens alive start the contest split, and from then on the
        -- raiders' share is RAID_FRAC (mb.shuriCover: the starter lab's trickle and the eco guards swap too)
        if K.SHURI and not S.shuriOn and frame % 30 < 10 then
            local sd = UnitDefNames["corbw"]
            local n = 0
            for _, uid in ipairs(sd and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), sd.id) or {}) do if not Spring.GetUnitIsBeingBuilt(uid) then n = n + 1 end end
            if n >= (K.SHURI.N or 8) then
                S.shuriOn = frame
                Spring.Echo(string.format("[NEED] %s %d Shurikens cover: %s from now on instead of %s", Clock(frame), n, K.UNIT or "corraid", K.RAID_UNIT or "raiders"))
            end
        end
        if S.shuriOn then
            start, why = true, "Shurikens cover"
            if mb then mb.shuriCover = true end
        end
        if not S.contestOn and start then
            S.contestOn = frame
            Spring.Echo(string.format("[NEED] %s CONTEST on (%s): raiders to %.0f%% of the army spend, the rest %s (the contest group)", Clock(frame),
                why or "?", 100 * (K.RAID_FRAC or 0.2), K.UNIT or "corraid"))
        end
        local bd = UnitDefNames[K.UNIT or "corraid"]
        local rd = K.RAID_UNIT and UnitDefNames[K.RAID_UNIT]
        -- DEF_FRAC (2026-12-17, user: "make sure area defense can get what it needs to keep the main base safe, and use the contest units to
        -- push"): while area defence is short (mb.defence.margin < 1: its worst threat's built cover / need) and DEF_HOLD_S after, the raider
        -- (Incisor) part of the split is DEF_FRAC instead of RAID_FRAC -- the defenders get built, the contest units stay on the push
        -- STOPGAP (user 2026-12-17: "I think you are using the needs system wrong it is not swap to 50% spending on Incisors it is make 20 as close
        -- as we can to the path of the raid, or whatever number you would need to cover it ... interrupts like defending should be making enough
        -- units to deal with the thing and no more"): the intended design is a targeted need per threat (right count, right mix, the labs nearest
        -- its path), not a blanket share; knowledge/plans/core_v5_complete_2026-12-14.md "Needs: targets, not blankets".
        local frac = S.shuriOn and K.SHURI.RAID_FRAC or K.RAID_FRAC or 0.2
        -- FIELD_RAID (2026-12-17, user, game 10:34: "over investment into raids.  It kept making many gators and raiding with them instead of
        -- putting more into brutes.  The raids got some damage done but it does not matter next to 15k+ metal that is contested"): while the
        -- contest's main front stands on >= FIELD_BIG of wrecks (contest.lua publishes mb.contest.field), the standing raider share is FIELD_RAID
        do
            local mb = WG and WG.MetalBot
            local cf = mb and mb.contest
            if K.FIELD_BIG and cf and cf.frame and frame - cf.frame <= 300 and (cf.field or 0) >= K.FIELD_BIG then
                frac = math.min(frac, K.FIELD_RAID or 0.05)
                if not S.fieldOn then S.fieldOn = true; Spring.Echo(string.format("[NEED] %s reclaim field %.0f at the contest: raiders to %.0f%%", Clock(frame), cf.field, 100 * frac)) end
            elseif S.fieldOn then S.fieldOn = false; Spring.Echo(string.format("[NEED] %s field gone: raiders back to %.0f%%", Clock(frame), 100 * (K.RAID_FRAC or 0.2))) end
        end
        if K.DEF_FRAC and S.contestOn and not S.shuriOn then
            local mb = WG and WG.MetalBot
            local short = mb and mb.defence and (mb.defence.margin or 99) < (K.DEF_MARGIN or 1)   -- (DEF_MARGIN 0.5 in CORE_v5_NEEDS: only when really short)
            if short then S.defShortF = frame end
            if S.defShortF and frame - S.defShortF <= (K.DEF_HOLD_S or 20) * 30 then
                frac = math.max(frac, K.DEF_FRAC)
                if not S.defBoost then S.defBoost = true; Spring.Echo(string.format("[NEED] %s defence short (margin %.2f): raiders to %.0f%% of the split", Clock(frame), mb.defence.margin or -1, 100 * frac)) end
            elseif S.defBoost then S.defBoost = false; Spring.Echo(string.format("[NEED] %s defence covered: raiders back to %.0f%%", Clock(frame), 100 * frac)) end
        end
        if S.contestOn and bd and rd then
            -- RAID_UNIT (2026-12-16, user: "There were zero groups of gators trying to raid"; t1g_48g 14:00: shares corgator 1% / corraid 99% -- the
            -- mass mix had moved to Brutes, so the scaled raider share went with it): the WHOLE raider-category share is split RAID_FRAC to
            -- RAID_UNIT (the raiders) and the rest to UNIT (the contest), whatever the mix wants
            -- TIERS (2026-12-21, spine upgrades, knowledge/plans/spine_upgrades_2026-12-21.md): only the raider levels q <= TIERS are split; the
            -- higher ones the mix moved to (Tigers q3, Demons q4) keep their share, so the spine is asked for their labs.  nil = every level (as before)
            local T = 0
            for _, r in ipairs(byCat.raider or {}) do
                if shares[r.defID] and (not K.TIERS or (r.q or 1) <= K.TIERS) then T = T + shares[r.defID]; shares[r.defID] = 0 end
            end
            shares[rd.id] = frac * T
            shares[bd.id] = (1 - frac) * T
            -- SK_TAKE = { N, FRAC, UNIT } (2026-12-23, games n34-n38): our Brutes return 0.13-0.38 metal per metal, the Banishers beside them 1.3-3.6; in the two games with hardly a T1
            -- lab, so hardly a Brute, 216k was killed for 29k and 213k for 33k.  Once N skirmishers stand (off again under half) FRAC of the contest unit's share goes to UNIT.
            -- A fixed split: a stock cap would flip the spine's lab plan.
            local ST = K.SK_TAKE
            local ud = ST and UnitDefNames[ST.UNIT or "corban"]
            if ud then
                local n = 0
                for _, nm in ipairs({ "corban", "corgol" }) do local d = UnitDefNames[nm]; n = n + (d and Spring.GetTeamUnitDefCount(Spring.GetMyTeamID(), d.id) or 0) end
                local was = S.skTake
                S.skTake = n >= (ST.N or 10) * (was and 0.5 or 1)
                if S.skTake ~= (was or false) then Spring.Echo(string.format("[NEED] %s SK_TAKE %s: %d skirmishers stand", Clock(frame), S.skTake and "on" or "off", n)) end
                if S.skTake then
                    local take = (ST.FRAC or 0.7) * shares[bd.id]
                    shares[bd.id] = shares[bd.id] - take
                    shares[ud.id] = (shares[ud.id] or 0) + take
                    S.shown[ud.id] = true
                end
            end
            S.shown[bd.id], S.shown[rd.id] = true, true
        elseif S.contestOn and bd then
            local rs = 0
            for _, r in ipairs(byCat.raider or {}) do
                if r.defID ~= bd.id and shares[r.defID] and (not K.TIERS or (r.q or 1) <= K.TIERS) then rs = rs + shares[r.defID]; shares[r.defID] = shares[r.defID] * (K.RAID_FRAC or 0.2) end
            end
            local own = shares[bd.id] or 0
            shares[bd.id] = own + rs * (1 - (K.RAID_FRAC or 0.2))
            S.shown[bd.id] = true
        end
    end
    -- MASS_ONLY (2026-12-21, user: "How fast can the spine spend on dragons?"): from MASS_ONLY_FROM the whole raider (mass) share goes to this one
    -- unit -- a test of the spine's machinery (any unit at the speed income allows), not a strategy.  nil = off.
    if C.MASS_ONLY and frame >= (C.MASS_ONLY_FROM or 0) then
        local od = UnitDefNames[C.MASS_ONLY]
        if od then
            local T = 0
            for _, r in ipairs(byCat.raider or {}) do if shares[r.defID] then T = T + shares[r.defID]; shares[r.defID] = nil end end
            for d in pairs(S.shown) do if d ~= od.id then S.shown[d] = nil end end
            shares[od.id] = (shares[od.id] or 0) + math.max(T, 0.5)
            S.shown[od.id] = true
        end
    end
    -- SKIRMISH.SHARE (2026-12-23; game n4 / n5: Banishers killed 5.7 x their metal, Brutes 0.5-0.75 x, and one lab made at most one every 30 s): from FROM_INC m/s, while
    -- the need for them is short, this part of the raiders' + contest share is theirs, so the spine plans T2 vehicle labs too
    if type(C.SKIRMISH) == "table" and C.SKIRMISH.SHARE and (income or 0) >= (C.SKIRMISH.FROM_INC or 400) then
        local od, nd = UnitDefNames[C.SKIRMISH.UNIT or "corban"], S.needs.skirmish
        if od and nd and (nd.want or 0) > 0 then
            -- (S.skrFull: the number wanted before RATE's allowance -- with the allowed number the mass went 85% to Brutes, game n20)
            local f = C.SKIRMISH.SHARE * math.min(1, math.max(0.15, 1.5 * (1 - (tonumber(nd.have) or 0) / math.max(1, S.skrFull or nd.want))))
            local T = 0
            for _, r in ipairs(byCat.raider or {}) do if shares[r.defID] then T = T + f * shares[r.defID]; shares[r.defID] = (1 - f) * shares[r.defID] end end
            -- (WON: the ground is ours, the same part goes to the assault unit)
            local W = C.SKIRMISH.WON
            local ad = W and S.gWon and UnitDefNames[S.wonCap and W.CAP.UNIT or W.UNIT or "correap"]
            if ad then
                local f2, T2 = math.max(0, (W.SHARE or 0.6) - f), 0
                for _, r in ipairs(byCat.raider or {}) do if shares[r.defID] and r.defID ~= ad.id then T2 = T2 + f2 * shares[r.defID]; shares[r.defID] = (1 - f2) * shares[r.defID] end end
                shares[ad.id] = (shares[ad.id] or 0) + T + T2
                S.shown[ad.id] = true
                T = 0
            end
            shares[od.id] = (shares[od.id] or 0) + T
            S.shown[od.id] = true
        end
    end
    -- SHIVA: the phase's mix out of every ground share there is
    if C.SHIVA and S.shivaOn then
        local V = type(C.SHIVA) == "table" and C.SHIVA or {}
        local sd, kd = UnitDefNames["corshiva"], UnitDefNames["corcat"]
        if sd and kd then
            local f, T, per = V.SHARE or 0.85, 0, V.PER_CAT or 5
            for d in pairs(shares) do local ud = UnitDefs[d]; if ud and not ud.canFly and d ~= sd.id and d ~= kd.id then T = T + f * shares[d]; shares[d] = (1 - f) * shares[d] end end
            T = math.max(T, 0.3)
            local a, b = per * sd.metalCost, kd.metalCost
            shares[sd.id] = (shares[sd.id] or 0) + T * a / (a + b)
            shares[kd.id] = (shares[kd.id] or 0) + T * b / (a + b)
            S.shown[sd.id], S.shown[kd.id] = true, true
        end
    end
    -- a shown level the mix dropped this tick keeps a sliver (its lab stays planned through the hysteresis)
    for d in pairs(S.shown) do if not shares[d] then shares[d] = 0.01 end end
    S.shares, S.mass = shares, { target = target, alive = alive, D = D, B = rate * H * P.mass.frac, mix = P.mass.mix, rate = rate }
    -- ARMY_SLOTS: how many unit slots the army needs to spend its rate (each unit lives ~LIFE_S), published for cap_mode
    if C.ARMY_SLOTS then
        local A = type(C.ARMY_SLOTS) == "table" and C.ARMY_SLOTS or {}
        local ka = dt > 0 and math.exp(-dt / (A.TAU_S or 60)) or 0
        S.rateSm = S.rateSm and (S.rateSm * ka + rate * (1 - ka)) or rate
        local per, ssum = 0, 0                        -- units per metal of the current mix (shares are value shares)
        for d, s in pairs(shares) do
            local ud = UnitDefs[d]
            if ud and s > 0 then per = per + s / math.max(1, ud.metalCost or 1); ssum = ssum + s end
        end
        per = ssum > 0 and per / ssum or (1 / 235)
        local aliveAll = 0
        local seenD = {}
        for _, rws in pairs(byCat) do for _, r in ipairs(rws) do
            if not seenD[r.defID] then seenD[r.defID] = true; aliveAll = aliveAll + Count(r.defID) end
        end end
        local need = math.floor((A.HEAD or 150) + S.rateSm * (A.LIFE_S or 200) * per)
        S.armySlots = { need = need, alive = aliveAll, rate = S.rateSm, unitM = 1 / math.max(1e-9, per), frame = frame }
        if mb then mb.armySlots = S.armySlots end
    end
    -- into the doctrine stance (strategy's pick / UnitList read these)
    local sum = 0
    for _, s in pairs(shares) do sum = sum + s end
    for _, u in ipairs(st.units) do u.share = sum > 0 and (shares[u.defID] or 0) / sum or 0 end
    -- GUARD.FROM (2026-12-14, CORE_v5_NEEDS: macro DEFENCE_FROM's rule for the needs' guard -- no anchors before 8:00): no guard step before this frame
    if C.GUARD and frame >= ((type(C.GUARD) == "table" and C.GUARD.FROM) or 0) then
        if type(C.GUARD) == "table" and not S.guardCfg then
            S.guardCfg = true
            for k, v in pairs(C.GUARD) do if k ~= "AIR" and k ~= "FROM" then GU.CFG[k] = v end end
        end
        local ok, err = pcall(GU.Step, frame, M, strat.slotSpine, CAT, WG and WG.MetalBot)
        if not ok and frame - (S.guardErrF or -1e9) > 900 then S.guardErrF = frame; Spring.Echo("[NEED] guard step failed: " .. tostring(err)) end
    end
    -- FIGS (2026-12-16, user: "Part of the issues is just not enough figs.  Make less air scouts and use that time to make figs ... you only send
    -- them in to kill air to ground units"): once the enemy's air-to-ground units seen (the goal's enemyAirGround) are worth MIN, fighters (PICK)
    -- worth RATIO x them are a need (prio 3, the army budget), at most MAX of them.  { RATIO = 1.5, MIN = 300, MAX = 40, PICK = "corveng" }
    if C.HOLDERS and frame - (S.holdF or -1e9) >= 60 then
        S.holdF = frame
        local H = type(C.HOLDERS) == "table" and C.HOLDERS or {}
        local ld, ud = UnitDefNames["coralab"], UnitDefNames["corsumo"]
        local lab = false
        for _, uid in ipairs(ld and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), ld.id) or {}) do if not Spring.GetUnitIsBeingBuilt(uid) then lab = true; break end end
        if lab and ud then
            local _, _, _, inc = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
            local n = #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), ud.id) or {})
            M.Set("holders", { prio = 3, picks = { "corsumo" }, want = math.min(H.MAX or 9, math.floor((inc or 0) / (H.PER_INC or 150))), have = n, unit = "count", ttl = 300, kind = "holders" })
        elseif S.needs.holders then M.Drop("holders") end
    end
    if C.SKIRMISH and frame - (S.skrF or -1e9) >= 60 then
        S.skrF = frame
        local K = type(C.SKIRMISH) == "table" and C.SKIRMISH or {}
        local ld, ud = UnitDefNames[K.LAB or "coravp"], UnitDefNames[K.UNIT or "corban"]
        local lab = false
        for _, uid in ipairs(ld and Spring.GetTeamUnitsByDefs(Team(), ld.id) or {}) do if not Spring.GetUnitIsBeingBuilt(uid) then lab = true; break end end
        if lab and ud then
            local _, _, _, inc = Spring.GetTeamResources(Team(), "metal")
            inc = inc or 0
            local em = mb and mb.enemyModel
            local foe = em and em.cls.army or 0
            local want = math.max(math.floor(inc / (K.BASE_INC or 120)), math.ceil((K.K or 0.7) * foe / Cost(ud.id)))
            want = math.min(want, math.floor(inc / (K.PER_INC or 40)), K.MAX or 20)
            local n = #(Spring.GetTeamUnitsByDefs(Team(), ud.id) or {})
            -- WON { K, KEEP, MIN_N, HOLD_S, HOLD_K, UNIT, PER_INC, MIN, MAX, SHARE } (2026-12-23, user: "banishers are good but they can't end the game, they can free up your
            -- metal to let you end the game ... once the banishers are clearly winning the ground just make a big group of tigers"; questions #128): our army K x the
            -- enemy ground army known (KEEP to stay so) with MIN_N Banishers for HOLD_S: only as many Banishers as holding takes (HOLD_K x theirs), no new
            -- Tzars, and assault units (UNIT) from the metal that frees; heavy_push takes them out as one group
            local W, aShort = K.WON, 0
            if W then
                local ours = (mb and mb.armyValue) or 0
                local est = em and em.armyEst or foe                             -- (enemy_model UNSEEN: known x what is usually not seen; known alone called 35 of 107 wrongly)
                local good = ours >= (S.gWon and (W.KEEP or 1.3) or (W.K or 2)) * math.max(est, W.MIN_FOE or 4000) and n >= (S.gWon and 0.6 or 1) * (W.MIN_N or 12)
                -- WON.ECO { K, ARMY, KEEP } (questions #136, game n74: 3.6x their income and 1.6x their army from 16:00, called won at 17:19, the Tigers still on the way at 20:00): an
                -- income K x theirs known makes an army lead of ARMY enough
                local E, byEco = W.ECO, false
                if E and not good and em and (em.inc or 0) > 0 and (S.wonInc or 0) >= (E.K or 2.2) * em.inc and n >= (S.gWon and 0.6 or 1) * (W.MIN_N or 12) then
                    good = ours >= (S.gWon and (E.KEEP or 1.1) or (E.ARMY or 1.2)) * math.max(est, W.MIN_FOE or 4000)
                    byEco = good
                end
                S.wonInc = S.wonInc and S.wonInc + (inc - S.wonInc) * 0.1 or inc          -- (20 s mean: the refund of an eaten lab reads as income)
                if good == (S.gWon or false) then S.gWonF = nil
                else
                    S.gWonF = S.gWonF or frame
                    if frame - S.gWonF >= (not good and W.LOSE_S or W.HOLD_S or 20) * 30 then      -- (LOSE_S: how long to take it back; nil = HOLD_S)
                        S.gWon, S.gWonF = good, nil
                        Spring.Echo(string.format("[REACT] %s the ground is %s: our army %.0f, theirs %.0f known, about %.0f, %d %s%s", Clock(frame), good and "WON" or "contested again", ours, foe, est, n, ud.name,
                            byEco and string.format(", by income %.0f v %.0f known", S.wonInc or 0, em.inc) or ""))
                    end
                end
                if mb then mb.groundLead, mb.groundLeadF = S.gWon and ours / math.max(est, W.MIN_FOE or 4000) or 1, frame end      -- (click_army BIG.CLUMP FINISH)
                -- CAP { UNIT, FRAC } (user 2026-12-25: "don't build tigers just build brutes, unless unit cap is a problem"): from FRAC of the unit cap the dearer unit
                local cu = W.CAP and Spring.GetTeamUnitCount and Spring.GetTeamUnitCount(Team()) or 0
                local most = W.CAP and Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(Team()) or 1e9
                S.wonCap = W.CAP and cu >= (W.CAP.FRAC or 0.85) * most * (S.wonCap and 0.93 or 1) or false
                local ad = UnitDefNames[S.wonCap and W.CAP.UNIT or W.UNIT or "correap"]
                local V = C.SHIVA and (type(C.SHIVA) == "table" and C.SHIVA or {})
                if V then
                    local na = ad and #(Spring.GetTeamUnitsByDefs(Team(), ad.id) or {}) or 0
                    local out = n * Cost(ud.id) + (ad and na * Cost(ad.id) or 0)
                    local on
                    if S.shivaOn then on = (S.wonInc or 0) >= (V.KEEP_INC or 900)
                    elseif V.FROM_N then
                        -- FOE_T3, AIR_FED (user 2026-12-25: "T3 starts if we see an enemy t3 unit or lab, or after we have 24 banishers, or 70% fully feed T2 air")
                        local t3 = V.FOE_T3 and em and (em.labs3 + (em.t3 or 0)) > 0
                        local fed = V.AIR_FED and S.air2 and S.air2.fed >= V.AIR_FED
                        on = (n >= V.FROM_N or t3 or fed) and (S.wonInc or 0) >= (V.FROM_INC or 500)
                        -- ONLY_FED (user 2026-12-25, later: "only do t3 after the air labs are fully fed, at least for now"): AIR_FED alone, or all the Wasps wanted stand (the labs have nothing left to make)
                        local full = S.air2 and S.air2.full
                        if V.ONLY_FED then on = (fed or full) and (S.wonInc or 0) >= (V.FROM_INC or 500) end
                        on = on and true or false
                        S.t3Why = on and (V.ONLY_FED and (fed and string.format("T2 air %.0f%% fed", 100 * S.air2.fed) or "every Wasp wanted stands") or n >= V.FROM_N and n .. " Banishers" or t3 and "their T3 seen" or string.format("T2 air %.0f%% fed", 100 * (S.air2 and S.air2.fed or 0))) or S.t3Why
                    else on = (S.wonInc or 0) >= (V.INC or 1500) and out >= (V.ARMY or 25000) and ours >= (V.MATCH or 1) * est end
                    if on == (S.shivaOn or false) then S.shivaF = nil
                    else
                        S.shivaF = S.shivaF or frame
                        if frame - S.shivaF >= (V.HOLD_S or 15) * 30 then
                            S.shivaOn, S.shivaF = on, nil
                            Spring.Echo(string.format("[REACT] %s the Shiva phase is %s%s: income %.0f, %d %s + %d %s, our army %.0f, theirs about %.0f", Clock(frame), on and "ON" or "off", on and S.t3Why and " (" .. S.t3Why .. ")" or "", S.wonInc or 0, n, ud.name, na, ad and ad.name or "-", ours, est))
                        end
                    end
                    if mb then
                        mb.shivaPhase = S.shivaOn or nil
                        -- LEAD: this many Banishers before FROM_N the first gantry may start (t2_direct.lua WHEN.PHASE); it takes 1-2 min to stand
                        mb.shivaSoon = S.shivaOn or not V.ONLY_FED and V.FROM_N and V.LEAD and n >= V.FROM_N - V.LEAD and (S.wonInc or 0) >= (V.FROM_INC or 500) or nil
                    end
                    if S.shivaOn and V.FROM_N then want = V.FROM_N
                    elseif S.shivaOn then want = math.min(want, math.max(W.MIN_N or 12, math.ceil((W.HOLD_K or 1.4) * foe / Cost(ud.id)))) end
                end
                -- RICH { BANK_S, MIN, MAX } (2026-12-23, game n50: 40-256k metal banked from 18:00 with 15 of 20 labs idle -- the Banishers were full and the mass asked for
                -- Brutes only): a bank of BANK_S of income (and MIN) while we are not behind goes into assault units too, up to MAX of them
                local rich = false
                if W.RICH then
                    local cur = Spring.GetTeamResources(Team(), "metal") or 0
                    rich = n >= (W.MIN_N or 12) and ours >= foe and cur > math.max(W.RICH.MIN or 6000, (S.gRich and 0.3 or 1) * (W.RICH.BANK_S or 8) * inc)
                    if rich ~= (S.gRich or false) then S.gRich = rich; Spring.Echo(string.format("[REACT] %s metal piles up (%.0f banked, %.0f/s): assault units from it %s", Clock(frame), cur, inc, rich and "on" or "off")) end
                end
                if S.gWon and ad then
                    want = math.min(want, math.max(W.MIN_N or 12, V and V.FROM_N and not S.shivaOn and V.FROM_N + 2 or 0, math.ceil((W.HOLD_K or 1.4) * foe / Cost(ud.id))))
                end
                if S.shivaOn then
                    local sd, kd, V2 = UnitDefNames["corshiva"], UnitDefNames["corcat"], type(C.SHIVA) == "table" and C.SHIVA or {}
                    local ns, nk = #(Spring.GetTeamUnitsByDefs(Team(), sd.id) or {}), #(Spring.GetTeamUnitsByDefs(Team(), kd.id) or {})
                    local ws = math.max(V2.MIN or 10, math.min(V2.MAX or 100, math.floor(inc / (V2.PER_INC or 50))))
                    M.Set("assault", { prio = 2, tier = "urgent", picks = { "corshiva" }, want = ws, have = ns, unit = "count", ttl = 300, kind = "assault" })
                    -- SHIVA.FILL (2026-12-23, game match1: from 17:00 the T2 vehicle labs had no orders while one gantry made the Shivas, 145k banked at 18:41): metal
                    -- piling up goes into Tigers from the labs the gantries do not need, up to FILL of them
                    local na = ad and #(Spring.GetTeamUnitsByDefs(Team(), ad.id) or {}) or 0
                    -- FILL_OWED (nil = off; 2026-12-24, lu9w: from 14:00 on three T2 vehicle labs with 28-37 nanos each had no orders and 10-28k of the army's budget lay unspent, the bank at 0
                    -- because the economy took it; the first gantry stood at 15:42): also once the T1 economy is built and this many seconds of the army's part lie unspent, until 3 are left
                    local os = mb and mb.t1Full and mb.armyOwedS or 0
                    S.fillOwed = V2.FILL_OWED and os >= (S.fillOwed and 3 or V2.FILL_OWED) or false
                    if ad and V2.FILL and (rich or S.fillOwed) then
                        aShort = math.max(0, V2.FILL - na)
                        M.Set("armour", { prio = 3, tier = "urgent", picks = { ad.name }, want = V2.FILL, have = na, unit = "count", ttl = 300, kind = "assault" })
                    elseif S.needs.armour then M.Drop("armour") end
                    M.Set("siege", { prio = 2, tier = "urgent", picks = { "corcat" }, want = math.floor(ns / (V2.PER_CAT or 5)), have = nk, unit = "count", ttl = 300, kind = "assault" })
                elseif (S.gWon or rich) and ad then
                    local na = #(Spring.GetTeamUnitsByDefs(Team(), ad.id) or {})
                    local wa = rich and (W.RICH.MAX or 150) or math.max(W.MIN or 14, math.min(W.MAX or 80, math.floor(inc / (W.PER_INC or 40))))
                    aShort = math.max(0, wa - na)
                    M.Set("assault", { prio = 2, tier = "urgent", picks = { ad.name }, want = wa, have = na, unit = "count", ttl = 300, kind = "assault" })
                elseif S.needs.assault then M.Drop("assault") end
                if not S.shivaOn and S.needs.siege then M.Drop("siege") end
                if not S.shivaOn and S.needs.armour then M.Drop("armour") end
            end
            -- RATE (2026-12-23, game n14: 51 of 165k went into Banishers and Tzars in 4 minutes, 1.5 x ahead in army, and the eco stood still): they are ordered
            -- on an allowance, RATE of the income (RATE_BEHIND while the enemy ground army known is worth more than ours), 60 s of it saved up at most
            local room, spent = 1e9, 0
            S.skrFull = want
            if W and W.CAP and not S.wonCap then aShort = 0 end                                              -- (Brutes: no T2 vehicle lab for them)
            if mb then mb.skirmishShort, mb.skirmishShortF = math.max(0, want - n) + aShort, frame end       -- (line_transition/t2_direct.lua WHEN)
            if K.RATE then
                local rate = foe > ((mb and mb.armyValue) or 0) and (K.RATE_BEHIND or 0.5) or K.RATE
                local fd = K.FRONT and UnitDefNames[K.FRONT.UNIT or "corgol"]
                S.skrBank = math.min(math.max(2 * Cost(ud.id), rate * inc * 60), (S.skrBank or 2 * Cost(ud.id)) + rate * inc * (S.skrRateF and (frame - S.skrRateF) / 30 or 0))
                S.skrRateF = frame
                local nf = fd and #(Spring.GetTeamUnitsByDefs(Team(), fd.id) or {}) or 0
                if S.skrSeenN then spent = math.max(0, n - S.skrSeenN) * Cost(ud.id) + (fd and math.max(0, nf - S.skrSeenF) * Cost(fd.id) or 0) end
                S.skrSeenN, S.skrSeenF = n, nf
                S.skrBank = math.max(-3 * Cost(ud.id), S.skrBank - spent)
                room = math.max(0, S.skrBank)
                -- (metal piling up: no allowance -- game n17 held them to 20% of the income with 25k banked)
                local cur, sto = Spring.GetTeamResources(Team(), "metal")
                if (cur or 0) > 0.4 * (sto or 1e9) and (cur or 0) > 10 * inc then room = 1e9 end
                want = math.min(want, n + math.floor(math.min(room, 1e6) / Cost(ud.id)))
            end
            M.Set("skirmish", { prio = 2, tier = "urgent", picks = { ud.name }, want = want, have = n, unit = "count", ttl = 300, kind = "skirmish" })
            -- FRONT (2026-12-23, arena medium_2026-12-23/tzar.jsonl: 60 / 40 Banishers and Tzars keep all of their value against Brutes and Tigers at 48k, and beat equal
            -- metal of Banishers, which Banishers alone only draw with): Tzars worth FRAC of our Banishers + FOE_K x the enemy Banishers known, from INC m/s
            local fr, fu = K.FRONT, K.FRONT and UnitDefNames[K.FRONT.UNIT or "corgol"]
            if fu then
                local theirs = 0
                for _, e in ipairs(em and em.mix or {}) do if e.name == ud.name then theirs = e.value end end
                local nf = #(Spring.GetTeamUnitsByDefs(Team(), fu.id) or {})
                local wf = (inc >= (fr.INC or 500) and n >= (fr.FROM_N or 4)) and math.floor(((fr.FRAC or 0.4) * n * Cost(ud.id) + (fr.FOE_K or 0.7) * theirs) / Cost(fu.id)) or 0
                wf = math.min(wf, fr.MAX or 20)
                if S.gWon then wf = math.min(wf, nf) end
                if K.RATE then wf = math.min(wf, nf + math.floor(math.min(room, 1e6) / Cost(fu.id))) end
                if wf > 0 then M.Set("skirmish_front", { prio = 2, tier = "urgent", picks = { fu.name }, want = wf, have = nf, unit = "count", ttl = 300, kind = "skirmish" })
                elseif S.needs.skirmish_front then M.Drop("skirmish_front") end
                if frame - (S.skrLogF or -1e9) >= 1800 and wf + nf > 0 then
                    Spring.Echo(string.format("[REACT] %s %d %s wanted (%d Banishers of ours, theirs worth %.0f), %d there", Clock(frame), wf, fu.name, n, theirs, nf))
                end
            end
            if frame - (S.skrLogF or -1e9) >= 1800 then
                S.skrLogF = frame
                Spring.Echo(string.format("[REACT] %s enemy ground army %.0f known (%s): %d %s wanted, %d there", Clock(frame), foe, em and em.top or "?", want, ud.name, n))
            end
        elseif S.needs.skirmish then M.Drop("skirmish") end
    end
    -- air_deny.lua (macro AIR_DENY): the enemy's fighters shoot our air cons down one after the other
    if mb and mb.airDeny then
        local A = mb.airDeny
        M.Set("airdeny", { prio = 1, tier = "urgent", picks = { A.unit }, want = A.want, have = A.have, unit = "count", ttl = 300, kind = "figs" })
    elseif S.needs.airdeny then M.Drop("airdeny") end
    if C.ANTINUKE and frame - (S.anF or -1e9) >= 60 then
        S.anF = frame
        local A = C.ANTINUKE
        local ud, em = UnitDefNames["cormabm"], mb and mb.enemyModel
        if ud and em then
            local _, _, _, inc = Spring.GetTeamResources(Team(), "metal")
            local plan = WG and WG.AntiNuke and WG.AntiNuke.saviorWant or 1
            local want, why = 0, "no silo seen"
            if em.silos > 0 then want, why = math.max(1, math.min(plan, A.MAX or 6)), em.silos .. " silos known"
            elseif (em.view or 0) < (A.BLIND or 0.3) * (S.anWant and S.anWant > 0 and 1.6 or 1) and (inc or 0) >= (A.BLIND_INC or 900) then want, why = math.min(plan, A.BLIND_N or 2), "their base is not in view"
            -- BLIND1 { INC, FROM } (2026-12-23, game n15: at 450-530 m/s nothing was seen of their base from 14:00, their silo had stood since 10:53): from INC m/s, the
            -- income we would build a silo at ourselves, one Savior (1250 metal) while blind
            elseif A.BLIND1 and (em.view or 0) < (A.BLIND or 0.3) * (S.anWant and S.anWant > 0 and 1.6 or 1) and (inc or 0) >= (A.BLIND1.INC or 400) and frame >= (A.BLIND1.FROM or 18000) then
                want, why = 1, "their base is not in view, one to be safe" end
            -- PART { INC, PER, VIEW, FROM } (2026-12-23, game n71: 50-76% of their base in view, their silo stood unseen from 12:18, none of ours wanted, the missile at
            -- 15:25): less than VIEW of their base seen says nothing about a silo.  From INC m/s one Savior, one more per PER m/s
            local P = A.PART
            if P and em.silos == 0 and (em.view or 0) < (P.VIEW or 0.9) and (inc or 0) >= (P.INC or 500) and frame >= (P.FROM or 18000) then
                local w = math.min(plan, A.MAX or 6, 1 + math.floor((inc - (P.INC or 500)) / (P.PER or 250)))
                if w > want then want, why = w, string.format("no silo seen, but only %.0f%% of their base in view", 100 * (em.view or 0)) end
            end
            local n = #(Spring.GetTeamUnitsByDefs(Team(), ud.id) or {})
            -- (2026-12-23, game n11 19:23-19:39: wanted 2 / 0 / 2 / 0 every few seconds as the view of their base crossed the line) a lower want counts only once it has held for HOLD_S
            if want >= (S.anWant or 0) then S.anLowF = nil
            else
                S.anLowF = S.anLowF or frame
                if frame - S.anLowF < (A.HOLD_S or 60) * 30 then want = S.anWant else S.anLowF = nil end
            end
            mb.antinukeWant = want                                        -- (lab_rules' own Savior rule stands down)
            if want ~= S.anWant then S.anWant = want; Spring.Echo(string.format("[REACT] %s anti-nukes wanted %d: %s, %d there", Clock(frame), want, why, n)) end
            if want > n then M.Set("antinuke", { prio = 1, tier = "urgent", picks = { ud.name }, want = want, have = n, unit = "count", ttl = 300, kind = "antinuke", deadline = em.silos > 0 and 0 or nil })
            elseif S.needs.antinuke then M.Drop("antinuke") end
        end
    end
    -- the silo's builder (macro NUKE open -> mb.nukeOpen): one T2 vehicle con while none is there
    if mb and frame - (S.scF or -1e9) >= 60 then
        S.scF = frame
        local ud = UnitDefNames["coracv"]
        local n = ud and mb.nukeOpen and #(Spring.GetTeamUnitsByDefs(Team(), ud.id) or {}) or 1
        if n == 0 and income >= 300 then M.Set("silocon", { prio = 2, tier = "urgent", picks = { "coracv" }, want = 1, have = 0, unit = "count", ttl = 300, kind = "silocon" })
        elseif S.needs.silocon then M.Drop("silocon") end
    end
    -- the T2 pass's ground cons while the air is theirs (line_transition/band_t2.lua GROUND)
    if mb and mb.bandConShortF and frame - (S.bcF or -1e9) >= 60 then
        S.bcF = frame
        local k = frame - mb.bandConShortF <= 300 and math.min(3, mb.bandConShort or 0) or 0
        if k > 0 then M.Set("bandcon", { prio = 2, tier = "urgent", picks = { "coracv" }, want = mb.bandConHave + k, have = mb.bandConHave, unit = "count", ttl = 300, kind = "bandcon" })
        elseif S.needs.bandcon then M.Drop("bandcon") end
    end
    if C.BOMB_OPEN and frame - (S.boF or -1e9) >= 60 then
        S.boF = frame
        local B = C.BOMB_OPEN
        local ud = UnitDefNames[B.UNIT or "corshad"]
        local em = mb and mb.enemyModel
        if ud and em then
            local _, _, _, inc = Spring.GetTeamResources(Team(), "metal")
            local n = #(Spring.GetTeamUnitsByDefs(Team(), ud.id) or {})
            local aa = em.cls.aaMob + em.cls.aaFix + em.fighters
            local most = (B.AA or 900) + (B.AA_K or 0.4) * n * Cost(ud.id)
            local on
            if S.boOn then on = aa <= 1.5 * most else on = (em.view or 0) >= (B.VIEW or 0.5) and aa <= most and em.cls.eco > 1000 end
            if on ~= (S.boOn or false) then
                S.boOn = on
                Spring.Echo(string.format("[REACT] %s bombers %s: %.0f of AA and fighters known (at most %.0f), %.0f%% of their base seen, %d there", Clock(frame), on and "wanted" or "off", aa, most, 100 * (em.view or 0), n))
            end
            if on then M.Set("bombopen", { prio = 3, picks = { ud.name }, want = math.max(B.MIN or 4, math.min(B.MAX or 16, math.floor((inc or 0) / (B.PER_INC or 25)))), have = n, unit = "count", ttl = 300, kind = "bombopen" })
            elseif S.needs.bombopen then M.Drop("bombopen") end
        end
    end
    if C.AIR2 and frame - (S.air2F or -1e9) >= 60 then S.air2F = frame; M.Air2(frame, C.AIR2, mb) end
    if C.FIGS then
        local F = type(C.FIGS) == "table" and C.FIGS or {}
        local g = state.goal or (mb and mb.goal) or {}
        local ag = g.enemyAirGround or 0
        local pd = UnitDefNames[F.PICK or "corveng"]
        -- T2 FIGHTERS (2026-12-21, user: "Once the t2 air lab gets made just have it make t2 figs they are better than t1"): while a finished T2 air
        -- lab of ours stands, the fighters are PICK2 (Vampires) and at least FLOOR2 of them are wanted, so that lab keeps working (an idle or
        -- unplanned T2 air lab was eaten within a minute: real game 2026-12-21).  PICK2 = false: T1 fighters only, as before.
        local t2lab = false
        local p2 = F.PICK2 ~= false and UnitDefNames[F.PICK2 or "corvamp"]
        local ld2 = UnitDefNames[F.LAB2 or "coraap"]
        if p2 and ld2 and frame - (S.t2AirF or -1e9) >= 150 then
            S.t2AirF = frame
            S.t2Air = false
            for _, uid in ipairs(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), ld2.id) or {}) do
                if not Spring.GetUnitIsBeingBuilt(uid) then S.t2Air = true; break end
            end
        end
        t2lab = p2 and S.t2Air
        if t2lab then pd = p2 end
        -- the floor counts T2 fighters only (eco_sim upgF: with 4.7k of T1 fighters standing a 2.2k floor asked for nothing and the lab was eaten)
        -- FLOOR2_PER / WASPS.PER_INC (a unit per this much metal income) and E_MIN (nothing new under this share of stored energy): 2026-12-22, game 232606 --
        -- 40 Vampires at 5,100 energy each asked for at 2,200 e/s kept the bank at ~5% from 6:30 to 9:00; the eco stood still with metal banked
        local minc, eOK = 1e9, true
        if t2lab then
            local _, _, _, mi = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
            local e, es = Spring.GetTeamResources(Spring.GetMyTeamID(), "energy")
            minc, eOK = mi or 0, not F.E_MIN or (e or 0) >= F.E_MIN * math.max(1, es or 1)
        end
        if t2lab and eOK and not (S.air2 and S.air2.on) then
            local n2 = #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), pd.id) or {})
            M.Set("figs2", { prio = 3, picks = { pd.name }, want = math.min(F.FLOOR2 or 40, F.FLOOR2_PER and math.ceil(minc / F.FLOOR2_PER) or 1e9), have = n2, unit = "count", ttl = 300, kind = "figs" })
        elseif S.needs.figs2 then M.Drop("figs2") end
        -- STUN_FLOOR { N, PER_INC } + WASPS { SHURI, FIGS, MIN_INC, PER_INC, N } (2026-12-23, user: "wasps have less 'stoping power' ... you need enough figs and
        -- shuriken to be able to quickly stop enemy groups before you can start making wasps ... and when you can make tons of them"): Shurikens up to the floor
        -- whatever raid is on; Wasps only from SHURI Shurikens, FIGS fighters and MIN_INC m/s on (off again under half the Shurikens), then many.
        -- Game 20261222_234223: 23-60 Shurikens wanted from 7:30, 8-10 alive until 10:00, while six Wasps (370 metal each, a Shuriken is 58) were made
        local F0 = C.STUN_FLOOR
        local nStun
        if F0 or C.WASPS then nStun = #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), UnitDefNames["corbw"].id) or {}) end
        if F0 and frame >= (F0.FROM or 0) then
            local _, _, _, mi = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
            local want = math.min(F0.N or 16, math.ceil((mi or 0) / (F0.PER_INC or 15)))
            if S.air2 and S.air2.on and S.air2.nW >= 10 then want = math.min(want, C.AIR2.SHURI or 12) end
            if nStun < want then M.Set("stunfloor", { prio = F0.FIRST and nStun < F0.FIRST and 1 or 2, picks = { "corbw" }, want = want, have = nStun, unit = "count", ttl = 300, kind = "stunfloor" })
            elseif S.needs.stunfloor then M.Drop("stunfloor") end
        end
        local W = not C.AIR2 and C.WASPS
        if W and (W.SHURI or W.FIGS or W.MIN_INC) then
            local nf = 0
            for _, nm in ipairs({ "corveng", "corvamp" }) do local d = UnitDefNames[nm]; nf = nf + (d and #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), d.id) or {}) or 0) end
            local on = S.waspOn
            if on then on = nStun >= (W.SHURI or 0) / 2 else on = t2lab and nStun >= (W.SHURI or 0) and nf >= (W.FIGS or 0) and minc >= (W.MIN_INC or 0) and minc < 1e9 end
            if on ~= S.waspOn then
                S.waspOn = on
                Spring.Echo(string.format("[NEED] %s Wasps %s: %d Shurikens, %d fighters", Clock(frame), on and "from now on" or "off", nStun, nf))
            end
            if mb then mb.waspHold = not on end
            if not on then W = false end
        end
        if W and t2lab and eOK and UnitDefNames["corape"] then
            local n = #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), UnitDefNames["corape"].id) or {})
            M.Set("wasps", { prio = 3, picks = { "corape" }, want = math.min(W.N or 12, W.PER_INC and math.ceil(minc / W.PER_INC) or 1e9), have = n, unit = "count", ttl = 300, kind = "wasps" })
        elseif S.needs.wasps then M.Drop("wasps") end
        -- SKY = { K, MAX_S } (2026-12-23, games n50-n54): the fighters are counted against their FIGHTERS too, not only against their Shurikens and bombers.  n54: 339 of enemy
        -- fighters known at 7:00, 791 at 8:00, none of ours; 18 air cons shot down from 8:21 to 9:59 and the bands' crew 20 -> 10; air_deny only answers after three losses.
        -- At most MAX_S seconds of our metal income stands in fighters for it
        local ef, sky = F.SKY and mb and mb.enemyModel and mb.enemyModel.fighters or 0, 0
        if ef > 0 then
            local _, _, _, mi = Spring.GetTeamResources(Spring.GetMyTeamID(), "metal")
            sky = math.min((F.SKY.K or 1.2) * ef, (F.SKY.MAX_S or 10) * (mi or 0))
        end
        if pd and (ag >= (F.MIN or 300) or sky > 0) then
            local fv = CatValue("fighter")
            local want = math.max(sky, math.min((F.MAX or 40) * Cost(pd.id), ag >= (F.MIN or 300) and (F.RATIO or 1.5) * ag or 0))
            local hot = sky > 0 and fv < 0.7 * sky
            M.Set("figs", { prio = hot and 1 or 3, tier = hot and "urgent" or nil, picks = { pd.name }, want = want, have = fv, unit = "value", ttl = 300, kind = "figs" })
            if frame - (S.figLogF or -1e9) >= 1800 then
                S.figLogF = frame
                Spring.Echo(string.format("[NEED] %s figs: enemy air-to-ground %.0f, fighters %.0f -> fighters wanted %.0f, have %.0f", Clock(frame), ag, ef, want, fv))
            end
        elseif S.needs.figs then M.Drop("figs") end
    end
    M.LocatedTick(frame)
    if C.URGENT then
        local ok, n = pcall(UR.Step, frame, S.needs, strat.slotSpine)
        S.urgentLabs = ok and n or 0
    end
    if C.OWED then
        local ok, err = pcall(UR.Owed, frame, C.OWED)
        if not ok and not S.owedErr then S.owedErr = true; Spring.Echo("[OWED] error: " .. tostring(err)) end
    end
    if frame - (S.logF or -1e9) >= C.LOG_EVERY then
        S.logF = frame
        M.Log(frame)
    end
end

-- AIR2: see M.CFG
local LU = VFS.Include("LuaUI/Widgets/bar_framework/lab_util.lua")
function M.Air2(frame, A, mb)
    if not mb then return end
    local team = Team()
    local function Have(nm) local d = UnitDefNames[nm]; return d and #(Spring.GetTeamUnitsByDefs(team, d.id) or {}) or 0 end
    local a = S.air2 or { on = false, fed = 0, bp = 0, nW = 0 }
    S.air2 = a
    local stand, all, bp = 0, 0, 0
    local ours                                                 -- (SPINE: the band's own T2 air lab is the eco's, its build power does not count as fed)
    if A.SPINE then ours = {}; for _, uid in ipairs(mb.spineAir and mb.spineAir.stand or {}) do ours[uid] = true end end
    for _, uid in ipairs(Spring.GetTeamUnitsByDefs(team, UnitDefNames.coraap.id) or {}) do
        all = all + 1
        if not Spring.GetUnitIsBeingBuilt(uid) then stand = stand + 1; bp = bp + (ours and not ours[uid] and 0 or 1) * math.min(A.FULL_BP or 4600, (select(2, LU.Now(uid, team)))) end
    end
    a.bp = a.bp + (bp - a.bp) * math.min(1, (frame - (a.f or frame)) / 900)
    a.f = frame
    local full = A.FULL_BP or 4600
    a.fed = a.bp / ((A.LABS or 4) * full)
    local nb = Have("corban")
    if not a.on and stand > 0 and nb >= (A.FROM_N or 8) then
        a.on = true
        Spring.Echo(string.format("[AIR2] %s mass T2 air from now on: %d Banishers, %d T2 air lab(s)", Clock(frame), nb, stand))
    end
    mb.waspHold, mb.air2On = not a.on, a.on
    -- (SPINE.LEAD_N Banishers: the first spine lab goes up already, its nanos and the spot take 1-2 min)
    if A.SPINE and not a.on and nb >= (A.SPINE.LEAD_N or 5) then mb.airLabsSpine = math.max(1, mb.airLabsSpine or 0) end
    if not a.on then return end
    local nW, nH, nF = Have("corape"), Have("corvamp"), Have("corsent")
    a.nW, a.full = nW, nW >= (A.N or 150)
    local e, es = Spring.GetTeamResources(team, "energy")
    local eOK = (e or 0) >= (A.E_MIN or 0.3) * math.max(1, es or 1)
    local foe = mb.enemyModel and mb.enemyModel.fighters or 0
    -- (our T1 fighters answer theirs too: game wb2 wanted 47 Hawks while 339 T1 fighters were built)
    local vd = UnitDefNames.corveng
    foe = math.max(0, foe - (vd and Have("corveng") * ((vd.metalCost or 0) + (vd.energyCost or 0) / 70) or 0))
    -- (E_GO: the Wasps go on until the energy is nearly gone, E_MIN only holds new labs back: in wb2 they stopped half the time and everything else went on)
    local eGo = (e or 0) >= (A.E_GO or A.E_MIN or 0.3) * math.max(1, es or 1)
    local first, per = A.FIGS_FIRST or 4, A.FIGS_PER or 0.3
    local wantH = math.min(A.FIGS_MAX or 60, math.max(first, math.ceil(per * (nW + 15)), math.ceil((A.FIG_K or 1.2) * foe / 218)))
    local wantW = nH >= first and math.min(A.N or 150, math.floor(nH / per) + 10) or 0
    mb.hawkHold = nH >= wantH or nil
    mb.furyWant = math.min(A.FURY_MAX or 12, math.max(1, math.ceil((A.FURY_PER or 0.1) * (nW + 5))))
    if stand > 0 and eGo then
        M.Set("air2figs", { prio = 2, tier = "urgent", picks = { "corvamp" }, want = wantH, have = nH, unit = "count", ttl = 300, kind = "figs", require = false })
        M.Set("air2wasps", { prio = 2, tier = "urgent", picks = { "corape" }, want = wantW, have = nW, unit = "count", ttl = 300, kind = "wasps", require = false })
    else M.Drop("air2figs"); M.Drop("air2wasps") end
    M.Set("furies", { prio = 2, tier = "urgent", picks = { "corsent" }, want = mb.furyWant, have = nF, unit = "count", ttl = 300, kind = "furies", require = false })
    -- the next lab
    local owed = mb.armyOwedS or 0
    local want = math.max(1, all)
    if all == stand and stand < (A.LABS or 4) and a.bp >= (A.NEXT_FED or 0.7) * stand * full and owed >= (A.OWED_S or 4) then
        a.nextF = a.nextF or frame
        if frame - a.nextF >= 300 then want = stand + 1 end
    else a.nextF = nil end
    -- (nothing takes the army's metal at all: another lab whatever the build power on this one)
    if all == stand and stand < (A.LABS or 4) and eOK and owed >= (A.OWED_MAX or 15) then want = stand + 1 end
    if not A.SPINE then mb.airLabsWanted = want
    else
        -- SPINE { NANOS }: the labs go into the spine, one at a time: the next when each one there has NANOS nanos in reach and the army's metal is still not all spent
        local sa = mb.spineAir or { stand = {}, going = 0 }
        local least, n = nil, #sa.stand
        for _, uid in ipairs(sa.stand) do
            local x, _, z = Spring.GetUnitPosition(uid)
            local c, nd = 0, UnitDefNames.cornanotc
            for _, v in ipairs(x and nd and Spring.GetUnitsInCylinder(x, z, 440, team) or {}) do if Spring.GetUnitDefID(v) == nd.id and not Spring.GetUnitIsBeingBuilt(v) then c = c + 1 end end
            if not least or c < least then least = c end
        end
        stand, all, a.least = n, n + sa.going, least
        want = math.max(1, all)
        if sa.going == 0 and n > 0 and n < (A.LABS or 4) and eOK and (least or 0) >= (A.SPINE.NANOS or 16) and owed >= (A.OWED_S or 4) then a.moreF, a.moreN = frame, n + 1 end
        -- (asked for once, it stays asked for 90 s: a spot takes that long and the energy goes up and down)
        if a.moreN and frame - a.moreF <= 2700 then want = math.max(want, math.min(a.moreN, A.LABS or 4)) end
        mb.airLabsSpine = want
    end
    if frame - (a.logF or -1e9) >= 900 then
        a.logF = frame
        Spring.Echo(string.format("[AIR2] %s Wasps %d of %d, Hawks %d of %d, Furies %d of %d, T2 air labs %d stand, %d in all, %d wanted, %.0f%% of %d full labs fed, %.0f s of army metal unspent%s%s", Clock(frame), nW, wantW, nH, wantH,
            nF, mb.furyWant, stand, all, want, 100 * a.fed, A.LABS or 4, owed, a.least and ", the least fed has " .. a.least .. " nanos in reach" or "", eOK and "" or eGo and ", energy LOW: no new lab" or ", energy LOW: no new T2 air"))
    end
end

-- strategy:Pick: the stance's value-gap rule on the decaying ledger, over the units with a share
local function T1Raider(d)
    if not S.t1r then
        if not byCat then return false end
        S.t1r = {}
        for _, r in ipairs(byCat.raider or {}) do
            local cp = UnitDefs[r.defID] and UnitDefs[r.defID].customParams
            if (cp and tonumber(cp.techlevel) or 1) == 1 then S.t1r[r.defID] = true end
        end
    end
    return S.t1r[d] or false
end
-- (macro UnitDestroyed: a unit of either side died; attackerDefID nil = unknown)
function M.Destroyed(defID, ours, attackerDefID, attackerOurs, frame)
    local T = M.CFG.TRADE
    if not T then return end
    local lost, kill = ours and not attackerOurs and T1Raider(defID), not ours and attackerOurs and attackerDefID and T1Raider(attackerDefID)
    if not (lost or kill) then return end
    local L = S.trade or { lost = 0, kill = 0, f = frame }
    S.trade = L
    local k = math.exp(-(frame - L.f) / 30 / (T.TAU_S or 120))
    L.lost, L.kill, L.f = L.lost * k + (lost and Cost(defID) or 0), L.kill * k + (kill and Cost(defID) or 0), frame
end
local function TradePaused()
    local T, L = M.CFG.TRADE, S.trade
    if not (T and L) then return false end
    local frame = Spring.GetGameFrame()
    if S.tradeOff and frame < S.tradeOff then return true end
    if frame < (T.FROM or 18000) or frame - (S.tradeF or -1e9) < 30 then return false end
    S.tradeF = frame
    local bd = UnitDefNames["corban"]
    local k = math.exp(-(frame - L.f) / 30 / (T.TAU_S or 120))
    local bad = L.lost * k >= (T.MIN or 8000) and L.kill < (T.RATIO or 0.25) * L.lost and bd and #(Spring.GetTeamUnitsByDefs(Team(), bd.id) or {}) >= (T.HOLDERS or 4)
    if bad then
        S.tradeOff = frame + (T.HOLD_S or 90) * 30
        S.tradeN = (S.tradeN or 0) + 1
        Spring.Echo(string.format("[REACT] %s T1 raiders trade badly (%.0f killed for %.0f lost lately): no more of them for %d s (pause %d)", Clock(frame), L.kill * k, L.lost * k, T.HOLD_S or 90, S.tradeN))
    end
    return bad and true or false
end
function M.Pick(st, canBuild, skip, positiveOnly, loader, labID)
    if TradePaused() then
        local cb0 = canBuild
        canBuild = function(d) return not T1Raider(d) and cb0(d) end
    end
    -- HEAVY_FRONT: heavy units only from the front labs (the ones nearest the enemy)
    local noHeavy = labID and S.front and not S.front[labID]
    local heavy = noHeavy and S.heavySet
    if noHeavy and not heavy then
        heavy = {}
        for _, h in ipairs(byCat and byCat.heavy or {}) do heavy[h.defID] = true end
        S.heavySet = heavy
    end
    local cb = function(d)
        local u = st.byDef[d]
        return u ~= nil and (u.share or 0) > 0 and canBuild(d) and not (heavy and heavy[d])
    end
    local d = loader.Pick(st, S.ledger, cb, skip, positiveOnly, nil)
    if d then return d end
    -- (near the unit cap a lab that can make nothing in the mix stays idle: its best raider would be an Incisor -- game 9, 415 -> 551 Incisors at the cap)
    if S.plan and S.plan.info and S.plan.info.capTight then return nil end
    -- KEEP BUSY (eco_sim 2026-11-26, army spend 0.62x the baseline at 16:00): while the mix has moved to a level whose labs are still being built
    -- (Tigers, Demons), a T1 plant could build only the q1 sliver and stood idle.  It makes the best raider it CAN instead; the army budget bucket
    -- (lab_rules StancePick) still limits the spend.
    local rows = byCat and byCat.raider or {}
    for k = #rows, 1, -1 do
        local r = rows[k]
        if canBuild(r.defID) and not (skip and skip[r.defID]) and st.byDef[r.defID] then return r.defID end
    end
    return nil
end
function M.Note(defID, n, loader)
    loader.Note(S.ledger, defID, n)
end
function M.UnitList(st)
    local out = {}
    for _, u in ipairs(st.units) do
        if (u.share or 0) > 0 then out[#out + 1] = { defID = u.defID, share = u.share } end
    end
    return out
end

-- ── located needs (from other modules) -> lab orders ────────────────────────
-- A need with picks / cat and a want becomes WG.LabOrders.Request("need:"..key): n = want - have, where = the need's lab filter.
-- prio 1-2 go at the high tier, the rest normal.  (Builder priority for deadline needs: needs/urgent.lua, phase 3.)
function M.LocatedTick(frame)
    local LO = WG and WG.LabOrders
    if not LO then return end
    for _, key in ipairs(S.order) do
        local n = S.needs[key]
        local picks = n.picks
        if not picks and n.cat then
            picks = {}
            local l = byCat[n.cat] or {}
            for k = #l, 1, -1 do picks[#picks + 1] = l[k].n end          -- best first
        end
        local blocked = false
        for _, a in ipairs(n.after or {}) do if S.needs[a] and not S.needs[a].met then blocked = true end end
        if picks and not blocked then
            local have = 0
            if type(n.have) == "function" then local ok, v = pcall(n.have); have = ok and tonumber(v) or 0 else have = tonumber(n.have) or 0 end
            local short = (n.want or 0) - have
            n.met = short <= 0
            if n.unit == "value" then
                local d = UnitDefNames[picks[1]]
                short = d and math.ceil(short / math.max(1, Cost(d.id))) or 0
            end
            n.short = short
            if short > 0 then
                LO.Request("need:" .. key, { picks = picks, n = short, tier = n.tier or ((n.prio or 9) <= 2 and "high" or "normal"),
                                             where = n.labFilter, budget = n.deadline == nil, require = n.require })
            else
                LO.Drop("need:" .. key)
            end
        end
    end
end

-- the unit side (defence/anchor.lua, through WG.Needs): the guards and which one a new unit belongs to
function M.Guard(key) return GU.Guard(key) end
function M.GuardFor(labID, defID) return GU.GuardFor(labID, defID) end
function M.Guards() return GU.Guards() end
function M.BombWave() return PF.BombWave() end
function M.DragonLabs() return S.dragonLabs or {} end       -- (lab_rules SPINE_DECOYS: the spine's standing Dragon labs; their decoys guard them)

-- ── output ──────────────────────────────────────────────────────────────────
function M.Mix() return S.shares end
function M.Log(frame)
    local m = S.mass
    if not m then return end
    local mixs = {}
    for d, n in pairs(m.mix or {}) do mixs[#mixs + 1] = string.format("%s %d", NameOf(d), n) end
    table.sort(mixs)
    local sh = {}
    for d, s in pairs(S.shares) do sh[#sh + 1] = string.format("%s %.0f%%", NameOf(d), 100 * s) end
    table.sort(sh)
    local air = { S.plan and PF.Describe(S.plan) or "-" }
    local loc = {}
    for _, key in ipairs(S.order) do
        local n = S.needs[key]
        loc[#loc + 1] = string.format("%s p%d short %s%s%s", key, n.prio or 9, tostring(n.short), n.via and (" " .. n.via) or "",
            n.deadline and string.format(" in %ds", math.max(0, (n.deadline - frame) / 30)) or "")
    end
    local hi, sw = UR.Count()
    local lp = {}
    for name, n in pairs(S.labNeed or {}) do lp[#lp + 1] = string.format("%s %d/%d", name, (S.spineLabs and S.spineLabs[name]) or 0, n) end
    table.sort(lp)
    loc[#loc + 1] = "labs " .. (#lp > 0 and table.concat(lp, " ") or "-")
    Spring.Echo(string.format("[NEED] %s mass %d/%d (D %d) B %.0f (%.0f m/s x %ds) mix: %s | shares: %s | flow: %s | located: %s | high %d (labs %d, switches %d)", Clock(frame),
        m.alive, m.target, m.D, m.B, m.rate, M.CFG.HORIZON_S, table.concat(mixs, ", "), table.concat(sh, ", "),
        #air > 0 and table.concat(air, "; ") or "-", #loc > 0 and table.concat(loc, "; ") or "-", hi, S.urgentLabs or 0, sw))
    local A = S.armySlots
    if A then
        Spring.Echo(string.format("[NEED] %s army slots: need %d (%.0f m/s x %ds / %.0f m a unit + head), alive %d", Clock(frame), A.need, A.rate,
            (type(M.CFG.ARMY_SLOTS) == "table" and M.CFG.ARMY_SLOTS.LIFE_S) or 200, A.unitM, A.alive))
    end
end
function M.Last()
    local m = S.mass
    if not m then return nil end
    return { frame = S.frame, target = m.target, alive = m.alive, missing = m.D, budget = m.B, top = m.top, needs = #S.order }
end

return M
