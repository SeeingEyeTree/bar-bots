-- bar_framework/spots/army/production.lua  (2026-12-11, BANSHEE_DROP: the army's labs)
-- The labs the opener built for the army (S.opener.labs.air / .front, S.labHold "army") and the ones the army builds (the T2 air plant, the
-- front's forward bot labs).  The replay's order: Banshees every ~8 s from 0:19 (16 by 2:28), a Blink scout after the 4th (user), an air con
-- (it builds the T2 air plant at ~the 14th; done 2:58 in the replay), the T2 plant's Abductor first (the drop), then Roughnecks; fighters
-- as enemy aircraft are seen; the front lab: 4 Ticks, 2 rez bots, a con (2 nanos), 2 Centurions, then Centurions / rez / Ticks as wanted.
-- Between Banshees the air lab makes what the eco wants of it (Storks, air cons: labs.PickFor), one in ECO_EVERY.
-- S.armyReserveM: what the army labs will draw (their build power x the head unit's metal / build time), so the planner leaves it.
-- The AIR group (the opener's air commanders): guards the newest air plant; builds a solar when energy stalls; repairs hurt aircraft at home.
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")

local M = {}

M.CFG = {
    DEPTH        = 2,
    BANSHEE_MAX  = 16,      -- user: "~max 16 banshes"
    SCOUT_AFTER  = 4,       -- user: "one scout after the first 4 banshes"
    AIRCON_AT    = 8,       -- the air con for the T2 plant after this many Banshees (the replay: after the 8th, 1:16)
    ECO_AFTER    = 8,       -- no eco units (Storks, air cons for the planner) from the air plant before this many Banshees (the replay: 8
                            -- Banshees started by 1:06, the first Stork at 1:06; game 27: a Stork at 0:32, only 6 Banshees by 2:00)
    STORK_AFTER  = 6,       -- a Stork for the Centurions' flights only after this many Banshees
    AAP_AT       = 12,      -- start the T2 air plant at this many Banshees made (it takes ~25-30 s with the AIR group on it; replay: up 2:58)
    AAP_MIN_M    = 400,     -- ... with at least this much metal banked or 30 m/s income
    ECO_EVERY    = 3,       -- between Banshees, one eco unit (Storks / air cons the planner wants) per this many queue slots
    T2_QUEUE     = { "abductor", "gunship2", "gunship2", "gunship2" },
    T2_LOOP      = "gunship2",
    -- the replay's front lab: 4 Ticks 0:16-0:23, rez 0:28 / 0:38, con 0:49, Centurions 1:16 / 1:28, rez x2, con x2 (1:56 / 2:03), then Pawns,
    -- a con, Ticks ... (game 1: Centurions only after the queue and no cons for the eco: 26 mexes by 10:00)
    FRONT_QUEUE  = { "tick", "tick", "tick", "tick", "rez", "rez", "con", "cent", "cent", "rez", "con", "con" },
    ECO_FRONT    = 2,       -- after the queue, one slot in this many goes to what the eco wants (bot cons; labs.PickFor)
    FRONT_REZ    = 4,       -- front rez bots kept (repair the front, reclaim)
    FWD_LOOP     = { "pawn", "pawn", "tick", "cent", "pawn", "rez" },
    -- (replay study 2026-12-12: the user's first 4 Ticks got 9 kills by 2:00; the 28 made 2:00-6:00 got 3, lost to Pawns / Grunts / Gators)
    -- true: no Ticks after FRONT_QUEUE's, a Pawn in their place (the front lab and the forward labs)
    TICKS_FIRST_ONLY = false,
    -- (user 2026-12-12: "Make sure the bot lab prempts queu to make pawns if there are enemys in middle") with intruders (front.lua: enemy armed
    -- ground units on our half / near our buildings) and fewer than PAWN_PER_INTRUDER x intruders Pawns alive + queued, a Pawn goes in at
    -- the FRONT of the front lab's (and forward labs') queue
    PAWN_PREEMPT = false,
    PAWN_PER_INTRUDER = 2,
    PAWN_PREEMPT_MAX = 10,
    CENT_EARLY   = 4,       -- the front lab: this many Centurions, then mostly raiders
    CENT_EVERY   = 5,       -- ... a Centurion in this many slots after that
    FWD_REZ      = 2,
    RESERVE_K    = 0.6,     -- S.armyReserveM = this x the army labs' expected draw
    SOLAR_E_FRAC = 0.05,    -- AIR group builds a solar when the energy bank is under this share and income < pull
    SOLAR_MAX    = 3,       -- solar jobs of the AIR group at once, only while the bank is EMPTY (SOLAR_E_FRAC): the remote commanders build the
                            -- solars first (user 2026-12-11: "you want the remote ones to make solars first so you can use more bp on the lab"
                            -- ... "Air coms can build solars if there is no e")
    -- the remote commanders (the opener's "rest": the back singles) build solars back to back from the start, beside where they stand, until
    -- REMOTE_SOLAR_S or the energy income reaches REMOTE_E_DONE; then the planner has them (game 20: energy at 0 from 0:30 to 1:20 with 4-6k
    -- metal unspent, 2 Banshees by 0:26, the 3rd at 1:23; the user's +1024 E/s at 1:00)
    REMOTE_SOLARS = true,
    TREE_REZ_FIRST = 3,     -- the front lab's first rez bots reclaim trees (the eco's), the later ones repair the front
    -- builder priority (BAR's builder-priority gadget: LOW builders get only what the HIGH ones leave): the first PRIO_S the front lab, its
    -- nanos and the FRONT pair are LOW, so the empty energy bank goes to the Banshees first (games 39-42: 2 Banshees at 1:00, the user 5;
    -- the front lab's Ticks / rez / con / Centurions and the mexes share the same empty bank); the air plant and the AIR group stay HIGH
    PRIO_S       = 150,
    NANO_REACH   = 380,     -- the T2 air plant goes where the most nanos reach
    REMOTE_SOLAR_S = 180,
    REMOTE_E_DONE = 900,
    REMOTE_SOLAR_R = 450,
    -- (replay study 2026-12-12: the user's two back commanders walked their own mex lines, 8 and 6 mexes by 4:15, with solars only as
    -- needed (user: "It is not just mexs you build solars as needed"); game 92 had 20 mexes at 4:30 to the user's 32) LINE: each back
    -- commander walks a nearest-neighbour chain of free mexes on our side within LINE_R (LINE_MAX at most), a solar only while energy is
    -- short (bank under LINE_E_FRAC of storage and income below pull); handed to the planner when its line is done (not by time)
    REMOTE_LINE   = false,
    REMOTE_LINE_R = 2600,
    REMOTE_LINE_MAX = 10,
    REMOTE_LINE_E_FRAC = 0.15,
    -- (replay: the user's back commanders built 18 / 16 solars by 6:00 beside their 8 / 6 mexes; 12 solars by 1:00, 32 by 2:00; energy income
    -- ~18x metal income at 2:00; game 96 with solars only when the bank was empty: energy 12-440 from 3:20 to 4:20, the labs stalled) a solar
    -- while energy income < LINE_E_PER_M x metal income
    REMOTE_LINE_E_PER_M = 18,
    REMOTE_MEXES  = 3,       -- taken ALTERNATING with solars, a solar first (the user's back commanders: solar, mex, solar, mex ...; games 23-24
                             -- took the 3 mexes first: energy +280 at 1:00, kills 4.5-5.4k)
    REPAIR_R     = 700,     -- hurt army aircraft this close to the air plant get an AIR commander's repair
    REPAIR_BELOW = 0.95,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S = M.CFG, A.S
    local P = { labs = { fwd = {} }, slot = {}, t2i = 0, fronti = 0, fwdi = {}, scouts = 0, solarJobs = {}, repairing = {} }
    A.labs = P.labs

    local function queue(lab)
        local q = Spring.GetFactoryCommands(lab, 10) or {}
        local byDef, n = {}, 0
        if type(q) == "table" then
            for _, c in ipairs(q) do if c.id and c.id < 0 then byDef[-c.id] = (byDef[-c.id] or 0) + 1; n = n + 1 end end
        end
        return n, byDef
    end
    local function make(lab, kind)
        local def = CAT.Def(kind, Spring.GetUnitDefID(lab))
        if not def then return false end
        Spring.GiveOrderToUnit(lab, -def, {}, {})
        return true
    end
    local function inQ(byDef, lab, kind)
        local def = CAT.Def(kind, Spring.GetUnitDefID(lab))
        return def and (byDef[def] or 0) or 0
    end
    local function airGroup()
        local out = {}
        for _, c in ipairs((S.opener and S.opener.groups and S.opener.groups.air) or {}) do if A.Valid(c.u) then out[#out + 1] = c.u end end
        return out
    end
    P.AirGroup = airGroup

    function P.UnitCreated(uid, def, builder, kind)
        if not builder then return end
        if builder == P.labs.air and kind == "aircon" and not P.aircon1 then
            P.aircon1 = uid
            A.Own(uid, "aap")
        elseif (builder == P.labs.front or P.labs.fwd[builder]) and kind == "rez" and (P.treeRez or 0) < C.TREE_REZ_FIRST then
            -- the first rez bots go to the trees on our side (the eco's reclaim.lua): energy fast (user 2026-12-11)
            P.treeRez = (P.treeRez or 0) + 1
        elseif (builder == P.labs.front or P.labs.fwd[builder]) and kind == "rez" then
            local n = 0
            for u, role in pairs(A.owner) do if role == "rez" and A.Valid(u) then n = n + 1 end end
            if n < C.FRONT_REZ + C.FWD_REZ then A.Own(uid, "rez") end            -- the rest go to the eco (trees)
        elseif builder == P.labs.front and kind == "con" and not P.fcon then
            P.fcon = uid                                                       -- the front con (2 nanos); later cons are the eco's
            A.Own(uid, "fcon")
        end
    end

    function P.OwnDestroyed(uid)
        if uid == P.aircon1 then P.aircon1 = nil end
        if uid == P.labs.air2 then P.labs.air2 = nil end
        if P.labs.fwd[uid] then P.labs.fwd[uid] = nil end
    end

    -- the T2 air plant: air con #1 builds it beside the T1 plant, the AIR group helps
    local function startAap(f)
        if P.aapJob or P.labs.air2 or not P.aircon1 or not A.Valid(P.aircon1) then return end
        local _, _, _, _, prog = Spring.GetUnitHealth(P.aircon1)
        if (prog or 0) < 1 then return end
        if (A.made.gunship or 0) < C.AAP_AT then return end
        if S.res.m.cur < C.AAP_MIN_M and S.res.m.inc < 30 then return end
        local def = CAT.Def("airlab2", Spring.GetUnitDefID(P.aircon1))
        local ax, az = A.Pos(P.labs.air)
        if not (def and ax) then return end
        -- (user 2026-12-12: "it is not building the t2 lab in range of a bunch of nanos") the spot most nanos reach: the nano with the most
        -- nanos within NANO_REACH, the plant beside it; else by the T1 plant
        local bx, bz, bn = ax, az, 0
        for _, n in ipairs(S.byClass.nano or {}) do
            local i = S.units[n]
            if i and i.built and A.owner[n] ~= "fnano" then
                local c = 0
                for _, o in ipairs(S.byClass.nano or {}) do
                    local j = S.units[o]
                    if j and j.built and D(i.x, i.z, j.x, j.z) < C.NANO_REACH then c = c + 1 end
                end
                if c > bn then bx, bz, bn = i.x, i.z, c end
            end
        end
        local site = (bn >= 2) and S.FindSite(def, bx, bz, { minR = 100, maxR = C.NANO_REACH - 80, facing = S.LabFacing() })
            or S.FindSite(def, ax, az, { minR = 150, maxR = 900, facing = S.LabFacing() })
        if not site then return end
        P.aapJob = S.tasks.Start({ key = "army:aap", kind = "airlab2", def = def, x = site.x, z = site.z, facing = S.LabFacing(), builder = P.aircon1,
                                   method = "walk", eta = 5, build = 30, army = true })
        for _, u in ipairs(airGroup()) do S.tasks.Assist(P.aapJob, u) end
        A.Log(string.format("T2 air plant started by air con %d at %.0f,%.0f %s", P.aircon1, site.x, site.z, A.Clock(f)))
    end

    local function airLabTick(lab, f)
        local n, byDef = queue(lab)
        if n >= C.DEPTH then return end
        local made = A.made.gunship or 0
        local total = made + inQ(byDef, lab, "gunship")
        if made >= C.SCOUT_AFTER and P.scouts < 1 then
            if make(lab, "scout") then P.scouts = P.scouts + 1; return end
        end
        if (A.air and A.air.WantScout and A.air.WantScout()) and inQ(byDef, lab, "scout") == 0 then
            if make(lab, "scout") then P.scouts = P.scouts + 1; return end
        end
        if made >= C.AIRCON_AT and not P.aircon1 and not P.labs.air2 and inQ(byDef, lab, "aircon") == 0 then
            if make(lab, "aircon") then return end
        end
        if made >= C.STORK_AFTER and A.front and A.front.WantStork and A.front.WantStork() and inQ(byDef, lab, "trans") == 0 then
            if make(lab, "trans") then return end
        end
        local figWant = (A.air and A.air.FigWant and A.air.FigWant(1)) or 0
        if figWant > A.Count("fig") + inQ(byDef, lab, "fig") then
            if make(lab, "fig") then return end
        end
        if total < C.BANSHEE_MAX then
            P.slot[lab] = (P.slot[lab] or 0) + 1
            if made >= C.ECO_AFTER and P.slot[lab] % C.ECO_EVERY == 0 then
                local kind, def = S.labs.PickFor(lab, true)
                if kind then Spring.GiveOrderToUnit(lab, -def, {}, {}); return end
            end
            make(lab, "gunship")
            return
        end
        local kind, def = S.labs.PickFor(lab, true)
        if kind then Spring.GiveOrderToUnit(lab, -def, {}, {}) end
    end

    local function air2Tick(lab, f)
        local n, byDef = queue(lab)
        if n >= C.DEPTH then return end
        -- fighters before the queue while enemy aircraft are about (game 9)
        local fig2First = (A.air and A.air.FigWant and A.air.FigWant(2)) or 0
        if fig2First > A.Count("fig2") + inQ(byDef, lab, "fig2") then
            if make(lab, "fig2") then return end
        end
        if P.t2i < #C.T2_QUEUE then
            P.t2i = P.t2i + 1
            make(lab, C.T2_QUEUE[P.t2i])
            return
        end
        if A.drop and A.drop.WantAbductor and A.drop.WantAbductor() and inQ(byDef, lab, "abductor") == 0 then
            if make(lab, "abductor") then return end
        end
        local fig2 = (A.air and A.air.FigWant and A.air.FigWant(2)) or 0
        if fig2 > A.Count("fig2") + inQ(byDef, lab, "fig2") then
            if make(lab, "fig2") then return end
        end
        make(lab, C.T2_LOOP)
    end

    -- a Pawn at the front of the queue while intruders outnumber the Pawns
    local function pawnPreempt(lab, byDef)
        if not C.PAWN_PREEMPT or not (A.front and A.front.intruders) then return false end
        local ni = #A.front.intruders
        if ni == 0 then return false end
        local want = math.min(C.PAWN_PREEMPT_MAX, ni * C.PAWN_PER_INTRUDER)
        local have = A.Count("pawn") + inQ(byDef, lab, "pawn")
        if have >= want or inQ(byDef, lab, "pawn") >= 2 then return false end
        local def = CAT.Def("pawn", Spring.GetUnitDefID(lab))
        if not def then return false end
        Spring.GiveOrderToUnit(lab, -def, {}, { "alt" })                -- a factory build order with alt goes to the front of its queue
        P.preemptN = (P.preemptN or 0) + 1
        if P.preemptN % 5 == 1 then A.Log(string.format("pawn preempt at lab %d: %d intruders, %d pawns (%d so far) %s", lab, ni, have, P.preemptN, A.Clock())) end
        return true
    end

    local function frontTick(lab, f)
        local n, byDef = queue(lab)
        if pawnPreempt(lab, byDef) then return end
        if n >= C.DEPTH then return end
        if P.fronti < #C.FRONT_QUEUE then
            P.fronti = P.fronti + 1
            make(lab, C.FRONT_QUEUE[P.fronti])
            return
        end
        local rez = 0
        for u, role in pairs(A.owner) do if role == "rez" and A.Valid(u) then rez = rez + 1 end end
        if rez + inQ(byDef, lab, "rez") < C.FRONT_REZ then make(lab, "rez"); return end
        P.slot[lab] = (P.slot[lab] or 0) + 1
        if P.slot[lab] % C.ECO_FRONT == 0 then
            local kind, def = S.labs.PickFor(lab, true)
            if kind then Spring.GiveOrderToUnit(lab, -def, {}, {}); return end
        end
        -- (user 2026-12-12: "Ticks/pawns are better then cents after the first 2-4 cents since they are much faster can can raid anything
        -- that is exposed ... the cents are more there to be able to kill commanders and break the front open") CENT_EARLY Centurions,
        -- then 1 in CENT_EVERY; the rest raiders: a Tick while Ticks are wanted, else a Pawn
        if (A.made.cent or 0) + inQ(byDef, lab, "cent") < C.CENT_EARLY then make(lab, "cent"); return end
        P.mix = (P.mix or 0) + 1
        if P.mix % C.CENT_EVERY == 0 then make(lab, "cent"); return end
        if not C.TICKS_FIRST_ONLY and A.ticks and A.ticks.Want and A.ticks.Want() and inQ(byDef, lab, "tick") == 0 then make(lab, "tick"); return end
        make(lab, "pawn")
    end

    local function fwdTick(lab, f)
        local n, byDef = queue(lab)
        if pawnPreempt(lab, byDef) then return end
        if n >= C.DEPTH then return end
        P.slot[lab] = (P.slot[lab] or 0) + 1
        if P.slot[lab] % C.ECO_FRONT == 0 then
            local k2, def = S.labs.PickFor(lab, true)
            if k2 then Spring.GiveOrderToUnit(lab, -def, {}, {}); return end
        end
        P.fwdi[lab] = (P.fwdi[lab] or 0) % #C.FWD_LOOP + 1
        local kind = C.FWD_LOOP[P.fwdi[lab]]
        if kind == "tick" and C.TICKS_FIRST_ONLY then kind = "pawn" end
        if kind == "rez" then
            local lx, lz = A.Pos(lab)
            local near = 0
            for u, role in pairs(A.owner) do
                if role == "rez" and A.Valid(u) then local x, z = A.Pos(u); if x and D(x, z, lx, lz) < 1500 then near = near + 1 end end
            end
            if near >= C.FWD_REZ then kind = "cent" end
        end
        make(lab, kind)
    end

    function P.AddForwardLab(lab)
        P.labs.fwd[lab] = true
        S.labHold[lab] = "army"
    end

    -- the AIR group: guard the newest air plant; a solar when energy stalls; repair hurt aircraft at home
    local function airGroupTick(f)
        local lab = (P.labs.air2 and A.Valid(P.labs.air2)) and P.labs.air2 or P.labs.air
        if not (lab and A.Valid(lab)) then return end
        local lx, lz = A.Pos(lab)
        local e = S.res.e
        for j, _ in pairs(P.solarJobs) do if j.ended then P.solarJobs[j] = nil end end
        local nSolar = 0
        for _ in pairs(P.solarJobs) do nSolar = nSolar + 1 end
        local stall = e.cur < C.SOLAR_E_FRAC * e.stor and e.inc < e.pull
        -- hurt aircraft near home
        local hurt = {}
        for u, info in pairs(A.units) do
            if A.Valid(u) and UnitDefs[info.def].canFly then
                local fr = A.HpFrac(u)
                local x, z = A.Pos(u)
                if fr < C.REPAIR_BELOW and x and D(x, z, lx, lz) < C.REPAIR_R then hurt[#hurt + 1] = u end
            end
        end
        local hi = 1
        for _, c in ipairs(airGroup()) do
            local job = S.tasks.JobOf(c)
            if A.drop and A.drop.Has and A.drop.Has(c) then
                -- out on a commander drop
            elseif job and not job.ended then
                -- busy building (the T2 plant, a solar)
            elseif stall and nSolar < C.SOLAR_MAX and S.res.m.cur > 160 then
                local def = CAT.Def("solar", Spring.GetUnitDefID(c))
                local site = def and S.FindSite(def, lx, lz, { minR = 120, maxR = 600, step = 48 })
                if site then
                    local j = S.tasks.Start({ key = "army:solar:" .. c, kind = "solar", def = def, x = site.x, z = site.z, builder = c, method = "walk",
                                              eta = 3, build = 10, army = true })
                    P.solarJobs[j] = true
                    nSolar = nSolar + 1
                    A.Forget(c)
                end
            elseif hurt[hi] then
                A.Order(c, "rep" .. hurt[hi], CMD.REPAIR, { hurt[hi] }, {}, 150)
                hi = hi + 1
            else
                A.Order(c, "guard" .. lab, CMD.GUARD, { lab }, {})
            end
        end
    end

    -- the remote commanders' solars
    P.remote, P.remoteQ = {}, {}
    local function remoteSolars(f)
        if not C.REMOTE_SOLARS or P.remoteDone then return end
        local rest = (S.opener and S.opener.groups and S.opener.groups.rest) or {}
        local lineLeft = false
        if C.REMOTE_LINE then
            for _, c in ipairs(rest) do
                local q = P.remoteQ[c.u]
                if A.Valid(c.u) and (not q or #q.mexes > 0 or (P.remote[c.u] and not P.remote[c.u].ended)) then lineLeft = true end
            end
        end
        if (not C.REMOTE_LINE and (f > C.REMOTE_SOLAR_S * 30 or S.res.e.inc >= C.REMOTE_E_DONE)) or (C.REMOTE_LINE and not lineLeft) then
            for _, c in ipairs(rest) do if A.Valid(c.u) and S.tasks.ReservedBy(c.u) == "army:solar" then S.tasks.Unreserve(c.u) end end
            P.remoteDone = true
            A.Log(string.format("remote solars done %s (energy +%.0f)", A.Clock(f), S.res.e.inc))
            return
        end
        for _, c in ipairs(rest) do
            local u = c.u
            if A.Valid(u) then
                if not S.tasks.ReservedBy(u) then
                    local j = S.tasks.JobOf(u)
                    if j and not j.ended and j.builder == u then S.tasks.Cancel(j, "remote solars") end
                    S.tasks.Reserve(u, "army:solar")
                end
                if S.tasks.ReservedBy(u) == "army:solar" then
                    -- (as the user's back commanders: 3 mexes each, then solars) the nearest free mexes first, then solars; a failed
                    -- site pushes the next search a ring further out (game 21: the back-corner commander's solars were dropped / timed out)
                    local q = P.remoteQ[u]
                    if not q then
                        q = { mexes = {}, fails = 0 }
                        local spots = {}
                        for _, sp in ipairs(S.map.mex) do
                            if sp.state == "free" and sp.ours then spots[#spots + 1] = { sp = sp, d = D(c.x, c.z, sp.x, sp.z) } end
                        end
                        table.sort(spots, function(a, b) return a.d < b.d end)
                        if C.REMOTE_LINE then
                            -- the walk: nearest-neighbour chain from the commander (spots another back commander is nearer to are its)
                            local pool = {}
                            for _, e in ipairs(spots) do
                                local mine = e.d < C.REMOTE_LINE_R
                                for _, o in ipairs(rest) do
                                    if o.u ~= u and A.Valid(o.u) and D(o.x, o.z, e.sp.x, e.sp.z) < e.d then mine = false end
                                end
                                if mine then pool[#pool + 1] = e.sp end
                            end
                            local px, pz = c.x, c.z
                            while #pool > 0 and #q.mexes < C.REMOTE_LINE_MAX do
                                local bi, bd
                                for i, sp in ipairs(pool) do local d = D(px, pz, sp.x, sp.z); if not bd or d < bd then bi, bd = i, d end end
                                local sp = table.remove(pool, bi)
                                q.mexes[#q.mexes + 1] = sp; px, pz = sp.x, sp.z
                            end
                            A.Log(string.format("remote line %d: %d mexes %s", u, #q.mexes, A.Clock(f)))
                        else
                            for i = 1, math.min(C.REMOTE_MEXES, #spots) do if spots[i].d < 900 then q.mexes[#q.mexes + 1] = spots[i].sp end end
                        end
                        P.remoteQ[u] = q
                    end
                    local j = P.remote[u]
                    if j and j.ended and j.state ~= "done" then q.fails = q.fails + 1 end
                    if not j or j.ended then
                        P.remote[u] = nil
                        q.n = (q.n or 0) + 1
                        local mx
                        local eShort = (S.res.e.cur < C.REMOTE_LINE_E_FRAC * math.max(1, S.res.e.stor or 1000) and S.res.e.inc < (S.res.e.pull or 0))
                            or S.res.e.inc < C.REMOTE_LINE_E_PER_M * S.res.m.inc
                        if C.REMOTE_LINE then
                            if not eShort or #q.mexes == 0 then
                                mx = table.remove(q.mexes, 1)
                                while mx and mx.state ~= "free" do mx = table.remove(q.mexes, 1) end
                            end
                        elseif q.n % 2 == 0 then                            -- every other job a mex: solar, mex, solar, mex ...
                            mx = table.remove(q.mexes, 1)
                            while mx and mx.state ~= "free" do mx = table.remove(q.mexes, 1) end
                        end
                        if mx then
                            local def = CAT.Def("mex", Spring.GetUnitDefID(u))
                            if def then
                                P.remote[u] = S.tasks.Start({ key = "army:rmex:" .. u .. ":" .. mx.i, kind = "mex", def = def, x = mx.x, z = mx.z, spot = mx,
                                                              builder = u, method = "walk", eta = 4, build = 6, army = true })
                            end
                        else
                            local def = CAT.Def("solar", Spring.GetUnitDefID(u))
                            local ux, uz = A.Pos(u)
                            local r0 = 60 + 120 * q.fails
                            local site = def and S.FindSite(def, ux or c.x, uz or c.z, { minR = r0, maxR = r0 + C.REMOTE_SOLAR_R, step = 48 })
                            if site then
                                P.remote[u] = S.tasks.Start({ key = "army:rsolar:" .. u, kind = "solar", def = def, x = site.x, z = site.z, builder = u,
                                                              method = "walk", eta = 2, build = 9, army = true })
                            end
                        end
                    end
                end
            end
        end
    end

    local CMD_PRIORITY = (Game and Game.CustomCommands and Game.CustomCommands.GameCMD and Game.CustomCommands.GameCMD.PRIORITY) or 34571
    P.prio = {}
    local function setPrio(u, p)
        if not (u and A.Valid(u)) or P.prio[u] == p then return end
        P.prio[u] = p
        Spring.GiveOrderToUnit(u, CMD_PRIORITY, { p }, {})
    end
    local function priorities(f)
        local early = f < C.PRIO_S * 30
        local low = early and 0 or 1
        setPrio(P.labs.front, low)
        for _, c in ipairs((S.opener and S.opener.groups and S.opener.groups.front) or {}) do setPrio(c.u, low) end
        for u, role in pairs(A.owner) do if role == "fnano" then setPrio(u, low) end end
        setPrio(P.labs.air, 1)
        for _, u in ipairs(airGroup()) do setPrio(u, 1) end
        if not early and not P.prioDone then
            P.prioDone = true
            A.Log(string.format("front back to high priority %s", A.Clock(f)))
        end
    end

    local function reserve()
        local total = 0
        local function add(lab, extraBP)
            if not (lab and A.Valid(lab)) then return end
            local q = Spring.GetFactoryCommands(lab, 1)
            local c = type(q) == "table" and q[1]
            if not (c and c.id and c.id < 0) then return end
            local ud, ld = UnitDefs[-c.id], UnitDefs[Spring.GetUnitDefID(lab)]
            if not (ud and ld) then return end
            local x, z = A.Pos(lab)
            local bp = (ld.buildSpeed or 0) + (extraBP or 0) + S.NanoBP(x, z, 400)
            total = total + bp * (ud.metalCost or 0) / math.max(1, ud.buildTime or 1)
        end
        local airBP = 0
        for _, c in ipairs(airGroup()) do airBP = airBP + (UnitDefs[Spring.GetUnitDefID(c)].buildSpeed or 0) end
        add(P.labs.air2 or P.labs.air, airBP)
        if P.labs.air2 then add(P.labs.air, 0) end
        add(P.labs.front, 0)
        for lab in pairs(P.labs.fwd) do add(lab, 0) end
        S.armyReserveM = total * C.RESERVE_K
    end

    function P.Tick(f)
        local O = S.opener
        if O and O.labs then
            if O.labs.air and not P.labs.air then P.labs.air = O.labs.air; A.Milestone("airlab") end
            if O.labs.front and not P.labs.front then P.labs.front = O.labs.front; A.Milestone("frontlab") end
        end
        if P.aapJob and P.aapJob.state == "done" and not P.labs.air2 then
            P.labs.air2 = P.aapJob.uid
            S.labHold[P.labs.air2] = "army"
            A.Milestone("airlab2")
            if P.aircon1 and A.Valid(P.aircon1) then A.Release(P.aircon1) end      -- the eco has it now
        elseif P.aapJob and P.aapJob.state == "failed" and not P.labs.air2 then
            A.Log("T2 air plant job failed: " .. tostring(P.aapJob.why))
            P.aapJob = nil
        end
        startAap(f)
        if P.labs.air and A.Valid(P.labs.air) then airLabTick(P.labs.air, f) end
        if P.labs.air2 and A.Valid(P.labs.air2) then air2Tick(P.labs.air2, f) end
        if P.labs.front and A.Valid(P.labs.front) then frontTick(P.labs.front, f) end
        for lab in pairs(P.labs.fwd) do if A.Valid(lab) then fwdTick(lab, f) end end
        airGroupTick(f)
        remoteSolars(f)
        if f % 30 < 15 then priorities(f) end
        reserve()
        if (A.made.gunship or 0) >= C.BANSHEE_MAX then A.Milestone("banshee" .. C.BANSHEE_MAX) end
    end

    function P.UnitFinished(uid, def, kind)
        if kind == "abductor" then A.Milestone("abductor") end
        if kind == "gunship" and (A.made.gunship or 0) == 1 then A.Milestone("banshee1") end
    end

    return P
end

return M
