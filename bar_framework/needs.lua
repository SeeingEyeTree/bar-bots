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

M.CFG = {
    MASS_N          = 500,     -- user: "keep the highest quality ~500 (this number is arbitrary) raiding units on the field"
    MASS_CAP_FRAC   = 0.6,     -- ... at most this share of the unit cap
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
    FIGS            = false,
    MASS_ONLY       = nil,     -- (2026-12-21) a unit name: from MASS_ONLY_FROM (frame) the whole mass share is that unit (a machinery test)
    MASS_ONLY_FROM  = nil,
    CONTEST         = false,   -- (2026-12-16) { UNIT, RAID_FRAC, FROM_FRAME }: the contest group's unit from the eco window on (see Tick)   -- (2026-12-16) fighters vs the enemy air-to-ground units seen (see Tick)
    URGENT          = true,    -- needs/urgent.lua: HIGH builder priority on the labs + nanos building a deadline need (the user's overdraw)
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
    local kd = dt > 0 and math.exp(-dt / C.D_TAU_S) or 0
    S.Dsm = S.Dsm and (S.Dsm * kd + D * (1 - kd)) or D
    local Dsolve = math.max(math.floor(S.Dsm + 0.5), math.ceil(C.FLOOR_FRAC * target))
    -- THE FLOW (needs/portfolio.lua): mass first; once it can be met, the extra over the bombing run / the heavy push / Dragons by the ladder
    local mb = WG and WG.MetalBot
    local P = PF.Step{ frame = frame, rate = rate, income = income, bank = state.metal and state.metal.cur or 0, H = H, byCat = byCat,
                       LabCost = LabCost, Count = Count, CatCount = CatCount, Dmass = Dsolve, goal = state.goal or (mb and mb.goal),
                       bomb = state.bomb or (mb and mb.bomb), pushTrade = mb and mb.pushTrade, massTarget = target,
                       dragonLabs = S.dragonLabs and #S.dragonLabs or 0, capFrac = state.capFrac, Dfloor = math.ceil(C.FLOOR_FRAC * target) }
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
        local frac = K.RAID_FRAC or 0.2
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
        if K.DEF_FRAC and S.contestOn then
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
    -- a shown level the mix dropped this tick keeps a sliver (its lab stays planned through the hysteresis)
    for d in pairs(S.shown) do if not shares[d] then shares[d] = 0.01 end end
    S.shares, S.mass = shares, { target = target, alive = alive, D = D, B = rate * H * P.mass.frac, mix = P.mass.mix, rate = rate }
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
        if t2lab then
            local n2 = #(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), pd.id) or {})
            M.Set("figs2", { prio = 3, picks = { pd.name }, want = F.FLOOR2 or 40, have = n2, unit = "count", ttl = 300, kind = "figs" })
        elseif S.needs.figs2 then M.Drop("figs2") end
        if pd and ag >= (F.MIN or 300) then
            local fv = CatValue("fighter")
            local want = math.min((F.MAX or 40) * Cost(pd.id), (F.RATIO or 1.5) * ag)
            M.Set("figs", { prio = 3, picks = { pd.name }, want = want, have = fv, unit = "value", ttl = 300, kind = "figs" })
            if frame - (S.figLogF or -1e9) >= 1800 then
                S.figLogF = frame
                Spring.Echo(string.format("[NEED] %s figs: enemy air-to-ground %.0f -> fighters wanted %.0f, have %.0f", Clock(frame), ag, want, fv))
            end
        elseif S.needs.figs then M.Drop("figs") end
    end
    M.LocatedTick(frame)
    if C.URGENT then
        local ok, n = pcall(UR.Step, frame, S.needs, strat.slotSpine)
        S.urgentLabs = ok and n or 0
    end
    if frame - (S.logF or -1e9) >= C.LOG_EVERY then
        S.logF = frame
        M.Log(frame)
    end
end

-- strategy:Pick: the stance's value-gap rule on the decaying ledger, over the units with a share
function M.Pick(st, canBuild, skip, positiveOnly, loader, labID)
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
end
function M.Last()
    local m = S.mass
    if not m then return nil end
    return { frame = S.frame, target = m.target, alive = m.alive, missing = m.D, budget = m.B, top = m.top, needs = #S.order }
end

return M
