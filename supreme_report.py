"""Read a Supreme bot game's [SUP] rows (bar_framework/spots/report.lua): the eco timeline, the milestones, what bound the eco.

    python supreme_report.py                    # the newest single-client game in %TEMP% with [SUP] rows (bottest_*/solo/headless.log), team 0
    python supreme_report.py <headless.log | team log> [--team 0] [--rows] [--plans] [--fails]

Milestones: all_mex (every land mex spot on our side has a finished extractor), all_t2 (every one is T2), all_geo_t2.  Times are game
seconds (t) and seconds since the bots started (since: the team merge takes 10-18 s of game time first).
"""
import argparse
import os
import re
import sys
from collections import Counter
from pathlib import Path

TAG = re.compile(r"<T(\d)>")


def newest_log() -> Path:
    """The newest single-client game that ran a spots bot (other sessions run their own games on this PC: skip those)."""
    tmp = Path(os.environ.get("LOCALAPPDATA", "")) / "Temp"
    runs = sorted(tmp.glob("bottest_*/solo/headless.log"), key=lambda p: p.stat().st_mtime, reverse=True)
    for r in runs[:40]:
        try:
            with open(r, encoding="utf-8", errors="replace") as fh:
                if any("[SUP] init" in line for line in fh):
                    return r
        except OSError:
            continue
    sys.exit("no bottest_*/solo/headless.log with [SUP] rows in %TEMP%")


def kv(s: str) -> dict:
    return dict(re.findall(r"(\w+)=(\S+)", s))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("log", nargs="?")
    ap.add_argument("--team", type=int, default=0)
    ap.add_argument("--rows", action="store_true", help="print every [SUP] row (default: one a minute)")
    ap.add_argument("--plans", action="store_true", help="print the planner's summary rows")
    ap.add_argument("--fails", action="store_true", help="print every failed job")
    a = ap.parse_args()
    path = Path(a.log) if a.log else newest_log()
    lines = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if "[SUP]" not in line and "[LUAERR]" not in line and "Error" not in line:
            continue
        m = TAG.search(line)
        if m and int(m.group(1)) != a.team:
            continue
        lines.append(line)
    print(f"log: {path}  (team {a.team})")
    rows, miles, fails, plans, errs, other = [], [], [], [], [], []
    for line in lines:
        s = line[line.find("[SUP]") + 6:] if "[SUP]" in line else line
        if "[SUP]" not in line:
            if "LUAERR" in line or "error" in line.lower():
                errs.append(line.strip())
            continue
        if s.startswith("row "):
            rows.append(kv(s))
        elif s.startswith("milestone "):
            miles.append(s)
        elif s.startswith("job failed"):
            fails.append(s)
        elif s.startswith("plan "):
            plans.append(s)
        else:
            other.append(s)
    for s in other[:40]:
        print("  " + s[:220])
    if len(other) > 40:
        print(f"  ... {len(other) - 40} more")
    print("\nmilestones:")
    for s in miles:
        print("  " + s)
    if not miles:
        print("  (none)")
    print("\n   t  since  mex t1/t2/ours (built)   geo t1/t2   m inc/pull/bank      e inc/pull/bank         bp tot/idle  "
          "com con con2 nano trans rez labs jobs fly  bind")
    last_min = -1
    for r in rows:
        t = float(r.get("t", 0))
        if not a.rows and int(t // 60) == last_min and r is not rows[-1]:
            continue
        last_min = int(t // 60)
        m = r.get("m", "0/0/0").split("/")
        e = r.get("e", "0/0/0").split("/")
        bp = r.get("bp", "0/0").split("/")
        print(f"{t:5.0f} {float(r.get('since', 0)):5.0f}  {r.get('mex', ''):>9s} ({r.get('built', '')})  {r.get('geo', ''):>9s}  "
              f"{float(m[0]):6.0f}/{float(m[1]):6.0f}/{float(m[2]):6.0f}  {float(e[0]):7.0f}/{float(e[1]):7.0f}/{float(e[2]):7.0f}  "
              f"{float(bp[0]):6.0f}/{float(bp[1]):6.0f}  {r.get('com', ''):>3s} {r.get('con', ''):>3s} {r.get('con2', ''):>4s} "
              f"{r.get('nano', ''):>4s} {r.get('trans', ''):>5s} {r.get('rez', ''):>3s} {r.get('labs', ''):>4s} {r.get('jobs', ''):>4s} "
              f"{r.get('fly', ''):>5s}  {r.get('bind', '')}  {r.get('jobk', '')}")
    if rows:
        b = Counter(r.get("bind") for r in rows)
        print("\nbinding (share of rows): " + ", ".join(f"{k} {v / len(rows):.0%}" for k, v in b.most_common()))
    print(f"\nfailed jobs: {len(fails)}")
    why = Counter(re.sub(r" by \d+", "", f.split(": ", 1)[-1]) + " | " + " ".join(f.split()[2:4]) for f in fails)
    for k, v in why.most_common(12):
        print(f"  {v:4d}  {k}")
    if a.fails:
        for f in fails:
            print("  " + f)
    if a.plans:
        print("\nplans:")
        for p in plans:
            print("  " + p[:260])
    if errs:
        print(f"\nerrors ({len(errs)}):")
        for e in errs[:20]:
            print("  " + e[:240])


if __name__ == "__main__":
    main()
