/* gamesim/core.c -- game_sim's combat core: units, movement, weapons, damage (phase 1).
 *
 * Grown from proto.c: struct-of-arrays, per-team bucket grid, ring search, slot-order loops, one Park-Miller RNG, so a
 * seed repeats exactly.  Defs come from gamesim/defs.json through gamesim/core.py (Python, ctypes) or gamesim/core.lua
 * (LuaJIT FFI): unit and weapon defs are passed as float arrays, the layouts are the U_* / W_* enums below.
 *
 * Per frame: bucket grid -> engage targets (FIGHT / ATTACK, every 3rd frame per unit) -> steering + movement +
 * separation -> weapons (reload, salvo, auto-target, fire) -> projectile arrivals (damage by armour class, splash with
 * edge falloff, paralysis) -> deaths.
 *
 * Hit model: every shot aims at the target's position led by its velocity over the flight time, the lead scaled as the
 * engine does: mix(predictSpeedMod, 1, predictBoost) with predictSpeedMod uniform in [0, 2] for a unit with no experience
 * (CWeapon::GetLeadVec), so slow shells at a moving target miss by up to speed x flight time; plus a random error of distance x (sprayAngle + accuracy, or movingAccuracy while the shooter
 * moves) inside a disc.  Hitscan weapons land the same frame; projectiles land at the aim point after their flight time,
 * so a target that turns, stops or is pushed in between is missed by that much against its radius.  A shot that is not
 * aimed at the sky collides with the first enemy along its path (the engine's projectile collision): flat shots (rockets,
 * lasers, beams) anywhere on the line, arcing shells only where their height along the arc is below the unit's, so a
 * shot into a blob rarely misses everything.  Friends are in the path too (PATH_FF): a shot from the back of a blob hits the
 * friend in front of it, as in the real arena, where 40 Rockos lost 22 of their own to their rockets against aircraft-only AA.
 * BLOCK (on; user 2026-12-13: "units try not to shoot if their projectile will hit a friendly unit") stops a unit firing
 * when a friend is on the line at that moment; it then keeps moving to find a line (ublock).  So friendly hits come only from
 * friends that walk into a slow shot's path while it flies.  Tracking missiles
 * land on the target.  Bombs fall from the plane's position along its velocity.
 *
 * Game mode (game_sim.py run): ecosim/world.lua owns the economy, builders, buildings, factories and transports; this core
 * owns combat.  Every unit has a slot here.  Flags: HIDDEN (carried in a transport: not in the grid), INERT (an unfinished
 * frame: can be shot, does not move or fire), EXT (moved by world.lua -- builders, transports -- gs_place sets its position
 * and velocity).  Per team LOS (sightDistance), air LOS (airSightDistance, for aircraft) and radar grids, updated every
 * LOS_EVERY frames, give each unit's visibility to each team (engine bits: 1 LOS, 2 radar, 4 seen in LOS, 8 radar since)
 * and enter / leave events.  Paralysis is the engine rule: stunned while paralyze damage > max hp; it decays by max hp /
 * EMP_DECLINE per second and is capped at max hp x (1 + paralyzeTime / EMP_DECLINE).  Units explode when they die (their
 * deathExplosion; selfDExplosion on a self-destruct; aircraft at ground level, where they crash).
 *
 * Build: python gamesim/build.py   (MSVC cl on Windows, cc elsewhere)
 */
#include <math.h>
#include <stdint.h>
#include <string.h>

#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API __attribute__((visibility("default")))
#endif

#define MAXU 32768
#define MAXD 1024                 /* unit defs */
#define MAXW 6                    /* weapons per unit */
#define NARM 16                   /* armour classes */
#define CELL 128
#define GMAX 128                  /* buckets a side at most (12288 / 128 = 96) */
#define MAXP 131072               /* pending impacts */
#define PI 3.14159265f

enum { U_HP, U_SPEED, U_ACC, U_DEC, U_TURN, U_RADIUS, U_SIGHT, U_AIRSIGHT, U_RADAR, U_FLY, U_HOVER, U_ALT, U_ARMOR,
       U_STATIC, U_NWEAP, U_COST, U_N };
enum { W_RANGE, W_RELOAD, W_SALVO, W_SALVO_DELAY, W_PROJ, W_AOE, W_EDGE, W_SPEED, W_START_SPEED, W_ACCEL, W_KIND,
       W_TRACKS, W_HIGH, W_SPRAY, W_ACC, W_MOVACC, W_CAN_AIR, W_CAN_GROUND, W_BAD_AIR, W_BAD_GROUND, W_PARA,
       W_PARA_TIME, W_HEIGHTMOD, W_PREDICT_BOOST, W_BEAM_FRAMES, W_N };
enum { K_HITSCAN, K_BALLISTIC, K_MISSILE, K_STARBURST, K_BOMB, K_LASER, K_FLAME, K_NONE };
enum { C_STOP, C_MOVE, C_FIGHT, C_ATTACK, C_PATROL };
/* global knobs (gs_knob): calibration factors */
enum { G_SPRAY, G_SPLASH, G_SPACING, G_SEP, G_AIR_TURN, G_GRAVITY, G_FF, G_STOP_FRAC, G_ENGAGE_PAD, G_LEAD_ERR, G_LINE, G_UNIT_H,
       G_BLOCK, G_AIR_PASS, G_PATH_FF, G_MUZZLE, G_BEAM_SPREAD, G_SIDESTEP, G_EMP_DECLINE, G_LOS_EVERY, G_AIR_HIT, G_BADAIR_HIT, G_N };
enum { F_HIDDEN = 1, F_INERT = 2, F_EXT = 4 };
#define LOSC 64                   /* LOS cell, elmos */
#define LGN 200                   /* LOS cells a side at most */
#define MAXE 65536                /* queued events */

typedef struct { float u[U_N]; float w[MAXW][W_N]; float dmg[MAXW][NARM]; float ex[2][4]; float exdmg[2][NARM]; } Def;
/* ex[0] death explosion, ex[1] self-destruct: radius, edge, paralyzer, paralyzeTime */

static Def defs[MAXD];
static const float knob0[G_N] = {1.0f, 1.0f, 1.0f, 0.2f, 0.04f, 0.144f, 1.0f, 0.92f, 400.0f, 1.0f, 1.0f, 1.2f, 1.0f, 1.0f, 1.0f, 0.8f, 0.0f, 0.3f,
                                 40.0f, 15.0f, 0.5f, 0.3f};
static float knob[G_N];

/* units: struct of arrays, by slot */
static float ux[MAXU], uz[MAXU], uvx[MAXU], uvz[MAXU], uhead[MAXU], uspd[MAXU], uhp[MAXU], upara[MAXU];
static float ucx[MAXU], ucz[MAXU], ucx2[MAXU], ucz2[MAXU];   /* order point (patrol: second point) */
static int udef[MAXU], uteam[MAXU], ualive[MAXU], ucmd[MAXU], ucmdtgt[MAXU], ueng[MAXU], unext[MAXU], ukiller[MAXU];
static int ufire[MAXU], umove[MAXU], ublock[MAXU], upass[MAXU];   /* upass: a plane extending past its target */   /* ublock: frames left that a friend blocked this unit's shot */          /* fire state 0 hold / 1 return / 2 at will; move state 0 hold / 1 manoeuvre / 2 roam */
static float urel[MAXU][MAXW], usalvot[MAXU][MAXW];
static int usalvo[MAXU][MAXW], uwt[MAXU][MAXW], uprio[MAXU];
static float udealt[MAXU];
static int uflag[MAXU], uset[MAXU], ucause[MAXU];     /* flags; SET_TARGET slot; death cause 0 damage / 1 removed / 2 self-d */
static uint8_t uvis[2][MAXU];                          /* visibility of each unit to team 0 / 1 (engine bits) */
static uint8_t losg[2][3][LGN * LGN];                  /* per team: LOS, air LOS, radar */
static int lgn = 192;
/* events since the last gs_events call: kind (1 damage, 2 entered LOS, 3 left LOS, 4 entered radar, 5 left radar), a, b, value */
typedef struct { int kind, a, b, team; float v; } Ev;
static Ev evq[MAXE];
static int n_ev;
static void push_ev(int kind, int a, int b, int team, float v) {
    if (n_ev < MAXE) { Ev *e = &evq[n_ev++]; e->kind = kind; e->a = a; e->b = b; e->team = team; e->v = v; }
}
static int n_units, frame_no;
static int mapw = 12288, maph = 12288, gn = 96;
static int head[2][GMAX * GMAX];
static uint32_t rng = 1;
static float team_dealt[2];
static float team_stat[2][8];             /* shots fired, blocked by a friend, landed on a unit (direct), landed on nothing, path hits */

/* deaths since the last gs_deaths call */
static int dead_q[MAXU], n_dead;

/* pending impacts */
typedef struct { int at, owner, team, def, wi, tgt, air, track; float x, z, x0, z0, apex, h0, h1, scale; } Proj;
static Proj proj[MAXP];
static int np;

static float frand(void) { rng = (uint32_t)(((uint64_t)rng * 48271u) % 2147483647u); return (float)rng / 2147483647.0f; }

API void gs_reset(uint32_t seed, int w, int h) {
    rng = seed ? seed : 1;
    memcpy(knob, knob0, sizeof(knob));      /* every world starts from the default knobs (gs_knob after this) */
    mapw = w; maph = h;
    gn = (w > h ? w : h) / CELL + 1; if (gn > GMAX) gn = GMAX;
    n_units = 0; frame_no = 0; np = 0; n_dead = 0; n_ev = 0;
    lgn = (w > h ? w : h) / LOSC + 1; if (lgn > LGN) lgn = LGN;
    memset(losg, 0, sizeof(losg));
    team_dealt[0] = team_dealt[1] = 0;
    memset(team_stat, 0, sizeof(team_stat));
}
API float gs_team_stat(int t, int k) { return (t >= 0 && t < 2 && k >= 0 && k < 8) ? team_stat[t][k] : 0; }
API void gs_knob(int k, float v) { if (k >= 0 && k < G_N) knob[k] = v; }
API float gs_get_knob(int k) { return (k >= 0 && k < G_N) ? knob[k] : 0; }
API void gs_def_unit(int id, const float *u) { if (id >= 0 && id < MAXD) memcpy(defs[id].u, u, sizeof(float) * U_N); }
/* which 0 death explosion, 1 self-destruct: p = radius, edge, paralyzer, paralyzeTime */
API void gs_def_explosion(int id, int which, const float *p, const float *dmg) {
    if (id < 0 || id >= MAXD || which < 0 || which > 1) return;
    memcpy(defs[id].ex[which], p, sizeof(float) * 4);
    memcpy(defs[id].exdmg[which], dmg, sizeof(float) * NARM);
}
API void gs_def_weapon(int id, int slot, const float *w, const float *dmg) {
    if (id < 0 || id >= MAXD || slot < 0 || slot >= MAXW) return;
    memcpy(defs[id].w[slot], w, sizeof(float) * W_N);
    memcpy(defs[id].dmg[slot], dmg, sizeof(float) * NARM);
}

API int gs_spawn(int def, int team, float x, float z, float heading) {
    if (n_units >= MAXU) return -1;
    int i = n_units++;
    Def *d = &defs[def];
    ux[i] = x; uz[i] = z; uvx[i] = uvz[i] = 0; uhead[i] = heading; uspd[i] = 0;
    uhp[i] = d->u[U_HP]; upara[i] = 0;
    udef[i] = def; uteam[i] = team; ualive[i] = 1; ucmd[i] = C_STOP; ucmdtgt[i] = -1; ueng[i] = -1; ukiller[i] = -1;
    ucx[i] = x; ucz[i] = z; ucx2[i] = x; ucz2[i] = z;
    ufire[i] = 2; umove[i] = 1; uprio[i] = i % 3; udealt[i] = 0; ublock[i] = 0; upass[i] = 0;
    uflag[i] = 0; uset[i] = -1; ucause[i] = 0; uvis[0][i] = uvis[1][i] = 0;
    for (int k = 0; k < MAXW; k++) { urel[i][k] = frand() * d->w[k][W_RELOAD]; usalvo[i][k] = 0; usalvot[i][k] = 0; uwt[i][k] = -1; }
    if (d->u[U_FLY] > 0) uspd[i] = d->u[U_SPEED];          /* planes are flying when given */
    return i;
}
API void gs_order(int i, int cmd, float x, float z, int tgt) {
    if (i < 0 || i >= n_units || !ualive[i]) return;
    if (cmd == C_PATROL) { ucx2[i] = ux[i]; ucz2[i] = uz[i]; }
    if (cmd == C_STOP) { x = ux[i]; z = uz[i]; }        /* STOP: an idle plane circles where it is, not at the point given */
    ucmd[i] = cmd; ucx[i] = x; ucz[i] = z; ucmdtgt[i] = tgt; ueng[i] = -1;
}
API void gs_states(int i, int fire, int move) {
    if (i < 0 || i >= n_units) return;
    if (fire >= 0) ufire[i] = fire;
    if (move >= 0) umove[i] = move;
}
API void gs_kill(int i) { if (i >= 0 && i < n_units && ualive[i]) { uhp[i] = 0; } }
API void gs_teleport(int i, float x, float z) { if (i >= 0 && i < n_units) { ux[i] = x; uz[i] = z; } }
/* a unit moved by world.lua: position and velocity (elmos / frame, for the shooters' lead) */
API void gs_place(int i, float x, float z, float vx, float vz) {
    if (i < 0 || i >= n_units) return;
    ux[i] = x; uz[i] = z; uvx[i] = vx; uvz[i] = vz;
    float s = sqrtf(vx * vx + vz * vz);
    uspd[i] = s;
    if (s > 0.01f) uhead[i] = atan2f(vz, vx);
}
API void gs_flags(int i, int f) { if (i >= 0 && i < n_units) uflag[i] = f; }
API void gs_set_hp(int i, float hp) { if (i >= 0 && i < n_units && ualive[i]) uhp[i] = hp; }
API void gs_set_target(int i, int t) { if (i >= 0 && i < n_units) uset[i] = t; }
API int gs_stunned(int i) { return (i >= 0 && i < n_units && ualive[i] && upara[i] > defs[udef[i]].u[U_HP]) ? 1 : 0; }
API int gs_vis(int team, int i) { return (team >= 0 && team < 2 && i >= 0 && i < n_units) ? uvis[team][i] : 0; }
/* LOS / radar at a point for a team: kind 0 LOS, 1 air LOS, 2 radar */
API int gs_pos_vis(int team, int kind, float x, float z) {
    if (team < 0 || team > 1 || kind < 0 || kind > 2) return 0;
    int cx = (int)(x / LOSC), cz = (int)(z / LOSC);
    if (cx < 0 || cz < 0 || cx >= lgn || cz >= lgn) return 0;
    return losg[team][kind][cz * lgn + cx];
}
/* remove a unit without damage (reclaimed, built over, upgraded); selfd = 1 explodes it as a self-destruct */
static void die_explode(int i, int which);
API void gs_remove(int i, int selfd) {
    if (i < 0 || i >= n_units || !ualive[i]) return;
    ualive[i] = 0; ucause[i] = selfd ? 2 : 1;
    if (selfd) die_explode(i, 1);
}
API int gs_events(int *kind, int *a, int *b, int *team, float *v, int max) {
    int n = n_ev < max ? n_ev : max;
    for (int k = 0; k < n; k++) { kind[k] = evq[k].kind; a[k] = evq[k].a; b[k] = evq[k].b; team[k] = evq[k].team; v[k] = evq[k].v; }
    if (n < n_ev) memmove(evq, evq + n, sizeof(Ev) * (n_ev - n));
    n_ev -= n;
    return n;
}

/* out: x, z, vx, vz, hp, maxhp, alive, team, def, para, heading, cmd, engage target, dealt */
API void gs_unit(int i, float *o) {
    if (i < 0 || i >= n_units) { o[6] = 0; return; }
    o[0] = ux[i]; o[1] = uz[i]; o[2] = uvx[i]; o[3] = uvz[i]; o[4] = uhp[i]; o[5] = defs[udef[i]].u[U_HP];
    o[6] = (float)ualive[i]; o[7] = (float)uteam[i]; o[8] = (float)udef[i]; o[9] = upara[i]; o[10] = uhead[i];
    o[11] = (float)ucmd[i]; o[12] = (float)ueng[i]; o[13] = udealt[i];
}
API int gs_count(void) { return n_units; }
API int gs_frame(void) { return frame_no; }
API float gs_team_dealt(int t) { return (t >= 0 && t < 2) ? team_dealt[t] : 0; }
/* slots that died since the last call (killer slot in ks, -1 if none) */
API int gs_deaths(int *out, int *ks, int max) {
    int n = n_dead < max ? n_dead : max;
    for (int k = 0; k < n; k++) { out[k] = dead_q[k]; ks[k] = ukiller[dead_q[k]]; }
    if (n < n_dead) memmove(dead_q, dead_q + n, sizeof(int) * (n_dead - n));
    n_dead -= n;
    return n;
}

/* ---- grid ---------------------------------------------------------------------------------------------------------- */
static int cellx(float x) { int c = (int)(x / CELL); return c < 0 ? 0 : c >= gn ? gn - 1 : c; }
static void rebuild_grid(void) {
    for (int t = 0; t < 2; t++) for (int c = 0; c < gn * gn; c++) head[t][c] = -1;
    for (int i = n_units - 1; i >= 0; i--)
        if (ualive[i] && !(uflag[i] & F_HIDDEN)) { int c = cellx(uz[i]) * gn + cellx(ux[i]); unext[i] = head[uteam[i] & 1][c]; head[uteam[i] & 1][c] = i; }
}
static int is_air(int i) { return defs[udef[i]].u[U_FLY] > 0; }
static float alt(int i) { return is_air(i) ? defs[udef[i]].u[U_ALT] : 0; }

/* can weapon w of unit i shoot unit j, and how far is it for that weapon (squared, with heightMod) */
static int weapon_ok(const float *w, int j) {
    return is_air(j) ? w[W_CAN_AIR] > 0 : w[W_CAN_GROUND] > 0;
}
static float wdist2(int i, const float *w, int j) {
    float dx = ux[j] - ux[i], dz = uz[j] - uz[i], dy = (alt(j) - alt(i)) * w[W_HEIGHTMOD];
    return dx * dx + dz * dz + dy * dy;
}
static int is_bad(const float *w, int j) { return is_air(j) ? w[W_BAD_AIR] > 0 : w[W_BAD_GROUND] > 0; }

/* nearest enemy of i within r that weapon w (or, w == NULL, any weapon of i) can shoot; bad targets only if nothing else */
static int any_weapon_ok(int i, int j) {
    Def *d = &defs[udef[i]];
    for (int k = 0; k < (int)d->u[U_NWEAP]; k++) if (weapon_ok(d->w[k], j)) return 1;
    return 0;
}
static int nearest_enemy(int i, float r, const float *w) {
    int *h = head[1 - (uteam[i] & 1)], best = -1, bestBad = -1;
    float bd = r * r, bdb = r * r;
    int cx = cellx(ux[i]), cz = cellx(uz[i]), rc = (int)(r / CELL) + 1;
    for (int ring = 0; ring <= rc; ring++) {
        float inner = (ring - 1) * (float)CELL;
        if (best >= 0 && inner > 0 && inner * inner > bd) break;
        for (int z = cz - ring; z <= cz + ring; z++) {
            if (z < 0 || z >= gn) continue;
            int edge = (z == cz - ring || z == cz + ring);
            for (int x = cx - ring; x <= cx + ring; x += (edge || ring == 0) ? 1 : 2 * ring) {
                if (x >= 0 && x < gn)
                    for (int j = h[z * gn + x]; j >= 0; j = unext[j]) {
                        if (w ? !weapon_ok(w, j) : !any_weapon_ok(i, j)) continue;
                        float d = w ? wdist2(i, w, j) : (ux[j] - ux[i]) * (ux[j] - ux[i]) + (uz[j] - uz[i]) * (uz[j] - uz[i]);
                        if (w && is_bad(w, j)) { if (d < bdb || (d == bdb && j < bestBad)) { bdb = d; bestBad = j; } }
                        else if (d < bd || (d == bd && j < best)) { bd = d; best = j; }
                    }
                if (ring == 0) break;
            }
        }
    }
    return best >= 0 ? best : bestBad;
}

static float max_range(int i, int air_target) {
    Def *d = &defs[udef[i]];
    float r = 0;
    for (int k = 0; k < (int)d->u[U_NWEAP]; k++) {
        const float *w = d->w[k];
        if ((air_target < 0 || (air_target ? w[W_CAN_AIR] : w[W_CAN_GROUND]) > 0) && w[W_RANGE] > r) r = w[W_RANGE];
    }
    return r;
}

/* ---- engage targets (FIGHT, PATROL, ATTACK) ------------------------------------------------------------------------ */
static void update_engage(int i) {
    int c = ucmd[i];
    if (c == C_ATTACK) {
        if (ucmdtgt[i] < 0) { ueng[i] = -1; return; }                    /* ATTACK on a position: kept until done */
        ueng[i] = ualive[ucmdtgt[i]] ? ucmdtgt[i] : -1; if (ueng[i] < 0) ucmd[i] = C_STOP; return;
    }
    if (c != C_FIGHT && c != C_PATROL && c != C_STOP) { ueng[i] = -1; return; }
    if (ufire[i] < 2) { ueng[i] = -1; return; }
    float r = max_range(i, -1);
    if (r <= 0) { ueng[i] = -1; return; }
    if (c == C_STOP) {          /* idle: chase only with roam / manoeuvre, a short way */
        if (umove[i] == 0) { ueng[i] = -1; return; }
        r += 100.0f * umove[i];
    } else r += knob[G_ENGAGE_PAD] * (umove[i] * umove[i]) / 4.0f;
    int e = ueng[i];
    if (e >= 0 && ualive[e]) {
        float dx = ux[e] - ux[i], dz = uz[e] - uz[i];
        if (dx * dx + dz * dz <= r * r) return;     /* keep it */
    }
    ueng[i] = nearest_enemy(i, r, NULL);
}

/* ---- movement ------------------------------------------------------------------------------------------------------ */
static float wrap(float a) { while (a > PI) a -= 2 * PI; while (a < -PI) a += 2 * PI; return a; }

static void steer(int i, float gx, float gz, float want_speed) {
    Def *d = &defs[udef[i]];
    float dx = gx - ux[i], dz = gz - uz[i];
    int fly = d->u[U_FLY] > 0, hover = d->u[U_HOVER] > 0;
    float turn = fly && d->u[U_TURN] <= 0 ? knob[G_AIR_TURN] : d->u[U_TURN];
    if (dx * dx + dz * dz > 1.0f) {
        float want = atan2f(dz, dx), diff = wrap(want - uhead[i]);
        if (diff > turn) diff = turn; else if (diff < -turn) diff = -turn;
        uhead[i] = wrap(uhead[i] + diff);
        float rest = fabsf(wrap(want - uhead[i]));
        if (!fly || hover) { float f = cosf(rest); want_speed *= f > 0 ? f : 0; }
    }
    if (fly && !hover) want_speed = d->u[U_SPEED];           /* planes never stop */
    float acc = d->u[U_ACC] > 0 ? d->u[U_ACC] : 0.1f, dec = d->u[U_DEC] > 0 ? d->u[U_DEC] : acc * 2;
    if (uspd[i] < want_speed) { uspd[i] += acc; if (uspd[i] > want_speed) uspd[i] = want_speed; }
    else if (uspd[i] > want_speed) { uspd[i] -= dec; if (uspd[i] < want_speed) uspd[i] = want_speed; }
    uvx[i] = cosf(uhead[i]) * uspd[i]; uvz[i] = sinf(uhead[i]) * uspd[i];
}

static void move_unit(int i) {
    Def *d = &defs[udef[i]];
    if (uflag[i] & (F_EXT | F_HIDDEN)) return;                 /* world.lua moves it (gs_place) */
    if (d->u[U_STATIC] > 0 || d->u[U_SPEED] <= 0 || (uflag[i] & F_INERT)) { uvx[i] = uvz[i] = 0; return; }
    float maxs = d->u[U_SPEED];
    if (upara[i] > d->u[U_HP]) { maxs = 0; if (d->u[U_FLY] > 0 && d->u[U_HOVER] <= 0) maxs = d->u[U_SPEED]; }
    int e = ueng[i];
    int gnd = ucmd[i] == C_ATTACK && ucmdtgt[i] < 0;
    if ((e >= 0 && ualive[e]) || gnd) {
        float ex = gnd ? ucx[i] : ux[e], ez = gnd ? ucz[i] : uz[e];
        float dx = ex - ux[i], dz = ez - uz[i], dist = sqrtf(dx * dx + dz * dz);
        float r = max_range(i, gnd ? 0 : is_air(e)) * knob[G_STOP_FRAC];
        if (d->u[U_FLY] > 0 && d->u[U_HOVER] <= 0) {
            /* plane: fly through the target, keep going until it is a turn plus a run-in away, then turn back */
            float turn = d->u[U_TURN] > 0 ? d->u[U_TURN] : knob[G_AIR_TURN];
            float ext = (2.0f * maxs / turn + 300.0f + alt(i) * 2.5f) * knob[G_AIR_PASS];
            float ahead = uvx[i] * dx + uvz[i] * dz;
            if (upass[i]) { if (dist > ext) upass[i] = 0; }
            else if (ahead < 0 && dist < ext * 0.5f) upass[i] = 1;
            if (upass[i]) steer(i, ux[i] + uvx[i] * 10.0f, uz[i] + uvz[i] * 10.0f, maxs);
            else steer(i, ex, ez, maxs);
        } else if (ublock[i] > 0 && dist > 1 && knob[G_SIDESTEP] > 0) {
            /* in range but a friend is in the way (the engine's TryTarget fails): keep moving, stepping to one side, so a blob
               spreads into a firing line */
            float side = (i & 1) ? 1.0f : -1.0f, px = -dz / dist * side, pz = dx / dist * side;
            float off = dist * 0.6f * knob[G_SIDESTEP];
            steer(i, ux[i] + dx / dist * 40.0f + px * off, uz[i] + dz / dist * 40.0f + pz * off, maxs);
        } else if (dist > r) steer(i, ex, ez, maxs);
        else steer(i, ex, ez, 0);
        return;
    }
    if (ucmd[i] == C_MOVE || ucmd[i] == C_FIGHT || ucmd[i] == C_PATROL) {
        float dx = ucx[i] - ux[i], dz = ucz[i] - uz[i];
        float arrive = d->u[U_RADIUS] * 2 + 16;
        if (dx * dx + dz * dz <= arrive * arrive) {
            if (ucmd[i] == C_PATROL) { float tx = ucx[i], tz = ucz[i]; ucx[i] = ucx2[i]; ucz[i] = ucz2[i]; ucx2[i] = tx; ucz2[i] = tz; }
            else ucmd[i] = C_STOP;
            steer(i, ucx[i], ucz[i], 0);
        } else steer(i, ucx[i], ucz[i], maxs);
        return;
    }
    /* stopped: planes circle where they are */
    if (d->u[U_FLY] > 0 && d->u[U_HOVER] <= 0) steer(i, ucx[i], ucz[i], maxs);
    else steer(i, ux[i], uz[i], 0);
}

/* ground units (both teams) push each other apart: a blob takes space */
static void separate(void) {
    float k = knob[G_SEP], sp = knob[G_SPACING];
    if (k <= 0) return;
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i] || is_air(i) || (uflag[i] & (F_EXT | F_HIDDEN | F_INERT))) continue;
        Def *di = &defs[udef[i]];
        if (di->u[U_STATIC] > 0) continue;
        float ri = di->u[U_RADIUS] * sp;
        int cx = cellx(ux[i]), cz = cellx(uz[i]);
        for (int t = 0; t < 2; t++)
            for (int z = cz - 1; z <= cz + 1; z++) {
                if (z < 0 || z >= gn) continue;
                for (int x = cx - 1; x <= cx + 1; x++) {
                    if (x < 0 || x >= gn) continue;
                    for (int j = head[t][z * gn + x]; j >= 0; j = unext[j]) {
                        if (j == i || is_air(j)) continue;
                        Def *dj = &defs[udef[j]];
                        float rr = ri + dj->u[U_RADIUS] * sp;
                        float dx = ux[i] - ux[j], dz = uz[i] - uz[j], d2 = dx * dx + dz * dz;
                        if (d2 >= rr * rr) continue;
                        float d = sqrtf(d2);
                        if (d < 0.01f) { dx = (float)((i * 7 + j * 3) % 11) - 5.0f; dz = (float)((i * 5 + j * 7) % 11) - 5.0f; d = sqrtf(dx * dx + dz * dz) + 0.01f; }
                        float push = (rr - d) * k * ((dj->u[U_STATIC] > 0 || (uflag[j] & (F_EXT | F_INERT))) ? 1.0f : 0.5f);
                        ux[i] += dx / d * push; uz[i] += dz / d * push;
                    }
                }
            }
    }
}

/* ---- damage -------------------------------------------------------------------------------------------------------- */
static int g_events = 0;              /* gs_game_mode: queue damage events */
static void hurt(int j, int owner, float dmg, int para, float para_time) {
    if (!ualive[j] || dmg <= 0) return;
    float mhp = defs[udef[j]].u[U_HP];
    if (g_events) push_ev(1, j, owner, para, dmg);
    if (para) {
        /* the engine: stunned while paralyze damage > max hp; capped so one hit stuns for at most paralyzeTime */
        upara[j] += dmg;
        float cap = mhp * (1.0f + para_time / knob[G_EMP_DECLINE]);
        if (upara[j] > cap && cap > upara[j] - dmg) upara[j] = cap;
        else if (upara[j] > cap) upara[j] -= dmg;
        return;
    }
    float d = dmg < uhp[j] ? dmg : uhp[j];
    uhp[j] -= dmg;
    if (owner >= 0) { udealt[owner] += d; if (uteam[owner] != uteam[j]) team_dealt[uteam[owner] & 1] += d; }
    if (uhp[j] <= 0 && ukiller[j] < 0) ukiller[j] = owner;
}

static float g_scale = 1.0f;          /* damage share of this impact (a beam's frames) */
static void explode_at(float x, float z, int air, float rad, float edge, const float *dm, int para, float para_time,
                       int owner, int team, int direct);
static void explode(float x, float z, int air, int def, int wi, int owner, int team, int direct) {
    const float *w = defs[def].w[wi];
    explode_at(x, z, air, w[W_AOE], w[W_EDGE], defs[def].dmg[wi], w[W_PARA] > 0, w[W_PARA_TIME], owner, team, direct);
}
static void explode_at(float x, float z, int air, float rad, float edge, const float *dm, int para, float para_time,
                       int owner, int team, int direct) {
    float w_para_time = para_time;
    float reach = rad + 64.0f;
    int c0x = cellx(x - reach), c1x = cellx(x + reach), c0z = cellx(z - reach), c1z = cellx(z + reach);
    int hitDirect = 0;
    if (direct >= 0 && ualive[direct]) {          /* tracking missile / laser on target: the target takes the full hit */
        hurt(direct, owner, dm[(int)defs[udef[direct]].u[U_ARMOR] & (NARM - 1)] * g_scale, para, w_para_time);
        hitDirect = 1;
    }
    if (rad <= 0 && hitDirect) return;
    for (int t = 0; t < 2; t++) {
        if (t == (team & 1) && knob[G_FF] <= 0) continue;
        for (int cz = c0z; cz <= c1z; cz++)
            for (int cx = c0x; cx <= c1x; cx++)
                for (int j = head[t][cz * gn + cx]; j >= 0; j = unext[j]) {
                    if (j == direct && hitDirect) continue;
                    if (j == owner || is_air(j) != air || !ualive[j]) continue;
                    float r = defs[udef[j]].u[U_RADIUS];
                    float dx = ux[j] - x, dz = uz[j] - z, dd = sqrtf(dx * dx + dz * dz) - r;
                    if (dd < 0) dd = 0;
                    float mod;
                    if (dd <= 0) mod = 1.0f;
                    else if (dd < rad) { mod = (rad - dd) / (rad - dd * edge); mod *= knob[G_SPLASH]; }
                    else continue;
                    if (t == (team & 1)) mod *= knob[G_FF];
                    hurt(j, owner, dm[(int)defs[udef[j]].u[U_ARMOR] & (NARM - 1)] * mod * g_scale, para, w_para_time);
                }
    }
}

/* the first enemy ground unit of `team`'s foe along the shot from (x0, z0) to (x1, z1): within its radius of the line, where the
   shot's height is below the unit's (radius x UNIT_H).  The shot leaves at height h0 (the muzzle) and ends at h1 (the target's
   middle), plus a parabola with apex `apex` (0 = flat).  -1 if none.  Fraction along the line in *sf. */
static float g_h0, g_h1;
static int line_units(float x0, float z0, float x1, float z1, int tsel, float apex, float *sf, int skip, float smax) {
    float lx = x1 - x0, lz = z1 - z0, L2 = lx * lx + lz * lz;
    if (L2 < 1) return -1;
    float pad = 64.0f;
    int c0x = cellx((x0 < x1 ? x0 : x1) - pad), c1x = cellx((x0 > x1 ? x0 : x1) + pad);
    int c0z = cellx((z0 < z1 ? z0 : z1) - pad), c1z = cellx((z0 > z1 ? z0 : z1) + pad);
    int *h = head[tsel & 1], best = -1;
    float bs = 2.0f;
    for (int cz = c0z; cz <= c1z; cz++)
        for (int cx = c0x; cx <= c1x; cx++)
            for (int j = h[cz * gn + cx]; j >= 0; j = unext[j]) {
                if (j == skip || is_air(j)) continue;
                float px = ux[j] - x0, pz = uz[j] - z0, sp = (px * lx + pz * lz) / L2;
                if (sp < 0 || sp > smax || sp >= bs) continue;
                float r = defs[udef[j]].u[U_RADIUS];
                float qx = px - sp * lx, qz = pz - sp * lz;
                if (qx * qx + qz * qz > r * r) continue;
                if (g_h0 + (g_h1 - g_h0) * sp + 4.0f * apex * sp * (1.0f - sp) > r * knob[G_UNIT_H]) continue;
                bs = sp; best = j;
            }
    if (sf) *sf = bs;
    return best;
}
/* the first unit along a shot: the foe's, or (PATH_FF) a friend's if one is nearer the shooter; `owner` never hits itself */
static int line_hit(float x0, float z0, float x1, float z1, int team, float apex, float *sf, int owner) {
    if (knob[G_LINE] <= 0) return -1;
    float sfoe = 2, sfr = 2;
    int foe = line_units(x0, z0, x1, z1, 1 - (team & 1), apex, &sfoe, owner, 1.0f);
    if (knob[G_PATH_FF] <= 0) { if (sf) *sf = sfoe; return foe; }
    int fr = line_units(x0, z0, x1, z1, team & 1, apex, &sfr, owner, 1.0f);
    if (fr >= 0 && (foe < 0 || sfr < sfoe)) { if (sf) *sf = sfr; return fr; }
    if (sf) *sf = sfoe;
    return foe;
}
/* is a friend of unit i in the way of a shot at unit j (flat / arcing as above)? */
static int friend_in_way(int i, int j, float apex) {
    if (knob[G_BLOCK] <= 0 || apex < 0) return 0;
    float dx = ux[j] - ux[i], dz = uz[j] - uz[i], d = sqrtf(dx * dx + dz * dz);
    if (d < 1) return 0;
    float r = defs[udef[j]].u[U_RADIUS];
    float smax = 1.0f - r / d;          /* up to the target's near edge */
    g_h0 = defs[udef[i]].u[U_RADIUS] * knob[G_UNIT_H] * knob[G_MUZZLE]; g_h1 = r * knob[G_UNIT_H] * 0.5f;
    return line_units(ux[i], uz[i], ux[j], uz[j], uteam[i], apex, NULL, i, smax) >= 0;
}
static float shot_apex(int i, const float *w, int j) {
    int kind = (int)w[W_KIND];
    if (is_air(j) || kind == K_BOMB || kind == K_STARBURST) return -1.0f;
    if (kind != K_BALLISTIC) return 0;
    float v = w[W_SPEED] > 0.1f ? w[W_SPEED] : 0.1f, g = knob[G_GRAVITY], ex = ux[j] - ux[i], ez = uz[j] - uz[i];
    float dd = sqrtf(ex * ex + ez * ez), sn = dd * g / (v * v);
    if (sn > 1) sn = 1;
    float th = 0.5f * asinf(sn);
    if (w[W_HIGH] == 1) th = PI / 2 - th;
    return dd * tanf(th) / 4.0f;
}

/* a unit's death (which 0) or self-destruct (1) explosion: aircraft blow up where they crash, on the ground */
static void die_explode(int i, int which) {
    const float *e = defs[udef[i]].ex[which];
    if (e[0] <= 0) return;
    float x = ux[i], z = uz[i];
    if (is_air(i)) { x += uvx[i] * 20.0f; z += uvz[i] * 20.0f; }
    int was = ualive[i];
    ualive[i] = 0;                         /* does not hit itself */
    explode_at(x, z, 0, e[0], e[1], defs[udef[i]].exdmg[which], e[2] > 0, e[3], ukiller[i] >= 0 ? -1 : -1, uteam[i], -1);
    ualive[i] = was;
}

/* ---- weapons ------------------------------------------------------------------------------------------------------- */
static float flight_frames(const float *w, float dist, float h) {
    int kind = (int)w[W_KIND];
    float v = w[W_SPEED] > 0.1f ? w[W_SPEED] : 0.1f;
    switch (kind) {
    case K_HITSCAN: return 0;
    case K_BALLISTIC: {
        float g = knob[G_GRAVITY], s = dist * g / (v * v);
        if (s > 1) s = 1;
        float th = 0.5f * asinf(s);
        if (w[W_HIGH] == 1) th = PI / 2 - th;
        float c = cosf(th);
        return dist / (v * (c > 0.05f ? c : 0.05f));
    }
    case K_MISSILE: case K_STARBURST: {
        float v0 = w[W_START_SPEED] > 0 ? w[W_START_SPEED] : v, a = w[W_ACCEL];
        float t;
        if (a > 0 && v0 < v) {
            float ta = (v - v0) / a, da = (v0 + v) * 0.5f * ta;
            t = dist <= da ? (-v0 + sqrtf(v0 * v0 + 2 * a * dist)) / a : ta + (dist - da) / v;
        } else t = dist / v;
        if (kind == K_STARBURST) t += 30.0f + 300.0f / v;   /* vertical launch and turn over */
        return t;
    }
    case K_BOMB: return sqrtf(2.0f * (h > 1 ? h : 1) / knob[G_GRAVITY]);
    default: return dist / v;
    }
}

/* a shot at target unit j (j >= 0), or at the ground point (gx, gz) when j < 0 (ATTACK on a position) */
static void fire_at(int i, int k, int j, float gx, float gz) {
    Def *d = &defs[udef[i]];
    const float *w = d->w[k];
    int kind = (int)w[W_KIND];
    float jx = j >= 0 ? ux[j] : gx, jz = j >= 0 ? uz[j] : gz, jvx = j >= 0 ? uvx[j] : 0, jvz = j >= 0 ? uvz[j] : 0;
    float jrad = j >= 0 ? defs[udef[j]].u[U_RADIUS] : 0;
    float dx = jx - ux[i], dz = jz - uz[i], dist = sqrtf(dx * dx + dz * dz);
    float h = alt(i) - (j >= 0 ? alt(j) : 0);
    float t = flight_frames(w, dist, h);
    float tx, tz;
    int air = j >= 0 ? is_air(j) : 0, track = j >= 0 && w[W_TRACKS] > 0 && kind != K_BOMB;
    if (air && !is_air(i)) {
        /* ground -> air: real planes dodge (the arena: AA lands about half of what the sim did), and a weapon that only takes
           aircraft as a bad target lands far less (Grunts / Raiders ~0 on bombers) */
        float p = knob[G_AIR_HIT] * (w[W_BAD_AIR] > 0 ? knob[G_BADAIR_HIT] : 1.0f);
        if (p < 1.0f && frand() > p) return;
    }
    if (kind == K_BOMB) {
        tx = ux[i] + uvx[i] * t; tz = uz[i] + uvz[i] * t;
    } else if (kind == K_HITSCAN || track || j < 0) {
        tx = jx; tz = jz;
    } else {
        /* lead: aim where the target will be after the flight time (two passes: the led point's own flight time), scaled by the
           engine's per-shot predict multiplier: mix(U(0, 2), 1, predictBoost) */
        float pb = w[W_PREDICT_BOOST];
        float mult = pb + (1.0f - pb) * (1.0f + (frand() * 2.0f - 1.0f) * knob[G_LEAD_ERR]);
        tx = jx + jvx * t; tz = jz + jvz * t;
        float ex = tx - ux[i], ez = tz - uz[i];
        t = flight_frames(w, sqrtf(ex * ex + ez * ez), h);
        tx = jx + jvx * t * mult; tz = jz + jvz * t * mult;
    }
    int moving = uspd[i] > 0.05f;
    float err = (w[W_SPRAY] + (moving ? w[W_MOVACC] : w[W_ACC])) * knob[G_SPRAY];
    if (err > 0 && !track) {
        float r, a;
        r = sqrtf(frand()); a = frand() * 2 * PI;
        float ad = kind == K_BOMB ? 200.0f : dist;
        tx += cosf(a) * r * err * ad; tz += sinf(a) * r * err * ad;
    }
    /* the shot's height profile for path collision: flat for rockets / lasers / beams / flames, a parabola for shells; bombs
       and shots at aircraft do not collide on the way */
    float apex = -1.0f;
    if (!air && kind != K_BOMB && kind != K_STARBURST) {
        apex = 0;
        if (kind == K_BALLISTIC) {
            float v = w[W_SPEED] > 0.1f ? w[W_SPEED] : 0.1f, g = knob[G_GRAVITY], ex = tx - ux[i], ez = tz - uz[i];
            float dd = sqrtf(ex * ex + ez * ez), sn = dd * g / (v * v);
            if (sn > 1) sn = 1;
            float th = 0.5f * asinf(sn);
            if (w[W_HIGH] == 1) th = PI / 2 - th;
            apex = dd * tanf(th) / 4.0f;
        }
    }
    int at = frame_no + (int)(t + 0.5f);
    int bf = (j >= 0 && kind == K_HITSCAN && knob[G_BEAM_SPREAD] > 0) ? (int)w[W_BEAM_FRAMES] : 1;   /* off: 74.5% vs 78.9% agreement */
    if (bf > 1 && at <= frame_no) {
        /* a beam: its damage arrives over bf frames, on the target while it lives; what is left when it dies is lost */
        for (int k2 = 1; k2 < bf && np < MAXP; k2++) {
            Proj *p = &proj[np++];
            p->at = frame_no + k2; p->owner = i; p->team = uteam[i]; p->def = udef[i]; p->wi = k; p->tgt = j; p->air = air;
            p->track = 1; p->x = tx; p->z = tz; p->x0 = ux[i]; p->z0 = uz[i]; p->apex = -1; p->h0 = p->h1 = 0; p->scale = -1.0f / bf;
        }
        g_scale = 1.0f / bf;
    }
    if (at <= frame_no) {
        int direct = (j >= 0 && kind == K_HITSCAN && err <= 0) ? j : -1;
        g_h0 = d->u[U_RADIUS] * knob[G_UNIT_H] * knob[G_MUZZLE]; g_h1 = jrad * knob[G_UNIT_H] * 0.5f;
        if (apex >= 0) { float sf; int lh = (knob[G_BLOCK] > 0 && kind == K_HITSCAN) ? line_units(ux[i], uz[i], tx, tz, 1 - (uteam[i] & 1), apex, &sf, i, 1.0f)
                                                                                    : line_hit(ux[i], uz[i], tx, tz, uteam[i], apex, &sf, i); if (lh >= 0) { tx = ux[lh]; tz = uz[lh]; direct = lh; } }
        explode(tx, tz, air, udef[i], k, i, uteam[i], direct);
        g_scale = 1.0f;
        return;
    }
    if (np >= MAXP) return;
    Proj *p = &proj[np++];
    p->at = at; p->owner = i; p->team = uteam[i]; p->def = udef[i]; p->wi = k; p->tgt = j; p->air = air; p->track = track;
    p->x = tx; p->z = tz; p->x0 = ux[i]; p->z0 = uz[i]; p->apex = track ? -1.0f : apex;
    p->h0 = d->u[U_RADIUS] * knob[G_UNIT_H] * knob[G_MUZZLE]; p->h1 = jrad * knob[G_UNIT_H] * 0.5f;
    p->scale = 1.0f;
}
static void fire_shot(int i, int k, int j) { fire_at(i, k, j, 0, 0); }

/* is the attack-ground point (ucx, ucz) in reach of weapon w (2D, the ground) */
static int ground_ok(int i, const float *w) {
    if (w[W_CAN_GROUND] <= 0) return 0;
    float dx = ucx[i] - ux[i], dz = ucz[i] - uz[i], dy = alt(i) * w[W_HEIGHTMOD];
    return dx * dx + dz * dz + dy * dy <= w[W_RANGE] * w[W_RANGE];
}

static void weapons(int i) {
    Def *d = &defs[udef[i]];
    if (upara[i] > d->u[U_HP] || (uflag[i] & (F_HIDDEN | F_INERT))) return;
    int nw = (int)d->u[U_NWEAP];
    int ground = ucmd[i] == C_ATTACK && ucmdtgt[i] < 0;      /* ATTACK on a position */
    int hold = ufire[i] == 0;                                   /* hold fire: commanded targets only (the engine) */
    for (int k = 0; k < nw; k++) {
        const float *w = d->w[k];
        if (w[W_KIND] == K_NONE) continue;
        if (urel[i][k] > 0) urel[i][k] -= 1;
        if (usalvo[i][k] > 0) {                      /* a salvo in progress */
            usalvot[i][k] -= 1;
            if (usalvot[i][k] > 0) continue;
            int j = uwt[i][k];
            if (j == -2) for (int p = 0; p < (int)w[W_PROJ]; p++) fire_at(i, k, -1, ucx[i], ucz[i]);
            else if (j >= 0 && ualive[j]) for (int p = 0; p < (int)w[W_PROJ]; p++) fire_shot(i, k, j);
            usalvo[i][k]--; usalvot[i][k] = w[W_SALVO_DELAY];
            continue;
        }
        if (urel[i][k] > 0) continue;
        float r2 = w[W_RANGE] * w[W_RANGE];
        if (ground) {
            if (!ground_ok(i, w)) continue;
            if (w[W_KIND] == K_BOMB) {
                float t = flight_frames(w, 0, alt(i));
                float bx = ux[i] + uvx[i] * t - ucx[i], bz = uz[i] + uvz[i] * t - ucz[i];
                float lim = w[W_AOE] + 24.0f;
                if (bx * bx + bz * bz > lim * lim) continue;
            }
            team_stat[uteam[i] & 1][0] += 1;
            for (int p = 0; p < (int)w[W_PROJ]; p++) fire_at(i, k, -1, ucx[i], ucz[i]);
            urel[i][k] = w[W_RELOAD];
            usalvo[i][k] = (int)w[W_SALVO] - 1; usalvot[i][k] = w[W_SALVO_DELAY];
            uwt[i][k] = -2;
            /* a plane's bomb run on a position is one pass (the engine's air AI finishes the command after the drop) */
            if (w[W_KIND] == K_BOMB && d->u[U_FLY] > 0) { ucmd[i] = C_STOP; ucx[i] = ux[i]; ucz[i] = uz[i]; }
            continue;
        }
        int j = uwt[i][k];
        /* the commanded / engaged target first, then keep the current one, else search (every 3rd frame) */
        int e = ueng[i], st = uset[i];
        int commanded = ucmd[i] == C_ATTACK;
        if (st >= 0 && ualive[st] && !(uflag[st] & F_HIDDEN) && weapon_ok(w, st) && wdist2(i, w, st) <= r2) j = st;
        else if (e >= 0 && ualive[e] && !(uflag[e] & F_HIDDEN) && weapon_ok(w, e) && wdist2(i, w, e) <= r2 && (!hold || commanded)) j = e;
        else if (hold) continue;
        else if (!(j >= 0 && ualive[j] && weapon_ok(w, j) && wdist2(i, w, j) <= r2 && !is_bad(w, j))) {
            if ((frame_no + uprio[i]) % 3 != 0) continue;
            j = nearest_enemy(i, w[W_RANGE], w);
        }
        uwt[i][k] = j;
        if (j < 0) continue;
        if (wdist2(i, w, j) > r2) continue;
        if (w[W_KIND] == K_BOMB) {
            /* bombs: release when the fall carries them onto the target */
            float t = flight_frames(w, 0, alt(i));
            float bx = ux[i] + uvx[i] * t - ux[j], bz = uz[i] + uvz[i] * t - uz[j];
            float lim = w[W_AOE] + defs[udef[j]].u[U_RADIUS] + 24.0f;
            if (bx * bx + bz * bz > lim * lim) continue;
        }
        /* BLOCK 1: no weapon fires through a friend; 2: hitscan only (a beam's line is exact when it fires; a slow shot can
           still hit a friend who walks into its path, PATH_FF) */
        if (w[W_TRACKS] <= 0 && (knob[G_BLOCK] >= 2 ? w[W_KIND] == K_HITSCAN : 1) && friend_in_way(i, j, shot_apex(i, w, j))) { team_stat[uteam[i] & 1][1] += 1; ublock[i] = 15; continue; }
        team_stat[uteam[i] & 1][0] += 1;
        for (int p = 0; p < (int)w[W_PROJ]; p++) fire_shot(i, k, j);
        urel[i][k] = w[W_RELOAD];
        usalvo[i][k] = (int)w[W_SALVO] - 1; usalvot[i][k] = w[W_SALVO_DELAY];
    }
}

static void land_projectiles(void) {
    int k = 0;
    for (int p = 0; p < np; p++) {
        Proj *q = &proj[p];
        if (q->at > frame_no) { if (k != p) proj[k] = *q; k++; continue; }
        float x = q->x, z = q->z;
        int direct = -1;
        if (q->scale < 0) {                       /* a beam's later frame */
            if (q->tgt >= 0 && ualive[q->tgt]) {
                g_scale = -q->scale;
                explode(ux[q->tgt], uz[q->tgt], q->air, q->def, q->wi, (q->owner >= 0 && ualive[q->owner]) ? q->owner : -1, q->team, q->tgt);
                g_scale = 1.0f;
            }
            continue;
        }
        if (q->track && q->tgt >= 0 && ualive[q->tgt]) { x = ux[q->tgt]; z = uz[q->tgt]; direct = q->tgt; }
        else if (q->apex >= 0) {
            g_h0 = q->h0; g_h1 = q->h1;
            float sf; int lh = line_hit(q->x0, q->z0, x, z, q->team, q->apex, &sf, q->owner);
            if (lh >= 0) { x = ux[lh]; z = uz[lh]; direct = lh; team_stat[q->team & 1][4] += 1; }
        }
        team_stat[q->team & 1][direct >= 0 ? 2 : 3] += 1;
        explode(x, z, q->air, q->def, q->wi, (q->owner >= 0 && ualive[q->owner]) ? q->owner : -1, q->team, direct);
    }
    np = k;
}

/* ---- line of sight -------------------------------------------------------------------------------------------------- */
static void stamp(uint8_t *g, float x, float z, float r) {
    if (r <= 0) return;
    int c0x = (int)((x - r) / LOSC), c1x = (int)((x + r) / LOSC), c0z = (int)((z - r) / LOSC), c1z = (int)((z + r) / LOSC);
    if (c0x < 0) c0x = 0; if (c0z < 0) c0z = 0; if (c1x >= lgn) c1x = lgn - 1; if (c1z >= lgn) c1z = lgn - 1;
    float r2 = r * r;
    for (int cz = c0z; cz <= c1z; cz++) {
        float dz = (cz + 0.5f) * LOSC - z;
        for (int cx = c0x; cx <= c1x; cx++) {
            float dx = (cx + 0.5f) * LOSC - x;
            if (dx * dx + dz * dz <= r2) g[cz * lgn + cx] = 1;
        }
    }
}
static void update_los(void) {
    memset(losg, 0, sizeof(losg));
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i] || (uflag[i] & (F_HIDDEN | F_INERT))) continue;
        const float *u = defs[udef[i]].u;
        int t = uteam[i] & 1;
        stamp(losg[t][0], ux[i], uz[i], u[U_SIGHT]);
        stamp(losg[t][1], ux[i], uz[i], u[U_AIRSIGHT] > u[U_SIGHT] ? u[U_AIRSIGHT] : u[U_SIGHT]);
        stamp(losg[t][2], ux[i], uz[i], u[U_RADAR]);
    }
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i]) continue;
        int cx = (int)(ux[i] / LOSC), cz = (int)(uz[i] / LOSC);
        if (cx < 0) cx = 0; if (cz < 0) cz = 0; if (cx >= lgn) cx = lgn - 1; if (cz >= lgn) cz = lgn - 1;
        int c = cz * lgn + cx, air = is_air(i);
        for (int t = 0; t < 2; t++) {
            uint8_t old = uvis[t][i], nv;
            if ((uteam[i] & 1) == t) nv = 15;
            else if (uflag[i] & F_HIDDEN) nv = 0;
            else {
                int los = losg[t][air ? 1 : 0][c], rad = losg[t][2][c];
                nv = (uint8_t)((los ? 1 : 0) | (rad ? 2 : 0));
                /* the engine's typed-blip rule: seen in LOS (4) and on radar ever since (8) */
                if (los) nv |= 12;
                else if (rad && (old & 12) == 12) nv |= 12;
                if ((old & 1) != (nv & 1)) push_ev((nv & 1) ? 2 : 3, i, -1, t, 0);
                if ((old & 2) != (nv & 2)) push_ev((nv & 2) ? 4 : 5, i, -1, t, 0);
            }
            uvis[t][i] = nv;
        }
    }
}

API void gs_game_mode(int on) { g_events = on; }

/* ---- one frame ----------------------------------------------------------------------------------------------------- */
static void step1(void) {
    frame_no++;
    rebuild_grid();
    for (int i = 0; i < n_units; i++)
        if (ualive[i] && (frame_no + uprio[i]) % 3 == 0) update_engage(i);
    for (int i = 0; i < n_units; i++) if (ualive[i]) { move_unit(i); if (ublock[i] > 0) ublock[i]--; }
    for (int i = 0; i < n_units; i++) if (ualive[i]) { ux[i] += uvx[i]; uz[i] += uvz[i]; }
    separate();
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i]) continue;
        if (ux[i] < 0) ux[i] = 0; else if (ux[i] > mapw) ux[i] = (float)mapw;
        if (uz[i] < 0) uz[i] = 0; else if (uz[i] > maph) uz[i] = (float)maph;
    }
    rebuild_grid();
    for (int i = 0; i < n_units; i++) if (ualive[i]) weapons(i);
    land_projectiles();
    for (int i = 0; i < n_units; i++) {
        if (!ualive[i]) continue;
        Def *d = &defs[udef[i]];
        if (upara[i] > 0) {
            upara[i] -= d->u[U_HP] / (knob[G_EMP_DECLINE] * 30.0f);     /* the engine: max hp / EMP_DECLINE per second */
            if (upara[i] < 0) upara[i] = 0;
        }
        if (uhp[i] <= 0) {
            ualive[i] = 0; ucause[i] = 0;
            if (n_dead < MAXU) dead_q[n_dead++] = i;
            if (g_events) die_explode(i, 0);
        }
    }
    if (g_events && frame_no % (int)knob[G_LOS_EVERY] == 0) update_los();
}

API void gs_step(int frames) { for (int f = 0; f < frames; f++) step1(); }
