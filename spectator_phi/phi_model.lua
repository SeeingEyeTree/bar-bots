-- spectator_phi/phi_model.lua -- live phi (bot_score.py v4) for every team in a spectated game / replay.
--
-- Used by the Spectator HUD copy (spectator_phi/gui_spectator_hud.lua). Needs FULL VIEW (a replay, or a spectator with
-- full view): it reads every team's units and resources straight from the engine, the way bot_score.py reads both
-- teams' tracker rows.
--
-- phi per team (bot_score.py score_state with score_config.json v4 weights):
--     army_value  x army_coherence x counter_coverage          (weight 1)
--   + defense_value x counter_coverage                         (weight 0.5)
--   + income_capital x economy_security                        (weight 1)
--   - value_at_risk                                            (weight 0 HERE, 1 in bot_score.py: user 2026-12-07,
--                                                               "mostly meaningless as is"; KPF 52)
-- An allyteam's phi is the sum over its teams. The definitions follow metalbot_stats_tracker.lua (roles, AA cover 800,
-- commander-near 800, groups on an 800 grid, 30 s interval averages for pull / income) and bot_score.py. Differences,
-- forced by the team game or by what a spectator has:
--   * economy_security compares ALLYTEAM armies (one player's army against the whole enemy team would crush everyone);
--   * the enemy's air share and silos are the enemy ALLYTEAM's;
--   * "friends near the commander" counts allied players' armed units too;
--   * warned_rate is not measured: its prior (0.5) is used, so value_at_risk is always x0.75;
--   * no terminal rule: a team with no units simply scores ~0.
-- Weights / params below mirror score_config.json v4; change them together.

local M = {}

M.VERSION = 4
M.P = {
    H = 60,                    -- horizon_s
    w_army = 1.0, w_def = 0.5, w_coh = 1.0, w_cov = 1.0, w_inc = 1.0, w_sec = 1.0,
    w_risk = 0.0,              -- HUD only: value at risk is left out (user 2026-12-07; bot_score.py still has 1)
    energy_per_metal = 70,
    army_em_default = 11.5,
    surplus_value = 0.25,
    coherence_floor = 0.7, coherence_min_army = 10,
    coverage_floor = 0.3,
    fac_t1_mv = 600, fac_t2_mv = 3000,
    warn_discount = 0.5, warned_prior = 0.5,
    commander_exposed_p = 0.3,
    air_prior = 0.3,
    security_k = 0.5, security_deadband = 1000,
    collapse_frac = 0.05, collapse_min = 3000,
}
local P = M.P

local AA_COVER_R = 800
local CMDR_NEAR  = 800
local GROUP_CELL = 800
local AVG_WINDOW = 30            -- samples (one per Compute call, i.e. per game-second): the tracker's 30 s interval
local STRAT_NAMES = { corsilo = "nuke", armsilo = "nuke", legsilo = "nuke",
                      corfmd = "antinuke", armamd = "antinuke", legabm = "antinuke" }

local spGetTeamUnits, spGetUnitDefID, spGetUnitPosition = Spring.GetTeamUnits, Spring.GetUnitDefID, Spring.GetUnitPosition
local spGetUnitHealth, spGetUnitIsBeingBuilt = Spring.GetUnitHealth, Spring.GetUnitIsBeingBuilt
local spGetTeamResources, spGetUnitsInCylinder = Spring.GetTeamResources, Spring.GetUnitsInCylinder
local spGetUnitAllyTeam = Spring.GetUnitAllyTeam
local min, max, floor, sqrt = math.min, math.max, math.floor, math.sqrt

-- ── unit definitions (same rules as the tracker) ────────────────────────────

local defInfo = {}   -- defID -> {role, m, e, air(canFly), hitsAir, hitsGround, aaOnly, strat, stratR, t2}

local function isCommanderDef(d)
    if d.customParams and (d.customParams.iscommander ~= nil or d.customParams.is_commander ~= nil) then return true end
    return d.name ~= nil and string.find(string.lower(d.name), "commander") ~= nil
end

local function roleOf(d)
    if isCommanderDef(d) then return "commander"
    elseif (d.extractsMetal or 0) > 0 then return "mex"
    elseif d.isFactory then return "factory"
    elseif d.isBuilder and not d.canMove then return "nano"
    elseif d.isBuilder then return "con"
    elseif (d.energyMake or 0) > 0 or (d.energyUpkeep or 0) < 0
        or (d.windGenerator or 0) > 0 or (d.tidalGenerator or 0) > 0 then return "energy"
    elseif d.canMove and d.weapons and #d.weapons > 0 then return "army"
    elseif d.canMove then return "utility"
    elseif d.weapons and #d.weapons > 0 then return "defense"
    end
    return "other"
end

local function info(defID)
    local i = defInfo[defID]
    if i then return i end
    local d = UnitDefs[defID]
    if not d then return nil end
    local air, gnd = false, false
    local strat, stratR = STRAT_NAMES[d.name], 0
    for k = 1, #(d.weapons or {}) do
        local w = d.weapons[k]
        local wd = w and w.weaponDef and WeaponDefs[w.weaponDef]
        local only = (w and w.onlyTargets) or {}
        if only.vtol then
            air = true
        else
            if not only.surface and not only.notair then air = true end
            if not (wd and wd.canAttackGround == false) then gnd = true end
        end
        if wd then
            if wd.interceptor and wd.interceptor ~= 0 then
                strat = strat or "antinuke"
                stratR = max(stratR, wd.coverageRange or wd.range or 0)
            elseif wd.targetable and wd.targetable ~= 0 then
                strat = strat or "nuke"
            end
        end
    end
    if strat == "antinuke" and stratR == 0 then stratR = 2000 end
    local tl = d.customParams and tonumber(d.customParams.techlevel) or 1
    i = { role = roleOf(d), m = d.metalCost or 0, e = d.energyCost or 0, air = d.canFly and true or false,
          bs = d.buildSpeed or 0, bdist = d.buildDistance or 0, bt = d.buildTime or 0,
          hitsAir = air, hitsGround = gnd, aaOnly = air and not gnd, strat = strat, stratR = stratR, t2 = tl >= 2 }
    defInfo[defID] = i
    return i
end

-- ── army groups (tracker groupStats: same / neighbouring 800-elmo cells) ─────

local function mainShare(pos, n)
    if n == 0 then return 0 end
    local cells, keys = {}, {}
    for i = 1, n do
        local gx, gz = floor(pos[2 * i - 1] / GROUP_CELL), floor(pos[2 * i] / GROUP_CELL)
        local k = gx * 1000 + gz
        local c = cells[k]
        if not c then c = { gx = gx, gz = gz, n = 0 }; cells[k] = c; keys[#keys + 1] = k end
        c.n = c.n + 1
    end
    local seen, biggest = {}, 0
    for _, k0 in ipairs(keys) do
        if not seen[k0] then
            local total, stack = 0, { k0 }
            seen[k0] = true
            while #stack > 0 do
                local c = cells[table.remove(stack)]
                total = total + c.n
                for dx = -1, 1 do
                    for dz = -1, 1 do
                        local k2 = (c.gx + dx) * 1000 + (c.gz + dz)
                        if cells[k2] and not seen[k2] then seen[k2] = true; stack[#stack + 1] = k2 end
                    end
                end
            end
            if total > biggest then biggest = total end
        end
    end
    return biggest / n
end

-- ── rolling eco averages (the tracker's metal_pull_avg etc.) ─────────────────

local ecoHist = {}   -- teamID -> {i, n, mp = {}, ep = {}, mi = {}, ei = {}}

local function pushAvg(teamID, mp, ep, mi, ei)
    local h = ecoHist[teamID]
    if not h then h = { i = 0, n = 0, mp = {}, ep = {}, mi = {}, ei = {} }; ecoHist[teamID] = h end
    h.i = h.i % AVG_WINDOW + 1
    h.n = min(h.n + 1, AVG_WINDOW)
    h.mp[h.i], h.ep[h.i], h.mi[h.i], h.ei[h.i] = mp, ep, mi, ei
    local a, b, c, d = 0, 0, 0, 0
    for k = 1, h.n do a, b, c, d = a + h.mp[k], b + h.ep[k], c + h.mi[k], d + h.ei[k] end
    return a / h.n, b / h.n, c / h.n, d / h.n
end

function M.Reset()
    ecoHist = {}
end

-- ── one team's raw state ─────────────────────────────────────────────────────

local function collectTeam(teamID)
    local s = { armyN = 0, armyM = 0, armyE = 0, hpSum = 0, airM = 0, pos = {},
                defN = 0, defM = 0, defE = 0,
                hitsAir = 0, hitsGround = 0,
                fac = {}, t2 = 0, aa = {}, anti = {}, silo = 0, cmdr = nil,
                facBP = 0, nanos = {}, armyBT = 0 }
    local units = spGetTeamUnits(teamID) or {}
    for k = 1, #units do
        local uid = units[k]
        local i = info(spGetUnitDefID(uid) or -1)
        if i then
            local role = i.role
            if role == "commander" then
                local x, _, z = spGetUnitPosition(uid)
                local hp, mhp = spGetUnitHealth(uid)
                if x and (not s.cmdr or (hp or 0) > s.cmdr.hpAbs) then
                    s.cmdr = { x = x, z = z, uid = uid, hpAbs = hp or 0, hp = (hp and mhp and mhp > 0) and hp / mhp or 1 }
                end
            elseif not spGetUnitIsBeingBuilt(uid) then
                if role == "factory" then
                    local x, _, z = spGetUnitPosition(uid)
                    if x then s.fac[#s.fac + 1] = { x, z } end
                    if i.t2 then s.t2 = s.t2 + 1 end
                    s.facBP = s.facBP + i.bs
                elseif role == "nano" then
                    local x, _, z = spGetUnitPosition(uid)
                    if x then s.nanos[#s.nanos + 1] = { x, z, i.bs, i.bdist } end
                elseif role == "army" or role == "defense" then
                    if i.hitsAir then
                        s.hitsAir = s.hitsAir + 1
                        local x, _, z = spGetUnitPosition(uid)
                        if x then s.aa[#s.aa + 1] = { x, z, i.aaOnly } end
                    end
                    if i.hitsGround then s.hitsGround = s.hitsGround + 1 end
                    if i.strat == "nuke" then s.silo = s.silo + 1
                    elseif i.strat == "antinuke" then
                        local x, _, z = spGetUnitPosition(uid)
                        if x then s.anti[#s.anti + 1] = { x, z, i.stratR } end
                    end
                    if role == "army" then
                        s.armyN, s.armyM, s.armyE = s.armyN + 1, s.armyM + i.m, s.armyE + i.e
                        s.armyBT = s.armyBT + i.bt
                        if i.air then s.airM = s.airM + i.m end
                        local hp, mhp = spGetUnitHealth(uid)
                        if hp and mhp and mhp > 0 then s.hpSum = s.hpSum + hp / mhp end
                        local x, _, z = spGetUnitPosition(uid)
                        if x then s.pos[#s.pos + 1] = x; s.pos[#s.pos + 1] = z end
                    else
                        s.defN, s.defM, s.defE = s.defN + 1, s.defM + i.m, s.defE + i.e
                    end
                end
            end
        end
    end
    local m, _, mp, mi = spGetTeamResources(teamID, "metal")
    local e, _, ep, ei = spGetTeamResources(teamID, "energy")
    s.metal, s.mInc, s.energy, s.eInc = m or 0, mi or 0, e or 0, ei or 0
    s.mPullAvg, s.ePullAvg, s.mIncAvg, s.eIncAvg = pushAvg(teamID, mp or 0, ep or 0, mi or 0, ei or 0)
    return s
end

local function d2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end

-- ── signals (bot_score.py) ───────────────────────────────────────────────────

local function armyFull(m, e) return m + e / P.energy_per_metal end

local function armyValue(s)
    local hp = s.armyN > 0 and s.hpSum / s.armyN or 1
    return armyFull(s.armyM, s.armyE) * hp, hp
end

local function coherence(s)
    if s.armyN < P.coherence_min_army then return 1.0 end
    return P.coherence_floor + (1 - P.coherence_floor) * mainShare(s.pos, #s.pos / 2)
end

local function coverage(s, enemyAirShare, enemyArmyN)
    local armed = s.armyN + s.defN
    if armed == 0 then return nil end
    if enemyArmyN == 0 then return 1.0 end
    local a = enemyAirShare
    local rAir, rGnd = s.hitsAir / armed, s.hitsGround / armed
    local cov = (1 - a) * min(1, rGnd / max(1 - a, 0.1)) + a * min(1, rAir / max(a, 0.1))
    return P.coverage_floor + (1 - P.coverage_floor) * cov
end

local function armyEM(s)
    if s.armyM > 0 and s.armyE > 0 then return s.armyE / s.armyM end
    return P.army_em_default
end

local function incomeCapital(s)
    local H, sv = P.H, P.surplus_value
    local avail = s.mInc + s.metal / H
    local mSide = s.mIncAvg + s.metal / H
    local spend, binding = mSide, "metal"
    if s.mPullAvg < spend then spend, binding = s.mPullAvg, "demand" end
    if s.mPullAvg > 0 and s.ePullAvg > 0 then
        local eSide = (s.eIncAvg + s.energy / H) / (s.ePullAvg / s.mPullAvg)
        if eSide < spend then spend, binding = eSide, "energy" end
    end
    spend = max(0, min(spend, avail))
    local metal = H * (spend + sv * max(0, avail - spend))
    local mix = (s.mPullAvg > 0 and s.ePullAvg > 0) and s.ePullAvg / s.mPullAvg or armyEM(s)
    local eAvail = s.eIncAvg + s.energy / H
    local eUse = min(eAvail, spend * mix)
    local energy = H * (eUse + sv * max(0, eAvail - eUse)) / P.energy_per_metal
    return metal + energy, spend, binding, avail
end

-- REPORT ONLY (not in phi; bot_score.py army_rate, simplified): army metal per second this team could turn out now --
-- the scarcest of metal, energy (/ its army's E/M) and LAB build power (labs + nanos in reach of a lab) x metal per
-- build-power-second of its army mix. Mobile cons are left out: they can build a new lab, not army.
local function armyRate(s)
    local H = P.H
    local labBP = s.facBP
    for _, n in ipairs(s.nanos) do
        local r = n[4] + 60
        for _, f in ipairs(s.fac) do
            if d2(n[1], n[2], f[1], f[2]) <= r * r then labBP = labBP + n[3]; break end
        end
    end
    local mpbp = (s.armyM > 0 and s.armyBT > 0) and s.armyM / s.armyBT or 0.064
    local sides = { metal = s.mIncAvg + s.metal / H, energy = (s.eIncAvg + s.energy / H) / armyEM(s), bp = labBP * mpbp }
    local best, bind = math.huge, "metal"
    for k, v in pairs(sides) do if v < best then best, bind = v, k end end
    return best, bind, labBP
end

local function security(own, theirs)
    if theirs >= P.collapse_min and own < P.collapse_frac * theirs then return 0.0 end
    local threat = max(0, theirs - P.security_deadband)
    local d = own + P.security_k * threat
    return d > 0 and own / d or 1.0
end

local function valueAtRisk(s, stake, enemyHasAir, enemySilo, cmdrEnemies, cmdrFriends)
    local fac = #s.fac
    local facMv = (fac - s.t2) * P.fac_t1_mv + s.t2 * P.fac_t2_mv
    local risk, airR, nukeR, cmdR = 0, 0, 0, 0
    if fac > 0 then
        local ded, anti = 0, 0
        for _, f in ipairs(s.fac) do
            for _, a in ipairs(s.aa) do
                if a[3] and d2(f[1], f[2], a[1], a[2]) <= AA_COVER_R * AA_COVER_R then ded = ded + 1; break end
            end
            for _, a in ipairs(s.anti) do
                if d2(f[1], f[2], a[1], a[2]) <= a[3] * a[3] then anti = anti + 1; break end
            end
        end
        airR = (enemyHasAir and 1 or P.air_prior) * facMv * (1 - ded / fac)
        if enemySilo then nukeR = facMv * (1 - anti / fac) end
    end
    if s.cmdr and cmdrEnemies > 0 and cmdrFriends == 0 then
        cmdR = P.commander_exposed_p * stake * (1 - 0.5 * s.cmdr.hp)
    end
    local wf = 1 - P.warn_discount * P.warned_prior
    risk = (airR + nukeR + cmdR) * wf
    return risk, cmdR > 0, airR * wf, nukeR * wf, cmdR * wf
end

-- Units near a commander: enemies (any other non-gaia allyteam) and armed friends (own allyteam, any player).
local function commanderNear(s, allyID, gaiaAlly)
    if not s.cmdr then return 0, 0 end
    local en, fr = 0, 0
    local near = spGetUnitsInCylinder(s.cmdr.x, s.cmdr.z, CMDR_NEAR) or {}
    for k = 1, #near do
        local uid = near[k]
        if uid ~= s.cmdr.uid then
            local a = spGetUnitAllyTeam(uid)
            if a and a ~= gaiaAlly then
                if a ~= allyID then
                    en = en + 1
                else
                    local i = info(spGetUnitDefID(uid) or -1)
                    if i and (i.role == "army" or i.role == "defense") then fr = fr + 1 end
                end
            end
        end
    end
    return en, fr
end

-- ── the whole game ───────────────────────────────────────────────────────────

-- allies: { [allyID] = {teamID, ...} } (no gaia). Returns
--   teams[teamID] = {phi, army, def, inc, sec, risk, coh, cov, cmdrExposed}
--   allies[allyID] = {phi, army, def, inc, sec, risk, armyFull, n}
function M.Compute(allies, gaiaAlly)
    local raw, allyArmy, allyAirM, allyArmyN, allySilo = {}, {}, {}, {}, {}
    for allyID, teams in pairs(allies) do
        allyArmy[allyID], allyAirM[allyID], allyArmyN[allyID], allySilo[allyID] = 0, 0, 0, 0
        for _, t in ipairs(teams) do
            local s = collectTeam(t)
            raw[t] = s
            allyArmy[allyID] = allyArmy[allyID] + armyFull(s.armyM, s.armyE)
            allyAirM[allyID] = allyAirM[allyID] + s.airM
            allyArmyN[allyID] = allyArmyN[allyID] + s.armyN
            allySilo[allyID] = allySilo[allyID] + s.silo
        end
    end
    local out = { teams = {}, allies = {} }
    for allyID, teams in pairs(allies) do
        -- the enemy = every other allyteam together
        local eArmy, eAirM, eArmyM, eArmyN, eSilo = 0, 0, 0, 0, 0
        for a2, ts in pairs(allies) do
            if a2 ~= allyID then
                eArmy, eAirM, eArmyN, eSilo = eArmy + allyArmy[a2], eAirM + allyAirM[a2], eArmyN + allyArmyN[a2], eSilo + allySilo[a2]
                for _, t in ipairs(ts) do eArmyM = eArmyM + raw[t].armyM end
            end
        end
        local airShare = eArmyM > 0 and eAirM / eArmyM or 0
        local sec = security(allyArmy[allyID], eArmy)
        local A = { phi = 0, army = 0, def = 0, inc = 0, sec = sec, risk = 0, rAir = 0, rNuke = 0, rCmd = 0, labs = 0,
                    armyRaw = 0, defRaw = 0, incRaw = 0, mInc = 0, spend = 0, avail = 0, bank = 0, mPull = 0, armyRate = 0,
                    labBP = 0, binding = {}, armyBind = {}, cmdrExposed = 0, enemyArmyFull = eArmy, armyFull = allyArmy[allyID],
                    n = #teams, enemyAir = airShare }
        for _, t in ipairs(teams) do
            local s = raw[t]
            local av = armyValue(s)
            local dv = armyFull(s.defM, s.defE)
            local inc, spend, binding, avail = incomeCapital(s)
            local aRate, aBind, labBP = armyRate(s)
            local coh = coherence(s)
            local cov = coverage(s, airShare, eArmyN) or 1.0
            local covM = 1 + P.w_cov * (cov - 1)
            local armyT = P.w_army * av * (1 + P.w_coh * (coh - 1)) * covM
            local defT = P.w_def * dv * covM
            local incT = P.w_inc * inc * (1 + P.w_sec * (sec - 1))
            local en, fr = commanderNear(s, allyID, gaiaAlly)
            local risk, exposed, rAir, rNuke, rCmd = valueAtRisk(s, av + dv + inc, airShare > 0, eSilo > 0, en, fr)
            risk = P.w_risk * risk
            local phi = armyT + defT + incT - risk
            out.teams[t] = { phi = phi, army = armyT, def = defT, inc = incT, risk = risk, coh = coh, cov = cov,
                             sec = sec, cmdrExposed = exposed, mInc = s.mIncAvg,
                             armyRaw = av, defRaw = dv, incRaw = inc, spend = spend, avail = avail, binding = binding,
                             mPull = s.mPullAvg, bank = s.metal, rAir = rAir, rNuke = rNuke, rCmd = rCmd,
                             labs = #s.fac, armyRate = aRate, armyBind = aBind, labBP = labBP }
            A.phi, A.army, A.def, A.inc, A.risk = A.phi + phi, A.army + armyT, A.def + defT, A.inc + incT, A.risk + risk
            A.rAir, A.rNuke, A.rCmd, A.labs = A.rAir + rAir, A.rNuke + rNuke, A.rCmd + rCmd, A.labs + #s.fac
            A.armyRaw, A.defRaw, A.incRaw = A.armyRaw + av, A.defRaw + dv, A.incRaw + inc
            A.mInc, A.spend, A.avail, A.bank, A.mPull = A.mInc + s.mIncAvg, A.spend + spend, A.avail + avail, A.bank + s.metal, A.mPull + s.mPullAvg
            A.armyRate, A.labBP = A.armyRate + aRate, A.labBP + labBP
            A.binding[binding] = (A.binding[binding] or 0) + 1
            A.armyBind[aBind] = (A.armyBind[aBind] or 0) + 1
            if exposed then A.cmdrExposed = A.cmdrExposed + 1 end
        end
        out.allies[allyID] = A
    end
    return out
end

-- One [PHI] infolog row (spectator_phi/phi_log.py reads it).
function M.LogRow(res, frame)
    local parts = {}
    for _, allyID in ipairs(Spring.GetAllyTeamList()) do
        local A = res.allies[allyID]
        if A then
            parts[#parts + 1] = string.format(
                "a%d=%.0f army=%.0f def=%.0f eco=%.0f sec=%.2f risk=%.0f army_full=%.0f r_air=%.0f r_nuke=%.0f r_cmd=%.0f labs=%d "
                .. "inc=%.1f spend=%.1f pull=%.1f bank=%.0f army_rate=%.1f lab_bp=%.0f",
                allyID, A.phi, A.army, A.def, A.inc, A.sec, A.risk, A.armyFull, A.rAir, A.rNuke, A.rCmd, A.labs,
                A.mInc, A.spend, A.mPull, A.bank, A.armyRate, A.labBP)
        end
    end
    local teams = {}
    for teamID, T in pairs(res.teams) do teams[#teams + 1] = string.format("%d:%.0f", teamID, T.phi) end
    table.sort(teams)
    return string.format("[PHI] f=%d v=%d %s teams=%s", frame, M.VERSION, table.concat(parts, " | "), table.concat(teams, ","))
end

return M
