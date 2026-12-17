-- bar_framework/line_transition/line_guard.lua
-- The line cons defend and rescue (2026-12-14, user: "We are trying to optimize for always on cons ... It just is not great at defending with
-- it.  The solution is to use the line cons that we are investing so much into.")
--
-- LINE_LLT (false = off; a table of the keys in LLT_DEFAULTS):  "Have the line cons build llt (guard) like a normal mex or wind if units are
--   coming to attack them."  Round 2 (2026-12-15, user: "The llts are good but they are too late.  If there is a raid group that does not have
--   defenders that could path into the lines then the cons should build llts ... placed more than ~2.  Also make them walk as little as
--   possible ... Just only place in range and build up to 3 per line group.  So 3 lines could build 9."):  every threat on area_defence's list
--   (WG.MetalBot.defence.list) worth MIN_V+ that is UNCOVERED (built < need) and within R of a line con -> each line group (a lane's cons) in
--   that reach builds an LLT, up to PER_LANE standing / queued round its cons: the spot is inside the build range of the lane con nearest the
--   threat (on the side facing it, off the line's slots), every con of the lane on it (urgent line jobs on one spot).  One at a time per lane.
-- LINE_POPUP (false = off; keys in POPUP_DEFAULTS):  "If the spine is dead or falling behind have them just throw down an impromptu lab and
--   nanos.  They can just build two nanos and a lab to push out units quickly."  From FROM, while the metal bank is at least BANK or BANK_S s of
--   income and the spine stands fewer than max(MIN_LABS, income / INCOME_PER_LAB) labs: CONS line cons nearest the line's anchor build NANOS
--   nanos and a LAB behind them (away from the enemy start, BACK elmos), the nanos first so they help the frame.  The lab and nanos are handed to
--   the spine (AdoptLab keep / AdoptNano: its queue, the army budget, the share) -- until the spine runs they just stand.  At most MAX labs,
--   one at a time, COOLDOWN_S between them.
-- [LG] rows.  Options read (LT.CFG): LINE_LLT LINE_POPUP
local M = {}
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")

local LLT_TAG, POP_LAB_TAG, POP_NANO_TAG = "lgllt", "lglab", "lgnano"

M.LLT_DEFAULTS = {
    UNIT       = "corllt",
    R          = 2500,       -- an uncovered threat this close to a line con (it can path into the line)
    MIN_V      = 40,         -- ... worth at least this (a lone Grunt is 55)
    UNCOVERED  = true,       -- only threats whose defenders ON them now are short of the need (have < need; game 2026-12-15: at 8:00-8:20 the
                             -- raids read "covered" by free units in time / production, 2-3 Incisors, and the mexes died at 8:32 -- no LLT)
    FIRST_ANY  = true,       -- (2026-12-15, user: "At 6:30 that raid was matched and did not get any damage done but I would still say build 1 llt
                             -- there") a lane's FIRST LLT goes up for any raid in reach, covered or not; the 2nd and 3rd need it uncovered
    PER_LANE   = 3,          -- LLTs a line group may have built / queued itself (game 2026-12-15: counting every LLT within 700 of the lane
                             -- put the lanes round the base at "3 of 3" from their neighbours' LLTs by 7:30)
    SPACING    = 110,        -- LLTs keep this far apart
    EVERY      = 15,
    -- TTK (2026-12-15, user: "add the llt defence back in but lower how often it fires try some basic time to kill calculations so it builds llts
    -- only when they might get to shoot things, it was building them too much before and that was slowing the eco down"): an LLT goes up for a
    -- threat only when (1) the threat is coming at this lane (closing at CLOSING+ elmos/s, or within CLOSE_R already), (2) it is still there
    -- once the LLT stands -- eta (to the LLT's range) + DWELL_S > the LLT's build time with the lane's cons -- and (3) the LLT's dps over that
    -- shooting time kills at least VALUE_MULT x its own cost of the threat (hp from the threat's value at an Incisor's hp per metal).
    -- nil = the old reach rule.
    TTK        = nil,
}
M.POPUP_DEFAULTS = {
    LAB            = "corvp",
    NANOS          = 2,
    CONS           = 3,
    FROM           = 4 * 60 * 30,
    BANK           = 1500,   -- metal floats: the bank is at least this ...
    BANK_S         = 15,     -- ... or at least this many s of income
    MIN_LABS       = 2,      -- the spine is "behind" with fewer labs than max(MIN_LABS, income / INCOME_PER_LAB)
    INCOME_PER_LAB = 150,
    BACK           = 300,    -- the lab stands this far from the cons' centre, away from the enemy start
    MAX            = 4,
    COOLDOWN_S     = 60,
    EVERY          = 30,
}

function M.Install(X)
    local Clock = X.Clock

    local function Echo(frame, fmt, ...) Spring.Echo("[LG] " .. Clock(frame or 0) .. " " .. string.format(fmt, ...)) end
    local function Alive(id) return id ~= nil and Spring.GetUnitDefID(id) ~= nil end
    local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end
    local function Cfg(opt, defaults)
        if not opt then return nil end
        local c = {}
        for k, v in pairs(defaults) do c[k] = v end
        if type(opt) == "table" then for k, v in pairs(opt) do c[k] = v end end
        return c
    end
    local function State(T)
        if not T.lg then
            T.lg = { llts = {}, pops = {}, nPop = 0, popF = -1e9, adoptLab = {}, adoptNano = {},
                     C = Cfg(T.CFG.LINE_LLT, M.LLT_DEFAULTS), P = Cfg(T.CFG.LINE_POPUP, M.POPUP_DEFAULTS) }
        end
        return T.lg
    end

    -- the line cons (not the commander) with their positions and how many jobs they have queued
    local function LineCons(T)
        local out = {}
        for id, c in pairs(T.crew and T.crew.cons or {}) do
            if id ~= T.crew.cmdr and Alive(id) then
                local x, _, z = Spring.GetUnitPosition(id)
                if x then out[#out + 1] = { id = id, x = x, z = z, busy = (c.jobs and #c.jobs or 0) + (c.curJob and 1 or 0) } end
            end
        end
        return out
    end

    local function EnemyStart()
        local myAlly = Spring.GetMyAllyTeamID and Spring.GetMyAllyTeamID()
        for _, t in ipairs(Spring.GetTeamList() or {}) do
            local _, _, _, isAI, _, ally = Spring.GetTeamInfo(t)
            if ally ~= myAlly and t ~= (Spring.GetGaiaTeamID and Spring.GetGaiaTeamID()) then
                local x, _, z = Spring.GetTeamStartPosition(t)
                if x and x > 0 then return x, z end
            end
        end
        return nil
    end

    -- ── LINE_LLT ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
    local function OursNear(defID, x, z, r)
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, Spring.GetMyTeamID()) or {}) do
            if Spring.GetUnitDefID(uid) == defID then return true end
        end
        return false
    end

    -- a legal LLT spot inside `con`'s build range, as far toward (tx, tz) as it reaches, off the line's slots and other LLTs
    local function InRangeSpot(T, con, defID, tx, tz, C, taken)
        local d = UnitDefs[Spring.GetUnitDefID(con.id) or -1]
        local reach = ((d and d.buildDistance) or 128) - 8
        local ux, uz = tx - con.x, tz - con.z
        local len = math.max(1, math.sqrt(ux * ux + uz * uz))
        ux, uz = ux / len, uz / len
        -- (2026-12-15, game: no LLT 5:45-6:16 for an uncovered 8-unit raid: a +-80 degree arc toward the threat over a lane's dense slots
        -- had no clear spot.  Now the whole circle, the threat's side first by score; only FREE slots are avoided -- a built one blocks itself)
        local best
        for ring = 0, 3 do
            local r = reach * (1 - ring * 0.25)
            for k = 0, 15 do
                local a = k * math.pi / 8
                local ca, sa = math.cos(a), math.sin(a)
                local dx, dz = ux * ca - uz * sa, ux * sa + uz * ca
                local x, z = T.BP.SnapToBuildGrid(defID, con.x + dx * r, con.z + dz * r, 0)
                local ok = Spring.TestBuildOrder(defID, x, Spring.GetGroundHeight(x, z) or 0, z, 0)
                if ok and ok ~= 0 and Dist(x, z, con.x, con.z) <= reach then
                    -- (2026-12-15, user: "You can build llts in a normal building slot": line slots are fine -- the slot is marked taken below)
                    local clear = true
                    for _, p in ipairs(taken) do if Dist(p.x, p.z, x, z) < C.SPACING then clear = false; break end end
                    if clear then
                        local score = Dist(x, z, tx, tz)
                        if not best or score < best.s then best = { x = x, z = z, s = score } end
                    end
                end
            end
        end
        if best then return best.x, best.z end
        return nil
    end

    -- TTK helpers: the LLT's damage per second and range, its cost; hp per metal of a raider
    local lltStats
    local function LLTStats(defID)
        if lltStats then return lltStats end
        local d = UnitDefs[defID]
        local dps, range = 0, 0
        for _, w in ipairs((d and d.weapons) or {}) do
            local wd = WeaponDefs[w.weaponDef]
            if wd then
                local dmg = (wd.damages and (wd.damages[0] or wd.damages.default)) or 0
                local salvo = (wd.salvoSize or 1) * (wd.projectiles or 1)
                dps = dps + dmg * salvo / math.max(0.1, wd.reload or 1)
                range = math.max(range, wd.range or 0)
            end
        end
        local g = UnitDefNames.corgator or UnitDefNames.armflash   -- (an Incisor: the typical early raider)
        local hpv = g and (g.health or 1000) / math.max(1, (g.metalCost or 100) + (g.energyCost or 0) / 70) or 8
        lltStats = { dps = dps, range = range, cost = (d.metalCost or 0) + (d.energyCost or 0) / 70, bt = d.buildTime or 1000, hpv = hpv }
        return lltStats
    end
    local function TTKWorth(T, C, t, g, defID)
        local K = C.TTK
        local L = LLTStats(defID)
        -- the lane con nearest the threat; its build power x the lane's cons
        local near, nd
        for _, c in ipairs(g.cons) do local d = Dist(c.x, c.z, t.x, t.z); if not nd or d < nd then near, nd = c, d end end
        if not near then return false end
        local bp = 0
        for _, c in ipairs(g.cons) do local cd = UnitDefs[Spring.GetUnitDefID(c.id) or -1]; bp = bp + ((cd and cd.buildSpeed) or 80) end
        local buildS = L.bt / math.max(1, bp)
        local ux, uz = near.x - t.x, near.z - t.z
        local ul = math.max(1, math.sqrt(ux * ux + uz * uz))
        local closing = ((t.vx or 0) * ux + (t.vz or 0) * uz) / ul
        local coming = nd <= (K.CLOSE_R or 600) or closing >= (K.CLOSING or 20)
        if not coming then return false, "not coming" end
        local eta = math.max(0, nd - L.range) / math.max(closing, 1)
        if nd <= (K.CLOSE_R or 600) then eta = 0 end
        local shootS = math.min(K.DWELL_S or 20, eta + (K.DWELL_S or 20) - buildS)
        if shootS <= 0 then return false, string.format("gone before it stands (eta %.0f s, build %.0f s)", eta, buildS) end
        local killedV = math.min(t.v or 0, L.dps * shootS / math.max(0.1, L.hpv))
        if killedV < (K.VALUE_MULT or 1.0) * L.cost then return false, string.format("kills %.0f of %.0f (cost %.0f)", killedV, t.v or 0, L.cost) end
        return true, string.format("eta %.0f s, build %.0f s, shoots %.0f s, kills ~%.0f", eta, buildS, shootS, killedV), killedV
    end

    local function UpdateLLT(T, S, frame)
        local C = S.C
        if not C or frame % C.EVERY ~= 0 then return end
        local def = UnitDefNames[C.UNIT]
        local mb = WG and WG.MetalBot
        local list = mb and mb.defence and mb.defence.list
        if not (def and list and #list > 0) then return end
        -- forget finished / failed jobs
        for i = #S.llts, 1, -1 do
            local L = S.llts[i]
            if (L.pending or 0) <= 0 or frame - L.frame > 90 * 30 then table.remove(S.llts, i) end
        end
        -- the line groups: a lane's cons
        local lanes = {}
        for id, c in pairs(T.crew.cons or {}) do
            if id ~= T.crew.cmdr and c.lane and Alive(id) then
                local x, _, z = Spring.GetUnitPosition(id)
                if x then
                    local g = lanes[c.lane.id]
                    if not g then g = { id = c.lane.id, cons = {}, cx = 0, cz = 0 }; lanes[c.lane.id] = g end
                    g.cons[#g.cons + 1] = { id = id, x = x, z = z }
                    g.cx, g.cz = g.cx + x, g.cz + z
                end
            end
        end
        -- LLTs standing (ours) and queued, for the per-lane count and the spacing
        local taken = {}
        for _, uid in ipairs(Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), { def.id }) or {}) do
            local x, _, z = Spring.GetUnitPosition(uid)
            if x then taken[#taken + 1] = { x = x, z = z } end
        end
        for _, L in ipairs(S.llts) do taken[#taken + 1] = { x = L.x, z = L.z, lane = L.lane } end
        for _, g in pairs(lanes) do
            g.cx, g.cz = g.cx / #g.cons, g.cz / #g.cons
            local busy, n = false, 0
            for _, L in ipairs(S.llts) do if L.lane == g.id then busy = true; n = n + 1 end end
            S.own = S.own or {}
            for uid in pairs(S.own[g.id] or {}) do if Alive(uid) then n = n + 1 else S.own[g.id][uid] = nil end end
            if not busy and n < C.PER_LANE then
                -- the nearest uncovered threat that can reach this lane
                local best, bd, why
                for _, t in ipairs(list) do
                    if t.x and (t.v or 0) >= C.MIN_V and (not C.UNCOVERED or (C.FIRST_ANY and n == 0) or (t.have or t.built or 0) < (t.need or 0)) then
                        local ok, w, kv = true, nil, nil
                        if C.TTK then ok, w, kv = TTKWorth(T, C, t, g, def.id) end
                        -- TTK: no more LLTs on one threat (over every lane) than its value / what one LLT kills (game t1g_40b: 2-3 lanes each built
                        -- one for the same 269-value threat; 39 LLTs from 14:21)
                        if ok and C.TTK and kv and kv > 0 then
                            S.perThreat = S.perThreat or {}
                            if (S.perThreat[t.id] or 0) >= math.max(1, math.ceil((t.v or 0) / kv)) then ok = false end
                        end
                        if ok then
                            for _, c in ipairs(g.cons) do
                                local d = Dist(c.x, c.z, t.x, t.z)
                                if d <= C.R and (not bd or d < bd) then best, bd, why = t, d, w end
                            end
                        end
                    end
                end
                if best and why then Echo(frame, "lane %d: LLT worth it for threat #%s: %s", g.id, tostring(best.id), why) end
                if best then
                    table.sort(g.cons, function(a, b) return Dist(a.x, a.z, best.x, best.z) < Dist(b.x, b.z, best.x, best.z) end)
                    local con = g.cons[1]
                    local x, z = InRangeSpot(T, con, def.id, best.x, best.z, C, taken)
                    if not x and frame - (S.noSpotF and S.noSpotF[g.id] or -1e9) >= 300 then
                        S.noSpotF = S.noSpotF or {}
                        S.noSpotF[g.id] = frame
                        Echo(frame, "lane %d: threat #%s (value %.0f) %d away, uncovered -- no legal LLT spot in range of con %d", g.id, tostring(best.id), best.v or 0, bd, con.id)
                    end
                    if x then
                        local L = { x = x, z = z, frame = frame, pending = 0, threat = best.id, lane = g.id }
                        S.perThreat = S.perThreat or {}
                        S.perThreat[best.id] = (S.perThreat[best.id] or 0) + 1
                        for _, c in ipairs(g.cons) do
                            if T.BP.CanBuild(Spring.GetUnitDefID(c.id), def.id)
                               and T.LC.QueueJob(T.crew, c.id, { name = def.name, x = x, z = z, f = 0, tag = LLT_TAG, urgent = true, lg = L }) then
                                L.pending = L.pending + 1
                            end
                        end
                        if L.pending > 0 then
                            -- an LLT on a free line slot: the slot is taken (as a starter building) so the line does not try it again
                            for _, sl in ipairs(T.L.slots) do
                                if sl.state == "free" and math.abs(sl.wx - x) < 40 and math.abs(sl.wz - z) < 40 then sl.state = "starter" end
                            end
                            S.llts[#S.llts + 1] = L
                            taken[#taken + 1] = { x = x, z = z, lane = g.id }
                            Echo(frame, "LLT %d of %d for lane %d at (%d, %d): threat #%s (value %.0f, %s / %.0f covered, %d from the lane) -- %d cons, %d from the nearest",
                                n + 1, C.PER_LANE, g.id, x, z, tostring(best.id), best.v or 0, tostring(best.built or 0), best.need or 0, bd,
                                L.pending, Dist(x, z, con.x, con.z))
                        end
                    end
                end
            end
        end
    end

    -- ── LINE_POPUP ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
    local function UpdatePopup(T, S, frame, res)
        local P = S.P
        if not P or frame % P.EVERY ~= 0 or frame < P.FROM then return end
        -- hand what stands to the spine
        local SP = T.spineOn and T.spineMod
        for uid, defID in pairs(S.adoptLab) do
            if not Alive(uid) then S.adoptLab[uid] = nil
            elseif SP and SP.AdoptLab and SP.AdoptLab(uid, defID, 0, nil, { keep = true }) then
                S.adoptLab[uid] = nil
                Echo(frame, "pop-up lab %d handed to the spine", uid)
            end
        end
        for uid in pairs(S.adoptNano) do
            if not Alive(uid) then S.adoptNano[uid] = nil
            elseif SP and SP.AdoptNano and SP.AdoptNano(uid) then S.adoptNano[uid] = nil end
        end
        if S.nPop >= P.MAX or frame - S.popF < P.COOLDOWN_S * 30 then return end
        for _, L in ipairs(S.pops) do if not L.labID and (L.pending or 0) > 0 then return end end   -- one at a time
        local income = (res and (res.metalIncomeS or res.metalIncome)) or 0
        local bank = (res and res.metal) or 0
        if bank < P.BANK and bank < P.BANK_S * math.max(income, 1) then return end
        local labs = (SP and SP.LabCount and SP.LabCount()) or 0
        local want = math.max(P.MIN_LABS, math.floor(income / P.INCOME_PER_LAB))
        if labs >= want then return end
        local labDef, nanoDef = UnitDefNames[P.LAB], UnitDefNames[ROLES.Get("nano")]
        if not (labDef and nanoDef) then return end
        local cons = LineCons(T)
        if #cons < 1 then return end
        -- the site: the free-est line cons' centre, moved BACK away from the enemy
        table.sort(cons, function(a, b) return a.busy < b.busy end)
        local pick = {}
        for i = 1, math.min(P.CONS, #cons) do
            if T.BP.CanBuild(Spring.GetUnitDefID(cons[i].id), labDef.id) then pick[#pick + 1] = cons[i] end
        end
        if #pick == 0 then return end
        local cx, cz = 0, 0
        for _, c in ipairs(pick) do cx, cz = cx + c.x, cz + c.z end
        cx, cz = cx / #pick, cz / #pick
        local ex, ez = EnemyStart()
        local bx, bz = cx, cz
        if ex then
            local ux, uz = cx - ex, cz - ez
            local d = math.max(1, math.sqrt(ux * ux + uz * uz))
            bx, bz = cx + ux / d * P.BACK, cz + uz / d * P.BACK
        end
        local x, z, f = X.LabSite.Spot(T, bx, bz, labDef.id)
        if not x then Echo(frame, "pop-up lab: no legal spot near (%d, %d)", bx, bz); S.popF = frame; return end
        local L = { labID = nil, frame = frame, pending = 0, nanoIDs = {} }
        local half = math.max(labDef.xsize or 6, labDef.zsize or 6) * 4 + 40
        local nanoSpots = {}
        for i = 1, P.NANOS do
            local sx = x + ((i % 2 == 1) and -half or half)
            local sz = z + (math.floor((i - 1) / 2)) * 64
            local nx, nz = X.LabSite.Spot(T, sx, sz, nanoDef.id)
            if nx then nanoSpots[#nanoSpots + 1] = { x = nx, z = nz } end
        end
        -- the nanos first (one con each), then every con on the lab
        for i, c in ipairs(pick) do
            local s = nanoSpots[i]
            if s and T.LC.QueueJob(T.crew, c.id, { name = nanoDef.name, x = s.x, z = s.z, f = 0, tag = POP_NANO_TAG, urgent = true, lg = L }) then
                L.pending = L.pending + 1
            end
        end
        for _, c in ipairs(pick) do
            if T.LC.QueueJob(T.crew, c.id, { name = labDef.name, x = x, z = z, f = f, tag = POP_LAB_TAG, urgent = true, lg = L }) then
                L.pending = L.pending + 1
            end
        end
        S.pops[#S.pops + 1] = L
        S.nPop, S.popF = S.nPop + 1, frame
        Echo(frame, "POP-UP %s + %d nanos at (%d, %d) by %d line cons: bank %.0f, income %.0f, spine labs %d < %d (pop-up %d of %d)",
            labDef.name, #nanoSpots, x, z, #pick, bank, income, labs, want, S.nPop, P.MAX)
    end

    local function Update(T, frame, res)
        if not (T.CFG.LINE_LLT or T.CFG.LINE_POPUP) or not T.crew then return end
        local S = State(T)
        UpdateLLT(T, S, frame)
        UpdatePopup(T, S, frame, res)
    end

    local function IsTag(tag) return tag == LLT_TAG or tag == POP_LAB_TAG or tag == POP_NANO_TAG end

    local function JobStarted(T, j)
        local NANO = T.BP.NANO
        if not (NANO and j.unitID) or j.tag == POP_NANO_TAG then return end
        local x, _, z = Spring.GetUnitPosition(j.unitID)
        if not x then return end
        local n = 0
        for _, nid in ipairs(T.BP.NanosInRange(x, z) or {}) do
            if NANO.Assist(NANO.PRIO.HANDOFF, nid, j.unitID) then n = n + 1 end
        end
        if j.tag == POP_LAB_TAG and not j.lg.logged then j.lg.logged = true; Echo(T.frame, "pop-up lab frame up: %d nano(s) assisting", n) end
    end

    local function JobDone(T, j, state)
        local L = j.lg
        if not L then return end
        L.pending = math.max(0, (L.pending or 0) - 1)
        local S = T.lg
        if not S then return end
        if j.tag == POP_NANO_TAG and state == "done" and j.unitID then
            L.nanoIDs[j.unitID] = true
            S.adoptNano[j.unitID] = true
        elseif j.tag == POP_LAB_TAG and state == "done" and j.unitID and not L.labID then
            L.labID = j.unitID
            S.adoptLab[j.unitID] = Spring.GetUnitDefID(j.unitID)
            Echo(T.frame, "pop-up lab %d FINISHED, %.0f s after it was queued", j.unitID, (T.frame - L.frame) / 30)
        elseif j.tag == LLT_TAG and state == "done" and j.unitID and not L.done then
            L.done = true
            S.own = S.own or {}
            S.own[L.lane] = S.own[L.lane] or {}
            S.own[L.lane][j.unitID] = true           -- PER_LANE counts the lane's own LLTs
            Echo(T.frame, "LLT %d up at (%d, %d), %.0f s after it was queued", j.unitID, L.x, L.z, (T.frame - L.frame) / 30)
        end
    end

    X.UpdateLineGuard, X.IsLineGuardTag, X.LineGuardJobStarted, X.LineGuardJobDone = Update, IsTag, JobStarted, JobDone
end

return M
