"""python study_bands.py: threat bands (user 2026-12-28) in the saved games: small groups of the user by band.
band = how near their buildings a dark hex is: 5 beside or on them, 4 = 2 hexes, 3 = 3-4, 2 = 5-6, 1 = further.  0 = green.
answer = they bring more units nearer over the next 3 turns; opens = their tiles we could hit and get home from here, if they stay where they are."""
import glob
import json
from pathlib import Path

import numpy as np

import position as P
from core import HexWar, get_map
from study_pins import board, clusters

HERE = Path(__file__).resolve().parent


def band(d):
    return np.select([d <= 1, d <= 2, d <= 4, d <= 6], [5, 4, 3, 2], 1)


def main():
    R = []
    for fn in sorted(glob.glob(str(HERE / "games" / "*you_v*.json"))):
        d = json.load(open(fn))
        m, F = get_map(d["size"]), d["frames"]
        D = m.D
        for i, f in enumerate(F[:-3]):
            U = [{x[1]: x[2] for x in f["cells"] if x[0] == s and x[2]} for s in (0, 1)]
            E = [[x[1] for x in f["cells"] if x[0] == s and (x[4] or x[5])] for s in (0, 1)]
            if len(U[0]) < 2 or not E[1]:
                continue
            C = clusters(U[0], D)
            A = sum(U[0].values())
            for g in C[1:]:
                n, t = sum(U[0][x] for x in g), max(g, key=lambda x: U[0][x])
                if n > A / 3:
                    continue
                gm = board(f, d["size"])
                tm = P.turn_map(gm, t, n)
                near = sum(u for e, u in U[1].items() if D[e, g].min() <= 3)
                fut = [{x[1]: x[2] for x in F[j]["cells"] if x[0] == s and x[2]} for s, j in ((1, i + 3), (0, i + 3))]
                then = sum(u for e, u in fut[0].items() if D[e, g].min() <= 3)
                left = sum(u for e, u in fut[1].items() if D[e, g].min() <= 3)
                ring = (D[:, E[1]] <= 1) & (tm["spare"][0] >= 0)[:, None]
                eco = min(D[x, y] for x in g for y in E[1])
                # is the hex dark seen from home?  the same group starting from our nearest building
                h = min(E[0], key=lambda y: D[t, y]) if E[0] else t
                green = P.turn_map(gm, h, n)["spare"][0][t] >= 0
                R.append((0 if green else int(band(np.array(eco))), n, near, then > near, max(0, n - left), ring.any(0).sum() / len(E[1]), then >= n))
    r = np.array(R, float)
    print("band  group-turns  size  theirs near  answer in 3 turns  as many as us there  lost in 3 turns  their tiles open from here")
    for b in range(6):
        x = r[r[:, 0] == b]
        if len(x):
            print(f"{'green' if b == 0 else b:>5}  {len(x):10d}  {x[:, 1].mean():4.1f}  {x[:, 2].mean():11.1f}  {100 * x[:, 3].mean():16.0f}%  {100 * x[:, 6].mean():18.0f}%  {100 * x[:, 4].sum() / x[:, 1].sum():14.0f}%  {100 * x[:, 5].mean():25.0f}%")


if __name__ == "__main__":
    main()
