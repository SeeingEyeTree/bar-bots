-- eco_sim patch (2026-12-13, spine transition tests): drive the stance by time through WG.StanceRequest.  Needs --set macro.MANUAL_STANCES=true
-- (macro_runtime then takes its stance only from WG.StanceRequest).  FORCE_STANCES="name@minute,name@minute" (default "t3_late@14").
local spec = os.getenv("FORCE_STANCES") or "t3_late@14"
local plan = {}
for name, m in spec:gmatch("([%w_]+)@([%d%.]+)") do plan[#plan + 1] = { f = tonumber(m) * 1800, name = name } end
table.sort(plan, function(a, b) return a.f < b.f end)
local mt = getmetatable(WG) or {}
local oldIndex = mt.__index
mt.__index = function(t, k)
    if k == "StanceRequest" then
        local f, want = Spring.GetGameFrame(), nil
        for _, p in ipairs(plan) do if f >= p.f then want = p.name end end
        if want then return want end
    end
    if type(oldIndex) == "function" then return oldIndex(t, k) elseif type(oldIndex) == "table" then return oldIndex[k] end
    return nil
end
setmetatable(WG, mt)
Spring.Echo("[PATCH] force_stances " .. spec)
