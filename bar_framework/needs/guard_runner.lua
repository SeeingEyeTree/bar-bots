-- bar_framework/needs/guard_runner.lua  (macro_runtime GUARDS; nil = off)
-- 2026-11-30, user: "Does CORE_v5 have anchor code?  I think needs has it where spine labs make pounders when enemy units are moving to attack them,
-- add that to CORE_v5".  CORE_NEEDS runs needs/guard.lua inside the whole needs system (needs.lua as strategy's pick source).  This runs ONLY the
-- guard part next to the stances: each second it calls guard.Step with a small needs table of its own, turns each guard need into a lab-orders
-- request ("need:guard:<id>", tier "urgent", only from the threatened block's labs), and publishes the WG.Needs functions the unit side
-- (defence/anchor.lua, unit_runtime ANCHORS) reads: Guard / Guards / GuardFor.  The eco and air guards stay off unless asked (cfg ECO / AIR).
-- cfg = { ECO = false, AIR = false, [any needs/guard.lua CFG key] }
local GU  = VFS.Include("LuaUI/Widgets/bar_framework/needs/guard.lua")
local CAT = VFS.Include("LuaUI/Widgets/bar_framework/needs/categories.lua")

local M = {}
local WG = WG   -- the widget's WG, passed in by Init: a module's bare WG is nil in a real game (2026-12-25)
local needs, order = {}, {}
local opts = { ECO = false, AIR = false }
local logF = -1e9

-- the needs table guard.Step writes to (needs.lua's Set / Drop / List)
local N = {}
function N.Set(key, n)
    if n.kind == "air" and not opts.AIR then return end
    if not needs[key] then order[#order + 1] = key end
    needs[key] = n
end
function N.Drop(key)
    if not needs[key] then return end
    needs[key] = nil
    for i, k in ipairs(order) do if k == key then table.remove(order, i); break end end
    local LO = WG and WG.LabOrders
    if LO then LO.Drop("need:" .. key) end
end
function N.List() return needs end

function M.Init(cfg, WGw)
    WG = WGw or WG
    needs, order = {}, {}
    for k, v in pairs(cfg or {}) do
        if k == "ECO" or k == "AIR" then opts[k] = v else GU.CFG[k] = v end
    end
    GU.CFG.ECO = opts.ECO and true or false
    if WG and not WG.Needs then
        WG.Needs = { Guard = GU.Guard, Guards = GU.Guards, GuardFor = GU.GuardFor }
    end
    Spring.Echo(string.format("[GUARD] guard runner on: anchors from threatened spine labs (eco %s, air %s)", tostring(opts.ECO), tostring(opts.AIR)))
end

-- frame: every 30; SS = slot_spine (STRAT.slotSpine)
function M.Tick(frame, SS)
    if not SS then return end
    local mb = WG and WG.MetalBot
    local ok, err = pcall(GU.Step, frame, N, SS, CAT, mb)
    if not ok then
        if frame - logF > 900 then logF = frame; Spring.Echo("[GUARD] guard step failed: " .. tostring(err)) end
        return
    end
    local LO = WG and WG.LabOrders
    if not LO then return end
    local anchors = (mb and mb.anchors) or {}
    local rows = {}
    for _, key in ipairs(order) do
        local n = needs[key]
        if n and n.picks then
            local have = tonumber(n.have) or 0
            if n.kind == "guard" then have = math.max(have, anchors[key] or 0) end
            local short = (n.want or 0) - have
            if short > 0 then
                LO.Request("need:" .. key, { picks = n.picks, n = short, tier = n.tier or "urgent", where = n.labFilter, budget = false, require = n.require })
            else
                LO.Drop("need:" .. key)
            end
            rows[#rows + 1] = string.format("%s want %d have %d (%s)", key, n.want or 0, have, table.concat(n.picks, "/"))
        end
    end
    if #rows > 0 and frame - logF >= 900 then
        logF = frame
        Spring.Echo(string.format("[GUARD] %d:%02d %s", math.floor(frame / 1800), math.floor(frame / 30) % 60, table.concat(rows, "; ")))
    end
end

return M
