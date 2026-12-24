"""Break a replay's small fights down from combat_arena/micro_trace.lua rows (python replay_logs.py <demo> --out D --extra combat_arena/micro_trace.lua --log-teams "").

    python micro_review.py <D>/infolog.txt --from 9316 --to 10419 [--me 0] [--step 15]
Per step: every unit of ours -> distance / bearing to the enemy nearest our lead, health, and who is in whose range; then orders a unit a second, the
damage multiplier our hits got (flanking x range falloff) and the time each side spent in the other's range."""
import argparse, collections, math, re
ap = argparse.ArgumentParser(); ap.add_argument("log"); ap.add_argument("--from", dest="a", type=int, default=0); ap.add_argument("--to", dest="b", type=int, default=10**9)
ap.add_argument("--me", default="0"); ap.add_argument("--step", type=int, default=30); ap.add_argument("--quiet", action="store_true"); A = ap.parse_args()
RNG = {"corfav": 180, "corgator": 230, "corak": 215, "armpw": 180, "armflash": 180, "armfav": 180}
TICK = {"corfav": 5.833, "corgator": 25.0}
P, C, H, D, name, team = collections.defaultdict(dict), [], [], [], {}, {}
for l in open(A.log, encoding="utf-8", errors="replace"):
    m = re.search(r"\[MT\] (\w) (.*)", l)
    if not m: continue
    q = m[2].split(); f = int(q[0])
    if m[1] in "PND": name[q[1]], team[q[1]] = q[2], q[3]
    if not A.a <= f <= A.b: continue
    if m[1] == "P": P[f][q[1]] = (float(q[4]), float(q[5]), float(q[6]))
    elif m[1] == "C": C.append((f, q[1], int(q[2]), [float(x) for x in q[3:6]]))
    elif m[1] == "H": H.append((f, q[1], float(q[2])))
    elif m[1] == "D": D.append((f, q[1]))
fight = {"corfav", "corgator", "corak", "armpw", "armflash", "armfav"}
inr = collections.Counter(); steps = 0; dist = collections.defaultdict(list); spread = []
for f in sorted(P):
    U = P[f]; mine = [u for u in U if team[u] == A.me and name[u] in fight]; foes = [u for u in U if team[u] != A.me and name[u] in fight]
    if not mine or not foes: continue
    d = lambda u, e: math.hypot(U[u][0] - U[e][0], U[u][1] - U[e][1])
    near = min(min(d(u, e) for e in foes) for u in mine)
    if near < 400:
        steps += 1
        for u in mine:
            e = min(foes, key=lambda x: d(u, x)); dist[name[u]].append(d(u, e))
            if d(u, e) <= RNG[name[u]]: inr["our " + name[u] + " can fire"] += 1
            if any(d(u, x) <= RNG[name[x]] for x in foes): inr["our " + name[u] + " in their range"] += 1
            inr["n " + name[u]] += 1
        for e in foes:
            bs = sorted(math.atan2(U[u][1] - U[e][1], U[u][0] - U[e][0]) for u in mine if d(u, e) <= RNG[name[u]] + 20)
            if len(bs) > 1:
                gap = max((bs[(i + 1) % len(bs)] - bs[i]) % (2 * math.pi) for i in range(len(bs))); spread.append(360 - math.degrees(gap))
    if not A.quiet and f % A.step == 0 and near < 700:
        e0 = min(foes, key=lambda e: min(d(u, e) for u in mine))
        s = " ".join(f"{name[u][3:6]}{u[-2:]}:{d(u,e0):.0f}@{math.degrees(math.atan2(U[u][1]-U[e0][1],U[u][0]-U[e0][0])):.0f}h{U[u][2]:.0f}" for u in sorted(mine, key=lambda u: name[u], reverse=True))
        print(f"{f} {'; '.join(name[e][3:]+e[-2:]+' h%.0f'%U[e][2] for e in foes)} | {s}")
print("steps in contact", steps, "| share of unit-time:", {k: round(v / inr['n ' + (k.split()[1])], 2) for k, v in inr.items() if not k.startswith("n ")})
print("median distance to the nearest enemy", {k: round(sorted(v)[len(v) // 2]) for k, v in dist.items()}, "| arc our firing units cover, median deg", round(sorted(spread)[len(spread) // 2]) if spread else None)
mc = [c for c in C if team.get(c[1]) == A.me and name.get(c[1]) in fight]; secs = max(1, (max((c[0] for c in mc), default=1) - min((c[0] for c in mc), default=0)) / 30)
fr = collections.Counter(c[0] // 6 for c in mc)
print("orders", len(mc), f"= {len(fr)/secs:.1f} separate commands/s;", "types", dict(collections.Counter(c[2] for c in mc)))
for n, t in TICK.items():
    lo, hi = (3, 12) if n == "corfav" else (14, 48)
    v = [h[2] / t for h in H if team.get(h[1]) != A.me and name.get(h[1]) in fight and lo <= h[2] < hi]
    if v: print(f"our {n} hits x{sum(v)/len(v):.2f} ({len(v)} ticks)")
print("deaths", [(f, name[u], team[u]) for f, u in D if name[u] in fight])
