"""Races in hexes (one speed, so time = hexes) and standing move-to orders for the page."""
import numpy as np

from core import FAR

NEVER = 200


def held(units, m, tmax):
    """[tau][g, x]: units that can be at x within tau turns."""
    G, T = units.shape
    g, t = np.nonzero(units)
    D = np.minimum(m.D[t], tmax + 1)                                    # arrival turn of each stack at each hex
    at = ((D * G + g[:, None]) * T + np.arange(T)).ravel()
    n = np.bincount(at, np.repeat(units[g, t], T), (tmax + 2) * G * T)
    return np.cumsum(n.reshape(tmax + 2, G, T)[:-1], 0, dtype=np.float32)


def made(labs, m, tmax):
    """[tau][g, x]: units the labs can have there within tau turns, one a turn each."""
    n = np.cumsum(held(labs, m, tmax), 0)
    return np.concatenate([np.zeros_like(n[:1]), n[:-1]])


def first_time(power, need):
    """First tau at which power[tau] >= need (NEVER if not)."""
    hit = power >= need
    return np.where(hit.any(0), hit.argmax(0), NEVER).astype(np.int16)


def _nbs(a, m, fill):
    p = np.concatenate([a, np.full((len(a), 1), fill, a.dtype)], -1)
    return p[:, m.nb[:m.T]]


def _best(a, m, fill, wall, best):
    """Best neighbour value of each hex; no step goes from one wall hex (their building) to the next."""
    n = best(_nbs(a, m, fill), -1)
    return n if wall is None else np.where(wall, best(_nbs(np.where(wall, fill, a).astype(a.dtype), m, fill), -1), n)


def turn_back(m, start, home, shut, wall=None):
    """The turn-back map.  start [g] = hex of the front, home [g, x] = where it is safe once it is there first, shut [g, x] = first turn at which
    enough of theirs can be at x, wall [g, x] = their buildings (as if they stood all the time).  A = first turn the front can be at x; L = last turn it may still be there and get home,
    reaching every hex on the way before them.  Go and come back is possible where A <= L."""
    G = len(start)
    shut = shut.astype(np.int16)
    L = np.where(home, shut - 1, -1).astype(np.int16)
    while True:
        n = np.minimum(shut - 1, _best(L, m, -1, wall, np.max) - 1)
        n = np.where(m.ok, np.maximum(np.maximum(n, L), -1), -1).astype(np.int16)
        if (n == L).all():
            break
        L = n
    A = np.full((G, m.T), NEVER, np.int16)
    A[np.arange(G), start] = 0
    while True:
        n = _best(A, m, NEVER, wall, np.min) + 1
        n = np.where((n < shut) & (n < A) & m.ok, n, A).astype(np.int16)
        if (n == A).all():
            break
        A = n
    return A, L


def path_step(m, t, goal, blocked, wall=None):
    """Next direction from t toward goal round the blocked hexes (one game), or None.  With no way round their buildings
    (wall): straight at them, so it stands on the edge one and shoots its way in."""
    wall = np.zeros(m.T, bool) if wall is None else wall
    if t == goal:
        return None
    dist = np.full(m.T + 1, FAR)
    dist[goal] = 0
    ring, k = [goal], 0
    while ring and dist[t] == FAR:
        k += 1
        nxt = []
        for x in ring:
            for y in m.nb[x]:
                if y < m.T and dist[y] == FAR and (y == t or not blocked[y]) and not (wall[x] and wall[y]):
                    dist[y] = k
                    nxt.append(y)
        ring = nxt
    if dist[t] == FAR:
        if wall.any():
            return path_step(m, t, goal, blocked)
        return None if not blocked.any() else path_step(m, t, goal, wall)
    d = np.where(m.nb[t] < m.T, dist[m.nb[t]], FAR)
    if wall[t]:
        d = np.where(np.append(wall, False)[m.nb[t]], FAR, d)
    return int(d.argmin())


class Standing:
    """Move-to orders of one side in one game: groups {hex, n, goal, focus, then}; then = the hexes to go to
    after goal.  Lab rally points make groups by themselves."""
    def __init__(self, m, side):
        self.m, self.s, self.groups, self.rally, self.repeat, self.count, self.last = m, side, [], {}, {}, {}, []

    def order(self, t, n, goal, focus=0):
        """n units on hex t go to goal; they leave the groups they were in.  goal = t: stay there."""
        here = [g for g in self.groups if g["hex"] == t]
        loose = max(0, self.count.get(t, 0) - sum(g["n"] for g in here))
        free = n - loose
        for g in here:
            k = min(max(free, 0), g["n"])
            g["n"] -= k
            free -= k
        self.groups = [g for g in self.groups if g["n"] > 0]
        self.last = [dict(hex=int(t), n=int(n), goal=int(goal), focus=int(focus), then=[])]
        self.groups += self.last

    def chain(self, t, n, goal, focus=0, more=False):
        """Go to goal after the orders they have.  more: add to the group of the order before, wherever it is by now.  A whole
        stack that is already on its way keeps its orders and gets one more; anybody else starts with this one."""
        if more:
            self.last = [g for g in self.last if any(g is x for x in self.groups)]
            for g in self.last:
                g["then"].append(int(goal))
            return
        going = [g for g in self.groups if g["hex"] == t and g["goal"] != t]
        if going and n >= self.count.get(t, 0) == sum(g["n"] for g in going):
            for g in going:
                g["then"].append(int(goal))
            self.last = going
        else:
            self.order(t, n, goal, focus)

    def see(self, gm):
        """Bring the groups in line with what is alive; new units on a lab follow its rally point."""
        u = gm.units[0, self.s]
        self.count = {int(t): int(u[t]) for t in np.nonzero(u)[0]}
        for t in {g["hex"] for g in self.groups}:
            over = sum(g["n"] for g in self.groups if g["hex"] == t) - self.count.get(t, 0)
            for g in self.groups:
                if g["hex"] == t and over > 0:
                    k = min(over, g["n"])
                    g["n"] -= k
                    over -= k
        self.groups = [g for g in self.groups if g["n"] > 0]
        for t, goal in self.rally.items():
            loose = self.count.get(t, 0) - sum(g["n"] for g in self.groups if g["hex"] == t)
            if loose > 0 and gm.lab[0, self.s, t] and goal != t:
                self.groups.append(dict(hex=t, n=loose, goal=goal, focus=0, then=[]))

    def fill(self, gm, o):
        """Write this turn's step of every group into Orders o."""
        self.see(gm)
        foe, wall = gm.units[0, 1 - self.s] > 0, gm.wall()[0, self.s]
        for g in self.groups:
            d = path_step(self.m, g["hex"], g["goal"], foe, wall)
            g["d"] = d
            if d is not None:
                o.move[0, g["hex"], d] += g["n"]
            end = g["hex"] if d is None else self.m.nb[g["hex"], d]
            if g["focus"]:
                o.focus[0, end] = o.focus[0, g["hex"]] = 1
        for t, b in self.repeat.items():
            if gm.lab[0, self.s, t] and o.build[0, t] == 0:
                o.build[0, t] = b
        return o

    def moved(self, flow):
        for g in self.groups:
            if g.get("d") is not None and flow[0, self.s, g["hex"], g["d"]] > 0:
                g["hex"] = int(self.m.nb[g["hex"], g["d"]])
        for g in self.groups:
            while g["then"] and g["hex"] == g["goal"]:
                g["goal"] = g["then"].pop(0)
        out = {}
        for g in self.groups:                       # groups with the same orders on one hex become one
            k = (g["hex"], g["goal"], g["focus"], tuple(g["then"]))
            if k in out:
                out[k]["n"] += g["n"]
                if any(g is x for x in self.last):
                    self.last.append(out[k])
            else:
                out[k] = g
        self.groups = [g for g in out.values()]
