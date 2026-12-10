"""repo_layout.py and repo_layout.lua must agree (deployed folder -> repo folder), every mapped folder must exist, and the old
MetalBot bot paths must still resolve (2026-12-09, the move to bar-bots)."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
import repo_layout as RL  # noqa: E402

fails = 0


def check(ok, msg):
    global fails
    if not ok:
        fails += 1
        print("FAIL: " + msg)


lua = open(os.path.join(ROOT, "repo_layout.lua"), encoding="utf-8").read()
block = re.search(r"M\.DEPLOY_MAP\s*=\s*\{(.*?)\n\}", lua, re.S).group(1)
lua_map = dict(re.findall(r'(\w+)\s*=\s*"([^"]+)"', block))
check(lua_map == RL.DEPLOY_MAP, f"repo_layout.lua {lua_map} != repo_layout.py {RL.DEPLOY_MAP}")
for k, v in RL.DEPLOY_MAP.items():
    check(os.path.isdir(os.path.join(ROOT, v)), f"{k} -> {v}: no such folder")
check(RL.repo_path("LuaUI/Widgets/stances/x.lua") == RL.REPO / "bots/fmp/stances/x.lua", "repo_path(stances/...)")
check(RL.repo_path("LuaUI/Widgets/bar_framework/log.lua") == RL.REPO / "bar_framework/log.lua", "repo_path(bar_framework/...)")
for spec, want in [("candidates/CORE_v5", "bots/fmp/candidates/CORE_v5"), ("CORE_v5", "bots/fmp/candidates/CORE_v5"),
                   ("bots/fmp/candidates/CORE_v5", "bots/fmp/candidates/CORE_v5"), ("INACTIVE_BOT", "bots/fixtures/INACTIVE_BOT"),
                   ("frozen/CORE_v5_1125", "bots/fmp/frozen/CORE_v5_1125")]:
    try:
        got = RL.resolve_bot(spec)
    except FileNotFoundError as e:
        got = str(e)
    check(got == want, f"resolve_bot({spec!r}) = {got!r}, want {want!r}")
print(f"{'ok' if not fails else str(fails) + ' failed'}")
sys.exit(1 if fails else 0)
