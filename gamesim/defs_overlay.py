"""Write gamesim/defs_arena_overlay.json: the unit / weapon values the combat arena's real fights were played with.

The arena (knowledge/combat/arena_results.jsonl, 2026-11-20) ran on BAR test-31620, the version ecosim/unitdefs.lua was dumped
from; gamesim/defs.json is the BAR this PC runs now (test-32235), where 68 units changed (Pounder hp 1200 -> 1400, speed 58 -> 46,
...).  Calibrating against the arena needs the old numbers: this overlay holds them for every unit whose hp, speed, cost, sight or
a weapon's range / reload / salvo / projectiles / default damage differ.  core.py applies it with `version="arena"`.

    python gamesim/defs_overlay.py
"""
import json
from pathlib import Path

import lupa.luajit21 as lj

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUT = HERE / "defs_arena_overlay.json"

DUMP = r"""
local D = dofile(ROOT .. "ecosim/unitdefs.lua")
local out = {}
for _, d in pairs(D.units) do
  local ws = {}
  for _, w in ipairs(d.weapons or {}) do
    local wd = D.weapons[w.weaponDef]
    if wd then ws[#ws + 1] = { name = wd.name, range = wd.range, reload = wd.reload, salvoSize = wd.salvoSize, projectiles = wd.projectiles,
                               dmg = wd.damage0 } end
  end
  out[d.name] = { health = d.health, speed = d.speed, metalCost = d.metalCost, energyCost = d.energyCost, buildTime = d.buildTime,
                  sightDistance = d.sightDistance, weapons = ws, game = D.map and D.map.gameVersion }
end
return out
"""


def old_defs():
    L = lj.LuaRuntime()
    L.globals().ROOT = str(ROOT).replace("\\", "/") + "/"
    t = L.execute(DUMP)

    def conv(v):
        if lj.lua_type(v) == "table":
            keys = list(v.keys())
            if keys and all(isinstance(k, int) for k in keys):
                return [conv(v[k]) for k in sorted(keys)]
            return {k: conv(v[k]) for k in keys}
        return v
    return conv(t)


def differs(a, b, tol=0.005):
    if a is None or b is None:
        return False
    return abs(a - b) > tol * max(1.0, abs(a))


def main():
    old = old_defs()
    new = json.load(open(HERE / "defs.json"))["units"]
    game = next(iter(old.values())).get("game")
    over = {}
    for name, o in sorted(old.items()):
        u = new.get(name)
        if not u:
            continue
        ch = {}
        for k in ("health", "speed", "metalCost", "energyCost", "buildTime", "sightDistance"):
            if differs(o[k], u.get(k)):
                ch[k] = o[k]
        oldw = {w["name"]: w for w in o["weapons"]}
        wch = {}
        for w in u["weapons"]:
            d = w["def"]
            ow = oldw.get(d["name"])
            if not ow:
                continue
            c = {}
            for k in ("range", "reload", "salvoSize", "projectiles"):
                if differs(ow[k], d.get(k)):
                    c[k] = ow[k]
            nd = d["damages"].get("default", 0)
            if differs(ow["dmg"], nd) and nd > 0:
                c["dmg_scale"] = ow["dmg"] / nd
            if c:
                wch[d["name"]] = c
        if wch:
            ch["weapons"] = wch
        if ch:
            over[name] = ch
    OUT.write_text(json.dumps({"from": game, "units": over}, indent=1, sort_keys=True), encoding="utf-8")
    print(f"{len(over)} units differ ({game} -> {json.load(open(HERE / 'defs.json'))['game']}) -> {OUT}")


if __name__ == "__main__":
    main()
