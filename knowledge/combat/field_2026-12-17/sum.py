import json, sys
from collections import defaultdict
rows=[json.loads(l) for fn in sys.argv[1:] for l in open(fn)]
g=defaultdict(list)
for r in rows:
    if r.get("field"): g[r["field"]["pol"]].append(r["field"])
print(f"{'pair':22} {'n':>2} {'a-b':>6} {'aW':>3} | {'a army':>6} {'a bank':>6} {'a rec':>5} {'a res':>5} {'a rz':>4} {'a rzL':>5} | {'b army':>6} {'b bank':>6} {'b rec':>5} {'b res':>5} {'b rz':>4} {'b rzL':>5} | {'wrk':>5} {'hp0':>4}")
for k, fs in sorted(g.items()):
    n=len(fs); m=lambda s,key: sum(f[s][key] for f in fs)/n
    d=sum(f["a"]["score"]-f["b"]["score"] for f in fs)/n; w=sum(f["a"]["score"]>f["b"]["score"] for f in fs)
    hp=[f[s]["rez_hp0"] for f in fs for s in "ab" if f[s]["rez_hp0"]>=0]
    print(f"{k:22} {n:>2} {d:>6.0f} {w:>3} | {m('a','army'):>6.0f} {m('a','bank'):>6.0f} {m('a','reclaimed'):>5.0f} {m('a','rezzed'):>5.0f} {m('a','rez_built'):>4.1f} {m('a','rez_lost'):>5.1f} | "
          f"{m('b','army'):>6.0f} {m('b','bank'):>6.0f} {m('b','reclaimed'):>5.0f} {m('b','rezzed'):>5.0f} {m('b','rez_built'):>4.1f} {m('b','rez_lost'):>5.1f} | {sum(f['wreck_left'] for f in fs)/n:>5.0f} {(sum(hp)/len(hp) if hp else -1):>4.2f}")
