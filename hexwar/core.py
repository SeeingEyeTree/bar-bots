"""Rules of the hex war.  Many games at once; every array is [game, side, hex].  Rules in words: README.md.

Hexes: rows of hexes, odd rows shifted right by half (their last column does not exist).  Both sides see the same map when
it is turned 180 degrees (`Map.rot`); side 1's ties are broken in the turned order, so neither side has an edge."""
from functools import lru_cache

import numpy as np

import bar_values as B

SIZES = {"small": (13, 17), "fmp": (55, 48)}            # rows, columns
BASE = {"small": 3, "fmp": 11}                          # column of side 0's lab, middle row
#        E       NE       NW       W        SW      SE
_EVEN = [(0, 1), (-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0)]
_ODD = [(0, 1), (-1, 1), (-1, 0), (0, -1), (1, 0), (1, 1)]
FAR = 999
NONE, GROWTH, LAB = 0, 1, 2                             # what a site becomes
B_NOTHING, B_GROWTH, B_LAB = 0, 1, 2                    # build order on a hex without a lab
B_UNIT, B_CON, B_MEND = 1, 2, 3                         # build order on an own lab; mend = build its missing quarters again


class Map:
    def __init__(self, size):
        self.name = size if isinstance(size, str) else "%dx%d" % size
        H, W = SIZES[size] if isinstance(size, str) else size
        assert H % 2 == 1
        self.H, self.W, self.T = H, W, H * W
        r, c = np.divmod(np.arange(self.T), W)
        self.r, self.c = r, c
        self.ok = ~((r % 2 == 1) & (c == W - 1))
        self.nb = np.full((self.T + 1, 6), self.T)      # index T = off the map
        for t in range(self.T):
            if not self.ok[t]:
                continue
            for d, (dr, dc) in enumerate(_ODD if r[t] % 2 else _EVEN):
                rr, cc = r[t] + dr, c[t] + dc
                if 0 <= rr < H and 0 <= cc < W and self.ok[rr * W + cc]:
                    self.nb[t, d] = rr * W + cc
        cr = np.where(r % 2 == 1, W - 2 - c, W - 1 - c)
        self.rot = np.where(self.ok, (H - 1 - r) * W + cr, np.arange(self.T))
        q = c - (r - (r % 2)) // 2
        dq, dr = q[:, None] - q[None], r[:, None] - r[None]
        self.D = np.maximum(np.maximum(abs(dq), abs(dr)), abs(dq + dr)).astype(np.int16)
        self.D[~self.ok] = FAR
        self.D[:, ~self.ok] = FAR
        base = (H // 2) * W + (BASE[size] if isinstance(size, str) else max(2, W // 6))
        self.base = (base, int(self.rot[base]))


@lru_cache(None)
def get_map(size):
    return Map(size)


def pad(a):
    """[..., T] -> [..., T + 1] with a zero for 'off the map'."""
    return np.concatenate([a, np.zeros(a.shape[:-1] + (1,), a.dtype)], -1)


class Orders:
    """One side's orders for all games: move[g, hex, direction] = units, focus[g, hex] = 1 for buildings first (for the units
    that end the turn there), build[g, hex] = B_*."""
    def __init__(self, G, T):
        self.move = np.zeros((G, T, 6), np.int32)
        self.focus = np.zeros((G, T), np.int8)
        self.build = np.zeros((G, T), np.int8)

    def turned(self, m):
        o = Orders.__new__(Orders)
        o.move = np.roll(self.move[:, m.rot], 3, axis=2)
        o.focus, o.build = self.focus[:, m.rot], self.build[:, m.rot]
        return o


STATE = ("units", "hp", "q", "lab", "bhp", "site", "work", "travel", "paid", "lq", "part", "making", "money", "cons", "turn", "limit", "done", "winner")


class HexWar:
    def __init__(self, G=1, size="small", limit=B.LIMIT):
        self.m = m = get_map(size)
        self.size, self.G = size, G
        S = (G, 2, m.T)
        self.units, self.hp = np.zeros(S, np.int32), np.zeros(S)
        self.q, self.lab = np.zeros(S, np.int8), np.zeros(S, bool)      # finished quarters, lab standing
        self.lq = np.zeros(S, np.int8)                                  # finished quarters of the lab (lab = lq > 0)
        self.part = np.zeros(S, np.int8)                                # quarters of the next unit or con that are done
        self.making = np.zeros(S, bool)                                 # the lab made something this turn: it does not help itself
        self.bhp = np.zeros(S)                                          # health of the building there
        self.site, self.work = np.zeros(S, np.int8), np.zeros(S)        # being built, build time left of this quarter / lab
        self.travel, self.paid = np.zeros(S), np.zeros(S)
        self.money, self.cons = np.full((G, 2), B.START_MONEY), np.full((G, 2), B.START_CONS, np.int32)
        self.turn, self.limit = np.zeros(G, np.int32), np.full(G, limit, np.int32)
        self.done, self.winner = np.zeros(G, bool), np.full(G, -1, np.int8)     # winner 0 / 1, 2 = draw
        self._start()

    def _start(self):
        for s in (0, 1):
            b = self.m.base[s]
            self.set_lab(slice(None), s, b)
            order = (3, 2, 4, 1, 5, 0)          # growth behind the lab first
            for d in order[:B.START_GROWTH]:
                self.set_growth(slice(None), s, self.m.nb[b, d if s == 0 else (d + 3) % 6], 4)

    def set_lab(self, g, s, t, q=4):
        self.lab[g, s, t], self.lq[g, s, t], self.bhp[g, s, t] = q > 0, q, q * B.LQ_HP

    def set_growth(self, g, s, t, q):
        self.q[g, s, t], self.bhp[g, s, t] = q, q * B.Q_HP

    def set_units(self, g, s, t, n):
        self.units[g, s, t], self.hp[g, s, t] = n, n * B.UNIT_HP

    def copy(self, idx=None):
        """Copy, or the games `idx` (repeats allowed)."""
        o = HexWar.__new__(HexWar)
        o.m, o.size = self.m, self.size
        idx = np.arange(self.G) if idx is None else np.asarray(idx)
        o.G = len(idx)
        for k in STATE:
            setattr(o, k, getattr(self, k)[idx].copy())
        return o

    def put_game(self, i, other, j):
        """Games i become copies of games j of another board."""
        for k in STATE:
            getattr(self, k)[i] = getattr(other, k)[j]

    def income(self):
        return self.q.sum(-1) * B.Q_INCOME          # a turn

    def wall(self):
        """Tiles a side cannot walk through: the other side's standing buildings.  It can get onto one from outside, but not
        from one to the next until the first is dead."""
        return self.bhp[:, ::-1] > 0

    def con_work(self):
        """(turns one con needs to fill a growth tile, meq it spends a turn on it), at each hex, the way there included."""
        work = (self.q > 0) | self.lab
        way = np.stack([[np.where(w, self.m.D, FAR).min(-1) if w.any() else np.zeros(self.m.T) for w in g] for g in work])
        way = np.where(self.site > 0, self.travel, way * B.CON_TRAVEL)
        bp, left = self.bp(), 4 - self.q
        turns = way + sum(np.where(i < left, B.Q_BT / B.TURN_S / (bp + i * B.Q_BP), 0) for i in range(4))
        return turns, np.where(left > 0, left * B.Q_COST / np.maximum(turns, 1e-9), 0)

    def bp(self):
        """Build power at each hex for a tile being built there."""
        m = self.m
        lend = pad(self.q * B.Q_BP + self.lq * B.LQ_BP)
        own = self.lq * B.LQ_BP * ~self.making                          # a lab's quarters make units or help with the next quarter
        return B.CON_BP + self.q * B.Q_BP + own + lend[:, :, m.nb[:m.T]].sum(-1)

    # ---- one turn -------------------------------------------------------------------------------------------------
    def step(self, o0, o1):
        """Orders of both sides (each in map coordinates).  Returns the moves that went through, [g, side, hex, dir]."""
        live = ~self.done
        move = np.stack([o0.move, o1.move], 1) * live[:, None, None, None]
        focus = np.stack([o0.focus, o1.focus], 1) > 0
        build = np.stack([o0.build, o1.build], 1) * live[:, None, None]
        flow = self._move(move)
        self._shoot(focus, live)
        self._build(build, live)
        self.turn += live
        self._end(live)
        return flow

    def _move(self, move):
        m, T = self.m, self.m.T
        nb = m.nb[:T]
        move = np.maximum(move, 0) * (nb < T)
        wall = self.wall()
        move = np.where(wall[..., None] & pad(wall)[:, :, nb], 0, move)
        room = self.units[..., None] - (np.cumsum(move, -1) - move)     # never more than stand there
        move = np.minimum(move, np.maximum(room, 0))
        opp = np.array([3, 4, 5, 0, 1, 2])
        padm = np.concatenate([move, np.zeros(move.shape[:2] + (1, 6), move.dtype)], 2)
        met = padm[:, ::-1][:, :, nb, opp]                              # what the enemy sends the other way over this edge
        move = np.where(met > 0, 0, move)
        while True:
            stay = self.units - move.sum(-1)
            padm = np.concatenate([move, np.zeros(move.shape[:2] + (1, 6), move.dtype)], 2)
            come = padm[:, :, nb, opp].sum(-1)
            e_stay, e_come = stay[:, ::-1], come[:, ::-1]
            shut = (e_stay > 0) | ((stay == 0) & (e_come >= come) & (e_come > 0))
            stop = (move > 0) & np.concatenate([shut, np.zeros(shut.shape[:2] + (1,), bool)], 2)[:, :, nb]
            if not stop.any():
                break
            move = np.where(stop, 0, move)
        each = self.hp / np.maximum(self.units, 1)
        hpad = pad(each)
        self.hp = each * stay + (padm[:, :, nb, opp] * hpad[:, :, nb]).sum(-1)
        self.units = (stay + come).astype(np.int32)
        return move

    def _shoot(self, focus, live):
        m, T = self.m, self.m.T
        nb = m.nb[:T]
        foe, foe_b = self.units[:, ::-1], self.bhp[:, ::-1]
        guns = np.minimum(self.units, B.GUNS) * live[:, None, None]
        near = pad(foe)[:, :, nb]
        n_near = near.sum(-1)
        # the building it stands on, else the neighbour closest to dead (side 1 looks round in the turned order)
        bn = pad(foe_b)[:, :, nb]
        bn = np.where(bn > 0, bn, np.inf)
        pick = np.empty(self.units.shape, np.int64)
        pick[:, 0] = nb[np.arange(T), bn[:, 0].argmin(-1)]
        pick[:, 1] = nb[np.arange(T), (np.roll(bn[:, 1], 3, -1).argmin(-1) + 3) % 6]
        under = foe_b > 0
        has_b = under | np.isfinite(bn.min(-1))
        pick = np.where(under, np.arange(T), pick)
        at_units = (n_near > 0) & ~(focus & has_b)
        at_build = ~at_units & has_b
        dmg = guns * B.SHOT
        per = pad(np.where(at_units, dmg / np.maximum(n_near, 1), 0.0))     # per enemy unit beside me
        hit_u = per[:, ::-1][:, :, nb].sum(-1) * self.units                 # what falls on my units
        hit_b = np.zeros(self.bhp.shape)
        g, s, t = np.nonzero(at_build & (guns > 0))
        np.add.at(hit_b, (g, 1 - s, pick[g, s, t]), dmg[g, s, t])
        self.hp = np.maximum(self.hp - hit_u, 0)
        self.units = np.minimum(self.units, np.ceil(self.hp / B.UNIT_HP - 1e-9).astype(np.int32))
        self.hp = np.where(self.units > 0, self.hp, 0.0)
        self.bhp = np.maximum(self.bhp - hit_b, 0)
        self.lq = np.minimum(self.lq, np.ceil(self.bhp / B.LQ_HP - 1e-9)).astype(np.int8) * self.lab
        self.lab = self.lq > 0
        self.part *= self.lab
        self.q = np.where(self.lab, 0, np.minimum(self.q, np.ceil(self.bhp / B.Q_HP - 1e-9))).astype(np.int8)

    def _first(self, mask, n):
        """The first n[g, side] hexes of mask, counted from each side's own corner."""
        rot = self.m.rot
        c0 = np.cumsum(mask[:, 0], -1)
        c1 = np.cumsum(mask[:, 1][:, rot], -1)[:, rot]
        return mask & (np.stack([c0, c1], 1) <= n[..., None])

    def _pay(self, mask, price):
        got = self._first(mask, np.floor(self.money / price + 1e-9))
        self.money -= got.sum(-1) * price
        return got

    def _build(self, build, live):
        m, T = self.m, self.m.T
        foe_on = self.units[:, ::-1] > 0
        lost = (self.site > 0) & foe_on                                 # the con and the open quarter die
        self.cons -= lost.sum(-1)
        self._clear(lost)
        lab = self.lab & ~foe_on & live[:, None, None]
        self.making = lab & ((build == B_CON) | (build == B_UNIT))
        self.part += self.lq * self.making                              # a full lab: one a turn, a quarter: one in 4 turns
        whole = self.making & (self.part >= 4)
        con = self._pay(whole & (build == B_CON), B.CON_COST)
        # quarters that waited for money
        wait = self._pay((self.site == GROWTH) & (self.paid == 0) & live[:, None, None], B.Q_COST)
        self.paid = np.where(wait, B.Q_COST, self.paid)
        wait = self._pay((self.site == LAB) & (self.paid == 0) & live[:, None, None], B.LQ_COST)
        self.paid = np.where(wait, B.LQ_COST, self.paid)
        # new sites
        own = (self.q > 0) | self.lab | (self.site > 0)
        free = m.ok & ~foe_on & ~own[:, ::-1] & (self.site == 0) & ~self.lab
        want_g = free & (build == B_GROWTH) & (self.q < 4)
        want_l = free & (build == B_LAB) & (self.q == 0)
        mend = lab & (build == B_MEND) & (self.lq < 4) & (self.site == 0)
        both = (want_g | want_l).all(1, keepdims=True)                  # both sides on the same empty hex: neither
        want_g, want_l = want_g & ~both, want_l & ~both | mend
        left = self.cons - (self.site > 0).sum(-1)
        new_l = self._pay(self._first(want_l, left), B.LQ_COST)
        left = left - new_l.sum(-1)
        new_g = self._pay(self._first(want_g, left), B.Q_COST)
        g, s, t = np.nonzero(new_g | new_l)
        if len(g):
            work = (self.q[g, s] > 0) | self.lab[g, s]
            dist = np.where(work, m.D[t], FAR).min(-1)
            self.travel[g, s, t] = np.where(dist < FAR, dist, 0) * B.CON_TRAVEL
        self.site = np.where(new_g, GROWTH, np.where(new_l, LAB, self.site)).astype(np.int8)
        self.work = np.where(new_g, B.Q_BT, np.where(new_l, B.LQ_BT, self.work))
        self.paid = np.where(new_g, B.Q_COST, np.where(new_l, B.LQ_COST, self.paid))
        # units come out
        made = self._pay(whole & (build == B_UNIT), B.UNIT_COST)
        self.part = np.minimum(self.part - 4 * (made | con), 4).astype(np.int8)
        self.units += made
        self.hp += made * B.UNIT_HP
        self.cons += con.sum(-1)
        # work on the sites
        on = (self.paid > 0) & live[:, None, None]
        part = np.clip(1 - self.travel, 0, 1)
        self.travel = np.where(on, np.maximum(self.travel - 1, 0), self.travel)
        self.work = np.where(on, self.work - part * self.bp() * B.TURN_S, self.work)
        ready = on & (self.work <= 0)
        r_l, r_g = ready & (self.site == LAB), ready & (self.site == GROWTH)
        self.lq = (self.lq + r_l).astype(np.int8)
        self.lab = self.lq > 0
        self.q = (self.q + r_g).astype(np.int8)
        self.bhp += r_l * B.LQ_HP + r_g * B.Q_HP
        for r, bt in ((r_g, B.Q_BT), (r_l, B.LQ_BT)):
            self.work = np.where(r, bt + np.maximum(self.work, -bt * 0.9), self.work)           # what is left over goes on
        self.paid = np.where(ready, 0.0, self.paid)
        self._clear((r_l & (self.lq >= 4)) | (r_g & (self.q >= 4)))
        self.money += self.income() * live[:, None]

    def _clear(self, mask):
        self.site = np.where(mask, NONE, self.site).astype(np.int8)
        for k in ("work", "travel", "paid"):
            setattr(self, k, np.where(mask, 0.0, getattr(self, k)))

    def _end(self, live):
        import value
        dead = ~(self.lab | (self.q > 0)).any(-1)
        over = live & (dead.any(-1) | (self.turn >= self.limit))
        if not over.any():
            return
        phi = value.phi(self)["total"]
        w = np.where(phi[:, 0] > 1.1 * phi[:, 1], 0, np.where(phi[:, 1] > 1.1 * phi[:, 0], 1, 2))
        w = np.where(dead[:, 0] & dead[:, 1], 2, np.where(dead[:, 1], 0, np.where(dead[:, 0], 1, w)))
        self.winner = np.where(over, w, self.winner).astype(np.int8)
        self.done |= over


class View:
    """The game as side s sees it, always from the same corner: `me` and `foe` arrays [g, hex]."""
    def __init__(self, gm, s):
        self.gm, self.s, self.m, self.G = gm, s, gm.m, gm.G
        ix = gm.m.rot if s else slice(None)
        for k in ("units", "hp", "q", "lab", "bhp", "site", "work", "travel", "paid", "lq", "part"):
            a = getattr(gm, k)
            setattr(self, k, a[:, s][:, ix])
            setattr(self, "e_" + k, a[:, 1 - s][:, ix])
        for k in ("money", "cons"):
            setattr(self, k, getattr(gm, k)[:, s])
            setattr(self, "e_" + k, getattr(gm, k)[:, 1 - s])
        self.income, self.e_income = gm.income()[:, s], gm.income()[:, 1 - s]

    def orders(self, o):
        return o.turned(self.m) if self.s else o
