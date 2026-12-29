"""Side-by-side curves of games (sim or real result.json): income, army value, value lost, eco lost at the minute marks.

    python gamesim/curves.py gamesim/runs/<tag>/s*/result.json gamesim/real/*.json
"""
import json, sys

MARKS = [5, 8, 10, 12, 15, 20]


def rows(d):
    out = {}
    for r in d.get("tracker_timeline", []):
        if r.get("kind") in ("eco", "army", "combat"):
            m = r["frame"] / 1800
            out.setdefault(r["team"], {}).setdefault(round(m, 2), {}).update({f"{r['kind']}.{k}": v for k, v in r.items()})
    return out


def at(series, m):
    best = None
    for t, v in series.items():
        if t <= m + 0.01 and (best is None or t > best):
            best = t
    return series.get(best, {})


def main(paths):
    for p in paths:
        d = json.load(open(p, encoding="utf-8"))
        rs = rows(d)
        pf = d.get("phi_final") or {}
        print(f"\n{p}\n  winner {d.get('winner')} ({d.get('winner_method')})  phi {pf.get('phi0', 0):,.0f} / {pf.get('phi1', 0):,.0f}"
              f"   {d.get('bot0_name')} v {d.get('bot1_name')}")
        print("   min | " + " | ".join(f"T{t} inc   army  lost  ecoL" for t in (0, 1)))
        for m in MARKS:
            cells = []
            for t in (0, 1):
                r = at(rs.get(t, {}), m)
                cells.append(f"{r.get('eco.metal_inc', 0):6.0f} {r.get('army.mv', 0) / 1000:5.1f}k {r.get('combat.lost_mv', 0) / 1000:5.1f}k"
                             f" {r.get('combat.lost_eco_mv', 0) / 1000:4.1f}k")
            print(f"  {m:4d} | " + " | ".join(cells))


if __name__ == "__main__":
    main(sys.argv[1:])
