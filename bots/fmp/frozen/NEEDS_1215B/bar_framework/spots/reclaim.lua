-- bar_framework/spots/reclaim.lua  (2026-12-10, the Supreme bot: rez bots reclaim the trees on our side)
-- User 2026-12-10: "Rez bots are a very good way to get e early and they also have combat use."  Supreme's trees hold ~270k energy a side
-- (map_spots.py --terrain).  The trees on our half are binned into CELL-elmo cells; each rez bot takes the best cell -- energy left over
-- (distance + DIST_K), shared out by how many bots already work it -- and gets an AREA reclaim on it (CMD.RECLAIM x, y, z, r: the engine
-- reclaims every feature in the circle), as the user did in the replay.  A cell is re-read (GetFeaturesInCylinder) while bots work it; a
-- bot whose cell is spent, or that has had the same cell past MAX_HOLD_F, gets a new one.  S.treeEnergy (all cells) is what the planner's
-- rez-bot want reads.  The rez bots' orders are only given here (rez_broker is wreck-only and tied to army_broker).
--
--   local RC = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/reclaim.lua")
--   local R = RC.New(S)  ;  R.Init()  ;  R.Tick(frame)
local M = {}

M.CFG = { CELL = 320, R = 260, DIST_K = 700, SPENT_E = 400, REREAD_F = 90, MAX_HOLD_F = 60 * 30, MIN_CELL_E = 1500, IDLE_F = 60 }

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(S)
    local C = M.CFG
    local R = { cells = {}, job = {}, reclaimOrders = 0 }

    local function cellEnergy(c)
        local e = 0
        for _, f in ipairs(Spring.GetFeaturesInCylinder(c.x, c.z, C.R + 40) or {}) do
            local _, _, en = Spring.GetFeatureResources(f)
            e = e + (en or 0)
        end
        return e
    end

    function R.Init()
        local map = S.map
        local byKey = {}
        for _, f in ipairs(Spring.GetAllFeatures() or {}) do
            local _, _, en = Spring.GetFeatureResources(f)
            if (en or 0) > 0 then
                local x, _, z = Spring.GetFeaturePosition(f)
                local mine = (x - map.hx) ^ 2 + (z - map.hz) ^ 2 <= (x - map.ex) ^ 2 + (z - map.ez) ^ 2
                if mine then
                    local i, j = math.floor(x / C.CELL), math.floor(z / C.CELL)
                    local k = i .. ":" .. j
                    local c = byKey[k]
                    if not c then
                        c = { x = (i + 0.5) * C.CELL, z = (j + 0.5) * C.CELL, e = 0, bots = 0 }
                        byKey[k] = c
                        R.cells[#R.cells + 1] = c
                    end
                    c.e = c.e + en
                end
            end
        end
        R.total()
        S.log(string.format("[SUP] trees: %d cells on our side, %.0f energy", #R.cells, S.treeEnergy))
    end

    function R.total()
        local t = 0
        for _, c in ipairs(R.cells) do if c.e >= C.MIN_CELL_E then t = t + c.e end end
        S.treeEnergy = t
    end

    local function assign(bot, frame)
        local x, _, z = Spring.GetUnitPosition(bot)
        if not x then return end
        local best, bs = nil, 0
        for _, c in ipairs(R.cells) do
            if c.e >= C.MIN_CELL_E then
                local s = c.e / (D(x, z, c.x, c.z) + C.DIST_K) / (1 + c.bots)
                if s > bs then best, bs = c, s end
            end
        end
        local old = R.job[bot]
        if old then old.cell.bots = old.cell.bots - 1 end
        R.job[bot] = nil
        if not best then return end
        best.bots = best.bots + 1
        R.job[bot] = { cell = best, f = frame }
        Spring.GiveOrderToUnit(bot, (CMD and CMD.RECLAIM) or 90, { best.x, Spring.GetGroundHeight(best.x, best.z) or 0, best.z, C.R }, {})
        R.reclaimOrders = R.reclaimOrders + 1
    end

    function R.Tick(frame)
        -- re-read the cells being worked
        for _, c in ipairs(R.cells) do
            if c.bots > 0 and frame - (c.readF or 0) >= C.REREAD_F then c.e, c.readF = cellEnergy(c), frame end
        end
        R.total()
        local alive = {}
        for _, bot in ipairs(S.byClass.rez or {}) do
            alive[bot] = true
            local u = S.units[bot]
            if u and u.built and S.tasks.Busy(bot) then          -- the planner has it helping a build
                local j = R.job[bot]
                if j then j.cell.bots = j.cell.bots - 1; R.job[bot] = nil end
            elseif u and u.built then
                local j = R.job[bot]
                -- (2026-12-11, user: "The rez bots stand idle instead of reclaiming trees") a bot whose reclaim is no longer its order (the
                -- area is done, or something else ordered it) gets a new cell at once; the old one is re-read before it is offered again
                local idle = false
                if j and frame - j.f > C.IDLE_F then
                    local q = Spring.GetUnitCommands(bot, 1)
                    idle = not (q and q[1] and q[1].id == ((CMD and CMD.RECLAIM) or 90))
                    if idle then j.cell.e = cellEnergy(j.cell); j.cell.readF = frame end
                end
                if not j or idle or j.cell.e < C.SPENT_E or frame - j.f > C.MAX_HOLD_F then assign(bot, frame) end
            end
        end
        for bot, j in pairs(R.job) do
            if not alive[bot] then j.cell.bots = j.cell.bots - 1; R.job[bot] = nil end
        end
    end

    return R
end

return M
