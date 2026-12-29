"""The player's network.  It sees env.facts, works out a few more pictures from them, and looks at the board hex by hex.

Extra pictures (GROUPS), OFF by default: on the small map they helped neither to judge a position nor to copy a bot's moves (README).
    touch   guns of each side that can shoot at this hex now
    reach   units of each side that can be here within 3 and within 6 turns
    eco     how much eco of each side is near, and how far the nearest building is
    army    how far the nearest unit of each side is
    build   turns until a growth tile here would be full"""
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

import bar_values as B
from core import get_map
from env import FLAT, MOVES, PLANES

GROUPS = dict(touch=2, reach=4, eco=4, army=2, build=1)
IX = {k: i for i, k in enumerate(PLANES)}


class Fields(nn.Module):
    """planes [g, plane, hex] -> planes and the extra pictures."""
    def __init__(self, size, groups):
        super().__init__()
        m, self.groups = get_map(size), tuple(groups)
        D = torch.tensor(np.minimum(m.D, 99).astype(np.float32))
        ok = torch.tensor(m.ok)
        on = (ok[:, None] & ok[None]).float()
        put = lambda k, v: self.register_buffer(k, v, persistent=False)  # noqa: E731
        put("near1", ((D <= 1) * on))
        put("near3", ((D <= 3) * on))
        put("near6", ((D <= 6) * on))
        put("pull", 0.75 ** D * on)
        put("D", D)
        self.n = len(PLANES) + sum(GROUPS[g] for g in self.groups)

    def nearest(self, mask):
        return torch.where(mask[:, None, :], self.D, 40.0).amin(-1).clamp(max=40)

    def forward(self, x):
        out, get = [x], lambda k: x[:, IX[k]]
        worth = [get(p + "quarters") * get(p + "health") + 1.77 * get(p + "lab") * get(p + "health") for p in ("", "e_")]     # in full growth tiles
        units = [torch.expm1(3 * get(p + "units")) for p in ("", "e_")]
        for g in self.groups:
            if g == "touch":
                e = [get(p + "guns") @ self.near1 / 3 for p in ("", "e_")]
            elif g == "reach":
                e = [torch.log1p(u @ k) / 4 for u in units for k in (self.near3, self.near6)]
            elif g == "eco":
                e = [torch.log1p(w @ self.pull) / 2 for w in worth] + [self.nearest(w > 0) / 10 for w in worth]
            elif g == "army":
                e = [self.nearest(u > 0.5) / 10 for u in units]
            else:
                q = get("quarters") * 4
                bp = B.CON_BP + (q * B.Q_BP + get("lab") * B.LAB_BP) @ self.near1 - get("lab") * B.LAB_BP
                way = self.nearest((q > 0) | (get("lab") > 0)) * B.CON_TRAVEL
                e = [((way + sum(torch.where(i < 4 - q, B.Q_BT / B.TURN_S / (bp + i * B.Q_BP), 0.0) for i in range(4))) / 50).clamp(max=2)]
            out.append(torch.stack(e, 1))
        return torch.cat(out, 1) * x[:, :1]


class HexConv(nn.Conv2d):
    """A hex and its 6 neighbours: a 3x3 filter on slanted coordinates, two corners shut."""
    def __init__(self, a, b):
        super().__init__(a, b, 3, padding=1)
        k = torch.ones(3, 3)
        k[0, 0] = k[2, 2] = 0
        self.register_buffer("shape", k, persistent=False)

    def forward(self, x):
        return F.conv2d(x, self.weight * self.shape, self.bias, padding=1)


class Norm(nn.GroupNorm):
    """GroupNorm that stays in half precision (autocast would go to full and back: slower, and twice the memory)."""
    def forward(self, x):
        with torch.autocast(x.device.type, enabled=False):
            return F.group_norm(x, self.num_groups, self.weight.to(x.dtype), self.bias.to(x.dtype), self.eps)


class Block(nn.Module):
    """Two looks at the neighbours; every hex also hears a summary of the whole board."""
    def __init__(self, c):
        super().__init__()
        self.a, self.b, self.all = HexConv(c, c), HexConv(c, c), nn.Linear(2 * c, c)
        self.n1, self.n2 = Norm(8, c), Norm(8, c)
        nn.init.zeros_(self.b.weight)

    def forward(self, x, mask):
        y = self.a(F.relu(self.n1(x)))
        y = y + self.all(pool(y, mask))[:, :, None, None]
        return x + self.b(F.relu(self.n2(y))) * mask


def pool(x, mask):
    return torch.cat([(x * mask).sum((2, 3)) / mask.sum(), (x * mask - 1e3 * (1 - mask)).amax((2, 3))], 1)


class Net(nn.Module):
    def __init__(self, size="small", width=64, blocks=6, groups=()):
        super().__init__()
        self.kw = dict(size=size, width=width, blocks=blocks, groups=tuple(groups))
        m = get_map(size)
        r, c = np.divmod(np.arange(m.T), m.W)
        q = c - r // 2 + m.H // 2                       # slanted column
        self.H, self.W, self.T = m.H, m.W + m.H // 2, m.T
        self.register_buffer("at", torch.tensor(r * self.W + q), persistent=False)
        mask = torch.zeros(self.H * self.W)
        mask[torch.tensor((r * self.W + q)[m.ok])] = 1
        self.register_buffer("mask", mask.view(1, 1, self.H, self.W), persistent=False)
        self.fields = Fields(size, groups)
        self.first, self.flat = HexConv(self.fields.n, width), nn.Linear(len(FLAT), width)
        self.blocks = nn.ModuleList(Block(width) for _ in range(blocks))
        self.end = Norm(8, width)
        self.per_hex = nn.Linear(width, MOVES + 2 + 3 + 2)
        self.none = nn.Linear(2 * width, 1)
        self.value = nn.Sequential(nn.Linear(2 * width, 128), nn.ReLU(), nn.Linear(128, 1))
        for x in (self.per_hex, self.none, self.value[-1]):
            x.weight.data *= 0.05
            nn.init.zeros_(x.bias)

    def trunk(self, planes, flat):
        with torch.no_grad(), torch.autocast(planes.device.type, enabled=False):
            x = self.fields(planes.float())
        g = x.new_zeros(len(x), x.shape[1], self.H * self.W)
        g[:, :, self.at] = x                            # the hexes that are not there are all 0
        h = self.first(g.view(len(x), -1, self.H, self.W)) + self.flat(flat.float())[:, :, None, None]
        h = h * self.mask
        for b in self.blocks:
            h = b(h, self.mask)
        return F.relu(self.end(h)) * self.mask

    def forward(self, planes, flat):
        """(move [g, hex, 25], target [g, hex, 2], make [g, hex, 3], site [g, 1 + 2 hexes]), value [g]"""
        h = self.trunk(planes, flat)
        p = pool(h, self.mask)
        y = self.per_hex(h.flatten(2)[:, :, self.at].transpose(1, 2)).float()
        mv, tg, mk, st = y.split([MOVES, 2, 3, 2], -1)
        site = torch.cat([self.none(p).float(), st[..., 0], st[..., 1]], 1)
        return (mv, tg, mk, site), self.value(p).float().squeeze(-1)


def choose(logits, masks, acts=None, best=False):
    """Choices (given, or drawn), the log of how likely all of a turn's choices together are, and how open they were (entropy)."""
    out, logp, ent = [], 0, 0
    for i, (l, k) in enumerate(zip(logits, masks)):
        lp = F.log_softmax(l.masked_fill(~k, -1e9), -1)
        if acts is None:
            a = lp.argmax(-1) if best else (lp - torch.log(-torch.log(torch.rand_like(lp).clamp(1e-9, 1 - 1e-7)))).argmax(-1)
        else:
            a = acts[i].long()
        x, e = lp.gather(-1, a[..., None]).squeeze(-1), -(lp.exp() * lp.masked_fill(~k, 0)).sum(-1)
        out.append(a)
        logp, ent = logp + (x.sum(-1) if x.dim() > 1 else x), ent + (e.sum(-1) if e.dim() > 1 else e)
    return out, logp, ent
