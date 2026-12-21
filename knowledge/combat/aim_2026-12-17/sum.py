import json, sys
from collections import defaultdict
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows: g[r["variant"]].append(r)
    print(fn)
    print(f"  {'variant':52} n win keepA  duty  aim  notgt blk | moving  secs")
    for k, rs in sorted(g.items()):
        tot = lambda f: sum(r["a"].get(f) or 0 for r in rs)
        n = max(1, tot("fire_n"))
        keep = sum(r["a"]["cost1"] / r["a"]["cost0"] for r in rs) / len(rs)
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        print(f"  {k.replace('spread_line','sl').replace('dyn_concave','DYN')[:52]:52} {len(rs)} {win:>3} {keep:5.2f}  {tot('fire_hit')/n:.2f} {tot('fire_aim')/n:.2f}  {tot('fire_notgt')/n:.2f} {tot('fire_blocked')/n:.2f} | {tot('mv')/max(1,tot('fire_all')):.2f} {sum(r['secs'] for r in rs)/len(rs):5.0f}")
