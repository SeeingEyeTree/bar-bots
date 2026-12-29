"""duel_report.py -- read a DUEL_v2 game log ([DUEL] / [ARMY] rows, bar_framework/spots/duel_eco.lua + spots/army/duel_*.lua) against the
replay-study benchmarks (knowledge/bar_play/README.md; Comet Catcher's top players from knowledge/bots/duel_2026-12-15.md) and DUEL_v1's g4.

    python duel_report.py <log>            any log with the rows (a harness team log, an eco_sim run's log.txt)
    python duel_report.py <log> --team 0   single-client logs: keep only <T0> lines
"""
import argparse
import re
import sys

MINUTES = [3, 5, 7, 8, 10, 12, 15, 20]
# minute -> (mexes, income m/s, cons): Comet Catcher top players (10 rated replays) where known, else the 41-game tournament medians
BENCH = {3: ("7", "~10", "3-4"), 5: ("10-15", "20-48", "4-5"), 7: ("16-21", "27-50", "4-8"), 8: ("~20", "~45", "~8"),
         10: ("17-27", "39-88", "5-8"), 12: ("~25", "~60", "~10"), 15: ("~25", "~70", "10-14"), 20: ("~24", "~100", "")}
DUEL_V1_G4 = {8: 55, 10: 61, 12: 71, 14: 80, 20: 110}

ROW = re.compile(r"\[DUEL\] row (\d+):(\d+) (.*?)(?: \| (.*))?$")
LEDGER = re.compile(r"\[ARMY\] ledger (\d+):(\d+) kills (.*?) \| lost (.*)$")
MICRO = re.compile(r"\[ARMY\] micro (\d+):(\d+) orders (\d+) back (\d+) side (\d+) fwd (\d+)")
FLEE = re.compile(r"\[DUEL\] flee (\d+):(\d+) (\w+)")


def kv(s):
    """'mex 3 past03 0 m 14 +8.9 ...' -> dict (a '+x' after a value is stored under '<key>_inc')."""
    out, toks, i = {}, s.split(), 0
    while i < len(toks) - 1:
        k, v = toks[i], toks[i + 1]
        try:
            out[k] = float(v.rstrip("s"))
        except ValueError:
            i += 1
            continue
        i += 2
        if i < len(toks) and toks[i].startswith("+"):
            try:
                out[k + "_inc"] = float(toks[i][1:])
            except ValueError:
                pass
            i += 1
    return out


def ledger_part(s):
    out = {}
    for m in re.finditer(r"(\w+)=([\d.]+)(?:/(\d+))?", s):
        out[m.group(1)] = (float(m.group(2)), int(m.group(3) or 0))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log")
    ap.add_argument("--team", type=int, default=None)
    a = ap.parse_args()
    rows, ledgers, micro, flees, groups = {}, {}, None, [], {}
    with open(a.log, encoding="utf-8", errors="replace") as f:
        for line in f:
            if a.team is not None and "<T" in line and f"<T{a.team}>" not in line:
                continue
            m = ROW.search(line)
            if m:
                mi = int(m.group(1))
                rows[mi] = kv(m.group(3))
                if m.group(4):
                    groups[mi] = m.group(4).strip()
                continue
            m = LEDGER.search(line)
            if m:
                ledgers[int(m.group(1))] = (ledger_part(m.group(3)), ledger_part(m.group(4)))
                continue
            m = MICRO.search(line)
            if m:
                micro = tuple(int(x) for x in m.groups()[2:])
                continue
            m = FLEE.search(line)
            if m:
                flees.append((int(m.group(1)), m.group(3)))
    if not rows:
        sys.exit("no [DUEL] rows in " + a.log)
    print(f"{'min':>4} {'mex':>4} {'(bench)':>8} {'>0.3':>4} {'inc':>6} {'(bench)':>8} {'v1g4':>5} {'cons':>4} {'(bench)':>7} {'lost':>4}"
          f" {'bank':>5} {'e/m':>5} {'bp/m':>5} {'labs':>4} {'nano':>4} {'llt':>4} {'army':>6} {'enemy':>6} {'ebnd':>5}")
    for mi in MINUTES:
        r = rows.get(mi)
        if not r:
            continue
        b = BENCH.get(mi, ("", "", ""))
        inc = r.get("m_inc", 0)
        print(f"{mi:>4} {r.get('mex', 0):>4.0f} {b[0]:>8} {r.get('past03', 0):>4.0f} {inc:>6.1f} {b[1]:>8} {DUEL_V1_G4.get(mi, ''):>5}"
              f" {r.get('cons', 0):>4.0f} {b[2]:>7} {r.get('lostcons', 0):>4.0f} {r.get('m', 0):>5.0f}"
              f" {r.get('e_inc', 0) / max(inc, 1):>5.1f} {r.get('bppm', 0):>5.0f} {r.get('labs', 0):>4.0f} {r.get('nanos', 0):>4.0f}"
              f" {r.get('llt', 0):>4.0f} {r.get('armyv', 0):>6.0f} {r.get('enemyv', 0):>6.0f} {r.get('ebound', 0):>5.0f}")
    print("\nbench: Comet Catcher top players (mex / cons at 5, 7, 10) and the tournament medians; v1g4 = DUEL_v1's best game vs BARb")
    if ledgers:
        print("\nledger (cumulative metal-eq; army = mobile armed, eco = energy + mex + bp + labs):")
        print(f"{'min':>4} {'kill army':>9} {'lost army':>9} {'trade':>6} {'kill eco':>8} {'lost eco':>8} {'lost cons':>9} {'kill com':>8}")
        for mi in sorted(ledgers):
            if mi not in MINUTES and mi % 5:
                continue
            k, l = ledgers[mi]
            ka, la = k.get("army", (0, 0))[0], l.get("army", (0, 0))[0]
            print(f"{mi:>4} {ka:>9.0f} {la:>9.0f} {ka / max(la, 1):>6.2f} {k.get('eco', (0, 0))[0]:>8.0f} {l.get('eco', (0, 0))[0]:>8.0f}"
                  f" {l.get('bp', (0, 0))[1]:>9} {k.get('com', (0, 0))[1]:>8}")
        print("  (study: winners trade 1.27 metal killed per lost at 2-6 min; losers 0.79.  Lost cons counts every builder (bp class).)")
    if micro:
        o, bk, sd, fw = micro
        n = max(1, bk + sd + fw)
        print(f"\nmicro orders {o}: back {bk / n:.0%} side {sd / n:.0%} fwd {fw / n:.0%}   (top 1v1 players in contact: 53% / 32% / 11%)")
    if flees:
        print(f"builder flees: {len(flees)} ({sum(1 for _, c in flees if c == 'commander')} by the commander)")
    if groups:
        last = max(groups)
        print(f"\ngroups at {last}:00 -- {groups[last]}")


if __name__ == "__main__":
    main()
