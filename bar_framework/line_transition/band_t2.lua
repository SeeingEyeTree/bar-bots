-- bar_framework/line_transition/band_t2.lua
-- BAND_T2 (2026-12-21, CORE_v5_BANDS; knowledge/plans/bands_2026-12-20.md "T2 pass"): the second pass over the bands (line_crew LC.BANDS).
-- User (v2): "My idea for t2 is you make the t2 con it goes to a band that has idle bp ... if there are not enough idle nanos a t1 con places extra nanos
-- around to get enough.  You upgrade t1 mexs to t2 where you can.  I think you just take four slots to build one fussion it has very bad dencity but it
-- will not chain ... The t2 con would start where there is the most idle bp.  We mostly just want to utilize the idle bp and add on a little as needed.
-- T2 con flys to area nanos and con reclaim wind and mexs for space for a fussion place it build it quickly upgrades mexs."  "Don't have the hard gate,
-- just add on nanos up to 16 that can reach the working area ... have a t1 con follow so it can add on more nanos if needed."  "Wind can be reclaimed to
-- build a t2 mex."  "The amount of areas that are worked would be based on how much is allowed to be spent on t2 eco."
--
--   * start: idle band nanos >= START_IDLE (the BP built has nothing to do), or band free cells under START_FREE_FRAC, or the bank over START_BANK
--   * the T2 air lab(s): the spine holds slots as LAB (slot_spine WantTemp "bandt2"; a T1 air lab first when none stands, and a T1 air con for it);
--     T2 cons (CON) from them, as many as the areas wanted; one more lab per LAB_PER_CONS cons wanted (MAX_LABS)
--   * areas: each band in runs of CHUNK (5) columns = 5 x 5 cells.  Eligible: at least ELIGIBLE_FRAC of its cells stand as mex / wind and none is going
--     up (T1 is not working there).  The areas with the most IDLE nanos in reach go first; no nano gate.
--   * the work (one T2 con per area, a placer session): FUSIONS first on 2 x 2 cell blocks (rows 1-2 / 4-5 x columns 0-1 / 3-4 -- poor density, but
--     they do not chain), as many as the tandem rule wants (energy against metal over what the builders pull, the areas under way counted); then a MOHO
--     on every other mex / wind cell (on a mex: the extractor upgrade; on a wind: the wind reclaimed first, the placer's clearBlockers).  The area's
--     free cells are closed to T1.
--   * nanos: one T1 band con follows each working area and places nanos on the strip spots within NANO_REACH_R of its centre until NANOS reach it
--   * the pace: areas at once = those working + (metal income - pull + (bank - BANK_KEEP) / 30) / AREA_RATE, capped by SPEND (m/s for T2, nil = all
--     that is not being spent) and MAX_AREAS.  Rush = SPEND nil; slow = a small SPEND.
--   * [BT2] rows.  Options: LT.CFG.BAND_T2 = { ... } (M.DEFAULTS); false = off.
local M = {}
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")
local LOG = VFS.Include("LuaUI/Widgets/bar_framework/log.lua")
local BPR = VFS.Include("LuaUI/Widgets/bar_framework/build_priority.lua")

M.DEFAULTS = {
    START_IDLE = 10, START_FREE_FRAC = 0.15, START_INCOME = nil, START_BANK = 10000, IDLE_R = 400,
    LAB = "coraap", MAX_LABS = 1,   --[[ 1 (user 2026-12-21: "The bands should also only open 1 t2 air lab"; was 3) ]] LAB_PER_CONS = 6, CON = "coraca", AIR1 = "corap", AIRCON1 = "corca",
    NANOS = 20, NANO_R = 400, NANO_REACH_R = 320, FOLLOW = true, FOLLOW_GROUND = true, EAT_S = 20,   -- FOLLOW_GROUND false (air followers only) cost 20:00 7020 -> 5106 in eco_sim (a vacuum has few band air cons); a stuck ground follower is eaten (EAT_S)
    CHUNK = 5, ELIGIBLE_FRAC = 0.6, AREA_RATE = 145, BANK_KEEP = 2000, SPEND = nil, MAX_AREAS = 40,
    E_MARGIN = 0.12, MAX_FUS = 4, CLEAR_PER = 3, E_PER_BT = 0.55,   -- E_MARGIN 0.05 -> 0.12 (user 2026-12-21: "the t2 area should lean a tiny bit more into fusions")
    STORE_S = 6, STORE_UNIT = "coruwadves", PRIO = 78, EVERY = 30, LOG_EVERY = 1800,
    NANO_JOB_S = 150,
    -- E_DRY = { FRAC, K, FUS } (2026-12-23, 17 games: energy under 15% of storage in 20-80% of our rows from 10:00 on, ~5% of most other bots', often with metal piling up): with an
    -- empty bank the builders are throttled and the pull falls to the income, so the fusion rule sees no gap.  Under FRAC of storage for half of the last ~minute the demand counts
    -- (1 + K) times, and an area may hold FUS fusions
    E_DRY = false,
    -- FULL = { FRAC, PER, HIGH } (2026-12-23, games n36 / n42 / n44: the bands full at 12:00-13:30, T1 mexes flat for eight minutes, 0-3 areas done by 19:30, income 700 -> 950 while theirs
    -- went 450 -> 2000): under FRAC of the band cells free the T2 pass is the only growth left: at least one area per PER m/s, its nanos at HIGH builder priority (HIGH)
    FULL = false,
    -- REORDER = { E, M_S, HOLD_S } (2026-12-23, game n54: energy at 99% of storage and 115-150 metal banked from 13:00 to 15:30 while the three areas built the fusions planned at 11:42 under
    -- an energy stall: 18k metal of fusions, 4 mohos): the bank over E of storage and under M_S seconds of metal income for HOLD_S -> an area's fusions not yet begun go behind its mohos (and
    -- the T1 under them stays); energy short again (E_DRY's FRAC) for as long -> back in front
    --   RUNOUT = K (user 2026-12-24, game v BARb 9:16: "The first t2 air con made a t2 mex insted of fussion ... Energy was also high when it made the choice but it is much easier to
    --   spend energy bank than metal bank. Just weigh the bank based on incom. The metal bank was ~15 seconds of income but energy bank was ~2"): each bank in seconds of its own
    --   income.  Fusions go last only while the energy bank lasts longer than the metal bank, and first once the metal bank lasts K x longer (and over M_S s)
    REORDER = false,
    -- FLOAT = { S, TAU }: with over S seconds of metal income banked, both banks count as income spread over TAU s instead of the metal bank over 60 (more fusions, fewer mohos)
    FLOAT = false,
    -- GROW = { K, MEX, MOHO } (2026-12-23, mirrors n79 / n80: five or six areas in a row with no fusion and ~20 mohos each while energy covered the pull 1.2-1.4 times; a minute later it
    -- covered 0.75 of it, the energy bank empty from 16:00 to 19:00 and 40-140k metal unspent): the metal the mohos planned and under way will bring (MOHO m/s each, MEX under it gone) has
    -- to be spent too: the demand counts K x that metal x the energy we pull per metal
    GROW = false,
    GROUND = false,  -- { CON, MAX, INC }: T2 vehicle cons while air_deny holds new air cons (ProduceCons)
    FLOOR = false,   -- { FROM, PER }: from FROM m/s at least one area per PER m/s of income, whatever the army leaves (VECH, 2026-12-23)
}

-- the 2 x 2 fusion blocks of a 5 x 5 area: { rows, column offsets }
local FUS_BLOCKS = { { { 1, 2 }, { 0, 1 } }, { { 4, 5 }, { 3, 4 } }, { { 4, 5 }, { 0, 1 } }, { { 1, 2 }, { 3, 4 } } }

function M.Install(X)
    local CB, Clock = X.CB, X.Clock
    local function Echo(frame, fmt, ...) Spring.Echo("[BT2] " .. Clock(frame or 0) .. " " .. string.format(fmt, ...)) end
    local function Alive(id) return id ~= nil and Spring.GetUnitDefID(id) ~= nil end

    local function State(T)
        if not T.bt2 then
            local C = {}
            for k, v in pairs(M.DEFAULTS) do C[k] = v end
            if type(T.CFG.BAND_T2) == "table" then for k, v in pairs(T.CFG.BAND_T2) do C[k] = v end end
            T.bt2 = { C = C, on = false, chunks = {}, list = {}, sessions = {}, ready = {}, orders = {}, done = 0, failed = 0,
                      nMoho = 0, nFus = 0, pendingE = 0, follow = {}, nanoJobs = {}, wanted = 0, owner = {}, own = {} }
        end
        return T.bt2
    end

    local function Def(name) return UnitDefNames and UnitDefNames[name] end

    -- every area of every band (new bands add theirs)
    local function Chunks(T, S)
        local L = T.L
        for i, b in pairs(L.bands or {}) do
            local cols = 0
            for c in pairs(b.cells[1]) do if c + 1 > cols then cols = c + 1 end end
            for k = 0, math.floor(cols / S.C.CHUNK) - 1 do
                local key = i .. ":" .. k
                if not S.chunks[key] then
                    local cells, grid, sx, sz = {}, {}, 0, 0
                    for r = 1, 5 do
                        grid[r] = {}
                        for c = k * S.C.CHUNK, k * S.C.CHUNK + S.C.CHUNK - 1 do
                            local s = b.cells[r][c]
                            cells[#cells + 1] = s
                            grid[r][c - k * S.C.CHUNK] = s
                            sx, sz = sx + s.wx, sz + s.wz
                        end
                    end
                    local ch = { key = key, band = i, k = k, b = b, cells = cells, grid = grid, wx = sx / #cells, wz = sz / #cells, state = "t1" }
                    S.chunks[key] = ch
                    S.list[#S.list + 1] = ch
                end
            end
        end
    end

    -- eligible: ELIGIBLE_FRAC of its live cells stand as mex / wind, none going up (T1 is not working there)
    local function Eligible(S, ch)
        if ch.state ~= "t1" then return false end
        local built, live = 0, 0
        for _, s in ipairs(ch.cells) do
            if s.state == "ordered" or s.state == "building" then return false end
            if s.state == "mex" or s.state == "wind" then built = built + 1; live = live + 1
            elseif s.state == "free" then live = live + 1 end
        end
        return built > 0 and built >= S.C.ELIGIBLE_FRAC * live
    end

    -- OWNED NANOS (user 2026-12-21: "the 5x5 bands are counting nanos that are for other upgrade areas ... A single nano might be getting counted 4 times
    -- for different build areas but it can only work on 1 ... track the 'free' and taken nanos"): a nano belongs to at most one working area (S.owner);
    -- an area counts only its own (S.own[key]) and claims free ones in reach up to NANOS.
    local function Cover(T, ch) return #(T.BP.NanosInRange(ch.wx, ch.wz) or {}) end
    local function Owned(S, ch) local n = 0; for _ in pairs(S.own[ch.key] or {}) do n = n + 1 end; return n end
    local function IdleCover(T, S, ch)            -- free (unowned) idle nanos in reach
        local n = 0
        for _, id in ipairs(T.BP.NanosInRange(ch.wx, ch.wz) or {}) do
            if not S.owner[id] and not Spring.GetUnitIsBuilding(id) then n = n + 1 end
        end
        return n
    end
    local function Release(S, key, T)
        local NANO = T and T.BP and T.BP.NANO
        for id in pairs(S.own[key] or {}) do
            S.owner[id] = nil
            if S.high and S.high[id] then S.high[id] = nil; if Alive(id) then BPR.SetLow(id) end end
            if NANO and NANO.Release then NANO.Release(id) end
        end
        S.own[key] = nil
    end
    -- the area's own nanos work on its frames (nano_broker FOCUS): one not building one of them is put on the nearest one in reach
    local function Direct(T, S, ch)
        local NANO, st = T.BP and T.BP.NANO, ch.st
        if not (NANO and NANO.Assist and st) then return 0 end
        local frames = {}
        for _, it in ipairs(st.queue or {}) do
            local f = it.frameID
            if f and Alive(f) and Spring.GetUnitIsBeingBuilt(f) then
                local x, _, z = Spring.GetUnitPosition(f)
                if x then frames[#frames + 1] = { id = f, x = x, z = z } end
            end
        end
        local mine, n, spare = {}, 0, {}
        for _, fr in ipairs(frames) do mine[fr.id] = true end
        local R2 = (S.C.NANO_R + 40) ^ 2
        for id in pairs(S.own[ch.key] or {}) do
            local cur = Spring.GetUnitIsBuilding(id)
            if not (cur and mine[cur]) then
                local x, _, z = Spring.GetUnitPosition(id)
                local best, bd
                for _, fr in ipairs(frames) do
                    local d = x and ((fr.x - x) ^ 2 + (fr.z - z) ^ 2) or 1e18
                    if d <= R2 and (not bd or d < bd) then best, bd = fr.id, d end
                end
                if best and NANO.Assist(NANO.PRIO.FOCUS, id, best) then n = n + 1
                elseif not best then spare[#spare + 1] = { id = id, x = x, z = z } end
            end
        end
        -- CLEAR AHEAD (trace 2026-12-21: the T2 con waited 30-40 s at each fusion, and between mohos on wind cells, while the placer cleared the T1 one
        -- unit at a time with the con alone and the area's nanos stood idle): own nanos with no frame of the area in reach reclaim what must go, up to
        -- CLEAR_PER of them on each unit
        -- (user 2026-12-21: "a bot con getting stuck in a t2 upgrade. You can just eat the con if it is in the way"): our ground cons standing on the
        -- area's cells go on its clear list too
        local half = 2.5 * 64 - 16                     -- (well inside the cells: a con at the band's edge placing nanos is not in the way)
        local followers = {}
        for _, id in pairs(S.follow) do followers[id] = true end
        for _, uid in ipairs(Spring.GetUnitsInCylinder(ch.wx, ch.wz, half * 1.42, T.teamID) or {}) do
            local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
            if d and not followers[uid] and d.isBuilder and d.canMove and not d.canFly and not (d.customParams and d.customParams.iscommander) then
                local x, _, z = Spring.GetUnitPosition(uid)
                local bx, bz = T.LC.ToB(T.L, x, z)
                local cx, cz = T.LC.ToB(T.L, ch.wx, ch.wz)
                ch.inside = ch.inside or {}
                local inside = math.abs(bx - cx) <= half and math.abs(bz - cz) <= half
                if inside then ch.inside[uid] = ch.inside[uid] or T.frame else ch.inside[uid] = nil end
                if inside and T.CB and T.CB.reserved and T.CB.reserved[uid] then             -- (the silo's con: it walks out, it is not eaten)
                    local mb = T.WG and T.WG.MetalBot
                    if T.frame - ch.inside[uid] >= 150 and mb and mb.homeX and #(Spring.GetUnitCommands(uid, 1) or {}) == 0 then
                        ch.inside[uid] = T.frame
                        Spring.GiveOrderToUnit(uid, CMD.MOVE, { mb.homeX, 0, mb.homeZ }, {})
                    end
                elseif inside and T.frame - ch.inside[uid] >= (S.C.EAT_S or 20) * 30 then      -- (inside for EAT_S: stuck, not walking through)
                    ch.clear = ch.clear or {}
                    local seen = false
                    for _, v in ipairs(ch.clear) do if v == uid then seen = true end end
                    if not seen then
                        ch.clear[#ch.clear + 1] = uid
                        S.eatenCons = (S.eatenCons or 0) + 1
                        Echo(T.frame, "ground con %d stands in area %s: reclaimed", uid, ch.key)
                    end
                end
            end
        end
        local targets = {}
        local late = {}                                         -- (REORDER: what stands under a fusion put off stays)
        if ch.fusLate and ch.st then
            for _, it in ipairs(ch.st.queue) do if it.n == S.fusName and not it.built and not it.released and it ~= ch.st.currentTask then late[#late + 1] = it end end
        end
        for _, uid in ipairs(ch.clear or {}) do
            if Alive(uid) then
                local x, _, z = Spring.GetUnitPosition(uid)
                for i = 1, x and #late or 0 do if math.abs(late[i].wx - x) < 64 and math.abs(late[i].wz - z) < 64 then x = nil; break end end
                if x then targets[#targets + 1] = { id = uid, x = x, z = z, n = 0 } end
            end
        end
        for _, sp in ipairs(spare) do
            if not sp.x then break end
            local best, bd
            for _, t in ipairs(targets) do
                local d = (t.x - sp.x) ^ 2 + (t.z - sp.z) ^ 2
                if t.n < (S.C.CLEAR_PER or 3) and d <= R2 and (not bd or d < bd) then best, bd = t, d end
            end
            if best and NANO.Reclaim and NANO.Reclaim(NANO.PRIO.FOCUS, sp.id, best.id) then
                best.n = best.n + 1
                S.cleared = (S.cleared or 0) + 1
            end
        end
        return n
    end
    local function Claim(T, S, ch)
        S.own[ch.key] = S.own[ch.key] or {}
        local mine = S.own[ch.key]
        for id in pairs(mine) do if not Alive(id) then mine[id] = nil; S.owner[id] = nil end end
        local n = Owned(S, ch)
        -- (also while an economy play runs, strat_bp.lua T.ecoUntil: its metal goes to the areas before the army labs)
        local play = (T.ecoUntil or 0) > (T.frame or 0)
        if S.full and S.C.FULL.HIGH or play then
            S.high = S.high or {}
            for id in pairs(mine) do if not S.high[id] then S.high[id] = true; BPR.SetHigh(id) end end
        elseif S.playHigh and S.high then
            for id in pairs(mine) do if S.high[id] then S.high[id] = nil; BPR.SetLow(id) end end
        end
        if play then S.playHigh = true end
        if n >= S.C.NANOS then return n end
        local free = {}
        for _, id in ipairs(T.BP.NanosInRange(ch.wx, ch.wz) or {}) do
            if not S.owner[id] then
                local x, _, z = Spring.GetUnitPosition(id)
                free[#free + 1] = { id = id, d = x and ((x - ch.wx) ^ 2 + (z - ch.wz) ^ 2) or 1e18 }
            end
        end
        table.sort(free, function(a, b) return a.d < b.d end)
        for _, f in ipairs(free) do
            if n >= S.C.NANOS then break end
            mine[f.id], S.owner[f.id] = true, ch.key
            n = n + 1
        end
        return n
    end

    -- the band nanos standing idle (start test)
    local function IdleBandNanos(T)
        local n = 0
        for _, s in ipairs(T.L.nanos or {}) do
            if s.band and s.state == "nano" and s.unitID and Alive(s.unitID) and not Spring.GetUnitIsBeingBuilt(s.unitID)
               and not Spring.GetUnitIsBuilding(s.unitID) then n = n + 1 end
        end
        return n
    end

    -- the area's plan: fusion blocks (all 4 cells stand as mex / wind) by the tandem rule, a moho on every other mex / wind cell
    local function Plan(T, S, ch, res)
        local LC, L = T.LC, T.L
        local blocks = {}
        for _, fb in ipairs(FUS_BLOCKS) do
            local ok, cs = true, {}
            for _, r in ipairs(fb[1]) do
                for _, dc in ipairs(fb[2]) do
                    local s = ch.grid[r][dc]
                    if not (s and (s.state == "mex" or s.state == "wind")) then ok = false end
                    cs[#cs + 1] = s
                end
            end
            if ok then blocks[#blocks + 1] = cs end
        end
        local nm, nw = 0, 0
        for _, s in ipairs(ch.cells) do if s.state == "mex" then nm = nm + 1 elseif s.state == "wind" then nw = nw + 1 end end
        -- the tandem rule (line_crew TandemWantWind): energy is the scarcer resource against what the builders pull -> fusions to close the gap,
        -- the areas under way (S.pendingE) and this area's own moho upkeep counted
        local mInc = res and (res.metalIncomeS or res.metalIncome) or 0
        local mPull = res and (res.metalPullS or res.metalPull) or 0
        local eInc = res and (res.energyIncomeS or res.energyIncome) or 0
        local ePull = res and (res.energyPullS or res.energyPull) or 0
        -- FLOWS, not the bank (user 2026-12-21: "I think it can be a little deceptive 50% energy storage might be less than one second of production"; eco_sim
        -- bndV4: storage 1.3-3 s of production, pull 2-5% over production at 12-16 min with the bank at 45-99%): energy supply = income + the areas under way
        -- (their fusions' output, their mohos' upkeep) + this area's own moho upkeep; demand = pull + this area's BUILD draw while it goes up (NANOS x 200
        -- BP at E_PER_BT energy per build-time point: a moho is 8100 E over 14,100)
        local ownE = -17 * nm - 45 * nw
        local draw = S.C.NANOS * 200 * S.C.E_PER_BT
        local se = eInc + S.pendingE + ownE
        local de = ePull + draw
        local maxF = S.C.MAX_FUS
        if S.C.E_DRY and (S.eDry or 0) > 0.5 then de = de * (1 + (S.C.E_DRY.K or 0.25)); maxF = math.max(maxF, S.C.E_DRY.FUS or maxF) end
        local G, gPer = S.C.GROW, 0
        if G then
            local eM = math.max(10, math.min(20, ePull / math.max(mPull, 1)))
            local g1, g2 = (G.MOHO or 8) - (G.MEX or 2), G.MOHO or 8
            local k = (G.K or 1) * eM
            de = de + k * ((S.pendingM or 0) + nm * g1 + nw * g2)
            gPer = 4 * k * (nm * g1 + nw * g2) / math.max(1, nm + nw)          -- (a fusion takes four of those cells)
        end
        local sm = mInc + (res and res.metal or 0) / 60
        local FL = S.C.FLOAT
        if FL and res and (res.metal or 0) > (FL.S or 5) * mInc then
            sm = mInc + res.metal / (FL.TAU or 20)
            se = se + (res.energy or 0) / (FL.TAU or 20)
        end
        local rm = sm / math.max(mPull, 1)
        local re = se / math.max(de, 1)
        local nF = 0
        if re < rm or se - de < S.C.E_MARGIN * eInc then
            local need = math.max(rm * de - se, de + S.C.E_MARGIN * eInc - se, 850)
            nF = math.min(#blocks, maxF, math.ceil(need / (850 + gPer)))
        end
        local items, used, dE, clear = {}, {}, 0, {}
        for i = 1, nF do
            local cs = blocks[i]
            local sx, sz = 0, 0
            for _, s in ipairs(cs) do
                sx, sz = sx + s.wx, sz + s.wz; used[s] = true
                if s.state == "wind" then dE = dE - 25 else dE = dE + 3 end
                if s.unitID then clear[#clear + 1] = s.unitID end      -- (under a fusion: reclaimed ahead by the area's nanos)
            end
            items[#items + 1] = { n = ROLES.Get("fusion") or "corfus", wx = sx / 4, wz = sz / 4 }
            dE = dE + 850
        end
        -- ENERGY STORAGE (user 2026-12-21: "add in energy storage to have at least max capacity of ~6 seconds ... I would only add it if there is not an energy
        -- stall since it is bp and e that technically does nothing"): a T2 hardened storage (STORE_UNIT: 40k, 80 x 80 -- a fusion's footprint) on one
        -- free 2 x 2 block while storage (standing + planned) is under STORE_S seconds of production and energy supply covers demand
        local nS = 0
        local SU = S.C.STORE_S and Def(S.C.STORE_UNIT)
        if SU and nF < #blocks and se >= de then
            local store = (res and res.energyStorage or 0) + (S.pendingStore or 0)
            if store < S.C.STORE_S * eInc then nS = 1 end
        end
        for i = nF + 1, nF + nS do
            local cs = blocks[i]
            local sx, sz = 0, 0
            for _, s in ipairs(cs) do
                sx, sz = sx + s.wx, sz + s.wz; used[s] = true
                if s.state == "wind" then dE = dE - 25 else dE = dE + 3 end
                if s.unitID then clear[#clear + 1] = s.unitID end
            end
            items[#items + 1] = { n = S.C.STORE_UNIT, wx = sx / 4, wz = sz / 4 }
        end
        local nMo = 0
        for _, s in ipairs(ch.cells) do
            if not used[s] and (s.state == "mex" or s.state == "wind") then
                items[#items + 1] = { n = ROLES.Get("moho") or "cormoho", wx = s.wx, wz = s.wz }
                dE = dE + (s.state == "mex" and -17 or -45)
                if s.state == "wind" and s.unitID then clear[#clear + 1] = s.unitID end     -- (a moho on a wind cell: the wind goes first; a mex is upgraded in place)
                nMo = nMo + 1
            end
        end
        return items, nF, nMo, dE, rm, re, clear, nS
    end

    -- REORDER (see DEFAULTS)
    local function Reorder(S, frame, res, inc, bank)
        local R = S.C.REORDER
        S.fusName = S.fusName or ROLES.Get("fusion") or "corfus"
        local e = (res.energy or 0) / res.energyStorage
        local want
        local mS, eS = bank / math.max(inc, 1), (res.energy or 0) / math.max(res.energyIncomeS or res.energyIncome or 0, 1)      -- (seconds of income banked)
        if R.RUNOUT and mS > math.max(R.M_S or 3, R.RUNOUT * eS) then want = false
        elseif e >= (R.E or 0.7) and bank < (R.M_S or 3) * inc and not (R.RUNOUT and eS < mS) then want = true
        -- energy short: under FRAC most of the last minute (S.eDry; an unbroken 20 s under it never came in game n56, five minutes at 12% with 5-21k metal banked), or metal piling up
        -- while the energy bank is low
        elseif e <= (S.C.E_DRY and S.C.E_DRY.FRAC or 0.15) or (S.eDry or 0) > 0.5 or (e < 0.4 and bank > 2 * (R.M_S or 3) * inc) then want = false end
        if want == nil then return end                           -- (in between: the count neither runs nor starts over)
        if want == (S.fusLate or false) then S.reF = nil return end
        S.reF = S.reF or frame
        if frame - S.reF < (want and (R.HOLD_S or 20) or 5) * 30 then return end
        S.fusLate, S.reF = want, nil
        local n, m = 0, 0
        for _, ch in ipairs(S.list) do
            local st = ch.st
            if st and st.queue then
                ch.fusLate = want
                local fus, rest = {}, {}
                for _, it in ipairs(st.queue) do
                    if it.n == S.fusName and not it.built and not it.released and it ~= st.currentTask then fus[#fus + 1] = it else rest[#rest + 1] = it end
                end
                if #fus > 0 then
                    local a, b = want and rest or fus, want and fus or rest
                    local q = {}
                    for _, it in ipairs(a) do q[#q + 1] = it end
                    for _, it in ipairs(b) do q[#q + 1] = it end
                    for i = 1, #q do st.queue[i] = q[i] end
                    n, m = n + #fus, m + 1
                end
            end
        end
        Echo(frame, "%s: %d fusions of %d areas go %s", want and "energy full, metal short" or "energy short", n, m, want and "behind the mohos" or "first")
    end

    local function NewSession(T, conID, items, ax, az)
        local layout = {}
        for _, it in ipairs(items) do layout[#layout + 1] = { n = it.n, x = it.wx - ax, z = it.wz - az, f = 0 } end
        local st = T.BP.New({ layout = layout }, conID, ax, az, 0, {})
        for _, it in ipairs(st.queue) do it.strictFrame = true end
        st.handoffProgress = T.CFG.NC_HANDOFF
        st.interruptMinNanos = 0
        st.nanoUnitIDs = T.BP.NanosInRange(ax, az) or {}
        st.clearBlockers = true
        st.clearOnlyDefIDs = {}
        for _, role in ipairs({ "wind", "mex" }) do
            local ud = Def(ROLES.Get(role) or "")
            if ud then st.clearOnlyDefIDs[ud.id] = true end
        end
        return st
    end

    local function StartChunk(T, S, conID, frame, res)
        local ch = table.remove(S.ready, 1)
        if not ch or not Eligible(S, ch) then return false end
        local items, nF, nMo, dE, rm, re, clear, nS = Plan(T, S, ch, res)
        if #items == 0 then ch.state = "skip"; return false end
        if S.fusLate then                                        -- (REORDER is on: this area's fusions last too)
            local fus, rest = {}, {}
            for _, it in ipairs(items) do if it.n == S.fusName then fus[#fus + 1] = it else rest[#rest + 1] = it end end
            for _, it in ipairs(fus) do rest[#rest + 1] = it end
            items = rest
        end
        for _, s in ipairs(ch.cells) do
            s.noRebuild = true                                  -- (line_crew: a T1 unit gone from it leaves the cell "reserved", not "free")
            if s.state == "free" then s.state = "t2" end        -- (closed to T1)
        end
        ch.state, ch.startF, ch.dE, ch.nF, ch.nMo = "t2", frame, dE, nF, nMo
        ch.clear, ch.nS = clear, nS or 0
        S.pendingStore = (S.pendingStore or 0) + 40000 * ch.nS
        S.pendingE = S.pendingE + dE
        ch.dM = S.C.GROW and (nMo or 0) * ((S.C.GROW.MOHO or 8) - (S.C.GROW.MEX or 2)) or 0
        S.pendingM = (S.pendingM or 0) + ch.dM
        local st = NewSession(T, conID, items, ch.wx, ch.wz)
        st.bt2 = ch
        ch.idle0 = ch.idle or 0
        ch.cover0 = Claim(T, S, ch)
        local list = {}
        for id in pairs(S.own[ch.key]) do list[#list + 1] = id end
        st.nanoUnitIDs = list                                    -- (the placer's nanos: the area's own)
        ch.st = st
        ch.fusLate = S.fusLate or false
        Echo(frame, "T2 con %d starts area %s (band %d, cols %d-%d): %d fusion + %d storage + %d moho; %d nanos its own (%d free idle in reach); metal %.2f energy %.2f of pull",
            conID, ch.key, ch.band, ch.k * S.C.CHUNK, ch.k * S.C.CHUNK + S.C.CHUNK - 1, nF, nS or 0, nMo, ch.cover0, ch.idle0, rm, re)
        return st
    end

    local function ChunkDone(T, S, st, frame)
        local ch = st.bt2
        if not ch then return end
        S.pendingE = S.pendingE - (ch.dE or 0)
        S.pendingM = math.max(0, (S.pendingM or 0) - (ch.dM or 0))
        S.pendingStore = math.max(0, (S.pendingStore or 0) - 40000 * (ch.nS or 0))
        S.nStor = (S.nStor or 0) + (ch.nS or 0)
        S.follow[ch.key] = nil
        local ownN = Owned(S, ch)
        Release(S, ch.key, T)
        ch.st = nil
        local built, n = 0, 0
        for _, it in ipairs(st.queue) do n = n + 1; if it.built then built = built + 1 end end
        local secs = math.floor(((frame or 0) - (ch.startF or 0)) / 30)
        if built >= n then
            ch.state = "done"
            S.done = S.done + 1
            S.nMoho, S.nFus = S.nMoho + (ch.nMo or 0), S.nFus + (ch.nF or 0)
            Echo(frame, "area %s done (%d fusion + %d moho) in %d s, %d nanos its own", ch.key, ch.nF or 0, ch.nMo or 0, secs, ownN)
        else
            ch.state = "part"                  -- (partly built: what stands stays; not retried)
            S.failed = S.failed + 1
            Echo(frame, "area %s ended %d of %d built after %d s", ch.key, built, n, secs)
        end
    end

    -- T2 cons: as many as the areas wanted, from the T2 labs (an order is open until its con is out, 120 s at most)
    local function ProduceCons(T, S, frame)
        local labs = T.spineMod and T.spineMod.TempLabs and T.spineMod.TempLabs("bandt2") or {}
        if S.extraLab then labs = { [S.extraLab] = true } end
        local d = Def(S.C.CON)
        if not d then return end
        local mb = T.WG and T.WG.MetalBot
        local alive = #(Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {})
        -- GROUND { CON, MAX, INC } (2026-12-23, game n67: one T2 con made from 15:00 to 17:00 with 23-30 areas wanted, 7 alive and 50-70 band nanos idle, because no
        -- new air con flies while the air is theirs): then a T2 vehicle con is asked for instead (needs.lua "bandcon"), MAX of them alive
        local G = S.C.GROUND
        local gd = G and Def(G.CON or "coracv")
        local ng = gd and #(Spring.GetTeamUnitsByDefs(T.teamID, { gd.id }) or {}) or 0
        alive = alive + ng
        if gd and mb then
            local _, _, _, inc = Spring.GetTeamResources(T.teamID, "metal")
            local short = (mb.airDeny and (inc or 0) >= (G.INC or 700)) and math.min(S.wanted - alive, (G.MAX or 8) - ng) or 0
            mb.bandConShort, mb.bandConShortF, mb.bandConHave = math.max(0, short), frame, ng
        end
        if mb then mb.bandConNeed, mb.bandConNeedF = math.max(0, S.wanted - alive), frame end      -- (t2_direct FIRST_KEEP)
        if mb and mb.airDeny and d.canFly then return end                     -- (air_deny.lua: fighters first; game n34 fed 48 T2 air cons to theirs)
        local recent = {}
        for _, f in ipairs(S.orders) do if frame - f < 120 * 30 then recent[#recent + 1] = f end end
        S.orders = recent
        local want = math.max(1, S.wanted)
        for lab in pairs(labs) do
            if alive + #S.orders >= want then return end
            if Alive(lab) and not Spring.GetUnitIsBeingBuilt(lab) then
                X.OrderT2Con(T, lab, d.id, frame, true)
                S.orders[#S.orders + 1] = frame
            end
        end
    end

    -- NANO_BRAKE (line_transition CFG): mb.nanoHold, once a second
    local function NanoBrake(T, S, frame, inc, pull, bank)
        local B = T.CFG.NANO_BRAKE
        local mb = WG and WG.MetalBot
        local nd = UnitDefNames["cornanotc"]
        if not (B and mb and nd) then return end
        local n = Spring.GetTeamUnitDefCount(T.teamID, nd.id) or 0
        local dt = math.min(120, frame - (S.brakeF or frame)); S.brakeF = frame
        local dry = inc >= (B.FROM or 200) and bank < (B.BANK_S or 0.75) * inc and pull >= 0.95 * inc and n > inc / (B.PER or 6)
        local now = mb.nanoHold and true or false
        if dry ~= now then S.brakeT = (S.brakeT or 0) + dt else S.brakeT = 0 end
        if now then S.brakeSum = (S.brakeSum or 0) + dt end
        if S.brakeT >= 30 * (now and (B.OFF_S or 5) or (B.ON_S or 10)) then
            mb.nanoHold, S.brakeT = not now, 0
            Echo(frame, "nano brake %s: %d nanos for %.0f m/s (one per %.1f), pull %.0f, bank %.0f; %d s held so far", now and "OFF" or "ON", n, inc, inc / math.max(1, n), pull, bank, (S.brakeSum or 0) / 30)
        end
    end

    -- nanos for the working areas: one T1 band con follows each and places nanos on the strip spots near its centre until NANOS reach it
    local function FeedNanos(T, S, frame)
        local crew, LC = T.crew, T.LC
        if not crew or not S.C.FOLLOW then return end
        for spot, f in pairs(S.nanoJobs) do
            if frame - f > S.C.NANO_JOB_S * 30 then
                S.nanoJobs[spot] = nil
                local stands = false
                for _, uid in ipairs(Spring.GetUnitsInCylinder(spot.wx, spot.wz, 24) or {}) do
                    local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]
                    if d and d.name == "cornanotc" then stands = true end
                end
                spot.state = stands and "nano" or "free"        -- (a job that never built: the spot is the crew's again)
            end
        end
        local taken = {}
        for _, id in pairs(S.follow) do taken[id] = true end
        local R2 = S.C.NANO_REACH_R ^ 2
        for _, ch in ipairs(S.list) do
            if ch.state == "t2" then
                local need = S.C.NANOS - Claim(T, S, ch)
                if T.CFG.NANO_BRAKE and WG.MetalBot and WG.MetalBot.nanoHold then need = need - (S.C.NANOS - (T.CFG.NANO_BRAKE.AREA or 8)) end
                if ch.st then
                    local list = {}
                    for id in pairs(S.own[ch.key] or {}) do list[#list + 1] = id end
                    ch.st.nanoUnitIDs = list
                    S.directed = (S.directed or 0) + Direct(T, S, ch)
                end
                for sp in pairs(S.nanoJobs) do if (sp.wx - ch.wx) ^ 2 + (sp.wz - ch.wz) ^ 2 <= R2 then need = need - 1 end end
                if need > 0 then
                    local con = S.follow[ch.key]
                    if not (con and Alive(con) and crew.cons[con]) then
                        -- the follower: a band con, idle ones first, then the nearest
                        con = nil
                        local bd
                        for id, c in pairs(crew.cons) do
                            -- (air cons only, unless FOLLOW_GROUND: a bot con following an area walked in and was walled in by its T2 -- user 2026-12-21)
                            local cd = UnitDefs[Spring.GetUnitDefID(id) or -1]
                            local okKind = S.C.FOLLOW_GROUND or (cd and cd.canFly)
                            if okKind and c.lane and c.lane.band and not c.cmdr and not taken[id] and Alive(id) then
                                local x, _, z = Spring.GetUnitPosition(id)
                                local d = x and ((x - ch.wx) ^ 2 + (z - ch.wz) ^ 2) or 1e18
                                if not (c.phase == "idle" or c.phase == "guard") then d = d + 1e8 end
                                if not bd or d < bd then con, bd = id, d end
                            end
                        end
                        if con then S.follow[ch.key], taken[con] = con, true end
                    end
                    local c = con and crew.cons[con]
                    if c and #(c.jobs or {}) < 2 then
                        local spots = {}
                        for _, strip in pairs(T.L.strips or {}) do
                            for _, sp in ipairs(strip.spots) do
                                if sp.state == "free" and (sp.wx - ch.wx) ^ 2 + (sp.wz - ch.wz) ^ 2 <= R2 then
                                    spots[#spots + 1] = { sp = sp, d = (sp.wx - ch.wx) ^ 2 + (sp.wz - ch.wz) ^ 2 }
                                end
                            end
                        end
                        table.sort(spots, function(a, b) return a.d < b.d end)
                        for i = 1, math.min(#spots, need, 2 - #(c.jobs or {})) do
                            local sp = spots[i].sp
                            LC.QueueJob(crew, con, { name = "cornanotc", x = sp.wx, z = sp.wz, f = 0, tag = "bt2nano" })
                            sp.state = "bt2"            -- (the band crew's nano rule leaves it alone)
                            S.nanoJobs[sp] = frame
                        end
                    end
                end
            end
        end
    end

    -- the T2 cons are the broker's (line_transition registers air cons only when the line's own air lab exists; BANDS has none)
    function X.BandT2UnitFinished(T, unitID, defID)
        if not (T.CFG.BAND_T2 and T.L and T.L.isBands and T.CB) then return end
        local S = State(T)
        local d = UnitDefs[defID]
        if d and d.name == S.C.AIRCON1 and (S.air1Pending or 0) > 0 and not CB.IsManaged(T.CB, unitID) and not (T.crew and T.crew.cons[unitID]) then
            S.air1Pending = S.air1Pending - 1
            Spring.GiveOrderToUnit(unitID, X.CMD_STOP, {}, {})
            CB.Add(T.CB, unitID, defID)
            S.lent = unitID
            Echo(T.frame, "T1 air con %d out for the spine's %s (free in the broker)", unitID, S.C.LAB)
            return
        end
        local gr = d and S.C.GROUND and d.name == (S.C.GROUND.CON or "coracv")
        if d and (d.name == S.C.CON or gr) and not CB.IsManaged(T.CB, unitID) then
            if gr then Echo(T.frame, "T2 ground con %d joins the T2 pass", unitID) end
            Spring.GiveOrderToUnit(unitID, X.CMD_STOP, {}, {})
            CB.Add(T.CB, unitID, defID)
            S.cons = (S.cons or 0) + 1
            if #S.orders > 0 and not gr then table.remove(S.orders, 1) end
            if gr then CB.Assign(T.CB, T.frame, T.lastRes) end      -- (an area at once, or the spine's OnUnitFinished keeps it)
        end
    end

    -- the spine's T2 lab job needs a T1 air con to place it (slot_spine: AirOnly), ordered from the line's air labs -- none in BANDS: an idle band
    -- air con goes to the broker free, else one is ordered from a standing T1 air lab
    local function LendLabCon(T, S, frame)
        if S.lent and Alive(S.lent) then return end
        local crew, LC = T.crew, T.LC
        if not (crew and T.CB) then return end
        local nLabs = 0
        for _ in pairs(T.spineMod and T.spineMod.TempLabs and T.spineMod.TempLabs("bandt2") or {}) do nLabs = nLabs + 1 end
        if nLabs >= S.labsWanted then return end
        for id, c in pairs(crew.cons) do
            local d = UnitDefs[Spring.GetUnitDefID(id) or -1]
            if d and d.canFly and c.lane and c.lane.band and not c.cmdr and not (c.jobs and #c.jobs > 0) and (c.phase == "idle" or c.phase == "guard") then
                LC.Release(crew, id)
                Spring.GiveOrderToUnit(id, X.CMD_STOP, {}, {})
                CB.Add(T.CB, id, Spring.GetUnitDefID(id))
                CB.Release(T.CB, id)
                S.lent = id
                Echo(frame, "band air con %d lent to the broker for the spine's %s", id, S.C.LAB)
                return
            end
        end
        local d1, dc = Def(S.C.AIR1), Def(S.C.AIRCON1)
        if not (d1 and dc) or frame - (S.air1OrderF or -1e9) < 60 * 30 then return end
        for _, lab in ipairs(Spring.GetTeamUnitsByDefs(T.teamID, { d1.id }) or {}) do
            if not Spring.GetUnitIsBeingBuilt(lab) then
                X.LT.OrderCon(T.WG, lab, dc.id, frame, true)
                S.air1Pending, S.air1OrderF = (S.air1Pending or 0) + 1, frame
                Echo(frame, "T1 air con ordered from lab %d for the spine's %s", lab, S.C.LAB)
                return
            end
        end
    end

    local function Active(S)
        local n = 0
        for _, st in ipairs(S.sessions) do if not st.done then n = n + 1 end end
        return n
    end

    function X.UpdateBandT2(T, frame, res)
        if not (T.CFG.BAND_T2 and T.L and T.L.isBands) then return end
        local S = State(T)
        -- the con broker (hand-out, the jobs' sessions, production) runs in UpdateGrids, i.e. only from the LINE's air lab -- none in BANDS: run it
        -- here while the T2 pass is on (nano_cols does the same before the line's air lab stands)
        if S.on and T.CB and T.phase ~= "grids" then CB.Update(T.CB, frame, res) end
        -- (every EVERY frames since the last run: the macro ticks on frames 3, 13, 23 ... in the engine, so frame % 30 == 0 never came -- real game 5 had
        -- no T2 at all while eco_sim, which calls every frame, had it at 13:43)
        if frame - (S.lastF or -1e9) < S.C.EVERY then return end
        S.lastF = frame
        Chunks(T, S)
        local inc = res and (res.metalIncomeS or res.metalIncome) or 0
        local pull = res and (res.metalPullS or res.metalPull) or 0
        local bank = res and res.metal or 0
        NanoBrake(T, S, frame, inc, pull, bank)
        if not S.on then
            local free, live = 0, 0
            for _, s in ipairs(T.L.slots) do
                if s.state == "free" then free = free + 1; live = live + 1
                elseif s.state == "mex" or s.state == "wind" or s.state == "ordered" or s.state == "building" then live = live + 1 end
            end
            local idle = IdleBandNanos(T)
            if idle >= S.C.START_IDLE or (live > 0 and free / live < S.C.START_FREE_FRAC) or (S.C.START_INCOME and inc >= S.C.START_INCOME)
               or (S.C.START_BANK and bank >= S.C.START_BANK) then
                S.on, S.onF = true, frame
                Echo(frame, "T2 pass starts: %d band nanos idle, %d of %d band cells free, income %.0f, bank %.0f", idle, free, live, inc, bank)
            else
                if frame - (S.waitLog or -1e9) >= 1800 then
                    S.waitLog = frame
                    Echo(frame, "waiting: %d band nanos idle (start at %d), %d of %d band cells free, income %.0f, bank %.0f", idle, S.C.START_IDLE, free, live, inc, bank)
                end
                return
            end
        end
        if S.C.E_DRY and res and (res.energyStorage or 0) > 0 then
            local dry = (res.energy or 0) < (S.C.E_DRY.FRAC or 0.15) * res.energyStorage and 1 or 0
            S.eDry = (S.eDry or 0) + (dry - (S.eDry or 0)) * math.min(1, (frame - (S.eDryF or frame)) / 1800)
            S.eDryF = frame
        end
        if S.C.REORDER and res and (res.energyStorage or 0) > 0 then Reorder(S, frame, res, inc, bank) end
        -- how many areas: those working + what the metal not being spent supports (SPEND caps the T2 budget)
        local active = Active(S)
        local spare = inc - pull + math.max(0, bank - S.C.BANK_KEEP) / 30
        local wanted = active + math.max(0, math.floor(spare / S.C.AREA_RATE))
        if S.C.SPEND then wanted = math.min(wanted, math.max(1, math.floor(S.C.SPEND / S.C.AREA_RATE))) end
        -- FLOOR = { FROM, PER } (2026-12-23, game n14: the army took every metal from 10:00 on, spare was 0, one area at work and no moho between 12:00 and 16:00;
        -- income 745 -> 1158 while the enemy went 1056 -> 2414): from FROM m/s at least one area per PER m/s, whatever the army leaves
        local FL = S.C.FLOOR
        if FL and inc >= (FL.FROM or 400) then wanted = math.max(wanted, math.floor(inc / (FL.PER or 250))) end
        local FU = S.C.FULL
        if FU then
            local free, live = 0, 0
            for _, s in ipairs(T.L.slots) do
                if s.state == "free" then free = free + 1; live = live + 1
                elseif s.state == "mex" or s.state == "wind" or s.state == "ordered" or s.state == "building" then live = live + 1 end
            end
            local frac = live > 0 and free / live or 0
            local full = live > 0 and frac < (FU.FRAC or 0.1) * (S.full and 2 or 1)
            if full ~= (S.full or false) then
                S.full = full
                Echo(frame, "the bands are %s: %d of %d cells free, income %.0f, %d areas working", full and "FULL" or "not full any more", free, live, inc, active)
            end
            if full then wanted = math.max(wanted, math.floor(inc / (FU.PER or 100))) end
        end
        if (T.ecoUntil or 0) > frame then wanted = math.max(wanted, active, math.floor(inc / ((FL or {}).PER or 125))) + (T.ecoAreas or 2) end      -- (an economy play: more areas at once)
        wanted = math.max(1, math.min(wanted, S.C.MAX_AREAS))
        S.wanted = wanted
        S.labsWanted = math.min(S.C.MAX_LABS, 1 + math.floor(wanted / S.C.LAB_PER_CONS))
        local direct = T.CFG.T2_DIRECT and X.T2DirectLab(T, S.C.LAB)              -- (T2_DIRECT: the lab by the line is this pass's)
        S.extraLab = direct ~= "way" and direct or nil
        if T.spineMod and T.spineMod.WantTemp and not direct then
            T.spineMod.WantTemp("bandt2", S.C.LAB, S.labsWanted, 3 * S.C.EVERY + 60)
            local d1 = Def(S.C.AIR1)
            local have = d1 and #(Spring.GetTeamUnitsByDefs(T.teamID, { d1.id }) or {}) > 0
            if d1 and not have then T.spineMod.WantTemp("bandt2air1", S.C.AIR1, 1, 3 * S.C.EVERY + 60) end
        end
        -- the next areas: the most idle nanos in reach first
        local cands = {}
        for _, ch in ipairs(S.list) do
            if Eligible(S, ch) then ch.idle = IdleCover(T, S, ch); cands[#cands + 1] = ch end
        end
        table.sort(cands, function(a, b) if a.idle ~= b.idle then return a.idle > b.idle end return a.key < b.key end)
        S.ready, S.nElig = {}, #cands
        for i = 1, math.min(#cands, math.max(0, wanted - active)) do S.ready[i] = cands[i] end
        if not direct then LendLabCon(T, S, frame) end
        FeedNanos(T, S, frame)
        ProduceCons(T, S, frame)
        -- [BT2D] (log channel BT2D, off by default): why an area is slow -- the first TRACE_N working areas every 10 s
        if LOG.On("BT2D") and frame - (S.traceF or -1e9) >= 300 then
            S.traceF = frame
            local eStore = (res and res.energyStorage and res.energyStorage > 0) and res.energyStorage or 1
            local mStore = (res and res.metalStorage and res.metalStorage > 0) and res.metalStorage or 1
            local shown = 0
            for _, ch in ipairs(S.list) do
                if ch.state == "t2" and ch.st and shown < (S.C.TRACE_N or 3) then
                    shown = shown + 1
                    local st = ch.st
                    local built, n, up, prog, cur = 0, 0, 0, 0, "-"
                    local mineF = {}
                    for _, it in ipairs(st.queue or {}) do
                        n = n + 1
                        if it.built then built = built + 1
                        elseif it.frameID and Alive(it.frameID) and Spring.GetUnitIsBeingBuilt(it.frameID) then
                            up = up + 1
                            mineF[it.frameID] = true
                            local _, _, _, _, bp = Spring.GetUnitHealth(it.frameID)
                            prog = prog + (bp or 0)
                        end
                    end
                    if st.currentTask then cur = tostring(st.currentTask.n or st.currentTask.name or "?") end
                    local onMine, other, idle = 0, 0, 0
                    for id in pairs(S.own[ch.key] or {}) do
                        local b = Spring.GetUnitIsBuilding(id)
                        if not b then idle = idle + 1 elseif mineF[b] then onMine = onMine + 1 else other = other + 1 end
                    end
                    local cx, cz
                    if st.builderID then local x, _, z = Spring.GetUnitPosition(st.builderID); cx, cz = x, z end
                    local cd = cx and math.sqrt((cx - ch.wx) ^ 2 + (cz - ch.wz) ^ 2) or -1
                    local cb = st.builderID and Spring.GetUnitIsBuilding(st.builderID)
                    Spring.Echo(string.format("[BT2D] %s area %s age %ds: built %d/%d, frames up %d (sum progress %.2f), placing %s | own nanos %d: on its frames %d, other %d, idle %d | con %s at %d, building %s | E %.0f%% inc %.0f pull %.0f | M %.0f%% inc %.0f pull %.0f",
                        Clock(frame), ch.key, math.floor((frame - (ch.startF or frame)) / 30), built, n, up, prog, cur, Owned(S, ch), onMine, other, idle,
                        tostring(st.builderID), cd, cb and (mineF[cb] and "its frame" or "other") or "nothing",
                        100 * (res and res.energy or 0) / eStore, res and (res.energyIncomeS or res.energyIncome) or 0, res and (res.energyPullS or res.energyPull) or 0,
                        100 * (res and res.metal or 0) / mStore, res and (res.metalIncomeS or res.metalIncome) or 0, res and (res.metalPullS or res.metalPull) or 0))
                end
            end
        end
        if frame - (S.lastLog or -1e9) >= S.C.LOG_EVERY then
            S.lastLog = frame
            local labs, nj, nc = 0, 0, 0
            for _ in pairs(T.spineMod and T.spineMod.TempLabs and T.spineMod.TempLabs("bandt2") or {}) do labs = labs + 1 end
            for _ in pairs(S.nanoJobs) do nj = nj + 1 end
            local d = Def(S.C.CON)
            if d then nc = #(Spring.GetTeamUnitsByDefs(T.teamID, { d.id }) or {}) end
            for _, st in ipairs(S.sessions) do
                local bd = not st.done and st.builderID and UnitDefs[Spring.GetUnitDefID(st.builderID) or -1]
                if bd and not bd.canFly then nc = nc + 1 end                -- (the ground cons at work for the pass)
            end
            local owned, short = 0, 0
            for _, ch in ipairs(S.list) do if ch.state == "t2" then local o = Owned(S, ch); owned = owned + o; if o < S.C.NANOS then short = short + 1 end end end
            Echo(frame, "status: labs %d of %d, T2 cons %d, areas wanted %d working %d (nanos owned %d, %d areas short of %d), done %d (%d fusion, %d moho), ended part %d, eligible %d, idle band nanos %d, nano jobs %d, energy plan %+.0f",
                labs, S.labsWanted, nc, wanted, active, owned, short, S.C.NANOS, S.done, S.nFus, S.nMoho, S.failed, #cands, IdleBandNanos(T), nj, S.pendingE)
        end
    end

    X.jobs.bandt2 = function(T, cb)
        if not T.CFG.BAND_T2 then return end
        local S = State(T)
        CB.AddJob(cb, { name = "bandt2", section = "line", prio = S.C.PRIO, tier = "t2", kind = S.C.GROUND and "any" or nil, useReserve = true, sessions = S.sessions,
            want = function()
                if not S.on then return 0 end
                return math.max(0, math.min(S.wanted - Active(S), #S.ready))
            end,
            near = function() local ch = S.ready[1]; if ch then return ch.wx, ch.wz end end,
            start = function(id, frame, res) return StartChunk(T, S, id, frame, res) end,
            onDone = function(st, frame)
                ChunkDone(T, S, st, frame or T.frame)
                if st.builderID and Alive(st.builderID) then CB.Release(cb, st.builderID) end
            end,
            produce = function() end })      -- (ProduceCons runs in UpdateBandT2: one place counts the orders)
    end
end

return M
