"""python check.py [part ...]: does the game do what README.md says?  Prints expected v measured, exit code 1 on a FAIL.
Parts run side by side: rules combat targets eco quarters turnback games reward position gym"""
import os

for _k in ("OPENBLAS_NUM_THREADS", "OMP_NUM_THREADS"):
    os.environ.setdefault(_k, "1")
import sys  # noqa: E402
import time  # noqa: E402

import numpy as np  # noqa: E402

import bar_values as B  # noqa: E402
import bots  # noqa: E402
import position as P  # noqa: E402
import value  # noqa: E402
from core import B_LAB, B_MEND, B_UNIT, GROWTH, HexWar, Orders, STATE, get_map  # noqa: E402
from routes import NEVER  # noqa: E402


def row(name, expected, measured, ok=None):
    return (name, expected, measured, ok)


def bare(G=1, size="small", limit=400):
    """A board with nothing but each side's lab."""
    gm = HexWar(G, size, limit)
    gm.q[:], gm.bhp[:], gm.lab[:], gm.lq[:], gm.money[:] = 0, 0, False, 0, 0
    for s in (0, 1):
        gm.set_lab(slice(None), s, gm.m.base[s])
    return gm


def idle(gm, n=1):
    o = Orders(gm.G, gm.m.T)
    for _ in range(n):
        gm.step(o, o)


def rules():
    out, G = [], 12
    gm = HexWar(G, "small", 250)
    a, b = bots.make("random", G, 1), bots.make("random", G, 2)
    rng, bad = np.random.default_rng(5), []

    def look(gm):
        if (gm.money < -1e-6).any() or (gm.units < 0).any() or (gm.cons < 0).any() or (gm.hp < 0).any() or (gm.bhp < 0).any():
            bad.append("negative")
        if (gm.units > 0).all(1).any():
            bad.append("shared hex")
        if ((gm.site > 0).sum(-1) > gm.cons).any():
            bad.append("sites over cons")
        if (gm.units * B.UNIT_HP < gm.hp - 1e-6).any() or ((gm.units > 0) & (gm.hp <= 0)).any():
            bad.append("hp and units differ")
        if ((gm.q > 0) & gm.lab).any() or (((gm.q > 0) | gm.lab | (gm.site > 0)).all(1)).any():
            bad.append("two buildings on a hex")
        if (gm.lab != (gm.lq > 0)).any() or (gm.lq > 4).any() or (gm.part > 4).any() or (gm.part < 0).any():
            bad.append("lab quarters")
        if gm.units[:, :, ~gm.m.ok].any():
            bad.append("off the map")
    while not gm.done.all():
        before = gm.units.sum(-1)
        oa, ob = a.act(gm, 0), b.act(gm, 1)
        for o in (oa, ob):                          # nonsense orders on top: too many units, off the map, below zero
            o.move += rng.integers(-3, 4, o.move.shape).astype(np.int32) * (rng.random(o.move.shape) < 0.05)
        live = ~gm.done
        gm.step(oa, ob)
        if (gm.units.sum(-1) - before > gm.lab.sum(-1) + 1)[live].any():
            bad.append("units from nothing")
        look(gm)
    out.append(row("random games keep the rules", "no fault", f"{sorted(set(bad)) or 'none'} in {int(gm.turn.sum())} turns", not bad))
    # turned board, repeatability
    kinds = ("front", "weak")
    res = []
    for turned in (0, 1, 0):
        gm, rec = P.midgame(turns=100).copy([0] * 4), []
        P.put(gm, 0, P.shape(gm.m, "lump")), P.put(gm, 1, P.shape(gm.m, "strong_weak"))
        for g in range(4):
            P.put(gm, 0, P.shape(gm.m, "lump"), g), P.put(gm, 1, P.shape(gm.m, "strong_weak"), g)
        x, y = bots.make(kinds[0], 4, 3, .2), bots.make(kinds[1], 4, 4, .2)
        if turned:
            bots.play(P.flip(gm), y, x, each=lambda g: rec.append(P.flip(g)))
        else:
            bots.play(gm, x, y, each=lambda g: rec.append(g.copy()))
        res.append(rec)

    def same(p, q):
        return len(p) == len(q) and all(np.allclose(getattr(i, k), getattr(j, k)) for i, j in zip(p, q) for k in STATE if k not in ("winner",))
    out.append(row("same seed, same game", "identical", same(res[0], res[2]), same(res[0], res[2])))
    out.append(row("board turned 180 degrees, sides changed", "same game", same(res[0], res[1]), same(res[0], res[1])))
    # movement cases
    m = get_map("small")
    c = 6 * m.W + 8
    e, w = m.nb[c, 0], m.nb[c, 3]

    def move(ua, ub, da, db):
        gm = bare()
        P.put(gm, 0, ua)
        for t, n in ub.items():
            gm.set_units(0, 1, t, n)
        o = [Orders(1, m.T), Orders(1, m.T)]
        for k, dd in enumerate((da, db)):
            for t, (d, n) in dd.items():
                o[k].move[0, t, d] = n
        gm._move(np.stack([o[0].move, o[1].move], 1))
        return gm.units[0]
    u = move({c: 5}, {e: 5}, {c: (0, 5)}, {e: (3, 5)})
    out.append(row("two stacks swapping places", "both stop", (int(u[0, c]), int(u[1, e])), u[0, c] == 5 and u[1, e] == 5))
    u = move({w: 6}, {e: 5}, {w: (0, 6)}, {e: (3, 5)})
    out.append(row("both enter an empty hex, 6 v 5", "the 6 get it", (int(u[0, c]), int(u[1, e])), u[0, c] == 6 and u[1, e] == 5))
    u = move({w: 5}, {e: 5}, {w: (0, 5)}, {e: (3, 5)})
    out.append(row("the same, 5 v 5", "nobody", int(u[:, c].sum()), u[:, c].sum() == 0))
    u = move({c: 5}, {e: 5}, {c: (0, 5)}, {e: (0, 5)})
    out.append(row("into a hex they all leave", "allowed", int(u[0, e]), u[0, e] == 5))
    u = move({c: 5}, {e: 5}, {c: (0, 5)}, {e: (0, 4)})
    out.append(row("into a hex they partly leave", "stopped", int(u[0, c]), u[0, c] == 5))
    e2, got = m.nb[e, 0], []
    for side, q in ((1, 4), (1, 0), (0, 4)):        # c, e, e2 in a row; growth on e and e2: theirs, theirs with e shot down, ours
        gm = bare()
        gm.set_growth(0, side, e, q), gm.set_growth(0, side, e2, 4)
        gm.set_units(0, 0, c, 5)
        for t in (c, e):
            o = Orders(1, m.T)
            o.move[0, t, 0] = 5
            gm._move(np.stack([o.move, np.zeros_like(o.move)], 1))
        got.append("edge" if gm.units[0, 0, e] else "next" if gm.units[0, 0, e2] else "out")
    out.append(row("two steps into growth: theirs, theirs with the edge one dead, ours", "edge, next, next", got, got == ["edge", "next", "next"]))
    d = m.D[m.ok][:, m.ok]
    n1 = (d == 1).sum(1).max()
    out.append(row("hex distances", "symmetric, 6 neighbours", (bool((d == d.T).all()), int(n1)), (d == d.T).all() and n1 == 6))
    return out


def combat():
    m = get_map("small")
    c = 6 * m.W + 8

    def fight(ua, ub, turns=60):
        gm = bare()
        P.put(gm, 0, ua)
        for t, n in ub.items():
            gm.set_units(0, 1, t, n)
        k = 0
        while (gm.units.sum(-1) > 0).all() and k < turns:
            idle(gm)
            k += 1
        return [int(x) for x in gm.units[0].sum(-1)], k
    nb = m.nb[c]
    a, k = fight({c: 30}, {nb[0]: 10, nb[2]: 10, nb[4]: 10})
    b, k2 = fight({c: 30}, {nb[0]: 30})
    d, _ = fight({c: 10}, {nb[0]: 5})
    return [row("30 on one hex v 3 x 10 round it", "the three win, over half left", f"{a[0]} v {a[1]} left, {k} turns", a[0] == 0 and a[1] >= 15),
            row("30 v 30, one hex each", "even", f"{b[0]} v {b[1]} left, {k2} turns", b[0] == b[1]),
            row("10 v 5", "Lanchester square: about 8.7 left", f"{d[0]} v {d[1]}", d[1] == 0 and 8 <= d[0] <= 10)]


def targets():
    m = get_map("small")
    t = 6 * m.W + 8
    res = {}
    for f in (0, 1):
        gm = bare()
        gm.set_growth(0, 1, t, 4)
        gm.set_units(0, 1, t, 10)
        P.put(gm, 0, {m.nb[t, 3]: 10, m.nb[t, 2]: 10})
        o = Orders(1, m.T)
        o.focus[:] = f
        k = dead = 0
        while gm.units[0, 0].sum() and k < 40 and not dead:
            gm.step(o, Orders(1, m.T))
            k += 1
            dead = k if gm.q[0, 1, t] == 0 else 0
        res[f] = (dead or 99, 20 - int(gm.units[0, 0].sum()))
    gm = bare()
    gm.set_growth(0, 1, t, 4)
    P.put(gm, 0, {t: 3})
    q = []
    while gm.q[0, 1, t] and len(q) < 30:
        idle(gm)
        q.append(int(gm.q[0, 1, t]))
    fast = res[1][0] < res[0][0]
    rate = [res[f][1] / res[f][0] for f in (0, 1)]
    return [row("defended growth tile: buildings first v units first", "tile dead sooner, more units lost a turn",
                f"turn {res[1][0]} v {res[0][0]}, {rate[1]:.1f} v {rate[0]:.1f} lost a turn", fast and rate[1] > rate[0]),
            row("3 Incisors alone v a full growth tile", "about 8 turns, quarter by quarter", f"{len(q)} turns, quarters left {q}", 7 <= len(q) <= 9 and set(q) == {0, 1, 2, 3, 4})]


def eco():
    G = 6
    gm, inc = HexWar(G, "small", 400), []
    bots.play(gm, bots.make("eco", G, 1, .1), bots.make("eco", G, 2, .1), 170, lambda g: inc.append(g.income().mean() / B.TURN_S))
    inc = np.array(inc)
    a, b = np.searchsorted(inc, 100), np.searchsorted(inc, 600)
    dbl = (b - a) * B.TURN_S / 60 / np.log2(inc[min(b, len(inc) - 1)] / inc[a])
    return [row("eco: income doubling, 100 to 600 meq/s", "1.7 to 2.5 min", f"{dbl:.2f} min (600 at {b * B.TURN_S / 60:.1f} min)", 1.6 <= dbl <= 2.6)]


def quarters():
    m = get_map("small")
    out = []
    for name, t, near, want in (("beside a lab", m.nb[m.base[0], 0], 0, (3, 10)), ("beside three full growth tiles", 6 * m.W + 8, 3, (4, 13)),
                                ("alone, 5 from the lab", 6 * m.W + 8, 0, (25 + 8, 64 + 8))):
        gm = bare()
        gm.money[:] = 1e5
        for d in range(near):
            gm.set_growth(0, 0, m.nb[t, d], 4)
        o = Orders(1, m.T)
        o.build[0, t] = GROWTH
        when, inc, k = {}, [], 0
        while len(when) < 4 and k < 120:
            gm.step(o, Orders(1, m.T))
            k += 1
            when.setdefault(int(gm.q[0, 0, t]), k) if gm.q[0, 0, t] else None
        got = (when.get(1), when.get(4))
        travel = 1.67 if name != "alone, 5 from the lab" else 0
        ok = abs(got[0] - want[0] - travel) <= 2 and abs(got[1] - want[1] - travel) <= 4
        out.append(row(f"growth {name}: first quarter, full", f"{want[0]}, {want[1]} (+{travel:.0f} travel)", got, ok))
    gm = bare()
    gm.money[:], gm.cons[:] = 1e5, 3
    t = 6 * m.W + 8
    gm.set_growth(0, 0, t, 2)
    o = Orders(1, m.T)
    o.build[0, t] = GROWTH
    gm.step(o, Orders(1, m.T))
    gm.set_units(0, 1, t, 1)
    q0 = int(gm.q[0, 0, t])
    idle(gm)
    got = (int(gm.cons[0, 0]), int(gm.site[0, 0, t]), int(gm.q[0, 0, t]))
    out.append(row("enemy steps on a tile being built", "one con and the open quarter lost, quarters stay", f"cons 3 -> {got[0]}, site {got[1]}, quarters {q0} -> {got[2]}",
                   got == (2, 0, q0)))
    # labs in quarters
    make = Orders(1, m.T)
    make.build[0, m.base[0]] = B_UNIT
    got = []
    for q in (1, 2, 3, 4):
        gm = bare()
        gm.money[:] = 1e5
        gm.set_lab(0, 0, m.base[0], q)
        for _ in range(12):
            gm.step(make, Orders(1, m.T))
        got.append(int(gm.units[0, 0].sum()))
    out.append(row("units in 12 turns from 1, 2, 3, 4 quarters of a lab", "3, 6, 9, 12", got, got == [3, 6, 9, 12]))
    full = {}
    for name in ("helps itself", "makes units"):
        gm = bare()
        gm.money[:] = 1e5
        o = Orders(1, m.T)
        o.build[0, t] = B_LAB
        gm.step(o, Orders(1, m.T))
        o.build[0, t], n = B_UNIT if name == "makes units" else 0, 1
        first = None
        while gm.lq[0, 0, t] < 4 and n < 400:
            gm.step(o, Orders(1, m.T))
            n += 1
            first = first or (n if gm.lq[0, 0, t] else None)
        full[name] = (first, n)
    out.append(row("a lab alone: first quarter, full", "same start, sooner full if it helps itself", full, full["helps itself"][0] == full["makes units"][0] and full["helps itself"][1] < full["makes units"][1]))
    gm = bare()
    gm.money[:] = 1e5
    gm.bhp[0, 0, m.base[0]] *= 0.45
    idle(gm)
    q0 = int(gm.lq[0, 0, m.base[0]])
    o = Orders(1, m.T)
    o.build[0, m.base[0]] = B_MEND
    for _ in range(60):
        gm.step(o, Orders(1, m.T))
    out.append(row("a lab shot to 45%, then mended", "2 quarters, then 4", (q0, int(gm.lq[0, 0, m.base[0]])), (q0, int(gm.lq[0, 0, m.base[0]])) == (2, 4)))
    return out


def turnback():
    """A front goes as deep as the map allows and back; theirs know its whole way and try to stand on it."""
    m, rng = get_map("small"), np.random.default_rng(3)
    caught, runs = {0: 0, 1: 0}, {0: 0, 1: 0}
    for late in (0, 1):
        for i in range(120):
            gm = P.midgame()
            gm.lab[0, 1], gm.lq[0, 1] = False, 0            # theirs = what stands there
            gm.set_growth(0, 1, m.base[1], 4)
            start = int(rng.choice(np.nonzero(m.ok & (m.D[m.base[0]] <= 5) & (m.D[m.base[0]] >= 3))[0]))
            free = np.nonzero(m.ok & (m.D[start] >= 4) & (m.D[m.base[0]] >= 4))[0]
            P.put(gm, 0, {start: 3})
            for t in rng.choice(free, 4, replace=False):
                gm.set_units(0, 1, t, 10)
            gm.hp[0, 0] *= 1e6                              # only the way counts here
            tm = P.turn_map(gm, start, 3)
            A, L = tm["first"][0], tm["last"][0]
            home, wall = (gm.q[0, 0] > 0) | gm.lab[0, 0], gm.wall()[0, 0]
            go = (A < NEVER) & ((A - L == 1) if late else (A <= L)) & (L >= 0) & ~home
            if not go.any():
                continue
            x = int(np.where(go, A + rng.random(m.T) * .5, -1).argmax())
            way = [x]
            while way[-1] != start:
                n = m.nb[way[-1]]
                way.append(int(next(y for y in n if y < m.T and A[y] == A[way[-1]] - 1 and not (wall[y] and wall[way[-1]]))))
            way.reverse()
            Lp = np.append(L.astype(int), -1)
            while not home[way[-1]]:
                n = m.nb[way[-1]]
                way.append(int(n[np.where(wall[way[-1]] & np.append(wall, False)[n], -2, Lp[n]).argmax()]))
            runs[late] += 1
            foes = [int(t) for t in np.nonzero(gm.units[0, 1])[0]]
            for k in range(1, len(way)):
                o, e = Orders(1, m.T), Orders(1, m.T)
                o.move[0, way[k - 1], list(m.nb[way[k - 1]]).index(way[k])] = 3
                moved = []
                for t in foes:                              # go for the hex of its way that can be reached with most to spare
                    todo = [(D := int(m.D[t, way[j]])) - (j - k + 1) + 0.01 * D for j in range(k, len(way))]
                    aim = way[k + int(np.argmin(todo))]
                    step = min((int(m.D[y, aim]), y) for y in m.nb[t] if y < m.T)
                    if t != aim and step[1] not in moved:
                        e.move[0, t, list(m.nb[t]).index(step[1])] = 10
                        moved.append(step[1])
                gm.step(o, e)
                foes = [int(t) for t in np.nonzero(gm.units[0, 1])[0]]
                if gm.units[0, 0, way[k]] == 0:
                    caught[late] += 1
                    break
    return [row("turns back on the last safe turn", "never cut off", f"{caught[0]} of {runs[0]} cut off", caught[0] == 0 and runs[0] > 60),
            row("one turn too deep", "sometimes cut off", f"{caught[1]} of {runs[1]} cut off", caught[1] > 0)]


PAIRS = [("front", "front"), ("weak", "weak"), ("eco", "eco"), ("rush", "rush"), ("front", "eco"), ("rush", "front"), ("rush", "eco"), ("weak", "front"),
         ("fronts2", "front"), ("allin", "weak")]


def one_pair(job):
    P._quiet()
    a, b, seed = job
    G = 12
    out = []
    for turned in (0, 1):
        x, y = (b, a) if turned else (a, b)
        gm, tr = HexWar(G, "small"), []
        t0 = time.time()
        bots.play(gm, bots.make(x, G, seed, .15), bots.make(y, G, seed + 1, .15),
                  each=lambda g: tr.append((value.lead(value.phi(g)["total"]), value.lead(value.reach(g)), g.done.copy())))
        out.append(dict(winner=gm.winner.copy(), turned=turned, tr=tr, turns=int(gm.turn.sum()), sec=time.time() - t0))
    return a, b, out


def games_jobs():
    return [(a, b, 100 * i + 7 * k) for i, (a, b) in enumerate(PAIRS) for k in range(2)]


def games(results):
    score, slot, hit = {}, [0, 0], {}
    turns = sec = 0
    for a, b, out in results:
        for r in out:
            w = r["winner"]
            turns, sec = turns + r["turns"], sec + r["sec"]
            wa = ((w == 1) if r["turned"] else (w == 0)).sum()
            wb = ((w == 0) if r["turned"] else (w == 1)).sum()
            s = score.setdefault((a, b), [0, 0, 0])
            s[0], s[1], s[2] = s[0] + int(wa), s[1] + int(wb), s[2] + int((w == 2).sum())
            slot[0] += int((w == 0).sum())
            slot[1] += int((w == 1).sum())
            if a != b:
                for k in range(19, len(r["tr"]), 20):
                    ph, re, dn = r["tr"][k]
                    ok = ~dn & (w < 2)
                    h = hit.setdefault((k + 1) // 20, [0, 0, 0])
                    h[0] += int(ok.sum())
                    h[1] += int(((ph > 0) == (w == 0))[ok].sum())
                    h[2] += int(((re > 0) == (w == 0))[ok].sum())
    n = sum(slot)
    z = abs(slot[0] - n / 2) / (n ** .5 / 2)
    out = [row("side 0 v side 1, all games", "about half each", f"{slot[0]} v {slot[1]} ({z:.1f} sigma)", z < 3)]
    for (a, b), s in score.items():
        out.append(row(f"{a} v {b}", "-", f"{s[0]} : {s[1]}, {s[2]} draws"))
    lo = [v for k, v in hit.items() if k <= 10]
    n, p, q = (sum(x[i] for x in lo) for i in range(3))
    out.append(row("later winner ahead on phi, to 10:00", "over 0.5 (human games 0.71)", f"{p / n:.2f} (n {n})", p / n > 0.55))
    out.append(row("  by minute 1..15", "-", " ".join(f"{hit[k][1] / hit[k][0]:.2f}" for k in sorted(hit) if k <= 15 and hit[k][0] > 20)))
    out.append(row("later winner ahead on reach, to 10:00", "-", f"{q / n:.2f}"))
    out.append(row("speed, small map, both bots thinking", "-", f"{turns / sec:.0f} turns/s a core"))
    return out


def position():
    """Runs in the main process: worth() itself uses the pool."""
    gm = P.midgame()
    m, rng = gm.m, np.random.default_rng(11)
    out = []
    # mirrored, plainly bad, repeatable
    three = gm.copy([0, 0, 0])
    r, c = divmod(m.base[0], m.W)
    for g, (a, b) in enumerate([(P.shape(m, "lump"), P.shape(m, "lump")), ({r * m.W: 30}, {int(m.rot[r * m.W + c + 3]): 30}), (P.shape(m, "strong_weak"), P.shape(m, "halves"))]):
        P.put(three, 0, a, g), P.put(three, 1, b, g)
    w1, w2 = P.worth(three, 48, seed=1), P.worth(three, 48, seed=2)
    out.append(row("mirrored position", "0", f"{w1['mean'][0]:+.3f} +- {w1['err'][0]:.3f}", abs(w1["mean"][0]) < 3 * w1["err"][0]))
    out.append(row("army behind our base, theirs at the edge of our eco", "clearly below 0", f"{w1['mean'][1]:+.3f} +- {w1['err'][1]:.3f}", w1["mean"][1] < -2 * w1["err"][1]))
    gap = abs(w1["mean"] - w2["mean"]) / np.hypot(w1["err"], w2["err"])
    out.append(row("two runs of the same positions", "within 3 errors", np.round(gap, 1).tolist(), (gap < 3).all()))
    # does the reach formula know who stands better?
    n = 120
    many = gm.copy(np.zeros(n, int))
    for g in range(n):
        for s in (0, 1):
            P.put(many, s, P.scatter(rng, m, 30, int(rng.integers(1, 5))), g)
    many.units[(many.units > 0).all(1, keepdims=True).repeat(2, 1)] = 0
    keep = (many.units.sum(-1) == 30).all(-1)
    many = many.copy(np.nonzero(keep)[0])
    w = P.worth(many, 12, seed=3)
    re = value.lead(value.reach(many))
    clear = abs(w["mean"]) > 2 * w["err"]
    acc = ((re > 0) == (w["mean"] > 0))[clear].mean()
    err = 0.5 / clear.sum() ** .5
    cor = np.corrcoef(re, w["mean"])[0, 1]
    out.append(row("equal armies placed at random: reach picks the better side", "clearly over 0.5, else its weight stays 0",
                   f"{acc:.2f} +- {err:.2f} of {clear.sum()} clear ones, correlation {cor:+.2f}"))
    out.append(row("  how much placement alone decides", "-", f"worth spreads {w['mean'].std():.3f} (error {w['err'].mean():.3f})"))
    return out


def reward():
    G = 4
    gm = HexWar(G, "small", 120)
    a, b = bots.make("front", G, 1, .1), bots.make("rush", G, 2, .1)
    rw = value.Reward(gm, phi=1.0, reach=1.0, gamma=0.99)
    first, tot, k = rw.lead.copy(), np.zeros(G), 0
    gap = 0.0
    rw2 = value.Reward(P.flip(gm), phi=1.0, reach=1.0, gamma=0.99)
    while not gm.done.all():
        bots.play(gm, a, b, 1)
        r, parts = rw(gm)
        r2, _ = rw2(P_flip_all(gm))
        gap = max(gap, abs(r + r2).max())
        tot += 0.99 ** k * r
        k += 1
    win = np.where(gm.winner == 0, 1.0, np.where(gm.winner == 1, -1.0, 0.0))
    want = win * 0.99 ** (gm.turn - 1) - first
    return [row("turn rewards add up", "discounted result - first lead", f"largest gap {abs(tot - want).max():.1e}", np.allclose(tot, want)),
            row("the two sides' rewards", "opposite (reach is worked out in 32 bits)", f"largest gap {gap:.1e}", gap < 1e-5)]


def P_flip_all(gm):
    o = P.flip(gm)
    o.winner = np.where(gm.winner == 0, 1, np.where(gm.winner == 1, 0, gm.winner)).astype(np.int8)
    return o


def gym():
    try:
        import gymnasium  # noqa: F401
        from gymnasium.utils.env_checker import check_env
    except ImportError:
        return [row("gymnasium check_env", "passes", "gymnasium is not here: run with hexwar/.venv/Scripts/python", None)]
    import warnings

    from env import HexWarEnv
    out = []
    for kw in (dict(opponent="front"), dict(opponent="weak", position=True)):
        with warnings.catch_warnings(record=True) as ws:
            warnings.simplefilter("always")
            env = HexWarEnv(**kw)
            check_env(env, skip_render_check=True)
        obs, info = env.reset(seed=1)
        rng, n, t0, end = np.random.default_rng(0), 0, time.time(), False
        while not end and n < 400:
            obs, r, end, cut, info = env.step(env.sample(rng))
            n += 1
        out.append(row(f"check_env {kw}", "passes", f"passes, {len(ws)} warnings {[str(w.message)[:90] for w in ws][:2]}; game over after {n} turns, {n / (time.time() - t0):.0f} turns/s", end))
    return out


def gpu():
    """The rules in PyTorch against core.py: the same orders in both, compared every turn; then what a player sees and may do."""
    try:
        import torch
    except ImportError:
        return [row("the rules in PyTorch", "the same game", "PyTorch is not here", None)]
    import env
    import gpu as Q
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    G, bad, turns = 32, {}, 0
    rng = np.random.default_rng(5)

    def off(name, a, b, tol=1e-6):
        d = abs(np.asarray(a, float) - np.asarray(b, float)).max()
        if d > tol:
            bad[name] = max(bad.get(name, 0), float(d))
    for a, b in (("front", "weak"), ("random", "rush"), ("random", "random")):
        gm = HexWar(G, "small", 160)
        w = Q.War(1, "small", dev, torch.float64).load(gm)
        pa, pb = bots.make(a, G, 1), bots.make(b, G, 2)
        while not gm.done.all():
            if turns % 5 == 0:
                x = Q.Seats(w)
                got, mk = Q.facts(w, x), Q.masks(w, x)
                pick = [(torch.rand(k.shape, device=dev) * k).argmax(-1) for k in mk]
                o3 = Q.orders(w, *pick, x)
                for s in (0, 1):
                    for name, u, v in zip(("planes", "flat"), env.facts(gm, s), got):
                        off(name, u, v[s::2].cpu(), 1e-5)
                    for name, u, v in zip(("may move", "may target", "may make", "may build"), env.masks(gm, s), mk):
                        off(name, u, v[s::2].cpu())
                    o = env.orders(gm, s, *(p[s::2].cpu().numpy() for p in pick))
                    for name, u, v in zip(("order move", "order target", "order build"), (o.move, o.focus, o.build), o3):
                        off(name, u, v[:, s].cpu())
            oa, ob = pa.act(gm, 0), pb.act(gm, 1)
            for o in (oa, ob):
                o.move += rng.integers(-3, 4, o.move.shape).astype(np.int32) * (rng.random(o.move.shape) < 0.05)
            f = gm.step(oa, ob)
            pa.after(gm, 0, f)
            pb.after(gm, 1, f)
            both = [torch.as_tensor(np.stack([getattr(oa, k), getattr(ob, k)], 1), device=dev) for k in ("move", "focus", "build")]
            off("moves", f, w.step(*both).cpu())
            for k in STATE:
                off(k, getattr(gm, k), getattr(w, k).cpu(), 1e-4)
            turns += 1
    out = [row("the rules in PyTorch, same orders", "the same game", f"{bad or 'no difference'} in {turns * G} game turns", not bad)]
    G = 2048 if dev == "cuda" else 64
    w = Q.War(G, "small", dev)
    n, t0 = 60, None
    for i in range(n + 10):
        if i == 10:
            torch.cuda.synchronize() if dev == "cuda" else None
            t0 = time.time()
        x = Q.Seats(w)
        Q.facts(w, x)
        w.step(*Q.orders(w, *((torch.rand(k.shape, device=dev) * k).argmax(-1) for k in Q.masks(w, x)), x))
    torch.cuda.synchronize() if dev == "cuda" else None
    return out + [row(f"speed on {dev}, {G} games, both sides seen and moved", "-", f"{n * G / (time.time() - t0):,.0f} turns/s")]


PARTS = dict(rules=rules, combat=combat, targets=targets, eco=eco, quarters=quarters, turnback=turnback, games=None, reward=reward, position=None, gym=gym, gpu=gpu)


def main():
    want = sys.argv[1:] or list(PARTS)
    pool, t0 = P.pool(), time.time()
    jobs = {k: pool.submit(PARTS[k]) for k in want if PARTS[k]}
    gj = pool.map(one_pair, games_jobs()) if "games" in want else None
    pos = position() if "position" in want else None
    fail = 0
    for k in want:
        rows = games(list(gj)) if k == "games" else pos if k == "position" else jobs[k].result()
        print(f"\n== {k}")
        for name, exp, got, ok in rows:
            fail += ok is not None and not ok
            print(f"{'    ' if ok is None else 'ok  ' if ok else 'FAIL'} {name}: {got}" + (f"   [expected: {exp}]" if exp != "-" else ""))
    print(f"\n{fail} failed, {time.time() - t0:.0f} s")
    sys.exit(bool(fail))


if __name__ == "__main__":
    main()
