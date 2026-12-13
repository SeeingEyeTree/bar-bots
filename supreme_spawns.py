"""Pick the 8 commander spawns for a spot-map team bot (Supreme Isthmus first; 2026-12-10).

    python supreme_spawns.py                         -> bots/supreme/candidates/SUPREME/spawns.json + spawns.png
    python supreme_spawns.py --map "Supreme Isthmus v2.1" --out <bot folder> [--png <file>]

Reads maps/spots/<map>.json and <map>.terrain.json (python map_spots.py --terrain "<map>").  Nothing about the map is typed in: the roles
are rules over the map's mexes, geos and water (user 2026-12-10: "spawn on spots where they need to walk the least to get 3 mexs"):

  * TRIOS: every land mex with its 2 nearest land mexes is a candidate trio; its spawn is the point that minimises the walking beyond the
    commander's build distance to the 3 spots (grid search).  Roles take disjoint, compact trios (COMPACT_WALK): the wide middle trios
    are contested and left to cons.
  * front (x3, one Cortex: user 2026-12-10, "cortex t1 air has better utility"): the trio nearest the enemy's land mexes; the 3 commanders
    stand in a small triangle at its spawn (they build the bot lab together).
  * front_rez: the next trio nearest the enemy (its commander makes rez bots for the trees).
  * geo_sea: the trio nearest a land geo on our side (the geo counts as a 4th spot), preferring one next to water.
  * beach_sea: the trio nearest water of those left.
  * back: the trio farthest from the enemy of those left.
  * pond: a cell deep enough for tidals (map tidal_min_depth) in the SMALLEST body of water on our side that has room for tidals, as close
    to our land spawns as it can be (the user's replay put this one on land).

The side is side 0 of maps/team_maps.json (x > z on Supreme: the harness's team 0); the harness mirrors the spawns through the map's
centre for the other side when the opponent has no spawns.json.  Sea mexes are ignored (user 2026-12-10).
"""
import argparse
import itertools
import json
import math
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent
DEFAULT_MAP = "Supreme Isthmus v2.1"
DEFAULT_OUT = REPO / "bots" / "supreme" / "candidates" / "SUPREME"
FACTION = "Armada"
FRONT_FACTIONS = ["Armada", "Cortex", "Armada"]      # one of the 3 front commanders is Cortex (its air lab makes the transports)

# The user's replay (2026-12-11_03-31-07 Supreme Isthmus): where each commander did its first work, on the x < z side.  Drawn on the PNG
# (mirrored to our side) for comparison only; the picker does not read them.
COMPACT_WALK = 700      # elmos walked beyond build reach to a role's 3 mexes, at most

REPLAY_FIRST_WORK = [(4784, 7376), (4645, 7418), (4837, 7122), (5648, 8256), (3128, 7064), (2520, 8120), (4880, 11280), (888, 10264)]


def stem(map_name: str) -> str:
    return re.sub(r"[^a-z0-9.]+", "_", map_name.lower()).strip("_")


def load(map_name: str):
    spots = json.loads((REPO / "maps" / "spots" / f"{stem(map_name)}.json").read_text(encoding="utf-8"))
    tpath = REPO / "maps" / "spots" / f"{stem(map_name)}.terrain.json"
    if not tpath.exists():
        raise SystemExit(f"no {tpath.name}: run  python map_spots.py --terrain \"{map_name}\"")
    terrain = json.loads(tpath.read_text(encoding="utf-8"))
    return spots, terrain


def our_side(x: float, z: float) -> bool:
    """Side 0 of maps/team_maps.json on Supreme Isthmus: x > z."""
    return x > z


def water_bodies(h, deep: float):
    """Connected bodies of water (height < 0) on the grid: list of {cells, deep_cells}."""
    nz, nx = len(h), len(h[0])
    seen = [[False] * nx for _ in range(nz)]
    bodies = []
    for j in range(nz):
        for i in range(nx):
            if seen[j][i] or h[j][i] >= 0:
                continue
            stack, cells = [(i, j)], []
            seen[j][i] = True
            while stack:
                a, b = stack.pop()
                cells.append((a, b))
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    c, d = a + da, b + db
                    if 0 <= c < nx and 0 <= d < nz and not seen[d][c] and h[d][c] < 0:
                        seen[d][c] = True
                        stack.append((c, d))
            bodies.append({"cells": cells, "deep": [(a, b) for a, b in cells if h[b][a] <= -deep]})
    return bodies


def excess_walk(p, pts, reach):
    return sum(max(0.0, math.dist(p, q) - reach) for q in pts)


def best_spawn(pts, reach, land_ok):
    """Point minimising the walking beyond build reach to pts (16-elmo search round the centroid), on land."""
    cx = sum(q[0] for q in pts) / len(pts)
    cz = sum(q[1] for q in pts) / len(pts)
    best, bp = float("inf"), (cx, cz)
    for dx in range(-400, 401, 16):
        for dz in range(-400, 401, 16):
            p = (cx + dx, cz + dz)
            if not land_ok(p):
                continue
            c = excess_walk(p, pts, reach) + 0.01 * math.dist(p, (cx, cz))
            if c < best:
                best, bp = c, p
    return bp, best


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--map", default=DEFAULT_MAP)
    ap.add_argument("--out", default=str(DEFAULT_OUT))
    ap.add_argument("--png", default=None, help="map picture (default <out>/spawns.png)")
    a = ap.parse_args()
    spots, ter = load(a.map)
    h, G = ter["height"], ter["grid"]
    reach = float(ter.get("com_build_dist") or 145)
    deep = float(ter.get("tidal_min_depth") or 20)
    W = spots["x"]

    def height(x, z):
        i = min(max(int(x // G), 0), len(h[0]) - 1)
        j = min(max(int(z // G), 0), len(h) - 1)
        return h[j][i]

    def land_ok(p):
        return 0 < p[0] < W and 0 < p[1] < spots["z"] and our_side(*p) and height(*p) >= 0

    land = [(s["x"], s["z"]) for s in spots["mex"] if s["y"] > 0]
    ours = [q for q in land if our_side(*q)]
    theirs = [q for q in land if not our_side(*q)]
    geos = [(g["x"], g["z"]) for g in spots["geo"] if our_side(g["x"], g["z"])]

    def enemy_dist(q):
        return min(math.dist(q, e) for e in theirs)

    # water: distance from each of our mexes to the nearest water cell
    wcells = [((i + 0.5) * G, (j + 0.5) * G) for j in range(len(h)) for i in range(len(h[0])) if h[j][i] < 0]

    def water_dist(q):
        return min(math.dist(q, w) for w in wcells) if wcells else 1e9

    # candidate trios
    trios = {}
    for q in ours:
        near = sorted((r for r in ours if r != q), key=lambda r: math.dist(q, r))[:4]
        for pair in itertools.combinations(near, 2):
            key = tuple(sorted([q, *pair]))
            if key in trios:
                continue
            pts = list(key)
            if max(math.dist(u, v) for u, v in itertools.combinations(pts, 2)) > 1200:
                continue
            sp, cost = best_spawn(pts, reach, land_ok)
            trios[key] = {"mexes": pts, "spawn": sp, "walk": cost,
                          "cx": sum(p[0] for p in pts) / 3, "cz": sum(p[1] for p in pts) / 3}
    tr = list(trios.values())
    for t in tr:
        c = (t["cx"], t["cz"])
        t["enemy"] = enemy_dist(c)
        t["water"] = water_dist(t["spawn"])
        t["geo"] = min((math.dist(c, g) for g in geos), default=1e9)

    used = set()

    def free(t):          # a commander's trio is compact: the wide, contested middle trios are left to cons
        return t["walk"] <= COMPACT_WALK and not (set(t["mexes"]) & used)

    def take(t):
        used.update(t["mexes"])
        return t

    # each role: the best free trio by its rule, walking as a tie-breaker (a trio that needs a long walk is worth less)
    roles = []
    t = min(filter(free, tr), key=lambda t: t["enemy"] + 2 * t["walk"])
    roles.append(("front", take(t)))
    t = min(filter(free, tr), key=lambda t: t["enemy"] + 2 * t["walk"])
    roles.append(("front_rez", take(t)))
    if geos:
        t = min(filter(free, tr), key=lambda t: t["geo"] + 0.3 * t["water"] + 2 * t["walk"])
        roles.append(("geo_sea", take(t)))
    t = min(filter(free, tr), key=lambda t: t["water"] + 2 * t["walk"])
    roles.append(("beach_sea", take(t)))
    t = max(filter(free, tr), key=lambda t: t["enemy"] - 2 * t["walk"])
    roles.append(("back", take(t)))

    # pond: the smallest body of water on our side with room for tidals, its deep cell nearest our land spawns
    land_spawns = [r[1]["spawn"] for r in roles]
    lc = (sum(p[0] for p in land_spawns) / len(land_spawns), sum(p[1] for p in land_spawns) / len(land_spawns))
    bodies = []
    for b in water_bodies(h, deep):
        deep_ours = [((a + 0.5) * G, (c + 0.5) * G) for a, c in b["deep"] if our_side((a + 0.5) * G, (c + 0.5) * G)]
        if len(deep_ours) >= 4:                                   # room for a handful of tidals
            bodies.append((len(b["cells"]), deep_ours))
    pond = None
    if bodies:
        bodies.sort(key=lambda b: b[0])
        size, cells = bodies[0]
        # nearest the land spawns, but a cell or two in from the shore so tidals fit round the commander
        pond = min(cells, key=lambda p: math.dist(p, lc))
        pond_info = {"body_cells": size, "body_deep_cells": len(cells)}

    spawns = []
    fx, fz = roles[0][1]["spawn"]
    for k, fac in enumerate(FRONT_FACTIONS):                       # a small triangle: they build the lab together
        ang = 2 * math.pi * k / 3
        spawns.append({"role": "front", "faction": fac, "x": round(fx + 48 * math.cos(ang)), "z": round(fz + 48 * math.sin(ang))})
    for name, t in roles[1:]:
        spawns.append({"role": name, "faction": FACTION, "x": round(t["spawn"][0]), "z": round(t["spawn"][1])})
    if pond:
        spawns.append({"role": "pond", "faction": FACTION, "x": round(pond[0]), "z": round(pond[1])})

    out_dir = Path(a.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    doc = {
        "_note": "Written by supreme_spawns.py (do not edit by hand: change the rules and re-run).  Side 0 of maps/team_maps.json; "
                 "bot_testing / single_client team mode reads it (StartPosType 3, side per spawn) and mirrors it for the other side.",
        "map": a.map, "side": 0, "spawns": spawns,
        "trios": {name: {"mexes": [list(map(round, m)) for m in t["mexes"]], "walk_beyond_reach": round(t["walk"]),
                         "enemy_dist": round(t["enemy"]), "water_dist": round(t["water"])} for name, t in roles},
    }
    if pond:
        doc["pond"] = pond_info
    (out_dir / "spawns.json").write_text(json.dumps(doc, indent=1) + "\n", encoding="utf-8")
    print(f"{len(spawns)} spawns -> {(out_dir / 'spawns.json').relative_to(REPO)}")
    for s in spawns:
        print(f"  {s['role']:10s} {s['faction']:7s} {s['x']:6d} {s['z']:6d}  ground {height(s['x'], s['z']):5.0f}")
    for name, t in roles:
        print(f"  trio {name:10s} walk beyond reach {t['walk']:5.0f}  enemy {t['enemy']:5.0f}  water {t['water']:5.0f}  mexes "
              + " ".join(f"{m[0]:.0f},{m[1]:.0f}" for m in t["mexes"]))
    draw(a.png or str(out_dir / "spawns.png"), spots, ter, spawns, roles, geos)


def draw(path, spots, ter, spawns, roles, geos, scale=0.08):
    from PIL import Image, ImageDraw
    h, G = ter["height"], ter["grid"]
    W, Z = spots["x"], spots["z"]
    img = Image.new("RGB", (int(W * scale), int(Z * scale)))
    px = img.load()
    for y in range(img.size[1]):
        for x in range(img.size[0]):
            wx, wz = x / scale, y / scale
            v = h[min(int(wz // G), len(h) - 1)][min(int(wx // G), len(h[0]) - 1)]
            if v < -20:
                px[x, y] = (20, 50, 120)
            elif v < 0:
                px[x, y] = (60, 110, 170)
            else:
                g = max(0, min(255, int(90 + v * 0.5)))
                px[x, y] = (g, g, int(g * 0.8))
    d = ImageDraw.Draw(img)
    # tree energy: small green dots
    for f in ter["features"]:
        if f["energy"] > 0:
            x, y = f["x"] * scale, f["z"] * scale
            d.point((x, y), fill=(40, 160, 40))
    d.line((0, 0, W * scale, Z * scale), fill=(200, 200, 200))
    for s in spots["mex"]:
        x, y = s["x"] * scale, s["z"] * scale
        col = (230, 230, 230) if s["y"] > 0 else (120, 120, 160)
        d.ellipse((x - 4, y - 4, x + 4, y + 4), outline=col)
    for g in spots["geo"]:
        x, y = g["x"] * scale, g["z"] * scale
        d.rectangle((x - 5, y - 5, x + 5, y + 5), outline=(255, 140, 0), width=2)
    for x0, z0 in REPLAY_FIRST_WORK:                             # the replay, mirrored onto our side
        x, y = (W - x0) * scale, (Z - z0) * scale
        d.line((x - 5, y - 5, x + 5, y + 5), fill=(255, 80, 200), width=2)
        d.line((x - 5, y + 5, x + 5, y - 5), fill=(255, 80, 200), width=2)
    colors = {"front": (255, 40, 40), "front_rez": (255, 160, 40), "geo_sea": (255, 230, 0), "beach_sea": (0, 230, 230),
              "back": (180, 100, 255), "pond": (0, 255, 120)}
    for name, t in roles:
        for m in t["mexes"]:
            d.line((t["spawn"][0] * scale, t["spawn"][1] * scale, m[0] * scale, m[1] * scale), fill=colors.get(name, (255, 255, 255)))
    for s in spawns:
        x, y = s["x"] * scale, s["z"] * scale
        c = colors.get(s["role"], (255, 255, 255))
        d.ellipse((x - 6, y - 6, x + 6, y + 6), fill=c, outline=(0, 0, 0))
        d.text((x + 8, y - 6), s["role"] + (" (Cortex)" if s["faction"] == "Cortex" else ""), fill=c)
    d.text((6, 6), "spawns (filled), their trios (lines); mexes white rings (sea mexes grey), geos orange squares,\n"
                   "trees green dots, replay first-work spots pink x (mirrored to this side)", fill=(255, 255, 255))
    img.save(path)
    print(f"picture -> {path}")


if __name__ == "__main__":
    main()
