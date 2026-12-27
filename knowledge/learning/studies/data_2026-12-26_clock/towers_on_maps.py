"""What the ground maps' own code makes of the static defences (#356): strength, metal, AA, range, and how many Brutes each map says they are worth.  python towers_on_maps.py   (2 s, no engine, no games: paper)"""
import os
import lupa.luajit21 as LU
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), *[".."] * 4))
L = LU.LuaRuntime(unpack_returned_tuples=True)
print(L.execute(r'''
Spring = setmetatable({}, { __index = function() return function() end end }); WG = {}; VFS = { Include = function(p) return dofile((p:gsub("^LuaUI/Widgets/", ""))) end, FileExists = function() return false end }
local D = dofile("ecosim/unitdefs.lua"); UnitDefs, WeaponDefs, UnitDefNames = {}, D.weapons, {}
for _, d in pairs(D.units) do UnitDefs[d.id] = d; UnitDefNames[d.name] = d end
local B = "bar_framework/"
local GM = dofile(B .. "ground_math.lua")
local GP = dofile(B .. "ground_picture.lua").New{ GM = GM, UQ = dofile(B .. "unit_query.lua"), STRENGTH = dofile(B .. "unit_strength.lua"), VW = dofile(B .. "value_weights.lua") }
local UQ = dofile(B .. "unit_query.lua")
local G = GM.Grid(12288, 12288)
local function K(n) return GP.Kind(UnitDefNames[n].id) end
local br = K("corraid"); local out = {}
local function P(...) out[#out + 1] = string.format(...) end
P("Brute: strength %.0f, metal %.0f", br.w, br.m)
P("%-12s %6s %6s %6s %6s %5s %5s | Brutes: by metal (Control), by strength (Raid) | in Control's list, in AA list, builds table", "", "metal", "health", "reach", "strgth", "AA", "Fury")
local STR = dofile(B .. "unit_strength.lua")
for _, n in ipairs{ "corllt", "corhllt", "corhlt", "corvipe", "cordoom", "corscreamer", "corrl", "corerad", "corflak", "armllt", "armbeamer", "armhlt", "armpb", "armanni", "armmercury", "armcir", "armflak" } do
    local d = UnitDefNames[n]
    if d then
        local k = K(n)
        P("%-12s %6.0f %6.0f %6.0f %6.0f %5.1f %5.2f | %5.1f %5.1f | %s %s %s", n, k.m, k.hp, UQ.max_weapon_range(d.id), k.w, k.aa, k.fury, k.m / br.m, k.w / br.w, k.w > 0 and "tower" or "-", k.aa > 0 and "AA" or "-", STR[n] and "study" or "from its guns")
    else P("%-12s not in the unit data", n) end
end
-- the maps themselves: Brutes 700 from one tower, nothing else about; how many until Control says ours, and until Raid lets them in
local tw = { 6336, 6336 }
for _, n in ipairs{ "corhllt", "corvipe", "cordoom", "corscreamer" } do
    local k, d = K(n), UnitDefNames[n]
    local tws = k.w > 0 and { { tw[1], tw[2], k.w, k.m, UQ.max_weapon_range(d.id) } } or {}
    local cell = GM.CellOf(G, tw[1], tw[2]); local c1, c2
    for q = 1, 60 do
        local own = {}
        for i = 1, q do own[i] = { tw[1] - 2500, tw[2], br.w, br.m, br.v, true, i } end
        local pic = { mv = {}, tw = tws, nano = {}, inc = 0 }
        local C = GM.Control(G, pic, own, {}, function() end)
        if not c1 and C[cell].left > 0 and not C[cell].far then c1 = q end
        if not c2 then local _, g = GM.Raid(G, pic, { { units = own, rest = {} } }, function() end); if g[1].shut[cell] > 0 then c2 = q end end
        if c1 and c2 then break end
    end
    P("%-12s Control calls the ground ours with %s Brutes, Raid opens it for %s", d.name, tostring(c1), tostring(c2))
end
return table.concat(out, "\n")
'''))
