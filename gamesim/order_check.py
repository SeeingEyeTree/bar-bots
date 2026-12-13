"""gamesim/order_check.py -- prove a refactor of ecosim/ changed no orders (game_sim step 3's gate).

    python gamesim/order_check.py save              # run the scenarios on the current code, store the order streams as the baseline
    python gamesim/order_check.py check             # run them again and diff against the baseline (exit 1 on any difference)
    python gamesim/order_check.py check --only v5_sink

Each scenario is one eco_sim.py game with ECOSIM_ORDER_DUMP set, so the sim writes every accepted order.  The runner's
deterministic `pairs` and JIT off (ecosim/runner.lua, on in every run) make two runs of identical code give identical streams.
Baselines live in ecosim/_dump/ (git-ignored).  Ported from MetalBot's order_check.py (bar-bots dropped its own on 2026-11-30);
it is kept here only as the gate for moving combat units into the C core.
"""
import argparse, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DUMP = os.path.join(ROOT, "ecosim", "_dump")
SCENARIOS = {                       # name -> eco_sim.py run args
    "v5_sink":    ["--bot", "bots/fmp/candidates/CORE_v5", "--seed", "6", "--sink"],
    "v5_army":    ["--bot", "bots/fmp/candidates/CORE_v5", "--seed", "2", "--no-vacuum"],
    "t1g_army":   ["--bot", "bots/fmp/candidates/CORE_T1G", "--seed", "1", "--no-vacuum"],
    "needs_army": ["--bot", "bots/fmp/candidates/CORE_v5_NEEDS", "--seed", "3", "--no-vacuum"],
}


def run(name, out):
    env = dict(os.environ, ECOSIM_ORDER_DUMP=out)
    if os.path.exists(out):
        os.remove(out)              # the dump appends
    cmd = [sys.executable, "eco_sim.py", "run", *SCENARIOS[name], "--tag", "oc_" + name]
    r = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True)
    last = [l for l in r.stdout.splitlines() if "orders" in l]
    info = last[-1] if last else r.stdout[-300:] + r.stderr[-300:]
    info = re.sub(r"wall \S+ \(bot callins \S+ physics \S+\)\s*", "", info)
    return name, r.returncode, info


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["save", "check"])
    ap.add_argument("--only", action="append")
    a = ap.parse_args()
    names = a.only or list(SCENARIOS)
    os.makedirs(DUMP, exist_ok=True)
    suffix = "base" if a.mode == "save" else "new"
    with ThreadPoolExecutor(max_workers=len(names)) as ex:
        results = list(ex.map(lambda n: run(n, os.path.join(DUMP, f"{n}.{suffix}.txt")), names))
    bad = 0
    for name, rc, info in results:
        status = "ok" if rc == 0 else "RUN FAILED"
        if rc != 0:
            bad += 1
        elif a.mode == "check":
            b, n = (os.path.join(DUMP, f"{name}.{s}.txt") for s in ("base", "new"))
            if not os.path.exists(b):
                status = "no baseline (run save)"; bad += 1
            else:
                la, lb = open(b).read().splitlines(), open(n).read().splitlines()
                if la == lb:
                    status = f"IDENTICAL ({len(la)} orders)"
                else:
                    i = next((k for k in range(min(len(la), len(lb))) if la[k] != lb[k]), min(len(la), len(lb)))
                    status = (f"DIFFERENT: {len(la)} vs {len(lb)} orders, first change at line {i+1}: "
                              f"{la[i] if i < len(la) else '-'} | {lb[i] if i < len(lb) else '-'}")
                    bad += 1
        print(f"{name:12s} {status}   [{info.strip()[:100]}]")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
