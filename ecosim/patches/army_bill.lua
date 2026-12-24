-- ecosim/patches/army_bill.lua (2026-12-22): charge the economy for army it never builds, to price units (metal + energy; no lab or build power).
--   ARMY_BILL=... python eco_sim.py run --bot <bot> --patch ecosim/patches/army_bill.lua     the bill comes from the environment:
--   ARMY_BILL="share:<fraction>:<from s>:<to s>"  or  "lump:<metal>:<at s>:<over s>[;lump:...]"      ARMY_BILL_E = energy per metal (Gator 1100/120)
local W
for _, f in pairs(Spring) do
    if type(f) == "function" and not W then
        for i = 1, 60 do
            local n, v = debug.getupvalue(f, i)
            if not n then break end
            if n == "W" and type(v) == "table" and v.teams and v.Step then W = v break end
        end
    end
end
assert(W, "army_bill: no world")
local spec, EPM = os.getenv("ARMY_BILL") or "", tonumber(os.getenv("ARMY_BILL_E") or "") or 1100 / 120
local bills = {}
for part in spec:gmatch("[^;]+") do
    local k, a, b, c = part:match("^(%a+):([%d.]+):([%d.]+):([%d.]+)$")
    bills[#bills + 1] = { k = k, a = tonumber(a), b = tonumber(b), c = tonumber(c) }
end
local owedM, owedE, last = 0, 0, nil
BILL_PAID = 0
local step = W.Step
W.Step = function(n)
    step(n)
    local T, t = W.teams[W.myTeam], W.frame / 30
    local dt = n / 30
    for _, b in ipairs(bills) do
        local x = 0
        if b.k == "share" then
            if t >= b.b and t < b.c and last then x = b.a * math.max(0, (T.mProduced or 0) - last) end
        elseif t >= b.b and t < b.b + b.c then x = b.a * dt / b.c end
        owedM, owedE = owedM + x, owedE + x * EPM
    end
    last = T.mProduced
    local m, e = math.min(owedM, math.max(0, T.metal)), math.min(owedE, math.max(0, T.energy))
    T.metal, T.energy, owedM, owedE = T.metal - m, T.energy - e, owedM - m, owedE - e
    BILL_PAID = BILL_PAID + m
    if W.frame % 1800 == 0 then Spring.Echo(string.format("[BILL] paid %.0f owed m %.0f e %.0f", BILL_PAID, owedM, owedE)) end
end
