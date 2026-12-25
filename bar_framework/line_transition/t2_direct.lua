-- bar_framework/line_transition/t2_direct.lua
-- T2_DIRECT (2026-12-22, user: "it should go t2 air faster ... After t2 air it is t2 bots for mammoths ... I want to try teching very quickly"; questions #90)
-- The first T2 labs go up BY THE LINE, where the build power already stands, not through the spine's upgrade path: in game 20261222_231044 the T2 air
-- lab was decided at 5:42 (income 123) and stood at 10:56 -- it waited for a free spine slot, its 20 nanos and a con, not for metal (19.8k banked).
--   LT.CFG.T2_DIRECT = { { LAB = "coraap", INC = 110 }, { LAB = "coralab", INC = 400, DOOR = true } }      in this order, one at a time
--   * due at INC metal income (and AFTER_S seconds after the one before it stands)
--   * site: the legal spot with the most finished band nanos in reach; planned band cells it covers are closed.  DOOR: ground units need a way out
--   * FOR = the next entry's lab: a dedicated spot beside the place kept for that one, off the bands (Beside)
--   * builder: the nearest band con that can place it (coraap: a T1 AIR con, coralab: a bot con), urgent; every nano in reach goes onto the frame
--   * a T2 air lab built here is the T2 pass's lab (band_t2.lua ExtraLab: its T2 con first; no spine slot is asked for while it stands or is on its way)
--   * EAT = { "corvp", "corlab", "corap" } on an entry (2026-12-23, user: "make sure you eat the t1 vech lab the bot lab blocks the exit and we would rather
--     have bp on the t2 labs ... just get rid of the t1 labs"): once it stands, the T1 labs of these kinds then within EAT_R of it (not the spine's) are reclaimed by the nanos.  A vehicle
--     or air lab only while another of its kind stands (the spine is asked for one); the vehicle lab after EAT_WAIT_S in any case (its door is blocked)
--   * CLEAR = true on an entry (user 2026-12-24, game chase1 10:04: "Units got stuck in the t1 lab that is behind the t2 lab. Just reclaim that lab before making the t2
--     one": 13 Gators + 4 scouts, 1.4k, ~10% of the army): a T1 ground lab whose way out this lab's place would close is eaten from the moment the place is chosen, while the
--     con drives there.  Every other entry keeps off the fronts of ALL our ground labs (the opening lab and the spine's were not looked at, only the ones built here)
--   * WHEN = { SHORT, BANK, BANK_S, HOLD_S } on an entry (2026-12-23, game n25): a further lab, not in the order above: due once the skirmish need has been SHORT units short with
--     BANK metal (and BANK_S seconds of income) banked for HOLD_S.  One lab with 1,200 build power spends ~40 m/s on Banishers (30 build time a metal); there the spine's next
--     lab waited 220 s for a con while the bank went to 113k.  With CON = "coracv", CON_LAB = "coravp" the standing lab makes the builder: no T1 lab, no walk to the front
--   * REPEAT = N on a WHEN entry (2026-12-23, game n35, tracking_log #64: 217k banked, energy full, 242 of 415 nanos idle, 38 of 100 wanted Banishers, three labs of 800-1,600 build
--     power; the two extra labs had stood 14 and 23 s after they were due): when it stands the entry is due again, N labs in all.  Its spot counts the nanos no
--     lab of ours reaches yet, idle ones most
--   * FIRST_KEEP = N (2026-12-23, game n73: 3 T2 cons in 5 minutes with 2-3 areas waiting, the lab at 9-24% of its build power and fighters put ahead of the con): while the
--     T2 pass is short of cons (mb.bandConNeed) and fewer than N of FIRST stand, the lab keeps HIGH priority and takes no other orders
--   * INC_HOLD_S (2026-12-23, game n71): INC must have held this long: the refund of an eaten lab reads as income (376 v 209 real) and made the T2 air lab due 40 s
--     early: 3 fusions at 212 m/s while the other side added 40 mexes
--   * PAR = { N, BANK_S } on a REPEAT entry (2026-12-23, game n72: 27-41k banked, 1,000-1,300 m/s, 5-6 labs, their Gators walked in at 13:30): while BANK_S seconds of
--     income are banked the next one does not wait for the one going up, N at once
--   * WHEN.BEHIND = { K, BANK }: also due while our army is worth under K x the enemy's (enemy_model armyEst) with BANK metal banked, for HOLD_S
--   * LATE = { S, INC }: also due from S seconds on at the lower income INC (game n49: 350 m/s only came at 10:44, the first T2 area at 14:03)
--   * UNLESS = true: skipped when one of that lab stands or goes up already (the spine's)
--   * FIRST = "coraca": until the first of these is out, the lab and the nanos in reach work on it at HIGH priority (n49: 135 s for one constructor)
--            LEAD (nil = off; 2026-12-24, #247, twelve games: placed 8:57-11:37 while behind, the T2 air lab had its first con 137 s, 149 s, 7 min after or never, 45-60 s in most games ahead; 2.9k = 12 Brutes):
--            the lower income does not count while our ground army is under LEAD x what they are thought to have (INC itself still does)
--   * AFTER_ARMY = true (user 2026-12-23, game blitz1: "just do it after 5k in army"): waits for mb.matchFirst.ready (match_first.lua: SPENT metal in ground army, not outmatched)
--   * FREE = true (2026-12-24): on its own, neither waits for the entry before it nor holds up the one after it.  KEEP = true: no EAT takes it
--   * REDO = seconds: a lost lab is due again that long after, while no other of its kind stands
-- [T2D] rows.
local M = {}
local CBM = VFS.Include("LuaUI/Widgets/bar_framework/con_broker.lua")
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")

function M.Install(X)
    local Clock = X.Clock
    local function Log(f, fmt, ...) Spring.Echo("[T2D] " .. Clock(f or 0) .. " " .. string.format(fmt, ...)) end
    local function Alive(id) return id ~= nil and Spring.GetUnitDefID(id) ~= nil and not Spring.GetUnitIsDead(id) end
    local TAG = "t2direct"
    local WantCon

    -- THE WAY OUT (2026-12-23, game n4: the T2 vehicle lab stood in a field of winds and mexes with 16 between them; its three Banishers sat on the pad from 6:37 to
    -- the end, and the mirror's lab stopped at 16:00 the same way.  Only the two lab widths before the door were looked at).  From the door straight out of the bands:
    -- the planned cells in a corridor HALF wide each side, whether anything already stands in it, and its length.
    local HALF = 56
    local DIRS = { [0] = { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
    local function Corridor(T, x, z, f)
        local d = DIRS[f or 0]
        if not T.t2dBox or T.frame - T.t2dBox.f > 300 then
            local b = { f = T.frame, x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9 }
            for _, L in ipairs({ T.L.slots or {}, T.L.nanos or {} }) do
                for _, c in ipairs(L) do b.x0, b.x1, b.z0, b.z1 = math.min(b.x0, c.wx), math.max(b.x1, c.wx), math.min(b.z0, c.wz), math.max(b.z1, c.wz) end
            end
            T.t2dBox = b
        end
        local b = T.t2dBox
        local len = d[1] > 0 and b.x1 - x or d[1] < 0 and x - b.x0 or d[2] > 0 and b.z1 - z or z - b.z0
        len = math.max(160, math.min(1600, len + 96))
        local ex, ez = x + d[1] * len, z + d[2] * len
        local rx0, rx1 = math.min(x, ex) - (d[1] == 0 and HALF or 0), math.max(x, ex) + (d[1] == 0 and HALF or 0)
        local rz0, rz1 = math.min(z, ez) - (d[2] == 0 and HALF or 0), math.max(z, ez) + (d[2] == 0 and HALF or 0)
        return rx0, rz0, rx1, rz1, len
    end
    local function InWay(c, rx0, rz0, rx1, rz1) return c.wx > rx0 - 24 and c.wx < rx1 + 24 and c.wz > rz0 - 24 and c.wz < rz1 + 24 end
    -- our own buildings in the corridor of the lab at x, z (not the lab itself)
    local function Blockers(T, x, z, f)
        local rx0, rz0, rx1, rz1 = Corridor(T, x, z, f)
        local out = {}
        for _, u in ipairs(Spring.GetUnitsInRectangle(rx0 - 24, rz0 - 24, rx1 + 24, rz1 + 24, T.teamID) or {}) do
            local ud = UnitDefs[Spring.GetUnitDefID(u) or -1]
            if ud and (ud.speed or 0) == 0 then
                local ux, _, uz = Spring.GetUnitPosition(u)
                if math.max(math.abs(ux - x), math.abs(uz - z)) > 60 then out[#out + 1] = { u = u, d = ud } end
            end
        end
        return out
    end
    local function CloseWay(T, st, x, z, f, quiet)
        local rx0, rz0, rx1, rz1, len = Corridor(T, x, z, f)
        local n = 0
        st.closed = st.closed or {}
        for _, L in ipairs({ T.L.slots or {}, T.L.nanos or {} }) do
            for _, c in ipairs(L) do
                if c.state == "free" and InWay(c, rx0, rz0, rx1, rz1) then c.state = "reserved"; st.closed[#st.closed + 1] = c; n = n + 1 end
            end
        end
        if not quiet then Log(T.frame, "%s: its way out, %.0f long, is kept open (%d planned cells closed)", st.e.LAB, len, n) end
    end
    -- FIRST: the lab's first unit of that type, every 2 s until one is out
    local function First(T, st, frame)
        local d = UnitDefNames[st.e.FIRST]
        if (st.firstOk and not st.e.FIRST_KEEP) or not d or not Alive(st.uid) or st.state ~= "done" or frame - (st.firstF or -1e9) < 60 then return end
        st.firstF = frame
        st.hot = st.hot or {}
        local n = 0
        for _, u in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {}) do if not Spring.GetUnitIsBeingBuilt(u) then n = n + 1 end end
        if n > 0 and not st.firstOk then
            st.firstOk = true
            Log(frame, "the first %s is out, %.0f s after the %s stood", st.e.FIRST, (frame - (st.doneF or frame)) / 30, st.e.LAB)
        end
        if st.firstOk then
            local mb = T.WG and T.WG.MetalBot
            local need = mb and mb.bandConNeedF and frame - mb.bandConNeedF <= 300 and mb.bandConNeed or 0
            if not st.e.FIRST_KEEP or need <= 0 or n >= st.e.FIRST_KEEP or mb.airDeny then
                for id in pairs(st.hot) do if Alive(id) then BPR.SetLow(id) end end
                st.hot = {}
                return
            end
            local lbk = T.WG.LabBroker
            if lbk and lbk.lb and lbk.LB.Hold then lbk.LB.Hold(lbk.lb, st.uid, frame + 90) end
        end
        if not st.hot[st.uid] then st.hot[st.uid] = true; BPR.SetHigh(st.uid) end
        local b, NANO = Spring.GetUnitIsBuilding(st.uid), T.BP.NANO
        if not (b and NANO and Spring.GetUnitDefID(b) == d.id) then return end
        for _, nid in ipairs(T.BP.NanosInRange(st.x, st.z) or {}) do
            if NANO.Assist(NANO.PRIO.HANDOFF, nid, b) and not st.hot[nid] then st.hot[nid] = true; BPR.SetHigh(nid) end
        end
    end
    -- a unit that cannot leave the pad: what is in the way goes (winds, mexes, nanos: under 250 metal; nothing dearer)
    local function DoorWatch(T, st, frame)
        local stuck
        st.onPad = st.onPad or {}
        for _, u in ipairs(Spring.GetUnitsInCylinder(st.x, st.z, 80, T.teamID) or {}) do
            local ud = UnitDefs[Spring.GetUnitDefID(u) or -1]
            if ud and (ud.speed or 0) > 0 and not ud.canFly and not Spring.GetUnitIsBeingBuilt(u) then
                st.onPad[u] = st.onPad[u] or frame
                if frame - st.onPad[u] >= 15 * 30 then stuck = u end
            else st.onPad[u] = nil end
        end
        for u in pairs(st.onPad) do
            local x, _, z = Spring.GetUnitPosition(u)
            if not x or (x - st.x) ^ 2 + (z - st.z) ^ 2 > 100 * 100 then st.onPad[u] = nil end
        end
        -- what is in the way is RECLAIMED (user 2026-12-24, #206: "build a radar in frount of the lab exit and then self d the radar ... killed 2 cons for no reason"; game ow1n 6:36: the radar's
        -- blast took both cons beside it, and the crew built it again twice).  It blows up only after BLOW_S without anyone to eat it, and with none of ours within BLOW_R
        -- (bw1n 12:42-15:02: every wind eaten freed its cell and was built again before the next look, one unit on the pad the whole time)
        if st.eat and next(st.eat) then st.shutF = frame end
        if st.shutF and frame - st.shutF <= 30 * 30 then CloseWay(T, st, st.x, st.z, st.f or 0, true) end
        for u, f in pairs(st.eat or {}) do
            if not Alive(u) then st.eat[u] = nil
            else
                local n = T.BP.NANO and T.BP.NANO.EatAll(u) or 0
                local ux, _, uz = Spring.GetUnitPosition(u)
                local ours = false
                for _, w in ipairs(Spring.GetUnitsInCylinder(ux, uz, 200, T.teamID) or {}) do
                    local wd = UnitDefs[Spring.GetUnitDefID(w) or -1]
                    if wd and (wd.speed or 0) > 0 and not wd.canFly then
                        ours = true
                        if n == 0 and wd.canReclaim and Spring.GetUnitCurrentCommand(w) ~= (CMD.RECLAIM or 90) then Spring.GiveOrderToUnit(w, CMD.RECLAIM or 90, { u }, {}); n = 1 end
                    end
                end
                if not ours and frame - f >= 20 * 30 then Spring.GiveOrderToUnit(u, CMD.SELFD or 65, {}, {}); st.eat[u] = nil end
            end
        end
        if not stuck or frame - (st.blowF or -1e9) < 20 * 30 then return end
        st.blowF = frame
        CloseWay(T, st, st.x, st.z, st.f or 0)
        local n, dear, names = 0, "", ""
        for _, b in ipairs(Blockers(T, st.x, st.z, st.f or 0)) do
            if (b.d.metalCost or 0) >= 250 then dear = dear .. " " .. b.d.name end
            if (b.d.metalCost or 0) < 250 then n = n + 1; st.eat = st.eat or {}; st.eat[b.u] = st.eat[b.u] or frame; names = names .. " " .. b.d.name end
        end
        Log(frame, "unit %d cannot leave the %s: %d buildings in its way are reclaimed (%s)%s", stuck, st.e.LAB, n, names, dear ~= "" and ", too dear to remove:" .. dear or "")
    end

    -- our ground labs, and whether a building of `half` at x, z closes one's way out (nearer to its door than FRONT)
    local FRONT = 64
    local groundLab = {}                                      -- [defID] = tech level of a lab that makes ground units, false otherwise
    local function GroundLab(d)
        if groundLab[d] == nil then
            local ud, ok = UnitDefs[d], false
            if ud and ud.isFactory then
                for _, b in ipairs(ud.buildOptions or {}) do local o = UnitDefs[b]; if o and (o.speed or 0) > 0 and not o.canFly then ok = true; break end end
            end
            groundLab[d] = ok and (tonumber((ud.customParams or {}).techlevel) or 1) or false
        end
        return groundLab[d]
    end
    local function Half(ud) return 4 * math.max(ud.xsize or 12, ud.zsize or 12) end
    local function GroundLabs(T)
        local out = {}
        for _, u in ipairs(Spring.GetTeamUnits(T.teamID) or {}) do
            local d = Spring.GetUnitDefID(u)
            local tech = d and GroundLab(d)
            if tech and not Spring.GetUnitIsBeingBuilt(u) and not (T.t2dEating and T.t2dEating[u]) then
                local x, _, z = Spring.GetUnitPosition(u)
                out[#out + 1] = { u = u, d = d, tech = tech, x = x, z = z, f = Spring.GetUnitBuildFacing(u) or 0, half = Half(UnitDefs[d]) }
            end
        end
        return out
    end
    -- would a building of def at x, z stand in the way out of one of our ground labs, standing or planned?  (forward_crew / contain ask before they build)
    function X.InLabWay(T, def, x, z)
        if not T.labWays or T.frame - T.labWaysF >= 30 then
            T.labWays, T.labWaysF = {}, T.frame
            for _, l in ipairs(GroundLabs(T)) do T.labWays[#T.labWays + 1] = { Corridor(T, l.x, l.z, l.f) } end
            for _, o in ipairs(T.t2d or {}) do if o.x and (Alive(o.uid) or o.state == "queued") then T.labWays[#T.labWays + 1] = { Corridor(T, o.x, o.z, o.f or 0) } end end
        end
        local h = Half(def)
        for _, w in ipairs(T.labWays) do if x > w[1] - h and x < w[3] + h and z > w[2] - h and z < w[4] + h then return true end end
        return false
    end
    local function Closes(l, x, z, half)
        local d = DIRS[l.f] or DIRS[0]
        local front, side = (x - l.x) * d[1] + (z - l.z) * d[2], math.abs((x - l.x) * d[2] - (z - l.z) * d[1])
        return front > 0 and front < l.half + half + FRONT and side < half + 40
    end
    -- CLEAR: eat the T1 ground labs a lab of ours at x, z closes in
    local function ClearFront(T, st, x, z, def, frame)
        local NANO = T.BP.NANO
        if not NANO then return end
        st.clear = st.clear or {}
        for _, l in ipairs(GroundLabs(T)) do
            if l.tech == 1 and l.u ~= st.uid and Closes(l, x, z, Half(def)) then
                st.clear[l.u] = frame
                T.t2dEating = T.t2dEating or {}
                T.t2dEating[l.u] = frame
                Spring.GiveOrderToUnit(l.u, CMD.STOP, {}, {})
                Log(frame, "%s %d at (%.0f, %.0f) is eaten: the %s at (%.0f, %.0f) closes its way out", UnitDefs[l.d].name, l.u, l.x, l.z, def.name, x, z)
            end
        end
        for u, f in pairs(st.clear) do
            if not Alive(u) then
                Log(frame, "lab %d in the way is GONE after %.0f s", u, (frame - f) / 30)
                st.clear[u], T.t2dEating[u] = nil, nil
            else NANO.EatAll(u) end
        end
    end

    -- the spot: TestBuildOrder over a 32 grid round the finished band nanos
    local function Spot(T, def, door, spread, clear, fwd)
        local ns, x0, x1, z0, z1 = {}, 1e9, -1e9, 1e9, -1e9
        for _, s in ipairs(T.L.nanos or {}) do
            if s.state == "nano" and s.unitID and Alive(s.unitID) and not Spring.GetUnitIsBeingBuilt(s.unitID) then
                ns[#ns + 1] = { wx = s.wx, wz = s.wz, w = 1, uid = s.unitID }
                x0, x1, z0, z1 = math.min(x0, s.wx), math.max(x1, s.wx), math.min(z0, s.wz), math.max(z1, s.wz)
            end
        end
        if #ns == 0 then return end
        -- (2026-12-23, game n49: the T2 air lab went up 192 in front of the T2 vehicle lab's door, whose units then sat on the pad from 12:15 to the end)
        local ways = {}
        for _, o in ipairs(T.t2d or {}) do
            if o.e.DOOR and o.x and (Alive(o.uid) or o.state == "queued") then ways[#ways + 1] = { Corridor(T, o.x, o.z, o.f or 0) } end
        end
        local fronts, half = {}, Half(def)
        for _, l in ipairs(GroundLabs(T)) do if not (clear and l.tech == 1) then fronts[#fronts + 1] = l end end
        if spread then
            local labs = {}
            for _, o in ipairs(T.t2d or {}) do if o.x and (Alive(o.uid) or o.state == "queued") then labs[#labs + 1] = o end end
            for _, q in ipairs(ns) do
                local k = 0
                for _, o in ipairs(labs) do if (q.wx - o.x) ^ 2 + (q.wz - o.z) ^ 2 <= 400 * 400 then k = k + 1 end end
                q.w = (Spring.GetUnitIsBuilding(q.uid) and 0.4 or 1) / (1 + k) ^ 2
            end
        end
        local best
        local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        -- FWD (an entry's option; user 2026-12-24: "the first t3 lab was also built far back", #217; game lk1: at x 1,056, 2,000 behind our start, with 2 nanos in reach: a Shiva walks 45 a second,
        -- round the whole base, 2:20 to the front): a place 1,000 nearer to the middle of the map is worth this many nanos in reach
        local gx, gz = (Game.mapSizeX or 0) / 2 - mx, (Game.mapSizeZ or 0) / 2 - mz
        local gl = math.max(1, math.sqrt(gx * gx + gz * gz))
        gx, gz = gx / gl * (fwd or 0) / 1000, gz / gl * (fwd or 0) / 1000
        -- SPEED (2026-12-24, user: "make sure nothing grows out of control as unit count does"; lu9m: single frames of 283-848 ms, 96% of them here): every place used to be
        -- held against every planned cell of the base, four ways round.  Now: only the free cells, those near the place's column; the places in order of their score before
        -- the costly checks, stopping at the first that cannot win.  Same result (ties: the first in x, z order, as before).
        local free, L1 = {}, T.L.slots or {}
        for _, c in ipairs(L1) do if c.state == "free" then free[#free + 1] = c end end
        local nSlots = #free
        for _, c in ipairs(T.L.nanos or {}) do if c.state == "free" then free[#free + 1] = c end end
        local cand = {}
        -- (each nano is added to the places of the column it reaches, each cell to the few it lies under, instead of every place asking every nano)
        local zb = z0 - 320
        local rows = math.floor((z1 + 320 - zb) / 32)
        for x = x0 - 320, x1 + 320, 32 do
            local n, nw, pen, any = {}, {}, {}, false
            for i = 1, #ns do
                local q = ns[i]
                local h2 = 380 * 380 - (q.wx - x) ^ 2
                if h2 >= 0 then
                    any = true
                    local h, c = math.sqrt(h2) + 1, q.wz - zb
                    for r = math.max(0, math.ceil((c - h) / 32)), math.min(rows, math.floor((c + h) / 32)) do
                        if (q.wx - x) ^ 2 + (q.wz - (zb + 32 * r)) ^ 2 <= 380 * 380 then n[r] = (n[r] or 0) + 1; nw[r] = (nw[r] or 0) + q.w end
                    end
                end
            end
            for i = 1, any and nSlots or 0 do
                local c = free[i]
                if math.abs(c.wx - x) < 104 then
                    local o = c.wz - zb
                    for r = math.max(0, math.ceil((o - 104) / 32)), math.min(rows, math.floor((o + 104) / 32)) do
                        if math.abs(o - 32 * r) < 104 then pen[r] = (pen[r] or 0) + 1 end
                    end
                end
            end
            for r = 0, any and rows or -1 do
                if n[r] then
                    local z = zb + 32 * r
                    local s = nw[r] - 0.001 * math.sqrt((x - mx) ^ 2 + (z - mz) ^ 2) + (x - mx) * gx + (z - mz) * gz
                    for _ = 1, pen[r] or 0 do s = s - 0.3 end                    -- (a planned cell under it costs a little)
                    cand[#cand + 1] = { s = s, x = x, z = z, n = n[r], i = #cand + 1 }
                end
            end
        end
        table.sort(cand, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.i < b.i end)
        for ci = 1, #cand do
            local q = cand[ci]
            local s = q.s
            if best and s < best.s then break end
            local function Wins(v) return not best or v > best.s or (v == best.s and q.i < best.i) end
            for f = 0, door and 3 or 0 do
                local bx, bz = T.BP.SnapToBuildGrid(def.id, q.x, q.z, f)
                local ok, s1 = Wins(s), s
                local rx0, rz0, rx1, rz1, len
                if ok and door then
                    rx0, rz0, rx1, rz1, len = Corridor(T, bx, bz, f)
                    s1 = s - len / 500
                    ok = Wins(s1)
                end
                for i = 1, ok and #ways or 0 do
                    local w = ways[i]
                    if bx > w[1] - 56 and bx < w[3] + 56 and bz > w[2] - 56 and bz < w[4] + 56 then ok = false; break end
                end
                for i = 1, ok and #fronts or 0 do if Closes(fronts[i], bx, bz, half) then ok = false; break end end
                if ok then
                    local o = Spring.TestBuildOrder(def.id, bx, Spring.GetGroundHeight(bx, bz) or 0, bz, f)
                    ok = o and o ~= 0
                end
                if ok and door then                                          -- the door: a lab's width of open ground in front, twice
                    local dx, dz = DIRS[f][1], DIRS[f][2]
                    for k = 1, 2 do
                        local ex, ez = bx + dx * 144 * k, bz + dz * 144 * k
                        local o2 = Spring.TestBuildOrder(def.id, ex, Spring.GetGroundHeight(ex, ez) or 0, ez, f)
                        if not o2 or o2 == 0 then ok = false; break end
                    end
                    if ok then
                        local k = 0
                        for i = 1, #free do if InWay(free[i], rx0, rz0, rx1, rz1) then k = k + 1 end end
                        s1 = s - 0.12 * k - len / 500
                        ok = Wins(s1) and #Blockers(T, bx, bz, f) == 0
                    end
                end
                if ok and Wins(s1) then best = { s = s1, x = bx, z = bz, f = f, n = q.n, i = q.i }; if not door then break end end
            end
        end
        return best
    end

    local DIR = { [0] = { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
    local function Free(def, x, z, f)
        local o = Spring.TestBuildOrder(def.id, x, Spring.GetGroundHeight(x, z) or 0, z, f or 0)
        return o and o ~= 0
    end
    -- FOR (user 2026-12-23: "You can have a dedicated spot for the t1 bot lab, it got placed in the nanos area and the unit got stuck one time"): the T1 bot lab
    -- stands beside the place kept for the T2 lab (big), on no cell or nano spot of the bands, not before big's door, and its con walks straight there over free ground
    local function Beside(T, def, big, bdef)
        local pd = UnitDefNames["cornanotc"]                               -- (a con's width with room to spare)
        local bd = DIR[big.f or 0]
        local best
        local function Planned(x, z)
            for _, L in ipairs({ T.L.slots or {}, T.L.nanos or {} }) do
                for _, c in ipairs(L) do if math.abs(c.wx - x) < 96 and math.abs(c.wz - z) < 96 then return true end end
            end
            return false
        end
        for ox = -448, 448, 32 do
            for oz = -448, 448, 32 do
                local far = math.max(math.abs(ox), math.abs(oz))
                local front, side = ox * bd[1] + oz * bd[2], math.abs(ox * bd[2] - oz * bd[1])
                if far >= 176 and not (front > 0 and side < 160) then
                    for f = 0, 3 do
                        local x, z = T.BP.SnapToBuildGrid(def.id, big.x + ox, big.z + oz, f)
                        if Free(def, x, z, f) then
                            local d = DIR[f]
                            local px, pz = x + d[1] * 112, z + d[2] * 112          -- out of its door
                            local ex, ez = x + d[1] * 176, z + d[2] * 176
                            local ok = Free(pd, px, pz) and Free(pd, ex, ez) and not Planned(x, z)
                            local w = math.max(1, math.sqrt((big.x - ex) ^ 2 + (big.z - ez) ^ 2))
                            if ok then
                                for l = 32, w - 110, 32 do
                                    if not Free(pd, ex + (big.x - ex) / w * l, ez + (big.z - ez) / w * l) then ok = false; break end
                                end
                            end
                            if ok then
                                local n = #(T.BP.NanosInRange(x, z) or {})
                                local s = math.min(n, 6) - w / 200
                                if T.spineMod and T.spineMod.OnLattice and T.spineMod.OnLattice(x, z, 48) then s = s - 3 end
                                if not best or s > best.s then best = { s = s, x = x, z = z, f = f, n = n } end
                            end
                        end
                    end
                end
            end
        end
        return best
    end

    local function Close(T, st, x, z)
        st.closed = st.closed or {}
        for _, L in ipairs({ T.L.slots or {}, T.L.nanos or {} }) do
            for _, c in ipairs(L) do
                if c.state == "free" and math.abs(c.wx - x) < 104 and math.abs(c.wz - z) < 104 then c.state = "reserved"; st.closed[#st.closed + 1] = c end
            end
        end
    end

    -- BUSY_S (entry option, nil = off; 2026-12-23, games n90-n96: the nearest con was at work on a job of its own, the lab waited behind it until QUEUE_S ran out; an
    -- urgent job does not interrupt another job, line_crew): a con with a job counts as this many seconds further away
    -- the way a ground unit really drives (engine path finder): its length, and how far from the goal it ends; nil = no answer
    local paths = false                                       -- (the simulator has no path finder: straight lines there)
    local function PathLen(ud, x, z, tx, tz)
        local md = ud.moveDef and ud.moveDef.id
        if not (md and Spring.RequestPath) then return end
        local ok, p = pcall(Spring.RequestPath, md, x, Spring.GetGroundHeight(x, z) or 0, z, tx, Spring.GetGroundHeight(tx, tz) or 0, tz, 140)
        local w = ok and p and p.GetPathWayPoints and p:GetPathWayPoints()
        if not (w and w[1]) then return end
        paths = true
        local len, px, pz = 0, x, z
        for _, q in ipairs(w) do len, px, pz = len + math.sqrt((q[1] - px) ^ 2 + (q[3] - pz) ^ 2), q[1], q[3] end
        return len, math.sqrt((px - tx) ^ 2 + (pz - tz) ^ 2)
    end
    -- PATHS (2026-12-23, game e5: 1,436 away in a straight line, 1,806 after 40 s of driving round our own bands; 13 jobs lost so in f1, 7 in pl1): the PATHS nearest are
    -- compared by the way they drive; one with no way there counts 120 s more
    local function Builder(T, def, x, z, not1, busyS, nPath)
        local best, bd
        local l = {}
        for id, c in pairs(T.crew.cons) do
            local d = Spring.GetUnitDefID(id)
            if d and not c.cmdr and not (not1 and not1[id]) and T.BP.CanBuild(d, def.id) then
                local cx, _, cz = Spring.GetUnitPosition(id)
                local v = cx and math.sqrt((cx - x) ^ 2 + (cz - z) ^ 2) / math.max(1, (UnitDefs[d] or {}).speed or 50)
                if v and busyS and (c.curJob or c.phase == "job" or (c.jobs and #c.jobs > 0)) then v = v + busyS end
                if v and (not bd or v < bd or (v == bd and id < best)) then best, bd = id, v end
                if v and nPath then l[#l + 1] = { id = id, v = v, x = cx, z = cz, d = UnitDefs[d] } end
            end
        end
        if nPath and l[1] then
            table.sort(l, function(a, b) if a.v ~= b.v then return a.v < b.v end return a.id < b.id end)
            local b
            for i = 1, math.min(nPath, #l) do
                local e = l[i]
                if not e.d.canFly then
                    local sp, far = math.max(1, e.d.speed or 50), math.sqrt((e.x - x) ^ 2 + (e.z - z) ^ 2)
                    local len, off = PathLen(e.d, e.x, e.z, x, z)
                    if len then e.v, e.len = e.v + (math.max(len, far) - far) / sp + (off > 300 and 120 or 0), len
                    elseif paths and far > 200 then e.v = e.v + 120 end
                end
                if not b or e.v < b.v then b = e end
            end
            return b.id, b.len
        end
        return best
    end

    -- CON / CON_LAB: no line con can place it (VECH's are vehicle and air cons; the T2 bot lab needs a BOT con): one is ordered from a CON_LAB, which the
    -- spine is asked for when none stands; it builds the lab and then joins the con broker
    WantCon = function(T, st, frame)
        local cd, ld = UnitDefNames[st.e.CON], UnitDefNames[st.e.CON_LAB or "corlab"]
        if not (cd and ld) or st.con then return end
        if st.conOrderF and frame - st.conOrderF < 60 * 30 then return end
        local labs = {}                                           -- the nearest to the line (a bot con walks 35 a second: one from a spine lab never got there in 90 s)
        for _, l in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, { ld.id }) or {}) do
            local x, _, z = Spring.GetUnitPosition(l)
            labs[#labs + 1] = { l, (x - st.sx) ^ 2 + (z - st.sz) ^ 2 }
        end
        table.sort(labs, function(a, b) return a[2] < b[2] end)
        for _, e in ipairs(labs) do
            local lab = e[1]
            if not Spring.GetUnitIsBeingBuilt(lab) and not (T.t2dEating and T.t2dEating[lab]) then
                X.LT.OrderCon(T.WG, lab, cd.id, frame, true)
                st.conOrderF = frame
                Log(frame, "%s ordered from %s %d for the %s", cd.name, ld.name, lab, st.e.LAB)
                return
            end
        end
        if T.spineMod and T.spineMod.WantTemp then T.spineMod.WantTemp("t2direct", ld.name, 1, 1500) end
    end
    function X.T2DirectUnitFinished(T, uid, defID)
        for _, st in ipairs(T.t2d or {}) do
            if st.conOrderF and not st.con and st.state == "due" and (UnitDefs[defID] or {}).name == st.e.CON then
                st.con, st.nextF = uid, 0
                Spring.GiveOrderToUnit(uid, 0, {}, {})
                if T.CB then CBM.Add(T.CB, uid, defID); CBM.Claim(T.CB, uid, "t2direct") end
                Log(T.frame, "%s %d is out for the %s", st.e.CON, uid, st.e.LAB)
                return true
            end
        end
    end
    -- LINE_RING = { N, PAR, S } on an entry (nil = off; 2026-12-24, game lk6: 400 build power on the T2 vehicle lab 9:00-12:30, a Banisher every 47+ s; lk5n 1,600: one every 16 s, 8 the most it
    -- had).  Ring below is only for a lab built by its OWN con: one a line con built never got its nanos.  Here the nearest line cons put them round it, PAR at a time, until N reach
    -- it or S seconds are over: off every lab's way out; a planned band cell they cover is closed.  They guard the lab.
    local function LineRing(T, st, frame)
        local R, nd, NANO = st.e.LINE_RING, UnitDefNames["cornanotc"], T.BP.NANO
        if not nd then return end
        st.ring = st.ring or { jobs = {}, cons = {}, guardF = 0 }
        local g, open = st.ring, 0
        local again = frame - g.guardF >= 90                    -- (this planner runs every ~60 frames at an offset: no frame % n here)
        if again then g.guardF = frame end
        for i = #g.jobs, 1, -1 do
            local j = g.jobs[i]
            if j.unitID and Alive(j.unitID) and not Spring.GetUnitIsBeingBuilt(j.unitID) then
                if NANO and again then NANO.Guard(NANO.PRIO.SPINE, j.unitID, st.uid) end
            elseif j.state == "failed" or j.state == "done" or not Alive(j.con) or frame - j.f0 > 90 * 30 then table.remove(g.jobs, i)
            else open = open + 1 end
        end
        -- HELP = n (lk9: 13 nanos in reach, 4-9 of them on the lab, the others on band jobs): while the lab builds a fighting unit n of the nanos in reach guard it, the nearest first
        if R.HELP and NANO and again then
            local cur = Spring.GetUnitIsBuilding(st.uid)
            local cd = cur and UnitDefs[Spring.GetUnitDefID(cur) or -1]
            -- ALSO { unit = true } (#242, ln14m / lk11: a T2 con sat 85-93 s in the only T2 lab in a metal stall, the Banisher queued behind it)
            local fight = cd and (not cd.isBuilder and #(cd.weapons or {}) > 0 or R.ALSO and R.ALSO[cd.name])
            local l, keep = {}, {}
            if fight then
                for _, n in ipairs(T.BP.NanosInRange(st.x, st.z) or {}) do
                    local x, _, z = Spring.GetUnitPosition(n)
                    if x then l[#l + 1] = { n, (x - st.x) ^ 2 + (z - st.z) ^ 2 } end
                end
                table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
                for i = 1, math.min(#l, R.HELP) do if NANO.Guard(NANO.PRIO.SPINE, l[i][1], st.uid) then keep[l[i][1]] = true end end
            end
            for n in pairs(g.held or {}) do if not keep[n] and Alive(n) then NANO.Release(n) end end
            g.held = keep
        end
        if g.over then return end
        local have = #(T.BP.NanosInRange(st.x, st.z) or {})
        if have >= (R.N or 12) or frame - st.doneF > (R.S or 240) * 30 then
            if open == 0 then
                g.over = true
                for c in pairs(g.cons) do if Alive(c) then BPR.SetLow(c) end end
                Log(frame, "%s: %d nanos reach it, %d of them put there by the line's cons, %.0f s after it stood", st.e.LAB, have, #g.jobs, (frame - st.doneF) / 30)
            end
            return
        end
        if open >= (R.PAR or 2) then return end
        local dx, dz = DIRS[st.f or 0][1], DIRS[st.f or 0][2]
        local best, bd
        for ox = -288, 288, 48 do
            for oz = -288, 288, 48 do
                local front, side = ox * dx + oz * dz, math.abs(ox * dz - oz * dx)
                local d = ox * ox + oz * oz
                if not (front > 0 and side < 110) and math.max(math.abs(ox), math.abs(oz)) >= 96 and (not bd or d < bd) then
                    local x, z = T.BP.SnapToBuildGrid(nd.id, st.x + ox, st.z + oz, 0)
                    local free = (Spring.TestBuildOrder(nd.id, x, Spring.GetGroundHeight(x, z) or 0, z, 0) or 0) ~= 0 and not X.InLabWay(T, nd, x, z)
                    for _, j in ipairs(free and g.jobs or {}) do if math.abs(j.x - x) < 48 and math.abs(j.z - z) < 48 then free = false; break end end
                    if free then best, bd = { x, z }, d end
                end
            end
        end
        local b = best and Builder(T, nd, best[1], best[2], nil, 20)
        if not b then return end
        for _, L in ipairs({ T.L.slots or {}, T.L.nanos or {} }) do
            for _, c in ipairs(L) do if c.state == "free" and math.abs(c.wx - best[1]) < 48 and math.abs(c.wz - best[2]) < 48 then c.state = "reserved" end end
        end
        local j = { name = nd.name, x = best[1], z = best[2], f = 0, tag = "t2dring", urgent = true, con = b, f0 = frame }
        if T.LC.QueueJob(T.crew, b, j) then
            g.jobs[#g.jobs + 1] = j
            if not g.cons[b] then g.cons[b] = true; BPR.SetHigh(b, frame) end
        end
    end
    -- its own con at work: the frame at the site, the finished lab, or neither
    local function Watch(T, st, def, frame)
        local at
        for _, u in ipairs(Spring.GetUnitsInCylinder(st.x, st.z, 60, T.teamID) or {}) do if Spring.GetUnitDefID(u) == def.id then at = u end end
        local j = { name = def.name, unitID = at, t2d = st }
        if at and not Spring.GetUnitIsBeingBuilt(at) then
            st.own = nil
            if (st.e.NANOS or 0) <= 0 then
                if Alive(st.con) and T.CB then CBM.Release(T.CB, st.con) end
                st.con = nil
            end
            X.T2DirectJobDone(T, j, "done")
        elseif at then
            if not st.up then st.up = true; X.T2DirectJobStarted(T, j) end
        elseif not Alive(st.con) or frame - st.qF > 150 * 30 then
            st.con, st.own, st.up, st.conOrderF = Alive(st.con) and st.con or nil, nil, nil, nil
            X.T2DirectJobDone(T, j, "failed")
        elseif Spring.GetUnitCommandCount(st.con) == 0 then
            Spring.GiveOrderToUnit(st.con, -def.id, { st.x, Spring.GetGroundHeight(st.x, st.z) or 0, st.z, st.f }, {})
        end
    end

    -- NANOS: the lab's own con puts nanos round it, off the door, until this many reach it (a Mammoth is 65000 build time: 5 nanos made one a minute)
    local function Ring(T, st, frame)
        local nd = UnitDefNames["cornanotc"]
        local have = #(T.BP.NanosInRange(st.x, st.z) or {})
        if not (nd and Alive(st.uid) and Alive(st.con)) or have >= st.e.NANOS or frame - st.doneF > 150 * 30 then
            if Alive(st.con) and T.CB then CBM.Release(T.CB, st.con) end
            Log(frame, "%s: %d nanos reach it, its con is free", st.e.LAB, have)
            st.con, st.e = nil, setmetatable({ NANOS = 0 }, { __index = st.e })
            return
        end
        if Spring.GetUnitCommandCount(st.con) > 0 then return end
        local dx, dz = ({ [0] = 0, 1, 0, -1 })[st.f], ({ [0] = 1, 0, -1, 0 })[st.f]
        local best, bd
        for ox = -240, 240, 48 do
            for oz = -240, 240, 48 do
                local front = ox * dx + oz * dz
                local side = math.abs(ox * dz - oz * dx)
                if not (front > 0 and side < 110) and math.max(math.abs(ox), math.abs(oz)) >= 96 then
                    local x, z = T.BP.SnapToBuildGrid(nd.id, st.x + ox, st.z + oz, 0)
                    local d = ox * ox + oz * oz
                    if (not bd or d < bd) and (Spring.TestBuildOrder(nd.id, x, Spring.GetGroundHeight(x, z) or 0, z, 0) or 0) ~= 0 then best, bd = { x, z }, d end
                end
            end
        end
        if best then Spring.GiveOrderToUnit(st.con, -nd.id, { best[1], Spring.GetGroundHeight(best[1], best[2]) or 0, best[2], 0 }, {}) else st.doneF = -1e9 end
    end

    local function Eat(T, st, frame)
        local NANO = T.BP.NANO
        if not NANO or st.eaten then return end
        -- only what stands there now and is not the spine's (eco_sim 2026-12-23: the spine built its next lab in reach, and that was eaten too, 25 times)
        if not st.prey then
            local sp = T.WG and T.WG.Spine
            st.prey = {}
            for _, o in ipairs(T.t2d) do                       -- (a T1 lab built for this T2 lab goes however far off it ended up: game 20261223_003512, 536 away, stood all game)
                if o ~= st and not o.e.KEEP and Alive(o.uid) then for _, name in ipairs(st.e.EAT) do if o.e.LAB == name then st.prey[o.uid] = true end end end
            end
            for _, name in ipairs(st.e.EAT) do
                local d = UnitDefNames[name]
                for _, l in ipairs(d and Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {}) do
                    local x, _, z = Spring.GetUnitPosition(l)
                    if (x - st.x) ^ 2 + (z - st.z) ^ 2 <= (st.e.EAT_R or 450) ^ 2 and #(T.BP.NanosInRange(x, z) or {}) > 0
                       and not (sp and sp.IsLab and sp.IsLab(l) and T.spineMod and T.spineMod.OnLattice and T.spineMod.OnLattice(x, z, 0)) then
                       st.prey[l] = true end              -- (the line's first air lab is on the spine's books too, but not on its lattice)
                end
            end
        end
        T.t2dEating = T.t2dEating or {}
        st.eating = T.t2dEating                                -- (macro_runtime TileLabHold: nothing is queued in a lab that is being eaten)
        for l in pairs(st.prey) do
            if not Alive(l) then
                if st.eating[l] then Log(frame, "lab %d is GONE, %d s after its nanos were sent", l, math.floor((frame - st.eating[l]) / 30)) end
                st.prey[l], st.eating[l] = nil, nil
            end
        end
        if not next(st.prey) then st.eaten = true return end
        for _, name in ipairs(st.e.EAT) do
            local d = UnitDefNames[name]
            local near, others = {}, 0
            for _, l in ipairs(d and Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {}) do
                if Alive(l) and not Spring.GetUnitIsBeingBuilt(l) then
                    local x, _, z = Spring.GetUnitPosition(l)
                    if st.prey[l] then near[#near + 1] = { l, x, z } else others = others + 1 end
                end
            end
            -- the bot lab: not while a bot con is still to come out of it
            local go = name == "corlab" or others > 0 or (name == "corvp" and frame - st.doneF > (st.e.EAT_WAIT_S or 45) * 30)
            -- EAT_CONS { N, MAX_S } (2026-12-23, game e6: the line's air lab eaten at 7:38 with 5 air cons out, 8 line builders at 8:00 and 268 m/s at 10:00; the good starts of ten games
            -- had 16-22): the air lab stands until N air cons live, MAX_S after the T2 lab at the latest
            local EC = st.e.EAT_CONS
            if go and EC and name == "corap" and #near > 0 and frame - st.doneF < (EC.MAX_S or 120) * 30 then
                local cd = UnitDefNames["corca"]
                local have = cd and #(Spring.GetTeamUnitsByDefs(T.teamID, { cd.id }) or {}) or 99
                if have < (EC.N or 14) then
                    go = false
                    if not st.ecLog then st.ecLog = true; Log(frame, "the air lab stays: %d of %d air cons are out", have, EC.N or 14) end
                end
            end
            if #near > 0 and not go and T.spineMod and T.spineMod.WantTemp then T.spineMod.WantTemp("t2eat" .. name, name, 1, 300) end
            -- by the clock alone (no other lab of its kind): only the one nearest the T2 lab, and never a second (game 2026-12-23: both vehicle labs went on the list)
            if go and others == 0 and name ~= "corlab" and #near > 1 then
                table.sort(near, function(a, b) return (a[2] - st.x) ^ 2 + (a[3] - st.z) ^ 2 < (b[2] - st.x) ^ 2 + (b[3] - st.z) ^ 2 end)
                for i = 2, #near do st.prey[near[i][1]] = nil end
                near = { near[1] }
            end
            for _, e in ipairs(go and near or {}) do
                local n = NANO.EatAll(e[1])
                if not st.eating[e[1]] then st.eating[e[1]] = frame; Spring.GiveOrderToUnit(e[1], CMD.STOP, {}, {}); Log(frame, "%s %d is eaten: %d nanos on it, %d others of its kind", name, e[1], n, others) end
            end
        end
    end

    -- the state of the entry for `lab`: "way" (due or going up, or still to come) | uid (stands) | nil
    function X.T2DirectLab(T, lab)
        for _, st in ipairs(T.t2d or {}) do
            if st.e.LAB == lab then
                if st.uid then
                    if Alive(st.uid) then return st.uid end
                    -- lost, and due again in a moment (REDO): the spine does not start its own (game n53: the T2 air lab lost at 11:55 went to the spine, the next T2 con at 17:10)
                    return st.e.REDO and (T.frame or 0) - (st.gone or T.frame or 0) <= (st.e.REDO + 5) * 30 and "way" or nil
                end
                if st.state ~= "off" and st.state ~= "done" then return "way" end
            end
        end
    end

    local function Stands(T, def)
        for _, l in ipairs(def and Spring.GetTeamUnitsByDefs(T.teamID, { def.id }) or {}) do if Alive(l) and not Spring.GetUnitIsBeingBuilt(l) then return true end end
        return false
    end
    -- WHEN: short of units and metal piling up, for HOLD_S
    local function When(T, st, frame, res, inc)
        local W = st.e.WHEN
        if st.state then return true end
        local mb = T.WG and T.WG.MetalBot
        -- WHEN.PHASE { PER_INC, MAX } (2026-12-23, game match1: one 20-nano gantry made 7 Shivas in 100 s while 145k banked and the band nanos idled): a gantry by the band
        -- nanos in the Shiva phase, one per PER_INC m/s, those standing or going up anywhere counted
        -- WHEN.INC (2026-12-23, game plan1: the second T2 vehicle lab was due at 14:22, 5 min after the first): from that income on, nothing else asked
        if W.INC then return inc >= W.INC end
        -- WHEN.AIR (2026-12-25, #271): needs.lua AIR2 wants more of this lab than there are (mb.airLabsWanted; frames, and those due or queued, counted)
        if W.AIR then
            local want, n, d = mb and mb.airLabsWanted or 0, 0, UnitDefNames[st.e.LAB]
            for _ in ipairs(d and Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {}) do n = n + 1 end
            for _, o in ipairs(T.t2d) do if o ~= st and o.e.LAB == st.e.LAB and (o.state == "due" or o.state == "queued" and not o.uid) then n = n + 1 end end
            if n >= want then return false end
            Log(frame, "one more %s for the Wasps: %d of %d", st.e.LAB, n, want)
            return true
        end
        if W.PHASE then
            if not (mb and mb.shivaSoon) then return false end
            local n, d = 0, UnitDefNames[st.e.LAB]
            for _ in ipairs(d and Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {}) do n = n + 1 end
            local want = math.max(1, math.min(W.PHASE.MAX or 4, mb.shivaPhase and math.floor(inc / (W.PHASE.PER_INC or 500)) or 1))
            for _, o in ipairs(T.t2d) do if o ~= st and o.e.LAB == st.e.LAB and (o.state == "due" or o.state == "queued") then n = n + 1 end end
            if n >= want then return false end
            Log(frame, "one more %s for the Shivas: %d of %d", st.e.LAB, n, want)
            return true
        end
        local short = mb and mb.skirmishShortF and frame - mb.skirmishShortF < 300 and mb.skirmishShort or 0
        local bank = res and res.metal or 0
        local em, B = mb and mb.enemyModel, W.BEHIND
        local est = em and (em.armyEst or em.cls and em.cls.army) or 0
        local behind = B and bank >= (B.BANK or 1000) and est >= 4000 and (mb.armyValue or 0) < (B.K or 0.7) * est
        if behind or short >= (W.SHORT or 8) and bank >= math.max(W.BANK or 3000, (W.BANK_S or 6) * inc) then
            st.whenF = st.whenF or frame
            if frame - st.whenF >= (W.HOLD_S or 20) * 30 then
                Log(frame, "one more %s: %d units short with %.0f metal banked for %d s%s", st.e.LAB, short, bank, W.HOLD_S or 20,
                    behind and string.format(", our army %.0f, theirs about %.0f", mb.armyValue or 0, est) or "")
                return true
            end
        else st.whenF = nil end
        return false
    end

    -- LATE.LEAD: too few of ours for a building that pays back in minutes
    local function Behind(T, st, def, frame)
        local mb = st.e.LATE.LEAD and T.WG and T.WG.MetalBot
        local est, own = mb and mb.enemyModel and mb.enemyModel.armyEst or 0, mb and mb.armyGround or 0
        if not mb or own >= st.e.LATE.LEAD * est then return false end
        if frame - (st.behindF or -1e9) >= 900 then st.behindF = frame; Log(frame, "%s waits: our army %.0f, theirs about %.0f", def.name, own, est) end
        return true
    end
    -- AFTER_ARMY: not before match_first.lua says ready
    local function ArmyFirst(T, st, frame)
        if not st.e.AFTER_ARMY or st.state then return true end
        local mf = T.WG and T.WG.MetalBot and T.WG.MetalBot.matchFirst
        if not mf or mf.ready then return true end
        if frame - (st.afLogF or -1e9) >= 900 then
            st.afLogF = frame
            Log(frame, "%s waits for the army: %.0f spent, ours %.0f, theirs %.0f known", st.e.LAB, mf.spent, mf.ours, mf.foe)
        end
        return false
    end

    function X.UpdateT2Direct(T, frame, res)
        if not (T.crew and T.L) or frame - (T.t2dF or -1e9) < 60 then return end
        T.t2dF = frame
        if not T.t2d then
            T.t2d = {}
            for _, e in ipairs(T.CFG.T2_DIRECT) do T.t2d[#T.t2d + 1] = { e = e, tries = 0 } end
        end
        local inc = (res and (res.metalIncomeS or res.metalIncome)) or 0
        for i, st in ipairs(T.t2d) do
            local prev, def = T.t2d[i - 1], UnitDefNames[st.e.LAB]
            for j = i - 1, 1, -1 do prev = T.t2d[j]; if not prev.e.FREE then break end end
            if st.e.FREE or prev and prev.e.FREE then prev = nil end
            if st.uid and not Alive(st.uid) and not st.gone then st.gone = frame; Log(frame, "the %s is lost", st.e.LAB) end
            if st.e.REDO and st.gone and frame - st.gone >= st.e.REDO * 30 and def and not Stands(T, def) then
                for _, c in ipairs(st.closed or {}) do if c.state == "reserved" then c.state = "free" end end
                T.t2d[i] = { e = T.CFG.T2_DIRECT[i], tries = 0, state = "due", dueF = frame }
                st = T.t2d[i]
                Log(frame, "the %s is due again (income %.0f)", def.name, inc)
            end
            if not def then st.state = "off" end
            if st.own then Watch(T, st, def, frame) end
            -- a job that went without a word (game n17: the spine took the con at 8:43, the T2 air lab stayed "queued" to the end: no T2 eco all game, 25k banked from
            -- 10:00): nothing at the site and its con dead, or QUEUE_S gone by -> failed, given again
            local late = frame - (st.qF or frame) >= (st.e.QUEUE_S or 75) * 30
            if late and Alive(st.qcon) and st.qd and frame - st.qF < 100 * 30 then            -- (on its way: it gets the time)
                local x, _, z = Spring.GetUnitPosition(st.qcon)
                local d = math.sqrt((x - st.x) ^ 2 + (z - st.z) ^ 2)
                if d < 200 or d < st.qd - 25 * (frame - st.qF) / 30 * 0.5 then late = false end
            end
            if def and st.state == "queued" and not st.own and st.x and (not Alive(st.qcon) or late) then
                local at
                for _, u in ipairs(Spring.GetUnitsInCylinder(st.x, st.z, 60, T.teamID) or {}) do if Spring.GetUnitDefID(u) == def.id then at = u end end
                if not at then
                    local why = "is dead"
                    if Alive(st.qcon) then                                                      -- (n47: three cons in a row never came, and the log did not say what they did)
                        local c, j = T.crew.cons[st.qcon], st.job or {}
                        local cx, _, cz = Spring.GetUnitPosition(st.qcon)
                        local q = (Spring.GetUnitCommands(st.qcon, 1) or {})[1]
                        local _, _, _, sp = Spring.GetUnitVelocity(st.qcon)
                        why = string.format("is elsewhere: %s at (%.0f, %.0f), %.0f away (%.0f when asked), speed %.1f, phase %s, job %s tries %s%s, order %s, site test %s",
                            (UnitDefs[Spring.GetUnitDefID(st.qcon)] or {}).name or "?", cx, cz, math.sqrt((cx - st.x) ^ 2 + (cz - st.z) ^ 2), st.qd or -1, sp or -1,
                            tostring(c and c.phase or "not in the crew"), tostring(j.state), tostring(j.tries), c and c.curJob and c.curJob ~= j and " (on another job)" or "",
                            tostring(q and q.id), tostring(Spring.TestBuildOrder(def.id, st.x, Spring.GetGroundHeight(st.x, st.z) or 0, st.z, st.f or 0)))
                    end
                    X.T2DirectJobDone(T, { name = def.name, t2d = st }, "lost, its con " .. why)
                elseif not Spring.GetUnitIsBeingBuilt(at) then X.T2DirectJobDone(T, { name = def.name, t2d = st, unitID = at }, "done") end
            end
            if st.uid and st.con and not st.own then Ring(T, st, frame) end
            if st.e.LINE_RING and st.state == "done" and Alive(st.uid) and not st.con then LineRing(T, st, frame) end
            local P, par = st.e.PAR, false
            if P and st.e.REPEAT and not st.next and st.state and st.state ~= "done" and (res and res.metal or 0) >= math.max(5000, (P.BANK_S or 12) * inc) then
                local n = 0
                for _, o in ipairs(T.t2d) do if o.state == "due" or o.state == "queued" then n = n + 1 end end
                par = n < (P.N or 3)
            end
            if st.e.REPEAT and (st.state == "done" or st.state == "off" and st.e.PAR or par) and not st.next then
                st.next = true
                local k = (st.k or 1) + 1
                if k <= st.e.REPEAT then T.t2d[#T.t2d + 1] = { e = st.e, tries = 0, k = k, rep = true, par = par } end
            end
            if st.e.EAT and st.x and Alive(st.uid) then Eat(T, st, frame) end
            if st.e.CLEAR and st.x and def and (st.state == "queued" or st.uid and Alive(st.uid)) then ClearFront(T, st, st.x, st.z, def, frame) end
            if st.e.DOOR and st.x and Alive(st.uid) then DoorWatch(T, st, frame) end
            if st.con and not Alive(st.con) then st.con, st.conOrderF = nil, nil end
            if st.e.FIRST then First(T, st, frame) end
            if st.e.UNLESS and not st.state and #(Spring.GetTeamUnitsByDefs(T.teamID, { def.id }) or {}) > 0 and inc >= (st.e.INC or 110) then
                st.state = "off"; Log(frame, "%s not needed: one is there already", def.name)
            end
            if st.e.UNLESS and WG then                                -- (the spine's "required lab" asks here first: so2n had two bot labs for the same three rez bots, 6:01 and 6:08)
                WG.T2DHas = WG.T2DHas or {}
                WG.T2DHas[def.name] = st.state ~= "off" and frame < 9 * 1800 or st.uid and Alive(st.uid) or nil
            end
            if inc >= (st.e.INC or 110) then st.incF = st.incF or frame else st.incF = nil end
            local held = st.incF and frame - st.incF >= (st.e.INC_HOLD_S or 0) * 30
            if (not st.state or st.state == "due") and (held or st.e.LATE and frame >= st.e.LATE.S * 30 and inc >= st.e.LATE.INC and not Behind(T, st, def, frame)) and frame >= (st.nextF or 0)
               and (not prev or st.par or st.e.WHEN and (st.e.WHEN.PHASE or st.e.WHEN.AIR) or prev.state == "off" or (st.e.WHEN and not prev.e.WHEN) or (prev.doneF and frame - prev.doneF >= (st.e.AFTER_S or 0) * 30))
               and (not st.e.WHEN or When(T, st, frame, res, inc)) and ArmyFirst(T, st, frame) then
                if not st.state then st.state, st.dueF = "due", frame; Log(frame, "%s due (income %.0f, bank %.0f)", def.name, inc, res and res.metal or 0) end
                st.nextF = frame + 90
                -- (game match1: its own con was ordered only once no line con was left to ask, 2:20 after it was due, and came out 1:13 later)
                if st.e.WHEN and st.e.CON and st.tries >= 1 and st.sx and not st.con then WantCon(T, st, frame) end
                local sp
                local nx = st.e.FOR and T.t2d[i + 1]
                local nd = nx and nx.e.LAB == st.e.FOR and UnitDefNames[st.e.FOR]
                if nd then
                    local big = nx.keep or Spot(T, nd, nx.e.DOOR, nil, nx.e.CLEAR)
                    sp = big and Beside(T, def, big, nd)
                    if sp and not nx.keep then
                        nx.keep = big
                        Close(T, nx, big.x, big.z)
                        Log(frame, "the %s's place is kept at (%.0f, %.0f), the %s goes %.0f beside it", nd.name, big.x, big.z, def.name, math.sqrt((sp.x - big.x) ^ 2 + (sp.z - big.z) ^ 2))
                    end
                elseif st.keep and Free(def, st.keep.x, st.keep.z, st.keep.f) then sp = st.keep
                else sp = Spot(T, def, st.e.DOOR, st.e.REPEAT or st.rep, st.e.CLEAR, st.e.FWD) end
                local con, way
                if sp then con, way = Builder(T, def, sp.x, sp.z, st.bad, st.e.BUSY_S, st.e.PATHS) end
                if sp then st.sx, st.sz = sp.x, sp.z end
                if sp and not con and st.con then
                    Close(T, st, sp.x, sp.z)
                    if st.e.DOOR then CloseWay(T, st, sp.x, sp.z, sp.f) end
                    st.own, st.x, st.z, st.f, st.state, st.qF = true, sp.x, sp.z, sp.f, "queued", frame
                    Spring.GiveOrderToUnit(st.con, -def.id, { sp.x, Spring.GetGroundHeight(sp.x, sp.z) or 0, sp.z, sp.f }, {})
                    Log(frame, "%s placed at (%.0f, %.0f) by its own con %d, %d nanos in reach", def.name, sp.x, sp.z, st.con, sp.n)
                elseif con then
                    Close(T, st, sp.x, sp.z)
                    if st.e.DOOR then CloseWay(T, st, sp.x, sp.z, sp.f) end
                    local j = { name = def.name, x = sp.x, z = sp.z, f = sp.f, tag = TAG, urgent = true, first = st.e.WHEN and true or nil, t2d = st }
                    T.LC.QueueJob(T.crew, con, j)
                    local cx, _, cz = Spring.GetUnitPosition(con)
                    st.job, st.qd = j, math.sqrt((cx - sp.x) ^ 2 + (cz - sp.z) ^ 2)
                    st.state, st.qF, st.x, st.z, st.f, st.qcon = "queued", frame, sp.x, sp.z, sp.f, con
                    Log(frame, "%s queued at (%.0f, %.0f) by con %d, %d nanos in reach%s", def.name, sp.x, sp.z, con, sp.n, way and string.format(", %.0f to drive (%.0f straight)", way, st.qd) or "")
                elseif frame - (st.logF or -1e9) >= 600 then
                    st.logF = frame
                    Log(frame, "%s waits: %s", def.name, sp and "no con of the line can place it" or nd and "no legal spot beside the next lab's place" or "no legal spot by the band nanos")
                    if sp and st.e.CON then WantCon(T, st, frame) end
                    -- an air con for it, from any T1 air lab
                    local ca, al = UnitDefNames["corca"], UnitDefNames["corap"]
                    if sp and ca and al and T.BP.CanBuild(ca.id, def.id) then
                        for _, lab in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, { al.id }) or {}) do
                            if not Spring.GetUnitIsBeingBuilt(lab) then X.LT.OrderCon(T.WG, lab, ca.id, frame, true); break end
                        end
                    end
                end
            end
        end
    end

    function X.IsT2DirectTag(tag) return tag == TAG end
    function X.T2DirectJobStarted(T, j)
        local NANO = T.BP.NANO
        local x, _, z = Spring.GetUnitPosition(j.unitID or -1)
        if not (NANO and x) then return end
        local n = 0
        for _, nid in ipairs(T.BP.NanosInRange(x, z) or {}) do if NANO.Assist(NANO.PRIO.VP or NANO.PRIO.HANDOFF, nid, j.unitID) then n = n + 1 end end
        Log(T.frame, "%s frame up, %d nanos on it", j.name, n)
    end
    function X.T2DirectJobDone(T, j, state)
        local st = j.t2d
        -- (games n32 / n33: a job given up as lost stayed in its con's list, the con came to it later and its "failed" was counted against the job given since)
        if j.tag == TAG and st.job ~= j then return end
        if state == "done" and st.state == "done" and st.uid and Alive(st.uid) then return end
        if state == "done" then
            st.state, st.uid, st.doneF = "done", j.unitID, T.frame
            Log(T.frame, "%s STANDS (%d), %.0f s after it was due", j.name, j.unitID or 0, (T.frame - st.dueF) / 30)
            return
        end
        for _, c in ipairs(st.closed or {}) do if c.state == "reserved" then c.state = "free" end end
        st.closed, st.keep = nil, nil
        local c = st.job and st.qcon and T.crew.cons[st.qcon]
        if c then
            for k = #(c.jobs or {}), 1, -1 do if c.jobs[k] == st.job then table.remove(c.jobs, k) end end
            if c.curJob == st.job then
                c.curJob = nil
                if c.phase == "job" then c.phase = "idle" end
                Spring.GiveOrderToUnit(st.qcon, 0, {}, {})
            end
        end
        st.job = nil
        if st.qcon and (st.e.WHEN or st.e.REDO) then st.bad = st.bad or {}; st.bad[st.qcon] = true end   -- (game n29: the same con was given the job three times, 75 s each)
        st.tries, st.nextF = st.tries + 1, T.frame + (st.e.WHEN and 60 or 300)
        st.state = st.tries >= 5 and "off" or "due"
        Log(T.frame, "%s job %s (try %d)", j.name, state, st.tries)
    end
end

return M
