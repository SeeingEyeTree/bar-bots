"""Table of `combat_arena.py run --set skirm` rows: python combat_arena/skirm_report.py <results.jsonl> [text the row must hold]"""
import json, sys
from collections import defaultdict
g = defaultdict(list)
for l in open(sys.argv[1], encoding="utf-8"):
    r = json.loads(l)
    if r.get("skirm") and (len(sys.argv) < 3 or sys.argv[2] in l):
        g[(r["skirm"]["us"], r["skirm"]["foe"], r["variant"])].append(r)
print(f"{'ours':<22}{'foe':<14}{'control':<52}{'n':>3} {'win%':>4} {'foe killed%':>11} {'we lost%':>8} {'metal +/-':>9} {'health +/-':>10} {'se':>3} {'secs':>5} {'x scout':>7} {'x lead':>6} {'lag':>4} {'orders':>6}")
M = {"corbw": 77, "cormist": 150, "corfav": 30, "corgator": 136, "corak": 55, "armflash": 123, "armpw": 67, "corlevlr": 257}
def lost(s): return sum(M.get(k, 100) * (n - s["alive"].get(k, 0)) for k, n in s["units"].items())
def hurt(s): return sum(M.get(k, 100) * (n - s["hp"].get(k, 0)) for k, n in s["units"].items())      # metal x health lost
def se(v): m = sum(v) / len(v); return (sum((x - m) ** 2 for x in v) / max(1, len(v) - 1) / len(v)) ** 0.5
def tot(s): return sum(M.get(k, 100) * n for k, n in s["units"].items())
for k, rs in sorted(g.items(), key=lambda kv: (kv[0][0], kv[0][1], -sum(hurt(r["b"]) - hurt(r["a"]) for r in kv[1]) / len(kv[1]))):
    n = len(rs); a = lambda fn: sum(fn(r) for r in rs) / n
    print(f"{k[0]:<22}{k[1]:<14}{k[2].replace(chr(34),'').replace('.0','')[:51]:<52}{n:>3} {100*a(lambda r: r['reason']=='b_dead'):>4.0f} {100*a(lambda r: lost(r['b'])/tot(r['b'])):>11.0f} {100*a(lambda r: lost(r['a'])/tot(r['a'])):>8.0f} "
          f"{a(lambda r: lost(r['b'])-lost(r['a'])):>+9.0f} {a(lambda r: hurt(r['b'])-hurt(r['a'])):>+10.0f} {se([hurt(r['b'])-hurt(r['a']) for r in rs]):>3.0f} {a(lambda r: r['secs']):>5.1f} {a(lambda r: r['skirm']['mult_s']):>7.2f} {a(lambda r: r['skirm']['mult_l']):>6.2f} {a(lambda r: r['skirm']['lag']):>4.0f} {a(lambda r: r['skirm']['orders']):>6.0f}")
