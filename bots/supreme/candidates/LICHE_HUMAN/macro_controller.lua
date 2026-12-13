-- LICHE_HUMAN (2026-12-11): the 2-Liche rush as rules a PERSON can follow -- fixed groups, triggers you can see, no bank juggling.
-- User 2026-12-11: "make a human executable build, with simpler rules to follow. It can be a little slower ... Just rules with check points
-- so a person can do it."  This widget plays exactly the rules below and nothing else, so its time is what the rules give.
-- Spawns: the 8 commanders in a ring beside a mex trio (spawns.json, as LICHE_RUSH_MEX).  The card: knowledge/bots/liche_rush_2026-12-11.md.
--
--   1. 0:00          the commander nearest each of the 3 mexes builds it; the other 5 build the T1 air plant in the middle together
--   2. T1 plant up   queue 1 air con; the 5 assist the plant
--   3. air con out   the 5 reclaim the T1 plant; the air con builds the T2 air plant on that spot
--   4. T2 placed     1 commander (group P) + the air con assist the T2 plant; everyone else (S) builds solars, packed, nearest first
--                    ENERGY BAR FULL -> one more solar builder joins the T2 plant (keeps it there)
--                    METAL BELOW 600 (first time) -> no more new solars, ever; S joins the T2 plant
--   5. T2 plant up   queue 2 Liches (all helpers guard the plant); 2 of S (group R): whenever METAL IS EMPTY (and energy is not), each
--                    reclaims its nearest solar, else helps the plant
-- Two games: the 2nd Liche at 2:52 both times (LICHE_RUSH_MEX 2:47-2:49).
-- No builder priorities, no counting solars, no watching the energy bank.

function widget:GetInfo()
    return { name = "Macro Controller", desc = "LICHE_HUMAN: the Liche rush as simple rules", author = "", date = "2026",
             license = "GNU GPL, v3 or later", layer = 0, enabled = true }
end

local CFG = {
    P_SIZE    = 1,       -- commanders that assist the T2 plant from the start (rules v1 had 3 / 4: 3:14 / 3:23, energy-starved anyway)
    SOLAR_UNTIL_M = 600, -- S builds solars until metal first drops below this (then never again)
    FULL_E    = 300,     -- "the energy bar is full": within this of the cap -> one more S commander joins P (at most every 3 s)
    R_SIZE    = 2,       -- commanders that reclaim solars in the Liche phase
    EMPTY_M   = 50,      -- "metal is empty"
    EMPTY_E   = 1000,    -- "energy is not" (bank above this)
    SITE_R    = 250,     -- solars this far from where a commander stands (a few steps; 175 = no walking left builders idle)
    LAT_A     = { 48, 32 }, LAT_B = { 32, -48 },   -- the packed solar pattern (a frame blocks |dx| + |dz| < 80)
    GRACE     = 45,
}

local CMD_REPAIR, CMD_GUARD, CMD_RECLAIM, CMD_STOP = CMD.REPAIR, CMD.GUARD, CMD.RECLAIM, CMD.STOP
local D, team, C, startF = {}, nil, nil, nil
local coms, group, job = {}, {}, {}      -- group[u] = "mex"|"plant"|"P"|"S"|"R"; job[u] = { kind, ... , f }
local phase = "start"
local ap, ca, aap
local sites, mexSpots = {}, {}
local solarUnits, frames = {}, {}
local nSolars, nReclaimed, liches = 0, 0, 0
local miles = {}

local function Echo(s) Spring.Echo("[LICHE] " .. s) end
local function Clock(f) return string.format("%d:%02d", math.floor(f / 1800), math.floor(f / 30) % 60) end
local function D2(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return dx * dx + dz * dz end
local function Valid(u) return u and Spring.ValidUnitID(u) and not Spring.GetUnitIsDead(u) end
local function Res(k) local c, s, p, i = Spring.GetTeamResources(team, k); return c or 0, s or 1, p or 0, i or 0 end
local function Build(u, def, x, z, opts) Spring.GiveOrderToUnit(u, -def, { x, Spring.GetGroundHeight(x, z) or 0, z, 0 }, opts or {}) end
local function First(u) local q = Spring.GetUnitCommands(u, 1); return q and q[1] end
local function Milestone(what, f)
    if miles[what] then return end
    miles[what] = f
    Echo(string.format("MILESTONE %s frame %d game %s", what, f, Clock(f)))
end

local function MakeSites()
    local spots = {}
    for _, u in ipairs(coms) do local x, _, z = Spring.GetUnitPosition(u); spots[#spots + 1] = { x = x, z = z } end
    for i = -12, 12 do
        for k = -12, 12 do
            local dx, dz = i * CFG.LAT_A[1] + k * CFG.LAT_B[1], i * CFG.LAT_A[2] + k * CFG.LAT_B[2]
            local x, z = C.x + dx, C.z + dz
            local ok = math.max(0, math.abs(dx) - 72) + math.max(0, math.abs(dz) - 72) >= 48       -- the plants' square
            for _, ms in ipairs(mexSpots) do
                if math.max(0, math.abs(x - ms.x) - 32) + math.max(0, math.abs(z - ms.z) - 32) < 48 then ok = false end
            end
            local reach = false
            for _, sp in ipairs(spots) do
                local d2 = D2(x, z, sp.x, sp.z)
                if d2 < 72 * 72 then ok = false end
                if d2 <= CFG.SITE_R * CFG.SITE_R then reach = true end
            end
            if ok and reach and #(Spring.GetFeaturesInCylinder(x, z, 56) or {}) == 0
                and Spring.TestBuildOrder(D.solar, x, Spring.GetGroundHeight(x, z) or 0, z, 0) > 0 then
                sites[#sites + 1] = { x = x, z = z }
            end
        end
    end
end

local function Init(f)
    team = Spring.GetMyTeamID()
    for _, n in ipairs({ "armap", "armca", "armaap", "armliche", "armsolar", "armmex" }) do D[n] = UnitDefNames[n].id end
    D.ap, D.ca, D.aap, D.liche, D.solar, D.mex = D.armap, D.armca, D.armaap, D.armliche, D.armsolar, D.armmex
    local sx, sz = 0, 0
    for _, u in ipairs(Spring.GetTeamUnits(team) or {}) do
        local cp = UnitDefs[Spring.GetUnitDefID(u)].customParams
        if cp and cp.iscommander then
            coms[#coms + 1] = u
            local x, _, z = Spring.GetUnitPosition(u)
            sx, sz = sx + x, sz + z
        end
    end
    if #coms == 0 then return false end
    C = { x = math.floor(sx / #coms / 16 + 0.5) * 16, z = math.floor(sz / #coms / 16 + 0.5) * 16 }
    local gr, cand = Spring.GetGameRulesParam, {}
    for i = 1, gr("mex_count") or 0 do
        local x, z = gr("mex_x" .. i), gr("mex_z" .. i)
        if x and z and (Spring.GetGroundHeight(x, z) or 0) > 0 then cand[#cand + 1] = { x = x, z = z, d = D2(x, z, C.x, C.z) } end
    end
    table.sort(cand, function(a, b) return a.d < b.d end)
    for i = 1, math.min(3, #cand) do mexSpots[i] = cand[i] end
    MakeSites()
    startF = f
    local m, ms = Res("metal")
    Echo(string.format("init frame %d: %d commanders, centre %d,%d, %d solar sites, metal %.0f/%.0f, P %d R %d", f, #coms, C.x, C.z,
        #sites, m, ms, CFG.P_SIZE, CFG.R_SIZE))
    return true
end

-- a commander's job is over when its order is gone from the queue (after the order lag) or its target is gone
local function JobOver(u, f)
    local j = job[u]
    if not j then return true end
    if f - j.f < CFG.GRACE then return false end
    local q = First(u)
    if j.kind == "solar" then return not q or (q.id ~= -D.solar and q.id ~= CMD_REPAIR) end
    if j.kind == "reclaim" then return not Valid(j.target) or not q or q.id ~= CMD_RECLAIM end
    return not q
end

local function NextSolar(u, f)
    local ux, _, uz = Spring.GetUnitPosition(u)
    local best, bd
    for fu in pairs(frames) do                       -- a half-built solar nobody works on first (rule: finish what is started)
        local busy = false
        for _, j in pairs(job) do if j.frame == fu then busy = true end end
        local x, _, z = Spring.GetUnitPosition(fu)
        local d = D2(ux, uz, x, z)
        if not busy and d <= CFG.SITE_R * CFG.SITE_R and (not bd or d < bd) then best, bd = { frame = fu }, d end
    end
    if best then
        Spring.GiveOrderToUnit(u, CMD_REPAIR, { best.frame }, {})
        job[u] = { kind = "solar", frame = best.frame, f = f }
        return true
    end
    for _, s in ipairs(sites) do
        if not s.taken then
            local d = D2(ux, uz, s.x, s.z)
            if d <= CFG.SITE_R * CFG.SITE_R and (not bd or d < bd) then best, bd = s, d end
        end
    end
    if not best then return false end
    best.taken = true
    Build(u, D.solar, best.x, best.z)
    job[u] = { kind = "solar", f = f }
    return true
end

local solarsStopped, lastMove = false, -1e9
local function Tick(f)
    local m = Res("metal")
    local e, es = Res("energy")
    if not solarsStopped and m < CFG.SOLAR_UNTIL_M then
        solarsStopped = true
        Echo("solars stopped at " .. Clock(f) .. " (metal below " .. CFG.SOLAR_UNTIL_M .. ")")
    end
    -- rule: energy bar full -> one more solar builder onto the T2 plant
    if e > es - CFG.FULL_E and f - lastMove > 90 and Valid(aap) then
        for _, u in ipairs(coms) do
            if group[u] == "S" then
                group[u] = "P"; job[u] = nil; lastMove = f
                Echo("energy full at " .. Clock(f) .. ": one more commander on the T2 plant")
                break
            end
        end
    end
    for _, u in ipairs(coms) do
        if Valid(u) and JobOver(u, f) then
            job[u] = nil
            local g = group[u]
            if (g == "S" or g == "R") and not solarsStopped then
                NextSolar(u, f)                              -- S (and R) build solars until metal is low
            elseif g == "R" and phase == "liche" and m < CFG.EMPTY_M and e > CFG.EMPTY_E then
                -- metal empty -> reclaim the nearest solar
                local ux, _, uz = Spring.GetUnitPosition(u)
                local best, bd
                for su in pairs(solarUnits) do
                    local taken = false
                    for _, j in pairs(job) do if j.target == su then taken = true end end
                    local x, _, z = Spring.GetUnitPosition(su)
                    local d = D2(ux, uz, x, z)
                    if not taken and (not bd or d < bd) then best, bd = su, d end
                end
                if best then
                    Spring.GiveOrderToUnit(u, CMD_RECLAIM, { best }, {})
                    job[u] = { kind = "reclaim", target = best, f = f }
                end
            end
            if not job[u] and Valid(aap) and (g == "P" or solarsStopped) then
                Spring.GiveOrderToUnit(u, phase == "liche" and CMD_GUARD or CMD_REPAIR, { aap }, {})
                job[u] = { kind = "assist", f = f }
            end
        end
    end
    -- R: while assisting, drop it the moment metal is empty (rule 5 is checked every tick)
    if phase == "liche" and solarsStopped and m < CFG.EMPTY_M and e > CFG.EMPTY_E then
        for _, u in ipairs(coms) do
            if group[u] == "R" and job[u] and job[u].kind == "assist" then job[u] = nil end
        end
    end
end

local function Row(f)
    local m, ms, _, mi = Res("metal")
    local e, es, _, ei = Res("energy")
    local n = { P = 0, S = 0, R = 0 }
    for _, u in ipairs(coms) do if group[u] and n[group[u]] then n[group[u]] = n[group[u]] + 1 end end
    Echo(string.format("row t=%s phase=%s m=%.0f/%.0f +%.1f e=%.0f/%.0f +%.0f solars=%d reclaimed=%d liches=%d", Clock(f), phase, m, ms, mi,
        e, es, ei, nSolars, nReclaimed, liches))
end

function widget:GameFrame(f)
    if phase == "start" then
        if f < 2 or not Init(f) then return end
        -- rule 1
        local free = {}
        for _, u in ipairs(coms) do free[u] = true end
        for _, ms in ipairs(mexSpots) do
            local best, bd
            for u in pairs(free) do
                local x, _, z = Spring.GetUnitPosition(u)
                local d = D2(x, z, ms.x, ms.z)
                if not bd or d < bd then best, bd = u, d end
            end
            free[best] = nil
            group[best] = "mex"
            Build(best, D.mex, ms.x, ms.z)
            job[best] = { kind = "mex", f = f }
        end
        local lead
        for _, u in ipairs(coms) do
            if free[u] then
                group[u] = "plant"
                if not lead then lead = u; Build(u, D.ap, C.x, C.z) else Spring.GiveOrderToUnit(u, CMD_GUARD, { lead }, {}) end
                job[u] = { kind = "plant", f = f }
            end
        end
        phase = "ap"
        Row(f)
        return
    end
    if phase == "done" then return end
    if f % 10 == 0 then
        if phase == "aap_wait" and not Valid(ap) and Valid(ca) then
            Build(ca, D.aap, C.x, C.z)
            phase = "aap_place"
        end
        if phase ~= "ap" then Tick(f) end
    end
    if f % 150 == 0 then Row(f) end
end

function widget:UnitCreated(u, def, t, builder)
    if t ~= team then return end
    if def == D.aap then
        aap = u
        phase = "aap"
        Milestone("armaap_started", Spring.GetGameFrame())
        for _, c in ipairs(coms) do job[c] = nil end           -- everyone to their group's work (Tick)
    elseif def == D.solar then
        frames[u] = true
        if builder and job[builder] and job[builder].kind == "solar" then job[builder].frame = u end
    end
end

function widget:UnitFinished(u, def, t)
    if t ~= team then return end
    local f = Spring.GetGameFrame()
    if def == D.mex then
        Milestone("mex", f)
    elseif def == D.ap then
        ap = u
        Milestone("armap_done", f)
        Spring.GiveOrderToUnit(u, -D.ca, {}, {})                  -- rule 2
        for _, c in ipairs(coms) do
            if group[c] == "plant" then Spring.GiveOrderToUnit(c, CMD_GUARD, { u }, {}) end
        end
    elseif def == D.ca and not ca then
        ca = u
        Milestone("armca_done", f)
        -- rule 3: the plant commanders eat the T1 plant; groups for rule 4: P = P_SIZE of them, S = the rest (and the mex builders)
        local n = 0
        for _, c in ipairs(coms) do
            if group[c] == "plant" then
                Spring.GiveOrderToUnit(c, CMD_RECLAIM, { ap }, {})
                n = n + 1
                group[c] = n <= CFG.P_SIZE and "P" or "S"
            else
                group[c] = "S"
            end
        end
        local r = 0
        for _, c in ipairs(coms) do if group[c] == "S" and r < CFG.R_SIZE then group[c] = "R"; r = r + 1 end end
        phase = "aap_wait"
    elseif def == D.aap then
        Milestone("armaap_done", f)
        Spring.GiveOrderToUnit(u, -D.liche, {}, {})              -- rule 5
        Spring.GiveOrderToUnit(u, -D.liche, {}, {})
        if Valid(ca) then Spring.GiveOrderToUnit(ca, CMD_GUARD, { u }, {}) end
        phase = "liche"
        for _, c in ipairs(coms) do
            if job[c] and job[c].kind ~= "solar" then job[c] = nil end     -- REPAIR -> GUARD the plant (Tick)
        end
    elseif def == D.solar then
        frames[u] = nil
        solarUnits[u] = true
        nSolars = nSolars + 1
    elseif def == D.liche then
        liches = liches + 1
        Milestone("liche" .. liches, f)
        if liches >= 2 then
            phase = "done"
            Echo(string.format("DONE 2 liches frame %d game %s solars built %d reclaimed %d", f, Clock(f), nSolars, nReclaimed))
            for _, c in ipairs(coms) do if Valid(c) then Spring.GiveOrderToUnit(c, CMD_STOP, {}, {}) end end
            Row(f)
        end
    end
end

function widget:UnitDestroyed(u, def, t)
    if t ~= team then return end
    if def == D.solar then
        if solarUnits[u] then solarUnits[u] = nil; nReclaimed = nReclaimed + 1 end
        frames[u] = nil
    end
end
