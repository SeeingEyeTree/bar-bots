"""ecosim/opening.py -- what an opening built, when, where and what for (reads eco_sim run.json files).

    python ecosim/opening.py ecosim/runs/x/run.json [more run.json ...] [--until 270] [--list] [--uled FILE]

Per run: a row per 20 s (income, bank, stalls, metal finished by category) and, with --list, every unit: born, finished, build seconds,
position relative to the starter lab, and how many nanos (finished by then) had it in reach (R 400).  --uled: an ECOSIM_UNIT_LEDGER file:
what each early nano built, in BP-seconds per minute.  Several runs: a table of income / invested eco at each step (medians of seeds are
the reader's job: pass the seeds side by side).
"""
import argparse, json
ap = argparse.ArgumentParser(); ap.add_argument("runs", nargs="+"); ap.add_argument("--until", type=int, default=270)
ap.add_argument("--list", action="store_true"); ap.add_argument("--uled"); a = ap.parse_args()
ck = lambda f: "%d:%02d" % (f // 1800, f / 30 % 60)
CATS = ("mex", "wind", "nano", "con", "lab", "army", "storage", "other")
def cat(e): return e["cat"] if e["cat"] in CATS else "other"
for p in a.runs:
    r = json.load(open(p)); T = {t["frame"]: t for t in r["timeline"]}; EV = [e for e in r["events"] if e["kind"] == "finished" and e["team"] == r.get("my_team", 0)]
    print("==", p)
    print("  time   inc  bank |  e-inc e-bank | stallM stallE | metal finished so far:", " ".join("%7s" % c for c in CATS))
    for f in sorted(T):
        if f > a.until * 30 or f % 600: continue
        t, prev = T[f], T.get(f - 300, T[f]); s = {c: 0 for c in CATS}
        for e in EV:
            if e["frame"] <= f: s[cat(e)] += e["m"]
        print("  %4s %5.1f %5.0f | %6.0f %6.0f | %5.1f  %5.1f  |                       " % (ck(f), t["mi"], t["m"], t["ei"], t["e"], t["stallM"], t["stallE"]), " ".join("%7.0f" % s[c] for c in CATS))
    if a.list:
        lab = next((e for e in EV if e["cat"] == "lab"), None); nanos = []
        for e in sorted(EV, key=lambda e: e["frame"]):
            if e["frame"] > a.until * 30: break
            near = sum((n["x"] - e["x"]) ** 2 + (n["z"] - e["z"]) ** 2 <= 400 ** 2 for n in nanos)
            print("  %5s-%5s %4.0fs %-10s (%5.0f,%5.0f) by %-9s nanos in reach %d  id %s" % (ck(e["born"]), ck(e["frame"]), (e["frame"] - e["born"]) / 30, e["name"], e["x"] - lab["x"] if lab else 0, e["z"] - lab["z"] if lab else 0, e["by"], near, e["id"]))
            if e["cat"] == "nano": nanos.append(e)
if a.uled:
    for l in open(a.uled): print("  ", l.strip())
