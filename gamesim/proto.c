/* gamesim/proto.c -- speed prototype for game_sim's combat core (phase 0).  Not the real core: one weapon per unit,
 * no orders, units walk at the nearest enemy and shoot.  Measures what the full loop costs at the unit cap.
 *
 * Per frame: target acquisition (every 3 frames, uniform grid search) -> move -> fire -> projectile arrivals (delayed
 * damage, miss by target speed x flight time vs radius, splash) -> deaths; every 15 frames a per-team LOS grid.
 * Struct-of-arrays, slot order, one integer RNG: a seed repeats exactly.
 *
 *     cc -O2 -shared -fPIC -o gamesim/libproto.so gamesim/proto.c -lm      (loaded from LuaJIT by gamesim/proto_bench.lua)
 */
#include <math.h>
#include <stdint.h>
#include <string.h>

#define MAXU 8192
#define MAP 12288.0f
#define CELL 256
#define GN 48                         /* MAP / CELL buckets a side */
#define LOSC 32
#define LN 384                        /* MAP / LOSC LOS cells a side */
#define MAXP 65536

typedef struct { float range, reload, dmg, aoe, vel, spread; } Weap;
typedef struct { float hp, speed, radius, sight; Weap w; } Def;

static float ux[MAXU], uz[MAXU], uvx[MAXU], uvz[MAXU], uhp[MAXU], urel[MAXU];
static int udef[MAXU], uteam[MAXU], utgt[MAXU], ualive[MAXU], unext[MAXU];
static int n_units;
static Def defs[64];
static int head[2][GN * GN];      /* per team: an enemy search never walks our own blob */
static uint8_t los[2][LN * LN];
static uint32_t rng = 1;

static float frand(void) { rng = (uint32_t)(((uint64_t)rng * 48271u) % 2147483647u); return (float)rng / 2147483647.0f; }

/* projectiles: arrive at frame `at`, aimed at a point; hit whatever is within aoe then */
static struct { int at, team; float x, z, dmg, aoe; } proj[MAXP];
static int np;

void gs_seed(uint32_t s) { rng = s ? s : 1; }
void gs_def(int id, float hp, float speed, float radius, float sight, float range, float reload, float dmg, float aoe,
            float vel, float spread) {
    Def d = { hp, speed, radius, sight, { range, reload, dmg, aoe, vel, spread } };
    defs[id] = d;
}
int gs_add(int def, int team, float x, float z) {
    if (n_units >= MAXU) return -1;
    int i = n_units++;
    ux[i] = x; uz[i] = z; uvx[i] = uvz[i] = 0; uhp[i] = defs[def].hp; urel[i] = frand() * defs[def].w.reload;
    udef[i] = def; uteam[i] = team; utgt[i] = -1; ualive[i] = 1;
    return i;
}
static int cellof(float x, float z) {
    int cx = (int)(x / CELL), cz = (int)(z / CELL);
    cx = cx < 0 ? 0 : cx >= GN ? GN - 1 : cx;
    cz = cz < 0 ? 0 : cz >= GN ? GN - 1 : cz;
    return cz * GN + cx;
}
static void rebuild_grid(void) {
    for (int t = 0; t < 2; t++) for (int c = 0; c < GN * GN; c++) head[t][c] = -1;
    for (int i = n_units - 1; i >= 0; i--)
        if (ualive[i]) { int c = cellof(ux[i], uz[i]); unext[i] = head[uteam[i]][c]; head[uteam[i]][c] = i; }
}
/* nearest living enemy within r: rings of buckets outward, stop once a ring cannot beat the best found */
static int nearest_enemy(int i, float r) {
    int *h = head[1 - uteam[i]], best = -1;
    float bd = r * r;
    int cx = (int)(ux[i] / CELL), cz = (int)(uz[i] / CELL), rc = (int)(r / CELL) + 1;
    for (int ring = 0; ring <= rc; ring++) {
        float inner = (ring - 1) * (float)CELL;
        if (best >= 0 && inner > 0 && inner * inner > bd) break;
        for (int z = cz - ring; z <= cz + ring; z++) {
            if (z < 0 || z >= GN) continue;
            int edge = (z == cz - ring || z == cz + ring);
            for (int x = cx - ring; x <= cx + ring; x += edge ? 1 : 2 * ring) {
                if (x >= 0 && x < GN)
                    for (int j = h[z * GN + x]; j >= 0; j = unext[j]) {
                        float dx = ux[j] - ux[i], dz = uz[j] - uz[i], d = dx * dx + dz * dz;
                        if (d < bd || (d == bd && j < best)) { bd = d; best = j; }
                    }
                if (ring == 0) break;
            }
        }
    }
    return best;
}
static void update_los(void) {
    memset(los, 0, sizeof los);
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i]) continue;
        float s = defs[udef[i]].sight;
        int r = (int)(s / LOSC), cx = (int)(ux[i] / LOSC), cz = (int)(uz[i] / LOSC);
        uint8_t *g = los[uteam[i]];
        for (int z = cz - r; z <= cz + r; z++) {
            if (z < 0 || z >= LN) continue;
            int dz = z - cz, w = (int)sqrtf((float)(r * r - dz * dz));
            int x0 = cx - w < 0 ? 0 : cx - w, x1 = cx + w >= LN ? LN - 1 : cx + w;
            memset(g + z * LN + x0, 1, (size_t)(x1 - x0 + 1));
        }
    }
}
int gs_visible(int team, float x, float z) { int cx = (int)(x / LOSC), cz = (int)(z / LOSC); if (cx < 0 || cz < 0 || cx >= LN || cz >= LN) return 0; return los[team][cz * LN + cx]; }

int gs_step(int frame) {
    const float dt = 1.0f / 30.0f;
    rebuild_grid();
    if (frame % 3 == 0)
        for (int i = 0; i < n_units; i++)
            if (ualive[i]) {
                int t = utgt[i];
                float rr = defs[udef[i]].w.range;
                int keep = t >= 0 && ualive[t] && (frame % 30 != (i % 10) * 3 ||
                           (ux[t] - ux[i]) * (ux[t] - ux[i]) + (uz[t] - uz[i]) * (uz[t] - uz[i]) <= rr * rr);
                if (!keep) utgt[i] = nearest_enemy(i, 3000.0f);
            }
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i]) continue;
        Def *d = &defs[udef[i]];
        int t = utgt[i];
        uvx[i] = uvz[i] = 0;
        if (t < 0 || !ualive[t]) continue;
        float dx = ux[t] - ux[i], dz = uz[t] - uz[i], dist = sqrtf(dx * dx + dz * dz);
        if (dist > d->w.range * 0.9f) { uvx[i] = dx / dist * d->speed; uvz[i] = dz / dist * d->speed; }
        urel[i] -= dt;
        if (dist <= d->w.range && urel[i] <= 0 && np < MAXP) {
            urel[i] += d->w.reload;
            float tof = d->w.vel > 0 ? dist / d->w.vel : 0;
            /* aim where it is now: a mover is gone by speed x flight time; spread adds a random error */
            float ax = ux[t] + (frand() - 0.5f) * d->w.spread * dist, az = uz[t] + (frand() - 0.5f) * d->w.spread * dist;
            proj[np].at = frame + (int)(tof * 30.0f); proj[np].team = uteam[i];
            proj[np].x = ax; proj[np].z = az; proj[np].dmg = d->w.dmg; proj[np].aoe = d->w.aoe; np++;
        }
    }
    for (int i = 0; i < n_units; i++) if (ualive[i]) { ux[i] += uvx[i] * dt; uz[i] += uvz[i] * dt; }
    /* arrivals: every projectile due now hits units within aoe + their radius */
    int k = 0;
    for (int p = 0; p < np; p++) {
        if (proj[p].at > frame) { proj[k++] = proj[p]; continue; }
        float r = proj[p].aoe;
        int cx = (int)(proj[p].x / CELL), cz = (int)(proj[p].z / CELL);
        for (int z = cz - 1; z <= cz + 1; z++) {
            if (z < 0 || z >= GN) continue;
            for (int x = cx - 1; x <= cx + 1; x++) {
                if (x < 0 || x >= GN) continue;
                for (int j = head[1 - proj[p].team][z * GN + x]; j >= 0; j = unext[j]) {
                    if (!ualive[j]) continue;
                    float dx = ux[j] - proj[p].x, dz = uz[j] - proj[p].z, rr = r + defs[udef[j]].radius;
                    if (dx * dx + dz * dz <= rr * rr) uhp[j] -= proj[p].dmg;
                }
            }
        }
    }
    np = k;
    int alive = 0;
    for (int i = 0; i < n_units; i++) if (ualive[i]) { if (uhp[i] <= 0) ualive[i] = 0; else alive++; }
    if (frame % 15 == 0) update_los();
    return alive;
}
int gs_alive_team(int team) { int n = 0; for (int i = 0; i < n_units; i++) n += ualive[i] && uteam[i] == team; return n; }
float gs_x(int i) { return ux[i]; }
float gs_z(int i) { return uz[i]; }
float gs_hp(int i) { return ualive[i] ? uhp[i] : 0; }
