-- bar_framework/spots/duel_eco.lua  (2026-12-15, DUEL_v2: the eco side of a normal-map 1v1 on top of the spots planner; runtime EXTRA)
-- The replay study (knowledge/bar_play/README.md) in planner terms:
--   * "Metal comes from territory" and "protect cons and eco: the losses are lopsided" (winners lose 1 con at 5-10 min, losers 3): an
--     option where an armed enemy reaches (intel threat grid + where our units died lately) is never taken (S.PlanFilter), and a con or the
--     commander with an armed enemy close drops its job and runs to safety (Fast, 6 Hz).
--   * "Never expand alone into the dark": a spot past our front (S.frontProg, the main army's hold point) + DARK_MARGIN is taken only while
--     we can see it (LOS / radar).
--   * "Static defence pays at this level, and only next to mexes": LLTs 150-260 elmos from contested mexes at 0.2-0.6 of the way across,
--     and a radar over the forward mexes (S.ExtraOptions: options with a fixed value the planner scores like any other).
--   * "The commander stays home": after the opener the commander takes options within COM_LEASH of the base only.
--   * Energy and nanos at home: solars round a point behind the base, nanos at the labs (S.RepSite).
--   * Builder priority (user 2026-12-15): the commander LOW, cons on expansion jobs (mex / LLT / radar) HIGH.
-- Publishes S.Prog(x, z) (0 = our start, 1 = the enemy's), S.Danger(x, z), S.duelStats.  Rows: [DUEL] each minute (duel_report.py).
-- Needs the army (spots/army/army.lua) for the enemy picture: without it, danger is our recent losses only.
--
--   runtime: EXTRA = { "duel_eco" }, duel_eco = { ...CFG overrides }
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")
local LOG = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/log.lua")

local M = {}

M.CFG = {
    COM_LEASH    = 1300,      -- the commander's options lie within this of the base (once the opener lets it go)
    COM_MAX_PROG = 0.22,      -- ... and no further across than this
    DANGER_PAD   = 220,       -- an option is unsafe inside an armed enemy's reach + this
    DEATH_R      = 450,       -- ... or within this of where one of ours died ...
    DEATH_S      = 40,        -- ... in the last this many seconds
    MIN_FRONT    = 0.30,      -- S.frontProg is at least this (before the army has a hold point)
    DARK_MARGIN  = 0.12,      -- a spot further across than front + this needs LOS / radar on it
    FLEE_PAD     = 300,       -- a builder runs when an armed enemy's reach + this covers it ...
    FLEE_SAFE    = 2.0,       -- ... unless our armed units within FLEE_HELP_R are worth this x the threat
    FLEE_HELP_R  = 700,
    FLEE_S       = 8,         -- run for at least this long (and while the threat stays)
    COM_FLEE_V   = 350,       -- the commander runs only from a threat worth more than this (it has 3k hp and a D-gun)
    GUARD = {
        FROM = 0.20, TO = 0.62,    -- mexes this far across get an LLT
        COVER = 320,               -- ... when no armed building of ours stands this close
        AHEAD = 170,               -- the LLT goes this far from the mex toward the enemy
        MEX_R = 450,               -- it covers our mexes this close
        H = 300,                   -- value = covered income x H x risk
        RISK_MIN = 0.35, RISK_K = 1.2, RISK_SEEN = 0.3,   -- risk = MIN + K x (prog - FROM) (+ SEEN with an enemy seen near in the last minute)
        MAX_SHARE = 0.10, FREE_M = 250,                   -- defence metal at most this share of all metal spent (+ FREE_M)
    },
    RADAR = { FROM = 0.22, COVER = 1500, AHEAD = 120, V = 450 },
    E_BACK       = 120,       -- solars round a point this far behind the base (in reach of the lab's nanos, which help build them)
    E_KINDS      = { solar = true, advsolar = true, wind = true, maker = true, maker2 = true },
    NANO_AT_LAB  = true,      -- nanos at the lab with the least nano build power ...
    NANO_BP_PER_M = 45,       -- ... while build power is under this x metal income (the study: 45-60 per m/s), or metal banks over
    NANO_BANK_FRAC = 0.5,     -- this share of storage (eco_sim 2026-12-15: the first con built two 57 s nanos at 9 m/s, not mexes)
    MAKER_E_FRAC = 0.6,       -- converters only while the energy bank is over this share of storage (energy floats)
    EB_E_FRAC    = 0.15,      -- ENERGY-BOUND (DUEL_v1 g1; eco_sim 2026-12-15: ~100 E banked vs 900 metal at 5-8 min, nano jobs ran out
    EB_M         = 200,       -- their deadlines): ON when the energy bank is under EB_E_FRAC of storage with EB_M metal banked, OFF over
    EB_OFF_FRAC  = 0.30,      -- EB_OFF_FRAC (or metal under EB_M / 2) -> no nanos, converters, adv. solars or LLTs: solars and mexes
    NANO_JOBS    = 2,         -- nano jobs at once, at most (a nano is worth ~20x a mex to the planner: every con took one) ...
    NANO_JOBS_BANK = 600,     -- ... 2 more while metal banks over this
    ADVSOL_M     = 20,        -- advanced solars only from this metal income (eco_sim 2026-12-15: a con's 97 s adv. solar at 9 m/s held
                              -- three cons off the mexes for 2 min; DUEL_v1 g1: "an adv. solar costs 4000 E up front")
    PRIO         = true,
    EXPAND       = { mex = true, mex2 = true, llt = true, radar = true },
    ROW_EVERY    = 1800,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local CMD_MOVE = (CMD and CMD.MOVE) or 10

function M.New(S)
    local C = M.CFG
    local E = { flee = {}, deaths = {}, prio = {}, lostCons = 0, lostMex = 0, flees = 0, spentM = 0, defM = 0, lastRow = -1e9,
                dangerCache = {}, dangerF = -1 }
    S.duelStats = E
    local ally = Spring.GetMyAllyTeamID()

    local function prioCmd()
        local gc = Game and Game.CustomCommands and Game.CustomCommands.GameCMD
        return (gc and gc.PRIORITY) or 34571
    end
    local function intel() return S.army and S.army.intel end

    -- 0 at our start, 1 at the enemy's
    local ax, az, L2
    function S.Prog(x, z)
        if not ax then
            ax, az = S.map.ex - S.base.x, S.map.ez - S.base.z
            L2 = math.max(1, ax * ax + az * az)
        end
        return ((x - S.base.x) * ax + (z - S.base.z) * az) / L2
    end

    local function visible(x, z)
        local y = Spring.GetGroundHeight(x, z) or 0
        return Spring.IsPosInLos(x, y, z, ally) or (Spring.IsPosInRadar and Spring.IsPosInRadar(x, y, z, ally))
    end

    -- armed enemies whose reach (+ pad) covers (x, z): list, value
    local function threatsAt(x, z, pad)
        local I = intel()
        if not I then return {}, 0 end
        local out, v = {}, 0
        for _, r in ipairs(I.GroundThreats(x, z, pad)) do
            if not r.prior then out[#out + 1] = r; v = v + (r.value or 0) end
        end
        return out, v
    end

    function S.Danger(x, z)
        if E.dangerF ~= S.frame then E.dangerCache, E.dangerF = {}, S.frame end
        local k = math.floor(x / 64) * 4096 + math.floor(z / 64)
        local c = E.dangerCache[k]
        if c ~= nil then return c end
        local _, v = threatsAt(x, z, C.DANGER_PAD)
        c = v > 0
        if not c then
            local f0 = S.frame - C.DEATH_S * 30
            for _, d in ipairs(E.deaths) do
                if d.f >= f0 and D(d.x, d.z, x, z) < C.DEATH_R then c = true; break end
            end
        end
        E.dangerCache[k] = c
        return c
    end

    local function front() return math.max(C.MIN_FRONT, S.frontProg or 0) end

    -- active jobs by kind (cached per frame)
    local akF, ak = -1, nil
    function E.activeKinds()
        if akF ~= S.frame then
            ak = setmetatable({}, { __index = function() return 0 end })
            for _, j in ipairs(S.tasks.Active()) do if j.kind then ak[j.kind] = ak[j.kind] + 1 end end
            akF = S.frame
        end
        return ak
    end

    -- ── planner hooks ────────────────────────────────────────────────────────
    E.filt = {}
    local function no(why) E.filt[why] = (E.filt[why] or 0) + 1; return false end
    function S.PlanFilter(b, info, o)
        if not info then return true end
        if info.cls == "commander" then
            if not S.comFree then return no("com") end
            if D(o.x, o.z, S.base.x, S.base.z) > C.COM_LEASH or S.Prog(o.x, o.z) > C.COM_MAX_PROG then return no("leash") end
            if o.kind == "llt" or o.kind == "radar" then return no("leash") end
        end
        if E.energyBound and (o.kind == "nano" or o.kind == "maker" or o.kind == "maker2" or o.kind == "advsolar" or o.kind == "llt") then
            return no("ebound")
        end
        if o.kind == "nano" then
            local r = S.res
            if (S.bpTotal or 0) >= C.NANO_BP_PER_M * math.max(1, r.m.inc) and r.m.cur < C.NANO_BANK_FRAC * r.m.stor then return no("nano") end
            if E.activeKinds().nano >= C.NANO_JOBS + ((r.m.cur > C.NANO_JOBS_BANK) and 2 or 0) then return no("nanojobs") end
        elseif o.kind == "maker" or o.kind == "maker2" then
            if S.res.e.cur < C.MAKER_E_FRAC * S.res.e.stor then return no("maker") end
        elseif o.kind == "advsolar" then
            if S.res.m.inc < C.ADVSOL_M then return no("advsol") end
        end
        if S.Danger(o.x, o.z) then return no(o.spot and "dangermex" or "danger") end
        if (o.spot or o.kind == "llt" or o.kind == "radar") and S.Prog(o.x, o.z) > front() + C.DARK_MARGIN and not visible(o.x, o.z) then
            return no("dark")
        end
        return true
    end

    local function labs()
        local out = {}
        for _, l in ipairs(S.byClass.lab or {}) do
            local u = S.units[l]
            if u and u.built then out[#out + 1] = { uid = l, x = u.x, z = u.z } end
        end
        return out
    end

    function S.RepSite(kind, b, info)
        if C.E_KINDS[kind] and S.BackPoint then return S.BackPoint(C.E_BACK) end
        if kind == "nano" and C.NANO_AT_LAB then
            local best, bv
            for _, l in ipairs(labs()) do
                local v = S.NanoBP(l.x, l.z, 380)
                if not bv or v < bv then best, bv = l, v end
            end
            if best then
                local ux, uz = S.map.ex - best.x, S.map.ez - best.z
                local l = math.max(1, math.sqrt(ux * ux + uz * uz))
                return best.x - ux / l * 120, best.z - uz / l * 120
            end
        end
    end

    -- our armed buildings and radars (positions), refreshed each Tick
    local ownLLT, ownRadar = {}, {}
    local function refreshOwn()
        ownLLT, ownRadar = {}, {}
        for u, i in pairs(S.units) do
            if i.cls == "other" then
                local k = CAT.KindOf(i.def)
                if k == "llt" then ownLLT[#ownLLT + 1] = i elseif k == "radar" then ownRadar[#ownRadar + 1] = i end
            end
        end
    end
    local function nearAny(list, x, z, r)
        for _, i in ipairs(list) do if D(i.x, i.z, x, z) <= r then return true end end
        return false
    end
    local function enemySeenNear(x, z, r, secs)
        local I = intel()
        if not I then return false end
        local f0 = S.frame - secs * 30
        for _, rec in pairs(I.rec) do
            if rec.armed and not rec.static and not rec.prior and rec.f >= f0 and D(rec.x, rec.z, x, z) < r then return true end
        end
        return false
    end

    function S.ExtraOptions(opts, frame, taken, cooled)
        local G = C.GUARD
        local ux, uz = S.map.ex - S.base.x, S.map.ez - S.base.z
        local ul = math.max(1, math.sqrt(ux * ux + uz * uz))
        ux, uz = ux / ul, uz / ul
        local defOk = E.defM < G.MAX_SHARE * E.spentM + G.FREE_M
        local fwd, fwdP = nil, -1
        for _, s in ipairs(S.map.mex) do
            if (s.state == "t1" or s.state == "t2") and s.uid and S.units[s.uid] then
                local p = S.Prog(s.x, s.z)
                if p > fwdP then fwd, fwdP = s, p end
                if defOk and p >= G.FROM and p <= G.TO and not nearAny(ownLLT, s.x, s.z, G.COVER) then
                    local key = "llt:" .. s.i
                    if not taken[key] and cooled(key) then
                        local sx, sz = s.x + ux * G.AHEAD, s.z + uz * G.AHEAD
                        local inc = 0
                        for _, o in ipairs(S.map.mex) do
                            if (o.state == "t1" or o.state == "t2") and D(o.x, o.z, sx, sz) <= G.MEX_R then inc = inc + (o.worth or 0) * 0.001 end
                        end
                        local risk = clamp(G.RISK_MIN + G.RISK_K * (p - G.FROM), 0, 1)
                        if enemySeenNear(sx, sz, 1500, 60) then risk = math.min(1, risk + G.RISK_SEEN) end
                        opts[#opts + 1] = { key = key, kind = "llt", x = sx, z = sz, near = true, fixedV = inc * G.H * risk }
                    end
                end
            end
        end
        local R = C.RADAR
        if fwd and fwdP >= R.FROM and not nearAny(ownRadar, fwd.x, fwd.z, R.COVER) then
            local key = "radar:" .. fwd.i
            if not taken[key] and cooled(key) then
                opts[#opts + 1] = { key = key, kind = "radar", x = fwd.x + ux * R.AHEAD, z = fwd.z + uz * R.AHEAD, near = true, fixedV = R.V }
            end
        end
    end

    -- ── safety: builders run from armed enemies ──────────────────────────────
    local function ourArmedNear(x, z, r)
        local A = S.army
        if not A then return 0 end
        local v = 0
        for u, info in pairs(A.units) do
            local ux2, _, uz2 = Spring.GetUnitPosition(u)
            if ux2 and D(ux2, uz2, x, z) <= r then v = v + A.Value(info.def) end
        end
        for _, i in ipairs(ownLLT) do if D(i.x, i.z, x, z) <= r then v = v + 130 end end
        return v
    end

    local function safePoint(u, x, z)
        local cands = {}
        if S.safePoints then for _, p in ipairs(S.safePoints) do cands[#cands + 1] = p end end
        for _, i in ipairs(ownLLT) do cands[#cands + 1] = { x = i.x - (S.map.ex - S.base.x) * 0.02, z = i.z - (S.map.ez - S.base.z) * 0.02 } end
        local bx, bz = S.base.x, S.base.z
        if S.BackPoint then bx, bz = S.BackPoint(150) end
        cands[#cands + 1] = { x = bx, z = bz }
        local best, bd
        local myP = S.Prog(x, z)
        for _, p in ipairs(cands) do
            if not S.Danger(p.x, p.z) and S.Prog(p.x, p.z) <= myP + 0.02 then
                local d = D(p.x, p.z, x, z)
                if not bd or d < bd then best, bd = p, d end
            end
        end
        return best or { x = bx, z = bz }
    end

    local BUILDERS = { "con", "con2", "commander" }
    function E.Fast(f)
        if not intel() then return end
        for _, cls in ipairs(BUILDERS) do
            for _, u in ipairs(S.byClass[cls] or {}) do
                local info = S.units[u]
                if info and info.built and not Spring.GetUnitTransporter(u) then
                    local x, _, z = Spring.GetUnitPosition(u)
                    if x then
                        local th, tv = threatsAt(x, z, C.FLEE_PAD)
                        local fl = E.flee[u]
                        local must = #th > 0 and (cls ~= "commander" or tv >= C.COM_FLEE_V)
                        if must and ourArmedNear(x, z, C.FLEE_HELP_R) >= C.FLEE_SAFE * tv then must = false end
                        if must then
                            if not fl then
                                local job = S.tasks.JobOf(u)
                                if job then S.tasks.Cancel(job, "danger") end
                                fl = { prev = S.tasks.ReservedBy(u), untilF = f + C.FLEE_S * 30, moveF = -1e9 }
                                E.flee[u] = fl
                                S.tasks.Reserve(u, "flee")
                                E.flees = E.flees + 1
                                E.deaths[#E.deaths + 1] = { x = x, z = z, f = f, flee = true }       -- the spot is unsafe for a while
                                S.log(string.format("[DUEL] flee %s %s %d at %.0f,%.0f (threat %.0f, %d armed)", S.Clock(f), cls, u, x, z, tv, #th))
                            end
                            fl.untilF = math.max(fl.untilF, f + 2 * 30)
                            if f - fl.moveF >= 60 then
                                local p = safePoint(u, x, z)
                                Spring.GiveOrderToUnit(u, CMD_MOVE, { p.x, Spring.GetGroundHeight(p.x, p.z) or 0, p.z }, {})
                                fl.moveF = f
                            end
                        elseif fl and f >= fl.untilF then
                            E.flee[u] = nil
                            if fl.prev then S.tasks.Reserve(u, fl.prev) else S.tasks.Unreserve(u) end
                            Spring.GiveOrderToUnit(u, (CMD and CMD.STOP) or 0, {}, {})
                        end
                    end
                end
            end
        end
    end

    -- ── priorities, bookkeeping, rows ────────────────────────────────────────
    local function setPrio(u, p)
        if E.prio[u] ~= p then
            Spring.GiveOrderToUnit(u, prioCmd(), { p }, {})
            E.prio[u] = p
        end
    end

    function E.Tick(f)
        refreshOwn()
        do
            local r = S.res
            local eb
            if E.energyBound then eb = not (r.e.cur > C.EB_OFF_FRAC * r.e.stor or r.m.cur < C.EB_M / 2)
            else eb = r.e.cur < C.EB_E_FRAC * r.e.stor and r.m.cur > C.EB_M end
            if eb ~= (E.energyBound or false) then
                S.log(string.format("[DUEL] energy-bound %s %s (e %.0f/%.0f +%.0f pull %.0f, m %.0f +%.1f)", eb and "ON" or "off", S.Clock(f),
                    r.e.cur, r.e.stor, r.e.inc, r.e.pull, r.m.cur, r.m.inc))
                if eb then E.ebOn = (E.ebOn or 0) + 1 end
            end
            E.energyBound = eb
            if eb then E.ebF = (E.ebF or 0) + 15 end
        end
        E.spentM = E.spentM + (S.res.m.exp or 0) * (15 / 30)
        local f0 = f - C.DEATH_S * 30
        local keep = {}
        for _, d in ipairs(E.deaths) do if d.f >= f0 then keep[#keep + 1] = d end end
        E.deaths = keep
        if C.PRIO then
            for _, u in ipairs(S.byClass.commander or {}) do setPrio(u, 0) end
            for _, cls in ipairs({ "con", "con2" }) do
                for _, u in ipairs(S.byClass[cls] or {}) do
                    local j = S.tasks.JobOf(u)
                    if j and j.builder == u and C.EXPAND[j.kind] then setPrio(u, 1) end
                end
            end
        end
        if f - E.lastRow >= C.ROW_EVERY then E.lastRow = f; E.Row(f) end
    end

    function E.UnitFinished(uid, def)
        if CAT.KindOf(def) == "llt" then E.defM = E.defM + (UnitDefs[def].metalCost or 0) end
    end

    function E.UnitDestroyed(uid, def, team)
        if team ~= S.team then return end
        local i = S.units[uid]
        if i then
            E.deaths[#E.deaths + 1] = { x = i.x, z = i.z, f = S.frame }
            if i.cls == "con" or i.cls == "con2" then E.lostCons = E.lostCons + 1 end
            if i.cls == "mex" or i.cls == "mex2" then E.lostMex = E.lostMex + 1 end
        end
        E.flee[uid], E.prio[uid] = nil, nil
    end

    function E.Row(f)
        local held, past3, sumP = 0, 0, 0
        for _, s in ipairs(S.map.mex) do
            if (s.state == "t1" or s.state == "t2") and s.uid and S.units[s.uid] and S.units[s.uid].built then
                held = held + 1
                local p = S.Prog(s.x, s.z)
                if p > 0.3 then past3 = past3 + 1 end
            end
        end
        local com = (S.byClass.commander or {})[1]
        local comP = com and S.units[com] and S.Prog(S.units[com].x, S.units[com].z) or -1
        local A = S.army
        local P = A and A.duel_prod
        local G = A and A.duel_groups
        local r = S.res
        S.log(string.format("[DUEL] row %s mex %d past03 %d lostmex %d cons %d lostcons %d m %.0f +%.1f e %.0f +%.1f bp %.0f bppm %.0f labs %d nanos %d llt %d radar %d defm %.0f spent %.0f armyv %.0f enemyv %.0f front %.2f compr %.2f flees %d ebound %.0fs%s",
            S.Clock(f), held, past3, E.lostMex, (S.count.con or 0) + (S.count.con2 or 0), E.lostCons, r.m.cur, r.m.inc, r.e.cur, r.e.inc,
            S.bpTotal or 0, (S.bpTotal or 0) / math.max(1, r.m.inc), S.count.lab or 0, S.count.nano or 0, #ownLLT, #ownRadar, E.defM, E.spentM,
            P and P.armyV or 0, P and P.enemyV or 0, front(), comP, E.flees, (E.ebF or 0) / 30, G and G.RowPart and (" | " .. G.RowPart()) or ""))
        local fp = {}
        for k, v in pairs(E.filt) do fp[#fp + 1] = k .. "=" .. v end
        table.sort(fp)
        local free, freeOurs = 0, 0
        for _, s in ipairs(S.map.mex) do if s.state == "free" then free = free + 1; if s.ours then freeOurs = freeOurs + 1 end end end
        S.log(string.format("[DUEL] filter %s free spots %d (ours %d) | %s", S.Clock(f), free, freeOurs, table.concat(fp, " ")))
        if LOG.On("DUELSPOT") then          -- (off by default) every free own spot: prog, danger, seen, cooldown, no-walk
            local parts = {}
            for _, s in ipairs(S.map.mex) do
                if s.state == "free" and s.ours then
                    local cool = S.planner and S.planner.cool and (S.planner.cool["mex:" .. s.i] or 0) > f
                    parts[#parts + 1] = string.format("%d:%.2f%s%s%s%s", s.i, S.Prog(s.x, s.z), S.Danger(s.x, s.z) and "D" or "", visible(s.x, s.z) and "V" or "",
                        cool and "C" or "", s.noWalk and "W" or "")
                end
            end
            S.log("[DUELSPOT] " .. S.Clock(f) .. " " .. table.concat(parts, " "))
        end
        E.filt = {}
    end

    return E
end

return M
