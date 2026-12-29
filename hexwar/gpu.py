"""The rules (core.py) and what a player sees and may do (env.py), again, in PyTorch: thousands of games at once on the graphics card.

core.py stays the one that says what the rules are; `python hexwar/check.py gpu` plays the same orders in both and compares.
Both sides are handled together: "seat" arrays are [game, side, ...] with every side looking from its own corner."""
import numpy as np
import torch
import torch.nn.functional as F

import bar_values as B
import value
from core import B_CON, B_GROWTH, B_LAB, B_MEND, B_UNIT, GROWTH, LAB, STATE, HexWar, get_map
from env import SITE_REACH

INT = ("units", "q", "site", "lq", "part", "cons", "turn", "limit", "winner")
BOOL = ("lab", "making", "done")
OPP = [3, 4, 5, 0, 1, 2]


def pad(a):
    return F.pad(a, (0, 1))


class War:
    def __init__(self, G, size="small", dev="cuda", real=torch.float32):
        self.m, self.size, self.G, self.dev, self.real = get_map(size), size, G, dev, real
        m = self.m
        put = lambda x: torch.as_tensor(np.array(x), device=dev)  # noqa: E731
        self.T, self.nb, self.rot, self.ok = m.T, put(m.nb[:m.T]), put(m.rot), put(m.ok)
        self.D, self.opp = put(m.D.astype(np.float32)).to(real), put(OPP)
        self.load(HexWar(1, size), np.zeros(G, int))

    # ---- to and from core.HexWar
    def load(self, gm, idx=None):
        g = gm.copy(np.arange(gm.G) if idx is None else idx)
        self.G = g.G
        for k in STATE:
            kind = torch.int32 if k in INT else torch.bool if k in BOOL else self.real
            setattr(self, k, torch.as_tensor(getattr(g, k), device=self.dev).to(kind))
        return self

    def numpy(self):
        g = HexWar(self.G, self.size)
        for k in STATE:
            setattr(g, k, getattr(self, k).cpu().numpy().astype(getattr(g, k).dtype))
        return g

    def put_games(self, i, other, j):
        for k in STATE:
            mine = getattr(self, k)
            mine[i] = getattr(other, k)[j].to(mine.dtype)

    # ---- helpers
    def near(self, a):
        """[..., hex] -> [..., hex, 6]: the neighbours."""
        return pad(a)[..., self.nb]

    def corner(self, a):
        """[game, side, hex]: side 1 from its own corner, or back."""
        return torch.stack([a[:, 0], a[:, 1][:, self.rot]], 1)

    def bp(self):
        q, lq = self.q.to(self.real), self.lq.to(self.real)
        lend = q * B.Q_BP + lq * B.LQ_BP
        return B.CON_BP + q * B.Q_BP + lq * B.LQ_BP * ~self.making + self.near(lend).sum(-1)

    def income(self):
        return self.q.sum(-1).to(self.real) * B.Q_INCOME

    def phi(self):
        army = (self.hp / B.UNIT_HP).sum(-1) * B.UNIT_COST
        eco = (self.bhp / B.Q_HP * B.Q_COST * ~self.lab + self.bhp / B.LAB_HP * B.LAB_COST * self.lab).sum(-1) + self.paid.sum(-1)
        threat = value.SEC_K * (army.flip(1) - value.DEADBAND).clamp(min=0)
        sec = torch.where(threat > 0, army / (army + threat).clamp(min=1e-9), 1.0)
        return dict(army=army, eco=eco, total=army + eco + self.income() * 60 / B.TURN_S * sec + self.money + self.cons * B.CON_COST)

    # ---- one turn: move [g, side, hex, 6], focus and build [g, side, hex], as on the map
    def step(self, move, focus, build):
        live = ~self.done
        a = live[:, None, None]
        flow = self._move(move * a[..., None])
        self._shoot(focus > 0, a)
        self._build(build * a, a)
        self.turn += live
        self._end(live)
        return flow

    def _come(self, x):
        """[g, side, hex, 6] leaving that way -> arriving at each hex from each neighbour."""
        return F.pad(x, (0, 0, 0, 1))[:, :, self.nb, self.opp]

    def _move(self, move):
        move = move.clamp(min=0) * (self.nb < self.T)
        wall = self.bhp.flip(1) > 0
        move = move * ~(wall[..., None] & self.near(wall))
        room = self.units[..., None] - (move.cumsum(-1) - move)
        move = torch.minimum(move, room.clamp(min=0)).to(torch.int32)
        move = move * (self._come(move).flip(1) <= 0)
        while True:
            stay = self.units - move.sum(-1)
            arrive = self._come(move)
            come = arrive.sum(-1)
            e_stay, e_come = stay.flip(1), come.flip(1)
            shut = (e_stay > 0) | ((stay == 0) & (e_come >= come) & (e_come > 0))
            stop = (move > 0) & self.near(shut)
            if not stop.any():
                break
            move = move * ~stop
        each = self.hp / self.units.clamp(min=1)
        self.hp = each * stay + (arrive * self.near(each)).sum(-1)
        self.units = (stay + come).to(torch.int32)
        return move

    def _shoot(self, focus, a):
        foe_b = self.bhp.flip(1)
        guns = (self.units.clamp(max=B.GUNS) * a).to(self.real)
        n_near = self.near(self.units.flip(1)).sum(-1)
        bn = self.near(foe_b)
        bn = torch.where(bn > 0, bn, float("inf"))
        # the first of the smallest, side 1 looking round in the turned order
        order = torch.stack([bn[:, 0], bn[:, 1].roll(3, -1)], 1)
        low = order.amin(-1)
        first = (order == low[..., None]).int().argmax(-1)
        d = torch.stack([first[:, 0], (first[:, 1] + 3) % 6], 1)
        here = torch.arange(self.T, device=self.dev)
        pick = self.nb[here, d]
        under = foe_b > 0
        has_b = under | torch.isfinite(low)
        pick = torch.where(under, here, pick)
        at_units = (n_near > 0) & ~(focus & has_b)
        dmg = guns * B.SHOT
        per = torch.where(at_units, dmg / n_near.clamp(min=1), 0.0)
        hit_u = self.near(per.flip(1)).sum(-1) * self.units
        hit_b = torch.zeros(self.G, 2, self.T + 1, device=self.dev, dtype=dmg.dtype).scatter_add_(2, pick, dmg * (~at_units & has_b))[..., :-1].flip(1)
        self.hp = (self.hp - hit_u).clamp(min=0)
        eps = 1e-9 if self.real == torch.float64 else 1e-4
        self.units = torch.minimum(self.units, torch.ceil(self.hp / B.UNIT_HP - eps).to(torch.int32)).clamp(min=0)
        self.hp = self.hp * (self.units > 0)
        self.bhp = (self.bhp - hit_b).clamp(min=0)
        self.lq = torch.minimum(self.lq, torch.ceil(self.bhp / B.LQ_HP - eps).to(torch.int32)).clamp(min=0) * self.lab
        self.lab = self.lq > 0
        self.part = self.part * self.lab
        self.q = torch.minimum(self.q, torch.ceil(self.bhp / B.Q_HP - eps).to(torch.int32)).clamp(min=0) * ~self.lab
        self.bhp = self.bhp * ((self.q > 0) | self.lab)

    def _first(self, mask, n):
        return mask & (self.corner(self.corner(mask).cumsum(-1)) <= n[..., None])

    def _pay(self, mask, price):
        got = self._first(mask, torch.floor(self.money / price + 1e-6))
        self.money = self.money - got.sum(-1).to(self.real) * price
        return got

    def _clear(self, mask):
        for k in ("site", "work", "travel", "paid"):
            setattr(self, k, getattr(self, k) * ~mask)

    def _build(self, build, a):
        foe_on = self.units.flip(1) > 0
        lost = (self.site > 0) & foe_on
        self.cons = self.cons - lost.sum(-1).int()
        self._clear(lost)
        lab = self.lab & ~foe_on & a
        self.making = lab & ((build == B_CON) | (build == B_UNIT))
        self.part = self.part + self.lq * self.making
        whole = self.making & (self.part >= 4)
        con = self._pay(whole & (build == B_CON), B.CON_COST)
        for what, price in ((GROWTH, B.Q_COST), (LAB, B.LQ_COST)):
            wait = self._pay((self.site == what) & (self.paid == 0) & a, price)
            self.paid = torch.where(wait, price, self.paid)
        own = (self.q > 0) | self.lab | (self.site > 0)
        free = self.ok & ~foe_on & ~own.flip(1) & (self.site == 0) & ~self.lab
        want_g, want_l = free & (build == B_GROWTH) & (self.q < 4), free & (build == B_LAB) & (self.q == 0)
        mend = lab & (build == B_MEND) & (self.lq < 4) & (self.site == 0)
        both = (want_g | want_l).all(1, keepdim=True)
        want_g, want_l = want_g & ~both, want_l & ~both | mend
        left = self.cons - (self.site > 0).sum(-1)
        new_l = self._pay(self._first(want_l, left), B.LQ_COST)
        left = left - new_l.sum(-1)
        new_g = self._pay(self._first(want_g, left), B.Q_COST)
        g, s, t = torch.nonzero(new_g | new_l, as_tuple=True)
        work = (self.q > 0) | self.lab
        way = torch.where(work[g, s], self.D[t], 999.0).amin(-1)
        self.travel[g, s, t] = torch.where(way < 999, way, 0.0) * B.CON_TRAVEL
        self.site = torch.where(new_g, GROWTH, torch.where(new_l, LAB, self.site))
        self.work = torch.where(new_g, B.Q_BT, torch.where(new_l, B.LQ_BT, self.work))
        self.paid = torch.where(new_g, B.Q_COST, torch.where(new_l, B.LQ_COST, self.paid))
        made = self._pay(whole & (build == B_UNIT), B.UNIT_COST)
        self.part = (self.part - 4 * (made | con)).clamp(max=4)
        self.units = self.units + made
        self.hp = self.hp + made.to(self.real) * B.UNIT_HP
        self.cons = self.cons + con.sum(-1).int()
        on = (self.paid > 0) & a
        share = (1 - self.travel).clamp(0, 1)
        self.travel = torch.where(on, (self.travel - 1).clamp(min=0), self.travel)
        self.work = torch.where(on, self.work - share * self.bp() * B.TURN_S, self.work)
        ready = on & (self.work <= 0)
        r_l, r_g = ready & (self.site == LAB), ready & (self.site == GROWTH)
        self.lq = self.lq + r_l
        self.lab = self.lq > 0
        self.q = self.q + r_g
        self.bhp = self.bhp + r_l.to(self.real) * B.LQ_HP + r_g.to(self.real) * B.Q_HP
        for r, bt in ((r_g, B.Q_BT), (r_l, B.LQ_BT)):
            self.work = torch.where(r, bt + self.work.clamp(min=-bt * 0.9), self.work)
        self.paid = self.paid * ~ready
        self._clear((r_l & (self.lq >= 4)) | (r_g & (self.q >= 4)))
        self.money = self.money + self.income() * a[:, 0]

    def _end(self, live):
        dead = ~(self.lab | (self.q > 0)).any(-1)
        over = live & (dead.any(-1) | (self.turn >= self.limit))
        p = self.phi()["total"]
        w = torch.where(p[:, 0] > 1.1 * p[:, 1], 0, torch.where(p[:, 1] > 1.1 * p[:, 0], 1, 2))
        w = torch.where(dead.all(1), 2, torch.where(dead[:, 1], 0, torch.where(dead[:, 0], 1, w)))
        self.winner = torch.where(over, w.to(torch.int32), self.winner)
        self.done = self.done | over


# ---- env.py for both seats at once: everything [2 x games, ...], seat = 2 x game + side
class Seats:
    """The board as every side sees it from its own corner: x.units, x.e_units ... [2 x games, hex], x.money ... [2 x games]."""
    def __init__(self, w):
        self.w = w
        for k in ("units", "hp", "q", "lab", "bhp", "site", "work", "travel", "paid", "lq", "part"):
            a = getattr(w, k)
            r = a[:, :, w.rot]
            setattr(self, k, torch.stack([a[:, 0], r[:, 1]], 1).flatten(0, 1))
            setattr(self, "e_" + k, torch.stack([a[:, 1], r[:, 0]], 1).flatten(0, 1))
        for k in ("money", "cons"):
            a = getattr(w, k)
            setattr(self, k, a.flatten())
            setattr(self, "e_" + k, a.flip(1).flatten())


def facts(w, x=None):
    x = x or Seats(w)
    bp, p, inc = w.bp(), w.phi(), w.income()
    r = bp[:, :, w.rot]
    power = {"": torch.stack([bp[:, 0], r[:, 1]], 1).flatten(0, 1), "e_": torch.stack([bp[:, 1], r[:, 0]], 1).flatten(0, 1)}
    income = {"": inc.flatten(), "e_": inc.flip(1).flatten()}
    planes, flat = [w.ok.expand(2 * w.G, w.T)], []
    for e in ("", "e_"):
        get = lambda k: getattr(x, e + k)  # noqa: E731, B023
        n, site = get("units"), get("site")
        left = torch.where(site > 0, get("travel") + get("work").clamp(min=0) / power[e] / B.TURN_S, 0.0)
        full = torch.where(get("lab"), get("lq") * B.LQ_HP, get("q").clamp(min=1) * B.Q_HP)
        planes += [torch.log1p(n.to(w.real)) / 3, n.clamp(max=B.GUNS) / B.GUNS, 1 - get("hp") / B.UNIT_HP / n.clamp(min=1) - (n == 0).int(), get("q") / 4, get("lq") / 4,
                   get("part") / 4, get("bhp") / full, site == GROWTH, site == LAB, (left / 50).clamp(max=2)]
        flat += [torch.log1p(get("money") / 500) / 2, torch.log1p(income[e] / 100) / 2, torch.log1p(n.sum(-1).to(w.real)) / 4, torch.log1p(get("cons").to(w.real)) / 3]
        if not e:
            flat.append(torch.log1p((x.cons - (site > 0).sum(-1)).to(w.real)) / 3)
    t = p["total"]
    lead = (t[:, 0] - t[:, 1]) / t.sum(-1)
    flat += [torch.stack([lead, -lead], 1).flatten(), (1 - w.turn / w.limit.clamp(min=1)).repeat_interleave(2)]
    return torch.stack([y.float() for y in planes], 1), torch.stack([y.float() for y in flat], 1)


def around(w, a, k=1):
    for _ in range(k):
        a = a | w.near(a).any(-1)
    return a


def masks(w, x=None):
    x = x or Seats(w)
    n, S = x.units, 2 * w.G
    enough = torch.stack([n >= 1, n >= 2, n >= 3, n >= 5], -1)
    wall = x.e_bhp > 0
    there = (w.nb < w.T) & ~(wall[..., None] & w.near(wall))
    one = torch.ones(S, w.T, 1, dtype=torch.bool, device=w.dev)
    mv = torch.cat([one, (enough[:, :, None] & there[..., None]).flatten(2)], -1)
    tg = torch.cat([one, (around(w, n > 0) & around(w, wall) & around(w, x.e_units > 0, 2))[..., None]], -1)
    works, short, money = x.lab & (x.e_units == 0), x.part + x.lq < 4, x.money[:, None]
    make = torch.stack([one[..., 0], works & (short | (money >= B.UNIT_COST)), works & (short | (money >= B.CON_COST))], -1)
    own = (x.q > 0) | x.lab
    con = ((x.site > 0).sum(-1) < x.cons)[:, None]
    free = w.ok & (x.e_units == 0) & (x.e_q == 0) & ~x.e_lab & (x.e_site == 0) & (x.site == 0) & ~x.lab & con
    free &= around(w, own, SITE_REACH) | ~own.any(-1, keepdim=True)
    mend = works & (x.lq < 4) & (x.site == 0) & con
    site = torch.cat([one[:, 0], free & (x.q < 4) & (money >= B.Q_COST), (free & (x.q == 0) | mend) & (money >= B.LQ_COST)], 1)
    return mv, tg, make, site


def orders(w, move, target, make, site, x=None):
    """Choices of all seats -> (move, focus, build) for War.step."""
    x = x or Seats(w)
    n, S, T = x.units, 2 * w.G, w.T
    k = move.long() - 1
    amount = torch.stack([n, (n + 1) // 2, (n + 3) // 4, n.clamp(max=1)], -1).gather(-1, (k % 4)[..., None])
    mv = torch.zeros(S, T, 6, dtype=torch.int32, device=w.dev).scatter_(2, (k.clamp(min=0) // 4)[..., None], (amount * (k >= 0)[..., None]).to(torch.int32))
    build = make * x.lab
    site = site.long()
    lab, h, seat = site > T, (site - 1).clamp(min=0) % T, torch.arange(S, device=w.dev)
    old, on_lab = build[seat, h], x.lab[seat, h]
    new = torch.where(on_lab, torch.where(lab, B_MEND, old), torch.where(lab, B_LAB, B_GROWTH))
    build = build.clone()
    build[seat, h] = torch.where(site > 0, new, old).to(build.dtype)
    mv, target, build = (y.view(w.G, 2, *y.shape[1:]) for y in (mv, target, build))
    return torch.stack([mv[:, 0], mv[:, 1][:, w.rot].roll(3, -1)], 1), w.corner(target), w.corner(build)
