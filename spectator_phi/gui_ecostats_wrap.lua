-- MetalBot: the GAME's Ecostats, loaded from the game archive, with one change: it stays hidden while the phi
-- Spectator HUD (spectator_phi/gui_spectator_hud.lua) is up, as the stock HUD makes it.
--
-- Why: the stock HUD hides Ecostats with the real widgetHandler, which BAR does not give user widgets (and the
-- /luaui disablewidget command is refused for them). Same widget name, so BAR uses this IN PLACE of the game's copy.
-- The game's source is patched as text at load; if a BAR update changes the patched lines, the game's code runs
-- unchanged (Ecostats then shows again under the HUD) and infolog says "[PHI] Ecostats wrapper: patch ... not found".

local widget = widget ---@type Widget

local SRC_PATH = "LuaUI/Widgets/gui_ecostats.lua"
local src = VFS.LoadFile(SRC_PATH, VFS.ZIP)

local PATCHES = {
	-- the hidden test, as an env global so the game file's local count does not change
	{ "local widget = widget ---@type Widget\n",
	  "local widget = widget ---@type Widget\n"
	  .. "function phiEcoHidden() return WG.spectator_hud ~= nil and WG.spectator_hud.phiHidesEcostats == true end\n" },
	{ "function widget:DrawScreen()\n",
	  "function widget:DrawScreen()\n\tif phiEcoHidden() then return end\n" },
	{ "function widget:MousePress(x, y, button)\n",
	  "function widget:MousePress(x, y, button)\n\tif phiEcoHidden() then return false end\n" },
	{ "WG.guishader.InsertDlist(guishaderRectsDlists[id], id)",
	  "if not phiEcoHidden() then WG.guishader.InsertDlist(guishaderRectsDlists[id], id) end" },
	-- going hidden: drop the background blur; coming back: rebuild the panel (which re-adds the blur)
	{ "function widget:Update(dt)\n",
	  "function widget:Update(dt)\n"
	  .. "\tlocal phiH = phiEcoHidden()\n"
	  .. "\tif phiH ~= (phiEcoWasHidden or false) then\n"
	  .. "\t\tphiEcoWasHidden = phiH\n"
	  .. "\t\tif phiH then removeGuiShaderRects() else refreshTeamCompositionList = true end\n"
	  .. "\tend\n" },
}

local function plainReplace(s, old, new)
	local a, b = string.find(s, old, 1, true)
	if not a or string.find(s, old, b + 1, true) then
		return nil
	end
	return string.sub(s, 1, a - 1) .. new .. string.sub(s, b + 1)
end

if not src then
	error("Ecostats wrapper: cannot read the game's " .. SRC_PATH)
end

local patched = src
for _, p in ipairs(PATCHES) do
	patched = patched and plainReplace(patched, p[1], p[2])
	if not patched then
		Spring.Echo("[PHI] Ecostats wrapper: patch '" .. p[1]:gsub("\n", "") .. "' not found; running the game's Ecostats unchanged")
		break
	end
end

local chunk, err = loadstring(patched or src, "gui_ecostats.lua (game, phi wrapper)")
if not chunk then
	error("Ecostats wrapper: " .. tostring(err))
end
chunk()
