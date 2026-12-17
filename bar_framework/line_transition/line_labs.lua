-- bar_framework/line_transition/line_labs.lua
-- LINE_LABS (2026-12-15, user: "I think we also have a lot of idle bp in the line that has nanos built in it.  Have the front of it have labs or
-- something so those nanos have something to do once the mexs are built.  There is about 4k metal in bp doing almost nothing."):
-- every EVERY frames from FROM, the line's own nanos (the nano row, line_crew L.nanos) that have built nothing for IDLE_S are counted.  With at
-- least MIN_IDLE of them, a T1 lab (UNIT, a vehicle plant) goes on the 3x2 block of lane-1 slots (the commander lane's two rows, next to the
-- nano row) that the most idle nanos reach: the nanos reclaim the mexes / winds on those slots (the slots are taken off the line for good),
-- then the nearest line con builds the lab there (LC.QueueJob, urgent), facing the lane-1 corridor.  The finished lab is handed to the spine
-- (SP.AdoptLab keep: its queue, the army budget); the nanos in reach assist it.  At most MAX labs, one at a time.  [LL] rows.
-- Options read (LT.CFG): LINE_LABS = { UNIT = "corvp", MIN_IDLE = 6, IDLE_S = 20, MAX = 3, FROM = 5:00, EVERY = 30 }
local M = {}
local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")

M.DEFAULTS = { UNIT = "corvp", MIN_IDLE = 6, IDLE_S = 20, MAX = 3, FROM = 5 * 60 * 30, EVERY = 30, LANE = 1, TIMEOUT_S = 150 }
local TAG = "linelab"

function M.Install(X)
    local Clock = X.Clock
    local function Echo(frame, fmt, ...) Spring.Echo("[LL] " .. Clock(frame or 0) .. " " .. string.format(fmt, ...)) end
    local function Alive(id) return id ~= nil and Spring.GetUnitDefID(id) ~= nil end
    local function Dist(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

    local function State(T)
        if not T.ll then
            local C = {}
            for k, v in pairs(M.DEFAULTS) do C[k] = v end
            if type(T.CFG.LINE_LABS) == "table" then for k, v in pairs(T.CFG.LINE_LABS) do C[k] = v end end
            T.ll = { C = C, idleF = {}, labs = {}, n = 0 }
        end
        return T.ll
    end

    -- the line's nanos and how long each has been idle
    local function IdleNanos(T, S, frame)
        local out = {}
        for _, s in ipairs(T.L.nanos or {}) do
            local id = s.unitID
            if id and Alive(id) and not Spring.GetUnitIsBeingBuilt(id) then
                if Spring.GetUnitIsBuilding(id) then S.idleF[id] = nil
                else
                    S.idleF[id] = S.idleF[id] or frame
                    if frame - S.idleF[id] >= S.C.IDLE_S * 30 then
                        local x, _, z = Spring.GetUnitPosition(id)
                        if x then out[#out + 1] = { id = id, x = x, z = z } end
                    end
                end
            end
        end
        return out
    end

    -- the 3x2 block of the lane's slots (rows 1-2) the most idle nanos reach; slots in use by eco are fine (reclaimed), not starter / reserved
    local function PickSite(T, S, idle)
        local lane = T.L.lanes[S.C.LANE]
        if not lane then return nil end
        local nd = UnitDefNames[ROLES.Get("nano") or "cornanotc"]
        local reach = ((nd and nd.buildDistance) or 400) - 40
        local at = {}
        for _, s in ipairs(lane.slots) do at[s.row] = at[s.row] or {}; at[s.row][s.k] = s end
        local ok = function(s) return s and (s.state == "wind" or s.state == "mex" or s.state == "free") and not s.noRebuild end
        local best
        local ks = {}
        for _, s in ipairs(lane.slots) do if s.row == 1 then ks[#ks + 1] = s.k end end
        table.sort(ks)
        for _, k0 in ipairs(ks) do
            local slots, good = {}, true
            for row = 1, 2 do for k = k0, k0 + 2 do local s = at[row] and at[row][k]; if ok(s) then slots[#slots + 1] = s else good = false end end end
            if good then
                local wx, wz = 0, 0
                for _, s in ipairs(slots) do wx, wz = wx + s.wx, wz + s.wz end
                wx, wz = wx / 6, wz / 6
                local n = 0
                for _, nn in ipairs(idle) do if Dist(nn.x, nn.z, wx, wz) <= reach then n = n + 1 end end
                if n >= S.C.MIN_IDLE and (not best or n > best.n) then best = { slots = slots, wx = wx, wz = wz, n = n, k0 = k0 } end
            end
        end
        return best
    end

    -- OUTSIDE (2026-12-16, user, with a screenshot of the 3 line labs next to the nano row: "The labs in the line are good they are just on the
    -- wrong side"): the lab goes past the lane's slot rows AND the next lane's (line-local z = the lane-1 block's centre + OUTSIDE, 256: beyond
    -- lane 3's rows 176 / 240), facing out to open ground; no slot is reclaimed.  Same columns (k0 .. k0 + 2) as the inside rule; the column
    -- block the most idle nanos reach (within their build distance + REACH_PAD of the lab's centre) with a legal spot wins.
    local function PickSiteOutside(T, S, idle, defID, facing)
        local lane = T.L.lanes[S.C.LANE]
        if not lane then return nil end
        local nd = UnitDefNames[ROLES.Get("nano") or "cornanotc"]
        local reach = ((nd and nd.buildDistance) or 400) + (S.C.REACH_PAD or 30)
        S.usedK = S.usedK or {}
        local r1 = {}
        for _, s in ipairs(lane.slots) do if s.row == 1 then r1[s.k] = s end end
        local rz = 0
        for _, z in ipairs(lane.rows or {}) do rz = rz + z end
        rz = rz / math.max(1, #(lane.rows or {})) + S.C.OUTSIDE
        local best
        for k0, s in pairs(r1) do
            if r1[k0 + 2] and not S.usedK[k0] and not S.usedK[k0 + 1] and not S.usedK[k0 - 1] and not S.usedK[k0 + 2] and not S.usedK[k0 - 2] then
                local bx = (s.bx + r1[k0 + 2].bx) / 2
                local wx, wz = T.LC.World(T.L, bx, rz)
                local n = 0
                for _, nn in ipairs(idle) do if Dist(nn.x, nn.z, wx, wz) <= reach then n = n + 1 end end
                if n >= S.C.MIN_IDLE and (not best or n > best.n) then
                    local x, z = T.BP.SnapToBuildGrid(defID, wx, wz, facing)
                    local ok = Spring.TestBuildOrder(defID, x, Spring.GetGroundHeight(x, z) or 0, z, facing)
                    if ok and ok ~= 0 then best = { slots = {}, wx = x, wz = z, n = n, k0 = k0, outside = true } end
                end
            end
        end
        return best
    end

    local function Update(T, frame, res)
        local C0 = T.CFG.LINE_LABS
        if not C0 or not T.L or not T.crew or frame % 30 ~= 0 then return end
        local S = State(T)
        local C = S.C
        if frame < C.FROM or frame % C.EVERY ~= 0 then return end
        local def = UnitDefNames[C.UNIT]
        if not def then return end
        local NANO = T.BP.NANO
        local cur = S.cur
        if cur then
            if cur.state == "clear" then
                -- reclaim what stands on the site (nanos in reach), then the build
                local left = 0
                for _, s in ipairs(cur.site.slots) do
                    if s.unitID and Alive(s.unitID) then
                        left = left + 1
                        if NANO then for _, nid in ipairs(T.BP.NanosInRange(s.wx, s.wz) or {}) do NANO.Reclaim(NANO.PRIO.CLEAR, nid, s.unitID) end end
                    end
                end
                if left == 0 then
                    local x, z = T.BP.SnapToBuildGrid(def.id, cur.site.wx, cur.site.wz, cur.facing)
                    local best, bd
                    for id, c in pairs(T.crew.cons) do
                        if not c.cmdr and T.BP.CanBuild(Spring.GetUnitDefID(id), def.id) then
                            local cx, _, cz = Spring.GetUnitPosition(id)
                            local d = cx and Dist(cx, cz, x, z)
                            if d and (not bd or d < bd) then best, bd = id, d end
                        end
                    end
                    if best and T.LC.QueueJob(T.crew, best, { name = def.name, x = x, z = z, f = cur.facing, tag = TAG, urgent = true }) then
                        cur.state, cur.con, cur.x, cur.z, cur.qF = "build", best, x, z, frame
                        Echo(frame, "line lab %d: site clear, con %d builds %s at (%d, %d)", S.n + 1, best, def.name, x, z)
                    end
                elseif frame - cur.since > C.TIMEOUT_S * 30 then
                    Echo(frame, "line lab: the site did not clear in %d s -- given up", C.TIMEOUT_S); S.cur = nil
                end
            elseif cur.state == "build" and frame - cur.qF > C.TIMEOUT_S * 30 then
                Echo(frame, "line lab: not built in %d s -- given up", C.TIMEOUT_S); S.cur = nil
            end
            return
        end
        -- hand finished labs to the spine
        local SP = T.spineOn and T.spineMod
        for uid in pairs(S.labs) do
            if not Alive(uid) then S.labs[uid] = nil
            elseif not Spring.GetUnitIsBeingBuilt(uid) and S.labs[uid] == "built" and SP and SP.AdoptLab then
                if SP.AdoptLab(uid, Spring.GetUnitDefID(uid), 0, nil, { keep = true }) then S.labs[uid] = "adopted"; Echo(frame, "line lab %d handed to the spine", uid) end
            end
        end
        if S.n >= C.MAX then return end
        local idle = IdleNanos(T, S, frame)
        if #idle < C.MIN_IDLE then return end
        local facing = C.OUTSIDE and T.BP.RotateFacing(0, T.L.rot) or T.BP.RotateFacing(2, T.L.rot)   -- (OUTSIDE: facing away from the line; else the lane-1 corridor)
        local site
        if C.OUTSIDE then site = PickSiteOutside(T, S, idle, def.id, facing) else site = PickSite(T, S, idle) end
        if not site then
            if frame - (S.noSiteF or -1e9) >= 1800 then S.noSiteF = frame; Echo(frame, "%d line nanos idle %d s+, no 3x2 lane-%d block%s in reach of %d of them", #idle, C.IDLE_S, C.LANE,
                C.OUTSIDE and " (outside)" or "", C.MIN_IDLE) end
            return
        end
        for _, s in ipairs(site.slots) do s.noRebuild = true end
        if site.outside then S.usedK[site.k0] = true end
        S.cur = { state = "clear", site = site, since = frame, facing = facing }
        Echo(frame, "%d line nanos idle %d s+: line lab %d %s lane-%d columns k %d-%d (%d of them reach it)%s", #idle, C.IDLE_S,
            S.n + 1, site.outside and "OUTSIDE (past lane 3's rows)" or "on", C.LANE, site.k0, site.k0 + 2, site.n, site.outside and "" or " -- clearing the slots")
    end

    local function JobDone(T, j, state)
        local S = T.ll
        if not S or not S.cur then return end
        if state == "done" and j.unitID then
            S.labs[j.unitID] = "built"; S.n = S.n + 1
            Echo(T.frame or 0, "line lab %d finished (%d)", S.n, j.unitID)
        else
            Echo(T.frame or 0, "line lab job %s", tostring(state))
        end
        S.cur = nil
    end

    X.UpdateLineLabs, X.LineLabsJobDone, X.LINE_LAB_TAG = Update, JobDone, TAG
end

return M
