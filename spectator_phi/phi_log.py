#!/usr/bin/env python3
"""Read the [PHI] rows the phi Spectator HUD writes to infolog.txt (one every 30 game-seconds) and print the phi
timeline of the replay that was watched: each allyteam's phi, its parts, and the leader's ratio.

    python spectator_phi/phi_log.py                       # BAR's infolog.txt
    python spectator_phi/phi_log.py path/to/infolog.txt --every 60
    python spectator_phi/phi_log.py infolog.txt --csv out.csv

infolog.txt is rewritten at every BAR start, so run this (or copy the file) after each replay.
"""
import argparse
import csv
import os
import re
from pathlib import Path

ROW = re.compile(r"\[PHI\] f=(\d+) v=(\d+) (.*?) teams=(\S*)")
ALLY = re.compile(r"a(\d+)=(-?[\d.]+) army=(-?[\d.]+) def=(-?[\d.]+) eco=(-?[\d.]+) sec=([\d.]+) risk=(-?[\d.]+) "
                  r"army_full=(-?[\d.]+)")


def default_log():
    return Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "Beyond-All-Reason" / "data" / "infolog.txt"


def read(path):
    rows, seen = [], set()
    for line in Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        m = ROW.search(line)
        if not m:
            continue
        f = int(m.group(1))
        if f in seen:      # a replay rewound / restarted: keep the first pass
            continue
        seen.add(f)
        allies = {}
        for a in ALLY.finditer(m.group(3)):
            allies[int(a.group(1))] = dict(zip(("phi", "army", "def", "eco", "sec", "risk", "army_full"),
                                              map(float, a.groups()[1:])))
        rows.append({"frame": f, "allies": allies})
    return sorted(rows, key=lambda r: r["frame"])


def k(v):
    return f"{v / 1000:6.1f}k"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("log", nargs="?", default=str(default_log()))
    ap.add_argument("--every", type=int, default=60, help="game-seconds between printed rows (multiple of 30)")
    ap.add_argument("--csv")
    a = ap.parse_args()
    rows = read(a.log)
    if not rows:
        print(f"no [PHI] rows in {a.log} (was the Spectator HUD on while the replay played?)")
        return
    ids = sorted({i for r in rows for i in r["allies"]})
    hdr = "  time " + "".join(f" | team {i}: phi    army   eco(x sec)  risk" for i in ids) + " | lead"
    print(hdr)
    step = max(1, a.every // 30)
    for n, r in enumerate(rows):
        if n % step and n != len(rows) - 1:
            continue
        t = r["frame"] // 30
        out = f"{t // 60:3d}:{t % 60:02d}"
        for i in ids:
            A = r["allies"].get(i)
            out += (f" | {k(A['phi'])} {k(A['army'])} {k(A['eco'])}x{A['sec']:.2f} {k(A['risk'])}" if A
                    else " | " + " " * 38)
        ph = sorted(((r["allies"][i]["phi"], i) for i in ids if i in r["allies"]), reverse=True)
        if len(ph) >= 2:
            ratio = ph[0][0] / ph[1][0] if ph[1][0] > 0 else float("inf")
            out += f" | team {ph[0][1]} x{ratio:.2f}"
        print(out)
    if a.csv:
        with open(a.csv, "w", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(["frame", "ally", "phi", "army", "def", "eco", "sec", "risk", "army_full"])
            for r in rows:
                for i, A in sorted(r["allies"].items()):
                    w.writerow([r["frame"], i] + [A[c] for c in ("phi", "army", "def", "eco", "sec", "risk", "army_full")])
        print(f"wrote {a.csv}")


if __name__ == "__main__":
    main()
