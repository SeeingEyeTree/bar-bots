-- expand_log.lua -- how fast each side expands and what a dead constructor costs it (2026-12-25, question #280).
-- python replay_logs.py <demo.sdfz> --out <dir> --log-teams "" --extra expand_log.lua [--end <frame>]
-- "[XE] f team mex wind nano lab cons metalIncome armyMade ecoMade" every 10 s (made = metal of finished units so far);
-- "[XS] f team con name x z" a building started; "[XF] f team name x z cost" finished; "[XD] f team name x z killer lastStartF" a constructor lost to the enemy.
function widget:GetInfo() return { name = "Expand Log", desc = "expansion and constructor losses", author = "bar-bots", layer = 0, enabled = true } end
local K, army, eco, last = {}, { [0] = 0, 0 }, { [0] = 0, 0 }, {}
function widget:Initialize()
	for id, d in pairs(UnitDefs) do
		local b = (d.speed or 0) == 0
		K[id] = { n = d.name, m = d.metalCost or 0, b = b, con = not b and d.isBuilder and #(d.buildOptions or {}) > 0 and not (d.customParams and d.customParams.iscommander),
			mex = b and (d.extractsMetal or 0) > 0, wind = b and (d.windGenerator or 0) > 0, lab = d.isFactory, nano = b and d.isBuilder and not d.isFactory }
	end
end
local function P(u) local x, _, z = Spring.GetUnitPosition(u); return x or -1, z or -1 end
function widget:UnitCreated(u, d, t, b)
	if t <= 1 and K[d].b and b then last[b] = Spring.GetGameFrame(); local x, z = P(u); Spring.Echo(string.format("[XS] %d %d %d %s %d %d", last[b], t, b, K[d].n, x, z)) end
end
function widget:UnitFinished(u, d, t)
	if t > 1 then return end
	local k = K[d]
	if k.b or k.con then eco[t] = eco[t] + k.m else army[t] = army[t] + k.m end
	local x, z = P(u); Spring.Echo(string.format("[XF] %d %d %s %d %d %d", Spring.GetGameFrame(), t, k.n, x, z, k.m))
end
function widget:UnitDestroyed(u, d, t, a, ad, at)
	if t <= 1 and K[d].con and at ~= t then local x, z = P(u); Spring.Echo(string.format("[XD] %d %d %d %s %d %d %s %d", Spring.GetGameFrame(), t, u, K[d].n, x, z, ad and K[ad].n or "-", last[u] or -1)) end
end
function widget:GameFrame(f)
	if f % 300 ~= 0 then return end
	for t = 0, 1 do
		local c = { mex = 0, wind = 0, nano = 0, lab = 0, con = 0 }
		for _, u in ipairs(Spring.GetTeamUnits(t)) do
			if not Spring.GetUnitIsBeingBuilt(u) then local k = K[Spring.GetUnitDefID(u)]; for n in pairs(c) do if k[n] then c[n] = c[n] + 1 end end end
		end
		local _, _, _, inc = Spring.GetTeamResources(t, "metal")
		Spring.Echo(string.format("[XE] %d %d %d %d %d %d %d %.0f %.0f %.0f", f, t, c.mex, c.wind, c.nano, c.lab, c.con, inc or 0, army[t], eco[t]))
	end
end
