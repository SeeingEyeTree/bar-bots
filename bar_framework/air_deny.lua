-- bar_framework/air_deny.lua -- fighters before more air cons while the enemy's aircraft own our sky (macro_runtime AIR_DENY; false = off).
--
-- 2026-12-23, games n30, n25, n29 (tracking_log #62): the spine puts a lost air con back AHEAD of everything in its air labs.  Against 4-17 enemy fighters each new
-- con died too, the next one went ahead of the fighters again: 41 air cons lost from 8:00 to 16:00, no fighter standing at any minute from 7:00 to 10:00 although 30-46
-- were wanted and 4-11k metal lay in the bank, and the T2 air lab came six minutes late because its con died three times.
--   LOST air cons killed by the enemy within WINDOW_S and fewer fighters than wanted -> WG.MetalBot.airDeny = { on, want, have }:
--     * no new air con (macro_runtime ConHold for the line's, slot_spine AirConWanted for the spine's own, band_t2 ProduceCons for the T2 areas')
--     * needs.lua asks for the fighters, urgent: MIN, or K x the enemy fighters known (their metal), at most MAX
--   off when they stand, or after MAX_S; then not again for REST_S (the eco never waits longer than about two minutes for the sky)
--   2026-12-23 (game n34, tracking_log #63): the rule asked for the T1 fighter while only a T2 air lab stood (3000 build power, a T2 fighter in 4 s): four holds of
--   2 min each, 0-4 fighters at the end of every one, and no con to build the T1 air lab it waited for.  So: the fighter is one a STANDING lab of ours makes (T2 air lab
--   first), none = no hold; lab_rules "deny-air" clears that lab's queue for them; a hold that has no GAIN more fighters after CHECK_S ends, and rests FAIL_REST_S.
-- [DENY] rows.
local M = {}
M.CFG = { LOST = 3, WINDOW_S = 90, MIN = 6, K = 1.2, MAX = 24, MAX_S = 120, REST_S = 60, GAIN = 3, CHECK_S = 45, FAIL_REST_S = 180,
          LABS = { { "coraap", "corvamp" }, { "corap", "corveng" } } }   -- LABS: { lab, the fighter it makes }, best first
local C, lost, on, offF = M.CFG, {}, nil, -1e9
local have0, unit, rest = 0, nil, 0
-- the fighter a finished air lab of ours can make now
local function Fighter(teamID)
    for _, p in ipairs(C.LABS) do
        local ld, ud = UnitDefNames[p[1]], UnitDefNames[p[2]]
        if ld and ud then
            for _, uid in ipairs(Spring.GetTeamUnitsByDefs(teamID, ld.id) or {}) do
                if not Spring.GetUnitIsBeingBuilt(uid) then return ud end
            end
        end
    end
end
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

function M.Init(cfg) for k, v in pairs(type(cfg) == "table" and cfg or {}) do C[k] = v end end

-- one of ours died; ours = our own team did it (reclaim, self-destruction, our own splash)
function M.Lost(defID, ours, frame)
    local d = UnitDefs[defID or -1]
    if not ours and d and d.canFly and d.isBuilder then lost[#lost + 1] = frame end
end

function M.Update(frame, teamID, mb)
    if not mb or frame % 30 ~= 0 then return end
    while lost[1] and frame - lost[1] > C.WINDOW_S * 30 do table.remove(lost, 1) end
    if not on and (#lost < C.LOST or frame - offF < rest * 30) then return end
    local ud = Fighter(teamID) or (on and unit)
    if not ud then return end                     -- (no air lab: a hold would only keep the con away that builds one)
    unit = ud
    local have = 0
    for _, p in ipairs(C.LABS) do local d = UnitDefNames[p[2]]; if d then have = have + (Spring.GetTeamUnitDefCount(teamID, d.id) or 0) end end
    local em = mb.enemyModel
    local want = math.min(C.MAX, math.max(C.MIN, math.ceil(C.K * (em and em.fighters or 0) / math.max(1, ud.metalCost or 100))))
    if not on then
        if have >= want or not em or (em.fighters or 0) <= 0 then return end          -- (no fighter of theirs known: the cons were reclaimed, or died to something else)
        on, have0 = frame, have
        Spring.Echo(string.format("[DENY] %s %d air cons shot down in %d s: %d %s first (%d there), no new air con until then", Clock(frame), #lost, C.WINDOW_S, want, ud.name, have))
    elseif have >= want or frame - on > C.MAX_S * 30 or (frame - on >= C.CHECK_S * 30 and have < have0 + C.GAIN) then
        rest = (have >= want or have >= have0 + C.GAIN) and C.REST_S or C.FAIL_REST_S
        Spring.Echo(string.format("[DENY] %s air cons again after %d s: %d of %d fighters there", Clock(frame), math.floor((frame - on) / 30), have, want))
        on, offF, mb.airDeny = nil, frame, nil
        return
    end
    mb.airDeny = { on = true, want = want, have = have, unit = ud.name, defID = ud.id, since = on, frame = frame }
end

return M
