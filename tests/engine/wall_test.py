"""Engine test: which gap between dragon's teeth stops which unit.  python tests/engine/wall_test.py  (~1 min; prints the [WT] rows)"""
import os, sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT)); os.chdir(ROOT)
import bot_testing as bt          # noqa: E402
import single_client as sc        # noqa: E402
FIX = Path(__file__).parent / "wall_fixture"
t0 = time.time()
sc.run_match_single(FIX, FIX, duration=300, map_name=bt.MAP_NAME, save_replay=False, verbose=False, end_frame=2 * 60 * 30, eco_weight=60, max_speed=20)
tmp = Path(os.environ.get("LOCALAPPDATA", "")) / "Temp"
runs = [d for d in tmp.glob("bottest_*") if d.stat().st_mtime >= t0 - 5 and (d / "solo" / "infolog.txt").exists() and "Wall Test" in (d / "solo" / "infolog.txt").read_text(errors="replace")]
log = max(runs, key=lambda d: d.stat().st_mtime) / "solo" / "infolog.txt"
print("\n".join(l.split("[WT]")[1] for l in log.read_text(encoding="utf-8", errors="replace").splitlines() if "[WT]" in l))
