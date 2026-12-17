-- eco_sim patch: from FORCE_F the bomb summary says a big wave has ended, so machine t1_air goes ramp -> burst -> (3 min) t2air.
local FORCE_F = tonumber(os.getenv("FORCE_BURST_F") or "") or 13 * 60 * 30
local function Wrap(mb)
    if getmetatable(mb) then Spring.Echo("[PATCH] MetalBot has a metatable; not wrapped"); return mb end
    local real = rawget(mb, "bomb")
    rawset(mb, "bomb", nil)
    setmetatable(mb, {
        __index = function(t, k)
            if k ~= "bomb" then return nil end
            if Spring.GetGameFrame() < FORCE_F then return real end
            local c = {}
            for kk, vv in pairs(real or {}) do c[kk] = vv end
            c.bigWaves = math.max(c.bigWaves or 0, 1)
            c.waves = math.max(c.waves or 0, 1)
            return c
        end,
        __newindex = function(t, k, v) if k == "bomb" then real = v else rawset(t, k, v) end end,
    })
    Spring.Echo("[PATCH] force_burst from frame " .. FORCE_F)
    return mb
end
if rawget(WG, "MetalBot") then Wrap(WG.MetalBot)
else
    local mt = getmetatable(WG) or {}
    local old = mt.__newindex
    mt.__newindex = function(t, k, v)
        if k == "MetalBot" and type(v) == "table" then v = Wrap(v) end
        if old then old(t, k, v) else rawset(t, k, v) end
    end
    setmetatable(WG, mt)
end
