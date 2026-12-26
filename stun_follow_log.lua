-- stun_follow_log.lua -- who follows up on a stun (2026-12-25, question #276: ground units keep to the edge of their range from stunned enemies).
-- python replay_logs.py <demo.sdfz> --out <dir> --log-teams "" --extra stun_follow_log.lua
-- One row per stun of an armed ground unit when it ends: "[SF1] f victimTeam name secs died near inrange meanFrac":
-- near = most of the other side's armed ground units within 900 at once, inrange = the mean number with it in their range, meanFrac = mean distance / range of those in range.
function widget:GetInfo() return { name = "Stun Follow Log", desc = "ground follow-up on stunned units", author = "bar-bots", layer = 0, enabled = true } end
local info, open = {}, {}
function widget:Initialize()
	for id, d in pairs(UnitDefs) do
		local r = 0
		for _, w in ipairs(d.weapons or {}) do local wd = WeaponDefs[w.weaponDef]; if wd and not (wd.paralyzer) and wd.range > r then r = wd.range end end
		info[id] = { r = r, ok = r > 0 and not d.canFly and (d.speed or 0) > 0 and not (d.customParams and d.customParams.iscommander) }
	end
end
local function Close(u, f, died)
	local s = open[u]; open[u] = nil
	if s and s.n >= 2 then Spring.Echo(string.format("[SF1] %d %d %s %.1f %d %d %.2f %.2f", f, s.t, s.name, s.n / 3, died and 1 or 0, s.near, s.inr / s.n, s.k > 0 and s.frac / s.k or -1)) end
end
function widget:UnitDestroyed(u) if open[u] then Close(u, Spring.GetGameFrame(), true) end end
function widget:GameFrame(f)
	if f % 10 ~= 0 then return end
	for t = 0, 1 do
		for _, u in ipairs(Spring.GetTeamUnits(t)) do
			local d = Spring.GetUnitDefID(u)
			if d and info[d].ok and not Spring.GetUnitIsBeingBuilt(u) then
				if Spring.GetUnitIsStunned(u) then
					local s = open[u]
					if not s then s = { t = t, name = UnitDefs[d].name, n = 0, near = 0, inr = 0, frac = 0, k = 0 }; open[u] = s end
					local x, _, z = Spring.GetUnitPosition(u)
					local near = 0
					for _, o in ipairs(Spring.GetUnitsInCylinder(x, z, 900, 1 - t)) do
						local i = info[Spring.GetUnitDefID(o) or -1]
						if i and i.ok and not Spring.GetUnitIsStunned(o) then
							near = near + 1
							local ox, _, oz = Spring.GetUnitPosition(o)
							local q = math.sqrt((ox - x) ^ 2 + (oz - z) ^ 2) / i.r
							if q <= 1.02 then s.inr, s.frac, s.k = s.inr + 1, s.frac + q, s.k + 1 end
						end
					end
					s.n = s.n + 1
					if near > s.near then s.near = near end
				elseif open[u] then Close(u, f, false) end
			end
		end
	end
end
