-- bar_framework/forward_guard.lua
-- FORWARD_GUARD (user 2026-12-24: "it would be good to make two pounders then the 3 cons.  The two pounders can protect the cons as they go forward and help get started.  Have the pounders walk forward
-- before the cons since they are slower the cons can catch up while the pounders make space"; questions #253)
--   The macro's forward crew (line_transition/forward_crew.lua ESCORT) orders them before its cons from the same lab and says where the crew is (mb.fwdCrew); this moves them:
--   WALK   straight to where the post will be, from the moment they are out; nobody waits for anybody, but they are never more than LEAD ahead of cons that have stopped.
--   POST   AHEAD in front of the front row of guns, SIDE apart.
--   BACK   what is near them is worth more than BACK_K x ours there, or the crew goes back: back toward the crew, between it and the enemy.
--   No crew and no post any more: they join the army.
-- Posts "fwdguard" on the shared state.  Off unless the bot sets FORWARD_GUARD (unit_runtime) and FORWARD_CREW.ESCORT (macro).  [FWDG] rows.
local WAR = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
local M = {}
M.CFG = { AHEAD = 150, SIDE = 90, LEAD = 1000, BACK_K = 1.5, BACK_MIN = 700, STEP_BACK = 500 }
local C, D
local units, n = {}, 0
local G = {}
local function Log(f, fmt, ...) Spring.Echo(string.format("[FWDG] %d:%02d ", math.floor(f / 1800), math.floor(f / 30) % 60) .. string.format(fmt, ...)) end
local function Mb() return D.WG and D.WG.MetalBot end

function M.Init(o)
    D, C, units, n, G = o, {}, {}, 0, {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CFG] forward_guard: option '" .. tostring(k) .. "' is not an option (typo?)") end
        C[k] = v
    end
end
function M.Take(uid, defID)
    local mb = C and Mb()
    if not (mb and mb.fwdGuards and mb.fwdGuards[uid]) then return false end
    mb.fwdGuards[uid] = nil
    units[uid], n = (UnitDefs[defID] or {}).metalCost or 0, n + 1
    Log(Spring.GetGameFrame(), "%s %d goes ahead of the cons (%d)", (UnitDefs[defID] or {}).name or "?", uid, n)
    return true
end
function M.Lost(uid)
    if not units[uid] then return end
    units[uid], n = nil, n - 1
    Log(Spring.GetGameFrame(), "one is dead, %d left", n)
end

function M.Step(frame)
    if not C or n == 0 or frame % 15 ~= 0 then return end
    local mb = Mb()
    local q = mb and mb.fwdCrew
    if not q or frame - q.f > 300 then
        for uid in pairs(units) do D.ARMY.Release(uid) end
        Log(frame, "no crew any more: %d join the army", n)
        units, n = {}, 0
        return
    end
    local ids, x, z, v = {}, 0, 0, 0
    for uid, c in pairs(units) do local a, _, b = Spring.GetUnitPosition(uid); if a then ids[#ids + 1] = uid; x, z, v = x + a, z + b, v + c end end
    if #ids == 0 then return end
    table.sort(ids)
    x, z = x / #ids, z / #ids
    local W = WAR.Get(D.WG)
    local ax, az = q.ax, q.az
    local gx, gz, why
    if q.flee and q.x then gx, gz, why = q.x + ax * 150, q.z + az * 150, "back with the crew"
    elseif q.px then gx, gz, why = q.px + ax * (q.front + C.AHEAD), q.pz + az * (q.front + C.AHEAD), "post"
    else
        gx, gz, why = q.sx + ax * C.AHEAD, q.sz + az * C.AHEAD, "walk"
        if q.x and (x - q.x) * ax + (z - q.z) * az > C.LEAD then gx, gz, why = x, z, "ahead enough" end
    end
    local _, mo = W.Foe(frame, x, z, 900, 5)
    local own = (W.StaticCover(x, z)) + W.Near(x, z, 900).ground
    if W.On() and mo > math.max(C.BACK_MIN, C.BACK_K * own) then
        gx, gz, why = x - ax * C.STEP_BACK, z - az * C.STEP_BACK, "back"
    end
    if why ~= G.why then G.why = why; Log(frame, "%s: to (%.0f, %.0f) from (%.0f, %.0f), %.0f of theirs near, ours %.0f", why, gx, gz, x, z, mo, own) end
    for i, uid in ipairs(ids) do
        local side = (i - (#ids + 1) / 2) * 2 * C.SIDE
        D.ARMY.Claim(why == "back" and 1 or 3, uid, { role = "FWDGUARD", cmd = CMD.MOVE or 10, x = gx - az * side, z = gz + ax * side, eps = 60 }, frame)
    end
    local set = {}
    for _, uid in ipairs(ids) do set[uid] = true end
    W.Post("fwdguard", { owner = "forward_guard", domain = "ground", phase = why == "back" and "back" or why == "post" and "hold" or "go", x = x, z = z, tx = gx, tz = gz, value = v, speed = 40, units = set }, frame)
end

return M
