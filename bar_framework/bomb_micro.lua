-- bar_framework/bomb_micro.lua -- one bomber, one pass: approach, ATTACK, stop micro, leave
-- (2026-12-22, user: "Stop micro is just give the bomber a stop comand right as the bombs drop so they drop closer toghter"; study 2026-12-22_bomber_stop_micro)
--
-- The Whirlwind drops 5 bombs, 8 frames apart, at ~6.5 elmos/frame: a line ~200 long with its MIDDLE on the target, so one building gets ~2.3 of the 5.
-- A STOP that ARRIVES ARRIVE frames after the first bomb and is held HOLD frames brakes the plane (0.09 elmos/frame each frame), and bombs 3, 4 and 5 all fall on
-- that middle.  Two things it needs: HOLD FIRE (on fire at will an idle bomber attacks again by itself and never brakes) and land-when-idle.
-- Orders take ~25 frames in a real game, so the STOP is sent before the first bomb falls: the release distance is REL_V x speed + REL_0 (replay + arena).
--
-- AIM: with the STOP the bombs land at -122, -60, -70, -71, 3 along the flight line (0 = the point attacked; arena, from cruise speed), so it attacks AIM past the
-- target and the bunch falls on it.  At cruise without a stop: -128, -66, -3, 59, 122 -- a mex of a row gets ~2.3 bombs' worth and lives with 10-150 hp
-- (game 20261222_223432 and the user's own pass without a stop: 0 dead).  Braking before the drop instead does not work: it speeds up again as they fall.
--
--   local B = BM.New{ cfg = {...} }
--   B:Go(uid, x, z, { hx, hz = flight direction over the target (nil = straight from where it is), stop = true, ox, oz = where to fly after the pass (nil = straight on), or exit(x, z, vx, vz, frame) -> ox, oz })
--      via = { { x, z }, ... }: flown through first (B:Via(uid, list) changes it on the way, B:OnWay(uid) = still before the run-up)
--   B:Hold(uid, frame) hold fire, checked every 2 s: a bomber never picks its own target
--   B:Step(frame)      every frame;   B:Busy(uid)  a pass is on;   B:Drop(uid)  forget it;   B.lag  frames an order takes (measured)
local M = {}
M.CFG = {
    ARRIVE = 12, HOLD = 28,          -- the STOP reaches it this long after its first bomb; the MOVE away this long after the STOP
                                     -- (16 until 2026-12-24; arena bsweep, all directions: 183 of 184 passes pile up at a ~8 frame order delay with 16, 139 of 139 with 12; at
                                     -- a jumpy 10-20 frames 84% with 16, 93% with 12)
    REL_V = 66.6, REL_0 = 45,        -- where it lets go: distance to the target = REL_V x speed + REL_0
    LAG0 = 15,                       -- the order delay assumed until one is measured
    RUNUP = 950,                     -- with a flight direction: line up this far before the target
    VIA_R = 380,                     -- a point of the route is passed this near (an order is ~150 elmos late)
    LINED = 260,                     -- ... and start the run once this near that point
    OUT = 1100,                      -- fly on this far after the pass
    TIMEOUT = 1500,
    AIM = 100,                       -- with a stop: attack this far past the target
}
local sqrt, max, min = math.sqrt, math.max, math.min
local CMD_STOP, CMD_MOVE, CMD_ATTACK, CMD_FIRE = 0, 10, 20, 45
local function Dist(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
local function Gy(x, z) return Spring.GetGroundHeight(x, z) or 0 end

function M.New(o)
    local C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(o and o.cfg or {}) do C[k] = v end
    local B = { run = {}, lag = C.LAG0, C = C, set = {}, log = o and o.log, opp = o and o.opp }      -- opp: bomb_opp.lua, bombs on the way in
    return setmetatable(B, { __index = M })
end

local function Order(B, r, uid, cmd, p, frame)
    Spring.GiveOrderToUnit(uid, cmd, p, {})
    r.sentCmd, r.sentF = cmd, frame
end

function M:Go(uid, x, z, o)
    o = o or {}
    self:Hold(uid)
    self.run[uid] = { x = x, z = z, hx = o.hx, hz = o.hz, stop = o.stop, exit = o.exit, ox = o.ox, oz = o.oz, via = o.via, st = "new" }
end
-- (user 2026-12-23: "A bomber was trying to bomb grunts ... always have it on hold fire": it used to be set only at the first pass, so a new or waiting one attacked by itself)
function M:Hold(uid, frame)
    local s = self.set[uid]
    if s and (not frame or frame - s < 60) then return end
    if s and Spring.GetUnitStates then
        local st = Spring.GetUnitStates(uid)
        local fs = type(st) == "table" and st.firestate or type(st) == "number" and st or nil
        self.set[uid] = frame
        if fs == 0 or fs == nil then return end
        Spring.Echo(string.format("[BP2] bomber %d was on fire state %d: hold fire again", uid, fs))
    end
    self.set[uid] = frame or Spring.GetGameFrame()
    Spring.GiveOrderToUnit(uid, CMD_FIRE, { 0 }, {})
    if CMD and CMD.IDLEMODE then Spring.GiveOrderToUnit(uid, CMD.IDLEMODE, { 1 }, {}) end
end
function M:OnWay(uid) local r = self.run[uid]; return r ~= nil and r.st == "via" end
function M:Via(uid, l) local r = self.run[uid]; if r and r.st == "via" and l and l[1] then r.via, r.vi, r.vo = l, 1, nil end end
function M:Busy(uid) return self.run[uid] ~= nil end
function M:Pending(uid) local r = self.run[uid]; return r ~= nil and not r.drop and (r.st == "via" or r.st == "line" or r.st == "run") end      -- not dropped yet
function M:Running(uid) local r = self.run[uid]; return r ~= nil and r.st == "run" end
function M:Drop(uid) self.run[uid] = nil; if self.opp then self.opp:Forget(uid) end end

function M:Step(frame)
    local C = self.C
    for uid, r in pairs(self.run) do
        local x, _, z = Spring.GetUnitPosition(uid)
        if not x or (r.f0 and frame - r.f0 > C.TIMEOUT) then self.run[uid] = nil
        else
            r.f0 = r.f0 or frame
            local vx, _, vz = Spring.GetUnitVelocity(uid)
            vx, vz = vx or 0, vz or 0
            local v = max(0.1, sqrt(vx * vx + vz * vz))
            local d = Dist(x, z, r.x, r.z)
            local rl = Spring.GetUnitWeaponState and Spring.GetUnitWeaponState(uid, 1, "reloadState") or 0
            -- how long an order takes: from sending it to it being the unit's current one
            if r.sentCmd and r.sentCmd ~= CMD_STOP and Spring.GetUnitCurrentCommand and Spring.GetUnitCurrentCommand(uid) == r.sentCmd then
                if r.sentF and frame > r.sentF and r.sentCmd ~= r.wasCmd then self.lag = self.lag + 0.3 * (min(60, frame - r.sentF) - self.lag) end
                r.wasCmd, r.sentCmd = r.sentCmd, nil
            end
            if r.st == "new" then
                if r.stop then                                         -- (AIM)
                    local hx, hz = r.hx, r.hz
                    if not hx then local e = max(1, d); hx, hz = (r.x - x) / e, (r.z - z) / e end
                    r.x, r.z = r.x + hx * C.AIM, r.z + hz * C.AIM
                end
                r.wasCmd = Spring.GetUnitCurrentCommand and Spring.GetUnitCurrentCommand(uid)
                if r.via and r.via[1] then r.st, r.vi = "via", 1 else r.st = "go" end
            end
            if r.st == "via" then
                local p = r.via[r.vi]
                while p and Dist(x, z, p.x, p.z) < C.VIA_R do r.vi = r.vi + 1; p = r.via[r.vi]; r.vo = nil end
                r.f0 = frame                                           -- (TIMEOUT is for the pass, not the way)
                local left, qx, qz = 0, x, z
                if p and self.opp then
                    for k = r.vi, #r.via do local w = r.via[k]; left = left + Dist(qx, qz, w.x, w.z); qx, qz = w.x, w.z end
                    left = left + Dist(qx, qz, r.x, r.z)
                end
                if p and self.opp and self.opp:Step(uid, frame, left, function() r.vo = nil end) then
                    -- (on a drop beside its way)
                elseif not p then r.st = "go"
                elseif not r.vo then r.vo = true; Order(self, r, uid, CMD_MOVE, { p.x, Gy(p.x, p.z), p.z }, frame) end
            end
            if r.st == "go" then
                if r.hx then
                    r.ax, r.az = r.x - r.hx * C.RUNUP, r.z - r.hz * C.RUNUP
                    r.st = "line"
                    Order(self, r, uid, CMD_MOVE, { r.ax, Gy(r.ax, r.az), r.az }, frame)
                else r.st = "run"; Order(self, r, uid, CMD_ATTACK, { r.x, Gy(r.x, r.z), r.z }, frame) end
            elseif r.st == "line" then
                -- at the run-up point, or already lined up on the way
                local along = (r.x - x) * r.hx + (r.z - z) * r.hz
                local side = math.abs(-(r.x - x) * r.hz + (r.z - z) * r.hx)
                local facing = (vx * r.hx + vz * r.hz) / v
                if Dist(x, z, r.ax, r.az) < C.LINED or (along > 650 and side < 60 and facing > 0.95) then
                    r.st = "run"; Order(self, r, uid, CMD_ATTACK, { r.x, Gy(r.x, r.z), r.z }, frame)
                end
            elseif r.st == "run" then
                if r.rl and rl > r.rl + 5 then r.drop = frame; r.vd, r.dd = v, d end
                if r.drop and not r.stop then r.st = "salvo"
                elseif r.stop then
                    local ttd = r.drop and (r.drop - frame) or (d - (C.REL_V * v + C.REL_0)) / v
                    local closing = ((r.x - x) * vx + (r.z - z) * vz) / (v * max(d, 1)) > 0.99 and v > 6.8      -- (slow or still turning: it does not let go when predicted)
                    if (r.drop or (closing and rl <= frame + max(0, ttd))) and ttd + C.ARRIVE <= self.lag then
                        r.st = "stopped"; r.stopF = frame; Order(self, r, uid, CMD_STOP, {}, frame)
                    end
                end
            elseif r.st == "stopped" then
                if not r.drop and r.rl and rl > r.rl + 5 then r.drop = frame; r.vd, r.dd = v, d end
                if frame - r.stopF >= C.HOLD then
                    r.st = "out"
                    if not r.drop and frame - r.stopF < 60 then r.miss = true end
                end
            elseif r.st == "salvo" then
                if frame - r.drop >= 40 then r.st = "out" end
            end
            if r.st == "out" then
                if r.exit then r.ox, r.oz = r.exit(x, z, vx, vz, frame) end
                local ox, oz = r.ox or x + vx / v * C.OUT, r.oz or z + vz / v * C.OUT
                Order(self, r, uid, CMD_MOVE, { ox, Gy(ox, oz), oz }, frame)
                if self.log then self.log(uid, r, frame) end
                self.run[uid] = nil
            else r.rl = rl end
        end
    end
end

return M
