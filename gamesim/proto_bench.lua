-- gamesim/proto_bench.lua -- time the prototype core from LuaJIT with the JIT off (as eco_sim runs), through FFI.
-- Called by: python -c "..." (see knowledge/game_sim.md); LIB = path to libproto.so, N = units per team.
local ffi = require("ffi")
ffi.cdef[[
void gs_seed(uint32_t s);
void gs_def(int id, float hp, float speed, float radius, float sight, float range, float reload, float dmg, float aoe, float vel, float spread);
int gs_add(int def, int team, float x, float z);
int gs_step(int frame);
int gs_alive_team(int team);
float gs_x(int i); float gs_z(int i); float gs_hp(int i);
int gs_visible(int team, float x, float z);
]]
local C = ffi.load(LIB)
C.gs_seed(SEED or 1)
-- three rough T1 archetypes: raider, riot (splash), artillery (slow shell, splash)
local H = HPX or 1
C.gs_def(0, 700 * H, 90, 10, 500, 230, 1.0, 60, 8, 600, 0.04)
C.gs_def(1, 1500 * H, 50, 14, 450, 300, 1.6, 120, 64, 450, 0.06)
C.gs_def(2, 900 * H, 45, 14, 400, 900, 3.0, 220, 96, 330, 0.03)
local function blob(team, cx, cz)
    for i = 0, N - 1 do
        local k = i % 3
        C.gs_add(k, team, cx + (i % 60) * 24, cz + math.floor(i / 60) * 24)
    end
end
blob(0, 3000, 3000); blob(1, 3000, 5600)
local t0 = os.clock()
local frames, alive = FRAMES, 0
local queries = 0
for f = 1, frames do
    alive = C.gs_step(f)
    if QUERY and f % 3 == 0 then           -- a bot reading every unit's position every 3rd frame
        for i = 0, 2 * N - 1 do local x = C.gs_x(i) + C.gs_z(i); queries = queries + 1 end
    end
end
local secs = os.clock() - t0
return string.format("N=%d per team, %d frames: %.2f s core (%.0f frames/s, %.2f us/unit-frame), alive end %d (team0 %d, team1 %d), queries %d",
    N, frames, secs, frames / secs, secs / frames / (2 * N) * 1e6, alive, C.gs_alive_team(0), C.gs_alive_team(1), queries)
