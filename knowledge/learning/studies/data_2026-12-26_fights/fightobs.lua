-- [PK] f team uid name x z cost attackerTeam attackerName (a finished mover died); [PU] f team uid:name:x:z;... every 3 s, all movers; [PB] f +/- team uid name x z cost; [PW] f cellx:cellz:metal;... every 15 s (wreck metal per 400 x 400)
function widget:GetInfo() return { name = "fightobs", layer = 0, enabled = true } end
local K, B = {}, {}
local function E(s) Spring.Echo(s) end
function widget:Initialize() for id, d in pairs(UnitDefs) do K[id] = { n = d.name, m = d.metalCost or 0, b = (d.speed or 0) == 0 } end end
local function New(u, d, t) if t <= 1 and K[d] and K[d].b and not B[u] then local x, _, z = Spring.GetUnitPosition(u); if x then B[u] = true; E(string.format("[PB] %d + %d %d %s %.0f %.0f %.0f", Spring.GetGameFrame(), t, u, K[d].n, x, z, K[d].m)) end end end
function widget:UnitCreated(u, d, t) New(u, d, t) end
function widget:UnitDestroyed(u, d, t, au, ad, at)
	local k = K[d]
	if t <= 1 and k and not k.b then
		local x, _, z = Spring.GetUnitPosition(u); local _, _, _, _, bp = Spring.GetUnitHealth(u)
		if x and (bp or 1) >= 1 then E(string.format("[PK] %d %d %d %s %.0f %.0f %.0f %s %s", Spring.GetGameFrame(), t, u, k.n, x, z, k.m, tostring(at), ad and K[ad] and K[ad].n or "-")) end
	end
	if B[u] then B[u] = nil; E(string.format("[PB] %d - %d %d %s 0 0 0", Spring.GetGameFrame(), t, u, K[d].n)) end
end
function widget:GameFrame(f)
	if f % 90 ~= 0 then return end
	for t = 0, 1 do
		local o = {}
		for _, u in ipairs(Spring.GetTeamUnits(t)) do
			local d = Spring.GetUnitDefID(u); local k = K[d or -1]
			if k then if k.b then New(u, d, t) else local x, _, z = Spring.GetUnitPosition(u); if x and not Spring.GetUnitIsBeingBuilt(u) then o[#o + 1] = u .. ":" .. k.n .. ":" .. math.floor(x) .. ":" .. math.floor(z) end end end
		end
		for i = 1, #o, 50 do E("[PU] " .. f .. " " .. t .. " " .. table.concat(o, ";", i, math.min(#o, i + 49))) end
	end
	if f % 450 == 0 then
		local c, o = {}, {}
		for _, id in ipairs(Spring.GetAllFeatures()) do
			local m = Spring.GetFeatureResources(id)
			if m and m > 5 then local x, _, z = Spring.GetFeaturePosition(id); if x then local k = math.floor(x / 400) .. ":" .. math.floor(z / 400); c[k] = (c[k] or 0) + m end end
		end
		for k, m in pairs(c) do if m >= 40 then o[#o + 1] = k .. ":" .. math.floor(m) end end
		for i = 1, #o, 60 do E("[PW] " .. f .. " " .. table.concat(o, ";", i, math.min(#o, i + 59))) end
	end
end
