"""The hex war as a gymnasium environment, and the pieces for self-play.

    env = HexWarEnv(opponent="front")                    # a full game on the small map
    env = HexWarEnv(opponent="weak", position=True)      # a position game: equal sides placed at random, 50 turns
    obs, info = env.reset(seed=0); obs, r, over, _, info = env.step(action)
    env.action_masks()                                   # what is legal, flat (the sb3-contrib name)

Two learners: HexWar(G) many games at once, observe(gm, side), decode(actions, view), gm.step(o0, o1), Reward(gm)(gm)."""
try:
    import gymnasium
except ImportError:                     # ppo.py needs only the functions here
    gymnasium = None
import numpy as np

import bar_values as B
import bots
import position as P
from core import B_GROWTH, B_LAB, B_MEND, GROWTH, LAB, HexWar, Orders, View, pad
from value import Reward, phi

AMOUNTS = ("all", "half", "quarter", "one")
MOVES = 1 + 6 * len(AMOUNTS)            # 0 = stay, else 1 + direction * 4 + amount
SITE_REACH = 4                          # new tiles are offered at most this far from our buildings (a tile alone far out takes 70 turns)
_SIDE = ("units", "guns", "hurt", "quarters", "lab", "made", "health", "site_growth", "site_lab", "turns_left")
PLANES = ("on_map",) + _SIDE + tuple("e_" + k for k in _SIDE)
FLAT = ("money", "income", "army", "cons", "free_cons", "e_money", "e_income", "e_army", "e_cons", "phi_lead", "time_left")
LAYERS = PLANES + FLAT


def facts(gm, s):
    """What side s sees, from its own corner: planes [g, plane, hex] and one number a game [g, flat], all about 0 .. 2.
    The one place that decides what a side sees: fog would go here."""
    v, m = View(gm, s), gm.m
    bp, total = gm.bp(), phi(gm)["total"]
    planes, flat = [np.broadcast_to(m.ok, (gm.G, m.T))], []
    for p, side in (("", s), ("e_", 1 - s)):
        get = lambda k: getattr(v, p + k)  # noqa: E731, B023
        power = bp[:, side][:, m.rot] if s else bp[:, side]
        n, site = get("units"), get("site")
        left = np.where(site > 0, get("travel") + np.maximum(get("work"), 0) / power / B.TURN_S, 0)
        full = np.where(get("lab"), get("lq") * B.LQ_HP, np.maximum(get("q"), 1) * B.Q_HP)
        planes += [np.log1p(n) / 3, np.minimum(n, B.GUNS) / B.GUNS, 1 - get("hp") / B.UNIT_HP / np.maximum(n, 1) - (n == 0), get("q") / 4, get("lq") / 4, get("part") / 4,
                   get("bhp") / full, site == GROWTH, site == LAB, np.minimum(left / 50, 2)]
        flat += [np.log1p(get("money") / 500) / 2, np.log1p(get("income") / 100) / 2, np.log1p(n.sum(-1)) / 4, np.log1p(get("cons")) / 3]
        if not p:
            flat.append(np.log1p(v.cons - (site > 0).sum(-1)) / 3)
    flat += [(total[:, s] - total[:, 1 - s]) / total.sum(-1), 1 - gm.turn / np.maximum(gm.limit, 1)]
    return np.stack(planes, 1).astype(np.float32), np.stack(flat, 1).astype(np.float32)


def observe(gm, s):
    """The same as one picture [g, layer, row, col]."""
    p, f = facts(gm, s)
    f = np.broadcast_to(f[:, :, None], f.shape + (gm.m.T,))
    return np.concatenate([p, f], 1).reshape(gm.G, len(LAYERS), gm.m.H, gm.m.W)


def _around(a, m, k=1):
    """a [g, hex] or anything true within k hexes."""
    for _ in range(k):
        a = a | pad(a)[:, m.nb[:m.T]].any(-1)
    return a


def masks(gm, s):
    """What side s may choose, only where it changes something:
    move [g, hex, 25]; target [g, hex, 2] where our units can end, beside their units and in reach of a building;
    make [g, hex, 3] on our labs: nothing, Incisor, con; site [g, 1 + 2 hexes]: one new tile a turn: none, growth there,
    lab there (on our own lab: its missing quarters again)."""
    v, m = View(gm, s), gm.m
    n, G, T = v.units, gm.G, m.T
    mv = np.zeros((G, T, MOVES), bool)
    mv[:, :, 0] = True
    enough = np.stack([n >= 1, n >= 2, n >= 3, n >= 5], -1)                 # no two choices that mean the same
    wall = v.e_bhp > 0
    there = ((m.nb[:T] < T) & ~(wall[:, :, None] & pad(wall)[:, m.nb[:T]]))[..., None]
    mv[:, :, 1:] = (enough[:, :, None] & there).reshape(G, T, -1)
    tg = np.ones((G, T, 2), bool)
    tg[:, :, 1] = _around(n > 0, m) & _around(wall, m) & _around(v.e_units > 0, m, 2)
    make = np.ones((G, T, 3), bool)
    works, short = v.lab & (v.e_units == 0), v.part + v.lq < 4              # short: nothing to pay yet this turn
    make[:, :, 1], make[:, :, 2] = works & (short | (v.money >= B.UNIT_COST)[:, None]), works & (short | (v.money >= B.CON_COST)[:, None])
    own = (v.q > 0) | v.lab
    free = m.ok & (v.e_units == 0) & (v.e_q == 0) & ~v.e_lab & (v.e_site == 0) & (v.site == 0) & ~v.lab
    con = ((v.site > 0).sum(-1) < v.cons)[:, None]
    free &= (_around(own, m, SITE_REACH) | ~own.any(-1, keepdims=True)) & con
    mend = works & (v.lq < 4) & (v.site == 0) & con
    site = np.concatenate([np.ones((G, 1), bool), free & (v.q < 4) & (v.money >= B.Q_COST)[:, None], (free & (v.q == 0) | mend) & (v.money >= B.LQ_COST)[:, None]], 1)
    return mv, tg, make, site


def orders(gm, s, move, target, make, site):
    """Choices of side s (its own corner; site [g], the rest [g, hex]) -> Orders on the map."""
    v, m = View(gm, s), gm.m
    o, n, i = Orders(gm.G, m.T), v.units, np.arange(gm.G)
    k = np.asarray(move).astype(int) - 1
    amount = np.choose(k % 4, [n, (n + 1) // 2, (n + 3) // 4, np.minimum(n, 1)])
    g, t = np.nonzero((k >= 0) & (n > 0))
    o.move[g, t, k[g, t] // 4] = amount[g, t]
    o.focus[:], o.build[:] = target, np.where(v.lab, make, 0)
    site = np.asarray(site).astype(int)
    g = i[site > 0]
    t = site[g] - 1
    lab, h = t >= m.T, t % m.T
    o.build[g, h] = np.where(v.lab[g, h], np.where(lab, B_MEND, o.build[g, h]), np.where(lab, B_LAB, B_GROWTH))
    return v.orders(o)


def decode(a, gm, s):
    """The same from one row of numbers [g, 3 * hexes + 1]."""
    a, T = np.asarray(a).reshape(gm.G, -1), gm.m.T
    return orders(gm, s, a[:, :T], a[:, T:2 * T], a[:, 2 * T:3 * T], a[:, -1])


class HexWarEnv(gymnasium.Env if gymnasium else object):
    metadata = {"render_modes": ["ansi"], "render_fps": 4}

    def __init__(self, opponent="front", size="small", position=False, phi=1.0, reach=0.0, gamma=0.995, vary=0.2, render_mode=None):
        """opponent: a kind from bots.KINDS, "random", or a function (observation, masks) -> action."""
        self.opponent, self.size, self.position, self.vary, self.render_mode = opponent, size, position, vary, render_mode
        self.weights = dict(phi=phi, reach=reach, gamma=gamma)
        m = HexWar(1, size).m
        self.m = m
        self.observation_space = gymnasium.spaces.Box(-10, 30, (len(LAYERS), m.H, m.W), np.float32)
        self.action_space = gymnasium.spaces.MultiDiscrete([MOVES] * m.T + [2] * m.T + [3] * m.T + [1 + 2 * m.T])

    def reset(self, *, seed=None, options=None):
        """options={"game": a HexWar with one game} starts from any position."""
        super().reset(seed=seed)
        rng = self.np_random
        if options and options.get("game") is not None:
            self.gm = options["game"].copy([0])
        elif self.position:
            self.gm = P.midgame(self.size)
            while True:
                for s in (0, 1):
                    P.put(self.gm, s, P.scatter(rng, self.m, 30, int(rng.integers(1, 5)), 7 if self.size == "small" else 14))
                if not (self.gm.units > 0).all(1).any():
                    break
        else:
            self.gm = HexWar(1, self.size)
        self.foe = None if callable(self.opponent) else bots.make(self.opponent, 1, int(rng.integers(1 << 30)), **({} if self.opponent == "random" else {"vary": self.vary}))
        self.reward = Reward(self.gm, **self.weights)
        return observe(self.gm, 0)[0], {"turn": 0}

    def step(self, action):
        gm = self.gm
        mine = decode(np.asarray(action)[None], gm, 0)
        if self.foe is None:
            mk = np.concatenate([x.ravel() for x in masks(gm, 1)])
            flow = gm.step(mine, decode(np.asarray(self.opponent(observe(gm, 1)[0], mk))[None], gm, 1))
        else:
            flow = gm.step(mine, self.foe.act(gm, 1))
            self.foe.after(gm, 1, flow)
        r, parts = self.reward(gm)
        info = {k: float(v[0]) for k, v in parts.items()} | {"turn": int(gm.turn[0]), "winner": int(gm.winner[0])}
        return observe(gm, 0)[0], float(r[0]), bool(gm.done[0]), False, info

    def action_masks(self):
        return np.concatenate([x.ravel() for x in masks(self.gm, 0)])

    def sample(self, rng):
        """A random legal action."""
        return np.concatenate([np.atleast_1d((rng.random(x[0].shape) * x[0]).argmax(-1)) for x in masks(self.gm, 0)])

    def render(self):
        return P.text(self.gm) if self.render_mode == "ansi" else None
