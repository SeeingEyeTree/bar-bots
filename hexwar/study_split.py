"""python study_split.py [net-own:net-own net-better2:net-better2 ...]: does a player keep small groups out in the threat bands?
Small group = away from its biggest cluster (over 2 hexes), at most a third of its army, nearer their tiles than its own.  First line: the saved games the user won."""
import glob
import json
import sys
from pathlib import Path

import numpy as np

import bots
import position as P
from core import HexWar, get_map
from study_bands import band
from study_pins import clusters


def look(U, E, m, tot):
    """U = {hex: units} of both sides, E = their tiles of both sides, seen for side 0."""
    D = m.D
    if not U[0] or not E[1] or not E[0]:
        return
    tot["turns"] += 1
    C, A, foe = clusters(U[0], D), sum(U[0].values()), sum(U[1].values())
    small = 0
    for g in C[1:]:
        n = sum(U[0][x] for x in g)
        d = min(D[x, y] for x in g for y in E[1])
        if n > A / 3 or d >= min(D[x, y] for x in g for y in E[0]):
            continue
        small += n
        tot["band"][int(band(np.array(d)))] += n
        tot["held"] += sum(u for e, u in U[1].items() if D[e, g].min() <= 3 and D[e, g].min() < D[e, C[0]].min()) / max(foe, 1)
    tot["with"] += small > 0
    tot["share"] += small / A


def new():
    return dict(turns=0, band=np.zeros(6), held=0.0, share=0.0, **{"with": 0})


def say(name, t):
    n, w = max(t["turns"], 1), max(t["with"], 1)
    print(f"{name:28s} small group out {100 * t['with'] / n:3.0f}% of turns, {100 * t['share'] / w:2.0f}% of the army, holding {100 * t['held'] / w:2.0f}% of theirs; "
          f"unit-turns in band 1-5: {' '.join(f'{100 * x / max(t['band'].sum(), 1):.0f}%' for x in t['band'][1:])}", flush=True)


def games(a, b, G=24):
    import ppo
    gm = HexWar(G, "small")
    pl = [ppo.NetBot(k[4:], i) if k.startswith("net-") else bots.make(k, G, i + 1, 0.1) for i, k in enumerate((a, b))]
    t = new()
    while not gm.done.all():
        for g in np.nonzero(~gm.done)[0]:
            U = [{int(x): int(gm.units[g, s, x]) for x in np.nonzero(gm.units[g, s])[0]} for s in (0, 1)]
            look(U, [np.nonzero(gm.bhp[g, s] > 0)[0].tolist() for s in (0, 1)], gm.m, t)
        f = gm.step(pl[0].act(gm, 0), pl[1].act(gm, 1))
        pl[0].after(gm, 0, f), pl[1].after(gm, 1, f)
    say(f"{a} v {b}", t)
    print(f"{'':28s} won {100 * (gm.winner == 0).mean():.0f}%, {gm.turn.mean():.0f} turns, at the end quarters {gm.q[:, 0].sum(-1).mean():.0f}, labs {gm.lab[:, 0].sum(-1).mean():.1f}, cons {gm.cons[:, 0].mean():.1f}", flush=True)


def main():
    if len(sys.argv) < 2 or sys.argv[1] == "user":
        t = new()
        for fn in glob.glob(str(Path(__file__).parent / "games" / "*you_v*.json")):
            d = json.load(open(fn))
            for f in d["frames"]:
                look([{x[1]: x[2] for x in f["cells"] if x[0] == s and x[2]} for s in (0, 1)], [[x[1] for x in f["cells"] if x[0] == s and (x[4] or x[5])] for s in (0, 1)], get_map(d["size"]), t)
        say("the user", t)
    for x in [x for x in sys.argv[1:] if ":" in x]:
        games(*x.split(":"))


if __name__ == "__main__":
    main()
