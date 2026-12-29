"""How good a side stands: phi (what it HAS) and reach (WHERE it stands).  Both [g, side]; `lead` turns them into -1 .. 1."""
import numpy as np

import bar_values as B
from core import pad

DEADBAND = 1000.0       # score_config.json security_deadband, security_k
SEC_K = 0.5
HOLD = 0.8              # reach: how much a unit counts for a place one turn further away
EDGE = 0.25             # reach: worth of a free hex at the edge of growth, in full growth tiles


def phi(gm):
    """bot_score.py v5 for this game, in meq.  army_coherence is left out on purpose: it would pay for one big group."""
    army = (gm.hp / B.UNIT_HP).sum(-1) * B.UNIT_COST
    eco = (gm.bhp / B.Q_HP * B.Q_COST * ~gm.lab + gm.bhp / B.LAB_HP * B.LAB_COST * gm.lab).sum(-1) + gm.paid.sum(-1)
    threat = SEC_K * np.maximum(army[:, ::-1] - DEADBAND, 0)
    sec = np.where(threat > 0, army / np.maximum(army + threat, 1e-9), 1.0)
    inc = gm.income() * 60 / B.TURN_S * sec
    bank = gm.money + gm.cons * B.CON_COST
    return dict(army=army, eco=eco, income=inc, bank=bank, total=army + eco + inc + bank)


def reach(gm):
    """Who holds the valuable places: worth of each place x share of the strength that can be there soon.
    KNOWN FAULT: a unit counts for every place it could go to, so a lump in the middle looks better than it is."""
    m = gm.m
    w = np.power(HOLD, np.minimum(m.D, 60).astype(np.float32)) * (m.D < 900)
    a = (gm.hp / B.UNIT_HP).astype(np.float32) @ w + 1e-3
    share = a ** 2 / (a ** 2).sum(1, keepdims=True)
    worth = gm.bhp / B.Q_HP * B.Q_COST * ~gm.lab + gm.bhp / B.LAB_HP * B.LAB_COST * gm.lab
    empty = ~((gm.bhp > 0).any(1)) & m.ok
    edge = (pad(gm.q)[:, :, m.nb[:m.T]] > 0).any(-1) & empty[:, None]
    worth = (worth + edge * EDGE * 4 * B.Q_COST).sum(1)
    return (share * worth[:, None]).sum(-1)


def lead(v):
    return (v[:, 0] - v[:, 1]) / np.maximum(v.sum(-1), 1e-9)


class Reward:
    """Side 0's reward each turn: discount x lead after - lead before (phi and, if wanted, reach), + the result at the end.
    The lead counts as 0 once the game is over, so this shaping cannot change which play is best (Ng 1999)."""
    def __init__(self, gm, phi=1.0, reach=0.0, gamma=0.995):
        self.w, self.gamma = (phi, reach), gamma
        self.lead = self._lead(gm)

    def _lead(self, gm):
        self.parts = dict(phi=lead(phi(gm)["total"]), reach=lead(reach(gm)) if self.w[1] else np.zeros(gm.G))
        return np.where(gm.done, 0.0, self.w[0] * self.parts["phi"] + self.w[1] * self.parts["reach"])

    def __call__(self, gm):
        """After a step: (reward [g], its parts).  A game's result is paid once, on the turn it ends."""
        was = getattr(self, "over", np.zeros(gm.G, bool))
        new = self._lead(gm)
        shape = np.where(was, 0.0, self.gamma * new - self.lead)
        win = np.where(gm.done & ~was, np.select([gm.winner == 0, gm.winner == 1], [1.0, -1.0], 0.0), 0.0)
        self.lead, self.over = new, gm.done.copy()
        return shape + win, dict(result=win, shaping=shape, **{"lead_" + k: v for k, v in self.parts.items()})
