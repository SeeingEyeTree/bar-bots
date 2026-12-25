-- bar_framework/shot_share.lua -- slow heavy missiles, one share each (user 2026-12-23: "they all locked on to the same target and over killed it ... think
-- about over kill with banishers so the shots don't get wasted"; questions #130).
-- A Banisher missile is 1,000 damage every 7.5 s.  Left alone, units side by side pick the same nearest enemy: in the user's replay four Banishers put 18
-- missiles into 6 Brutes (2,000 hp, two missiles each) and 10 of them were fired at a Brute that already had its two in the air.
--   * every shooter that is loaded or will be within LEAD frames gets a target; the worth of a target is the damage it can still take (hp less the missiles in
--     the air and the ones just given out) as a share of its cost, more for a kill, for others within the splash, and for the near ones
--   * a doomed target is only worth something when there is nothing else
--   * the target is a SET_TARGET (the unit goes on moving); it is only sent when it changes
-- O(loaded shooters x enemies in reach) per step.  S = M.New(cfg); S.Step(frame, uids)
local M = {}
-- OWN = k (nil = off; 2026-12-23, games n47-n54: 9-32k metal of our own army a game killed by our own Banishers, Brutes that had closed in on the target): the blast (65, half the
-- damage at its edge) hurts ours too, so our own health in it (a missile's flight wider: OWN_PAD) counts k times against the target.  Every shot a loss -> the unit holds its fire.
-- COM = V (nil = off; 2026-12-24, #266, the user's Blitz game 13:16-13:40: their commander stood 15 s within 750-850 of five Banishers and not one aimed at him.  He was on radar and
-- seen only for moments; the health of a unit that is only on radar is not known, and what has no health was left out): he counts V metal and, unseen, his last known health.
M.CFG = { OWN_PAD = 30, LEAD = 45, REACH = 120, KILL = 1.5, SPLASH = 0.5, NEAR = 0.5, KEEP = 1.2, ARMED = 2, SLACK = 15 }
local CMD_SET_TARGET = 34923
local pos, defOf, health = Spring.GetUnitPosition, Spring.GetUnitDefID, Spring.GetUnitHealth

local info = {}
local function Info(uid)
    local id = defOf(uid)
    if not id then return nil end
    local k = info[id]
    if k == nil then
        local best = false
        for i, w in ipairs(UnitDefs[id].weapons or {}) do
            local d = WeaponDefs and WeaponDefs[w.weaponDef]
            local dmg = d and d.damages and (d.damages[0] or d.damages[1]) or 0
            if d and (d.range or 0) > 0 and (not best or dmg > best.dmg) then
                best = { i = i, dmg = dmg, r = d.range, aoe = d.damageAreaOfEffect or 0, v = math.max(1, d.projectilespeed or 24) }
            end
        end
        k = best; info[id] = k
    end
    return k
end

function M.New(cfg)
    local C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(type(cfg) == "table" and cfg or {}) do C[k] = v end
    local S = { shots = 0, dup = 0, given = 0, held = 0, com = 0 }
    local comHp = {}
    local st, air = {}, {}                              -- st[uid] = { rl, tg }; air = missiles on the way { t, dmg, arr }
    function S.Step(frame, uids)
        local pend, n = {}, 0
        for i = 1, #air do local a = air[i]; if a.arr > frame then n = n + 1; air[n] = a; pend[a.t] = (pend[a.t] or 0) + a.dmg end end
        for i = #air, n + 1, -1 do air[i] = nil end
        local my = Spring.GetMyAllyTeamID and Spring.GetMyAllyTeamID()
        local ready, foes = {}, {}
        for _, uid in ipairs(uids) do
            local k = Info(uid)
            local x, _, z = pos(uid)
            if k and x then
                local u = st[uid]
                if not u then u = {}; st[uid] = u end
                u.f = frame
                my = S.ally or my
                local rl = Spring.GetUnitWeaponState(uid, k.i, "reloadState") or 0
                if u.rl and rl > u.rl + 30 then             -- it has fired: at what its weapon is on, else at what it was given
                    local kind, _, t = nil, nil, nil
                    if Spring.GetUnitWeaponTarget then kind, _, t = Spring.GetUnitWeaponTarget(uid, k.i) end
                    t = (kind == 1 and type(t) == "number" and t) or u.tg
                    local ex, _, ez = nil, nil, nil
                    if t then ex, _, ez = pos(t) end
                    S.shots = S.shots + 1
                    if t and comHp[t] then S.com = S.com + 1 end
                    if ex then
                        if (pend[t] or 0) >= (health(t) or 1e9) then S.dup = S.dup + 1 end
                        air[#air + 1] = { t = t, dmg = k.dmg, arr = frame + math.sqrt((ex - x) ^ 2 + (ez - z) ^ 2) / k.v + C.SLACK }
                        pend[t] = (pend[t] or 0) + k.dmg
                    end
                    u.tg = nil
                end
                u.rl = rl
                if rl - frame <= C.LEAD then ready[#ready + 1] = { uid = uid, u = u, k = k, x = x, z = z } end
            end
        end
        for _, s in ipairs(ready) do
            local best, bw
            for _, e in ipairs(Spring.GetUnitsInCylinder(s.x, s.z, s.k.r + C.REACH, Spring.ENEMY_UNITS or -4) or {}) do
                local f = foes[e]
                if f == nil then
                    f = false
                    if Spring.GetUnitAllyTeam(e) ~= my then
                        local hp, mhp = health(e)
                        local ex, _, ez = pos(e)
                        local d = UnitDefs[defOf(e) or -1]
                        local com = C.COM and d and d.customParams and d.customParams.iscommander
                        if com then
                            if hp then comHp[e] = hp else hp, mhp = comHp[e] or d.health or 3700, d.health or 3700; comHp[e] = hp end
                        end
                        if hp and ex and d then
                            f = { hp = hp, mhp = math.max(1, mhp or hp), x = ex, z = ez, c = com and C.COM or (d.metalCost or 100) * (#(d.weapons or {}) > 0 and C.ARMED or 1) }
                        end
                    end
                    foes[e] = f
                end
                if f then
                    if C.OWN and not f.own then              -- ours in the blast (once per target and step)
                        f.own = 0
                        for _, q in ipairs(Spring.GetUnitsInCylinder(f.x, f.z, s.k.aoe + C.OWN_PAD) or {}) do
                            if Spring.GetUnitAllyTeam(q) == my then
                                local d = UnitDefs[defOf(q) or -1]
                                local hp, mhp = health(q)
                                if d and d.customParams and d.customParams.iscommander then f.own = f.own + 1e6      -- (never on our commander: game n59 ended 15:23 by our own missile)
                                elseif d and hp and not d.canFly then f.own = f.own + math.min(0.75 * s.k.dmg, hp) / math.max(1, mhp or hp) * (d.metalCost or 100) end
                            end
                        end
                    end
                    if not f.near then                       -- worth of the others its splash reaches (once per target and step)
                        f.near = 0
                        if s.k.aoe > 48 then
                            for _, q in ipairs(Spring.GetUnitsInCylinder(f.x, f.z, s.k.aoe, Spring.ENEMY_UNITS or -4) or {}) do
                                if q ~= e and Spring.GetUnitAllyTeam(q) ~= my then
                                    local d = UnitDefs[defOf(q) or -1]
                                    local hp, mhp = health(q)
                                    if d and hp then f.near = f.near + math.min(0.5 * s.k.dmg, hp) / math.max(1, mhp or hp) * (d.metalCost or 100) end
                                end
                            end
                        end
                    end
                    local left = f.hp - (pend[e] or 0)
                    local w
                    if left <= 0 then w = 0.02 * f.c
                    else w = math.min(s.k.dmg, left) / f.mhp * f.c * (s.k.dmg >= left and C.KILL or 1) + C.SPLASH * f.near end
                    local d = math.sqrt((f.x - s.x) ^ 2 + (f.z - s.z) ^ 2)
                    w = w * (1 + C.NEAR * (1 - d / (s.k.r + C.REACH)))
                    if d > s.k.r then w = 0.3 * w end                -- (not in reach yet)
                    if s.u.tg == e then w = w * C.KEEP end
                    if C.OWN then w = w - C.OWN * f.own end
                    if not bw or w > bw then best, bw = e, w end
                end
            end
            if C.OWN then
                local hold = best ~= nil and bw < 0
                if hold then
                    best = nil
                    if not s.u.hold then S.held = S.held + 1; Spring.GiveOrderToUnit(s.uid, 34924, {}, {}); s.u.tg = nil end      -- CMD_UNIT_CANCEL_TARGET
                end
                if hold ~= (s.u.hold or false) then s.u.hold = hold; Spring.GiveOrderToUnit(s.uid, CMD.FIRE_STATE or 45, { hold and 0 or 2 }, {}) end
            end
            if best then
                pend[best] = (pend[best] or 0) + s.k.dmg
                if s.u.tg ~= best then
                    s.u.tg = best; S.given = S.given + 1
                    Spring.GiveOrderToUnit(s.uid, CMD_SET_TARGET, { best }, {})
                end
            end
        end
        if frame % 1800 < 8 then for uid, u in pairs(st) do if frame - (u.f or 0) > 900 then st[uid] = nil end end end
    end
    return S
end
return M
