"""Blueprint editor preload: write blueprint_editor/blueprint_index.js (buildings.json + every blueprints/**/*.lua).

    python blueprint_index.py

blueprint_editor.html loads that file with a <script> tag (works from file:// and the integrated browser, no picker), so the building
palette and the blueprint list are ready on open. Run it again after adding or editing a blueprint or buildings.json.
"""
import json
import re
import os

ROOT = os.path.dirname(os.path.abspath(__file__))
import sys
sys.path.insert(0, ROOT)
import repo_layout as RL   # noqa: E402  bot data lives under bots/fmp/ (2026-12-09)
OUT = os.path.join(ROOT, "blueprint_editor")
UNITDEFS = os.path.join(ROOT, "ecosim", "unitdefs.lua")   # engine UnitDefs / WeaponDefs dump (eco_sim.py defs)
GLOBAL_RANGE = 10000   # Juno / nuke silo / anti-nuke rockets carry a map-wide range: no ring for those


def unit_ranges(names):
    """{unitDef: {radius, bs, rings: [{kind, r, label}]}} for the editor's range rings, read from ecosim/unitdefs.lua.

    kinds: build (non-factory static builder's buildDistance), weapon / aa (each distinct weapon range; aa = cannot attack
    ground), cover (interceptor coverageRange, the anti-nuke circle), radar, jammer.  Bogus / aiming-dummy weapons are skipped."""
    try:
        import lupa
    except ImportError:
        print("  (lupa not installed: no range rings; pip install lupa)")
        return {}
    if not os.path.exists(UNITDEFS):
        print("  (ecosim/unitdefs.lua missing: no range rings; python eco_sim.py defs)")
        return {}
    with open(UNITDEFS, encoding="utf-8") as f:
        t = lupa.LuaRuntime().execute(f.read())
    wdefs = t["weapons"]
    by_name = {u["name"]: u for u in t["units"].values()}
    out = {}
    for n in sorted(names):
        u = by_name.get(n)
        if u is None:
            continue
        rings = []
        if u["isStaticBuilder"] and not u["isFactory"] and (u["buildDistance"] or 0) > 0:
            rings.append({"kind": "build", "r": u["buildDistance"], "label": "build"})
        seen = set()
        for _, w in (u["weapons"] or {}).items():
            d = wdefs[w["weaponDef"]]
            if d is None:
                continue
            cp = d["customParams"]
            if cp is not None and cp["bogus"] == "1":
                continue
            if (d["coverageRange"] or 0) > 0:
                rings.append({"kind": "cover", "r": d["coverageRange"], "label": "anti-nuke"})
            if d["interceptor"] and d["interceptor"] != 0:
                continue
            r = d["range"] or 0
            if r <= 0 or r >= GLOBAL_RANGE:
                continue
            kind = "weapon" if d["canAttackGround"] else "aa"
            if (kind, r) in seen:
                continue
            seen.add((kind, r))
            rings.append({"kind": kind, "r": r, "label": kind if kind == "aa" else "weapon"})
        if (u["radarDistance"] or 0) > 100:
            rings.append({"kind": "radar", "r": u["radarDistance"], "label": "radar"})
        if (u["jammerRadius"] or 0) > 50:
            rings.append({"kind": "jammer", "r": u["jammerRadius"], "label": "jammer"})
        out[n] = {"radius": u["radius"] or 0, "bs": u["buildSpeed"] or 0, "rings": rings}
    return out


def main():
    with open(os.path.join(ROOT, "buildings.json"), encoding="utf-8") as f:
        buildings = json.load(f)
    bps = []
    base = str(RL.data_dir("blueprints"))
    for d, _, files in os.walk(base):
        for fn in sorted(files):
            if fn.endswith(".lua"):
                p = os.path.join(d, fn)
                with open(p, encoding="utf-8") as f:
                    bps.append({"path": os.path.relpath(p, base).replace(os.sep, "/"), "lua": f.read()})
    bps.sort(key=lambda b: b["path"])
    names = {b["unitDef"].lower() for b in buildings.get("buildings", [])}
    for bp in bps:   # every unit a repo blueprint names, so imported placeholders get rings too
        names.update(n.lower() for n in re.findall(r'n\s*=\s*"([^"]+)"', bp["lua"]))
    ranges = unit_ranges(names)
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "blueprint_index.js"), "w", encoding="utf-8") as f:
        f.write("window.BP_INDEX=" + json.dumps({"buildings": buildings, "blueprints": bps, "ranges": ranges}) + ";\n")
    print(f"blueprint_editor/blueprint_index.js: {len(buildings.get('buildings', []))} buildings, {len(bps)} blueprints, "
          f"{len(ranges)} unit range tables")


if __name__ == "__main__":
    main()
