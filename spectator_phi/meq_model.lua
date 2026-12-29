-- spectator_phi/meq_model.lua -- how much energy one metal is worth, for two kinds of economy (the HUD's "MqP" row).
--
-- Same model as bar_framework/unit_value.lua and meq.py: price an income by what it takes to BUILD the things that make it
-- (metal, energy, build time), solve the three prices together (A p = lambda p, p = price of 1 m/s, 1 e/s, 1 build power),
-- then 1 metal = p_metal / p_energy energy.
--   fmp   Full Metal Plate, T1: metal from mexes (2.37 m/s each), energy from wind (25 e/s), build power from nanos.  ~13.6 E.
--   afus  late game, metal made from energy: energy from Advanced Fusion, metal from Advanced Energy Converters
--         (600 e/s -> 10.3 m/s), build power from nanos.  Each m/s also needs the AFUS share that feeds its converter.  ~77 E.
-- Unit stats come from UnitDefs (so tweaks count); the fallbacks are BAR's 2026 values.

local M = {}

M.ORDER = { "fmp", "afus" }
M.LABEL = { fmp = "Full Metal Plate eco", afus = "AFUS eco" }

local FALLBACK = {   -- metal, energy, build time
    cormex = { 50, 500, 1870 }, corwin = { 43, 175, 1680 }, cornanotc = { 230, 3200, 5300 },
    corafus = { 9700, 48000, 330000 }, cormmkr = { 370, 21000, 31300 },
}
local MEX_RATE, WIND_RATE, NANO_BP, AFUS_E = 2.37, 25, 200, 3000
local CONV_CAP, CONV_EFF = 600, 0.01724

local function cost(name)
    local d = UnitDefNames and UnitDefNames[name]
    if d then return { d.metalCost, d.energyCost, d.buildTime } end
    return FALLBACK[name]
end

local function scaled(v, k) return { v[1] * k, v[2] * k, v[3] * k } end

-- rows: what 1 m/s, 1 e/s and 1 build power take to build, each as { metal, energy, build time }
local function rows(eco)
    local nano = scaled(cost("cornanotc"), 1 / NANO_BP)
    if eco == "afus" then
        local d = UnitDefNames and UnitDefNames.cormmkr
        local cp = d and d.customParams or {}
        local cap, eff = tonumber(cp.energyconv_capacity) or CONV_CAP, tonumber(cp.energyconv_efficiency) or CONV_EFF
        local d2 = UnitDefNames and UnitDefNames.corafus
        local energy = scaled(cost("corafus"), 1 / (d2 and d2.energyMake or AFUS_E))
        local perM = 1 / (cap * eff)                  -- converters per 1 m/s
        local metal = scaled(cost("cormmkr"), perM)
        local ePerM = cap * perM                      -- e/s of AFUS behind each m/s
        for i = 1, 3 do metal[i] = metal[i] + ePerM * energy[i] end
        return { metal, energy, nano }
    end
    return { scaled(cost("cormex"), 1 / MEX_RATE), scaled(cost("corwin"), 1 / WIND_RATE), nano }
end

local cache = {}
function M.EnergyPerMetal(eco)
    if not cache[eco] then
        local A = rows(eco)
        local p = { 1, 1, 1 }
        for _ = 1, 400 do
            local q = {}
            for i = 1, 3 do q[i] = A[i][1] * p[1] + A[i][2] * p[2] + A[i][3] * p[3] end
            for i = 1, 3 do p[i] = q[i] / q[1] end
        end
        cache[eco] = p[1] / p[2]
    end
    return cache[eco]
end

return M
