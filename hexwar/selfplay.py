"""Make the strongest player: PPO against itself, its older selves and the players in games/ppo, all on the graphics card.

    python selfplay.py train --name strong --hours 3        makes or carries on DIR/strong.state.pt (stop it whenever you like)
    python selfplay.py pick --name strong                   the best of its checkpoints -> DIR/strong_best.pt
    python selfplay.py bank                                 positions to start from, from bot games (the notebook gets them ready made)

- A new network starts as a copy of --teacher, or first learns from it when it has another size.  One network fits both maps: train on small, carry on with --size fmp.
- Opponents: most games are against itself.  The rest are split over a few tables, each with one older self or fixed player; those that
  still beat it are drawn more often, so it cannot forget how to beat them.
- The step size follows how much each round changes the player (kl), so there is no fixed end."""
import argparse
import csv
import os
import time
from pathlib import Path

import numpy as np

import gpu
from ppo import GAMMA, LAM, amp, choose_all, device, learn, load

HERE = Path(__file__).resolve().parent
OLD = 24                # older selves kept as opponents
STAY = 16               # rounds an opponent stays at its table (512 turns: more than a whole game)
EASE = 20               # rounds until the step size is up to full: the first steps of a new network change its play far too much


def torch_():
    import torch
    return torch


def play_turn(w, players, x=None):
    """One turn of every game.  players = [(net, seats it plays, sharp)].  Returns what the first one saw and chose."""
    torch = torch_()
    x = x or gpu.Seats(w)
    (p, f), m = gpu.facts(w, x), gpu.masks(w, x)
    acts, first = None, None
    for net, who, sharp in players:
        with torch.no_grad(), amp(w.dev):
            logits, v = net(p[who], f[who])
        mk = [y[who] for y in m]
        got, lp = choose_all([y * sharp for y in logits], mk)
        if acts is None:
            acts, first = [torch.zeros(len(p), *y.shape[1:], dtype=y.dtype, device=w.dev) for y in got], (p[who], f[who], mk, got, lp, v)
        for a, y in zip(acts, got):
            a[who] = y
    w.step(*gpu.orders(w, *acts, x))
    return first


def duels(pairs, dev, size="small", games=256):
    """Whole games from turn 0 for every (a, b, sharp a, sharp b), half from each side: [(won, drawn, lost by a, mean length)].
    Many match-ups are played at once: that takes hardly longer than one."""
    torch = torch_()
    once, piece = (2048, 1024) if size == "small" else (192, 64)              # games at once, seats a network looks at at once
    group = max(1, once // games)
    if len(pairs) > group:
        return [r for i in range(0, len(pairs), group) for r in duels(pairs[i:i + group], dev, size, games)]
    w = gpu.War(games * len(pairs), size, dev)
    seat = torch.arange(2 * w.G, device=dev)
    first = (seat % 2) == (seat // 2 % 2)                   # a has side 0 of even games, side 1 of odd ones
    pair = seat // 2 // games
    while not w.done.all():
        on, who = ~w.done.repeat_interleave(2), []
        for k, (a, b, sa, sb) in enumerate(pairs):
            for net, mine, sharp in ((a, first, sa), (b, ~first, sb)):
                who += [(net, x, sharp) for x in torch.nonzero(on & mine & (pair == k))[:, 0].split(piece) if len(x)]
        play_turn(w, who)
    side = torch.arange(w.G, device=dev) % 2
    got = torch.stack([(w.winner == side).float(), (w.winner == 2).float(), (w.winner == 1 - side).float(), w.turn.float()], 1)
    return [tuple(x) for x in got.view(len(pairs), games, 4).mean(1).tolist()]


def duel(a, b, dev, size="small", games=256, sharp=(1.0, 1.0)):
    return duels([(a, b, *sharp)], dev, size, games)[0]


# ---- where games start
def bank_file(size):
    return HERE / "games" / "ppo" / f"bank_{size}.npz"


def make_bank(size, jobs=8):
    from position import pool
    from ppo import middles
    n, turns, every = (32, 200, 20) if size == "small" else (8, 200, 25)
    got = [g for r in pool().map(middles, range(jobs), [size] * jobs, [n] * jobs, [turns] * jobs, [every] * jobs) for g in r]
    bank_file(size).parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(bank_file(size), **{k: np.concatenate([getattr(g, k) for g in got]) for k in gpu.STATE})
    print(f"{size}: {sum(g.G for g in got)} positions", flush=True)


def load_bank(size, dev):
    from core import HexWar
    if not bank_file(size).exists():
        make_bank(size)
    z = np.load(bank_file(size))
    g = HexWar(len(z["turn"]), size)
    for k in gpu.STATE:
        setattr(g, k, z[k])
    return gpu.War(1, size, dev).load(g)


# ---- a new network learns from an old one
def follow(net, teacher, bank, dev, size, minutes, batch):
    """net learns to choose and judge like the teacher, on positions the teacher plays itself."""
    torch = torch_()
    G = max(64, min(512, batch))
    w, zero = gpu.War(G, size, dev), gpu.War(1, size, dev)
    opt = torch.optim.AdamW(net.parameters(), 1e-3, weight_decay=0.01)
    scale = torch.amp.GradScaler(enabled=needs_scaler(dev))
    every, t0, n = torch.arange(2 * G, device=dev), time.time(), 0
    w.put_games(every[:G], bank, torch.randint(bank.G, (G,), device=dev))
    while time.time() - t0 < minutes * 60:
        for x in opt.param_groups:
            x["lr"] = 1e-3 * min(1, (n + 1) / 50) * max(0.05, 1 - (time.time() - t0) / (minutes * 60))
        x = gpu.Seats(w)
        (p, f), m = gpu.facts(w, x), gpu.masks(w, x)
        with torch.no_grad(), amp(dev):
            want, v = teacher(p, f)
        i = torch.randperm(2 * G, device=dev)[:batch]
        with amp(dev):
            got, u = net(p[i], f[i])
        loss = ((u - v[i]) ** 2).mean()
        for a, b, k in zip(got, want, m):
            la, lb = (torch.log_softmax(y.masked_fill(~k[i], -1e4), -1) for y in (a, b[i]))
            loss = loss + (lb.exp() * (lb - la)).sum(-1).reshape(len(i), -1).sum(1).mean()
        opt.zero_grad()
        scale.scale(loss).backward()
        scale.unscale_(opt)
        torch.nn.utils.clip_grad_norm_(net.parameters(), 1.0)
        scale.step(opt)
        scale.update()
        acts, _ = choose_all(want, m)
        w.step(*gpu.orders(w, *acts, x))
        i = torch.nonzero(w.done)[:, 0]
        if len(i):
            k = torch.rand(len(i), device=dev) < 0.5
            w.put_games(i[k], bank, torch.randint(bank.G, (int(k.sum()),), device=dev))
            w.put_games(i[~k], zero, torch.zeros(int((~k).sum()), dtype=torch.long, device=dev))
        n += 1
        if n % 200 == 0:
            print(f"  learning from the teacher: {(time.time() - t0) / 60:.1f} min, still {loss.item():.2f} apart", flush=True)


def needs_scaler(dev):
    torch = torch_()
    return dev == "cuda" and not torch.cuda.is_bf16_supported(including_emulation=False)


def half(net):
    """Its weights in half precision: plenty for an opponent, and the saved file is half as big."""
    return {k: v.detach().half() if v.is_floating_point() else v.clone() for k, v in net.state_dict().items()}


def save(path, **d):
    """All or nothing: a session that dies while saving must not spoil the file."""
    torch_().save(d, str(path) + ".part")
    os.replace(str(path) + ".part", path)


# ---- training
def train(a):
    torch = torch_()
    from core import get_map
    from net import Net
    dev, folder = device(), Path(a.dir)
    folder.mkdir(parents=True, exist_ok=True)
    state, table = folder / f"{a.name}.state.pt", folder / f"{a.name}.csv"
    hexes = get_map(a.size).T
    size = a.size
    bank, zero = load_bank(size, dev), gpu.War(1, size, dev)
    fixed = [load(p, dev, size) for p in a.fixed.split(",") if p]
    names = [Path(p).stem for p in a.fixed.split(",") if p]
    s = torch.load(state, map_location=dev, weights_only=True) if state.exists() else None
    kw = dict(s["kw"], size=size) if s else dict(size=size, width=a.width, blocks=a.blocks, groups=())
    memory = torch.cuda.mem_get_info()[0] / 1e9 if dev == "cuda" else 6     # free now; a card that runs out slows down 10 times or stops
    small = 221 / hexes * memory / 6                                # everything below is for 6 GB free and the small map
    a.micro = int(np.clip(640 * small * (64 * 6) / (kw["width"] * kw["blocks"]), 16, 2048)) // 16 * 16      # positions the card can learn from at once
    a.batch = a.batch or max(a.micro, 768)
    a.steps = a.steps or (32 if size == "small" else 64)
    a.games = a.games or int(np.clip((512 if size == "small" else 700) * small, 32, 1024)) // 16 * 16
    G, N, S = a.games, a.steps, 2 * a.games
    net = Net(**kw).to(dev)
    opt = torch.optim.Adam(net.parameters(), a.lr, eps=1e-5)
    scale = torch.amp.GradScaler() if needs_scaler(dev) else None
    print(f"{size} map on {torch.cuda.get_device_name(0) if dev == 'cuda' else 'the processor'}: {G} games at once, batches of {a.batch} ({a.micro} at a time), "
          f"network {kw['width']} x {kw['blocks']}, {bank.G} start positions, fixed opponents {', '.join(names) or 'none'}", flush=True)

    def other(d):
        n = Net(**kw).to(dev)
        n.load_state_dict(d)
        return n.eval()
    if s:
        net.load_state_dict(s["net"])
        opt.load_state_dict(s["opt"])
        if scale and s["scale"]:
            scale.load_state_dict(s["scale"])
        it, turns, hours, lr, past = s["it"], s["turns"], s["hours"], s["lr"], s["past"]
        print(f"carrying on: round {it}, {turns / 1e6:.2f}M turns, {hours:.1f} hours so far", flush=True)
    else:
        it, turns, hours, lr, past = 0, 0, 0.0, a.lr, []
        if a.teacher:
            teacher = load(a.teacher, dev, size)
            if {**teacher.kw, "size": 0} == {**net.kw, "size": 0}:
                net.load_state_dict(teacher.state_dict())
                print(f"  starts as a copy of {a.teacher}", flush=True)
            else:
                follow(net, teacher, bank, dev, size, a.teach_minutes, a.micro)
                x = duel(net, teacher, dev, size, a.duel)
                print(f"  against its teacher now: won {100 * x[0]:.0f} drawn {100 * x[1]:.0f} lost {100 * x[2]:.0f} %", flush=True)
            if dev == "cuda":
                torch.cuda.empty_cache()
    past = [(f"round {k}", d) for k, d in past]                                    # (name, weights)
    if not past:
        past = [("round 0", half(net))]
    score = {n: 0.5 for n in names + [n for n, _ in past]}                      # how often we beat each, lately
    score.update({k: v for k, v in (s["score"] if s else {}).items() if k in score})

    w = gpu.War(G, size, dev)
    tables = 0 if a.old <= 0 else min(4, max(1, int(G * a.old) // 8))
    per = int(G * a.old) // tables if tables else 0
    at = [torch.arange(G - (k + 1) * per, G - k * per, device=dev) for k in range(tables)]      # the games of each table
    ours = torch.ones(S, dtype=torch.bool, device=dev)
    for i in at:
        ours[2 * i + (i % 2 == 0)] = False                          # we have side 0 in even games, side 1 in odd ones
    ours = torch.nonzero(ours)[:, 0]
    foe, seat_of = [None] * tables, [2 * i + (i % 2 == 0).long() for i in at]

    def begin(i, fresh=0.5):
        if len(i):
            mid = torch.rand(len(i), device=dev) >= fresh
            w.put_games(i[mid], bank, torch.randint(bank.G, (int(mid.sum()),), device=dev))
            w.put_games(i[~mid], zero, torch.zeros(int((~mid).sum()), dtype=torch.long, device=dev))

    def sit(k):
        """A new opponent at table k: more often one that beats us."""
        pool = names + [n for n, _ in past]
        p = np.array([(1 - score[n]) ** 2 + 0.03 for n in pool])
        n = pool[np.random.choice(len(pool), p=p / p.sum())]
        foe[k] = (n, fixed[names.index(n)] if n in names else other(dict(past)[n]))
        begin(at[k])

    def lead():
        t = w.phi()["total"]
        x = (t[:, 0] - t[:, 1]) / t.sum(-1)
        return torch.stack([x, -x], 1).flatten()
    begin(torch.arange(G, device=dev))
    for k in range(tables):
        sit(k)
    was, t0, h0, rows, t_save, t_test = lead(), time.time(), hours, [], time.time(), time.time()

    def keep():
        save(state, net=net.state_dict(), opt=opt.state_dict(), scale=scale.state_dict() if scale else None, kw=kw, it=it, turns=turns, hours=hours, lr=lr,
             past=[(int(n.split()[1]), d) for n, d in past], score=score)
        save(folder / f"{a.name}.pt", net=net.state_dict(), kw=kw, turns=turns)
        if rows:
            new = not table.exists()
            with open(table, "a", newline="") as f:
                c = csv.DictWriter(f, rows[0])
                c.writeheader() if new else None
                c.writerows(rows)
            rows.clear()
    try:
        while time.time() - t0 < a.hours * 3600:
            it += 1
            for g in opt.param_groups:
                g["lr"] = lr * min(1, it / EASE)
            if tables and it % (STAY // tables) == 0:               # one table at a time gets a new opponent
                sit(it // (STAY // tables) % tables)
                was = lead()
            buf, t_it, wins = [[] for _ in range(8)], time.time(), []
            for n in range(N):
                P, F, M, A, LP, V = play_turn(w, [(net, ours, 1.0)] + [(foe[k][1], seat_of[k], a.sharp) for k in range(tables)])
                now, over = lead(), w.done.repeat_interleave(2)
                win = torch.stack([(w.winner == 0).float() - (w.winner == 1).float(), (w.winner == 1).float() - (w.winner == 0).float()], 1).flatten()
                rew = torch.where(over, win, GAMMA * now) - was
                for b, y in zip(buf, (P.half(), F, M, [y.short() for y in A], LP, V, rew[ours].float(), over[ours])):
                    b.append(y)
                if w.done.any():
                    for k in range(tables):
                        d = at[k][w.done[at[k]]]
                        if len(d):
                            wins.append((foe[k][0], (w.winner[d] == d % 2).float().mean().item(), len(d)))
                    begin(torch.nonzero(w.done)[:, 0])
                    now = lead()
                was = now
            x = gpu.Seats(w)
            p, f = gpu.facts(w, x)
            with torch.no_grad(), amp(dev):
                last = net(p[ours], f[ours])[1]
            t_play = time.time()
            for n, x, c in wins:
                if n not in score:                                  # an older self dropped since: it plays on until its table changes
                    continue
                score[n] += (1 - 0.98 ** c) * (x - score[n])
            P, F, M, A, LP, V, R, over = buf
            P, F, LP = torch.cat(P), torch.cat(F), torch.cat(LP)
            V, R, go = torch.stack(V + [last]), torch.stack(R), 1 - torch.stack(over).float()
            adv, run = torch.zeros_like(R), 0
            for n in reversed(range(N)):
                run = R[n] + GAMMA * go[n] * V[n + 1] - V[n] + GAMMA * LAM * go[n] * run
                adv[n] = run
            ret = (adv + V[:-1]).flatten()
            M, A = ([torch.cat([y[k] for y in L]) for k in range(4)] for L in (M, A))
            buf.clear()
            (kl, ent, vl), ep = learn(net, opt, (P, F, M, A, LP, adv.flatten(), ret), a, scaler=scale)
            if not np.isfinite(kl + vl):
                raise RuntimeError("the network broke (not a number); the last saved state is still good, start again to carry on")
            lr = float(np.clip(lr * (1.1 if kl < 0.2 * a.kl else 0.8 if kl > 0.67 * a.kl else 1), 2e-5, 1e-3))
            turns, hours = turns + N * G, h0 + (time.time() - t0) / 3600
            worst = min(score, key=score.get)
            rows.append(dict(it=it, hours=round(hours, 3), turns=turns, kl=round(kl, 5), lr=lr, entropy=round(ent, 2), explained=round(1 - float((ret - V[:-1].flatten()).var() / ret.var()), 3),
                             hardest=worst, beat_hardest=round(score[worst], 2), play_s=round(t_play - t_it, 2), learn_s=round(time.time() - t_play, 2)))
            if it % a.every == 0 or it == 1:
                r = rows[-1]
                print(f"round {it}  {hours:.2f} h  {turns / 1e6:.2f}M turns  kl {kl:.3f}  step {lr:.0e}  open {ent:.1f}  judges {r['explained']:.2f}  "
                      f"hardest: {worst} (we win {100 * score[worst]:.0f}%)  play {r['play_s']:.1f} s learn {r['learn_s']:.1f} s", flush=True)
            if it % a.keep == 0:
                past.append((f"round {it}", half(net)))
                score[past[-1][0]] = 0.5
                if len(past) > OLD:                                 # thin out the easiest of the older half
                    k = max(range(len(past) // 2), key=lambda j: score[past[j][0]])
                    score.pop(past.pop(k)[0])
            if time.time() - t_test > a.test_minutes * 60:
                rivals = list(zip(names, fixed)) + [(past[len(past) // 2][0], other(past[len(past) // 2][1]))]
                got = [(n, r[:2]) for (n, _), r in zip(rivals, duels([(net, f, a.sharp, a.sharp) for _, f in rivals], dev, size, a.duel))]
                tests = folder / f"{a.name}_tests.csv"
                new = not tests.exists()
                with open(tests, "a", newline="") as f:
                    f.write("hours,turns,size,against,won,drawn\n" if new else "")
                    f.writelines(f"{hours:.3f},{turns},{size},{n if n in names else 'older self'},{x[0]:.3f},{x[1]:.3f}\n" for n, x in got)
                print("  whole games won against " + ", ".join(f"{n} {100 * x[0]:.0f}%" + (f" (drawn {100 * x[1]:.0f}%)" if x[1] > 0.05 else "") for n, x in got), flush=True)
                t_test = time.time()
            if time.time() - t_save > a.save_minutes * 60:
                keep()
                t_save = time.time()
    except KeyboardInterrupt:
        print("stopped by hand", flush=True)
    keep()
    print(f"saved: {state}", flush=True)


def pick(a):
    """Every checkpoint kept, and the fixed players, against each other: the best on average, and not only against its own kind, wins."""
    torch = torch_()
    from net import Net
    dev, folder = device(), Path(a.dir)
    s = torch.load(folder / f"{a.name}.state.pt", map_location=dev, weights_only=True)
    kw = dict(s["kw"], size=a.size)
    last = s["past"][-(a.last - 1):] + [(s["it"], s["net"])]
    nets = []
    for k, d in last:
        n = Net(**kw).to(dev)
        n.load_state_dict(d)
        nets.append((f"round {k}", n.eval(), d))
    foes = [(Path(p).stem, load(p, dev, a.size)) for p in a.fixed.split(",") if p]
    names = [n for n, *_ in nets] + [n for n, _ in foes]
    W = np.full((len(nets), len(names)), np.nan)
    every = [n for _, n, _ in nets] + [n for _, n in foes]
    todo = [(i, j) for i in range(len(nets)) for j in range(i + 1, len(names))]
    print(f"{len(todo)} match-ups of {a.duel} games ...", flush=True)
    for (i, j), x in zip(todo, duels([(every[i], every[j], a.sharp, a.sharp) for i, j in todo], dev, a.size, a.duel)):
        W[i, j] = x[0] + x[1] / 2
        if j < len(nets):
            W[j, i] = 1 - W[i, j]
    mean = np.nanmean(W, 1)
    for i in np.argsort(-mean):
        print(f"{names[i]:>12s}  {100 * mean[i]:.0f}% on average   " + "  ".join(f"{n} {100 * x:.0f}" for n, x in zip(names, W[i]) if x == x), flush=True)
    b = int(mean.argmax())
    rivals, sharps = [n for i, n in enumerate(every[:len(nets)]) if i != b][-2:] + every[-1:], (1.0, 1.5, 2.0, 3.0)
    x = duels([(every[b], n, sharp, 1.0) for sharp in sharps for n in rivals], dev, a.size, a.duel)
    tries = {}
    for k, sharp in enumerate(sharps):                              # how sharply should it choose?  against its rivals choosing normally
        tries[sharp] = np.mean([y[0] + y[1] / 2 for y in x[k * len(rivals):(k + 1) * len(rivals)]])
        print(f"  {names[b]} choosing x{sharp:g}: {100 * tries[sharp]:.0f}%", flush=True)
    save(folder / f"{a.name}_best.pt", net=nets[b][2], kw=kw, turns=s["turns"], sharp=max(tries, key=tries.get))
    print(f"{names[b]} -> {folder / (a.name + '_best.pt')}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="do", required=True)
    t, k, b = (sub.add_parser(x) for x in ("train", "pick", "bank"))
    for q in (t, k):
        for n, v in dict(name="strong", size="small", dir=str(HERE / "games" / "ppo"), fixed="better2,own,strong0").items():
            q.add_argument("--" + n, default=v)
        q.add_argument("--duel", type=int, default=0, help="games per comparison (0: 128 on the small map, 32 on fmp)")
        q.add_argument("--sharp", type=float, default=1.0, help="how sharply opponents choose (both sides at 3 freeze: 94%% draws)")
    for n, v in dict(hours=1.0, width=64, blocks=6, games=0, batch=0, steps=0, epochs=2, lr=5e-5, clip=0.2, kl=0.03, ent=0.001, old=0.35, every=10, keep=25,
                     teacher="strong0", teach_minutes=5.0, test_minutes=20.0, save_minutes=5.0).items():
        t.add_argument("--" + n.replace("_", "-"), type=type(v), default=v)
    k.add_argument("--last", type=int, default=4)
    b.add_argument("--size", default="small")
    a = ap.parse_args()
    if a.do != "bank" and not a.duel:
        a.duel = 128 if a.size == "small" else 32
    make_bank(a.size) if a.do == "bank" else train(a) if a.do == "train" else pick(a)


if __name__ == "__main__":
    main()
