-- ground_flow_log.lua -- both sides' armed ground units in a recorded game, and what allyteam 0 could see of allyteam 1's (2026-12-25, question #275: raids that go
-- round our army are seen and not met).  python replay_logs.py <demo.sdfz> --out <dir> --log-teams "" --extra ground_flow_log.lua [--end <frame>]
-- "[GF] f team uid:name:x:z:seen ..." every 60 frames; seen (enemy units only): 2 = in our sight, 1 = radar, 0 = neither.  "[GFK] f team name x z attackerName" for buildings lost.
function widget:GetInfo() return { name = "Ground Flow Log", desc = "armed ground units and what we saw", author = "bar-bots", layer = 0, enabled = true } end
local g = {}
function widget:Initialize()
	for id, d in pairs(UnitDefs) do g[id] = d.weapons and #d.weapons > 0 and not d.canFly and (d.speed or 0) > 0 and not (d.customParams and d.customParams.iscommander) end
end
function widget:UnitDestroyed(u, d, t, au, ad)
	if (UnitDefs[d].speed or 0) > 0 then return end
	local x, _, z = Spring.GetUnitPosition(u)
	Spring.Echo(string.format("[GFK] %d %d %s %d %d %s", Spring.GetGameFrame(), t, UnitDefs[d].name, x or -1, z or -1, ad and UnitDefs[ad].name or "-"))
end
function widget:GameFrame(f)
	if f % 60 ~= 0 then return end
	for t = 0, 1 do
		local l = {}
		for _, u in ipairs(Spring.GetTeamUnits(t)) do
			local d = Spring.GetUnitDefID(u)
			if g[d] and not Spring.GetUnitIsBeingBuilt(u) then
				local x, _, z = Spring.GetUnitPosition(u)
				local s = t == 1 and Spring.GetUnitLosState(u, 0) or nil
				l[#l + 1] = string.format("%d:%s:%d:%d:%d", u, UnitDefs[d].name, x, z, s and (s.los and 2 or s.radar and 1) or 0)
			end
		end
		for i = 1, #l, 20 do Spring.Echo(string.format("[GF] %d %d %s", f, t, table.concat(l, " ", i, math.min(i + 19, #l)))) end
	end
end
