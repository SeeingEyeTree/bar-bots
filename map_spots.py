"""Dump a map's metal (and geo) spots: where mexes can go, as BAR itself computes them.

    python map_spots.py "Supreme Isthmus v2.1"                 -> maps/spots/supreme_isthmus_v2.1.json
    python map_spots.py "Full Metal Plate 1.7" "All That Glitters v2.2.3"
    python map_spots.py --terrain "Supreme Isthmus v2.1"      -> also maps/spots/supreme_isthmus_v2.1.terrain.json

--terrain (2026-12-10, the Supreme bot's spawn picker) also dumps: the ground height on a 64-elmo grid (below 0 = water), every feature
with something to reclaim (trees / rocks: name, x, z, metal, energy), the map's tidal / wind strength, and a few unit facts the spawn
picker needs (tidal min water depth, commander build distance and speed).

Starts the map headless (no bots, ~15 s each) with one widget that reads:
  - the game rules params BAR's synced "API Resource Spot Finder" gadget publishes for AIs: mex_count, mex_x<i> / mex_y<i> / mex_z<i>,
    mex_metal<i> (the spot's worth).  mex_count = -1 (or absent) on a metal map (metal everywhere, e.g. Full Metal Plate).
  - the widget side of the same finder (WG.resource_spot_finder): isMetalMap and the GEO spots, which have no game rules params.
  - TestBuildOrder of a T1 mex on each spot and 120 elmos off it, as a check that the spots are where the engine lets a mex go.
The finder reads the map's metal map, or the map's own mapconfig/map_metal_layout.lua (via the map_metal_spot_placer gadget).
A bot reads the same data in game with Spring.GetGameRulesParam("mex_count") etc. (works in the single-client shim too).
"""
import json
import os
import random
import re
import subprocess
import sys
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent
sys.path.insert(0, str(REPO))
import bot_testing as bt      # noqa: E402
import single_client as sc    # noqa: E402

PROBE = r'''
function widget:GetInfo() return { name = "Map Spots", layer = 0, enabled = true } end
local function E(s) Spring.Echo("[SPOTS] " .. s) end
function widget:GameFrame(n)
    if n ~= 5 then return end
    local gr = Spring.GetGameRulesParam
    local cnt = gr("mex_count")
    local rsf = WG.resource_spot_finder or {}
    local mexDef = UnitDefNames and UnitDefNames.cormex
    E(string.format('{"kind":"head","map":"%s","x":%d,"z":%d,"mex_count":%s,"isMetalMap":%s,"metalMapSquareSize":%d,"extractorRadius":%d}',
        Game.mapName, Game.mapSizeX, Game.mapSizeZ, tostring(cnt or "null"), tostring(rsf.isMetalMap == true),
        Game.metalMapSquareSize or 16, Game.extractorRadius or 0))
    local onOk, offOk = 0, 0
    for i = 1, (cnt or 0) do
        local x, y, z, m = gr("mex_x" .. i), gr("mex_y" .. i), gr("mex_z" .. i), gr("mex_metal" .. i)
        local on = mexDef and Spring.TestBuildOrder(mexDef.id, x, y, z, 0) or -1
        local off = mexDef and Spring.TestBuildOrder(mexDef.id, x + 120, y, z, 0) or -1
        if on and on > 0 then onOk = onOk + 1 end
        if off and off > 0 then offOk = offOk + 1 end
        E(string.format('{"kind":"mex","x":%.0f,"y":%.0f,"z":%.0f,"metal":%.3f,"build_on":%d,"build_off":%d}', x, y, z, m or 0, on or -1, off or -1))
    end
    for _, g in ipairs(rsf.geoSpotsList or {}) do
        E(string.format('{"kind":"geo","x":%.0f,"y":%.0f,"z":%.0f}', g.x, g.y or 0, g.z))
    end
    E(string.format('{"kind":"tail","mex_buildable_on_spot":%d,"mex_buildable_120_off":%d}', onOk, offOk))
    if __TERRAIN__ then
        local G = 64
        local nx, nz = math.floor(Game.mapSizeX / G), math.floor(Game.mapSizeZ / G)
        for j = 0, nz - 1 do
            local row = {}
            for i = 0, nx - 1 do row[#row + 1] = string.format("%.0f", Spring.GetGroundHeight(i * G + G / 2, j * G + G / 2) or 0) end
            E(string.format('{"kind":"hrow","j":%d,"h":[%s]}', j, table.concat(row, ",")))
        end
        for _, f in ipairs(Spring.GetAllFeatures() or {}) do
            local fd = FeatureDefs[Spring.GetFeatureDefID(f)]
            local m, _, e = Spring.GetFeatureResources(f)
            if fd and ((m or 0) > 0 or (e or 0) > 0) then
                local x, _, z = Spring.GetFeaturePosition(f)
                E(string.format('{"kind":"feat","name":"%s","x":%.0f,"z":%.0f,"metal":%.1f,"energy":%.1f}', fd.name or "?", x, z, m or 0, e or 0))
            end
        end
        local function U(n) return UnitDefNames and UnitDefNames[n] end
        local tide, com = U("armtide"), U("armcom")
        E(string.format('{"kind":"facts","tidal":%.2f,"wind_min":%.2f,"wind_max":%.2f,"grid":%d,"tidal_min_depth":%.1f,"com_build_dist":%.1f,"com_speed":%.1f}',
            Game.tidal or 0, Game.windMin or 0, Game.windMax or 0, G, tide and tide.minWaterDepth or 0, com and com.buildDistance or 0, com and com.speed or 0))
    end
    Spring.SendCommands("quitforce")
end
'''


def script(game_type: str, map_name: str, port: int) -> str:
    return ("[GAME]\n{\n"
            f"    IsHost=1;\n    MyPlayerName=MatchHost;\n    HostPort={port};\n    GameType={game_type};\n    MapName={map_name};\n"
            "    StartPosType=0;\n    FixedRNGSeed=1;\n    RecordDemo=0;\n    GameStartDelay=0;\n    NoHelperAIs=0;\n\n"
            "    [MODOPTIONS]\n    {\n        deathmode=neverend;\n        allowuserwidgets=1;\n        allowunitcontrolwidgets=1;\n    }\n\n"
            "    [ALLYTEAM0] { numallies=0; }\n    [ALLYTEAM1] { numallies=0; }\n"
            "    [TEAM0]\n    {\n        teamleader=0;\n        allyteam=0;\n        side=Cortex;\n    }\n"
            "    [TEAM1]\n    {\n        teamleader=0;\n        allyteam=1;\n        side=Cortex;\n    }\n"
            "    [PLAYER0]\n    {\n        name=MatchHost;\n        team=0;\n        spectator=1;\n    }\n"
            "    [AI0]\n    {\n        Name=a;\n        ShortName=NullAI;\n        Version=0.1;\n        Team=0;\n        Host=0;\n    }\n"
            "    [AI1]\n    {\n        Name=b;\n        ShortName=NullAI;\n        Version=0.1;\n        Team=1;\n        Host=0;\n    }\n"
            "}\n")


def dump(map_name: str, terrain: bool = False) -> dict:
    d = Path(os.environ.get("LOCALAPPDATA", "/tmp")) / "Temp" / f"mapspots_{time.strftime('%H%M%S')}_{os.getpid()}"
    w = d / "LuaUI" / "Widgets"
    w.mkdir(parents=True)
    (w / "map_spots.lua").write_text(PROBE.replace("__TERRAIN__", "true" if terrain else "false"), encoding="utf-8")
    bt.shadow_bar_widgets(bt.BAR_DATA_DIR / "LuaUI" / "Widgets", w, {"map_spots.lua"})
    # keep BAR's own widgets (the spot finder is one) but not its display ones
    sc.write_byar_config(d / "LuaUI" / "Config", ["Map Spots"], sc.ui_widget_names())
    (d / "springsettings.cfg").write_text(f"SpringData = {bt.BAR_DATA_DIR}\nLuaSocketEnabled = 0\nLogFlushLevel = 0\nHangTimeout = 120\n",
                                          encoding="utf-8")
    bt.write_script(d / "startscript.txt", script(bt.get_game_type(), map_name, random.randint(9000, 19000)))
    log = d / "headless.log"
    env = {**os.environ, "SPRING_DATADIR": str(bt.BAR_DATA_DIR)}
    flags = subprocess.CREATE_NEW_PROCESS_GROUP if sys.platform == "win32" else 0
    with open(log, "wb") as fh:
        p = subprocess.Popen([str(bt.find_engine("spring-headless.exe")), "--isolation", "--write-dir", str(d), str(d / "startscript.txt")],
                             cwd=str(d), stdout=fh, stderr=subprocess.STDOUT, env=env, creationflags=flags)
    t0 = time.time()
    while p.poll() is None and time.time() - t0 < 180:
        time.sleep(1)
    if p.poll() is None:
        bt.graceful_stop(p)
    out = {"map": map_name, "mex": [], "geo": []}
    ter = {"map": map_name, "height": {}, "features": []}
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        m = re.search(r"\[SPOTS\] (\{.*\})", line)
        if not m:
            continue
        row = json.loads(m.group(1))
        kind = row.pop("kind")
        if kind == "hrow":
            ter["height"][row["j"]] = row["h"]
        elif kind == "feat":
            ter["features"].append(row)
        elif kind == "facts":
            ter.update(row)
        elif kind in ("head", "tail"):
            out.update(row)
        else:
            out[kind].append(row)
    if "mex_count" not in out:
        raise SystemExit(f"{map_name}: no [SPOTS] rows (wrong map name?)  log: {log}")
    if terrain:
        ter["height"] = [ter["height"][j] for j in sorted(ter["height"])]
        out["_terrain"] = ter
    return out


def main():
    args = sys.argv[1:]
    terrain = "--terrain" in args
    names = [a for a in args if a != "--terrain"] or ["Supreme Isthmus v2.1"]
    dst = REPO / "maps" / "spots"
    dst.mkdir(parents=True, exist_ok=True)
    for name in names:
        r = dump(name, terrain)
        stem = re.sub(r"[^a-z0-9.]+", "_", name.lower()).strip("_")
        f = dst / (stem + ".json")
        ter = r.pop("_terrain", None)
        if ter:
            tf = dst / (stem + ".terrain.json")
            tf.write_text(json.dumps(ter, separators=(",", ":")) + chr(10), encoding="utf-8")
            e = sum(x["energy"] for x in ter["features"]); m = sum(x["metal"] for x in ter["features"])
            print(f"{name}: terrain {len(ter['height'])} rows, {len(ter['features'])} features (energy {e:.0f}, metal {m:.0f}), "
                  f"tidal {ter.get('tidal')} -> {tf.relative_to(REPO)}")
        f.write_text(json.dumps(r, indent=1) + "\n", encoding="utf-8")
        metal = sum(s["metal"] for s in r["mex"])
        print(f"{name}: {len(r['mex'])} mex spots (metal map: {r['isMetalMap']}), {len(r['geo'])} geo, total worth {metal:.1f}; "
              f"mex buildable on spot {r.get('mex_buildable_on_spot')}, 120 off {r.get('mex_buildable_120_off')} -> {f.relative_to(REPO)}")


if __name__ == "__main__":
    main()
