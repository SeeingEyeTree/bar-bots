import json, sys
from collections import defaultdict
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows: g[r["variant"]].append(r)
    print(fn)
    print(f"  {'variant (side a)':52} win keepA keepB | A TAKES: hits/shell splash% landed/enemy-fire overkill% | B TAKES: hits/shell splash% landed/fire")
    for k, rs in sorted(g.items()):
        av = lambda f: sum(f(r) for r in rs) / len(rs)
        tot = lambda s, f: sum(r[s].get(f) or 0 for r in rs)
        o = lambda s: "b" if s == "a" else "a"
        hps = lambda s: tot(s, "hits_taken") / max(1, tot(s, "full_taken"))
        spl = lambda s: 100 * tot(s, "splash_dmg_taken") / max(1, tot(s, "raw_taken"))
        acc = lambda s: tot(s, "full_taken") / max(1, tot(o(s), "fire_hit"))
        ovk = lambda s: 100 * (1 - tot(s, "eff_taken") / max(1, tot(s, "raw_taken")))
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        print(f"  {k.replace('spread_line','sl')[:52]:52} {win:>3} {av(lambda r: r['a']['cost1']/r['a']['cost0']):5.2f} {av(lambda r: r['b']['cost1']/r['b']['cost0']):5.2f} |"
              f"   {hps('a'):5.2f}  {spl('a'):5.1f}   {acc('a'):6.3f}   {ovk('a'):5.1f}   |   {hps('b'):5.2f}  {spl('b'):5.1f}   {acc('b'):6.3f}")
