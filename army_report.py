"""Read a spots army game's [ARMY] rows (bar_framework/spots/army/): milestones vs the user's replay, kills / losses per kind, the strikes
(the strike model's prediction against what the squad took), bails, the commander drop.

    python army_report.py                      # the newest single-client game with [SUP] rows (supreme_report.newest_log), team 0
    python army_report.py <headless.log> [--team 0] [--rows] [--strikes]

The reference (the user's game, replay 2026-12-11_19-36 Supreme Isthmus, read with a playback widget): 16th Banshee 2:28, T2 air plant 2:58,
Abductor 4:09, first drop 4:52, all 8 enemy commanders dead by 8:42; Banshees 35 kills / 18 lost, Ticks 16 / 55, metal income 163 at 6:00.
K fit: the strike rows' taken / predicted damage (a K of 1 = the model is right on average; >1 = it is optimistic).
"""
import argparse
import re
from pathlib import Path

from supreme_report import newest_log, TAG

REPLAY = {"banshee1": "0:19", "banshee16": "2:28", "airlab2": "2:58", "abductor": "4:09", "drop1": "4:52", "fwdlab1": "4:34",
          "enemycom_1": "5:01", "enemycom_8": "8:42"}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("log", nargs="?")
    ap.add_argument("--team", type=int, default=0)
    ap.add_argument("--rows", action="store_true", help="every [ARMY] row (default: one a minute)")
    ap.add_argument("--strikes", action="store_true", help="every strike and strike_end row")
    a = ap.parse_args()
    path = Path(a.log) if a.log else newest_log()
    print(f"log: {path}  (team {a.team})")
    miles, rows, strikes, ends, bails, drops, errs, model, other, ledgers = [], [], {}, {}, [], [], [], None, [], []
    ekills = []   # [ARMY] ekill <clock> <name> by <kind>
    basehits, dodges = [], []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        m = TAG.search(line)
        if m and int(m.group(1)) != a.team:
            continue
        if "LUAERR" in line:
            errs.append(line.strip())
            continue
        if "[ARMY]" not in line:
            continue
        s = line[line.find("[ARMY]") + 7:].strip()
        if s.startswith("milestone"):
            miles.append(s.split()[1:])
        elif s.startswith("row"):
            rows.append(s)
        elif s.startswith("model"):
            model = s
        elif s.startswith("strike_end"):
            p = s.split()
            ends[p[1]] = s
        elif s.startswith("strike ") and " next:" not in s:
            strikes[s.split()[1]] = s
        elif s.startswith("bail"):
            bails.append(s)
        elif s.startswith("lost "):
            other.append(s)
        elif s.startswith("ledger"):
            ledgers.append(s)
        elif s.startswith("basehit"):
            basehits.append(s.split())
        elif s.startswith("dodge") or s.startswith("dgun_seen"):
            dodges.append(s)
        elif s.startswith("ekill"):
            ekills.append(s.split())
        elif s.startswith("drop"):
            drops.append(s)
        else:
            other.append(s)
    if model:
        print("\n== model (hp speed air dps/range ground dps/range class)")
        for part in model[6:].split(" | "):
            print("  " + part)
    print("\n== milestones (replay)")
    for mm in miles:
        name, t = mm[0], mm[1]
        print(f"  {name:22s} {t:>6s}   {('(' + REPLAY[name] + ')') if name in REPLAY else '':8s} {' '.join(mm[2:])}")
    print("\n== rows")
    last = None
    for r in rows:
        t = r.split()[1]
        mn = t.split(":")[0]
        if a.rows or mn != last:
            print("  " + r[4:])
            last = mn
    if rows and not a.rows:
        print("  " + rows[-1][4:])
    # strikes: predicted vs taken
    pred_sum = taken_sum = 0.0
    n = 0
    by_kind = {}
    for sid, s in strikes.items():
        e = ends.get(sid)
        pm = re.search(r"pred_dmg (\S+) pred_loss (\S+) value (\S+)", s)
        kind = s.split()[2]
        if e and pm:
            tm = re.search(r"taken (\S+) lost (\d+) killV (\S+) kills (\d+) why (\S+)", e)
            if tm:
                pd, taken = float(pm.group(1)), float(tm.group(1))
                pred_sum += pd
                taken_sum += taken
                n += 1
                k = by_kind.setdefault(kind, [0, 0.0, 0.0, 0, 0.0, 0, 0])
                k[0] += 1; k[1] += pd; k[2] += taken; k[3] += int(tm.group(2)); k[4] += float(tm.group(3)); k[5] += int(tm.group(4))
                if tm.group(5) == "abort":
                    k[6] += 1
        if a.strikes:
            print("  " + s)
            if e:
                print("    " + e)
    print(f"\n== strikes: {len(strikes)} launched, {n} ended")
    for kind, k in by_kind.items():
        print(f"  {kind:9s} {k[0]:3d} strikes  predicted dmg {k[1]:7.0f}  taken {k[2]:7.0f}  lost {k[3]:3d}  kills {k[5]:3d} worth {k[4]:7.0f}  aborted {k[6]}")
    if pred_sum > 0:
        print(f"  K fit (taken / predicted, all strikes): {taken_sum / pred_sum:.2f}")
    print(f"\n== bails: {len(bails)}")
    for b in bails[:12]:
        print("  " + b)
    print(f"\n== drop ({len(drops)} rows)")
    for d in drops:
        print("  " + d)
    from collections import Counter
    lost = Counter()
    for o in other:
        if o.startswith("lost "):
            p = o.split()
            lost[(p[1], p[6])] += 1
    print("\n== our losses by killer (kind, killer: n)")
    for (k, by), c in sorted(lost.items(), key=lambda kv: -kv[1])[:20]:
        print(f"  {k:9s} {by:12s} {c}")
    labs = [o for o in other if o.startswith("killed lab") or o.startswith("seen")]
    print(f"\n== labs killed / seen ({len(labs)})")
    for o in labs[:30]:
        print("  " + o)
    print("\n== ledger (cumulative, metal + E/60): TOTAL killed without commanders | enemy eco killed (energy + mex + cons/nanos + labs) | army killed | commanders | our eco lost | our army lost")
    for lg in ledgers:
        t = lg.split()[1]
        if t.split(":")[0] in ("3", "5", "7", "10") and t.endswith(":00") or lg is ledgers[-1]:
            k, l = lg.split(" | lost ")
            kk = dict(re.findall(r"(\w+)=([\d.]+)", k))
            ll = dict(re.findall(r"(\w+)=([\d.]+)", l))
            coms = re.search(r"com=[\d.]+/(\d+)", k)
            tot = sum(float(kk.get(c, 0)) for c in ("energy", "mex", "bp", "lab", "def", "army"))   # commanders apart (coms)
            print(f"  {t:>6s}  TOTAL {tot:7.0f} | eco {float(kk.get('eco', 0)):7.0f} | army {float(kk.get('army', 0)):7.0f} | coms {coms.group(1) if coms else 0} | "
                  f"our eco {float(ll.get('eco', 0)):7.0f} | our army {float(ll.get('army', 0)):7.0f}")
    # (user 2026-12-12: "Get as many wind and solar kills as early as you can not as many banshes alive") the replay: 8 Banshee kills by
    # 2:00, 17 by 3:00 (24 of its 35 were wind turbines)
    def secs(t):
        mm, ss = t.split(":")
        return int(mm) * 60 + int(ss)
    print("\n== enemy energy buildings killed by time (replay Banshees, all kinds of kill: 2:00 ~8, 3:00 ~17)")
    print("  " + "        " + "  ".join(f"{c:>6s}" for c in ("1:30", "2:00", "2:30", "3:00", "4:00", "5:00")))
    for who in ("gunship", "all"):
        cnt = [sum(1 for e in ekills if (who == "all" or e[4] == who) and secs(e[1]) <= lim) for lim in (90, 120, 150, 180, 240, 300)]
        print(f"  {who:>7s} " + "  ".join(f"{c:6d}" for c in cnt))
    print("\n== first kill in each enemy base (replay: 0:57 / 1:01 / 1:37 / 1:37 / 2:00 / 2:31 / 3:21 / 4:09)")
    print("  " + "  ".join(f"{b[1]} (team {b[3]}, {b[4]} by {b[6]})" for b in basehits))
    seen = sum(1 for d in dodges if d.startswith("dgun_seen"))
    print(f"\n== D-gun shots seen {seen}, dodges {len(dodges) - seen}")
    print(f"\n== Lua errors: {len(errs)}")
    for e in errs[:15]:
        print("  " + e[-300:])


if __name__ == "__main__":
    main()
