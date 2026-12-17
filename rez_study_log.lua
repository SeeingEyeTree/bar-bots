-- rez_study_log.lua -- replay analysis widget (2026-12-16, user: "Look at how I fought over a reclaim field in the game on Mariposa at 23:22
-- yesterday ... I manage to get rez bots on a reclaim field before my opponent can").  Loaded by
-- `replay_logs.py <demo> --out <dir> --log-teams "" --extra rez_study_log.lua` (a full-view spectator: both teams).  Rows:
--   [RZ] P f team n res rec rep oth fwd army_v       every PERIOD frames, per team: rez bots alive, how many are on RESURRECT / RECLAIM / REPAIR /
--                                                    anything else (first command), their mean forward share (0 = own start, 1 = enemy start),
--                                                    and the team's armed mobile value (metal + energy / 70)
--   [RZ] W f own0 own1 mid                           wreck metal on team 0's third / team 1's third / the middle third of the start-to-start axis
--   [RZ] R f team def metal fwd                      a unit RESURRECTED by a rez bot (UnitCreated with a rez-bot builder)
--   [RZ] F f x z metal                            the richest 800-elmo cell of wrecks
--   [RZ] C f team cmd fwd                            each new order given to a rez bot (cmd id: 125 resurrect, 90 reclaim, 40 repair, 10 move ...)
function widget:GetInfo()
    return { name = "MetalBot Rez Study Log", desc = "replay analysis: rez bots, wrecks, resurrects", author = "MetalBot",
             date = "2026", license = "GNU GPL v3", layer = 0, enabled = true }
end

local PERIOD = 300
local rezDef, armedDef, costOf = {}, {}, {}
local starts = {}
local function Echo(s) Spring.Echo("[RZ] " .. s) end

function widget:Initialize()
    for id, d in pairs(UnitDefs) do
        if d.canResurrect then rezDef[id] = true end
        if d.weapons and #d.weapons > 0 and (d.speed or 0) > 0 and not d.isBuilder then armedDef[id] = true end
        costOf[id] = (d.metalCost or 0) + (d.energyCost or 0) / 70
    end
end

local function Starts()
    if starts[0] and starts[1] then return true end
    for t = 0, 1 do
        local x, _, z = Spring.GetTeamStartPosition(t)
        if x and x > 0 then starts[t] = { x = x, z = z } end
    end
    return starts[0] ~= nil and starts[1] ~= nil
end
-- forward share of (x, z) for `team`: 0 at its start, 1 at the enemy's
local function Fwd(team, x, z)
    if not Starts() then return 0 end
    local a, b = starts[team], starts[1 - team]
    local dx, dz = b.x - a.x, b.z - a.z
    local L2 = dx * dx + dz * dz
    if L2 <= 0 then return 0 end
    return ((x - a.x) * dx + (z - a.z) * dz) / L2
end

function widget:UnitCreated(uid, defID, team, builderID)
    if builderID and rezDef[Spring.GetUnitDefID(builderID) or -1] and not rezDef[defID] then
        -- a rez bot "building" a unit: a resurrect (rez bots build nothing else)
        local x, _, z = Spring.GetUnitPosition(uid)
        Echo(string.format("R %d %d %s %.0f %.2f", Spring.GetGameFrame(), team, (UnitDefs[defID] or {}).name or "?", costOf[defID] or 0,
            x and Fwd(team, x, z) or -1))
    end
end

function widget:UnitCommand(uid, defID, team, cmdID, cmdParams, cmdOpts)
    if rezDef[defID] and (team == 0 or team == 1) then
        local x, _, z = Spring.GetUnitPosition(uid)
        Echo(string.format("C %d %d %d %.2f", Spring.GetGameFrame(), team, cmdID, x and Fwd(team, x, z) or -1))
    end
end

function widget:GameFrame(f)
    if f % PERIOD ~= 0 then return end
    for team = 0, 1 do
        local n, res, rec, rep, oth, fsum, av = 0, 0, 0, 0, 0, 0, 0
        for _, uid in ipairs(Spring.GetTeamUnits(team) or {}) do
            local d = Spring.GetUnitDefID(uid)
            if d and rezDef[d] and not Spring.GetUnitIsBeingBuilt(uid) then
                n = n + 1
                local q = Spring.GetUnitCommands(uid, 1)
                local c = q and q[1] and q[1].id
                if c == 125 then res = res + 1 elseif c == 90 then rec = rec + 1 elseif c == 40 then rep = rep + 1 else oth = oth + 1 end
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then fsum = fsum + Fwd(team, x, z) end
            elseif d and armedDef[d] then
                av = av + (costOf[d] or 0)
            end
        end
        Echo(string.format("P %d %d %d %d %d %d %d %.2f %.0f", f, team, n, res, rec, rep, oth, n > 0 and fsum / n or 0, av))
    end
    if Starts() then
        local w0, w1, mid = 0, 0, 0
        for _, fid in ipairs(Spring.GetAllFeatures() or {}) do
            local m = Spring.GetFeatureResources(fid)
            local fd = FeatureDefs[Spring.GetFeatureDefID(fid) or -1]
            if m and m > 0 and fd and fd.resurrectable ~= nil and (fd.customParams or {}).fromunit ~= nil or (m and m > 0 and fd and fd.name and fd.name:find("_dead")) then
                local x, _, z = Spring.GetFeaturePosition(fid)
                if x then
                    local s = Fwd(0, x, z)
                    if s < 1 / 3 then w0 = w0 + m elseif s > 2 / 3 then w1 = w1 + m else mid = mid + m end
                end
            end
        end
        Echo(string.format("W %d %.0f %.0f %.0f", f, w0, w1, mid))
        -- F f x z metal: the richest 800-elmo cell of wrecks (the field being fought over)
        local cells, best = {}, nil
        for _, fid in ipairs(Spring.GetAllFeatures() or {}) do
            local m = Spring.GetFeatureResources(fid)
            local fd = FeatureDefs[Spring.GetFeatureDefID(fid) or -1]
            if m and m > 0 and fd and fd.name and fd.name:find("_dead") then
                local x, _, z = Spring.GetFeaturePosition(fid)
                if x then
                    local k = math.floor(x / 800) * 1000 + math.floor(z / 800)
                    local e = cells[k] or { m = 0, sx = 0, sz = 0 }
                    cells[k] = e
                    e.m, e.sx, e.sz = e.m + m, e.sx + x * m, e.sz + z * m
                    if not best or e.m > best.m then best = e end
                end
            end
        end
        if best then Echo(string.format("F %d %.0f %.0f %.0f", f, best.sx / best.m, best.sz / best.m, best.m)) end
    end
end
