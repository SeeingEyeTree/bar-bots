-- bar_framework/spots/army/dgun.lua  (2026-12-12, BANSHEE_DROP: step aside from D-gun shots, only as far as needed)
-- User: "You can track the dgun projectile and have only the ones that will step back only a tiny bit. I steped back almost nothing. You can
-- have the cycles be fast since the game has few units."  The user's first Banshee wave (replay 2026-12-11_19-36, 0:33-1:05) killed 3 winds
-- right under a commander: the laser was taken (~37 hp/s), single Banshees stepped ~120 sideways and went straight back on the attack queue.
-- Every DODGE_EVERY frames (A.Dodge from the runtime), around each enemy commander seen in the last FRESH_S: every D-gun projectile (a
-- commander's manual-fire weapon) is a straight line p + v t.  Each of our mobile units near it whose path (q + w t) comes within
-- HIT_R (the shot's aoe / 2 + the unit's radius + PAD) of the shot before the shot has flown MAX_FLIGHT, and soon enough to matter, gets a MOVE
-- sideways (perpendicular to the shot, on the side it already is) by exactly the missing distance + STEP_PAD, with its own command queue
-- re-queued behind it (shift): it is back on its job the moment it has stepped.  A unit dodges a projectile once.
-- Rows: "[ARMY] dodge <kind> <uid> shot <pid> from <owner> miss <d> -> step <s> in <t>f" and "[ARMY] dgun_seen ..." (first sighting each shot).
local M = {}

M.CFG = {
    ON          = true,
    DODGE_EVERY = 3,       -- frames (runtime: n % this == 1)
    FRESH_S     = 20,      -- enemy commanders seen this recently are watched
    BOX         = 700,     -- projectiles looked for within this of a watched commander
    NEAR        = 700,     -- our units within this of a shot are tested
    MAX_FLIGHT  = 45,      -- frames of shot flight predicted
    PAD         = 16,
    STEP_PAD    = 30,
    MIN_STEP    = 40,
    QUEUE_N     = 8,       -- commands re-queued behind the step
    KINDS       = nil,     -- nil = every army kind and our commanders; or a set of kinds
    LOG         = true,
}

local function D(ax, az, bx, bz) local dx, dz = ax - bx, az - bz; return math.sqrt(dx * dx + dz * dz) end

function M.New(A)
    local C, S = M.CFG, A.S
    local G = { shots = {}, dodged = {}, n = 0 }
    -- the commanders' D-gun weapon defs: aoe and flight speed
    local DG = {}
    for _, d in pairs(UnitDefs) do
        if d.customParams and d.customParams.iscommander then
            for _, w in ipairs(d.weapons or {}) do
                local wd = w.weaponDef and WeaponDefs[w.weaponDef]
                if wd and (wd.manualFire or (wd.customParams and wd.customParams.manualfire)) then
                    DG[w.weaponDef] = { aoe = wd.damageAreaOfEffect or 32, speed = wd.projectilespeed or 10, range = wd.range or 250, name = wd.name }
                end
            end
        end
    end
    do
        local p = {}
        for id, w in pairs(DG) do p[#p + 1] = string.format("%s(%d) aoe %.0f speed %.1f range %.0f", w.name, id, w.aoe, w.speed, w.range) end
        A.Log("dgun defs " .. table.concat(p, " | "))
    end

    local radius = {}
    local function rad(def)
        local r = radius[def]
        if not r then local d = UnitDefs[def]; r = (d and (d.radius or d.collisionVolumeScales and 20)) or 20; radius[def] = r end
        return r
    end

    -- our units that may dodge
    local function movers()
        local out = {}
        for u, info in pairs(A.units) do
            if (not C.KINDS or C.KINDS[info.kind]) and A.Valid(u) then out[#out + 1] = u end
        end
        for _, u in ipairs(Spring.GetTeamUnits(S.team) or {}) do
            local d = Spring.GetUnitDefID(u)
            if d and UnitDefs[d].customParams and UnitDefs[d].customParams.iscommander and not A.units[u] then out[#out + 1] = u end
        end
        return out
    end

    local function requeue(u, cmds)
        local n = 0
        for _, c in ipairs(cmds or {}) do
            if n >= C.QUEUE_N then break end
            local id = c.id
            if id and id ~= CMD.STOP and id ~= CMD.WAIT then
                local opts = { "shift" }
                if c.options and c.options.alt then opts[#opts + 1] = "alt" end
                if c.options and c.options.ctrl then opts[#opts + 1] = "ctrl" end
                Spring.GiveOrderToUnit(u, id, c.params or {}, opts)
                n = n + 1
            end
        end
    end

    function G.Dodge(f)
        if not C.ON or not A.intel then return end
        -- shots around watched commanders
        local seen = {}
        for _, r in pairs(A.intel.coms) do
            if not r.prior and r.x and f - (r.f or 0) <= C.FRESH_S * 30 then
                local list = Spring.GetProjectilesInRectangle(r.x - C.BOX, r.z - C.BOX, r.x + C.BOX, r.z + C.BOX) or {}
                for _, pid in ipairs(list) do
                    if not seen[pid] then
                        local wd = Spring.GetProjectileDefID(pid)
                        local w = wd and DG[wd]
                        if w then
                            local owner = Spring.GetProjectileOwnerID(pid)
                            local ally = owner and Spring.GetUnitAllyTeam(owner)
                            if not ally or ally ~= A.ally then
                                local px, _, pz = Spring.GetProjectilePosition(pid)
                                local vx, _, vz = Spring.GetProjectileVelocity(pid)
                                if px and vx then seen[pid] = { x = px, z = pz, vx = vx, vz = vz, w = w, owner = owner } end
                            end
                        end
                    end
                end
            end
        end
        for pid, s in pairs(seen) do
            if not G.shots[pid] then
                G.shots[pid] = f; G.n = G.n + 1
                if C.LOG then A.Log(string.format("dgun_seen %d from %s at %.0f,%.0f v %.1f,%.1f %s", pid, tostring(s.owner), s.x, s.z, s.vx, s.vz, A.Clock(f))) end
            end
        end
        if next(seen) == nil then
            for pid, f0 in pairs(G.shots) do if f - f0 > 150 then G.shots[pid] = nil end end
            return
        end
        local us = movers()
        for pid, s in pairs(seen) do
            local sp = math.sqrt(s.vx * s.vx + s.vz * s.vz)
            if sp > 0.1 then
                local nx, nz = -s.vz / sp, s.vx / sp           -- unit normal to the shot
                for _, u in ipairs(us) do
                    local key = u .. ":" .. pid
                    if not G.dodged[key] and not Spring.GetUnitTransporter(u) then
                        local qx, _, qz = Spring.GetUnitPosition(u)
                        if qx and D(qx, qz, s.x, s.z) < C.NEAR then
                            local wx, _, wz = Spring.GetUnitVelocity(u)
                            wx, wz = wx or 0, wz or 0
                            -- relative motion r(t) = (q - p) + (w - v) t; closest approach over 0..MAX_FLIGHT
                            local rx, rz = qx - s.x, qz - s.z
                            local dvx, dvz = wx - s.vx, wz - s.vz
                            local dd = dvx * dvx + dvz * dvz
                            local t = dd > 1e-6 and -(rx * dvx + rz * dvz) / dd or 0
                            if t > 0 and t <= C.MAX_FLIGHT then
                                local cx, cz = rx + dvx * t, rz + dvz * t
                                local miss = math.sqrt(cx * cx + cz * cz)
                                local hitR = s.w.aoe / 2 + rad(Spring.GetUnitDefID(u)) + C.PAD
                                if miss < hitR then
                                    -- sideways, on the side the unit is already on
                                    local side = (cx * nx + cz * nz) >= 0 and 1 or -1
                                    local lat = math.abs(cx * nx + cz * nz)
                                    local step = math.max(C.MIN_STEP, hitR - lat + C.STEP_PAD)
                                    local tx, tz = qx + nx * side * step, qz + nz * side * step
                                    local cmds = Spring.GetUnitCommands(u, C.QUEUE_N)
                                    Spring.GiveOrderToUnit(u, CMD.MOVE, { tx, A.Ground(tx, tz), tz }, {})
                                    requeue(u, cmds)
                                    G.dodged[key] = f
                                    G.count = (G.count or 0) + 1
                                    if C.LOG then
                                        local info = A.units[u]
                                        A.Log(string.format("dodge %s %d shot %d from %s miss %.0f / %.0f -> step %.0f in %.0ff %s", info and info.kind or "com", u, pid,
                                            tostring(s.owner), miss, hitR, step, t, A.Clock(f)))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        for k, f0 in pairs(G.dodged) do if f - f0 > 150 then G.dodged[k] = nil end end
    end

    return G
end

return M
