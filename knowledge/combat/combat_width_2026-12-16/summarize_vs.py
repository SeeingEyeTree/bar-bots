import json, sys
from collections import defaultdict
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows:
        g[(r["variant"], r.get("vs_ctl", "fight"))].append(r)
    print(fn, "  vs", rows[0].get("vs_ctl"))
    print(f"  {'variant':58} win keepA keepB  actA actB  inrA inrB  hits/shot TAKEN a b  eff/shot TAKEN a b  overkill-on-a   secs")
    for k, rs in sorted(g.items()):
        av = lambda f: sum(f(r) for r in rs) / len(rs)
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        tot = lambda s, f: sum(r[s].get(f, 0) for r in rs)
        hs = lambda s: tot(s, "hits_taken") / max(1, tot(s, "shots_taken"))
        es = lambda s: tot(s, "eff_taken") / max(1, tot(s, "shots_taken"))
        inr = lambda s: tot(s, "fire_n") / max(1, tot(s, "fire_all"))
        print(f"  {k[0].replace('spread_line','sl')[:58]:58} {win:>3} {av(lambda r: r['a']['cost1']/r['a']['cost0']):5.2f} {av(lambda r: r['b']['cost1']/r['b']['cost0']):5.2f} "
              f"{av(lambda r: r['a'].get('active',0)):5.2f} {av(lambda r: r['b'].get('active',0)):4.2f}  {inr('a'):4.2f} {inr('b'):4.2f}  "
              f"{hs('a'):5.2f} {hs('b'):5.2f}   {es('a'):5.0f} {es('b'):5.0f}  {1-tot('a','eff_taken')/max(1,tot('a','raw_taken')):4.2f} {av(lambda r: r['secs']):5.0f}")
