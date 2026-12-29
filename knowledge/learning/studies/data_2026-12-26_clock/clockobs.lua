-- clockobs.lua -- map_clock.lua inside the engine, fogged (replay_logs.py --fogged): does it run on the live API, does it say what clock_run.py says from the recording, what does it cost
-- [MC] f uid:x:z:age;...  every 15 s, the ground army units it places unseen     [MCD] f places needSum carefulSum ours theirs     [MCT] f ms per step, ms per Doors(5, 60), units tracked
function widget:GetInfo() return { name = "clockobs", layer = 1, enabled = true } end
local P = "LuaUI/Widgets/bar_framework/"
local C, ms, n
function widget:Initialize()
	local UQ, AC, MC, MM, CS = VFS.Include(P .. "unit_query.lua"), VFS.Include(P .. "air_cover.lua"), VFS.Include(P .. "map_clock.lua"), VFS.Include(P .. "map_model.lua"), VFS.Include(P .. "combat_strength.lua")
	local t, a = Spring.GetMyTeamID(), Spring.GetMyAllyTeamID()
	MM.Init(t, a)
	C = MC.New{ UQ = UQ, AC = AC, MM = MM, Worth = function(d) return CS.WorthVs(d, "ground") end, teamID = t, allyID = a }
	ms, n = 0, 0
end
function widget:UnitDestroyed(u) if Spring.GetUnitAllyTeam(u) ~= Spring.GetMyAllyTeamID() then C.Dead(u) end end
function widget:GameFrame(f)
	if f % 30 ~= 0 then return end
	local t0 = Spring.GetTimer(); C.Step(f); ms, n = ms + Spring.DiffTimers(Spring.GetTimer(), t0, true), n + 1
	if f % 450 ~= 0 or f < 5400 then return end
	local o, all = {}, 0
	for u, t in pairs(C.tracks) do all = all + 1; if t.k and t.k.ground and not t.seen then o[#o + 1] = string.format("%d:%.0f:%.0f:%.0f", u, t.x, t.z, t.age) end end
	for i = 1, math.max(1, #o), 40 do Spring.Echo("[MC] " .. f .. " " .. table.concat(o, ";", i, math.min(#o, i + 39))) end
	t0 = Spring.GetTimer(); local d = C.Doors(5, 60); local md = Spring.DiffTimers(Spring.GetTimer(), t0, true)
	local a, b, x, z = 0, 0, 0, 0
	for _, q in ipairs(d) do a, b = a + q.need, b + q.careful; local m, e = C.At(q.x, q.z, 20); x, z = x + m, z + e end
	Spring.Echo(string.format("[MCD] %d %d %.1f %.1f %.0f %.0f", f, #d, a, b, x, z))
	Spring.Echo(string.format("[MCT] %d step %.2f ms, doors %.2f ms, %d tracked, %d groups", f, ms / n, md, all, #C.Groups()))
	ms, n = 0, 0
end
