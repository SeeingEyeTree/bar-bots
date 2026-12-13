"""How a Liche (armliche) answers different orders (user 2026-12-11: drops every ~12 s at most).  Five Liches, each with its own cluster of
9 enemy solars: A attack-chain, B shift-queued attacks, C area attack, D attack + fly straight on while reloading (the hunt bot's way),
E fight.  Prints the [LT] rows (every drop, the path each second) and a summary per scenario.  Uses single_client.py like spy_radius_test.py.

    python tests/engine/liche_test.py [--paths]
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

FIXTURE = Path(__file__).parent / "liche_fixture"


def main():
    t0 = time.time()
    sc.run_match_single(FIXTURE, FIXTURE, duration=400, map_name=bt.MAP_NAME, save_replay=True, verbose=False,
                        end_frame=3 * 60 * 30, eco_weight=60, max_speed=20)
    tmp = Path(os.environ.get("LOCALAPPDATA", "")) / "Temp"
    runs = [d for d in tmp.glob("bottest_*") if d.stat().st_mtime >= t0 - 5]
    if not runs:
        print("no run directory found")
        return 2
    log = max(runs, key=lambda d: d.stat().st_mtime) / "solo" / "infolog.txt"
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    seen, out = set(), []
    for l in text.splitlines():
        if "[LT]" in l:
            r = l[l.index("[LT]"):]
            if r not in seen and ("--paths" in sys.argv or " path " not in r):
                seen.add(r)
                out.append(r)
    print("\n".join(out) if out else f"no [LT] rows in {log}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
