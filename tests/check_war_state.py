"""The shared-state rule (user 2026-12-25: "have a rule when adding a new system that it updates the state when applicable and reads information
from the shared state"), checked over bar_framework:

  1. A module that gives orders to units must use the shared war state (bar_framework/war_state.lua): Post what its units do, and ask it
     (Allies / Decide / Pull / StaticCover ...) before it decides on its own units alone.  Existing modules that do not are listed in
     tests/war_state_baseline.json; a NEW one fails.  A system with nothing to share (it only builds, or only parks) is added there with --save.
  2. No module reads a bare WG: an included module has none in a real game (eco_sim and the stub do, so nothing else catches it).  Take WG at Init.
     `local WG = WG` (the stub's global, replaced at Init) is the allowed form.

    python tests/check_war_state.py          # report, exit 1 on a new offender
    python tests/check_war_state.py --save   # accept the current list (say why in the commit)"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "tests", "war_state_baseline.json")
ORDERS = re.compile(r"GiveOrder\w*|\bARMY\.Claim\(|\bctx\.Claim\(|\bA\.(?:Order|MoveTo)\(")
USES = re.compile(r"war_state\.lua|\bWAR\b|\bA\.(?:Post|Pull|war)\b|\bNET\.war\b")
BARE = re.compile(r"(?<![\w.:])WG\b(?!\s*=[^=])")
BOUND = re.compile(r"\blocal\s+(?:\w+\s*,\s*)*WG\b|\bfunction\b[^(\n]*\([^)\n]*\bWG\b")
# the order brokers / engine wrappers themselves, and files that are not an included module's own logic
EXEMPT = {"war_state.lua", "army_broker.lua", "human_takeover.lua"}
BARE_OK = {"game_state.lua", "unit_query.lua"}            # have their own fallback for a missing WG


def strip(s):
    s = re.sub(r"--\[(=*)\[.*?\]\1\]", "", s, flags=re.S)
    s = re.sub(r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', lambda m: m.group(0) if "war_state.lua" in m.group(0) else '""', s)
    return re.sub(r"--[^\n]*", "", s)


def scan():
    no_state, bare = [], []
    top = os.path.join(ROOT, "bar_framework")
    for dp, _, fn in os.walk(top):
        for f in fn:
            if not f.endswith(".lua"):
                continue
            path = os.path.join(dp, f)
            rel = os.path.relpath(path, top).replace(os.sep, "/")
            s = strip(open(path, encoding="utf-8", errors="ignore").read())
            if rel not in EXEMPT and ORDERS.search(s) and not USES.search(s):
                no_state.append(rel)
            if rel not in BARE_OK and BARE.search(s) and not BOUND.search(s):
                bare.append(rel)
    return sorted(no_state), sorted(bare)


def main():
    no_state, bare = scan()
    if "--save" in sys.argv:
        json.dump({"orders_without_war_state": no_state}, open(BASE, "w"), indent=1)
        print("saved %d modules" % len(no_state))
    base = json.load(open(BASE))["orders_without_war_state"] if os.path.exists(BASE) else []
    bad = ["%s gives unit orders but never uses the shared state (bar_framework/war_state.lua): Post its operation and ask before deciding" % f
           for f in no_state if f not in base]
    bad += ["%s reads a bare WG: nil in a real game, take it at Init" % f for f in bare]
    print("\n".join(bad) if bad else "war state ok (%d modules still without it, see the baseline)" % len(no_state))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
