-- Alt+= / Alt+- in a play_bot.py game (user 2026-12-25: "so I can speed through early game").  BAR's own "Game Speed" widget owns those keys but only
-- acts in single player, with cheats or in a replay, and a play_bot game has two players.  This one sits a layer below it, so it gets the key first,
-- and switches itself off in every game play_bot.py did not start (modoption metalbot_playbot, written by play_bot.py script()).
local widget = widget

function widget:GetInfo()
	return { name = "Play Bot Speed", desc = "Alt+= / Alt+- change the speed in play_bot.py games", author = "bar-bots", layer = -1000000, enabled = true }
end

local LEVELS = { 0.5, 0.75, 1, 1.5, 2, 3, 5, 7, 10, 15, 20 }   -- play_bot.py's MaxSpeed is 20

local wanted, askedAt            -- the engine answers a little later: quick presses step on from what was asked, not from the old speed

local function Step(dir)
	local now = Spring.GetTimer()
	local cur = (wanted and Spring.DiffTimers(now, askedAt) < 1) and wanted or Spring.GetGameSpeed()
	local to
	if dir > 0 then
		for i = 1, #LEVELS do if LEVELS[i] > cur + 0.01 then to = LEVELS[i] break end end
	else
		for i = #LEVELS, 1, -1 do if LEVELS[i] < cur - 0.01 then to = LEVELS[i] break end end
	end
	if to then
		wanted, askedAt = to, now
		Spring.SendCommands("setspeed " .. to)
		Spring.Echo(string.format("[SPEED] %g -> %g", cur, to))
	end
	return true
end

function widget:Initialize()
	if tostring((Spring.GetModOptions() or {}).metalbot_playbot or "") ~= "1" then
		widgetHandler:RemoveWidget()
		return
	end
	widgetHandler:AddAction("increasespeed", function() return Step(1) end, nil, "pR")
	widgetHandler:AddAction("decreasespeed", function() return Step(-1) end, nil, "pR")
end
