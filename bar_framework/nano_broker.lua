-- nano_broker.lua
-- Single owner of every order given to a nano turret.
--
-- WHY THIS EXISTS
-- ---------------
-- Nanos are the bulk of the bot's build power, so what they are pointed at IS the
-- bot's behaviour.  Six separate systems used to order them directly -- the placer's
-- build handoff, its reclaim entries, its blocker clearing, the enemy-clear reclaim,
-- the army/eco balancer and the wind reclaim -- each calling GiveOrderToUnit with no
-- idea what the others had just told the same nano.  Last writer won.  Two bugs came
-- straight out of that: nanos repairing a building another system was reclaiming, and
-- the balancer pulling nanos off reclaim work every 30 frames.
--
-- Every nano order now goes through here.  A request only displaces an existing
-- assignment if it is strictly more important, so a nano cannot be stolen by lower
-- priority work while it is mid-job.
--
-- USAGE
--   local NANO = VFS.Include("LuaUI/Widgets/bar_framework/nano_broker.lua")
--   NANO.Reclaim(NANO.PRIO.WIND_RECLAIM, nanoID, targetID)
--   NANO.Assist (NANO.PRIO.HANDOFF,      nanoID, frameID)
--   NANO.Guard  (NANO.PRIO.BALANCE,      nanoID, factoryID)
--   NANO.Release(nanoID)              -- back to the engine's own auto-assist
--   NANO.Sweep()                      -- once per update tick

local M = {}

-- Lower number wins.  The order is deliberate:
--   WIND_RECLAIM  freeing unit cap is the scarcest resource late game, and a
--                 half-reclaimed wind that gets abandoned is pure waste.
--   HANDOFF       a frame left at handoff progress is already paid for and decays
--                 if nobody finishes it.
--   CLEAR         retrofits and consolidation: useful, but they can wait.
--   BALANCE       army/eco allocation is a steady-state preference, not a job.
M.PRIO = {
    ARMY         = -0.5,  -- every nano in reach of an army lab builds units while a raid is on (line_transition RAID_FOCUS): above even home_defence's repair
    DEFEND       = 0,     -- an enemy unit in reach (reclaim it) or a con under attack (repair it): beats everything (home_defence.lua)
    RUSH         = 0.3,   -- spine nanos guarding a lab while it rushes units out (slot_spine RUSH_NANOS): above the energy guard, hand-offs and clears
    VP           = 0.25,  -- the vehicle lab frame while it is built with an enemy about (line_transition VP_RUSH): every nano in reach, ahead of the energy guard
    ENERGY       = 0.5,   -- energy is stalling: nanos in reach of a fusion job guard its builder (line_transition ENERGY_PRIORITY)
    WIND_RECLAIM = 1,
    DECOM        = 1.2,   -- one of our own units area_defence no longer wants (a surplus wall Pounder) stands next to the nano: reclaim it (home_defence.lua)
    FOCUS        = 1.5,   -- nano-column block: nanos in reach of an eco frame of the type the economy needs (line_transition/nano_cols/nanos.lua)
    HANDOFF      = 2,
    LIFT         = -1,    -- a nano picked up / carried by the metal sink's air lift (sink_lift.lua): held (parked) so nothing orders it in the air
    SINK         = 2.4,   -- a lifted nano at a sink site: repairs the lab frame, then guards the lab (sink_lift.lua)
    SPINE        = 2.5,   -- spine lab guard/park: beats CLEAR/BALANCE, yields to hand-offs
    CLEAR        = 3,
    BALANCE      = 4,
    FLOAT        = 5,     -- global_ledger FREE_ASSIST: a free idle nano guards a busy lab in reach while metal floats (the weakest claim)
}

local CMD_STOP    = 0
local CMD_WAIT    = 5
local CMD_ONOFF   = (CMD and CMD.ONOFF) or 85
local CMD_GUARD   = 25
local CMD_REPAIR  = 40
local CMD_RECLAIM = 90

-- nanoID -> {prio, cmd, target, mode}
local assign = {}

-- LAB_REPAIR (2026-12-15, user: "When the bot is trying to rush out army it gives guard commands on the lab.  Don't do that repaire units being
-- built by the lab.  That means that the nanos will do other things in the small down time the lab is waiting to start a new unit ... use
-- repair commands on units that actually exist to build them not just guard so the bp can get better use"): a Guard of a FACTORY becomes a
-- "labassist" claim -- the nano REPAIRs the unit the lab is building (Spring.GetUnitIsBuilding), is re-pointed by Sweep when the lab starts
-- the next one, and is given no order while the lab has nothing on the pad (it is free for the engine's / the stock widgets' auto-assist in
-- that gap).  The claim (priority, owner) is kept, as a guard's was.  Set by macro_runtime NANO_LAB_REPAIR.
M.LAB_REPAIR = false
local function IsFactory(uid)
    local d = uid and Spring.GetUnitDefID(uid)
    d = d and UnitDefs[d]
    return d ~= nil and d.isFactory == true
end

local function Alive(unitID)
    return unitID ~= nil and Spring.GetUnitDefID(unitID) ~= nil
end

-- Has this assignment finished on its own?
local function Expired(a)
    if a.mode == "park" then return false end   -- a park has no target
    if not Alive(a.target) then return true end
    if a.keep and not a.keep(a.target) then return true end     -- a "defend" job ends when its own test says so (enemy left reach, con healed)
    -- An assist ends when the thing stops being a nanoframe; the unitID lives on as
    -- the finished building, so "target still exists" is not enough to tell.
    if a.mode == "assist" and not Spring.GetUnitIsBeingBuilt(a.target) then
        return true
    end
    return false
end

-- Parked nanos are paused (on/off command = off): a nano that only has a WAIT queued still auto-assists nearby
-- builds (measured: 27 of 28 parked spine nanos building at 15:28).  A paused nano builds nothing, so every
-- order that gives it work switches it back on first.
local paused = {}

-- HOLD-OFF (2026-12-13, global_ledger.lua NO_PAUSE_FLOAT; user: "make sure no nanos are paused while metal and e are floating"): while
-- holdOff() is true a Park keeps its claim (nothing lower takes the nano) but the nano stays ON and auto-assists; Sweep wakes parks that were
-- paused before the float and pauses them again once it ends.  Parks below priority 0 (PRIO.LIFT: a nano in an air transport) are kept paused.
local holdOff = nil
local holdWas = false
function M.SetHoldOff(fn) holdOff = fn end
local function HoldOn() return holdOff ~= nil and holdOff() == true end

local function SetActive(nanoID, on)
    if on then
        if paused[nanoID] then
            paused[nanoID] = nil
            if Alive(nanoID) then Spring.GiveOrderToUnit(nanoID, CMD_ONOFF, {1}, {}) end
        end
    else
        paused[nanoID] = true
        Spring.GiveOrderToUnit(nanoID, CMD_ONOFF, {0}, {})
    end
end

local function Claim(nanoID, prio, cmd, target, mode, opts)
    if not Alive(nanoID) or not Alive(target) then return false end
    local cur = assign[nanoID]
    if cur and not Expired(cur) then
        -- Already doing this exact job: leave it alone rather than re-issuing every
        -- tick, which resets the unit's command and loses its progress.
        if cur.cmd == cmd and cur.target == target then
            if prio < cur.prio then cur.prio = prio end          -- the same job asked for again more urgently: it keeps the higher priority
            return true
        end
        if cur.prio <= prio then return false end
    end
    SetActive(nanoID, true)
    if mode == "labassist" then
        -- LAB_REPAIR: repair what the lab is building now (nothing on the pad: no order, the nano auto-assists until Sweep sees the next one)
        local b = Spring.GetUnitIsBuilding(target)
        if b then Spring.GiveOrderToUnit(nanoID, CMD_REPAIR, {b}, {}) else Spring.GiveOrderToUnit(nanoID, CMD_STOP, {}, {}) end
        assign[nanoID] = {prio = prio, cmd = cmd, target = target, mode = mode, cur = b}
        return true
    end
    Spring.GiveOrderToUnit(nanoID, cmd, {target}, opts or {})
    assign[nanoID] = {prio = prio, cmd = cmd, target = target, mode = mode}
    return true
end

function M.Reclaim(prio, nanoID, target)
    return Claim(nanoID, prio, CMD_RECLAIM, target, "reclaim")
end

-- Defence jobs (home_defence.lua): like Reclaim / repair, but the job carries `keep(target)`; when it returns false the nano is
-- stopped (Sweep) and handed back.  Repair of a finished unit is CMD.REPAIR, which Expired would read as an assist, so it has its own mode.
function M.Defend(nanoID, target, keep, mode)
    if not Alive(nanoID) or not Alive(target) then return false end
    local cmd = mode == "repair" and CMD_REPAIR or CMD_RECLAIM
    local cur = assign[nanoID]
    if cur and not Expired(cur) then
        if cur.cmd == cmd and cur.target == target then cur.keep = keep; return true end
        if cur.prio < M.PRIO.DEFEND or (cur.prio == M.PRIO.DEFEND and cur.mode == "defend-reclaim" and mode == "repair") then return false end
    end
    SetActive(nanoID, true)
    Spring.GiveOrderToUnit(nanoID, cmd, {target}, {})
    assign[nanoID] = {prio = M.PRIO.DEFEND, cmd = cmd, target = target, mode = mode == "repair" and "defend-repair" or "defend-reclaim", keep = keep}
    return true
end

-- EAT (2026-12-23, user: "nanos auto repaire damged things so one con was trying to reclaime the lab then the nanos would repaire it. Have all the nano in
-- range just eat the lab"): EVERY finished nano of ours in reach reclaims `target` -- line, band and spine nanos alike, above every other claim but a lift
-- (EAT -0.6: just above ARMY, what is being eaten makes nothing).  Call it again about once a second until the target is gone: new nanos join, and a nano whose
-- order was replaced by something outside the broker (the stock auto-assist) gets it again.  Returns nanos on it, nanos in reach.
M.PRIO.EAT = -0.6
local nanoReach = {}
local function Reach(d)
    if nanoReach[d] == nil then
        local u = UnitDefs[d]
        nanoReach[d] = u and (u.buildSpeed or 0) > 0 and (u.speed or 0) == 0 and not u.isFactory and (u.buildDistance or 0) or false
    end
    return nanoReach[d]
end
-- PROJECT (2026-12-23, user: "make a nuke fast and on time"; games n55-n60: a silo frame took 44-305 s, with 2-17 nanos on it where 12-20 were in reach): up to `maxN` finished nanos whose
-- reach touches the target's EDGE build it, above ARMY and DEFEND, below EAT.  Called again every second or two: returns nanos on it, nanos in reach.
M.PRIO.PROJECT = -0.55
function M.BuildAll(target, maxN, each)
    local x, _, z = Spring.GetUnitPosition(target)
    if not x then return 0, 0 end
    local td = UnitDefs[Spring.GetUnitDefID(target) or -1]
    local half = td and 4 * math.min(td.xsize or 4, td.zsize or 4) or 16
    local n, near = 0, 0
    for _, nid in ipairs(Spring.GetUnitsInCylinder(x, z, 600, Spring.GetMyTeamID()) or {}) do
        local R = nid ~= target and Reach(Spring.GetUnitDefID(nid))
        if R and not Spring.GetUnitIsBeingBuilt(nid) then
            local nx, _, nz = Spring.GetUnitPosition(nid)
            if (nx - x) ^ 2 + (nz - z) ^ 2 <= (R + half - 8) ^ 2 then
                near = near + 1
                if n < (maxN or 1e9) and M.Assist(M.PRIO.PROJECT, nid, target) then n = n + 1; if each then each(nid) end end
            end
        end
    end
    return n, near
end
function M.EatAll(target)
    local x, _, z = Spring.GetUnitPosition(target)
    if not x then return 0, 0 end
    local td = UnitDefs[Spring.GetUnitDefID(target) or -1]
    local half = td and 4 * math.max(td.xsize or 4, td.zsize or 4) or 16
    local n, near, f = 0, 0, Spring.GetGameFrame()
    for _, nid in ipairs(Spring.GetUnitsInCylinder(x, z, 600, Spring.GetMyTeamID()) or {}) do
        local R = nid ~= target and Reach(Spring.GetUnitDefID(nid))
        if R and not Spring.GetUnitIsBeingBuilt(nid) then
            local nx, _, nz = Spring.GetUnitPosition(nid)
            if (nx - x) ^ 2 + (nz - z) ^ 2 <= (R + half) ^ 2 then
                near = near + 1
                if Claim(nid, M.PRIO.EAT, CMD_RECLAIM, target, "reclaim") then
                    n = n + 1
                    local a = assign[nid]
                    if not a.eatF then a.eatF = f
                    elseif f - a.eatF >= 60 and Spring.GetUnitCurrentCommand and Spring.GetUnitCurrentCommand(nid) ~= CMD_RECLAIM then
                        a.eatF = f
                        Spring.GiveOrderToUnit(nid, CMD_RECLAIM, { target }, {})
                    end
                end
            end
        end
    end
    return n, near
end

function M.Assist(prio, nanoID, target)
    return Claim(nanoID, prio, CMD_REPAIR, target, "assist")
end

function M.Guard(prio, nanoID, target)
    if M.LAB_REPAIR and IsFactory(target) then return Claim(nanoID, prio, CMD_GUARD, target, "labassist") end
    return Claim(nanoID, prio, CMD_GUARD, target, "guard")
end

-- Stop the nano building at all: clear its orders and pause it (on/off = off).  Held until Release (or a
-- higher-priority claim).
function M.Park(prio, nanoID)
    if not Alive(nanoID) then return false end
    local cur = assign[nanoID]
    local awake = prio >= 0 and HoldOn()                                -- HOLD-OFF: claimed, but left ON while both banks float
    if cur and not Expired(cur) then
        if cur.mode == "park" then
            if awake then cur.awake = true
            elseif not paused[nanoID] then SetActive(nanoID, false); cur.awake = nil end     -- re-pause if something switched it back on
            return true
        end
        if cur.prio <= prio then return false end
    end
    Spring.GiveOrderToUnit(nanoID, CMD_STOP, {}, {})
    if awake then SetActive(nanoID, true) else SetActive(nanoID, false) end
    assign[nanoID] = {prio = prio, cmd = CMD_ONOFF, target = nil, mode = "park", awake = awake or nil}
    return true
end

-- Hand the nano back to the engine's auto-assist behaviour.
function M.Release(nanoID)
    local was = paused[nanoID]
    SetActive(nanoID, true)
    if assign[nanoID] then
        assign[nanoID] = nil
        if Alive(nanoID) then Spring.GiveOrderToUnit(nanoID, CMD_STOP, {}, {}) end
        return true
    end
    return was and true or false
end

-- Is this nano switched off by the broker (a park that is not held awake)?  The engine's own GetUnitStates().active is no pause signal: in BAR it
-- read false for every nano turret of a real game (2026-12-13, global_ledger counted 504 of 504 "paused" while they built).
function M.IsPaused(nanoID) return paused[nanoID] == true end

-- What is this nano on?  Returns {prio, cmd, target, mode} or nil.
function M.Assignment(nanoID)
    local a = assign[nanoID]
    if a and Expired(a) then assign[nanoID] = nil; return nil end
    return a
end

-- True when the nano is busy with work at least as important as `prio`, i.e. when a
-- request at `prio` would be refused.
function M.IsBusy(nanoID, prio)
    local a = M.Assignment(nanoID)
    return a ~= nil and a.prio <= prio
end

function M.Count()
    local n = 0
    for _ in pairs(assign) do n = n + 1 end
    return n
end

-- Drop finished and dead assignments.  Call once per update tick, before handing
-- out new work, so freed nanos are available in the same pass.
function M.Sweep()
    for nanoID, a in pairs(assign) do
        if not Alive(nanoID) then assign[nanoID] = nil
        elseif Expired(a) then
            -- a defence job whose target is still alive (enemy out of reach, con healed): the engine would leave the nano on the order
            if a.keep and Alive(a.target) then Spring.GiveOrderToUnit(nanoID, CMD_STOP, {}, {}) end
            assign[nanoID] = nil
        end
    end
    for nanoID in pairs(paused) do
        if not Alive(nanoID) then paused[nanoID] = nil end
    end
    -- LAB_REPAIR: re-point every lab assist at the unit its lab is building now
    for nanoID, a in pairs(assign) do
        if a.mode == "labassist" then
            local b = Spring.GetUnitIsBuilding(a.target)
            if b ~= a.cur then
                a.cur = b
                if b then
                    SetActive(nanoID, true)
                    Spring.GiveOrderToUnit(nanoID, CMD_REPAIR, {b}, {})
                end
            end
        end
    end
    -- HOLD-OFF: wake every paused park when the float starts (and keep them awake), pause the still-claimed ones again when it ends
    if holdOff then
        local on = HoldOn()
        if on or holdWas then
            for nanoID, a in pairs(assign) do
                if a.mode == "park" and a.prio >= 0 then
                    if on and paused[nanoID] then SetActive(nanoID, true); a.awake = true
                    elseif not on and a.awake then SetActive(nanoID, false); a.awake = nil end
                end
            end
        end
        holdWas = on
    end
end

return M
