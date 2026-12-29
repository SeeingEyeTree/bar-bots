"""Every number of the hex war, worked out from BAR (gamesim/defs.json, meq.py).  `python bar_values.py` prints them.

TUNING KNOBS (guesses or fitted; everything else follows from BAR's own unit stats)."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))
import meq  # noqa: E402

FIRE_SHARE = 0.6        # share of the time a unit in reach fires (combat_width study: 0.55-0.9 by unit and shape)
GROWTH_SHARE = 0.55     # share of a growth tile's full income it gives; fitted so `eco` doubles in 1.7-2.5 min (check.py)
GUNS = 10               # units of one hex that can shoot (the user; 258 / 55 spacing = 4.7 abreast x 2-3 rows that fire)
GROWTH_MIX = {"cormex": 8, "corwin": 5, "cornanotc": 1}     # fits the 30x30 mex grid
LAB_NANOS = 4           # ~2.5 s per Incisor (game_mechanics 2.5)
START_GROWTH = 3        # full growth tiles at the start
START_MONEY = 800.0
START_CONS = 1

_U = json.load(open(ROOT / "gamesim" / "defs.json", encoding="utf8"))["units"]
if isinstance(_U, list):
    _U = {u["name"]: u for u in _U}
_M = meq.Meq()


def cost(n):
    return _U[n]["metalCost"] + _U[n]["energyCost"] / _M.energy_per_metal


HEX = (240.0 ** 2 * 2 / 3 ** 0.5) ** 0.5        # centre to centre: a hex with the area of a 240 x 240 grid = 258
TURN_S = HEX / _U["corgator"]["speed"]          # 3.03 s: one hex at an Incisor's speed
LIMIT = 400                                     # turns = 20 minutes

UNIT_COST = cost("corgator")
UNIT_HP = float(_U["corgator"]["health"])
DPS = 93.75                                     # knowledge/combat/unit_stats.json corgator dps_g
SHOT = DPS * TURN_S * FIRE_SHARE                # damage of one shooter in one turn

CON_COST = cost("corcv")
CON_BP = float(_U["corcv"]["buildSpeed"])
CON_TRAVEL = HEX / _U["corcv"]["speed"] / TURN_S    # turns a hex
NANO_BP = float(_U["cornanotc"]["buildSpeed"])

Q_COST = sum(k * cost(n) for n, k in GROWTH_MIX.items()) / 4
Q_HP = sum(k * _U[n]["health"] for n, k in GROWTH_MIX.items()) / 4
Q_BT = sum(k * _U[n]["buildTime"] for n, k in GROWTH_MIX.items()) / 4
Q_BP = GROWTH_MIX["cornanotc"] * NANO_BP / 4
Q_INCOME = (GROWTH_MIX["cormex"] * _M.mex_rate + GROWTH_MIX["corwin"] * _M.wind_rate / _M.energy_per_metal) * TURN_S / 4 * GROWTH_SHARE

LAB_COST = cost("corvp") + LAB_NANOS * cost("cornanotc")
LAB_HP = float(_U["corvp"]["health"] + LAB_NANOS * _U["cornanotc"]["health"])
LAB_BT = float(_U["corvp"]["buildTime"])
NANO_BT = float(_U["cornanotc"]["buildTime"])
LAB_WORK = LAB_BT + LAB_NANOS * NANO_BT
LAB_BP = LAB_NANOS * NANO_BP                    # what it lends to building beside it (a lab's own build power only makes units)
LQ_COST, LQ_HP, LQ_BT, LQ_BP = LAB_COST / 4, LAB_HP / 4, LAB_WORK / 4, LAB_BP / 4       # a quarter of a lab (user 2026-12-28)

if __name__ == "__main__":
    for k, v in list(globals().items()):
        if k.isupper() and not k.startswith("_") and isinstance(v, (int, float)):
            print(f"{k:14s} {v:10.2f}")
