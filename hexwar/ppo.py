"""PPO on full games (building on) against the scripted bots, many games at once.

    python hexwar/ppo.py train --minutes 10 --out first            games/ppo/first.pt and first.csv
    python hexwar/ppo.py copy --out copy                          learn to play like the front bot, a start for PPO (~1 min)
    python hexwar/ppo.py train --minutes 60 --out second --start copy --warm 6
    (selfplay.py = against itself and older selves, all on the graphics card)
    python hexwar/ppo.py test first                                win rate against each bot, from turn 0

Needs numpy and PyTorch.  Worker processes play the rules and the bots; the graphics card (or the CPU) runs the network.
Games start at turn 0 or from the middle of a bot game seen from either side, so there is eco to kill and to protect from the start."""
import os

for _k in ("OPENBLAS_NUM_THREADS", "OMP_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(_k, "1")
import argparse  # noqa: E402
import csv  # noqa: E402
import multiprocessing as mp  # noqa: E402
import time  # noqa: E402
from pathlib import Path  # noqa: E402

import numpy as np  # noqa: E402

import bots  # noqa: E402
from core import HexWar  # noqa: E402
from env import facts, masks, orders  # noqa: E402
from position import _quiet, flip  # noqa: E402
from value import Reward, lead, phi  # noqa: E402

OUT = Path(__file__).resolve().parent / "games" / "ppo"
FOES = ("eco", "rush", "front", "fronts2", "weak")
GAMMA, LAM = 0.995, 0.95


class Foes:
    """One bot of each kind, each playing its own share of the games."""
    def __init__(self, kinds, G, seed, vary):
        kind = np.arange(G) % len(kinds)
        self.kind = kind
        self.part = [(np.nonzero(kind == i)[0], bots.make(k, int((kind == i).sum()), seed + i, vary)) for i, k in enumerate(kinds) if (kind == i).any()]

    def act(self, gm):
        """Orders for side 1, and what is needed afterwards."""
        self.sub = [gm.copy(i) for i, _ in self.part]
        out = None
        for (i, b), g in zip(self.part, self.sub):
            o = b.act(g, 1)
            if out is None:
                out = type(o)(gm.G, gm.m.T)
            out.move[i], out.focus[i], out.build[i] = o.move, o.focus, o.build
        return out

    def after(self, flow, begun):
        for (i, b), g in zip(self.part, self.sub):
            b.after(g, 1, flow[i])
            if len(begun):
                j = np.nonzero(np.isin(i, begun))[0]
                if len(j):
                    b.again(j)


def middles(seed, size, n=32, turns=200, every=20):
    """Positions from bot games, up to `turns`, not yet decided; half of them seen from the other side."""
    rng, out = np.random.default_rng(seed), []
    a, b = (bots.make(k, n, seed * 7 + i, 0.3) for i, k in enumerate(rng.choice(FOES, 2, replace=False)))
    gm = HexWar(n, size)
    for _ in range(turns // every):
        bots.play(gm, a, b, every)
        ok = np.nonzero(~gm.done & (abs(lead(phi(gm)["total"])) < 0.5))[0]
        if len(ok):
            k = len(ok) // 2
            out += [gm.copy(ok[:k]), flip(gm.copy(ok[k:]))]
    return [g for g in out if g.G]


def worker(pipe, G, size, kinds, seed, whole):
    """whole: every game from turn 0, once, for a test."""
    _quiet()
    rng = np.random.default_rng(seed)
    gm, first = HexWar(G, size), HexWar(1, size)
    foe = Foes(kinds, G, seed * 100, 0.0 if whole else 0.25)
    bank = [] if whole else middles(seed, size)

    def begin(ix):
        for i in ix:
            if bank and rng.random() < 0.6:
                b = bank[rng.integers(len(bank))]
                gm.put_game(i, b, rng.integers(b.G))
            else:
                gm.put_game(i, first, 0)
    begin(range(G))
    reward, r, over, won = Reward(gm, gamma=GAMMA), np.zeros(G), np.zeros(G, bool), np.full(G, -1)
    while True:
        ph = phi(gm)
        pipe.send((*facts(gm, 0), [np.packbits(x) for x in masks(gm, 0)], r.astype(np.float32), over, won, gm.turn.copy(), ph["eco"], ph["army"], gm.done.copy()))
        a = pipe.recv()
        if a is None:
            return
        o = orders(gm, 0, *a)
        flow = gm.step(o, foe.act(gm))
        r, _ = reward(gm)
        over, won = gm.done.copy(), gm.winner.copy()
        ix = [] if whole else np.nonzero(over)[0]
        begin(ix)
        foe.after(flow, ix)
        if len(ix):
            reward.lead, reward.over = reward._lead(gm), np.zeros(G, bool)


class Games:
    """Many games in worker processes, seen as one batch of tensors."""
    def __init__(self, G, size, kinds=FOES, seed=0, workers=8, whole=False, dev="cpu"):
        import torch
        from core import get_map
        self.t, self.dev, self.per, self.T = torch, dev, G // workers, get_map(size).T
        self.G, self.pipes, self.procs = self.per * workers, [], []
        ctx = mp.get_context("spawn")
        for w in range(workers):
            a, b = ctx.Pipe()
            p = ctx.Process(target=worker, args=(b, self.per, size, kinds, seed * 1000 + w, whole), daemon=True)
            p.start()
            self.pipes.append(a)
            self.procs.append(p)
        self.kind = np.tile(np.arange(self.per) % len(kinds), workers)

    def see(self):
        got, n, T, t = [p.recv() for p in self.pipes], self.per, self.T, self.t
        shapes = ((n, T, 25), (n, T, 2), (n, T, 3), (n, 1 + 2 * T))
        self.masks = [t.from_numpy(np.concatenate([np.unpackbits(g[2][k], count=int(np.prod(s))).reshape(s) for g in got])).to(self.dev).bool() for k, s in enumerate(shapes)]
        put = lambda k: t.from_numpy(np.concatenate([g[k] for g in got])).to(self.dev)  # noqa: E731
        self.obs = (put(0), put(1))
        self.reward, self.over, self.won, self.turn, self.eco, self.army, self.done = (np.concatenate([g[k] for g in got]) for k in range(3, 10))

    def act(self, acts):
        acts = [a.to(self.t.int16).cpu().numpy() for a in acts]
        for w, p in enumerate(self.pipes):
            p.send([a[w * self.per:(w + 1) * self.per] for a in acts])

    def close(self):
        for p in self.pipes:
            p.send(None)
        for p in self.procs:
            p.join(5)


def device():
    import torch
    torch.set_float32_matmul_precision("high")
    return "cuda" if torch.cuda.is_available() else "cpu"


def test(net, dev, games=160, size="small", seed=77, kinds=FOES, best=False):
    """Full games from turn 0 against each bot: {kind: (win, draw, loss shares, mean length)}."""
    import torch

    from net import choose
    g = Games(games, size, kinds, seed, whole=True, dev=dev)
    while True:
        g.see()
        if g.done.all():
            break
        with torch.no_grad(), torch.autocast(dev, torch.bfloat16, enabled=dev == "cuda"):
            logits, _ = net(*g.obs)
        g.act(choose(logits, g.masks, best=best)[0])
    out = {}
    for i, k in enumerate(kinds):
        x = g.kind == i
        out[k] = tuple(float((g.won[x] == w).mean()) for w in (0, 2, 1)) + (float(g.turn[x].mean()),)
    g.close()
    return out


def as_choices(gm, o, mk):
    """A bot's orders for side 0 as our choices: of several ways off a hex the biggest group, of several new tiles the first."""
    n, T = gm.units[:, 0], gm.m.T
    d, k = o.move.argmax(-1), np.maximum(o.move.max(-1), 0)
    part = k / np.maximum(n, 1)
    amount = np.where(part > 0.75, 0, np.where(part > 0.375, 1, np.where(k > 1, 2, 3)))
    move = np.where((k > 0) & (n > 0), 1 + d * 4 + amount, 0)
    lab = gm.lab[:, 0]
    new = np.concatenate([np.zeros((gm.G, 1), bool), ~lab & (o.build == 1), ~lab & (o.build == 2) | lab & (o.build == 3)], 1)
    out = [move, (o.focus > 0).astype(int), np.where(lab & (o.build < 3), o.build, 0)]
    out = [np.where(np.take_along_axis(m, x[..., None], -1)[..., 0], x, 0) for x, m in zip(out, mk)]
    new &= mk[3]
    return out + [np.where(new.any(1), new.argmax(1), 0)]


def lesson(job):
    """Positions of a bot against others, with what it chose there."""
    kind, seed, size = job
    G, out = 30, []
    gm, foe = HexWar(G, size), Foes(FOES, G, seed * 50, 0.3)
    a = bots.make(kind, G, seed, 0.1)
    while not gm.done.all() and gm.turn.max() < 260:
        o, keep = a.act(gm, 0), np.nonzero(~gm.done)[0]
        if gm.turn.max() % 4 == seed % 4:
            mk = masks(gm, 0)
            p, f = facts(gm, 0)
            out.append([p[keep].astype(np.float16), f[keep]] + [m[keep] for m in mk] + [c[keep].astype(np.int16) for c in as_choices(gm, o, mk)])
        flow = gm.step(o, foe.act(gm))
        a.after(gm, 0, flow)
        foe.after(flow, [])
    return [np.concatenate(x) for x in zip(*out)]


def copy(a):
    """Learn to play like a bot: a start for PPO."""
    import torch

    from net import Net, choose
    from position import pool
    dev = device()
    torch.manual_seed(a.seed)
    OUT.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    data = [torch.from_numpy(np.concatenate(x)) for x in zip(*pool().map(lesson, [(a.kind, i, a.size) for i in range(a.jobs)]))]
    n = len(data[0])
    print(f"{n} positions of {a.kind}, {time.time() - t0:.0f} s", flush=True)
    data = [x.to(dev) for x in data]
    net = Net(a.size, a.width, a.blocks).to(dev)
    steps = a.epochs * (n // 512)
    opt = torch.optim.AdamW(net.parameters(), 1e-3, weight_decay=0.01)
    plan = torch.optim.lr_scheduler.OneCycleLR(opt, 2e-3, total_steps=steps)
    for ep in range(a.epochs):
        tot = 0.0
        for b in torch.randperm(n, device=dev).split(512)[:n // 512]:
            x = [d[b] for d in data]
            with torch.autocast(dev, torch.bfloat16, enabled=dev == "cuda"):
                logits, _ = net(x[0], x[1])
            loss = -choose(logits, x[2:6], x[6:])[1].mean()
            opt.zero_grad()
            loss.backward()
            torch.nn.utils.clip_grad_norm_(net.parameters(), 1.0)
            opt.step()
            plan.step()
            tot += loss.item() * 512 / n
        print(f"pass {ep + 1}: {tot:.2f} away from the bot's turns (log loss, 0 = the same), {time.time() - t0:.0f} s", flush=True)
    torch.save(dict(net=net.state_dict(), kw=net.kw, turns=0), OUT / f"{a.out}.pt")
    print("won/drawn/lost %:", show(test(net, dev, size=a.size)))


def show(r):
    return "  ".join(f"{k} {100 * w:.0f}/{100 * d:.0f}/{100 * l:.0f} ({n:.0f} turns)" for k, (w, d, l, n) in r.items())


def train(a):
    import torch

    from net import Net, choose
    dev = device()
    torch.manual_seed(a.seed)
    OUT.mkdir(parents=True, exist_ok=True)
    if a.start:
        d = torch.load(OUT / f"{a.start}.pt", map_location=dev)
        net = Net(**d["kw"]).to(dev)
        net.load_state_dict(d["net"])
    else:
        net = Net(a.size, a.width, a.blocks).to(dev)
    opt = torch.optim.Adam(net.parameters(), a.lr, eps=1e-5)
    games = Games(a.games, a.size, tuple(a.foes.split(",")), a.seed, a.workers, dev=dev)
    G, N, turns, t0, rows, ends = games.G, a.steps, 0, None, [], []
    games.see()
    t0 = time.time()
    amp = lambda: torch.autocast(dev, torch.bfloat16, enabled=dev == "cuda")  # noqa: E731
    it = 0
    while time.time() - t0 < a.minutes * 60:
        it += 1
        for k, x in net.named_parameters():                         # after a copied start the judge learns first, and nothing else changes
            x.requires_grad_(it > a.warm or k.startswith("value."))
        for x in opt.param_groups:                                  # the steps get smaller towards the end
            x["lr"] = a.lr * max(0.1, 1 - (time.time() - t0) / (a.minutes * 60))
        buf, t_it = [[] for _ in range(6)], time.time()
        R, over = np.zeros((N, G), np.float32), np.zeros((N, G), bool)
        for n in range(N):
            with torch.no_grad(), amp():
                logits, v = net(*games.obs)
            acts, lp, _ = choose(logits, games.masks)
            for b, x in zip(buf, (games.obs[0].half(), games.obs[1], games.masks, [y.to(torch.int16) for y in acts], lp, v)):
                b.append(x)
            games.act(acts)
            games.see()
            R[n], over[n] = games.reward, games.over
            for i in np.nonzero(games.over)[0]:
                ends.append((games.kind[i], games.won[i]))
        with torch.no_grad(), amp():
            _, last = net(*games.obs)
        t_play = time.time()
        P, Fl, M, A, LP, V = buf
        V = torch.stack(V + [last])
        r, go = torch.from_numpy(R).to(dev), 1 - torch.from_numpy(over).to(dev).float()
        adv, run = torch.zeros_like(r), torch.zeros(G, device=dev)
        for n in reversed(range(N)):
            run = r[n] + GAMMA * go[n] * V[n + 1] - V[n] + GAMMA * LAM * go[n] * run
            adv[n] = run
        ret = (adv + V[:-1]).flatten()
        adv, old, v_old = adv.flatten(), torch.cat(LP), V[:-1].flatten()
        P, Fl = torch.cat(P), torch.cat(Fl)
        M, A = ([torch.cat([x[k] for x in L]) for k in range(4)] for L in (M, A))
        (kl, ent, vl), ep = learn(net, opt, (P, Fl, M, A, old, adv, ret), a, it <= a.warm)
        turns += N * G
        e = np.array(ends[-2000:]).reshape(-1, 2)
        win = [float((e[e[:, 0] == i, 1] == 0).mean()) if (e[:, 0] == i).any() else float("nan") for i in range(len(a.foes.split(",")))]
        rows.append(dict(it=it, minutes=round((time.time() - t0) / 60, 2), turns=turns, reward=float(R.mean()), kl=kl, entropy=ent, value_loss=vl,
                         explained=1 - float((ret - v_old).var() / ret.var()), epochs=ep, play_s=t_play - t_it, learn_s=time.time() - t_play, **{"win_" + k: w for k, w in zip(a.foes.split(","), win)}))
        if it % a.every == 1 or a.every == 1:
            x = rows[-1]
            print(f"{x['minutes']:5.1f} min {turns / 1e6:5.2f}M turns  {turns / (time.time() - t0):5.0f}/s  kl {kl:.3f}  open {ent:.1f}  value {x['explained']:.2f}  epochs {ep}  play {x['play_s']:.1f} s learn {x['learn_s']:.1f} s  won "
                  + " ".join(f"{k} {100 * w:.0f}%" for k, w in zip(a.foes.split(","), win)), flush=True)
            ends = ends[-2000:]
        if it % 50 == 0:
            torch.save(dict(net=net.state_dict(), kw=net.kw, turns=turns), OUT / f"{a.out}.pt")
    games.close()
    torch.save(dict(net=net.state_dict(), kw=net.kw, turns=turns), OUT / f"{a.out}.pt")
    with open(OUT / f"{a.out}.csv", "w", newline="") as f:
        w = csv.DictWriter(f, rows[0])
        w.writeheader()
        w.writerows(rows)
    if not a.no_test:
        print("full games from turn 0, won/drawn/lost %:", show(test(net, dev, size=net.kw["size"])))


def load(name, dev, size=None):
    """size: play on another map than the one it learned on (the network looks at every hex the same way, so it fits)."""
    import torch

    from net import Net
    p = Path(name)
    d = torch.load(p if p.suffix == ".pt" else OUT / f"{name}.pt", map_location=dev)
    net = Net(**{**d["kw"], "size": size or d["kw"]["size"]}).to(dev)
    net.load_state_dict(d["net"])
    net.sharp = d.get("sharp", 1.5)                 # selfplay.py pick measures it
    return net.eval()


def amp(dev):
    """Half precision, the kind this card is fast at (Colab's T4: float16, which needs a GradScaler)."""
    import torch
    good = dev == "cuda" and torch.cuda.is_bf16_supported(including_emulation=False)
    return torch.autocast(dev, torch.bfloat16 if good or dev != "cuda" else torch.float16, enabled=dev == "cuda")


def choose_all(logits, masks):
    from net import choose
    got, lp, _ = choose(logits, masks)
    return got, lp


def learn(net, opt, data, a, warm=False, scaler=None):
    """PPO passes over (planes, flat, masks, choices, log p, advantage, return): mean (kl, entropy, value loss) and passes done."""
    import torch

    from net import choose
    P, Fl, M, A, old, adv, ret = data
    dev = P.device.type
    adv, stat, n = (adv - adv.mean()) / (adv.std() + 1e-6), [], len(P)
    for ep in range(a.epochs):
        for b in torch.randperm(n, device=dev).split(a.batch):
            opt.zero_grad()
            part = torch.zeros(3, device=dev)
            for c in b.split(getattr(a, "micro", 0) or len(b)):                 # a batch that does not fit the card, in pieces: the same step
                with amp(dev):
                    logits, v = net(P[c], Fl[c])
                _, lp, ent = choose(logits, [x[c] for x in M], [x[c] for x in A])
                d, share = lp - old[c], len(c) / len(b)
                ratio = d.exp()
                pg = -torch.min(ratio * adv[c], ratio.clamp(1 - a.clip, 1 + a.clip) * adv[c]).mean()
                vl = ((v - ret[c]) ** 2).mean()
                loss = (vl + (0 if warm else pg - a.ent * ent.mean())) * share
                (scaler.scale(loss) if scaler else loss).backward()
                part += share * torch.stack([(ratio - 1 - d).mean().detach(), ent.mean().detach(), vl.detach()])
            if scaler:
                scaler.unscale_(opt)
            torch.nn.utils.clip_grad_norm_(net.parameters(), 0.5)
            scaler.step(opt) if scaler else opt.step()
            if scaler:
                scaler.update()
            stat.append(part)
            if len(stat) % 8 == 0 and torch.stack(stat[-8:])[:, 0].mean() > 2 * a.kl:      # changed too much already
                return torch.stack(stat).mean(0).tolist(), ep + 1
        if torch.stack(stat[-max(1, n // a.batch):])[:, 0].mean() > a.kl:
            break
    return torch.stack(stat).mean(0).tolist(), ep + 1


class NetBot:
    """A trained player, used like the ones in bots.py.  sharp: how much it prefers its likeliest choices (default: what `selfplay.py pick` found, else 1.5)."""
    def __init__(self, name, seed=0, size=None, sharp=None):
        import torch
        self.dev = device()
        self.net = load(name, self.dev, size)
        self.sharp = sharp or self.net.sharp
        torch.manual_seed(seed)

    def act(self, gm, s):
        import torch

        from net import choose
        put = lambda x: torch.from_numpy(x).to(self.dev)  # noqa: E731
        with torch.no_grad():
            logits, _ = self.net(*map(put, facts(gm, s)))
            a = choose([x * self.sharp for x in logits], [put(x) for x in masks(gm, s)])[0]
        return orders(gm, s, *(x.cpu().numpy() for x in a))

    def after(self, gm, s, flow):
        pass

    def again(self, i):
        pass


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="do", required=True)
    t = sub.add_parser("train")
    for k, v in dict(minutes=10.0, games=512, steps=32, epochs=2, batch=1024, lr=7e-4, clip=0.2, kl=0.03, ent=0.003, width=48, blocks=4, seed=0, workers=8, every=10, warm=0).items():
        t.add_argument("--" + k, type=type(v), default=v)
    for k, v in dict(size="small", foes=",".join(FOES), out="first", start="").items():
        t.add_argument("--" + k, default=v)
    t.add_argument("--no-test", action="store_true")
    c = sub.add_parser("copy")
    for k, v in dict(kind="front", out="copy", size="small", width=48, blocks=4, epochs=6, jobs=24, seed=0).items():
        c.add_argument("--" + k, type=type(v), default=v)
    s = sub.add_parser("test")
    s.add_argument("name")
    s.add_argument("--games", type=int, default=160)
    s.add_argument("--best", action="store_true", help="always the likeliest choice instead of a draw")
    a = ap.parse_args()
    if a.do == "train":
        train(a)
    elif a.do == "copy":
        copy(a)
    else:
        net = load(a.name, device())
        print("won/drawn/lost %:", show(test(net, device(), a.games, net.kw["size"], best=a.best)))


if __name__ == "__main__":
    main()
