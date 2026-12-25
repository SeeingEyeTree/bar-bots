-- Phi Probe: headless twin of the phi Spectator HUD -- writes the same [PHI] rows (every 30 game-seconds) with no drawing.
-- For scoring replays without watching them:
--   python replay_logs.py <demo.sdfz> --log-teams "" --extra spectator_phi/phi_probe.lua --out <dir>
--   python spectator_phi/phi_log.py <dir>/infolog.txt
-- Needs spectator_phi/phi_model.lua under LuaUI/Widgets (spectator_phi/install.ps1 puts it there).

function widget:GetInfo()
    return { name = "Phi Probe", desc = "[PHI] rows (bot_score.py phi per allyteam) for every team; full view only",
             author = "MetalBot", layer = 0, enabled = true }
end

local PhiModel = VFS.Include("LuaUI/Widgets/spectator_phi/phi_model.lua")
local EVERY = 900
local gaiaAlly = select(6, Spring.GetTeamInfo(Spring.GetGaiaTeamID(), false))

-- lab deaths, with the phi row just before them (what the lab was worth to phi)
local last, lastLab = nil, nil

-- the result: winning allyteams, and the last phi row
function widget:GameOver(winners)
    Spring.Echo(string.format("[PHIEND] f=%d winners=%s", Spring.GetGameFrame(), table.concat(winners or {}, ",")))
    if last then Spring.Echo("[PHIEND] last " .. last) end
end

function widget:UnitDestroyed(uid, defID, team)
    local d = UnitDefs[defID]
    if d and d.isFactory and not Spring.GetUnitIsBeingBuilt(uid) then
        Spring.Echo(string.format("[PHILAB] f=%d team=%d lab=%s", Spring.GetGameFrame(), team, d.name))
        if last then Spring.Echo("[PHILAB] before " .. last) end
        lastLab = Spring.GetGameFrame()
    end
end

function widget:GameFrame(f)
    if lastLab and f == lastLab + 31 then           -- the first full phi sample after the loss
        lastLab = nil
        local allies = {}
        for _, a in ipairs(Spring.GetAllyTeamList()) do
            if a ~= gaiaAlly then allies[a] = Spring.GetTeamList(a) or {} end
        end
        Spring.Echo("[PHILAB] after " .. PhiModel.LogRow(PhiModel.Compute(allies, gaiaAlly), f))
    end
    if f % 30 ~= 1 then return end                       -- the model's interval averages want one sample a second
    local allies = {}
    for _, a in ipairs(Spring.GetAllyTeamList()) do
        if a ~= gaiaAlly then allies[a] = Spring.GetTeamList(a) or {} end
    end
    local res = PhiModel.Compute(allies, gaiaAlly)
    last = PhiModel.LogRow(res, f - 1)
    if f % EVERY == 1 then Spring.Echo(PhiModel.LogRow(res, f - 1)) end
end
