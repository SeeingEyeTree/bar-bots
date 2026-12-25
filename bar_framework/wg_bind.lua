-- bar_framework/wg_bind.lua  (2026-12-24)
-- Gives every included module of this widget the widget's own WG.  VFS.Include runs a module in LuaUI's shared table, not in the widget's: whether a bare
-- `WG` is there depends on how the game is started (tests/check_war_state.py).  Called first in each runtime's Install, before any other module loads.
--   VFS.Include("LuaUI/Widgets/bar_framework/wg_bind.lua")(WG, "unit_runtime")
return function(w, who)
    if not w then return end
    local had = WG
    WG = w                                       -- (the included modules' common table: every module loaded after this sees it)
    Spring.Echo(string.format("[WAR] %s: modules' WG was %s", who or "?", had == nil and "MISSING" or had == w and "the widget's" or "another one"))
end
