"""Where things live in this repo, and where they go in a game (2026-12-09, the move from MetalBot to bar-bots).

A game sees one widget folder (LuaUI/Widgets/).  The Lua names files there by a fixed path:
    LuaUI/Widgets/bar_framework/...   the framework
    LuaUI/Widgets/stances/...         stances, machines, tools, blueprints: data the framework loads
    LuaUI/Widgets/frozen/<NAME>/...   a frozen bot's own copy of all of that
Those deployed paths never change.  In the REPO the bot-specific folders sit under bots/<family>/ (bots/fmp/ = the Full Metal Plate
bots); DEPLOY_MAP says where each deployed folder comes from.  repo_layout.lua is the same table for the Lua side (eco_sim, tests):
keep the two in step (tests/test_repo_layout.py checks).

A bot is named by its folder.  resolve_bot() takes any of
    bots/fmp/candidates/CORE_v5     the repo path
    candidates/CORE_v5              the old MetalBot path (still works: looked up under each family)
    CORE_v5                         the bare name (candidates/, frozen/ of every family, then bots/fixtures/)
and returns the repo-relative path with forward slashes, which every tool (bot_testing, eco_sim, deploy.ps1, freeze_bot ...) uses.
"""
from pathlib import Path

REPO = Path(__file__).resolve().parent

# deployed folder (under LuaUI/Widgets/) -> repo folder
DEPLOY_MAP = {
    "stances":    "bots/fmp/stances",
    "machines":   "bots/fmp/machines",
    "tools":      "bots/fmp/tools",
    "blueprints": "bots/fmp/blueprints",
    "frozen":     "bots/fmp/frozen",
}

FAMILY = "bots/fmp"                     # the bot family whose data is deployed (one for now; per-bot data roots come with the 2nd family)
CANDIDATES = REPO / FAMILY / "candidates"
FROZEN = REPO / DEPLOY_MAP["frozen"]
FIXTURES = REPO / "bots" / "fixtures"   # OK_BOT, INACTIVE_BOT, RAIDER_BOT, GROUND_RAIDER_BOT: opponents / test fixtures for any family

# Older roots a path may be written against (MetalBot's layout): "candidates/X", "frozen/X", "INACTIVE_BOT".
_SEARCH_ROOTS = ["", FAMILY, "bots/fixtures"]


def data_dir(name: str) -> Path:
    """The repo folder that is deployed as LuaUI/Widgets/<name>/ (stances, machines, tools, blueprints, frozen)."""
    return REPO / DEPLOY_MAP.get(name, name)


def repo_path(widget_rel: str) -> Path:
    """A path as the Lua names it (LuaUI/Widgets/<rel> or <rel>) -> the file in the repo."""
    rel = widget_rel.replace("\\", "/")
    for pre in ("LuaUI/Widgets/", "luaui/widgets/"):
        if rel.startswith(pre):
            rel = rel[len(pre):]
    head, _, tail = rel.partition("/")
    if head in DEPLOY_MAP:
        rel = DEPLOY_MAP[head] + ("/" + tail if tail else "")
    return REPO / rel


def _rel(p: Path) -> str:
    try:
        return p.resolve().relative_to(REPO).as_posix()
    except ValueError:
        return p.resolve().as_posix()


def resolve_bot(spec) -> str:
    """A bot folder as given on a command line -> its repo-relative path ('bots/fmp/candidates/CORE_v5').
    An absolute path outside the repo is returned absolute.  Raises FileNotFoundError when nothing matches."""
    s = str(spec).strip().rstrip("/\\").replace("\\", "/")
    p = Path(s)
    if p.is_absolute():
        if p.is_dir():
            return _rel(p)
        raise FileNotFoundError(f"bot folder not found: {spec}")
    if (Path.cwd() / p).is_dir() and not (REPO / p).is_dir():   # relative to where the command was run (outside the repo)
        return _rel(Path.cwd() / p)
    for root in _SEARCH_ROOTS:
        q = REPO / root / p if root else REPO / p
        if q.is_dir():
            return _rel(q)
    if "/" not in s:                                           # a bare name: any family's candidates / frozen
        for fam in sorted((REPO / "bots").iterdir()) if (REPO / "bots").is_dir() else []:
            for sub in ("candidates", "frozen"):
                q = fam / sub / s
                if q.is_dir():
                    return _rel(q)
    raise FileNotFoundError(f"bot folder not found: {spec} (looked in the repo root, {FAMILY}/, bots/fixtures/)")


def bot_dir(spec) -> Path:
    """resolve_bot() as an absolute Path."""
    r = resolve_bot(spec)
    return Path(r) if Path(r).is_absolute() else REPO / r


def is_frozen(path) -> bool:
    """Is this bot folder a frozen bot (its own framework copy under LuaUI/Widgets/frozen/<NAME>/)?"""
    return Path(path).resolve().parent == FROZEN.resolve()


if __name__ == "__main__":
    import sys
    for a in sys.argv[1:] or ["CORE_v5", "candidates/CORE_T1G", "frozen/CORE_v5_1125", "INACTIVE_BOT"]:
        print(a, "->", resolve_bot(a))
