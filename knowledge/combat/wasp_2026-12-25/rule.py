"""The Wasp rule: need = A * (sum of weights) ^ B, weights in Furies.  Win share by Wasps sent / need: python rule.py sweep fine | new"""
import json, os, sys, collections
D = os.path.dirname(os.path.abspath(__file__))
A, B = 2.6, 1.4
W = dict(corsent=1, armyork=1, coraak=.65, armaak=.55, corflak=1.4, corerad=1.6, cormadsam=.5, cormist=.15, corcrash=.15, armsam=.15, corrl=.1, corban=.25)
def need(foe): return A * sum(W[u] * int(k) for u, k in (p.split(":") for p in foe.split("+"))) ** B
if __name__ == "__main__":
    b = collections.OrderedDict((k, []) for k in (.5, .75, 1, 1.25, 1.5, 2, 3, 99)); by = collections.defaultdict(list)
    for f in sys.argv[1:]:
        for l in open(os.path.join(D, f + ".jsonl")):
            s = json.loads(l).get("stun")
            if not s or s["ns"]: continue
            r = s["n"] / need(s["foe"]); k = next(k for k in b if r < k); b[k].append(s); by[s["foe"]].append((s["n"], s["won"]))
    lo = 0
    for k, v in b.items():
        if v: print(f"sent / need {lo:4}-{k:<4} fights {len(v):4}  won {100*sum(s['won'] for s in v)/len(v):3.0f}%  Wasps lost {100*sum(s['n']-s['left'] for s in v)/sum(s['n'] for s in v):3.0f}%")
        lo = k
    if "new" in sys.argv:
        for foe, v in sorted(by.items()):
            g = collections.defaultdict(list); [g[n].append(w) for n, w in v]
            print(f"{foe:36} need {need(foe):5.1f}   " + "  ".join(f"{n}:{100*sum(x)//len(x)}%" for n, x in sorted(g.items())))
