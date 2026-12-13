-- gamesim/core.lua -- LuaJIT FFI binding of gamesim/core.c for the game runner (ecosim/game_runner.lua).
--   local C = dofile(root .. "gamesim/core.lua")(dllPath)
--   C.reset(seed, 12288, 12288); C.def(id, u, weapons, explosions) ...
-- The layouts of the float arrays are core.c's U_* / W_* enums; gamesim/core.py builds them (Defs.table()).
local ffi = require("ffi")

ffi.cdef [[
void gs_reset(uint32_t seed, int w, int h);
void gs_knob(int k, float v);
void gs_def_unit(int id, const float *u);
void gs_def_weapon(int id, int slot, const float *w, const float *dmg);
void gs_def_explosion(int id, int which, const float *p, const float *dmg);
int gs_spawn(int def, int team, float x, float z, float heading);
void gs_order(int i, int cmd, float x, float z, int tgt);
void gs_states(int i, int fire, int move);
void gs_place(int i, float x, float z, float vx, float vz);
void gs_teleport(int i, float x, float z);
void gs_flags(int i, int f);
void gs_set_hp(int i, float hp);
void gs_set_target(int i, int t);
int gs_stunned(int i);
int gs_vis(int team, int i);
int gs_pos_vis(int team, int kind, float x, float z);
void gs_remove(int i, int selfd);
int gs_events(int *kind, int *a, int *b, int *team, float *v, int max);
void gs_unit(int i, float *o);
int gs_count(void);
int gs_deaths(int *out, int *ks, int max);
void gs_game_mode(int on);
void gs_step(int frames);
]]

return function(path)
    local L = ffi.load(path)
    local M = { L = L }
    local o = ffi.new("float[16]")
    local EVN = 8192
    local ek, ea, eb, et, ev = ffi.new("int[?]", EVN), ffi.new("int[?]", EVN), ffi.new("int[?]", EVN), ffi.new("int[?]", EVN), ffi.new("float[?]", EVN)
    local dq, dk = ffi.new("int[?]", EVN), ffi.new("int[?]", EVN)

    local function farr(t, n)
        local a = ffi.new("float[?]", n or #t)
        for i = 1, #t do a[i - 1] = t[i] end
        return a
    end
    M.KNOBS = { SPRAY = 0, SPLASH = 1, SPACING = 2, SEP = 3, AIR_TURN = 4, GRAVITY = 5, FF = 6, STOP_FRAC = 7, ENGAGE_PAD = 8,
                LEAD_ERR = 9, LINE = 10, UNIT_H = 11, BLOCK = 12, AIR_PASS = 13, PATH_FF = 14, MUZZLE = 15, BEAM_SPREAD = 16,
                SIDESTEP = 17, EMP_DECLINE = 18, LOS_EVERY = 19, AIR_HIT = 20, BADAIR_HIT = 21 }
    M.STOP, M.MOVE, M.FIGHT, M.ATTACK, M.PATROL = 0, 1, 2, 3, 4
    M.F_HIDDEN, M.F_INERT, M.F_EXT = 1, 2, 4

    function M.reset(seed, w, h) L.gs_reset(seed, w, h); L.gs_game_mode(1) end
    function M.knob(name, v) local k = M.KNOBS[name]; if k then L.gs_knob(k, v) end end
    -- d = {id, u = {...}, w = {{wf, dmg}, ...}, ex = {{p, dmg}, {p, dmg}}} (core.py Defs.table)
    function M.def(d)
        L.gs_def_unit(d.id, farr(d.u))
        for k, w in ipairs(d.w or {}) do L.gs_def_weapon(d.id, k - 1, farr(w[1]), farr(w[2], 16)) end
        for k, e in ipairs(d.ex or {}) do L.gs_def_explosion(d.id, k - 1, farr(e[1], 4), farr(e[2], 16)) end
    end
    M.spawn = L.gs_spawn
    M.order = L.gs_order
    M.states = L.gs_states
    M.place = L.gs_place
    M.teleport = L.gs_teleport
    M.flags = L.gs_flags
    M.set_hp = L.gs_set_hp
    M.set_target = L.gs_set_target
    M.stunned = function(i) return L.gs_stunned(i) ~= 0 end
    M.vis = L.gs_vis
    M.pos_vis = L.gs_pos_vis
    M.remove = L.gs_remove
    M.step = L.gs_step
    -- x, z, vx, vz, hp, maxhp, alive, team, def, para, heading, cmd, engage, dealt
    function M.unit(i)
        L.gs_unit(i, o)
        return o
    end
    -- events: calls f(kind, a, b, team, v) for each; kind 1 damage (a target, b attacker, team = paralyzer, v = damage),
    -- 2 / 3 entered / left LOS, 4 / 5 entered / left radar (a unit, team the observer)
    function M.events(f)
        while true do
            local n = L.gs_events(ek, ea, eb, et, ev, EVN)
            for k = 0, n - 1 do f(ek[k], ea[k], eb[k], et[k], ev[k]) end
            if n < EVN then return end
        end
    end
    function M.deaths(f)
        while true do
            local n = L.gs_deaths(dq, dk, EVN)
            for k = 0, n - 1 do f(dq[k], dk[k]) end
            if n < EVN then return end
        end
    end
    return M
end
