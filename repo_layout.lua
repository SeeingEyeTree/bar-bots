-- repo_layout.lua (2026-12-09): where a deployed widget path lives in this repo, for the Lua side (eco_sim's VFS, the test stub).
-- A game sees LuaUI/Widgets/<deployed>/...; in the repo the bot-specific folders sit under bots/<family>/.  Same table as DEPLOY_MAP in
-- repo_layout.py (tests/test_repo_layout.py checks the two agree).
local M = {}

M.DEPLOY_MAP = {
    stances    = "bots/fmp/stances",
    machines   = "bots/fmp/machines",
    tools      = "bots/fmp/tools",
    blueprints = "bots/fmp/blueprints",
    frozen     = "bots/fmp/frozen",
}

-- "LuaUI/Widgets/stances/x.lua" (or "stances/x.lua") -> "bots/fmp/stances/x.lua"; anything else stays as it is, without the prefix.
function M.Rel(path)
    local rel = path:gsub("^LuaUI/Widgets/", ""):gsub("^luaui/widgets/", "")
    local head, tail = rel:match("^([^/]+)(.*)$")
    local to = head and M.DEPLOY_MAP[head]
    if to then rel = to .. tail end
    return rel
end

return M
