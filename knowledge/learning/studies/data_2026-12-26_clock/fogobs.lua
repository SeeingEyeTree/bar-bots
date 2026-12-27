-- fogobs.lua -- what ONE side can see, for the clock study (#304).  Load it fogged: replay_logs.py --fogged <this file> (one copy per --log-teams side, through the shim).
-- [CS] f uid:name:x:z:flies:stunned;...   every second, enemy movers in sight or on radar (name "?" = a radar dot of no known type)
-- [CB] f + uid name x z / f - uid 0 0 0   an enemy building seen for the first time / its spot is in sight and empty
-- [CD] f uid                      an enemy unit seen to die
-- [CL] f <los> <radar>            every 3 s, 256-elmo cells row by row (z, then x), 4 cells per hex digit
function widget:GetInfo() return { name = "fogobs", layer = 0, enabled = true } end
local K, B, ally = {}, {}, 0
local CELL, nx, nz = 256, 0, 0
local E, floor = Spring.Echo, math.floor
function widget:Initialize()
	for id, d in pairs(UnitDefs) do K[id] = { n = d.name, b = (d.speed or 0) == 0 } end
	ally = Spring.GetMyAllyTeamID()
	nx, nz = floor(Game.mapSizeX / CELL), floor(Game.mapSizeZ / CELL)
	E(string.format("[CM] %d %d %d %d", CELL, nx, nz, ally))
end
function widget:UnitDestroyed(u) if Spring.GetUnitAllyTeam(u) ~= ally then E("[CD] " .. Spring.GetGameFrame() .. " " .. u); B[u] = nil end end
local function Bits(fn)
	local o, h, k = {}, 0, 0
	for j = 0, nz - 1 do for i = 0, nx - 1 do
		local x, z = (i + .5) * CELL, (j + .5) * CELL
		h = h * 2 + (fn(x, Spring.GetGroundHeight(x, z) or 0, z, ally) and 1 or 0); k = k + 1
		if k % 4 == 0 then o[#o + 1] = string.format("%x", h); h = 0 end
	end end
	return table.concat(o)
end
function widget:GameFrame(f)
	if f % 30 ~= 0 then return end
	local o, now = {}, {}
	for _, u in ipairs(Spring.GetAllUnits()) do
		if Spring.GetUnitAllyTeam(u) ~= ally then
			local x, y, z = Spring.GetUnitPosition(u); local k = K[Spring.GetUnitDefID(u) or -1]
			if x then
				now[u] = true
				if k and k.b then if not B[u] then B[u] = { x, y, z }; E(string.format("[CB] %d + %d %s %.0f %.0f", f, u, k.n, x, z)) end
				elseif not B[u] then o[#o + 1] = string.format("%d:%s:%.0f:%.0f:%d:%d", u, k and k.n or "?", x, z, y > (Spring.GetGroundHeight(x, z) or 0) + 60 and 1 or 0, Spring.GetUnitIsStunned(u) and 1 or 0) end
			end
		end
	end
	for i = 1, math.max(1, #o), 40 do E("[CS] " .. f .. " " .. table.concat(o, ";", i, math.min(#o, i + 39))) end
	for u, p in pairs(B) do if not now[u] and Spring.IsPosInLos(p[1], p[2], p[3], ally) then B[u] = nil; E(string.format("[CB] %d - %d 0 0 0", f, u)) end end
	if f % 90 == 0 then E("[CL] " .. f .. " " .. Bits(Spring.IsPosInLos) .. " " .. Bits(Spring.IsPosInRadar)) end
end
