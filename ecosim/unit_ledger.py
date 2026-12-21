"""ecosim/unit_ledger.py -- read an ECOSIM_UNIT_LEDGER file (ecosim/runner.lua): how busy the static builders (nanos) were.

    ECOSIM_UNIT_LEDGER=uled.txt python eco_sim.py run --bot candidates/CORE_v5_NEEDS --tag x --minutes 16 --no-vacuum
    python ecosim/unit_ledger.py uled.txt ecosim/runs/x/log.txt

Nanos on the line's nano row (from the "[LN] line laid out: anchor (x, z) rot r" row in the log; spot j at b = (136 + 48 j, -56),
line_crew.lua) are "line", every other static builder "other".  Per minute: count, BP-seconds available, the share spent building
(by target category) / reclaiming, and the share idle / waiting / stalled.  "busy-eq" = productive BP-seconds / (200 x 60): how many
fully-busy nanos the work would have needed.
"""
import collections
import re
import sys


def rot(x, z, r):
    return {1: (-z, x), 2: (-x, -z), 3: (z, -x)}.get(r, (x, z))


def line_spots(log_path):
    for line in open(log_path, encoding="utf-8", errors="replace"):
        m = re.search(r"\[LN\] line laid out: anchor \((-?\d+), (-?\d+)\) rot (\d)", line)
        if m:
            ax, az, r = int(m.group(1)), int(m.group(2)), int(m.group(3))
            out = []
            for j in range(64):
                x, z = rot(136 + 48 * j, -56, r)
                out.append((ax + x, az + z))
            return out
    return []


def load(path):
    units, mins = {}, collections.defaultdict(dict)
    for line in open(path):
        p = line.split()
        if p[0] == "U":
            units[int(p[1])] = dict(name=p[2], x=float(p[3]), z=float(p[4]), born=int(p[5]), last=int(p[6]), builder=int(p[7]))
        elif p[0] == "M":
            mins[int(p[1])][int(p[2])] = {k: float(v) for k, v in (kv.split("=") for kv in p[3:])}
    return units, mins


def spine_blocks(log_path):
    """Spine block centres from the "[SLOT] ... opened block #n at (x, z)" rows."""
    out = []
    for line in open(log_path, encoding="utf-8", errors="replace"):
        m = re.search(r"\[SLOT\].*opened block #\d+ at \((-?\d+), (-?\d+)\)", line)
        if m:
            out.append((int(m.group(1)), int(m.group(2))))
    return out


def main():
    uled, log = sys.argv[1], sys.argv[2]
    fields = any("[FLD] layout:" in line for line in open(log, encoding="utf-8", errors="replace"))
    spots = [] if fields else line_spots(log)
    blocks = spine_blocks(log)
    units, mins = load(uled)
    group = {}
    for uid, u in units.items():
        if u["name"] != "cornanotc":
            group[uid] = "other"
        elif fields:
            # FIELDS (fields.lua): a nano within 150 of a spine block centre is a block nano (+-72); the field squares start ~224 out
            near = any((u["x"] - bx) ** 2 + (u["z"] - bz) ** 2 <= 150 ** 2 for bx, bz in blocks)
            group[uid] = "spine" if near else "field"
        else:
            on_row = any(abs(u["x"] - sx) < 20 and abs(u["z"] - sz) < 20 for sx, sz in spots)
            group[uid] = "line" if on_row else "other"
    last_min = max((m for d in mins.values() for m in d), default=0)
    tot = collections.defaultdict(lambda: collections.defaultdict(float))
    for g in (("field", "spine", "other") if fields else ("line", "other")):
        print(f"\n== {g} nanos ==")
        print(f"{'min':>3} {'n':>4} {'BP-s':>8} {'busy%':>6} {'busy-eq':>7}  build by target / not building")
        for m in range(0, last_min + 1):
            acc, n = collections.defaultdict(float), 0
            for uid, d in mins.items():
                if group[uid] != g or m not in d:
                    continue
                n += 1
                for k, v in d[m].items():
                    acc[k] += v
            allbp = sum(acc.values())
            if not allbp:
                continue
            prod = sum(v for k, v in acc.items() if k.startswith("build:") or k == "reclaim")
            for k, v in acc.items():
                tot[g][k] += v
            parts = " ".join(f"{k.replace('build:', '')} {100 * v / allbp:.0f}%" for k, v in sorted(acc.items(), key=lambda kv: -kv[1]) if v / allbp >= 0.02)
            print(f"{m:>3} {n:>4} {allbp:>8.0f} {100 * prod / allbp:>5.0f}% {prod / (200 * 60):>7.1f}  {parts}")
        t = tot[g]
        allbp = sum(t.values()) or 1
        prod = sum(v for k, v in t.items() if k.startswith("build:") or k == "reclaim")
        print(f"all  BP-s {allbp:.0f}  busy {100 * prod / allbp:.0f}%  ->  " +
              " ".join(f"{k} {100 * v / allbp:.0f}%" for k, v in sorted(t.items(), key=lambda kv: -kv[1]) if v / allbp >= 0.01))


if __name__ == "__main__":
    main()
