-- ttv_log.lua -- replay analysis widget (2026-12-16, user: "How long did it take most pounders to shoot on average ... How long does it take to
-- convert the army value we have into something useful ... Main thing to track is 'time to value' / time to pay off").  Loaded by
-- `replay_logs.py <demo> --out <dir> --log-teams "" --extra ttv_log.lua` (full view, both teams).
-- For every armed mobile unit: the frame it was finished, the first sample it had an enemy within its weapon range (reach), and the first sample
-- its first weapon was reloading (a shot).  Rows:
--   [TTV] U team name cost born reach shot died        one per unit when it dies or at the end (-1 = never)
--   [TTV] U ... kill1 kv paid                                          (+ first kill frame, value killed, frame it paid back; -1 = never)
--   [TTV] S<P|F> f team name n cost med_reach med_shot never_shot_frac med_first_kill paid_frac med_payback kill_per_cost
--        ... med_xp10 mean_xp10 xp_paid_frac   (10 x experience: damage dealt in units of its own value -- median, mean, share >= 1)
--                                                                       per unit type every 2 min (P) and at the end (F): medians in seconds,
--                                                                       units that lived >= 60 s (living ones that have not shot count as never)
--   [TTV] T<P|F> f team cost_weighted_med_shot never_shot_value_frac   per team
function widget:GetInfo()
    return { name = "MetalBot Time To Value Log", desc = "replay analysis: time from built to first reach / first shot", author = "MetalBot",
             date = "2026", license = "GNU GPL v3", layer = 0, enabled = true }
end

-- TIME TO PAY BACK (user 2026-12-16: "also do time to kill equal value or eco maybe, just first shot might not tell enough of the story since
-- you can shoot something but it could just be a scout ... Do a check of what counts as 'value'"): every kill credits the KILLER (UnitDestroyed's
-- attacker; damage is not attributed -- widgets get no attacker on UnitDamaged -- so only the killing blow counts) with the victim's VALUE, as
-- bar_framework/value_weights.lua defines it: army / defence / other (scouts, radar, mines) = cost; eco = cost + 60 s of its income (mex
-- extractsMetal x 2370 m/s, energy makers energyMake or windGenerator x 0.6, / 70); build power (cons, labs, nanos, rez bots) = 3 x cost + 60 s x
-- buildSpeed x 0.05; the commander 25000.  A unit has PAID BACK when its credited value reaches its own cost.
local EVERY = 15
local armed, rangeOf, costOf, nameOf, valueOf = {}, {}, {}, {}, {}
local U = {}        -- uid -> { team, def, born, reach, shot }
local done = {}     -- finished records
local function Echo(s) Spring.Echo("[TTV] " .. s) end
local Summary              -- defined below GameFrame (forward-declared: a later `local function` would be a nil global inside GameFrame)

function widget:Initialize()
    for id, d in pairs(UnitDefs) do
        local r = 0
        for _, w in ipairs(d.weapons or {}) do
            local wd = w.weaponDef and WeaponDefs[w.weaponDef]
            if wd and (wd.range or 0) > r and not (wd.name or ""):find("dgun") then r = wd.range end
        end
        if r > 0 and (d.speed or 0) > 0 and not d.isBuilder and not d.customParams.iscommander then armed[id] = true end
        rangeOf[id], costOf[id], nameOf[id] = r, (d.metalCost or 0) + (d.energyCost or 0) / 70, d.name
        local cost = costOf[id]
        local cp = d.customParams or {}
        local v = cost
        if cp.iscommander then v = 25000
        elseif (d.buildSpeed or 0) > 0 and (d.isBuilder or d.isFactory) then v = 3 * cost + 60 * d.buildSpeed * 0.05
        else
            local inc = (d.extractsMetal or 0) * 2370 + ((d.energyMake or 0) + (d.windGenerator or 0) * 0.6 + (d.tidalGenerator or 0)) / 70
            if inc > 0 and (d.speed or 0) == 0 then v = cost + 60 * inc end
        end
        valueOf[id] = v
    end
end

function widget:UnitFinished(uid, defID, team)
    if armed[defID] and (team == 0 or team == 1) then U[uid] = { team = team, def = defID, born = Spring.GetGameFrame() } end
end

-- DAMAGE SHARE (2026-12-17, user: "I think there is something that tracks damage share already but not 100%"): the engine's unit EXPERIENCE
-- grows with the damage a unit deals (~0.1 x damage / target max hp x target power / own power), killing blow or not; 10 x experience ~
-- damage dealt in units of its own value.  Read at death (the unit is still valid in UnitDestroyed) and for living units at each summary.
local function Exp(uid) local e = Spring.GetUnitExperience and Spring.GetUnitExperience(uid); return e or 0 end
local function Close(uid, f)
    local u = U[uid]
    if not u then return end
    u.died = f
    u.exp = Exp(uid)
    done[#done + 1] = u
    Echo(string.format("U %d %s %.0f %d %d %d %d %d %.0f %d %.4f", u.team, nameOf[u.def], costOf[u.def], u.born, u.reach or -1, u.shot or -1, f,
        u.kill1 or -1, u.kv or 0, u.paid or -1, u.exp or 0))
    U[uid] = nil
end
function widget:UnitDestroyed(uid, defID, team, attackerID, attackerDefID, attackerTeam)
    local f = Spring.GetGameFrame()
    local a = attackerID and U[attackerID]
    if a and attackerTeam ~= team and team ~= nil then
        a.kv = (a.kv or 0) + (valueOf[defID] or 0)
        a.kill1 = a.kill1 or f
        if not a.paid and a.kv >= costOf[a.def] then a.paid = f end
    end
    Close(uid, f)
end

function widget:GameFrame(f)
    if f % EVERY ~= 0 then return end
    if f % 3600 == 0 and f > 0 then Summary(f, "P") end
    for uid, u in pairs(U) do
        if not u.shot then
            if not u.reach and Spring.GetUnitNearestEnemy(uid, rangeOf[u.def], false) then u.reach = f end
            local rf = Spring.GetUnitWeaponState(uid, 1, "reloadFrame")
            if rf and rf > f then u.shot = f; u.reach = u.reach or f end
        end
    end
end

local function Median(t) if #t == 0 then return -1 end table.sort(t); return t[math.ceil(#t / 2)] end
-- the summary over finished units and the living ones (a living unit that has not shot yet counts as "not yet"), units of >= 60 s only
Summary = function(f, tag)
    local all = {}
    for _, u in ipairs(done) do all[#all + 1] = u end
    for uid, u in pairs(U) do u.exp = Exp(uid); all[#all + 1] = u end
    for team = 0, 1 do
        local by, tw, tv, nv = {}, {}, 0, 0
        for _, u in ipairs(all) do
            if u.team == team and (u.died or f) - u.born >= 1800 then
                local n = nameOf[u.def]
                local e = by[n]
                if not e then e = { n = 0, reach = {}, shot = {}, never = 0, cost = costOf[u.def], kill1 = {}, paid = {}, kv = 0, spent = 0, ex = {}, exPaid = 0 }; by[n] = e end
                e.ex[#e.ex + 1] = 10 * (u.exp or 0)
                if 10 * (u.exp or 0) >= 1 then e.exPaid = e.exPaid + 1 end
                e.n = e.n + 1
                e.kv, e.spent = e.kv + (u.kv or 0), e.spent + costOf[u.def]
                if u.kill1 then e.kill1[#e.kill1 + 1] = (u.kill1 - u.born) / 30 end
                if u.paid then e.paid[#e.paid + 1] = (u.paid - u.born) / 30 end
                if u.reach then e.reach[#e.reach + 1] = (u.reach - u.born) / 30 end
                if u.shot then
                    e.shot[#e.shot + 1] = (u.shot - u.born) / 30
                    tw[#tw + 1] = { t = (u.shot - u.born) / 30, w = costOf[u.def] }
                else e.never = e.never + 1; nv = nv + costOf[u.def] end
                tv = tv + costOf[u.def]
            end
        end
        for n, e in pairs(by) do
            local exSum = 0
            for _, x in ipairs(e.ex) do exSum = exSum + x end
            Echo(string.format("S%s %d %d %s %d %.0f %.0f %.0f %.2f %.0f %.2f %.0f %.2f %.3f %.3f %.2f", tag, f, team, n, e.n, e.cost, Median(e.reach), Median(e.shot), e.never / e.n,
                Median(e.kill1), #e.paid / e.n, Median(e.paid), e.kv / math.max(1, e.spent), Median(e.ex), exSum / math.max(1, #e.ex), e.exPaid / e.n))
        end
        table.sort(tw, function(a, b) return a.t < b.t end)
        local half, acc, wmed = 0, 0, -1
        for _, x in ipairs(tw) do half = half + x.w end
        for _, x in ipairs(tw) do acc = acc + x.w; if acc >= half / 2 then wmed = x.t; break end end
        Echo(string.format("T%s %d %d %.0f %.2f", tag, f, team, wmed, tv > 0 and nv / tv or 0))
    end
end
local summarised = false
function widget:Shutdown()
    if summarised then return end
    summarised = true
    local f = Spring.GetGameFrame()
    for uid in pairs(U) do Close(uid, f) end
    Summary(f, "F")
end
