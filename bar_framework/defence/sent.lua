-- bar_framework/defence/sent.lua -- what the units area defence sends at a raid achieve, and a "can it catch them" rule (area_defence CATCH; question #188)
-- User 2026-12-24: "it way over chased ... You don't want to chase units that are faster then the unit chascing unless there are shuriken on the way to stun
-- them ... double check if units that respond to a defence ever actually do anything ... send as little as needed to defend so you can attack as much as you can."
--   Until now a threat borrowed the nearest units until their value matched, whatever their speed, and they ran after it until it was gone.
--   Verdict(u, t, frame): can u get the threat into its range?
--     "stun"   Shurikens are on it (one of ours with a DEF_AIR job within STUN_R), or one of it is stunned
--     "still"  it stands or fights (under STILL): u is there within ETA s
--     "meet"   on its present course u has it in range within HORIZON s
--     "post"   u is at the building it is driving at before it is, or at most SLACK s after
--     nil      no: it would only drive behind it
--   CATCH.ON: a unit with no verdict is not sent, and one that had none for HOLD_S goes back to the army and is not sent at that threat again for BLOCK_S.
--   ON = false: nothing changes, only the rows.
-- Row, each minute (all so far): "[SENT] m:00 rule on: yes 40 sent, 6 never in range (..) | no 25 sent, 21 never in range (.. metal, .. unit-seconds)": yes / no = the
-- verdict at the start.  A stint under 5 s is not counted.
local M = { DEFAULTS = { ON = true, HORIZON = 15, ETA = 25, SLACK = 6, STILL = 14, HOLD_S = 4, BLOCK_S = 20, STUN_R = 700 } }
local function Dist(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

function M.New(o)                                                      -- o = { ARMY, cfg }
    local C = {}
    for k, v in pairs(M.DEFAULTS) do C[k] = v end
    for k, v in pairs(type(o.cfg) == "table" and o.cfg or {}) do
        if M.DEFAULTS[k] == nil then Spring.Echo("[SENT] CATCH option '" .. tostring(k) .. "' is not one (typo?)") end
        C[k] = v
    end
    local ARMY = o.ARMY
    local S = { C = C }
    local stints, block, noF = {}, {}, {}
    local stunF, stun = -1, {}
    local sum = { yes = { n = 0, never = 0, m = 0, s = 0, S = 0 }, no = { n = 0, never = 0, m = 0, s = 0, S = 0 } }
    local gaveUp, refused, minuteF = 0, 0, 0
    local function Range(defID) return math.max(80, (UnitDefs[defID] or {}).maxWeaponRange or 200) end

    local function Stunners(frame)                                     -- our Shurikens on a job, once a step
        if stunF == frame then return stun end
        stunF, stun = frame, {}
        ARMY.EachDuty(function(uid, d)
            if d.role == "DEF_AIR" then
                local x, _, z = Spring.GetUnitPosition(uid)
                local ud = x and UnitDefs[Spring.GetUnitDefID(uid) or -1]
                if ud and ud.name == "corbw" then stun[#stun + 1] = { x = x, z = z } end
            end
        end)
        return stun
    end

    function S.Verdict(u, t, frame)
        if t.sentF ~= frame then                                       -- (once a threat and step)
            t.sentF, t.sentStun = frame, nil
            for _, w in ipairs(Stunners(frame)) do if Dist(w.x, w.z, t.x, t.z) <= C.STUN_R then t.sentStun = true; break end end
            for _, eid in ipairs(not t.sentStun and t.ids or {}) do if Spring.GetUnitIsStunned(eid) then t.sentStun = true; break end end
        end
        if t.sentStun then return "stun" end
        local r, d = 0.9 * Range(u.defID), Dist(u.x, u.z, t.x, t.z)
        if d <= r then return "meet" end
        if (t.speed or 0) < C.STILL then return (d - r) / u.sp <= C.ETA and "still" or nil end
        for s = 1, C.HORIZON do
            if Dist(u.x, u.z, t.x + (t.vx or 0) * s, t.z + (t.vz or 0) * s) - r <= u.sp * s then return "meet" end
        end
        if t.ex and (t.closing or 0) > 0 and (Dist(u.x, u.z, t.ex, t.ez) - r) / u.sp <= (t.tThreat or 0) + C.SLACK then return "post" end
        return nil
    end

    -- not to be sent (step 2 of the assignment)
    function S.Refuse(u, t, frame)
        if not C.ON then return false end
        local b = block[u.uid]
        if b and b.id == t.id and frame < b.till then return true end
        if S.Verdict(u, t, frame) then return false end
        refused = refused + 1
        return true
    end

    -- once a step, after the assignment: mine[threat id] = units on it; release(uid) hands one back
    function S.Step(frame, byId, mine, release)
        local seen = {}
        for id, list in pairs(mine) do
            local t = byId[id]
            for i = #list, 1, -1 do
                local u = list[i]
                if t and type(u) == "table" then
                    local v = S.Verdict(u, t, frame)
                    local s = stints[u.uid]
                    if s and s.id ~= id then s.why = "other raid"; S.Close(u.uid, frame); s = nil end
                    if not s then s = { f = frame, id = id, v = v, m = u.v, defID = u.defID, d0 = Dist(u.x, u.z, t.x, t.z) }; stints[u.uid] = s end
                    s.d1, s.vEnd, s.tsp = Dist(u.x, u.z, t.x, t.z), v, t.speed or 0
                    seen[u.uid] = true
                    if not s.hit then
                        local r = Range(u.defID) + 40
                        for _, eid in ipairs(t.ids or {}) do
                            local ex, _, ez = Spring.GetUnitPosition(eid)
                            if ex and Dist(u.x, u.z, ex, ez) <= r then s.hit = true; break end
                        end
                    end
                    if v then noF[u.uid] = nil else noF[u.uid] = noF[u.uid] or frame end
                    if C.ON and noF[u.uid] and frame - noF[u.uid] >= C.HOLD_S * 30 then
                        block[u.uid] = { id = id, till = frame + C.BLOCK_S * 30 }
                        gaveUp = gaveUp + 1
                        if stints[u.uid] then stints[u.uid].why = "gave up" end
                        noF[u.uid], seen[u.uid] = nil, nil
                        table.remove(list, i)
                        release(u.uid)
                    end
                end
            end
        end
        for uid, s in pairs(stints) do
            if not seen[uid] then
                s.why = s.why or (not Spring.GetUnitPosition(uid) and "died") or (not byId[s.id] and "raid over") or "handed back"
                S.Close(uid, frame)
            end
        end
        for uid, b in pairs(block) do if frame >= b.till then block[uid] = nil end end
        for uid in pairs(noF) do if not stints[uid] then noF[uid] = nil end end
        if frame - minuteF >= 1800 then
            minuteF = frame - frame % 1800
            local function R(q) return string.format("%d sent (%.0f unit-s), %d never in range (%.0f metal, %.0f unit-s)", q.n, q.S, q.never, q.m, q.s) end
            Spring.Echo(string.format("[SENT] %d:00 rule %s: can catch: %s | cannot: %s | %d gave up, %d times not sent", math.floor(frame / 1800), C.ON and "on" or "off", R(sum.yes), R(sum.no), gaveUp, refused))
        end
    end
    function S.Close(uid, frame)
        local s = stints[uid]
        stints[uid] = nil
        if not s or frame - s.f < 150 then return end
        local q = s.v and sum.yes or sum.no
        q.n, q.S = q.n + 1, q.S + (frame - s.f) / 30
        Spring.Echo(string.format("[SENT] one %d:%02d %s at #%s: %s, %.0f -> %.0f away (range %.0f) in %.0fs, raid speed %.0f, last verdict %s, ended: %s%s", math.floor(frame / 1800), math.floor(frame / 30) % 60,
            (UnitDefs[s.defID] or {}).name or "?", tostring(s.id), s.v or "no", s.d0 or 0, s.d1 or 0, Range(s.defID), (frame - s.f) / 30, s.tsp or 0, s.vEnd or "no", s.why or "?", s.hit and ", IN RANGE" or ""))
        if not s.hit then q.never, q.m, q.s = q.never + 1, q.m + (s.m or 0), q.s + (frame - s.f) / 30 end
    end
    return S
end
return M
