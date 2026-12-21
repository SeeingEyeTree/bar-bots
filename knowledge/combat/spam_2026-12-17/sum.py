import json, sys
from collections import defaultdict
SPAM = {"corak", "corfav", "armflea"}
for fn in sys.argv[1:]:
    rows = [json.loads(l) for l in open(fn, encoding="utf-8")]
    g = defaultdict(list)
    for r in rows: g[(list(r["b"]["units"])[0], r.get("mix", "none"), r["variant"])].append(r)
    print(fn)
    print(f"  {'enemy':9} {'mix':12} {'variant':42} n win keepA keepB | main kept  spam lost / killed-ish | secs")
    for k, rs in sorted(g.items()):
        win = sum(1 for r in rs if r["a"]["cost1"] > r["b"]["cost1"])
        keepA = sum(r["a"]["cost1"] / r["a"]["cost0"] for r in rs) / len(rs)
        keepB = sum(r["b"]["cost1"] / r["b"]["cost0"] for r in rs) / len(rs)
        mk = []
        sl = []
        for r in rs:
            u, a = r["a"]["units"], r["a"].get("alive", {})
            main = [n for n in u if n not in SPAM]
            if main: mk.append(sum(a.get(n, 0) for n in main) / max(1, sum(u[n] for n in main)))
            sp = [n for n in u if n in SPAM]
            if sp: sl.append(1 - sum(a.get(n, 0) for n in sp) / max(1, sum(u[n] for n in sp)))
        mtxt = f"{sum(mk)/len(mk):.2f}" if mk else "  - "
        stxt = f"{sum(sl)/len(sl):.2f}" if sl else "  - "
        import re as _re
        cf = dict(_re.findall(r'"(\w+)": ([\d.]+)', k[2]))
        lab = "base" if "spam" not in cf else f"pat{int(float(cf.get('pat',0)))} gaps{cf.get('gaps','0.3')} int{cf.get('interval','2')}"
        print(f"  {k[0]:9} {k[1]:12} {lab:42} {len(rs)} {win:>3} {keepA:5.2f} {keepB:5.2f} |   {mtxt}      {stxt}              | {sum(r['secs'] for r in rs)/len(rs):4.0f}")
