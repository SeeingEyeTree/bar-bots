import json, sys
from collections import defaultdict
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows: g[(list(r["b"]["units"])[0], r["variant"])].append(r)
    print(fn, " vs", rows[0].get("vs_ctl"))
    print(f"  {'enemy / variant (side a)':63} n win keepA keepB  actA actB inrA inrB | rows      | regrp push kite")
    for k, rs in sorted(g.items()):
        av = lambda f: sum(f(r) for r in rs) / len(rs)
        tot = lambda s, f: sum(r[s].get(f) or 0 for r in rs)
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        rowagg = defaultdict(lambda: [0, 0])
        for r in rs:
            for rk, rw in (r["a"].get("fire_rows") or {}).items():
                rowagg[int(rk)][0] += rw["all"]; rowagg[int(rk)][1] += rw["hit"]
        rtxt = " ".join(f"{a[1]/max(1,a[0]):.2f}" for rk, a in sorted(rowagg.items()))
        dy = [r["a"].get("dyn") for r in rs if r["a"].get("dyn")]
        dtxt = ""
        if dy:
            T = sum(d["ticks"] for d in dy)
            dtxt = f"{sum(d['regroups'] for d in dy)/len(dy):5.1f} {sum(d['push'] for d in dy)/max(1,T):4.2f} {sum(d['kite'] for d in dy)/max(1,T):4.2f}"
            if any('dives' in d for d in dy):
                dtxt += f" | dives {sum(d.get('dives',0) for d in dy)/len(dy):.1f} dive% {sum(d.get('dive_ticks',0) for d in dy)/max(1,T):.2f} retreat-ahead {sum(d.get('retreat_ahead',0) for d in dy)/len(dy):.1f}"
        gp = [r["a"]["dyn"].get("gap") for r in rs if r["a"].get("dyn") and r["a"]["dyn"].get("gap")]
        gtxt = f" gap {sum(gp)/len(gp):.0f}" if gp else ""
        print(f"  vs {k[0]:9} {(k[1].replace('spread_line','sl').replace('dyn_concave','DYN')+gtxt)[:50]:50} {len(rs)} {win:>3} {av(lambda r: r['a']['cost1']/r['a']['cost0']):5.2f} {av(lambda r: r['b']['cost1']/r['b']['cost0']):5.2f} "
              f"{av(lambda r: r['a'].get('active',0)):5.2f} {av(lambda r: r['b'].get('active',0)):4.2f} {tot('a','fire_n')/max(1,tot('a','fire_all')):4.2f} {tot('b','fire_n')/max(1,tot('b','fire_all')):4.2f} | {rtxt:9} | {dtxt}")
