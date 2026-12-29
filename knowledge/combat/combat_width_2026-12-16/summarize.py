import json, sys
from collections import defaultdict
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows:
        g[(r["variant"], sum(r["a"]["units"].values()))].append(r)
    print(fn)
    print(f"  {'variant':46} n win keepA keepB  actA actB dutyA dutyB ntgA blkA aimA  secs  rows(active / inrange share)")
    for k, rs in sorted(g.items()):
        av = lambda f: sum(f(r) for r in rs) / len(rs)
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        rowagg = defaultdict(lambda: [0, 0, 0])
        for r in rs:
            for rk, rw in (r["a"].get("fire_rows") or {}).items():
                a = rowagg[int(rk)]; a[0] += rw["all"]; a[1] += rw["inr"]; a[2] += rw["hit"]
        rtxt = " ".join(f"{rk}:{a[2]/max(1,a[0]):.2f}/{a[1]/max(1,a[0]):.2f}" for rk, a in sorted(rowagg.items()))
        sh = lambda s, f: av(lambda r: r[s][f] / max(1, r[s]["fire_n"]))
        print(f"  {k[0][:46]:46} {len(rs)} {win:>3} {av(lambda r: r['a']['cost1']/r['a']['cost0']):5.2f} {av(lambda r: r['b']['cost1']/r['b']['cost0']):5.2f} "
              f"{av(lambda r: r['a'].get('active',0)):5.2f} {av(lambda r: r['b'].get('active',0)):4.2f} {av(lambda r: r['a']['fire_duty']):5.2f} {av(lambda r: r['b']['fire_duty']):5.2f} "
              f"{sh('a','fire_notgt'):4.2f} {sh('a','fire_blocked'):4.2f} {sh('a','fire_aim'):4.2f} {av(lambda r: r['secs']):5.0f}  {rtxt}")
