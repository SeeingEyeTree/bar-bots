-- bar_framework/cap_mode.lua  (macro side: what the bot does at the unit cap -- user 2026-11-08)
-- User: "watching the bot it looks like it hits the unit cap and gets stalled out.  Have it self d figs, wasps, t1 mexs, any t1 units and just be super
-- aggressive with units that exist.  At unit cap it is just about throwing as much metal as possible at the enemy as quickly as possible.  Want to keep
-- some open so dragons and the proxy can be built up.  The only air unit that should be built is dragons and air scouts.  Only ground unit should be demons
-- and Behemoth.  Eco and nanos in the nano cols should be reclaimed as they can."  User's choices: on at 90% of the cap, 200 slots kept free; T1 eco is
-- reclaimed by nanos (self-destructed where no nano reaches); the lab whitelist holds everywhere, the proxy included, but cons can still be built.
--
-- ON at ON_FRAC of the cap, OFF below OFF_FRAC (published as WG.CapMode = { on, free, want, frame }).  While on and fewer than FREE slots are free:
--   T1 ECO (mexes, winds) is reclaimed by a nano in its reach (metal back); one no nano reaches is self-destructed; RECLAIM_BATCH a tick, the ones in
--   flight counted as freed.  The nano-column block stops rebuilding what it loses (recovery.lua) and lets its nanos go once their blocks are past T1
--   (nanos.lua) -- both read WG.CapMode.
-- The unit side (unit_runtime CAP) self-destructs fighters, Wasps, Shurikens and T1 army and sends everything else at the enemy; the lab side (lab_rules)
-- builds only Dragons, air scouts, Demons, Behemoths and cons.
--
--   local CAP = VFS.Include("LuaUI/Widgets/bar_framework/cap_mode.lua")
--   CAP.Init{ cfg, teamID, trans = fn -> line_transition state, Clock, WG }      CAP.Update(frame)
-- Log rows [CAP].

local ROLES = VFS.Include("LuaUI/Widgets/bar_framework/roles.lua")

local M = {}

M.CFG = {
    ON_FRAC       = 0.90,
    OFF_FRAC      = 0.85,
    FREE          = 200,     -- slots kept free (Dragons, the proxy)
    RECLAIM_BATCH = 30,      -- T1 eco units sent to be reclaimed / self-destructed a tick
    PENDING_S     = 40,      -- one that is still there after this is tried again
    EVERY         = 60,
    -- ECO_ONLY (user 2026-12-15: "Unit cap will be more of a problem with the line scaling. Make sure you have the t1 mexs and wind self d when unit
    -- cap is a problem"): only the T1 eco cull runs -- WG.CapMode.on stays false (no lab whitelist, no army cull, the nano-column block untouched;
    -- WG.CapMode.ecoCull is set instead).  Culled line slots are not rebuilt (line_crew LC.MarkCulled) and the line builds nothing new while the
    -- cull is on (LC.CAP_FULL).  The cull takes winds first while energy is the fuller bank, else mexes first.
    ECO_ONLY      = false,
    -- ARMY_SLOTS (2026-12-21, user: "to much of the unit cap is going into eco ... rebalanc how much is give to eco based on how many unit slots are
    -- needed to spend it have 150 head room and then a unit living for ~200 seconds"): { STOP_SLACK = 50, CULL_SLACK = 100 }.  needs.lua ARMY_SLOTS
    -- publishes mb.armySlots.need (HEAD + army m/s x LIFE_S / metal a unit).  Eco (every unit that is not army) gets cap - need: at that the line
    -- builds no new eco (LC.CAP_FULL, as the cull), CULL_SLACK past it T1 eco is culled back to it.  The rule does not move when army units die
    -- (eco = units - army alive).  ON_FRAC / FREE stay as a backstop.  nil = the fixed fractions only (as before).
    ARMY_SLOTS    = nil,
}

local CMD_SELFD = 65
local E, K = {}, {}
local S = { on = false, pending = {}, reclaimed = 0, selfd = 0 }

local function Clock(f) return E.Clock and E.Clock(f) or string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end

function M.Init(env)
    E = env or {}
    K = {}
    for k, v in pairs(M.CFG) do K[k] = v end
    for k, v in pairs(type(E.cfg) == "table" and E.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[CAP] option '" .. tostring(k) .. "' is not a cap_mode option (typo?)") end
        K[k] = v
    end
    S = { on = false, pending = {}, reclaimed = 0, selfd = 0 }
end

local function T1Eco()
    local set = {}
    for _, role in ipairs({ "mex", "wind" }) do
        local d = UnitDefNames[ROLES.Get(role) or ""]
        if d then set[d.id] = true end
    end
    return set
end

function M.Update(frame)
    if frame % K.EVERY ~= 0 then return end
    local team = E.teamID
    local n = Spring.GetTeamUnitCount(team) or 0
    local max = (Spring.GetTeamMaxUnits and Spring.GetTeamMaxUnits(team)) or 3000
    local frac = n / math.max(1, max)
    -- ARMY_SLOTS: the eco's share of the cap = cap - the army's slot need
    local dynStop, dynCull, dynFree = false, false, 0
    if K.ARMY_SLOTS then
        local AS = type(K.ARMY_SLOTS) == "table" and K.ARMY_SLOTS or {}
        local A = E.WG and E.WG.MetalBot and E.WG.MetalBot.armySlots
        if A and frame - (A.frame or -1e9) <= 600 then
            local eco = n - (A.alive or 0)
            local L = max - (A.need or 0)
            if S.dynStop then dynStop = eco >= L - (AS.STOP_SLACK or 50) else dynStop = eco >= L end
            dynCull = eco > L + (AS.CULL_SLACK or 100)
            dynFree = (A.need or 0) - (A.alive or 0)
            if dynStop ~= (S.dynStop or false) or (frame - (S.dynLogF or -1e9) >= 1800) then
                S.dynLogF = frame
                Spring.Echo(string.format("[CAP] %s army slots: eco %d of its %d (cap %d - army need %d; army alive %d)%s", Clock(frame), eco, L, max,
                    A.need or 0, A.alive or 0, dynStop and (dynCull and ": no new eco, culling" or ": no new eco") or ""))
            end
            S.dynStop = dynStop
        end
    end
    if not S.on and frac >= K.ON_FRAC then
        S.on = true
        Spring.Echo(string.format("[CAP] %s ON: %d / %d units (%.0f%%): T1 eco reclaimed, only Dragons / air scouts / Demons / Behemoths / cons built, everything else attacks",
            Clock(frame), n, max, 100 * frac))
    elseif S.on and frac < K.OFF_FRAC then
        S.on = false
        Spring.Echo(string.format("[CAP] %s off: %d / %d units (%.0f%%)", Clock(frame), n, max, 100 * frac))
    end
    -- the ones in flight (a reclaim takes a while, a self-destruct 5 s)
    local inFlight = 0
    for uid, f in pairs(S.pending) do
        if not Spring.GetUnitDefID(uid) then S.pending[uid] = nil
        elseif frame - f > K.PENDING_S * 30 then S.pending[uid] = nil
        else inFlight = inFlight + 1 end
    end
    local free = max - n
    local T = E.trans and E.trans()
    local want = S.on and K.FREE or 0
    if dynCull then want = math.max(want, dynFree) end
    if E.WG then E.WG.CapMode = { on = S.on and not K.ECO_ONLY, ecoCull = S.on or dynCull, free = free, want = want, frame = frame, units = n, max = max } end
    if K.ECO_ONLY and T and T.LC then T.LC.CAP_FULL = S.on or dynStop end
    if not (S.on or dynCull) or free + inFlight >= want then return end
    -- T1 eco: a nano in reach reclaims it, else it is self-destructed
    local NANO = T and T.BP and T.BP.NANO
    local InRange = T and T.BP and T.BP.NanosInRange
    local eco = T1Eco()
    local sent, reclaim, selfd = 0, 0, 0
    local need = want - free - inFlight
    local units = Spring.GetTeamUnits(team) or {}
    if K.ECO_ONLY then
        -- winds first while energy is the fuller bank (relative to storage), else mexes first
        local em, es = Spring.GetTeamResources(team, "energy")
        local mm, ms = Spring.GetTeamResources(team, "metal")
        local windFirst = (em or 0) / math.max(1, es or 1) >= (mm or 0) / math.max(1, ms or 1)
        local windD = UnitDefNames[ROLES.Get("wind") or ""]
        local first, rest = {}, {}
        for _, uid in ipairs(units) do
            local defID = Spring.GetUnitDefID(uid)
            if defID and eco[defID] then
                if (defID == (windD and windD.id)) == windFirst then first[#first + 1] = uid else rest[#rest + 1] = uid end
            end
        end
        for _, uid in ipairs(rest) do first[#first + 1] = uid end
        units = first
    end
    for _, uid in ipairs(units) do
        if sent >= math.min(K.RECLAIM_BATCH, need) then break end
        local defID = Spring.GetUnitDefID(uid)
        if defID and eco[defID] and not S.pending[uid] and not Spring.GetUnitIsBeingBuilt(uid) then
            if K.ECO_ONLY and T and T.LC and T.crew then T.LC.MarkCulled(T.crew, uid) end
            local x, _, z = Spring.GetUnitPosition(uid)
            local done = false
            if x and NANO and InRange then
                for _, nid in ipairs(InRange(x, z) or {}) do
                    local a = NANO.Assignment and NANO.Assignment(nid)
                    if not (a and a.cmd == 90) and NANO.Reclaim(NANO.PRIO.DECOM, nid, uid) then done = true; reclaim = reclaim + 1; break end
                end
            end
            if not done then
                Spring.GiveOrderToUnit(uid, CMD_SELFD, {}, {})
                selfd = selfd + 1
            end
            S.pending[uid] = frame
            sent = sent + 1
        end
    end
    S.reclaimed, S.selfd = S.reclaimed + reclaim, S.selfd + selfd
    if sent > 0 and frame - (S.logF or -1e9) >= 600 then
        S.logF = frame
        Spring.Echo(string.format("[CAP] %s %d free of %d wanted: %d T1 eco to reclaim, %d self-destructed (so far %d / %d)", Clock(frame), free, want,
            reclaim, selfd, S.reclaimed, S.selfd))
    end
end

function M.State() return S end
return M
