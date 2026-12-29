-- bar_framework/line_transition/con_lab.lua
-- CON_LAB2 (user 2026-12-15): "To get more eco in the t1 phase build a nother bot lab with 2 nanos near it that makes more bot cons.  I would say
-- after ~20 cons make it.  The idea is to reduce how far the cons need walk to get to start their line and also let us build cons faster."
-- Once AFTER line cons are out (T.lineConCount, set by the macro), the fan row (line_crew LC.FAN) that is the MEDOID of the rows not yet
-- opened (the smallest summed distance from its start to the other rows' starts) is opened now, and the first 3 columns x 2 rows of it are
-- reserved for a T1 bot lab facing the row's corridor, with NANOS slots in the next column for its nanos.  The nearest line con that can build
-- the lab queues it (LC.QueueJob, urgent) with the nanos after it.  The finished lab is T.conLab2ID: the macro holds it (TileLabHold) and
-- queues line cons in it like the starter lab (one open order at a time); a con from it takes the free lane nearest to it, or grows the fan
-- row nearest to it (LC.MOVE_ON / NearestFreeLane).  Its nanos are kept guarding it.  [LT] "con lab" rows.
-- Options read (LT.CFG): CON_LAB2 = { AFTER = 20, NANOS = 2, UNIT = "corlab", HELPERS = 2, HELP_R = 900 }

local M = {}
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")

function M.Install(X)
    local LT, Clock = X.LT, X.Clock
    local ReleaseHelpers      -- (defined below its first use: without this the use read a nil global, 2026-12-23)

    -- the medoid of the fan rows still to open
    local function PickRow(T)
        local LC, crew = T.LC, T.crew
        if not LC.FAN then return nil end
        crew.fanQueue = crew.fanQueue or LC.FanRows()
        local q = crew.fanQueue
        local best, bd
        for _, d in ipairs(q) do
            local sx, sz = LC.FanStart(d)
            local sum = 0
            for _, e in ipairs(q) do
                local ex, ez = LC.FanStart(e)
                sum = sum + math.sqrt((sx - ex) ^ 2 + (sz - ez) ^ 2)
            end
            if not bd or sum < bd then best, bd = d, sum end
        end
        return best
    end

    local function Spot(T, wx, wz, defID, facing)
        local best
        for dx = -48, 48, 16 do
            for dz = -48, 48, 16 do
                local d = dx * dx + dz * dz
                if not best or d < best.d then
                    local x, z = T.BP.SnapToBuildGrid(defID, wx + dx, wz + dz, facing)
                    local ok = Spring.TestBuildOrder(defID, x, Spring.GetGroundHeight(x, z) or 0, z, facing)
                    if ok and ok ~= 0 then best = { d = d, x = x, z = z } end
                end
            end
        end
        if best then return best.x, best.z end
        return nil
    end

    -- the nearest line con (not the commander) that can build the lab
    local function Builder(T, defID, wx, wz, skip)
        local best, bd
        for id, c in pairs(T.crew.cons) do
            local ud = Spring.GetUnitDefID(id)
            if id ~= skip and not c.cmdr and ud and T.BP.CanBuild(ud, defID) and c.phase ~= "suspended" and not (c.jobs and #c.jobs > 0) then
                local x, _, z = Spring.GetUnitPosition(id)
                local d = x and ((x - wx) ^ 2 + (z - wz) ^ 2)
                if d and (not bd or d < bd) then best, bd = id, d end
            end
        end
        return best
    end

    local function Update(T, frame, res)
        local C = T.CFG.CON_LAB2
        if not C or not T.L or not T.crew then return end
        local def = UnitDefNames[C.UNIT or ROLES.Get("lab_t1_bot") or "corlab"]
        if not def then return end
        local S = T.cl2
        if not S then
            if (T.lineConCount or 0) < (C.AFTER or 20) then return end
            if frame % 30 ~= 0 then return end
            local d = PickRow(T)
            local lane = d and T.LC.MakeFanRow(T.crew, d)
            if not lane then
                T.cl2 = { state = "off" }
                Spring.Echo("[LT] " .. Clock(frame) .. " con lab: no fan row left to put it in (off)")
                return
            end
            -- its first 3 columns x 2 rows (the lab) and the next column (the nanos)
            local cols = {}
            for _, s in ipairs(lane.slots) do cols[s.k] = cols[s.k] or {}; cols[s.k][#cols[s.k] + 1] = s end
            local ks = {}
            for k in pairs(cols) do ks[#ks + 1] = k end
            table.sort(ks, function(a, b) if d.dir > 0 then return a < b end return a > b end)
            local slots, nanos = {}, {}
            for i = 1, math.min(3, #ks) do for _, s in ipairs(cols[ks[i]]) do slots[#slots + 1] = s end end
            if ks[4] then for _, s in ipairs(cols[ks[4]]) do if #nanos < (C.NANOS or 2) then nanos[#nanos + 1] = s end end end
            local wx, wz, n = 0, 0, 0
            for _, s in ipairs(slots) do
                if s.state ~= "free" then
                    T.cl2 = { state = "off" }
                    Spring.Echo(string.format("[LT] %s con lab: the start of fan row %s%d is not free (%s) -- off", Clock(frame), d.kind, d.i, s.state))
                    return
                end
                wx, wz, n = wx + s.wx, wz + s.wz, n + 1
            end
            for _, s in ipairs(slots) do s.state = "reserved" end
            for _, s in ipairs(nanos) do s.state = "reserved" end
            T.cl2 = { state = "reserved", lane = lane, slots = slots, nanos = nanos, wx = wx / math.max(1, n), wz = wz / math.max(1, n),
                      facing = T.BP.RotateFacing(2, T.L.rot), since = frame }
            Spring.Echo(string.format("[LT] %s CON LAB site: fan row %s%d (lane %d), %d slots + %d nano slots at (%d, %d); %d line cons out",
                Clock(frame), d.kind, d.i, lane.id, #slots, #nanos, T.cl2.wx, T.cl2.wz, T.lineConCount or 0))
            return
        end
        if S.state == "reserved" and frame - (S.tryF or -1e9) >= 150 then
            S.tryF = frame
            local x, z = Spot(T, S.wx, S.wz, def.id, S.facing)
            local b = x and Builder(T, def.id, S.wx, S.wz)
            if not (x and b) then
                if frame - (S.logF or -1e9) >= 1800 then
                    S.logF = frame
                    Spring.Echo(string.format("[LT] %s con lab due: %s", Clock(frame), x and "no line con free to build it" or "no legal spot"))
                end
                return
            end
            T.LC.QueueJob(T.crew, b, { name = def.name, x = x, z = z, f = S.facing, tag = "conlab2", urgent = true })
            -- the nanos by a second con at the same time (queued behind the lab they stood ~1 and ~2 min after it: eco_sim seed 1)
            local nd = UnitDefNames[ROLES.Get("nano")]
            local b2 = (nd and Builder(T, nd.id, S.wx, S.wz, b)) or b
            for _, s in ipairs(S.nanos) do T.LC.QueueJob(T.crew, b2, { name = ROLES.Get("nano"), x = s.wx, z = s.wz, f = 0, tag = "cl2nano", urgent = true }) end
            S.state, S.queuedF, S.builder, S.x, S.z = "queued", frame, b, x, z
            Spring.Echo(string.format("[LT] %s CON LAB queued: %s at (%d, %d) by line con %d", Clock(frame), def.name, x, z, b))
        end
        for key, h in pairs(S.helpers or {}) do
            local alive = Spring.GetUnitDefID(key)
            if not alive or not Spring.GetUnitIsBeingBuilt(key) or T.frame - h.since > 120 * 30 then ReleaseHelpers(T, key) end
        end
        -- its nanos guard it (nano_broker) while it stands
        if S.state == "done" and T.conLab2ID and frame % 90 == 0 then
            if not Spring.GetUnitDefID(T.conLab2ID) then
                Spring.Echo(string.format("[LT] %s con lab %d lost", Clock(frame), T.conLab2ID))
                T.conLab2ID, S.state = nil, "reserved"
                for _, s in ipairs(S.slots) do s.state = "reserved" end
                return
            end
            local NANO = T.BP.NANO
            if NANO then
                for _, nid in ipairs(T.BP.NanosInRange(S.x, S.z) or {}) do NANO.Guard(NANO.PRIO.BALANCE, nid, T.conLab2ID) end
            end
        end
    end

    -- HELPERS (user 2026-12-15: "Don't build a nano with one con have ~3 build the same one"): when the lab's or a nano's frame goes up, the
    -- HELPERS nearest free line cons (no job, not building, within HELP_R) are taken off their lanes (LC.Suspend) to REPAIR it, and handed
    -- back (LC.Resume) when the job ends or the frame is gone
    function ReleaseHelpers(T, key)
        local S = T.cl2
        local h = S and S.helpers and S.helpers[key]
        if not h then return end
        for _, id in ipairs(h.ids) do if T.crew.cons[id] then T.LC.Resume(T.crew, id) end end
        S.helpers[key] = nil
    end

    local function TakeHelpers(T, j)
        local C, S = T.CFG.CON_LAB2, T.cl2
        local n = (C.HELPERS or 2)
        if n <= 0 or not S then return end
        local x, _, z = Spring.GetUnitPosition(j.unitID)
        if not x then return end
        local cands = {}
        for id, c in pairs(T.crew.cons) do
            if not c.cmdr and c.phase ~= "suspended" and c.phase ~= "build" and not c.curJob and not (c.jobs and #c.jobs > 0) then
                local cx, _, cz = Spring.GetUnitPosition(id)
                local d = cx and math.sqrt((cx - x) ^ 2 + (cz - z) ^ 2)
                if d and d <= (C.HELP_R or 900) then cands[#cands + 1] = { id = id, d = d } end
            end
        end
        table.sort(cands, function(a, b) return a.d < b.d end)
        local ids = {}
        for i = 1, math.min(n, #cands) do
            local id = cands[i].id
            T.LC.Suspend(T.crew, id)
            Spring.GiveOrderToUnit(id, CMD.REPAIR, { j.unitID }, {})
            ids[#ids + 1] = id
        end
        if #ids == 0 then return end
        S.helpers = S.helpers or {}
        S.helpers[j.unitID] = { ids = ids, since = T.frame }
        Spring.Echo(string.format("[LT] %s con lab: %d line con(s) help build %s %d", Clock(T.frame), #ids, j.name or "?", j.unitID))
    end

    local function JobStarted(T, j)
        if (j.tag ~= "conlab2" and j.tag ~= "cl2nano") or not j.unitID then return end
        TakeHelpers(T, j)
        local NANO = T.BP.NANO
        if j.tag ~= "conlab2" or not NANO then return end
        local x, _, z = Spring.GetUnitPosition(j.unitID)
        if not x then return end
        for _, nid in ipairs(T.BP.NanosInRange(x, z) or {}) do NANO.Assist(NANO.PRIO.HANDOFF, nid, j.unitID) end
    end

    local function JobDone(T, j, state)
        local S = T.cl2
        if not S then return end
        if j.unitID then ReleaseHelpers(T, j.unitID) end
        if j.tag == "cl2nano" then
            Spring.Echo(string.format("[LT] %s con lab nano %s", Clock(T.frame), state))
            return
        end
        if state ~= "done" then
            S.tries = (S.tries or 0) + 1
            Spring.Echo(string.format("[LT] %s con lab job %s (try %d)", Clock(T.frame), state, S.tries))
            S.state = (S.tries >= 3) and "off" or "reserved"
            return
        end
        T.conLab2ID, S.state = j.unitID, "done"
        Spring.Echo(string.format("[LT] %s CON LAB finished (%d), %.0fs after it was queued", Clock(T.frame), j.unitID,
            (T.frame - (S.queuedF or T.frame)) / 30))
    end

    X.UpdateConLab2, X.ConLab2JobStarted, X.ConLab2JobDone = Update, JobStarted, JobDone
end

return M
