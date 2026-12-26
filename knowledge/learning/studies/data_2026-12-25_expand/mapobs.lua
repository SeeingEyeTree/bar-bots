-- [MO] f team name:x:z;... every 3 s for armed movers; [MK] f team name x z cost isBuilding killerName killerTeam
function widget:GetInfo() return { name = "mapobs", layer = 0, enabled = true } end
local K = {}
function widget:Initialize() for id, d in pairs(UnitDefs) do K[id] = { n = d.name, m = d.metalCost or 0, b = (d.speed or 0) == 0, a = (d.speed or 0) > 0 and #(d.weapons or {}) > 0 and not (d.customParams and d.customParams.iscommander) } end end
function widget:UnitDestroyed(u, d, t, a, ad, at)
	if t > 1 then return end
	local x, _, z = Spring.GetUnitPosition(u); local _, _, _, _, bp = Spring.GetUnitHealth(u)
	Spring.Echo(string.format("[MK] %d %d %s %.0f %.0f %.0f %d %s %s %.2f", Spring.GetGameFrame(), t, K[d].n, x or -1, z or -1, K[d].m, K[d].b and 1 or 0, ad and K[ad].n or "-", tostring(at), bp or 1))
end
function widget:GameFrame(f)
	if f % 90 ~= 0 then return end
	for t = 0, 1 do
		local o = {}
		for _, u in ipairs(Spring.GetTeamUnits(t)) do local k = K[Spring.GetUnitDefID(u) or -1]; if k and k.a then local x, _, z = Spring.GetUnitPosition(u); if x then o[#o + 1] = k.n .. ":" .. math.floor(x) .. ":" .. math.floor(z) end end end
		for i = 1, #o, 60 do Spring.Echo("[MO] " .. f .. " " .. t .. " " .. table.concat(o, ";", i, math.min(#o, i + 59))) end
	end
end
