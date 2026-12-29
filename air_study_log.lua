-- air_study_log.lua -- both sides' aircraft in a recorded game (2026-12-25: how the user holds the air with fighters, question #272)
--   python replay_logs.py <demo.sdfz> --out <dir> --log-teams "" --extra air_study_log.lua
-- "[AIR] ..." rows:
--   FN f team uid name             finished (aircraft and AA)
--   P  f team name uid:x:z:hp:cmd:tdef ...   every aircraft that fights (fighters, bombers, gunships), every 30 frames; cmd = first order's id,
--                                  tdef = the unit it is ordered onto (name) or -
--   KL f team uid name x z ateam auid aname ax az    a unit died, and its killer (both sides, every unit)
function widget:GetInfo() return { name = "Air Study Log", desc = "aircraft of both sides", author = "bar-bots", layer = 0, enabled = true } end
local floor = math.floor
local air, aa = {}, {}
local function E(s) Spring.Echo("[AIR] " .. s) end
local function nm(d) return d and UnitDefs[d] and UnitDefs[d].name or "-" end
function widget:Initialize()
	for id, d in pairs(UnitDefs) do
		if d.weapons and #d.weapons > 0 then
			if d.canFly then air[id] = true end
			local n = d.weapons[1] and d.weapons[1].onlyTargets
			if n and n.vtol then aa[id] = true end
		end
	end
end
function widget:UnitFinished(u, d, t)
	if air[d] or aa[d] then E(string.format("FN %d %d %d %s", Spring.GetGameFrame(), t, u, nm(d))) end
end
function widget:UnitDestroyed(u, d, t, au, ad, at)
	local x, _, z = Spring.GetUnitPosition(u)
	local ax, _, az
	if au then ax, _, az = Spring.GetUnitPosition(au) end
	E(string.format("KL %d %d %d %s %d %d %s %s %s %d %d", Spring.GetGameFrame(), t, u, nm(d), floor(x or -1), floor(z or -1), tostring(at or "-"), tostring(au or "-"), nm(ad), floor(ax or -1), floor(az or -1)))
end
function widget:GameFrame(f)
	if f % 30 ~= 0 then return end
	for _, t in ipairs(Spring.GetTeamList()) do
		local by = {}
		for _, u in ipairs(Spring.GetTeamUnits(t)) do
			local d = Spring.GetUnitDefID(u)
			if air[d] then
				local x, _, z = Spring.GetUnitPosition(u)
				local hp, mhp, _, _, bp = Spring.GetUnitHealth(u)
				if x and (bp or 1) >= 1 then
					local q = Spring.GetUnitCommands(u, 1)
					local c = q and q[1]
					local td = "-"
					if c and c.params and #c.params == 1 and Spring.ValidUnitID(c.params[1]) then td = nm(Spring.GetUnitDefID(c.params[1])) end
					local n = nm(d)
					by[n] = by[n] or {}
					table.insert(by[n], string.format("%d:%d:%d:%.2f:%s:%s", u, floor(x), floor(z), (hp or 0) / (mhp or 1), c and c.id or 0, td))
				end
			end
		end
		for n, l in pairs(by) do
			for i = 1, #l, 12 do E(string.format("P %d %d %s %s", f, t, n, table.concat(l, " ", i, math.min(i + 11, #l)))) end
		end
	end
end
