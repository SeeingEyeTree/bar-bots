"""Where should the units stand?  Equal sides placed differently, played out many times.

    python position.py best    [--enemy lump] [--start lump]    best placement against a fixed enemy
    python position.py whatif  [--group 8]                      where is a group of 8 worth most?
    python position.py compare lump halves                      two shapes against each other

worth = our phi lead (-1 .. 1) after `turns`, mean over playouts with bots of several kinds and settings.  It is only as good
as those bots: `sure` is False where the kinds disagree on the sign, or the error is as big as the worth."""
import os

for _k in ("OPENBLAS_NUM_THREADS", "OMP_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(_k, "1")
import argparse  # noqa: E402
import multiprocessing
import threading
from concurrent.futures import ProcessPoolExecutor, wait  # noqa: E402

import numpy as np  # noqa: E402

import bar_values as B  # noqa: E402
import bots  # noqa: E402
import value  # noqa: E402
from core import FAR, GROWTH, HexWar, get_map  # noqa: E402
from routes import NEVER, first_time, held, made, turn_back  # noqa: E402

KINDS = ("front", "weak", "fronts2")        # who plays it out, the same kind on both sides
TURNS = 50
BOLD = float(os.environ.get("HEXWAR_BOLD", 0.2))      # how much players differ in boldness (spread of the log)
_POOL = None
_here = threading.local()                   # .stop: a function that says the caller no longer wants the answer


class Stopped(Exception):
    pass


def _play_all(jobs):
    todo, stop = [pool().submit(_run, j) for j in jobs], getattr(_here, "stop", None)
    out = []
    for f in todo:
        while stop and not f.done():
            if stop():
                for x in todo:
                    x.cancel()
                raise Stopped
            wait([f], 0.2)
        out.append(f.result())
    return out


def _quiet():
    boss = multiprocessing.parent_process()
    if boss:                                # stop with the program that started us, also when it is killed
        threading.Thread(target=lambda: (boss.join(), os._exit(0)), daemon=True).start()
    if os.name == "nt":                     # below normal priority: the user plays BAR on this PC
        import ctypes
        k = ctypes.windll.kernel32
        k.GetCurrentProcess.restype = ctypes.c_void_p
        k.SetPriorityClass(ctypes.c_void_p(k.GetCurrentProcess()), 0x4000)


def pool():
    global _POOL
    if _POOL is None:
        _POOL = ProcessPoolExecutor(max(1, min(8, (os.cpu_count() or 2) // 2)), initializer=_quiet)
    return _POOL


# ---- positions ----------------------------------------------------------------------------------------------------
def midgame(size="small", growth=10, labs=1, money=1500.0, turns=TURNS):
    """One game, both sides the same eco (the growth nearest their lab, behind it first) and no units."""
    gm = HexWar(1, size, turns)
    m = gm.m
    for s in (0, 1):
        b = m.base[s]
        key = m.D[b] + 0.01 * (100 - m.D[m.base[1 - s]].clip(max=100)) + (~m.ok) * FAR
        key = key if s == 0 else key[m.rot][m.rot]
        near = [t for t in np.argsort(key, kind="stable") if t != b]
        gm.q[0, s], gm.lab[0, s], gm.lq[0, s], gm.bhp[0, s] = 0, False, 0, 0
        gm.set_lab(0, s, b)
        for i, t in enumerate(near[:growth + labs - 1]):
            if i < labs - 1:
                gm.set_lab(0, s, t)
            else:
                gm.set_growth(0, s, t, 4)
    gm.money[:], gm.cons[:] = money, 2
    return gm


def shape(m, name, n=30, out=3, apart=4):
    """Units of side 0 as {hex: count}: `out` hexes in front of its lab."""
    r, c = divmod(m.base[0], m.W)

    def at(dr, dc=0):
        rr = int(np.clip(r + dr, 0, m.H - 1))
        t = rr * m.W + int(np.clip(c + out + dc, 0, m.W - 2))
        return t
    if name == "lump":
        return {at(0): n}
    if name == "halves":
        return {at(-apart): n - n // 2, at(apart): n // 2}
    if name == "line":
        k = max(1, round(n / 10))
        rows = [i - (k - 1) // 2 for i in range(k)]
        return {at(d): n // k + (i < n % k) for i, d in enumerate(rows)}
    if name == "strong_weak":
        w = n // 5
        return {at(0): n - w, at(-apart - 1, 3): w}
    raise ValueError(name)


def put(gm, s, units, g=0):
    """Place units ({hex: n} from side s's own corner) for side s of game g."""
    gm.units[g, s], gm.hp[g, s] = 0, 0
    for t, n in units.items():
        gm.set_units(g, s, gm.m.rot[t] if s else t, n)
    return gm


def scatter(rng, m, n, stacks, reach=7):
    """n units in random stacks, no further than `reach` from the own lab."""
    where = rng.choice(np.nonzero(m.ok & (m.D[m.base[0]] <= reach))[0], stacks, replace=False)
    k = rng.multinomial(n, rng.dirichlet(np.ones(stacks) * 2))
    return {int(t): int(x) for t, x in zip(where, k) if x}


# ---- playing out ----------------------------------------------------------------------------------------------------
def _run(job):
    gm, kind, seed, n, turns = job
    P = gm.G
    gm = gm.copy(np.repeat(np.arange(P), n))
    gm.turn[:], gm.limit[:] = 0, turns
    pair = []
    for s in (0, 1):                        # the same n sets of settings for every position: a fairer comparison
        a = bots.make(kind, P * n, seed * 2 + s)
        rng = np.random.default_rng([seed, s])
        for k in bots.VARIED:
            a.p[k] = a.p[k] * np.tile(np.exp(rng.normal(0, BOLD if k == "bold" else 0.2, n)), P)
        a.p["share"], a.p["pull"] = np.minimum(a.p["share"], 0.95), np.clip(a.p["pull"], 0.4, 0.92)
        pair.append(a)
    bots.play(gm, *pair)
    return value.lead(value.phi(gm)["total"]).reshape(P, n)


def worth(gm, n=24, turns=TURNS, kinds=KINDS, seed=0):
    """Worth of every game in gm for side 0.  n playouts per kind, in pairs: the same two players play the position from both
    sides, so a better or bolder player cancels out and the position is left."""
    P, per = gm.G, max(1, n // 2)
    size = max(1, 64 // per)                # small jobs: they fit the cache and share out evenly
    jobs = []
    for ki, kind in enumerate(kinds):
        for i in range(0, P, size):
            part = gm.copy(np.arange(i, min(i + size, P)))
            jobs.append((ki, i, 0, 1, (part, kind, seed * 100 + ki * 10, per, turns)))
            jobs.append((ki, i, 1, -1, (flip(part), kind, seed * 100 + ki * 10, per, turns)))
    out = np.zeros((len(kinds), P, per))
    for (ki, i, side, sign, _), r in zip(jobs, _play_all([j[-1] for j in jobs])):
        out[ki, i:i + len(r)] += sign * r / 2
    by_kind = out.mean(-1)
    all_ = out.transpose(1, 0, 2).reshape(P, -1)
    mean, err = all_.mean(1), all_.std(1, ddof=1) / np.sqrt(all_.shape[1]) if all_.shape[1] > 1 else np.full(P, np.inf)
    sure = (np.abs(np.sign(by_kind).sum(0)) == len(kinds)) & (abs(mean) > 2 * err)
    return dict(mean=mean, err=err, by_kind=by_kind, win=(all_ > 0.05).mean(1), sure=sure, all=all_)


def flip(gm):
    """The same position with the sides changed over (board turned 180 degrees)."""
    o = gm.copy()
    for k in ("units", "hp", "q", "lab", "bhp", "site", "work", "travel", "paid", "lq", "part", "making"):
        setattr(o, k, getattr(gm, k)[:, ::-1][:, :, gm.m.rot].copy())
    o.money, o.cons = gm.money[:, ::-1].copy(), gm.cons[:, ::-1].copy()
    return o


# ---- the three pictures -----------------------------------------------------------------------------------------------
def what_if(gm, t, n, side=0, within=6, plays=12, turns=TURNS, seed=0):
    """How the game goes with n units of hex t standing somewhere else: change in worth for each hex they can reach,
    each averaged with its neighbours."""
    m = gm.m
    if side:
        r = what_if(flip(gm), int(m.rot[t]), n, 0, within, plays, turns, seed)
        for k in ("gain", "err", "sure"):
            r[k] = r[k][m.rot]
        return r
    foe = gm.units[0, 1] > 0
    n = min(int(n), int(gm.units[0, 0, t]))
    spots = np.nonzero(m.ok & ~foe & (m.D[t] <= within))[0]
    spots = np.r_[t, spots[spots != t]]
    many = gm.copy(np.zeros(len(spots), int))
    one = many.hp[0, 0, t] / max(1, many.units[0, 0, t])
    i = np.arange(len(spots))
    many.units[i, 0, t] -= n
    many.hp[i, 0, t] -= n * one
    many.units[i, 0, spots] += n
    many.hp[i, 0, spots] += n * one
    w = worth(many, plays, turns, seed=seed)
    # a hex and its neighbours are nearly the same position: their mean has far less luck in it
    near = m.D[np.ix_(spots, spots)] <= 1
    near = near / near.sum(1, keepdims=True)
    mean, err = near @ w["mean"], np.sqrt(near ** 2 @ w["err"] ** 2)
    kinds = w["by_kind"] @ near.T
    out = dict(gain=np.full(m.T, np.nan), err=np.full(m.T, np.nan), sure=np.zeros(m.T, bool), now=float(mean[0]))
    d = kinds - kinds[:, :1]
    out["gain"][spots], out["err"][spots] = mean - mean[0], np.hypot(err, err[0])
    out["sure"][spots] = (abs(np.sign(d).sum(0)) == len(d)) & (abs(out["gain"][spots]) > 2 * out["err"][spots])
    return out


def best_growth(gm, within=3, quick=12, first=16, then=96, turns=TURNS, seed=0, say=None):
    """Where side 0 should put its next growth tile: the tile is started on the `quick` free hexes near its buildings where it is
    full soonest (known without playing) and the game played out.  On six positions of 45-63 hexes, choosing among the 10 quickest was as good
    as choosing among all, but for one where the count was mostly luck.  gain[x] = worth there less the average of the hexes tried; top = the best few, played more, each with its lead on the best one.
    With no con or money free it gets them, the same for every hex, so only the place differs."""
    m = gm.m
    own = (gm.q[0, 0] > 0) | gm.lab[0, 0]
    taken = (gm.units[0, 1] > 0) | (gm.q[0, 1] > 0) | gm.lab[0, 1] | (gm.site[0] > 0).any(0) | gm.lab[0, 0] | (gm.q[0, 0] >= 4)
    way = m.D[own].min(0) if own.any() else np.full(m.T, FAR)
    spots = np.nonzero(m.ok & ~taken & (way <= within))[0]
    out = dict(gain=np.full(m.T, np.nan), top=[])
    if not len(spots):
        return out
    turns_there = gm.con_work()[0][0, 0]
    spots = spots[np.lexsort((-m.D[m.base[1], spots], turns_there[spots].round(3)))][:quick]     # as quick: the one further from them
    g, i = gm.copy(np.zeros(len(spots), int)), np.arange(len(spots))
    g.site[i, 0, spots], g.work[i, 0, spots], g.paid[i, 0, spots] = GROWTH, B.Q_BT, B.Q_COST
    g.travel[i, 0, spots] = way[spots] * B.CON_TRAVEL
    g.cons[:, 0] = np.maximum(g.cons[:, 0], (g.site[:, 0] > 0).sum(-1))
    g.money[:, 0] = np.maximum(g.money[:, 0] - B.Q_COST, 0)
    if say:
        say(f"trying the {len(spots)} quickest hexes ...")
    w = worth(g, first, turns, seed=seed + 1)
    out["gain"][spots] = w["mean"] - w["mean"].mean()
    best = np.argsort(-w["mean"])[:4]
    if say:
        say("playing the best ones again ...")
    a = worth(g.copy(best), then, turns, seed=seed + 2)["all"]              # new luck, the same for every hex
    order = np.argsort(-a.mean(1))
    for k in order[:3]:
        d = a[order[0]] - a[k]
        out["top"].append(dict(hex=int(spots[best[k]]), worth=float(a[k].mean()), behind=float(d.mean()), err=float(d.std(ddof=1) / len(d) ** .5),
                               turns=int(np.ceil(turns_there[spots[best[k]]]))))
    return out


def turn_map(gm, t, n, side=0, need=1.0, tmax=30, labs=True, away=None):
    """Go-and-come-back map for n units on hex t.  spare[x] = turns to spare at x (-1 = no way back in time).
    need = theirs count as enough to stop us from need x n units on; need x n <= 1: nobody of theirs may be there first."""
    m = gm.m
    theirs = held(gm.units[:, 1 - side], m, tmax)
    if labs:                                # what their labs could make counts as on its way (the exact map); without: only what is there now
        theirs = theirs + made(gm.lq[:, 1 - side] / 4, m, tmax)
    shut = first_time(theirs, max(1.0, need * n))
    home = (gm.q[:, side] > 0) | gm.lab[:, side]
    if away:                                # not all the way home: any place enough of theirs need `away` turns to reach will do
        home = home | (shut >= away)
    A, L = turn_back(m, np.full(gm.G, t), home, shut, gm.wall()[:, side])
    ok = (A < NEVER) & (A <= L)
    return dict(first=A, last=L, spare=np.where(ok, np.minimum(L - A, 99), -1), shut=shut)


def bands(gm, t, n, side=0, need=1.0, away=7):
    """The dark of the turn-back map in shades of danger (user 2026-12-28): 5 = the edge of their base, they must answer and can kill us;
    3 = far enough out to run, and if they let us stand there a way in opens; 1 = far from everything, nobody cares; 0 = green.
    opens[x] = share of their tiles we could hit and get away from, standing at x with their units still where they are now.
    trap[x] = standing there we could no longer get away if they came now."""
    m = gm.m
    green = turn_map(gm, t, n, side, need, labs=False, away=away)["spare"][0] >= 0
    theirs = (gm.q[0, 1 - side] > 0) | gm.lab[0, 1 - side]
    out = dict(band=np.zeros(m.T, int), opens=np.zeros(m.T), trap=np.zeros(m.T, bool))
    if not theirs.any():
        return out
    near, gap = m.D[:, theirs].min(1), m.D[m.base[0], m.base[1]]
    out["band"] = np.where(m.ok & ~green & (gm.units[0, 1 - side] == 0), 1 + sum((near <= max(k + 1, round(gap * f))) for k, f in enumerate((0.1, 0.2, 0.4, 0.6))), 0)
    x = np.nonzero(out["band"] > 1)[0]                      # band 1 opens nothing
    shut = first_time(held(gm.units[:1, 1 - side], m, 30), max(1.0, need * n))
    home, wall = (gm.q[:1, side] > 0) | gm.lab[:1, side] | (shut >= away), gm.wall()[:1, side]
    beside = m.D[:, theirs] <= 1
    for i in range(0, len(x), 128):
        p = x[i:i + 128]
        A, L = turn_back(m, p, *(np.repeat(a, len(p), 0) for a in (home, shut, wall)))
        ok = (A < NEVER) & (A <= L)
        out["opens"][p] = (ok.astype(np.float32) @ beside.astype(np.float32) > 0).mean(1)
        out["trap"][p] = ~ok[np.arange(len(p)), p]
    return out


def best_placement(gm, side=0, chunk=5, rounds=6, tries=48, plays=8, keep=3, reach=None, turns=TURNS, seed=0, say=None):
    """Move our units about against a fixed enemy, keep what plays out better.  Everything found is played again with new
    luck at the end, so a lucky first count does not win.  Returns the best `keep`, and the start, best first."""
    if side:
        r = best_placement(flip(gm), 0, chunk, rounds, tries, plays, keep, reach, turns, seed, say)
        for x in r:
            x["units"] = x["units"][gm.m.rot]
        return r
    m, rng = gm.m, np.random.default_rng(seed)
    foe = np.nonzero(gm.units[0, 1])[0]
    e_home = np.nonzero((gm.q[0, 1] > 0) | gm.lab[0, 1])[0]
    far = np.ones(m.T, bool)
    if len(foe):
        far &= m.D[:, foe].min(1) > 2                               # not already in contact
    far &= m.D[:, e_home].min(1) > 2
    if reach is not None:
        far &= m.D[m.base[0]] <= reach
    spots = np.nonzero(m.ok & far)[0]
    n0 = gm.units[0, 0]
    if not n0.any():
        return []
    start = np.repeat(np.nonzero(n0)[0], np.ceil(n0[n0 > 0] / chunk).astype(int))
    sizes = np.concatenate([np.diff(np.r_[np.arange(0, n0[t], chunk), n0[t]]) for t in np.nonzero(n0)[0]]).astype(int)

    def games(ls):
        g = gm.copy(np.zeros(len(ls), int))
        g.units[:, 0], g.hp[:, 0] = 0, 0
        for i, l in enumerate(ls):
            np.add.at(g.units[i, 0], l, sizes)
        g.hp[:, 0] = g.units[:, 0] * B.UNIT_HP
        return g
    pop, seen = [start], {start.tobytes(): start}
    for r in range(rounds):
        cand = list(pop)
        while len(cand) < tries:
            c = pop[rng.integers(len(pop))].copy()
            kind = rng.random()
            if r == 0 or kind < 0.2:                                # somewhere quite different: 1-3 groups
                c = np.full(len(sizes), rng.choice(spots))
                for t in rng.choice(spots, rng.integers(0, 3)):
                    c[rng.random(len(c)) < 0.4] = t
            elif kind < 0.6:                                        # one chunk goes elsewhere
                c[rng.integers(len(c))] = rng.choice(spots)
            else:                                                   # one stack shifts by a hex or two
                t = rng.choice(c)
                c[c == t] = rng.choice(spots[m.D[t, spots] <= 2]) if (m.D[t, spots] <= 2).any() else t
            cand.append(c)
        w = worth(games(cand), plays, turns, seed=seed * 50 + r + 1)
        top = np.argsort(-w["mean"])[:6]
        pop = [cand[i] for i in top]
        for i in top:
            seen[games([cand[i]]).units[0, 0].tobytes()] = cand[i]
        if say:
            say(f"round {r + 1}: best {w['mean'][top[0]]:+.3f}")
    last = [start] + [c for c in list(seen.values())[::-1] if not np.array_equal(c, start)]
    w = worth(games(last), 16, turns, seed=seed * 50 + 48)              # two sieves: all found, then the best dozen
    last = [start] + [last[i] for i in np.argsort(-w["mean"]) if i][:12]
    w = worth(games(last), 48, turns, seed=seed * 50 + 49)
    order = [i for i in np.argsort(-w["mean"]) if i][:keep] + [0]
    return [dict(units=games([last[i]]).units[0, 0], worth=float(w["mean"][i]), err=float(w["err"][i]), sure=bool(w["sure"][i]),
                 by_kind=dict(zip(KINDS, np.round(w["by_kind"][:, i], 3).tolist())), start=bool(i == 0)) for i in order]


def text(gm, g=0):
    """The board as text: number = units (a: ours, b: theirs), # lab, + growth, . empty."""
    m, out = gm.m, []
    for r in range(m.H):
        row = "  " if r % 2 else ""
        for c in range(m.W - r % 2):
            t = r * m.W + c
            u = gm.units[g, :, t]
            s = f"a{u[0]}" if u[0] else f"b{u[1]}" if u[1] else "#" if gm.lab[g, :, t].any() else "+" if gm.q[g, :, t].any() else "."
            row += f"{s:4s}"
        out.append(row)
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=["best", "whatif", "compare"])
    ap.add_argument("shapes", nargs="*")
    ap.add_argument("--enemy", default="lump")
    ap.add_argument("--start", default="lump")
    ap.add_argument("--units", type=int, default=30)
    ap.add_argument("--group", type=int, default=8)
    ap.add_argument("--turns", type=int, default=TURNS)
    ap.add_argument("--seed", type=int, default=0)
    a = ap.parse_args()
    gm = midgame()
    m = gm.m
    put(gm, 1, shape(m, a.shapes[1] if a.what == "compare" else a.enemy, a.units))
    put(gm, 0, shape(m, a.shapes[0] if a.what == "compare" else a.start, a.units))
    if a.what == "compare":
        w = worth(gm, 160, a.turns, seed=a.seed)
        print(text(gm))
        print(f"{a.shapes[0]} v {a.shapes[1]}: {w['mean'][0]:+.3f} +- {w['err'][0]:.3f}  by kind {np.round(w['by_kind'][:, 0], 3)}  sure {w['sure'][0]}")
    elif a.what == "whatif":
        t = int(gm.units[0, 0].argmax())
        w = what_if(gm, t, a.group, turns=a.turns, seed=a.seed)
        print(text(gm))
        for x in np.argsort(-np.nan_to_num(w["gain"], nan=-9))[:8]:
            print(f"row {m.r[x]} col {m.c[x]}: {w['gain'][x]:+.3f} +- {w['err'][x]:.3f} {'sure' if w['sure'][x] else ''}")
    else:
        for r in best_placement(gm, turns=a.turns, seed=a.seed, say=print):
            g = gm.copy()
            g.units[0, 0], g.hp[0, 0] = r["units"], r["units"] * B.UNIT_HP
            print("\n" + ("START " if r["start"] else "") + f"worth {r['worth']:+.3f} +- {r['err']:.3f} {r['by_kind']} {'sure' if r['sure'] else 'not sure'}")
            print(text(g))


if __name__ == "__main__":
    main()
