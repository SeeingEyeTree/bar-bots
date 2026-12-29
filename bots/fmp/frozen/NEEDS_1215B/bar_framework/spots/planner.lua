-- bar_framework/spots/planner.lua  (2026-12-10, the Supreme bot: what to build next, by whom and how -- searched, not scripted)
-- User 2026-12-10: "Don't have it be get all t1 mexs get geo get t2 mexs ect. If it is very ordered it is hard to find the best way to do it.
-- Have it be the best way to get more eco is these mexs, or this geo, what is the fastest way to do that ... Or just throwing down a fussion
-- next to a bunch of bp ... Give it all the tools and let it find the best way to spend all the metal as fast as possible and take all the
-- mexs and get them upgraded."
--
-- Every tick (2 Hz) the planner lists every eco OPTION open now and every FREE builder, and scores each (builder, option) pair by the
-- metal-equivalent it adds by a HORIZON (H seconds from now), per second of the builder's time:
--      score = V / (t + T0)          t = eta + build  (eta: walk beyond reach, or a transport flight when faster; build: at the builder's
--                                                      BP plus the nanos in reach)
--   INCOME options (a mex, a T2 mex, a geo, a tidal / solar / wind / fusion, an energy converter):  V = gain x (H - t) - cost
--   CAPACITY options (a nano; the T2 lab, which lets build power go to T2 options): they let us SPEND s more metal-eq per second, and what
--     is spent pays back at the best rate on offer r, so the income they add grows: V = s x r x (H - t)^2 / 2 - cost
--   ASSIST options (pile build power on a big active job, "a fusion next to a bunch of bp"): V = the job's value per second x the time the
--     helper takes off it.
-- Prices: cost = metal x pM + energy x pE; gain = metal + energy x pE.  pM = metal pull over what income + bank can pay (a big bank makes
-- metal cheap, so expensive high-value things go early); pE = the same for energy, / E_PER_M.  With a full bank builder time is what binds,
-- and the score is per builder-second, so the planner piles build power where it pays most.  Nothing is unlocked by finishing anything
-- else: an option is there as soon as some builder can build it.  The pairs are taken best first (one job per builder, one builder per spot).
-- It also sets S.wants: how many cons / T2 cons / transports / rez bots the labs should make -- from the work waiting for them.
--
-- Hooks another module may set on S (2026-12-15, DUEL_v2's spots/duel_eco.lua; unset = the planner as before):
--   S.PlanFilter(b, info, o) -> false: builder b does not take option o (danger, the commander's leash, no expansion into the dark)
--   S.RepSite(kind, b, info) -> x, z: where a repeatable option (solar, nano ...) is built, instead of beside the builder / WorkCentre
--   S.ExtraOptions(opts, frame, taken, cooled): adds options; one with `fixedV` (metal-eq by the horizon) scores V = fixedV - cost
--
--   local PL = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/planner.lua")
--   local P = PL.New(S)  ;  P.Tick(frame)  ;  P.JobEnded(job)
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")
local LOG = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/log.lua")

local M = {}

M.CFG = {
    H            = 300,     -- horizon, seconds: value is what an option adds by then
    PILE_R       = 1500,    -- a capacity option's build time counts the free builders this close (they will pile on: ASSIST)
    PILE_K       = 0.7,
    T0           = 5,       -- seconds added to every builder-time (a job is never free)
    E_PER_M      = 15,      -- energy per metal-equivalent at balance (spending a metal takes ~10-20 energy in what we build)
    BANK_S       = 20,      -- the bank counts as income spread over this many seconds
    PM_MIN = 0.1, PM_MAX = 3,      -- metal price range
    FE_MIN = 0.1, FE_MAX = 5,      -- energy price factor range
    R_MAX        = 0.05,    -- the best payback rate a capacity option assumes, at most (1 / 20 s)
    CAP_PER_TICK = 3,       -- capacity jobs (nanos, the T2 lab) started per tick, at most (they share the same free metal)
    ASSIST_MIN_S = 8,       -- a job with less time left than this gets no helpers
    ASSIST_MAX_ETA = 25,    -- a helper walks at most this long to a job (a long walk is build power lost on the way)
    FLY_MIN_S    = 12,      -- only ask for a flight when the walk is longer than this
    NANO_R       = 380,
    TIDAL_R      = 900,     -- water this close to a builder can take a tidal
    COOL_F       = 20 * 30, -- a site / spot that failed waits this long
    CON_MAX      = 14,
    CON2_MAX     = 20,
    CON2_PER_FREE_M = 40,   -- one more T2 con wanted per this much free metal a second (while T2 work is left)
    TRANS_MAX    = 16,
    HTRANS_MAX   = 4,       -- heavy transports (they lift commanders: 300 BP each, walking at 37 elmos/s)
    AIRCON_MAX   = 4,
    AIRCON_FAR   = 2500,    -- a free spot this far from every ground builder wants an air con
    LAB_ASSIST_S = 30,      -- a builder helps a lab this long, then is planned again
    -- what a wanted unit coming out of a lab one second sooner is worth (metal-eq): its eco by the horizon, per second of delay.  A con
    -- takes a T1 mex every ~40 s (2.3 m/s each); a T2 con a T2 mex every ~60 s (+6.9); a transport flies ~2 builders a minute, each
    -- saving ~30 s of walking (game 8: at 2.5/100 s the air lab made air cons first and there was no transport until 4:00).
    UNIT_RATE    = { con = 2.3 / 40, con2 = 6.9 / 60, aircon = 2.3 / 60, trans = 4 / 60, htrans = 3 / 60, rez = 1 / 60 },
    REZ_MAX      = 12,
    REZ_E_PER    = 15000,   -- tree energy per rez bot worth making
    LOG_EVERY    = 300,     -- frames between [SUP] plan summary rows
    LAB2_MIN_MEX = false,   -- the T2 lab is an option only once this many mexes stand (DUEL_v2: the replay study goes T2 at ~25 held)
    NO_KINDS     = {},      -- kinds never built, e.g. { maker = true, maker2 = true } (BANSHEE_DROP, user 2026-12-11: "never build a energy
                            -- converter that is a wast of time"); a converter kind listed here also stops setting energy's price floor
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local INCOME = { mex = true, mex2 = true, geo = true, geo2 = true, tidal = true, solar = true, advsolar = true, wind = true,
                 fusion = true, maker = true, maker2 = true }

function M.New(S)
    local C = M.CFG
    local P = { cool = {}, lastLog = -1e9, assigned = 0 }

    local function defStat(def)
        local d = UnitDefs[def]
        return d.metalCost or 0, d.energyCost or 0, d.buildTime or 1
    end

    -- the best energy -> metal converter we could build: the floor of energy's worth (a converter turns surplus energy into metal)
    local convEff
    local function bestConv()
        if convEff then return convEff end
        convEff = 0
        for _, kind in ipairs({ "maker", "maker2" }) do
            if not C.NO_KINDS[kind] then
                for _, f in ipairs({ "arm", "cor" }) do
                    local def = CAT.DefFor(kind, f)
                    local cp = def and UnitDefs[def].customParams or {}
                    local eff = tonumber(cp.energyconv_efficiency)
                    if eff and eff > convEff then convEff = eff end
                end
            end
        end
        return convEff
    end

    local function prices()
        local m, e = S.res.m, S.res.e
        local supM = m.inc + m.cur / C.BANK_S
        local supE = e.inc + e.cur / C.BANK_S
        local pM = clamp((m.pull + 1) / math.max(supM, 1), C.PM_MIN, C.PM_MAX)
        -- energy demand without the converters (they only burn surplus; counting them made energy look short and built more of it)
        local demandE = math.max(0, e.pull - (S.makerCap or 0))
        local floor = math.max(C.FE_MIN, bestConv() * C.E_PER_M)
        local fE = clamp(((demandE + 1) / math.max(supE, 1)) ^ 2, floor, C.FE_MAX)
        if e.cur > 0.8 * e.stor then fE = floor end
        -- surplus energy nobody uses (what new converters can take)
        S.surplusE = math.max(0, e.inc - demandE - (S.makerCap or 0)) + ((e.cur > 0.8 * e.stor) and e.cur / C.BANK_S or 0)
        return pM, fE / C.E_PER_M, fE, supM
    end

    -- income per second of a def: metal, energy (both may be negative: upkeep, conversion)
    local function incomeOf(def, worth)
        local d = UnitDefs[def]
        local cp = d.customParams or {}
        local gM, gE = 0, (d.energyMake or 0) - (d.energyUpkeep or 0)
        if (d.extractsMetal or 0) > 0 then gM = (worth or 0) * d.extractsMetal end
        if (d.tidalGenerator or 0) > 0 then gE = gE + (Game.tidal or 0) end
        if (d.windGenerator or 0) > 0 then gE = gE + math.min(d.windGenerator, ((Game.windMin or 0) + (Game.windMax or 0)) / 2) end
        local cap, eff = tonumber(cp.energyconv_capacity), tonumber(cp.energyconv_efficiency)
        if cap and eff then gM, gE = gM + cap * eff, gE - cap end
        gM = gM + (d.metalMake or 0) - (d.metalUpkeep or 0)
        return gM, gE
    end

    -- builders with no job; rez bots join as helpers only (they repair a build; 200 BP each) while energy floats or the trees are gone
    local function freeBuilders(fE)
        local out, assistOnly = {}, {}
        local classes = { "commander", "con", "con2", "aircon" }
        local floor = math.max(C.FE_MIN, bestConv() * C.E_PER_M)
        if fE <= floor * 1.2 or (S.treeEnergy or 0) <= 0 then classes[#classes + 1] = "rez" end
        for _, cls in ipairs(classes) do
            for _, u in ipairs(S.byClass[cls] or {}) do
                local info = S.units[u]
                if info and info.built and not S.tasks.Busy(u) and not Spring.GetUnitTransporter(u) then
                    out[#out + 1] = u
                    if cls == "rez" then assistOnly[u] = true end
                end
            end
        end
        return out, assistOnly
    end

    -- the place with the most build power (nanos) on our side: where a fusion goes
    local function bpCentre()
        local best, bn = nil, -1
        for _, n in ipairs(S.byClass.nano or {}) do
            local u = S.units[n]
            if u and u.built then
                local c = S.NanosNear(u.x, u.z, C.NANO_R * 1.6)
                if c > bn then best, bn = u, c end
            end
        end
        if best then return best.x, best.z end
        return S.base.x, S.base.z
    end

    function P.Tick(frame)
        local pM, pE, fE, supM = prices()
        S.pM, S.pE, S.fE = pM, pE, fE
        local free, assistOnly = freeBuilders(fE)
        local convLeft = S.surplusE or 0       -- surplus energy left for converters started this tick
        local active = S.tasks.Active()
        local tk = {}
        for _, j in ipairs(active) do if j.key then tk[j.key] = true end end
        local map = S.map
        local opts = {}
        local function cooled(k) return (P.cool[k] or 0) < frame end

        for _, s in ipairs(map.mex) do
            if s.ours and not tk["mex:" .. s.i] and cooled("mex:" .. s.i) then
                if s.state == "free" then
                    opts[#opts + 1] = { key = "mex:" .. s.i, kind = "mex", alt = "mex2", x = s.x, z = s.z, spot = s, worth = s.worth }
                elseif s.state == "t1" then
                    opts[#opts + 1] = { key = "mex:" .. s.i, kind = "mex2", upgrade = true, x = s.x, z = s.z, spot = s, worth = s.worth }
                end
            end
        end
        for _, g in ipairs(map.geo) do
            if g.ours and not tk["geo:" .. g.i] and cooled("geo:" .. g.i) then
                if g.state == "free" then
                    opts[#opts + 1] = { key = "geo:" .. g.i, kind = "geo", alt = "geo2", x = g.x, z = g.z, spot = g }
                elseif g.state == "t1" then
                    opts[#opts + 1] = { key = "geo:" .. g.i, kind = "geo2", upgrade = true, x = g.x, z = g.z, spot = g }
                end
            end
        end
        local haveLab2 = (S.count.lab2 or 0) > 0
        local wantLab2 = not haveLab2 and not tk["lab2"] and cooled("lab2")
        if C.LAB2_MIN_MEX and ((S.builtSpots.t1 or 0) + (S.builtSpots.t2 or 0)) < C.LAB2_MIN_MEX then wantLab2 = false end
        if (S.count.airlab or 0) == 0 and S.openerDone and not tk["airlab"] and cooled("airlab") then
            opts[#opts + 1] = { key = "airlab", kind = "airlab", x = S.base.x, z = S.base.z, near = true, facing = S.LabFacing() }
        end
        local fx, fz = bpCentre()
        if S.ExtraOptions then S.ExtraOptions(opts, frame, tk, cooled) end

        -- the best payback on offer, per metal-eq spent (r) and per build unit (mPerBP): what capacity options are worth
        local r1, mPer1, r2, mPer2 = 0, 0.03, 0, 0.03
        do
            local function rate(def, worth, oldDef)
                local cm, ce, bt = defStat(def)
                local gm, ge = incomeOf(def, worth)
                if oldDef then local om, oe = incomeOf(oldDef, worth); gm, ge = gm - om, ge - oe end
                local eq = cm + ce / C.E_PER_M
                return (gm + ge * pE) / math.max(eq, 1), eq / math.max(bt, 1)
            end
            local mex1, mex2 = CAT.DefFor("mex", "arm"), CAT.DefFor("mex2", "arm")
            for _, s in ipairs(map.mex) do
                if s.ours then
                    if s.state == "free" and mex1 then
                        local r, m = rate(mex1, s.worth); if r > r1 then r1, mPer1 = r, m end
                    end
                    if (s.state == "free" or s.state == "t1") and mex2 then
                        local r, m = rate(mex2, s.worth, s.state == "t1" and mex1 or nil); if r > r2 then r2, mPer2 = r, m end
                    end
                end
            end
            r1, r2 = math.min(r1, C.R_MAX), math.min(r2, C.R_MAX)
        end
        local freeM = math.max(0, supM - S.res.m.exp)
        -- T1 work left (metal-eq): free spots for T1 mexes.  If it cannot absorb the free metal over the horizon, the T2 lab is measured
        -- against nothing (that metal would float), not against the T1 rate.
        local w1 = 0
        do
            local mex1 = CAT.DefFor("mex", "arm")
            if mex1 then
                local cm, ce = defStat(mex1)
                for _, s in ipairs(map.mex) do if s.ours and s.state == "free" then w1 = w1 + cm + ce / C.E_PER_M end end
            end
        end
        local idleFrac = (S.nanoIdleBP or 0) / math.max(S.nanoBP or 1, 1)     -- idle nanos (a walking builder is not idle capacity)

        local pairs_ = {}
        local function add(b, o, def, t, eta, method, V, cm, ce, dvdt)
            if V <= 0 then return end
            pairs_[#pairs_ + 1] = { b = b, o = o, def = def, t = t, eta = eta, method = method, v = V, score = V / (t + C.T0),
                                    cm = cm, ce = ce, dvdt = dvdt }
        end

        local function evalPair(b, o, def)
            if C.NO_KINDS[o.kind] then return end
            local info = S.units[b]
            if S.PlanFilter and S.PlanFilter(b, info, o) == false then return end
            local bd = UnitDefs[info.def]
            local reach = (bd.buildDistance or 128)
            local speed = math.max(1, bd.speed or 30)
            local cm, ce, bt = defStat(def)
            local d = D(info.x, info.z, o.x, o.z)
            local walk = math.max(0, d - reach) / speed
            if o.spot and o.spot.noWalk and o.spot.noWalk[info.def] and not bd.canFly then walk = math.huge end
            local eta, method = walk, "walk"
            if walk > C.FLY_MIN_S and not bd.canFly then
                local fly = S.logistics.FlyEta(b, o.x, o.z)
                if fly and fly < walk then eta, method = fly, "fly" end
            end
            local bp = (bd.buildSpeed or 100) + 0.8 * S.NanoBP(o.x, o.z, C.NANO_R)
            if o.capacity then         -- the free builders near it will pile on (assist options)
                for _, f in ipairs(free) do
                    if f ~= b then
                        local fi = S.units[f]
                        if fi and D(fi.x, fi.z, o.x, o.z) < C.PILE_R then bp = bp + C.PILE_K * (UnitDefs[fi.def].buildSpeed or 0) end
                    end
                end
            end
            local t = eta + bt / math.max(bp, 1)
            if t ~= t or t == math.huge then return end
            local cost = cm * pM + ce * pE
            local kind = o.kind
            if kind == "maker" or kind == "maker2" then
                -- a converter is worth the surplus energy it can take (that energy is otherwise wasted)
                local cp = UnitDefs[def].customParams or {}
                local cap, eff = tonumber(cp.energyconv_capacity) or 0, tonumber(cp.energyconv_efficiency) or 0
                local use = math.min(cap, convLeft)
                local g = use * eff
                if g <= 0 then return end
                add(b, o, def, t, eta, method, g * (C.H - t) - cost, cm, ce, g)
                pairs_[#pairs_].convUse = use
            elseif INCOME[kind] then
                local gm, ge = incomeOf(def, o.worth)
                if o.upgrade and o.spot and S.units[o.spot.uid] then
                    local om, oe = incomeOf(S.units[o.spot.uid].def, o.worth)
                    gm, ge = gm - om, ge - oe
                end
                local g = gm + ge * pE
                if g <= 0 then return end
                add(b, o, def, t, eta, method, g * (C.H - t) - cost, cm, ce, g)
            elseif kind == "nano" then
                -- more build power is worth what it lets us spend; idle build power already there takes that work first
                local s = math.min((UnitDefs[def].buildSpeed or 0) * math.max(mPer1, mPer2), freeM) * math.max(0, 1 - 2 * idleFrac)
                local sr = s * math.max(r1, r2)
                add(b, o, def, t, eta, method, sr * (C.H - t) ^ 2 / 2 - cost, cm, ce, sr * (C.H - t))
            elseif kind == "lab2" then
                -- the free metal it lets us spend on T2 options; the part T1 work could absorb is measured against the T1 rate
                local absorb = math.min(1, w1 / math.max(1, freeM * math.max(1, C.H - t)))
                local gainR = r2 * (1 - absorb) + math.max(0, r2 - r1) * absorb
                local sr = freeM * gainR
                add(b, o, def, t, eta, method, sr * (C.H - t) ^ 2 / 2 - cost, cm, ce, sr * (C.H - t))
            elseif kind == "airlab" then
                add(b, o, def, t, eta, method, (S.wants and S.wants.trans or 0) > 0 and 5000 or 0, cm, ce, 50)
            elseif o.fixedV then
                add(b, o, def, t, eta, method, o.fixedV - cost, cm, ce, nil)
            end
        end

        local repKinds = { "tidal", "solar", "advsolar", "wind", "fusion", "maker", "maker2", "nano" }
        for _, b in ipairs(free) do
            local info = S.units[b]
            for _, o in ipairs(assistOnly[b] and {} or opts) do
                local def = CAT.Def(o.kind, info.def)
                if def then evalPair(b, o, def) end
                if o.alt then                                   -- a T2 builder may put a T2 mex / geo straight on a free spot
                    local d2 = CAT.Def(o.alt, info.def)
                    if d2 then evalPair(b, { key = o.key, kind = o.alt, x = o.x, z = o.z, spot = o.spot, worth = o.worth }, d2) end
                end
            end
            local inWater = S.IsWaterAt(info.x, info.z)
            -- the T2 lab: at the base, or beside this builder when it stands on our half (no long walk to a fixed spot)
            if wantLab2 and not assistOnly[b] then
                local def = CAT.Def("lab2", info.def)
                if def then
                    local m = S.map
                    local mine = (info.x - m.hx) ^ 2 + (info.z - m.hz) ^ 2 <= (info.x - m.ex) ^ 2 + (info.z - m.ez) ^ 2
                    local sx, sz = S.base.x, S.base.z
                    if mine and not inWater then sx, sz = info.x, info.z end
                    evalPair(b, { key = "lab2", kind = "lab2", x = sx, z = sz, near = true, facing = S.LabFacing(), capacity = true }, def)
                end
            end
            for _, kind in ipairs(assistOnly[b] and {} or repKinds) do
                local def = CAT.Def(kind, info.def)
                if def and cooled(kind .. ":" .. b) then
                    local o
                    if kind == "tidal" then
                        local ws = S.WaterNear(info.x, info.z, C.TIDAL_R, UnitDefs[def].minWaterDepth or 20)
                        if ws then o = { key = "tidal:" .. b, kind = "tidal", x = ws.x, z = ws.z, rep = true, water = true } end
                    elseif kind == "fusion" then
                        o = { key = "fusion:" .. b, kind = "fusion", x = fx, z = fz, rep = true, near = true }
                    elseif kind == "nano" then
                        local wx, wz = S.WorkCentre()
                        if S.RepSite then local rx, rz = S.RepSite(kind, b, info); if rx then wx, wz = rx, rz end end
                        o = { key = "nano:" .. b, kind = "nano", x = wx, z = wz, rep = true, near = true, capacity = true }
                    elseif not inWater then
                        local rx, rz = info.x, info.z
                        if S.RepSite then local sx, sz = S.RepSite(kind, b, info); if sx then rx, rz = sx, sz end end
                        o = { key = kind .. ":" .. b, kind = kind, x = rx, z = rz, rep = true, near = true }
                    end
                    if o then evalPair(b, o, def) end
                end
            end
            -- ASSIST: pile on a big active job
            local bd = UnitDefs[info.def]
            local bpB = bd.buildSpeed or 100
            for _, j in ipairs(active) do
                if j.dvdt and j.dvdt > 0 and j.builder ~= b and (j.state == "build") and #(j.helpers or {}) < 8
                   and (j.uid or not assistOnly[b]) then
                    local jd = UnitDefs[j.def]
                    local prog = 0
                    if j.uid and Spring.ValidUnitID(j.uid) then local _, _, _, _, pr = Spring.GetUnitHealth(j.uid); prog = pr or 0 end
                    local bpJ = S.BuildPowerAt(j.x, j.z, j.builder)
                    for _, h in ipairs(j.helpers or {}) do local hi = S.units[h]; if hi then bpJ = bpJ + (UnitDefs[hi.def].buildSpeed or 0) end end
                    local work = (1 - prog) * (jd.buildTime or 0)
                    local rem = work / math.max(bpJ, 1)
                    if rem > C.ASSIST_MIN_S then
                        local eta = math.max(0, D(info.x, info.z, j.x, j.z) - (bd.buildDistance or 128)) / math.max(1, bd.speed or 30)
                        if eta < rem * 0.7 and eta <= C.ASSIST_MAX_ETA then
                            local w2 = math.max(0, work - bpJ * eta)
                            local tWith = w2 / (bpJ + bpB)
                            local saved = w2 / bpJ - tWith
                            local o = { key = "assist:" .. j.id, kind = "assist", job = j, x = j.x, z = j.z, rep = true }
                            add(b, o, j.def, eta + tWith, eta, "walk", j.dvdt * saved, 0, 0, nil)
                        end
                    end
                end
            end
        end
        -- LAB ASSIST: a free builder guards a lab that is making a wanted unit (the unit comes sooner)
        do
            local guards = {}
            for _, j in ipairs(active) do if j.guard then guards[j.guard] = (guards[j.guard] or 0) + 1 end end
            for _, lab in ipairs(S.byClass.lab or {}) do
                local li = S.units[lab]
                local q = li and li.built and Spring.GetFactoryCommands(lab, 1)
                local cmd = type(q) == "table" and q[1]
                local kind = cmd and cmd.id < 0 and CAT.KindOf(-cmd.id)
                if kind == "vcon" then kind = "con" end
                local rate = kind and C.UNIT_RATE[kind]
                if rate and ((S.wants or {})[kind] or 0) + 1 > 0 then
                    local labBP = UnitDefs[li.def].buildSpeed or 100
                    local nearBP = labBP + S.NanoBP(li.x, li.z, C.NANO_R)
                    for _, b in ipairs(free) do
                        local info = S.units[b]
                        local bd = UnitDefs[info.def]
                        if not assistOnly[b] and (guards[lab] or 0) < 4 then
                            local bpB = bd.buildSpeed or 100
                            local eta = math.max(0, D(info.x, info.z, li.x, li.z) - (bd.buildDistance or 128)) / math.max(1, bd.speed or 30)
                            if eta < 20 then
                                local frac = bpB / (nearBP + bpB * (1 + (guards[lab] or 0)))
                                local dvdt = rate * (C.H - eta)
                                local V = dvdt * frac * C.LAB_ASSIST_S
                                local o = { key = "labassist:" .. lab .. ":" .. b, kind = "labassist", lab = lab, x = li.x, z = li.z, rep = true }
                                add(b, o, li.def, eta + C.LAB_ASSIST_S, eta, "walk", V, 0, 0, nil)
                            end
                        end
                    end
                end
            end
        end
        table.sort(pairs_, function(a, b) return a.score > b.score end)

        -- budget: what the jobs not yet started will draw against what the income + bank can pay
        local r = S.res
        local spendM = (r.m.inc + r.m.cur / C.BANK_S) * 1.3 - (S.armyReserveM or 0)   -- (the army module's labs: what they will draw next)
        local useM = r.m.exp
        for _, j in ipairs(active) do if not j.uid then useM = useM + (j.rateM or 0) end end

        local usedB, usedK, started, capN = {}, {}, 0, 0
        local top = {}
        for _, p in ipairs(pairs_) do
            if not usedB[p.b] and not usedK[p.o.key] then
                local dur = math.max(5, p.t)
                local rateM = p.cm / dur
                local isCap = p.o.capacity
                local fits = (p.cm <= 120 or useM + rateM <= spendM) and (not isCap or capN < C.CAP_PER_TICK)
                    and (not p.convUse or p.convUse <= convLeft)
                if fits then
                    local job
                    if p.o.kind == "assist" then
                        if not p.o.job.ended then S.tasks.Assist(p.o.job, p.b); job = p.o.job end
                    elseif p.o.kind == "labassist" then
                        job = S.tasks.StartGuard({ key = p.o.key, kind = "labassist", def = p.def, x = p.o.x, z = p.o.z, builder = p.b,
                                                   method = "walk" }, p.o.lab, C.LAB_ASSIST_S)
                    else
                        job = P.Make(p, frame)
                    end
                    if job then
                        if p.convUse then convLeft = convLeft - p.convUse end
                        if p.o.kind ~= "assist" and p.o.kind ~= "labassist" then
                            job.rateM, job.dvdt = rateM, p.dvdt
                            useM = useM + rateM
                        end
                        if isCap then capN = capN + 1 end
                        usedB[p.b] = true
                        if not p.o.rep then usedK[p.o.key] = true end
                        started = started + 1
                        if p.method == "walk" and p.eta > C.FLY_MIN_S then
                            if S.units[p.b] and S.units[p.b].cls == "commander" then
                                S.flyDemandCom = (S.flyDemandCom or 0) + 1
                            else
                                S.flyDemand = (S.flyDemand or 0) + 1
                            end
                        end
                        if #top < 8 then
                            top[#top + 1] = string.format("%s:%s(%s %.0fs v%.0f)", p.o.kind, UnitDefs[p.def].name, p.method, p.t, p.v)
                        end
                    end
                end
            end
        end
        P.assigned = P.assigned + started

        -- what the labs should make: from the work that is waiting
        local freeSpots, t1Spots, farFree = 0, 0, 0
        for _, s in ipairs(map.mex) do
            if s.ours and s.state == "free" then
                freeSpots = freeSpots + 1
                local near = false
                for _, cls in ipairs({ "commander", "con", "con2" }) do
                    for _, u in ipairs(S.byClass[cls] or {}) do
                        local i = S.units[u]
                        if i and D(i.x, i.z, s.x, s.z) < C.AIRCON_FAR then near = true; break end
                    end
                    if near then break end
                end
                if not near then farFree = farFree + 1 end
            end
            if s.ours and s.state == "t1" then t1Spots = t1Spots + 1 end
        end
        local geoWork = 0
        for _, g in ipairs(map.geo) do if g.ours and g.state ~= "t2" then geoWork = geoWork + 1 end end
        local cons, con2 = (S.count.con or 0), (S.count.con2 or 0)
        S.flyDemand = (S.flyDemand or 0) * 0.9
        S.flyDemandCom = (S.flyDemandCom or 0) * 0.95
        local work2 = t1Spots + freeSpots + geoWork
        local con2Want = 0
        if haveLab2 and work2 > 0 then
            con2Want = math.ceil(work2 / 3) + math.floor(freeM / C.CON2_PER_FREE_M)
        end
        S.wants = {
            con   = math.max(0, math.min(C.CON_MAX, math.ceil(freeSpots / 2)) - cons),
            con2  = math.max(0, math.min(C.CON2_MAX, con2Want) - con2),
            htrans = math.max(0, math.min(C.HTRANS_MAX, math.floor(S.flyDemandCom / 2)) - (S.count.htrans or 0)),
            trans = math.max(0, math.min(C.TRANS_MAX, 2 + math.ceil((cons + con2) / 2) + math.floor(S.flyDemand)) - (S.count.trans or S.count.transport or 0)),
            aircon = math.max(0, math.min(C.AIRCON_MAX, math.ceil(farFree / 4)) - (S.count.aircon or 0)),
            rez   = math.max(0, math.min(C.REZ_MAX, math.floor((S.treeEnergy or 0) / C.REZ_E_PER)) - (S.count.rez or 0)),
        }

        if frame - P.lastLog >= C.LOG_EVERY or (started > 0 and LOG.On("PLAN")) then
            P.lastLog = frame
            S.log(string.format("[SUP] plan %s free %d pairs %d started %d pM %.2f fE %.2f r1 %.4f r2 %.4f freeM %.0f want con %d con2 %d trans %d rez %d | %s",
                S.Clock(frame), #free, #pairs_, started, pM, fE, r1, r2, freeM, S.wants.con, S.wants.con2, S.wants.trans, S.wants.rez,
                table.concat(top, " ")))
        end
    end

    -- turn a chosen pair into a job (site found here)
    function P.Make(p, frame)
        local o, def, b = p.o, p.def, p.b
        local x, z, facing = o.x, o.z, o.facing or 0
        if o.rep or o.near then
            local site = S.FindSite(def, o.x, o.z, { water = o.water, facing = facing, maxR = o.water and 500 or 700 })
            if not site then
                P.cool[(o.rep and (o.kind .. ":" .. b)) or o.key] = frame + C.COOL_F
                return nil
            end
            x, z = site.x, site.z
        end
        local job = { key = o.key, kind = o.kind, def = def, x = x, z = z, facing = facing, builder = b, method = p.method,
                      eta = p.eta, build = p.t - p.eta, spot = o.spot, rep = o.rep }
        if o.upgrade and o.spot then
            job.oldUid = o.spot.uid
            job.reclaimFirst = o.spot.needReclaim
        end
        return S.tasks.Start(job)
    end

    function P.JobEnded(job)
        if job.state == "failed" then
            if job.rep then
                P.cool[job.kind .. ":" .. job.builder] = S.frame + C.COOL_F
            elseif job.key then
                P.cool[job.key] = S.frame + C.COOL_F
            end
            if job.spot and (job.kind == "mex2" or job.kind == "geo2") and job.oldUid and tostring(job.why):sub(1, 13) == "order dropped" then
                job.spot.needReclaim = true            -- the T2 one would not go on top of the T1 one: reclaim it first next time
            elseif job.spot and job.method == "walk" and tostring(job.why):sub(1, 13) == "order dropped" then
                -- the engine dropped a walk to this spot: this kind of builder cannot get there on foot (cliffs / water); fly it or let
                -- another kind of builder try
                local bdef = Spring.GetUnitDefID(job.builder)
                if bdef then job.spot.noWalk = job.spot.noWalk or {}; job.spot.noWalk[bdef] = true end
            end
            S.log(string.format("[SUP] job failed %s %s by %d (%s %s) at %.0f,%.0f: %s", job.kind or "?",
                UnitDefs[job.def] and UnitDefs[job.def].name or "?", job.builder,
                (Spring.GetUnitDefID(job.builder) and UnitDefs[Spring.GetUnitDefID(job.builder)].name) or "?", job.method or "?",
                job.x or 0, job.z or 0, tostring(job.why)))
        end
    end

    return P
end

return M
