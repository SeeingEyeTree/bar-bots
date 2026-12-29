-- bar_framework/spots/labs.lua  (2026-12-10, the Supreme bot: factory queues from the planner's wants)
-- The planner says how many of each kind it wants made (S.wants: con, con2, trans, rez, aircon -- from the work waiting: free spots, T1 mexes
-- to upgrade, flights it had no transport for, tree energy left).  Each lab with a short queue makes the kind it can build that is wanted
-- most; the rez lab (S.rezLab, the opener's second bot lab) puts rez bots first.  No fixed counts or order past the opener (S.labHold holds
-- the opener's lab until its own queue is out).
--
--   local LBS = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/labs.lua")
--   local L = LBS.New(S)  ;  L.Tick(frame)
local CAT = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/catalog.lua")

local M = {}

M.CFG = { DEPTH = 2, ORDER = { "con2", "con", "trans", "htrans", "rez", "aircon" }, REZ_FIRST = { "rez", "con" } }
-- what one more of a kind is worth per second of build time (planner.CFG.UNIT_RATE / the unit's build time): a lab makes the wanted kind
-- worth the most per second of its own time
local PL = VFS.Include("LuaUI/Widgets/frozen/NEEDS_1215B/bar_framework/spots/planner.lua")

function M.New(S)
    local C = M.CFG
    local L = { made = {} }

    local function queueLen(lab)
        local q = Spring.GetFactoryCommands(lab, C.DEPTH + 1)
        return type(q) == "table" and #q or (q or 0)
    end

    -- the wanted kind this lab should make next (most worth per second of its build time), from `wants`; nil when nothing it can build
    local function pick(lab, info, wants)
        local order = (lab == S.rezLab) and C.REZ_FIRST or C.ORDER
        local best, pv = nil, 0
        for i, kind in ipairs(order) do
            local w = wants[kind] or 0
            local def = w > 0 and CAT.Def(kind, info.def)
            if def then
                local rate = PL.CFG.UNIT_RATE[kind] or 0.01
                local v = rate / math.max(UnitDefs[def].buildTime or 1, 1)
                if lab == S.rezLab and i == 1 then v = math.huge end       -- the rez lab makes rez bots first
                if v > pv then best, pv = kind, v end
            end
        end
        return best, best and CAT.Def(best, info.def)
    end

    -- for a lab another module holds (the army's air lab): what the eco wants from it now (kind, def), counted as made when `take`
    function L.PickFor(lab, take)
        local info = S.units[lab]
        if not info then return nil end
        local kind, def = pick(lab, info, S.wants or {})
        if kind and take then
            S.wants[kind] = (S.wants[kind] or 1) - 1
            L.made[kind] = (L.made[kind] or 0) + 1
        end
        return kind, def
    end

    function L.Tick(frame)
        local wants = {}
        for k, v in pairs(S.wants or {}) do wants[k] = v end
        for _, lab in ipairs(S.byClass.lab or {}) do
            local info = S.units[lab]
            if info and info.built and not S.labHold[lab] and queueLen(lab) < C.DEPTH then
                local kind, def = pick(lab, info, wants)
                if kind then
                    Spring.GiveOrderToUnit(lab, -def, {}, {})
                    wants[kind] = wants[kind] - 1
                    L.made[kind] = (L.made[kind] or 0) + 1
                end
            end
        end
    end

    return L
end

return M
