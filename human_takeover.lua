-- bar_framework/human_takeover.lua
-- HUMAN TAKEOVER (2026-11-24, user: "the bot normally controls units but if I give an army unit an order it is released and it will not try and give
-- it an order"): a person plays alongside the bot on the bot's own team.  The moment the person gives an army unit an order from the UI, that unit
-- is the person's for good: no order from the bot reaches it again.  Builders (cons, rez bots, nanos) stay the bot's.
--
-- How (two layers):
--   1. Every controller widget wraps Spring and VFS first thing (M.Wrap): the widget and every module it includes (VFS.Include is wrapped so nested
--      includes keep it) see a Spring whose GiveOrderToUnit / ...Array / ...Map drop the person's units.  Per widget, NOT the global Spring: BAR's
--      own UI widgets (formation drags, ...) give the person's orders through Lua and must keep working.
--   2. army_broker refuses claims on them and click_army leaves them out of its groups (WG.HumanTakeover.owned), so the planners do not count
--      units they cannot command.
-- Included modules see the state as the global HUMAN_TAKEOVER (only in this include env: in LuaUI's globals it is nil, so other bots are untouched).
-- The person's orders are seen with widget:CommandNotify (it fires only for UI commands, never for Spring.GiveOrder*: human_control_logger.lua).
-- State toggles (fire state, move state, repeat, on/off, cloak, ...) do not count as taking a unit.  /botunits gives the selected units back.
-- Used by candidates/CORE_T1G_HUMAN (all three controllers call M.Wrap; the unit controller calls M.Install).

local M = {}

local function State(WG)
    WG.HumanTakeover = WG.HumanTakeover or { owned = {}, n = 0 }
    return WG.HumanTakeover
end
M.State = State

-- -> Spring, VFS for the widget: orders to the person's units are dropped, and every include sees the same Spring
function M.Wrap(S, V, WG)
    local st = State(WG)
    local owned = st.owned
    local P = setmetatable({}, { __index = S })
    P.GiveOrderToUnit = function(u, ...) if owned[u] then return false end return S.GiveOrderToUnit(u, ...) end
    P.GiveOrderArrayToUnit = function(u, ...) if owned[u] then return false end return S.GiveOrderArrayToUnit(u, ...) end
    local function keep(list)
        if not next(owned) then return list end
        local out = {}
        for i = 1, #list do if not owned[list[i]] then out[#out + 1] = list[i] end end
        return out
    end
    P.GiveOrderToUnitArray = function(list, ...)
        local l = keep(list or {})
        if #l == 0 then return false end
        return S.GiveOrderToUnitArray(l, ...)
    end
    P.GiveOrderArrayToUnitArray = function(list, ...)
        local l = keep(list or {})
        if #l == 0 then return false end
        return S.GiveOrderArrayToUnitArray(l, ...)
    end
    P.GiveOrderToUnitMap = function(map, ...)
        local out = {}
        for u, v in pairs(map or {}) do if not owned[u] then out[u] = v end end
        return S.GiveOrderToUnitMap(out, ...)
    end
    local G = (getfenv and getfenv(0)) or _G
    local V2 = setmetatable({}, { __index = V })
    local inc = setmetatable({ Spring = P, HUMAN_TAKEOVER = st }, { __index = G })   -- (army_broker / click_army read HUMAN_TAKEOVER)
    inc.VFS = V2
    V2.Include = function(f, env, mode) return V.Include(f, env or inc, mode) end
    return P, V2
end

local STATE_CMDS = {}
for _, name in ipairs({ "FIRE_STATE", "MOVE_STATE", "REPEAT", "ONOFF", "CLOAK", "IDLEMODE", "TRAJECTORY", "AUTOREPAIRLEVEL", "TRAJECTORY",
                         "SELFD", "WAIT", "GROUPSELECT", "GROUPADD", "GROUPCLEAR" }) do
    if CMD and CMD[name] then STATE_CMDS[CMD[name]] = true end
end

local armyMemo = {}
local function IsArmy(defID)
    local a = armyMemo[defID]
    if a == nil then
        local d = UnitDefs[defID]
        a = d ~= nil and (d.canMove or d.isMobile or (d.speed or 0) > 0) and not d.isBuilder and not d.isFactory and true or false
        armyMemo[defID] = a
    end
    return a
end

-- the unit controller: CommandNotify takes the person's army units, UnitDestroyed forgets them (ids are reused), /botunits gives them back
function M.Install(widget, WG)
    local st = State(WG)
    local owned = st.owned
    local myTeam = Spring.GetMyTeamID()
    local oldCN = widget.CommandNotify
    widget.CommandNotify = function(self, cmdID, cmdParams, cmdOpts, ...)
        if cmdID and cmdID >= 0 and not STATE_CMDS[cmdID] then
            local n = 0
            for _, uid in ipairs(Spring.GetSelectedUnits() or {}) do
                local defID = Spring.GetUnitDefID(uid)
                if defID and not owned[uid] and Spring.GetUnitTeam(uid) == myTeam and IsArmy(defID) then
                    owned[uid] = Spring.GetGameFrame(); st.n = st.n + 1; n = n + 1
                end
            end
            if n > 0 then Spring.Echo(string.format("[HT] %d unit(s) taken over by the player (%d in all)", n, st.n)) end
        end
        if oldCN then return oldCN(self, cmdID, cmdParams, cmdOpts, ...) end
        return false
    end
    local oldUD = widget.UnitDestroyed
    widget.UnitDestroyed = function(self, uid, ...)
        if owned[uid] then owned[uid] = nil; st.n = st.n - 1 end
        if oldUD then return oldUD(self, uid, ...) end
    end
    local oldUG = widget.UnitGiven
    widget.UnitGiven = function(self, uid, ...)
        if owned[uid] then owned[uid] = nil; st.n = st.n - 1 end
        if oldUG then return oldUG(self, uid, ...) end
    end
    local oldTC = widget.TextCommand
    widget.TextCommand = function(self, command, ...)
        if command == "botunits" then
            local n = 0
            for _, uid in ipairs(Spring.GetSelectedUnits() or {}) do
                if owned[uid] then owned[uid] = nil; st.n = st.n - 1; n = n + 1 end
            end
            Spring.Echo(string.format("[HT] %d unit(s) given back to the bot (%d still the player's)", n, st.n))
            return true
        end
        if oldTC then return oldTC(self, command, ...) end
        return false
    end
end

return M
