"""Banshees vs a commander that D-guns them (user 2026-12-12): A hover-attack, B always moving + set target, C hover + step-aside,
D moving + step-aside.  Prints the [DT] rows (shots, dodges, deaths, a summary per scenario).  Uses single_client.py like liche_test.py.

    python tests/engine/dgun_test.py [--target-lag N]
"""
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
os.chdir(ROOT)

import bot_testing as bt          # noqa: E402
import single_client as sc        # noqa: E402

FIXTURE = Path(__file__).parent / "dgun_fixture"


def main():
    t0 = time.time()
    sc.run_match_single(FIXTURE, FIXTURE, duration=500, map_name=bt.MAP_NAME, save_replay=True, verbose=False,
                        end_frame=110 * 30, eco_weight=60, max_speed=20, target_lag=float(sys.argv[sys.argv.index('--target-lag') + 1]) if '--target-lag' in sys.argv else 30)
    tmp = Path(os.environ.get("LOCALAPPDATA", "")) / "Temp"
    runs = [d for d in tmp.glob("bottest_*") if d.stat().st_mtime >= t0 - 5]
    if not runs:
        print("no run directory found")
        return 2
    log = max(runs, key=lambda d: d.stat().st_mtime) / "solo" / "infolog.txt"
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    seen, out = set(), []
    for l in text.splitlines():
        if "[DT]" in l:
            r = l[l.index("[DT]"):]
            if r not in seen and ("--paths" in sys.argv or True):
                seen.add(r)
                out.append(r)
    print("\n".join(out) if out else f"no [DT] rows in {log}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
