-- bar_framework/line_transition/eco_ferry.lua
-- The economy play's other half (user 2026-12-23: "Let making eco be a play, it can just transport the bp to upgrade t2 faster"; questions #149): transports carry idle band nanos to
-- the T2 areas (band_t2.lua) that are short of nanos.  Game f1, 14:03: 7 areas at work with ~10 of 20 nanos each, 47 band nanos idle elsewhere.
--   FROM    a finished band nano nobody owns that has built nothing for IDLE_S and is out of reach of every area at work or up next
--   TO      a free strip spot within reach of the area that lacks the most (its follower con goes on adding new ones); the old spot is not built again
-- Runs from the first economy play on (strat_bp.lua: T.ecoFly), its own T1 transports (transport_broker owner "eco"): enough to move them in WAVES trips (user: "nanos that need to be move devide 2").  O(nanos x areas at work) a second.  [ECF] rows.
local M = {}
function M.Install(X)
    local AT = VFS.Include("LuaUI/Widgets/bar_framework/air_transport.lua")
    local TBm = VFS.Include("LuaUI/Widgets/bar_framework/transport_broker.lua")
    local C = { WAVES = 2, MAX = 30, IDLE_S = 5, REACH = 440, MOST = 60 }
    local function Log(f, fmt, ...) Spring.Echo("[ECF] " .. X.Clock(f or 0) .. " " .. string.format(fmt, ...)) end
    local function Alive(id) return id ~= nil and Spring.GetUnitDefID(id) ~= nil and not Spring.GetUnitIsDead(id) end
    local function St(T) T.ef = T.ef or { idle = {}, jobs = {}, moved = 0, failed = 0 }; return T.ef end

    local function Areas(T)                              -- at work or up next: { x, z, need }
        local B, out, short = T.bt2, {}, 0
        for _, ch in ipairs(B and B.list or {}) do
            if ch.state == "t2" then
                local n = 0
                for _ in pairs(B.own[ch.key] or {}) do n = n + 1 end
                for _, j in pairs(T.ef and T.ef.jobs or {}) do if j.key == ch.key then n = n + 1 end end
                local need = math.max(0, B.C.NANOS - n)
                short = short + need
                out[#out + 1] = { x = ch.wx, z = ch.wz, need = need, key = ch.key }
            end
        end
        for _, ch in ipairs(B and B.ready or {}) do out[#out + 1] = { x = ch.wx, z = ch.wz, need = 0, key = ch.key } end
        return out, short
    end
    local function Idle(T, areas, frame)
        local S, out = St(T), {}
        for _, sp in ipairs(T.L.nanos or {}) do
            local id = sp.unitID
            if sp.band and sp.state == "nano" and Alive(id) and not Spring.GetUnitIsBeingBuilt(id) and not (T.bt2 and T.bt2.owner[id]) and not Spring.GetUnitTransporter(id) then
                if Spring.GetUnitIsBuilding(id) then S.idle[id] = nil else S.idle[id] = S.idle[id] or frame end
                if S.idle[id] and frame - S.idle[id] >= C.IDLE_S * 30 then
                    local used = false
                    for _, a in ipairs(areas) do if (a.x - sp.wx) ^ 2 + (a.z - sp.wz) ^ 2 <= C.REACH ^ 2 then used = true; break end end
                    if not used then out[#out + 1] = sp end
                end
            elseif id then S.idle[id] = nil end
        end
        return out
    end

    -- for the play chooser: nanos the areas lack, idle ones to carry, T2 cons asked for, areas they could start on
    function X.EcoNeed(T, frame)
        local B = T.bt2
        if not (B and B.on and T.L) then return 0, 0, 0, 0 end
        local areas, short = Areas(T)
        local mb = T.WG and T.WG.MetalBot
        local cons = math.min(#(B.ready or {}), mb and mb.bandConNeed or 0)
        return short, #Idle(T, areas, frame), math.max(0, cons), (B.nElig or 0), B.sessions and #areas - #(B.ready or {}) or 0
    end
    function X.EcoTransports(T) return #TBm.Get(T.WG).Owned("eco") end
    -- nanos to move now (spare = how many of the pad's own may go), and the transports for that
    function X.EcoTransportsWanted(T, frame, spare)
        local short, idle = X.EcoNeed(T, frame)
        local move = math.min(short, idle + (spare or 0))
        return math.min(C.MAX, math.ceil(move / C.WAVES)), move
    end
    function X.EcoTransportOut(T, uid) TBm.Get(T.WG).Claim("eco", uid, 60) end

    function X.UpdateEcoFerry(T, frame)
        if not (T.ecoFly and T.bt2 and T.L) or frame - (T.efF or -1e9) < 15 then return end
        T.efF = frame
        local S, TB = St(T), TBm.Get(T.WG)
        for _, job in ipairs(AT.Update(frame)) do
            local j = S.jobs[job.transport]
            if j then
                S.jobs[job.transport] = nil
                if T.bt2.owner[j.id] == "ferry" then T.bt2.owner[j.id] = nil end
                if job.state == "done" then
                    j.to.state, j.to.unitID, j.to.band = "nano", j.id, j.to.band or true
                    j.from.state, j.from.unitID = "moved", nil
                    S.moved = S.moved + 1
                else
                    S.failed = S.failed + 1
                    S.why = job.why
                    if j.to.state == "ferry" then j.to.state = "free" end
                    if Alive(j.id) then
                        local x, _, z = Spring.GetUnitPosition(j.id)
                        if x and (x - j.from.wx) ^ 2 + (z - j.from.wz) ^ 2 > 60 * 60 then j.from.state, j.from.unitID = "moved", nil end
                    end
                end
            end
        end
        local cargo = UnitDefNames["cornanotc"]
        if not cargo then return end
        local have = TB.Owned("eco")
        if #have < (T.ecoTr or 0) and TB.Take("eco", { cargoDefID = cargo.id, prio = 60 }) then have = TB.Owned("eco") end
        if #have > 0 and frame % 30 < 15 then
            local areas = Areas(T)
            local idle
            for _, tid in ipairs(have) do
                if not S.jobs[tid] and not AT.Job(tid) then
                    table.sort(areas, function(a, b) if a.need ~= b.need then return a.need > b.need end return a.key < b.key end)
                    local a = areas[1]
                    if not a or a.need <= 0 then break end
                    idle = idle or Idle(T, areas, frame)
                    local to, td                                         -- the free strip spot nearest the area's middle
                    for _, strip in pairs(T.L.strips or {}) do
                        for _, sp in ipairs(strip.spots) do
                            local d = (sp.wx - a.x) ^ 2 + (sp.wz - a.z) ^ 2
                            if (sp.state == "free" or sp.state == "moved") and d <= T.bt2.C.NANO_REACH_R ^ 2 and (not td or d < td) then to, td = sp, d end
                        end
                    end
                    local k, kd
                    for i, sp in ipairs(idle) do
                        local d = (sp.wx - a.x) ^ 2 + (sp.wz - a.z) ^ 2
                        if not kd or d < kd then k, kd = i, d end
                    end
                    local pad = not k and T.ecoPad and table.remove(T.ecoPad)
                    if not k and not (pad and Alive(pad) and not T.bt2.owner[pad]) then break end
                    if to then
                        local px, _, pz
                        if pad then px, _, pz = Spring.GetUnitPosition(pad) end
                        local from = pad and { unitID = pad, wx = px, wz = pz } or table.remove(idle, k)
                        if AT.Move(tid, from.unitID, to.wx, to.wz, frame) then
                            S.jobs[tid] = { id = from.unitID, from = from, to = to, key = a.key }
                            T.bt2.owner[from.unitID] = "ferry"
                            to.state = "ferry"
                            a.need = a.need - 1
                        end
                    else a.need = 0 end
                end
            end
        end
        if frame - (S.logF or -1e9) >= 1800 then
            S.logF = frame
            local areas, short = Areas(T)
            Log(frame, "%d transports, %d nanos carried (%d failed%s); the areas lack %d, %d idle ones left to carry", #have, S.moved, S.failed, S.why and ", last: " .. S.why or "", short, #Idle(T, areas, frame))
        end
    end
end
return M
