"""side_boost.py -- give one side of a match more economy and / or build power (bot_testing.py --boost1 / --eco1 / --bp1 ...).

For testing how a bot turns an advantage into a win, and how it defends while behind: a mirror match with one side at x1.25.

  eco   the engine's own per-team IncomeMultiplier (what a lobby's player bonus sets), written into the side's [TEAMn] blocks.  Everything the
        side's units make is scaled: a wind of 25 makes 31.25, a mex 2.37 -> 2.96, and energy converters too.  NOT scaled: reclaim, refunds,
        the start bank.
  bp    BAR has no per-team build power option, so the match runs a MUTATOR: the installed BAR plus one synced gadget (GADGET below), which
        scales `buildSpeed` for every builder of the team through BAR's own GG.UnitAttributes (commander, cons, nanos, labs, rez bots;
        repair / reclaim / resurrect speed with it; it stacks with the builder-priority gadget).  UnitDefs are untouched, so a bot, the
        tracker and phi still count the side's build power at x1.
        The mutator is written to <BAR data>/games/bar_bots_boost_<hash>.sdd, one per BAR version, only when a bp boost is asked for.
        Keep it there while you want to watch the replays: a replay names the game it was played with.

The boost is per SIDE: in team games (--per-side N) every team of the side gets it.
METALBOT_BOOST="eco0,bp0;eco1,bp1" carries it (the flags set it), e.g. "1.25,1.25;1,1" = the first bot at x1.25.
"""
import hashlib
import math
import os
import re
from pathlib import Path

ENV = "METALBOT_BOOST"
BP_KEY = "barbots_bp"            # team key in the start script, read back by the gadget (Spring.GetTeamInfo's custom keys)
NONE = {0: {"eco": 1.0, "bp": 1.0}, 1: {"eco": 1.0, "bp": 1.0}}

GADGET = r"""-- Written by bar-bots side_boost.py: per-team build power, from the team key BP_KEY in the start script.
function gadget:GetInfo()
    return { name = "Side Boost", desc = "bar-bots: per-team build power multiplier", author = "bar-bots", date = "2026",
             license = "GNU GPL, v2 or later", layer = 100, enabled = true }      -- after api_unit_attributes (layer 1)
end
if not gadgetHandler:IsSyncedCode() then return end

local boost = {}
for _, t in ipairs(Spring.GetTeamList()) do
    local keys = select(8, Spring.GetTeamInfo(t, true))
    local m = type(keys) == "table" and tonumber(keys["BP_KEY"])
    if m and m > 0 and m ~= 1 then boost[t] = m end
end
if not next(boost) then return end

function gadget:Initialize()
    local UA = GG.UnitAttributes
    if not (UA and UA.SetUnitDefModifier and UA.GetUnitAttributeValue) then
        Spring.Echo("[BOOST] ERROR this BAR version has no GG.UnitAttributes: build power is NOT boosted")
        gadgetHandler:RemoveGadget(self)
        return
    end
    for t, m in pairs(boost) do
        for id, d in pairs(UnitDefs) do
            if d.isBuilder and (d.buildSpeed or 0) > 0 then UA.SetUnitDefModifier(id, "buildSpeed", m, "barbots_side_boost", t) end
        end
    end
end

-- one row per boosted team, read back from a live builder: the harness fails the match without it
function gadget:GameFrame(n)
    if n < 10 or n % 10 ~= 0 then return end
    for t, m in pairs(boost) do
        for _, u in ipairs(Spring.GetTeamUnits(t)) do
            local d = UnitDefs[Spring.GetUnitDefID(u)]
            if d and d.isBuilder and (d.buildSpeed or 0) > 0 then
                local v = GG.UnitAttributes.GetUnitAttributeValue(u, "buildSpeed") or 0
                if v > 0 then                      -- 0 = held back by the builder-priority gadget just now
                    Spring.Echo(string.format("[BOOST] team=%d bp=%.3f measured=%.3f unit=%s eco=%.3f", t, m, v / d.buildSpeed, d.name,
                        select(7, Spring.GetTeamInfo(t, false)) or 0))
                    boost[t] = nil
                    break
                end
            end
        end
    end
    if not next(boost) then gadgetHandler:RemoveCallIn("GameFrame") end
end
""".replace("BP_KEY", BP_KEY)


def _mult(v, what: str) -> float:
    try:
        m = float(v)
    except ValueError:
        raise ValueError(f"{what}: {v!r} is not a number")
    if not math.isfinite(m) or not 0 < m <= 100:
        raise ValueError(f"{what}: {m:g} must be over 0 and at most 100 (1.25 = +25%)")
    return m


def add_args(p) -> None:
    """The six flags; the number is the bot's slot, as in --bot1 / --bot2."""
    for n in (1, 2):
        p.add_argument(f"--boost{n}", type=float, default=None, metavar="X",
                       help=f"bot {n}'s income AND build power x X (1.25 = +25%%; see side_boost.py)")
        p.add_argument(f"--eco{n}", type=float, default=None, metavar="X", help=f"bot {n}'s metal and energy income x X (overrides --boost{n})")
        p.add_argument(f"--bp{n}", type=float, default=None, metavar="X", help=f"bot {n}'s build power x X (overrides --boost{n})")


def set_from_args(args) -> None:
    """Put the flags into METALBOT_BOOST.  Without any of the flags the variable is left as it is."""
    given = [getattr(args, f"{k}{n}") for n in (1, 2) for k in ("boost", "eco", "bp")]
    if all(v is None for v in given):
        return
    sides = []
    for n in (1, 2):
        both = getattr(args, f"boost{n}")
        both = 1.0 if both is None else both
        sides.append(",".join(f"{_mult(both if v is None else v, f'--{k}{n}'):g}"
                              for k, v in (("eco", getattr(args, f"eco{n}")), ("bp", getattr(args, f"bp{n}")))))
    os.environ[ENV] = ";".join(sides)


def current() -> dict:
    """{side: {"eco": x, "bp": x}} from METALBOT_BOOST; all 1.0 when unset."""
    spec = os.environ.get(ENV, "").strip()
    if not spec:
        return {s: dict(v) for s, v in NONE.items()}
    parts = [p.split(",") for p in spec.split(";")]
    if len(parts) != 2 or any(len(p) != 2 for p in parts):
        raise ValueError(f'{ENV}={spec!r}: expected "eco0,bp0;eco1,bp1", e.g. "1.25,1.25;1,1"')
    return {s: {"eco": _mult(p[0], ENV), "bp": _mult(p[1], ENV)} for s, p in enumerate(parts)}


def active(boost: "dict | None" = None) -> bool:
    return (boost or current()) != NONE


def describe(boost: "dict | None" = None) -> str:
    b = boost or current()
    return "  ".join(f"T{s} eco x{b[s]['eco']:g} bp x{b[s]['bp']:g}" for s in (0, 1))


def team_lines(side: int) -> str:
    """Extra lines for a [TEAMn] block of this side; "" without a boost, so the start script is unchanged."""
    b = current()[side]
    out = ""
    if b["eco"] != 1:
        out += f"        IncomeMultiplier={b['eco']:g};\n"
    if b["bp"] != 1:
        out += f"        {BP_KEY}={b['bp']:g};\n"
    return out


def _write(path: Path, text: str) -> None:
    """Only when it changed, and in one step: parallel matches share the mutator."""
    if path.exists() and path.read_text(encoding="utf-8") == text:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    tmp.write_text(text, encoding="utf-8", newline="\n")
    os.replace(tmp, path)


def game_type(base: str, data_dir: Path) -> str:
    """The start script's GameType: `base` itself, or (with a bp boost) the mutator of it, which is written to data_dir/games first."""
    b = current()
    if b[0]["bp"] == 1 and b[1]["bp"] == 1:
        return base
    # The hash covers the gadget too: an old replay keeps the exact gadget it was played with.
    tag = hashlib.sha1((base + GADGET).encode("utf-8")).hexdigest()[:8]
    name = "Beyond All Reason"                       # BAR looks at Game.gameName / gameVersion: keep the name, tag the version
    version = (base[len(name):].strip() if base.startswith(name) else base) + f" barbots-boost-{tag}"
    depend = f"rapid://{base}" if re.fullmatch(r"\w+:\S+", base) else base
    root = Path(data_dir) / "games" / f"bar_bots_boost_{tag}.sdd"
    _write(root / "luarules" / "gadgets" / "barbots_side_boost.lua", GADGET)
    _write(root / "modinfo.lua",
           "-- Written by bar-bots side_boost.py (bot_testing.py --boost1 / --bp1 ...)\nreturn {\n"
           f'    name = "{name}",\n    version = "{version}",\n    shortName = "BYAR",\n    game = "{name}",\n    shortGame = "BYAR",\n'
           f'    mutator = "bar-bots side boost",\n    description = "BAR + per-team build power (bar-bots test matches)",\n'
           f'    modtype = 1,\n    depend = {{ "{depend}" }},\n}}\n')
    return f"{name} {version}"


_ROW = re.compile(r"\[BOOST\] team=(\d+) bp=([\d.]+) measured=([\d.]+)")


def check(log_text: str, sides: "list | None" = None) -> "str | None":
    """None, or why the asked build power boost did not happen (from the gadget's [BOOST] rows).  sides[t] = team t's side (default t)."""
    b = current()
    want = {t: b[s]["bp"] for t, s in enumerate(sides or [0, 1]) if b[s]["bp"] != 1}
    if not want:
        return None
    m = re.search(r"\[BOOST\] ERROR (.*)", log_text)
    if m:
        return m.group(1).strip()
    got = {int(t): float(v) for t, _, v in _ROW.findall(log_text)}
    # Team mode merges the donors' units into teams 0 and 1 within the first seconds: only those two must report.
    bad = [f"team {t}: asked x{x:g}, measured " + (f"x{got[t]:g}" if t in got else "nothing")
           for t, x in want.items() if t < 2 and abs(got.get(t, 0) - x) > 0.01]
    return "; ".join(bad) or None
