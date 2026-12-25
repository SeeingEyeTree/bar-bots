"""Tables of the Wasp fights (question #271): python report.py control | sweep | <file.jsonl> ..."""
import collections, json, os, sys
D = os.path.dirname(os.path.abspath(__file__))
def rows(f):
    p = f if os.path.exists(f) else os.path.join(D, f + ".jsonl")
    return [r for r in map(json.loads, open(p)) if r.get("stun")]
def cell(v):
    n = len(v)
    return f"{100*sum(s['won'] for s in v)/n:3.0f}% -{sum(s['n']-s['left'] for s in v)/n:4.1f}"
def table(rs, row, col):
    g = collections.defaultdict(list)
    for r in rs: g[row(r), col(r)].append(r["stun"])
    cs, ks = sorted({c for _, c in g}), sorted({k for k, _ in g}, key=str)
    print(f"{'won% -lost':44}" + "".join(f"{str(c):>12}" for c in cs) + f"   fights {len(rs)}")
    for k in ks: print(f"{str(k):44}" + "".join(f"{cell(g[k, c]):>12}" if g.get((k, c)) else f"{'':>12}" for c in cs))
if __name__ == "__main__":
    for f in sys.argv[1:]:
        rs = rows(f); print("==", f)
        table(rs, lambda r: (r["stun"]["foe"] + (f" (+{r['stun']['ns']} corbw)" if r["stun"]["ns"] else "") + (" " + r["variant"].replace("focus", "") if len({x["variant"] for x in rs}) > 1 else "")), lambda r: r["stun"]["n"])
