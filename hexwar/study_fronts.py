"""First question: one strong front or two halves -- which keeps a weak front out of our eco?  (30 v 22 + 8)

    python study_fronts.py          prints the table of knowledge/learning/studies/2026-12-28_hexwar_one_front_or_two.md"""
import itertools

import numpy as np

import bots
import position as P
import value

START = ("lump", "halves")
OURS = ("front", "fronts2")             # one front, two equal fronts
THEIRS = (1, 2, 0)                      # back: both fronts turn back in time / the weak one goes all in / both go all in
N, JOBS, TURNS = 40, 4, 60


def run(job):
    start, ours, theirs, seed = job
    gm = P.midgame(turns=TURNS).copy(np.zeros(N, int))
    m = gm.m
    r, c = divmod(m.base[0], m.W)
    for g in range(N):
        P.put(gm, 0, P.shape(m, start, 30), g)
        d = -5 if g % 2 else 5          # their weak front in the north or the south
        P.put(gm, 1, {r * m.W + c + 3: 22, (r + d) * m.W + c + 6: 8}, g)
    a = bots.make(ours, N, seed, .2)
    b = bots.make("weak", N, seed + 1, .2, fronts=(22, 8), back=theirs)
    lost, ate, kept = np.zeros(N), np.zeros(N), [gm.bhp.sum(-1)]

    def each(g):
        now = g.bhp.sum(-1)
        gone = np.maximum(prev["b"] - g.bhp, 0).sum(-1)
        lost[:], ate[:], prev["b"] = lost + gone[:, 0], ate + gone[:, 1], g.bhp.copy()
        kept.append(now)
    prev = {"b": gm.bhp.copy()}
    bots.play(gm, a, b, each=each)
    q = 965.0
    return lost / q, ate / q, value.lead(value.phi(gm)["total"]), gm.units.sum(-1)


def main():
    combos = list(itertools.product(START, OURS, THEIRS))
    res = list(P.pool().map(run, [(*c, 1000 + 10 * k) for c in combos for k in range(JOBS)]))
    print(f"{N * JOBS} games each, {TURNS} turns.  Quarters of growth shot down (a full tile = 4), mean +- error\n")
    print("| We start as | We play | Their weak front | We lose | They lose | Phi lead at the end |\n|---|---|---|---|---|---|")
    for i, (s, o, t) in enumerate(combos):
        x = [np.concatenate([y[k] for y in res[i * JOBS:(i + 1) * JOBS]]) for k in range(3)]
        f = [f"{v.mean():+.3f} +- {v.std() / len(v) ** .5:.3f}" if k == 2 else f"{v.mean():.1f} +- {v.std() / len(v) ** .5:.1f}" for k, v in enumerate(x)]
        print(f"| {dict(lump='one lump', halves='two halves')[s]} | {dict(front='one front', fronts2='two fronts')[o]} | {('both all in', 'turns back', 'all in, the 22 turn back')[t]} | {f[0]} | {f[1]} | {f[2]} |")


if __name__ == "__main__":
    main()
