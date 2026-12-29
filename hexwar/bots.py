"""Scripted players.  One player plays all games of a batch; every setting may differ from game to game.

A bot thinks in fronts.  A front is a group of units with a strength; it goes to the best place it may go to, and it may go
wherever it can be, shoot a turn, and still get home before enough of theirs are in the way (routes.turn_back).  Enough is
counted against the units that can be there with it, not against its reinforcements still on the way.  A weak front
is the same thing with fewer units.  Nobody gathers or waits: new units walk to their front at once."""
import numpy as np

import bar_values as B
from core import B_CON, B_GROWTH, B_LAB, B_MEND, B_UNIT, LAB, Orders, View, pad
from routes import first_time, held, made, turn_back

SETTINGS = dict(
    share=0.5,          # of income to the army
    fronts=(1.0,),      # strength of each front, as shares of the army
    bold=1.0,           # theirs count as enough to stop us at this many times our strength
    support=0.6,        # how much our other units count for a front
    back=1,             # 1 = turns back in time, 0 = all in, only ever goes forward, 2 = only the strongest front turns back
    apart=5,            # fronts pick places at least this many hexes apart
    spread=1,           # 1 = no more than 10 on a hex near the enemy, 0 = lump
    eat=0.5,            # shoots buildings first when the units beside it are less than this x its own
    pull=0.75,          # how much a place still counts one hex further away
    guard=1.5,          # weight of enemies near our tiles against their buildings
    build=1,            # 0 = no eco or lab orders (position games)
    noise=0.05)
KINDS = {
    "front": dict(share=0.45, fronts=(1.0,)),
    "fronts2": dict(share=0.45, fronts=(0.5, 0.5)),
    "weak": dict(share=0.45, fronts=(0.8, 0.2)),
    "eco": dict(share=0.12, fronts=(1.0,), bold=0.7),
    "rush": dict(share=0.85, fronts=(1.0,), bold=1.8, guard=0.7),
    "allin": dict(share=0.45, fronts=(0.8, 0.2), back=0),
}
LATER = np.power(0.93, np.arange(1000)).astype(np.float32)       # a place counts less the longer the way there
VARIED = ("share", "bold", "support", "pull", "guard")


def make(kind, G, seed=0, vary=0.0, **over):
    if kind == "random":
        return RandomBot(G, seed)
    return FrontBot(G, seed, vary, **{**KINDS[kind], **over})


class RandomBot:
    def __init__(self, G, seed=0):
        self.rng = np.random.default_rng(seed)

    def act(self, gm, s):
        v, rng = View(gm, s), self.rng
        o = Orders(v.G, v.m.T)
        d = rng.integers(0, 8, (v.G, v.m.T))
        n = (v.units * rng.choice([1.0, 0.5, 0.25], d.shape)).astype(int)
        for k in range(6):
            o.move[:, :, k] = n * (d == k)
        o.focus[:] = rng.random(d.shape) < 0.5
        near = (pad(v.q + v.lab)[:, v.m.nb[:v.m.T]] > 0).any(-1)
        o.build[:] = np.where(v.lab, rng.choice([1, 1, 1, 2], d.shape), np.where(near, rng.choice([0, 0, 0, 1, 1, 2], d.shape), 0))
        return v.orders(o)

    def after(self, gm, s, flow):
        pass


class FrontBot:
    def __init__(self, G, seed=0, vary=0.0, **kw):
        self.p = {**SETTINGS, **kw}
        self.rng = np.random.default_rng(seed)
        self.G = G
        f = self.p.pop("fronts")
        f = np.asarray(f, float)
        self.w = np.broadcast_to(f / f.sum(-1, keepdims=True), (G, f.shape[-1])).copy()
        self.K = self.w.shape[1]
        for k in list(self.p):
            a = np.broadcast_to(np.asarray(self.p[k], float), (G,)).copy()
            if vary and k in VARIED:
                a = a * np.exp(self.rng.normal(0, vary, G))
            self.p[k] = a
        self.p["share"] = np.minimum(self.p["share"], 0.95)
        self.p["pull"] = np.clip(self.p["pull"], 0.4, 0.92)
        self.tag = None         # [g, front, hex] whose units are whose, seen from the side's own corner
        self.purse = np.zeros(G)
        self.new = []           # games that began again since the last turn

    def again(self, i):
        """Games i start afresh, from any position."""
        self.new, self.purse[i] = list(i), 0

    # ---- whose unit is whose
    def _tags(self, v):
        if self.tag is None:
            self.tag = np.zeros((v.G, self.K, v.m.T), np.int32)
            if self.K > 1:
                seen = {}
                for g in range(v.G):
                    key = v.units[g].tobytes() + self.w[g].tobytes()
                    if key not in seen:
                        seen[key] = self._split(v.m, v.units[g], self.w[g])
                    self.tag[g] = seen[key]
        for g in self.new:
            self.tag[g] = self._split(v.m, v.units[g], self.w[g]) if self.K > 1 else 0
        self.new = []
        over = self.tag.sum(1) - v.units
        for k in range(self.K):                         # losses, in turn from each front on the hex
            cut = np.minimum(np.maximum(over, 0), self.tag[:, k])
            self.tag[:, k] -= cut
            over -= cut
        new = v.units - self.tag.sum(1)
        have = self.tag.sum(-1)
        lack = self.w * v.units.sum(-1, keepdims=True) - have
        k = lack.argmax(1)
        self.tag[np.arange(v.G), k] += new

    def _split(self, m, u, w):
        """At the start: groups standing apart become fronts, biggest first; one lump is shared out."""
        out = np.zeros((self.K, m.T), np.int32)
        left, parts = set(np.nonzero(u)[0].tolist()), []
        while left:
            grp, todo = [], [left.pop()]
            while todo:
                x = todo.pop()
                grp.append(x)
                for y in [y for y in left if m.D[x, y] <= 2]:
                    left.discard(y)
                    todo.append(y)
            parts.append(grp)
        parts.sort(key=lambda p: -u[p].sum())
        if len(parts) == 1:
            grp = sorted(parts[0], key=lambda x: (m.r[x], m.c[x]))
            quota = np.round(np.cumsum(w) * u.sum()).astype(int)
            k = done = 0
            for x in grp:
                n = u[x]
                while n > 0:
                    take = n if k == self.K - 1 else min(n, quota[k] - done)
                    out[k, x] += take
                    n, done = n - take, done + take
                    if k < self.K - 1 and done >= quota[k]:
                        k += 1
        else:
            order = np.argsort(-w)
            for i, grp in enumerate(parts):
                k = order[min(i, self.K - 1)]
                out[k, grp] = u[grp]
        return out

    # ---- the turn
    def act(self, gm, s):
        v = View(gm, s)
        o = Orders(v.G, v.m.T)
        self._tags(v)
        self._fronts(v, o)
        if self.p["build"].any():
            self._build(v, o)
        return v.orders(o)

    def after(self, gm, s, flow):
        """Move the tags with the moves that went through."""
        m = gm.m
        f = flow[:, s]
        if s:
            f = np.roll(f[:, m.rot], 3, axis=2)
        nb, opp = m.nb[:m.T], np.array([3, 4, 5, 0, 1, 2])
        for k in range(self.K):
            mv = np.where(f > 0, self.sent[k], 0)
            p = np.concatenate([mv, np.zeros((len(mv), 1, 6), mv.dtype)], 1)
            self.tag[:, k] += p[:, nb, opp].sum(-1) - mv.sum(-1)

    def _fronts(self, v, o):
        m, G, p = v.m, v.G, self.p
        T, gi = m.T, np.arange(G)
        tmax = 12 if T < 500 else 22
        home = (v.q > 0) | v.lab
        e_home = (v.e_q > 0) | v.e_lab
        foe, mine = v.e_units, v.units
        theirs = held(foe, m, tmax) + made(v.e_lq / 4, m, tmax)
        # what a place is worth: their buildings we could shoot from there, and enemies near our tiles
        val = v.e_bhp / B.Q_HP * (1 + 0.5 * v.e_lab) + (v.e_site > 0)
        near = home
        for _ in range(3):                                  # within 3 hexes of our tiles
            near = near | pad(near)[:, m.nb[:T]].any(-1)
        intr = foe * near
        src = (val + p["guard"][:, None] * intr * 0.5).astype(np.float32)
        gain = np.zeros((G, T), np.float32)
        level = np.round(p["pull"] * 25) / 25               # few levels, so games share one table
        D60 = np.minimum(m.D, 60).astype(np.float32)
        for lv in np.unique(level):
            i = np.nonzero(level == lv)[0]
            idx = np.nonzero(src[i].any(0))[0]
            if len(idx):
                gain[i] = src[np.ix_(i, idx)] @ np.power(np.float32(lv), D60[idx])
        jitter = 1 + self.rng.random((G, T), dtype=np.float32) * p["noise"][:, None].astype(np.float32)
        gain = gain + 1e-4 * (100 - m.D[m.base[1]])         # nothing in sight: toward their base
        foe_near = (pad(foe)[:, m.nb[:T]] > 0).any(-1)
        crowd = np.zeros((G, T))
        taken = np.zeros((G, T), bool)
        self.sent = [None] * self.K
        self.goal = [None] * self.K
        for j, k in enumerate(np.argsort(-self.w.mean(0))):
            back = (p["back"] == 1) | ((p["back"] == 2) & (j == 0))
            tag = self.tag[:, k]
            n = tag.sum(-1)
            idx = np.nonzero(tag.any(0))[0]
            at = (tag[:, idx].astype(np.float32) @ np.minimum(m.D[idx], 99).astype(np.float32)) if len(idx) else np.zeros((G, T))
            at = np.where(tag > 0, at, 1e9).argmin(1)       # the middle hex of the front
            others = held(mine - tag, m, tmax) if self.K > 1 else np.zeros((1, 1, 1), np.float32)
            way = m.D[at]
            here = np.take_along_axis(held(tag, m, tmax), np.minimum(way + 1, tmax)[None].astype(np.int64), 0)[0]
            need = p["bold"][:, None] * (here + p["support"][:, None] * others)     # only who can be there with the front
            shut = np.maximum(first_time(theirs, np.maximum(need, 1)) - 1, 0)       # they shoot from the hex beside it
            A, L = turn_back(m, at, home, shut, v.e_bhp > 0)
            may = np.where(back[:, None], A + 1 <= L, way < 900) & m.ok | home     # its own tiles it may always defend
            sc = gain * LATER[np.where((back[:, None]) & ~home, A, way)] * jitter
            sc = np.where(may & ~(foe > 0), sc, -1) * np.where(taken, 0.3, 1)
            goal = np.where(n > 0, sc.argmax(1), m.base[0])
            goal = np.where(sc[gi, goal] > 0, goal, m.base[0])
            self.goal[k] = goal
            if self.K > 1:
                taken |= (m.D[goal] < p["apart"][:, None]) & (n > 0)[:, None]
            stays = may[gi, at] | (n == 0)                  # may stand and shoot where it is
            self.sent[k] = self._walk(v, o, tag, goal, stays, foe_near, crowd)
            o.move += self.sent[k]
        guns = np.minimum(pad(foe), B.GUNS)[:, m.nb[:T]].sum(-1)
        end = np.maximum(mine, crowd)
        o.focus[:] = guns < p["eat"][:, None] * np.minimum(end, B.GUNS)

    def _walk(self, v, o, tag, goal, stays, foe_near, crowd):
        """One step for every stack of a front, toward its goal; near the enemy no more than 10 on a hex."""
        m = v.m
        g, t = np.nonzero(tag)
        mv = np.zeros((v.G, m.T, 6), np.int32)
        if not len(g):
            return mv
        n = tag[g, t]
        nb = m.nb[t]
        D = np.minimum(m.D, 300)
        Dn = np.concatenate([D, np.full((1, m.T), 300, D.dtype)])
        foe = pad(v.e_units)
        cw = pad(crowd + 0.0)
        gg = g[:, None]
        to = goal[g]
        dn = Dn[nb, to[:, None]].astype(float)
        dn += 400 * ((foe[gg, nb] > 0) | (nb == m.T) | ((v.e_bhp[g, t] > 0)[:, None] & (pad(v.e_bhp)[gg, nb] > 0)))
        spread = self.p["spread"][g] > 0
        dn += np.minimum(cw[gg, nb] / B.GUNS, 3)[:] * (0.6 * spread)[:, None]
        dn += self.rng.random(dn.shape) * 0.05
        here = D[t, to].astype(float)
        fight = foe_near[g, t] & stays[g]
        near_nb = pad(foe_near)[gg, nb]
        # beside the enemy: hold and shoot; what is over 10 goes beside us to another hex that also reaches them
        side = dn - 1.5 * near_nb
        best = np.where(fight[:, None], side, dn).argmin(1)
        i = np.arange(len(g))
        closer = dn[i, best] < here + 0.01
        over = np.maximum(n - B.GUNS, 0)
        go = np.where(fight, np.where(spread & (dn[i, best] < 300), over, 0), np.where(closer, n, 0))
        go = np.where(fight & ~near_nb[i, best], 0, go)
        mv[g, t, best] = go
        # a stack over 10 walking near the enemy opens out over two hexes
        close = (D[t, to] <= 4) & ~fight & (n > B.GUNS) & spread & closer
        dn2 = dn.copy()
        dn2[i, best] = 1e6
        b2 = dn2.argmin(1)
        ok2 = close & (dn2[i, b2] < here + 1.01)
        half = np.where(ok2, n // 2, 0)
        mv[g, t, best] -= half
        mv[g, t, b2] += half
        end = m.nb[t, best]
        np.add.at(crowd, (g, np.where(go > 0, end, t)), n)
        return mv

    # ---- eco
    def _build(self, v, o):
        m, G, p = v.m, v.G, self.p
        T, on = m.T, p["build"] > 0
        army, foe = v.units.sum(-1), v.e_units.sum(-1)
        share = np.where(foe > 1.3 * army + 2, np.maximum(p["share"], 0.7), p["share"])     # behind: more army
        self.purse = np.minimum(self.purse + share * v.income, v.money)
        labs, sites = v.lab.sum(-1), (v.site > 0).sum(-1)
        eco = v.money - self.purse
        want_labs = np.maximum(1, np.ceil(share * v.income / B.UNIT_COST - 0.25))
        need_lab = on & ((v.lab | (v.site == LAB)).sum(-1) < want_labs)
        a_tile = 4 * B.Q_COST / 12                                          # what one con spends a turn
        want_cons = np.clip(np.ceil((1 - share) * v.income / a_tile), 1, 40)
        con = on & (v.cons < want_cons) & (labs > 0)
        n_unit = np.minimum(np.floor(self.purse / B.UNIT_COST), labs)
        # labs, those nearest to their base first
        d0 = m.D[m.base[1]].astype(float)
        rank = np.where(v.lab, d0 + 1000 * (v.lq < 4), 1e6).argsort(1).argsort(1)      # those still being built last: they help themselves
        o.build[:] = np.where(v.lab & (rank < (n_unit + con)[:, None]), B_UNIT, 0)
        o.build[:] = np.where(v.lab & con[:, None] & (rank == 0), B_CON, o.build)
        self.purse -= B.UNIT_COST * ((o.build == B_UNIT) * v.lq).sum(-1) / 4 * on
        # sites
        lend = (pad(v.q * B.Q_BP + v.lq * B.LQ_BP)[:, m.nb[:T]]).sum(-1)
        danger = held(v.e_units, m, 2)[2] > 0
        free = m.ok & ~v.lab & (v.site == 0) & (v.q < 4) & (v.e_q == 0) & ~v.e_lab & (v.e_site == 0) & (v.e_units == 0) & ~danger
        sc = np.log(B.CON_BP + lend) - 0.05 * m.D[m.base[0]] + 0.02 * self.rng.random((G, T)) + 0.5 * (v.q > 0)
        sc = np.where(free, sc, -1e9)
        order = np.argsort(-sc, 1)
        rk = np.empty_like(order)
        np.put_along_axis(rk, order, np.arange(T)[None].repeat(G, 0), 1)
        slots = np.maximum(v.cons - sites, 0)
        hurt = v.lab & (v.lq < 4) & (v.site == 0) & (v.e_units == 0) & ~danger      # one shot-up lab at a time is mended
        mend = on & hurt.any(-1) & (slots > 0) & (v.money >= B.LQ_COST)
        slots = slots - mend
        lab_now = need_lab & (slots > 0) & (v.money >= B.LQ_COST)
        save = need_lab & ~lab_now & (labs > 0) & (v.income * 12 > B.LQ_COST)
        n_g = np.minimum(slots - lab_now, np.maximum(np.floor(eco / B.Q_COST), 0))
        n_g = np.where(save, np.minimum(n_g, 1), n_g) * on
        lab_ok = (v.q == 0) & (rk < 6)
        first = lab_ok & (np.cumsum(lab_ok, 1) == 1)
        o.build[:] = np.where(free & (rk < n_g[:, None]), B_GROWTH, o.build)
        o.build[:] = np.where(first & lab_now[:, None], B_LAB, o.build)
        o.build[np.nonzero(mend)[0], hurt[mend].argmax(-1)] = B_MEND


def play(gm, a, b, turns=None, each=None):
    """Play bots a and b to the end (or `turns` turns)."""
    k = 0
    while not gm.done.all() and (turns is None or k < turns):
        flow = gm.step(a.act(gm, 0), b.act(gm, 1))
        a.after(gm, 0, flow)
        b.after(gm, 1, flow)
        k += 1
        if each:
            each(gm)
    return gm
