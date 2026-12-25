"""check_module_wg.py -- no framework module reads the global WG.

A VFS.Include'd module does not see the widget's own WG in --server single (a per-team shim), so a bare `WG.X` in it is silently nil there: the
system then decides without the shared state (CLAUDE.md "Shared state").  WG has to come in explicitly: a function parameter, `local WG = o.WG`
or `local WG` set in Init.  This lists every bar_framework file that uses `WG` before (or without) binding it.

    python tests/check_module_wg.py [path ...]       exit status 1 when a file does
"""
import glob, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_lua_unbound import strip_lua

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# read the global on purpose: unit_query falls back to a cache of its own without one; game_state takes o.MB first; HUMAN_TAKEOVER wraps the widget itself
ALLOWED = {"unit_query.lua", "game_state.lua"}
USE = re.compile(r"(?<![\w.:])WG\b")
BIND = re.compile(r"(?:\blocal\s+(?:\w+\s*,\s*)*WG\b|\bfunction\b[^()\n]*\([^)]*\bWG\b[^)]*\))")


def check(path):
    code = strip_lua(open(path, encoding="utf-8").read())
    bind = BIND.search(code)
    keys = re.sub(r"[{,]\s*WG\s*=(?!=)", lambda m: m.group(0).replace("WG", "__"), code)       # a table key is not a use (same length: same positions)
    use = USE.search(keys)
    return use is not None and (bind is None or use.start() < bind.start())


def main(paths):
    paths = paths or sorted(glob.glob(os.path.join(ROOT, "bar_framework", "**", "*.lua"), recursive=True))
    bad = [p for p in paths if os.path.basename(p) not in ALLOWED and check(p)]
    for p in bad:
        print("%s: reads the global WG (nil in --server single): pass it in Init" % os.path.relpath(p, ROOT))
    print("%d files, %d read the global WG" % (len(paths), len(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
