-- bar_framework/line_transition/nano_cols/recovery.lua
-- Recovery for the nano-column block (user 2026-10-30, after stress tests in eco_sim: killing the block's nanos left 3.3k m/s at 20:00 instead
-- of 8.9k, wiping the block 0.7k, killing the T1 air lab froze income at 2.4k -- nothing was ever rebuilt).
--   BLOCKS / NANO ROWS (NC_RECOVER, every NC_RECOVER_EVERY frames): a finished block (T1 or T2, the T2 air labs and T1 air lab blocks included)
--     whose item spots are buildable again lost something: a T1 block goes back on its build front's redo list, a retrofitted block back to its
--     retro front with the same target.  A finished nano row with an empty nano spot goes back on its nano front -- only while a block in its
--     reach still needs build power (a stretch whose blocks are all final loses its nanos to the reclaim anyway).  Not while an enemy stands
--     within NC_RECOVER_SAFE_R of it.  "Buildable again" (TestBuildOrder > 0) means nothing else stands there: an anti-nuke put on a mex spot
--     (defense_crew COVER_REPLACE_MEX) or a skipped item does not count as lost.
--   T1 AIR LAB (NC_AIRLAB_RECOVER): with no T1 air lab standing (the line's was killed) there are no air cons, so the fronts stop.  The next
--     block of the first build front with room becomes a T1 air lab, built by a block con -- or, when no T1 air con is left, by a ground con
--     borrowed from the spine (con_broker CB.TakeAny).  The new lab is the macro's air lab from then on (T.airLabID).
-- Part of line_transition (installed after nano_cols/fronts.lua).  Log rows "[NC] recover ...".

local LOG_NC = VFS.Include("LuaUI/Widgets/bar_framework/log.lua").On("NC")   -- [NC] rows are debug, off by default (2026-11-25; bar_framework/log.lua: METALBOT_LOG=NC / bot_testing --log NC turns them on)
local function LogNC(s) if LOG_NC then Spring.Echo(s) end end
local M = {}

function M.Install(X)
    local CB, Clock = X.CB, X.Clock
    local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")

    local function Echo(T, fmt, ...) LogNC(string.format("[NC] %s recover: " .. fmt, Clock(T.frame or 0), ...)) end

    local function Free(defID, x, z)
        if not defID then return false end
        local y = Spring.GetGroundHeight(x, z) or 0
        local r = Spring.TestBuildOrder(defID, x, y, z, 0)
        if not (r and r > 0) then return false end
        -- something of this type stands there anyway (eco_sim never marks a factory's footprint: a standing T2 lab read as lost every 10 s)
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, 16) or {}) do
            if Spring.GetUnitDefID(uid) == defID then return false end
        end
        return true
    end

    -- redo lists rebuild from the origin outward: the first nanos / blocks back are the ones the rest can be built from
    local function InsertByRow(list, item, row)
        local k = #list + 1
        for i, it in ipairs(list) do
            local r = type(it) == "table" and it.r or it
            if math.abs(row) < math.abs(r) then k = i; break end
        end
        table.insert(list, k, item)
    end

    local function Safe(T, x, z)
        local R = T.CFG.NC_RECOVER_SAFE_R
        if not R or R <= 0 then return true end
        local ally = Spring.GetMyAllyTeamID and Spring.GetMyAllyTeamID()
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, R) or {}) do
            local a = Spring.GetUnitAllyTeam(uid)
            if a and ally and a ~= ally then return false end
        end
        return true
    end

    -- the kind of items a finished block should have standing now
    local function StandingKind(b)
        if b.virtual then return nil end                 -- (NC_T2_ONLY: a virtual block has nothing standing)
        if b.state == "final" then return b.target end
        if b.state == "t1done" and b.kind ~= "gap" then return (b.kind == "lab" and b.one) and "lab1" or b.kind end
        return nil
    end

    local function Missing(nc, kind, j, r, cells)
        local n = 0
        for _, it in ipairs(nc.L.BlockItems(kind, j, r, cells)) do
            local ud = UnitDefNames[ROLES.Get(it.role)]
            if ud and Free(ud.id, it.x, it.z) then n = n + 1 end
        end
        return n
    end

    local function PendingRows(nc)
        local n = 0
        for _, f in ipairs(nc.fronts) do if f.kind == "nano" then n = n + #f.redo end end
        return n
    end
    X.NcPendingRows = PendingRows

    local function CheckBlocks(T, nc)
        -- CAP_MODE (bar_framework/cap_mode.lua, user 2026-11-08): at the unit cap nothing lost is rebuilt -- the slots go to Dragons and the proxy
        local cm = T.WG and T.WG.CapMode
        if cm and cm.on then return end
        local nBlk, nRow = 0, 0
        local nurseries = X.NcNurseryCount(nc)
        for _, b in pairs(nc.blocks) do
            local kind = StandingKind(b)
            -- a nursery the sink no longer needs (more of them than nc.nurseryWant): once its nanos are all gone it becomes a mex block on its build
            -- front (retrofitted later like any other); until then it is not rebuilt
            if kind == "nursery" and nurseries > (nc.nurseryWant or 0) then
                local items = nc.L.BlockItems("nursery", b.j, b.r)
                if Missing(nc, "nursery", b.j, b.r) >= #items then
                    local f = nc.fk["build:" .. b.j .. ":" .. (b.r >= 0 and 1 or -1)]
                    if f then
                        b.kind, b.state, b.recovered = "mex", "redo", nil
                        InsertByRow(f.redo, b, b.r)
                        nurseries = nurseries - 1
                        Echo(T, "nursery %d:%d is empty and no longer needed -- it becomes a mex block", b.j, b.r)
                    end
                end
                kind = nil
            end
            if kind then
                local miss = Missing(nc, kind, b.j, b.r, b.cells)
                if miss > 0 then
                    local cx, cz = nc.L.BlockCenter(b.j, b.r)
                    if Safe(T, cx, cz) then
                        local dir = b.r >= 0 and 1 or -1
                        if b.state == "final" then
                            b.state, b.rebuildTarget, b.wasFinal = "t1done", b.target, true   -- the retro front rebuilds it as it was
                            Echo(T, "block %d:%d (%s) lost %d -- back to its retro front", b.j, b.r, b.target, miss)
                        else
                            local f = nc.fk["build:" .. b.j .. ":" .. dir]
                            if f then
                                b.state, b.recovered = "redo", true
                                InsertByRow(f.redo, b, b.r)
                                Echo(T, "block %d:%d (%s) lost %d -- back to its build front", b.j, b.r, b.kind, miss)
                            end
                        end
                        nBlk = nBlk + 1
                    end
                end
            end
        end
        -- nano rows: only while a block in reach still needs build power
        local nanoDef = UnitDefNames[ROLES.Get("nano")]
        for key, state in pairs(nc.rows) do
            if state == "built" then
                local i, q = key:match("^(%-?%d+):(%-?%d+)$")
                i, q = tonumber(i), tonumber(q)
                local items = nc.L.NanoItems(i, q)
                local miss = 0
                for _, it in ipairs(items) do if Free(nanoDef and nanoDef.id, it.x, it.z) then miss = miss + 1 end end
                if miss > 0 and Safe(T, items[2].x, items[2].z) then
                    local useful = false
                    for _, br in ipairs(nc.L.BlocksInReach(items[2].a, items[2].c, 432)) do
                        local b = X.NcBlock(nc, br.j, br.r)
                        if nc.L.RowOK(br.r) and not (b and (b.state == "final" or (b.state == "t1done" and b.kind == "lab"))) then useful = true; break end
                    end
                    -- a fill row is rebuilt while the sink wants nanos to fly (sink_lift.lua SINK_NURSERY = "rows"): it is the nursery
                    if not useful and nc.fillRows and nc.fillRows[key] and (nc.nurseryRowsWant or 0) > 0 then useful = true end
                    local f = nc.fk["nano:" .. i .. ":" .. (q >= 0 and 1 or -1)]
                    if useful and f then
                        nc.rows[key] = nil
                        InsertByRow(f.redo, q, q)
                        nc.nanoRowsBuilt = math.max(0, nc.nanoRowsBuilt - 1)
                        nRow = nRow + 1
                    end
                end
            end
        end
        if nRow > 0 then Echo(T, "%d nano row(s) lost nanos -- back to their nano fronts", nRow) end
        -- NC_FERRY_REARM: the block lost (almost) all its nanos: the ferry brings line nanos again to restart it (the transport is reused)
        local K = T.CFG
        if K.NC_FERRY_REARM and nc.nanoN < K.NC_FERRY_REARM and nRow + PendingRows(nc) > 0 and (not nc.ferry or nc.ferry.done)
           and (T.frame or 0) - (nc.ferryRearmF or -1e9) > 3600 then
            nc.ferryRearmF = T.frame
            local tids = nc.ferry and nc.ferry.tids or {}
            X.NcFerryOpen(T, nc, T.frame or 0)
            if nc.ferry then
                nc.ferry.rearm = true                 -- released once the block has 2 x NC_FERRY_REARM nanos again (not by the T2 / row rule)
                for _, id in ipairs(tids) do if Spring.GetUnitDefID(id) then nc.ferry.tids[#nc.ferry.tids + 1] = id end end
                Echo(T, "only %d nanos left in the block: the ferry runs again", nc.nanoN)
            end
        end
        nc.recovered = (nc.recovered or 0) + nBlk + nRow
    end

    -- ── the T1 air lab ─────────────────────────────────────────────────────────────────────────────────

    -- NC_EARLY (2026-12-15, user: "the idea is there is a lab that will always make air cons first"): the block has its OWN air lab, so
    -- only that lab counts.  Game t1g_7: the line's air lab finished at 7:42 while a ground con was still on the block's; the block's lab was
    -- dropped (the con stayed booked to it all game) and the line's lab made fighters / Shurikens / transports and not one air con.
    local function OwnAirLab(T) return type(T.CFG.NC_EARLY) == "table" end
    local function AirLabStands(T, nc)
        if OwnAirLab(T) then
            local id = nc and nc.ownAirLab
            return id ~= nil and Spring.GetUnitDefID(id) ~= nil and not Spring.GetUnitIsBeingBuilt(id)
        end
        if T.airLabID and Spring.GetUnitDefID(T.airLabID) and not Spring.GetUnitIsBeingBuilt(T.airLabID) then return true end
        return #(X.AirConLabs(T)) > 0
    end
    local CMD_PRIORITY = 34571                   -- BAR's builder priority command (1 = high)

    -- a new block on the first build front (staffing order) that has a free next row: it becomes the air lab
    local function AllocAirLabBlock(T, nc)
        for _, f in ipairs(nc.fronts) do
            if f.kind == "build" and not f.done then
                local r = X.NcRowOfStep(f)
                if nc.L.RowOK(r) and not X.NcBlock(nc, f.col, r) then
                    local b = { j = f.col, r = r, kind = "airlab", state = "redo" }
                    nc.blocks[f.col .. ":" .. r] = b
                    f.step = f.step + 1
                    table.insert(f.redo, 1, b)                -- the front's next con builds it first
                    return b, f
                end
            end
        end
        return nil
    end

    local function CheckAirLab(T, nc, frame, res)
        local K = T.CFG
        if not K.NC_AIRLAB_RECOVER or not T.airConDefID then return end
        -- NC_AIRLAB_INCOME (2026-12-20, STACK: the block from the first second chose its air lab at 0:01 and the commander built it on 7 m/s --
        -- build power before the metal to use it): no air lab before this metal income (nil = at once)
        -- NC_AIRLAB_AT (user 2026-12-20: "use bot cons unitl at least 8 min"): not before this frame either
        if K.NC_AIRLAB_AT and frame < K.NC_AIRLAB_AT and not AirLabStands(T, nc) and not nc.airLab then return end
        if K.NC_AIRLAB_INCOME and not AirLabStands(T, nc) and not nc.airLab then
            local r = T.lastRes
            if not (r and (r.metalIncomeS or r.metalIncome or 0) >= K.NC_AIRLAB_INCOME) then return end
        end
        if AirLabStands(T, nc) then
            if nc.airLab then
                Echo(T, "a T1 air lab stands again")
                local A0 = nc.airLab
                if A0.con and Spring.GetUnitDefID(A0.con) then          -- (the con was left booked to "ncairlab" for good before)
                    if A0.fromBroker then CB.Release(T.CB, A0.con) else CB.GiveBack(T.CB, A0.con, "ncairlab") end
                end
                nc.airLab = nil
            end
            for _, job in ipairs(T.ncGroundJobs or {}) do job.kind = "any" end          -- (an air lab stands: ground cons may work the block too)
            return
        end
        local A = nc.airLab
        if not A then
            local b = AllocAirLabBlock(T, nc)
            if not b then
                if frame - (nc.airLabNoRoomF or -1e9) > 1800 then nc.airLabNoRoomF = frame; Echo(T, "no T1 air lab and no free block for one") end
                return
            end
            A = { block = b, since = frame }
            nc.airLab = A
            Echo(T, "no T1 air lab stands: block %d:%d becomes one", b.j, b.r)
        end
        -- no T1 air con left to build it: borrow a ground con (the spine's) and build it ourselves
        -- (2026-12-15: no T1 AIR con -- the free ground cons NC_FROM_LINE leaves in the broker are T1 too, and "no T1 con at all" never held)
        if A.block.state == "redo" and (OwnAirLab(T) or CB.Count(T.CB, 1, nil, "air") == 0) and not A.con then
            local lab = UnitDefNames[ROLES.Get("lab_t1_air")]
            local cx, cz = nc.L.BlockCenter(A.block.j, A.block.r)
            -- a FREE ground con in the broker first (NC_FROM_LINE's; TakeAny only borrows from the pools), else one borrowed from a pool
            local uid = lab and CB.Take(T.CB, "ncairlab", { kind = "ground", near = { cx, cz },
                canTake = function(id) local d = Spring.GetUnitDefID(id); return d ~= nil and T.BP.CanBuild(d, lab.id) end })
            A.fromBroker = uid ~= nil
            uid = uid or (lab and CB.TakeAny(T.CB, "ncairlab", { defID = lab.id, kind = "ground", near = { cx, cz } }))
            if uid then
                for _, f in ipairs(nc.fronts) do
                    for k = #f.redo, 1, -1 do if f.redo[k] == A.block then table.remove(f.redo, k) end end
                end
                local items = nc.L.BlockItems("airlab", A.block.j, A.block.r)
                A.con, A.st = uid, X.NcNewSession(T, uid, items, cx, cz)
                A.conF = frame
                A.block.state = "t1"
                -- the con lab goes up at HIGH builder priority (t1g_7: one con on it at low priority in the 4-7 min metal squeeze, no frame in 3 min)
                if OwnAirLab(T) then Spring.GiveOrderToUnit(uid, CMD_PRIORITY, { 1 }, {}) end
                Echo(T, "no T1 air con left: ground con %d builds the air lab", uid)
                for _, job in ipairs(T.ncGroundJobs or {}) do job.kind = "any" end      -- NC_EARLY GROUND: the block's T1 jobs take ground cons from now
            elseif frame - (A.askF or -1e9) > 900 then
                A.askF = frame
                Echo(T, "no T1 air con and no ground con to borrow yet")
            end
        end
        -- (2026-12-15, game t1g_18a: every con given the job had commands "40,25" -- REPAIR / GUARD from BAR's stock idle-builder widgets,
        -- which eco_sim does not run -- so the placer never saw it idle and never gave the build order): while nothing of the lab stands and
        -- the con holds no build order for it, its queue is cleared and the order given directly (every 30 frames, from 5 s after it took the job)
        if A.st and A.con and A.conF and frame - A.conF >= 150 and Spring.GetUnitDefID(A.con) then
            local it = A.st.queue and A.st.queue[1]
            local labD = UnitDefNames[ROLES.Get("lab_t1_air")]
            if it and labD and not it.frameID and not it.built then
                local has = false
                for _, c in ipairs(Spring.GetUnitCommands(A.con, 3) or {}) do if c.id == -labD.id then has = true end end
                if not has and it.wx then
                    Spring.GiveOrderToUnit(A.con, CMD.STOP, {}, {})
                    Spring.GiveOrderToUnit(A.con, -labD.id, { it.wx, Spring.GetGroundHeight(it.wx, it.wz) or 0, it.wz, it.f or 0 }, {})
                    A.forced = (A.forced or 0) + 1
                    if A.forced == 1 or A.forced % 10 == 0 then
                        Echo(T, "the air lab's con %d had no build order for it: queue cleared, order given (%d)", A.con, A.forced)
                    end
                end
            end
        end
        -- (2026-12-15, games t1g_7 / mir_2: the line bot con given the job at ~4:00 never placed the lab; another con built it at 10:24) -- no
        -- frame of the lab 45 s after the con took the job: log what the con is doing, let it go, the next free con tries
        if A.st and A.con and A.conF and frame - A.conF >= 90 * 30 then
            local started = false
            for _, it in ipairs(A.st.queue or {}) do if it.frameID or it.built then started = true end end
            local q = Spring.GetUnitCommands(A.con, 3) or {}
            local cmds = {}
            local labD = UnitDefNames[ROLES.Get("lab_t1_air")]
            for _, c in ipairs(q) do
                cmds[#cmds + 1] = tostring(c.id)
                if labD and c.id == -labD.id then started = true end      -- (its build order stands: walking there / waiting for metal is fine)
            end
            if not started then
                Echo(T, "the air lab's con %d placed nothing in 90 s (commands: %s) -- let go, another con tries", A.con, table.concat(cmds, ","))
                if Spring.GetUnitDefID(A.con) then
                    if A.fromBroker then CB.Release(T.CB, A.con) else CB.GiveBack(T.CB, A.con, "ncairlab") end
                end
                A.con, A.st, A.conF = nil, nil, nil
                A.block.state = "redo"
            else
                A.conF = nil       -- (the frame stands: no more checks)
            end
        end
        if A.st then
            T.BP.Update(A.st, frame, res)
            if A.st.done then
                if A.con and Spring.GetUnitDefID(A.con) then
                    if OwnAirLab(T) then Spring.GiveOrderToUnit(A.con, CMD_PRIORITY, { 0 }, {}) end
                    if A.fromBroker then CB.Release(T.CB, A.con) else CB.GiveBack(T.CB, A.con, "ncairlab") end
                end
                A.block.state = "t1done"
                A.con, A.st = nil, nil
            end
        end
    end

    function X.NcRecover(T, nc, frame, res)
        local K = T.CFG
        -- NC_EARLY HANDOFF (2026-12-15, user: "an air lab in the nano cols that make air cons first but if there are enough it just works like a
        -- normal air lab, handed over to the spine"): once AIR_CONS T1 air cons stand, the block's air lab goes to the spine (AdoptLab keep)
        local E = K.NC_EARLY
        local SP = T.spineOn and T.spineMod
        if type(E) == "table" and E.HANDOFF and nc.ownAirLab and not nc.airLabHanded and frame % 30 == 0 and SP and SP.AdoptLab
           and Spring.GetUnitDefID(nc.ownAirLab) and CB.Count(T.CB, 1, nil, "air") >= (E.AIR_CONS or 4) then
            if SP.AdoptLab(nc.ownAirLab, Spring.GetUnitDefID(nc.ownAirLab), 0, nil, { keep = true }) then
                nc.airLabHanded = true
                Echo(T, "the block's air lab %d goes to the spine (%d air cons stand)", nc.ownAirLab, CB.Count(T.CB, 1, nil, "air"))
            end
        end
        if K.NC_AIRLAB_RECOVER and frame % 30 == 0 then CheckAirLab(T, nc, frame, res) end
        if K.NC_RECOVER and frame % K.NC_RECOVER_EVERY == 0 then CheckBlocks(T, nc) end
    end

    -- a T1 air lab finished in the block: it is the macro's air lab now (air cons, the TileLabHold, the reserve)
    function X.NcRecoverUnitFinished(T, nc, unitID, defID, x, z)
        local A = nc.airLab
        if A and A.st then T.BP.OnUnitFinished(A.st, unitID, defID, x, z) end
        local ud = UnitDefs[defID]
        if not (ud and ud.name == ROLES.Get("lab_t1_air")) then return end
        local _, c = nc.L.Local(x, z)
        if c < 0 or c > nc.L.width then return end
        if not (T.airLabID and Spring.GetUnitDefID(T.airLabID)) then
            T.airLabID = unitID
            T.labDefID = T.labDefID or defID
            Echo(T, "T1 air lab %d stands in the block: air cons come from it", unitID)
        end
        if T.CFG.NC_LEAN and X.NcFerryOrderFirst then X.NcFerryOrderFirst(T, nc, unitID, T.frame or 0) end   -- the ferry's transport first
        X.ForceFirstAirCons(T, unitID, T.frame or 0)           -- FIRST_AIR_CONS (once, the first T1 air lab of ours)
        if not (nc.ownAirLab and Spring.GetUnitDefID(nc.ownAirLab)) then
            nc.ownAirLab = unitID                          -- NC_EARLY HANDOFF: the block's own air lab
            nc.airLabHanded = nil                          -- (a rebuilt one is handed over again)
            -- it makes air cons all game, also when the line's air lab is T.airLabID (con_orders AirConLabs reads capAirLabs; the macro's
            -- TileLabHold keeps everything else out while an air con is in its queue)
            if OwnAirLab(T) then           -- (also when it is T.airLabID now: the line's air lab takes that id when it finishes later)
                T.capAirLabs = T.capAirLabs or {}
                T.capAirLabs[#T.capAirLabs + 1] = { x = x, z = z, id = unitID, nc = true }
                Echo(T, "the block's air lab %d stands: it makes air cons first", unitID)
            end
        end
    end
end

return M
