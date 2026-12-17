import json, sys
from collections import defaultdict
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows: g[r["variant"]].append(r)
    print(fn)
    print(f"  {'variant (side a)':60} win keepA  actA ntgA | rows active        | moving rev/mv ord/u/min | landed/enemy-fire  secs")
    for k, rs in sorted(g.items()):
        av = lambda f: sum(f(r) for r in rs) / len(rs)
        tot = lambda s, f: sum(r[s].get(f) or 0 for r in rs)
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        rowagg = defaultdict(lambda: [0, 0])
        for r in rs:
            for rk, rw in (r["a"].get("fire_rows") or {}).items():
                rowagg[int(rk)][0] += rw["all"]; rowagg[int(rk)][1] += rw["hit"]
        rtxt = " ".join(f"{a[1]/max(1,a[0]):.2f}" for rk, a in sorted(rowagg.items()))
        mv = tot("a", "mv") / max(1, tot("a", "fire_all"))
        rev = tot("a", "rev") / max(1, tot("a", "mv"))
        unit_min = tot("a", "fire_all") * 0.5 / 60          # samples are every 0.5 s per alive unit
        opm = tot("a", "line_orders") / max(1e-9, unit_min)
        land = tot("a", "full_taken") / max(1, tot("b", "fire_hit"))
        ntg = tot("a", "fire_notgt") / max(1, tot("a", "fire_n"))
        print(f"  {k.replace('spread_line','sl')[:60]:60} {win:>3} {av(lambda r: r['a']['cost1']/r['a']['cost0']):5.2f} {av(lambda r: r['a'].get('active',0)):5.2f} {ntg:4.2f} | {rtxt:18} | {mv:5.2f} {rev:5.2f} {opm:6.1f}  | {land:6.3f}  {av(lambda r: r['secs']):5.0f}")
