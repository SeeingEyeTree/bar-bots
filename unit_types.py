"""Unit types: cluster BAR's mobile units into faction-neutral TYPES, and find each unit's nearest neighbours (KNN) and its
counterpart in the other faction.  A bot can then order "a T1 light raider" and get corak / armpw / corgator / armflash
depending on its faction and lab (bar_framework/unit_types.lua).

Ported from bar-py-env (scripts/extract_unit_features_v2.py, cluster_units_v3.py, 2026-05-28: land combat only, k-means);
this version reads the INSTALLED BAR archive (extract_unit_catalog.py's reader), adds air / builders / scouts / transports,
counts weapon burst x projectiles in DPS, splits DPS into ground and air, drops v3's range bins, and adds KNN + counterparts.  No scikit-learn:
k-means++, silhouette, PCA, t-SNE and KNN are small numpy functions below (about 150 units).

    python unit_types.py extract [--bar-data DIR]   # knowledge/unit_types/features.json; prints the def-key inventory
    python unit_types.py fit [--k t1_land=8,...]     # knowledge/unit_types/model.json (clusters, KNN, counterparts, maps)
    python unit_types.py export                      # bar_framework/unit_types_data.lua from types.json (curated) or the model
    python unit_types.py report [CODE ...]           # clusters per group; or one unit's neighbours and counterparts
    python unit_types.py all                         # extract + fit + export

Scope: every T1 mobile unit (land, sea, air), T2 air and land, and T3 (all domains in one group), Armada / Cortex / Legion.  Units are grouped by
tier and domain (t1_land, t1_sea, t1_air, t2_air, t2_land, t3); each group is standardised, clustered and searched on its own.
Weights: knowledge/unit_types/weights.json (group weight x feature weight); unit_types_editor.html edits them live.
Curated types (renames, moves, specials) are knowledge/unit_types/types.json, saved from the editor; it wins over the model.
Design note: knowledge/bots/unit_types_2026-12-10.md.
"""
import argparse
import collections
import json
import math
import os
import re
import sys

import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ROOT)
import extract_unit_catalog as CAT   # noqa: E402  find_archive / read_pool / lua_to_py: the installed archive's reader

OUT_DIR = os.path.join(ROOT, "knowledge", "unit_types")
FEATURES_JSON = os.path.join(OUT_DIR, "features.json")
MODEL_JSON = os.path.join(OUT_DIR, "model.json")
WEIGHTS_JSON = os.path.join(OUT_DIR, "weights.json")
TYPES_JSON = os.path.join(OUT_DIR, "types.json")
SEED_JSON = os.path.join(OUT_DIR, "seed_bar_py_env_2026-05-28.json")
LUA_OUT = os.path.join(ROOT, "bar_framework", "unit_types_data.lua")

FACTIONS = ("arm", "cor", "leg")
MAIN_PAIR = {"arm": "cor", "cor": "arm"}           # counterpart faction for the special test (Legion is shown, not tested)
BASE_COMMANDERS = {"armcom", "corcom", "legcom", "armdecom", "cordecom", "legdecom"}
GROUPS = ("t1_land", "t1_sea", "t1_air", "t2_air", "t2_land", "t3")   # t3: every domain together (few units)
SEED = 42

# ------------------------------------------------------------------------------------------------------------------------------
# Features.  (name, transform, group).  transform: "log" = log1p, "lin" = as is, "flag" = 0/1.  Weights: weights.json.
# ------------------------------------------------------------------------------------------------------------------------------
FEATURES = [
    ("metalcost", "log", "cost"), ("energycost", "log", "cost"), ("buildtime", "log", "cost"),
    ("health", "log", "toughness"), ("health_per_metal", "log", "toughness"),
    ("speed", "lin", "mobility"), ("maxacc", "log", "mobility"), ("turnrate", "log", "mobility"),
    ("sightdistance", "log", "vision"), ("radardistance", "log", "vision"), ("sonardistance", "log", "vision"),
    ("jamdistance", "log", "vision"), ("airsightdistance", "log", "vision"),
    ("turnradius", "log", "mobility"),
    ("dps_ground", "log", "firepower"), ("dps_air", "log", "firepower"), ("dps_per_metal", "log", "firepower"),
    ("air_frac", "lin", "firepower"), ("max_aoe", "log", "firepower"), ("n_weapons", "lin", "firepower"),
    ("max_range", "log", "reach"), ("range_per_speed", "log", "reach"),
    ("weapon_velocity", "log", "reach"), ("trajectory_high", "flag", "reach"), ("weapon_velocity_low", "flag", "reach"),
    ("is_builder", "flag", "role"), ("buildpower", "log", "role"), ("is_transport", "flag", "role"),
    ("is_scout", "flag", "role"), ("is_commander", "flag", "role"), ("is_bomber", "flag", "role"),
    ("is_fighter", "flag", "role"), ("is_gunship", "flag", "role"), ("has_paralyzer", "flag", "role"),
    ("cloak", "flag", "role"), ("stealth", "flag", "role"), ("stockpile", "flag", "role"),
    ("wt_cannon", "flag", "weapon_kind"), ("wt_beamlaser", "flag", "weapon_kind"), ("wt_lasercannon", "flag", "weapon_kind"),
    ("wt_missilelauncher", "flag", "weapon_kind"), ("wt_starburstlauncher", "flag", "weapon_kind"),
    ("wt_emgcannon", "flag", "weapon_kind"), ("wt_flame", "flag", "weapon_kind"), ("wt_aircraftbomb", "flag", "weapon_kind"),
    ("wt_torpedolauncher", "flag", "weapon_kind"), ("wt_other", "flag", "weapon_kind"),
    ("mc_BOT", "flag", "chassis"), ("mc_ABOT", "flag", "chassis"), ("mc_TANK", "flag", "chassis"),
    ("mc_ATANK", "flag", "chassis"), ("mc_HOVER", "flag", "chassis"), ("mc_BOAT", "flag", "chassis"),
    ("mc_SUB", "flag", "chassis"), ("mc_SPIDER", "flag", "chassis"), ("mc_OTHER", "flag", "chassis"),
    # BAR's own tag (customparams.unitgroup): weapon / aa / builder / buildert2 / util / emp / sub / weaponsub / weaponaa / explo
    ("ug_weapon", "flag", "bar_tag"), ("ug_aa", "flag", "bar_tag"), ("ug_builder", "flag", "bar_tag"),
    ("ug_util", "flag", "bar_tag"), ("ug_emp", "flag", "bar_tag"), ("ug_explo", "flag", "bar_tag"),
]
UNITGROUP_TAGS = {"weapon": "weapon", "weaponsub": "weapon", "aa": "aa", "weaponaa": "aa", "builder": "builder",
                  "buildert2": "builder", "util": "util", "emp": "emp", "explo": "explo"}
WEAPON_KINDS = ["cannon", "beamlaser", "lasercannon", "missilelauncher", "starburstlauncher", "emgcannon", "flame",
                "aircraftbomb", "torpedolauncher"]

DEFAULT_WEIGHTS = {
    "groups": {"cost": 1.0, "toughness": 1.0, "mobility": 1.5, "vision": 0.7, "firepower": 1.5, "reach": 1.5,
               "role": 2.0, "weapon_kind": 0.7, "chassis": 1.2, "bar_tag": 1.0},
    # per feature (default 1.0); the old v3 weights carried over (range / dps / trajectory), roles added.  No range BINS (user 2026-12-10:
    # v3's range_tier put Wasp 410 and Roughneck 380 either side of a 400 line, 4.07 of their 4.95 distance): log max_range carries range
    "features": {"max_range": 2.0, "air_frac": 2.0, "dps_per_metal": 1.3, "trajectory_high": 1.5,
                 "weapon_velocity_low": 1.3, "has_paralyzer": 1.5, "is_builder": 2.0, "is_transport": 2.0, "is_scout": 2.0,
                 "is_commander": 2.0, "is_bomber": 2.0, "is_fighter": 1.5, "is_gunship": 1.5, "buildpower": 1.0,
                 "speed": 1.2, "radardistance": 1.3, "jamdistance": 1.3,
                 # 2026-12-10 (user: Termite should be nearest Recluse, Arbiter nearest Ambassador / Negotiator): spiders weigh 2.5 (climbing
                 # cliffs is a real trait), turn rate 0.3 (bots ~1270 vs tanks ~520: it counted bot vs tank a second time).  Stealth stays
                 # (user: "that is a real difference to consider")
                 "mc_SPIDER": 2.5, "turnrate": 0.3},
    "special_ratio": 0.6,        # special if the counterpart is not mutual, or distance / the group's median pairwise distance > this
    # fixed k per group; a group not listed picks k by silhouette (sqrt(n) +- a few).  2026-12-10, after the range bins went: t1_land 14 (best
    # silhouette 0.50: AA splits bots / vehicles / hovers, Rocketeer + Aggravator with the assault bots); t2_land 14 (0.42, flat 8-14, and 8
    # lumped 37 units incl. Fatboy / Tzar / Sumo); t3 6 (T3 never clusters well, ~0.2: one-off experimentals; 6 = no single-unit types)
    "k": {"t1_land": 14, "t2_land": 14, "t3": 6},
}


def lower_keys(v):
    if isinstance(v, dict):
        return {(k.lower() if isinstance(k, str) else k): lower_keys(x) for k, x in v.items()}
    if isinstance(v, list):
        return [lower_keys(x) for x in v]
    return v


def as_list(v):
    if isinstance(v, dict):
        return [x for _, x in sorted(v.items(), key=lambda kv: (str(type(kv[0])), kv[0]))]
    return v if isinstance(v, list) else []


def num(d, k, dflt=0.0):
    try:
        return float(d.get(k)) if d.get(k) is not None else dflt
    except (TypeError, ValueError):
        return dflt


def truthy(v):
    if isinstance(v, bool):
        return v
    if isinstance(v, (int, float)):
        return v != 0
    if isinstance(v, str):
        return v.strip().lower() in ("1", "true", "yes")
    return False


def mc_family(mc):
    mc = (mc or "").upper()
    if not mc:
        return "OTHER"
    if "UBOAT" in mc or "SUB" in mc:
        return "SUB"
    if "BOAT" in mc:
        return "BOAT"
    if "HOVER" in mc:
        return "HOVER"
    if "COMMANDER" in mc:
        return "BOT"
    if mc.startswith(("TBOT", "HTBOT")):      # all-terrain spiders (Recluse, Termite, Webber, Karganeth ...): they climb cliffs
        return "SPIDER"
    if "ATANK" in mc:
        return "ATANK"
    if "TANK" in mc:
        return "TANK"
    if mc.startswith("A") and "BOT" in mc:
        return "ABOT"
    if "BOT" in mc:
        return "BOT"
    return "OTHER"


def tier_of(d):
    cp = d.get("customparams") or {}
    try:
        return int(float(cp.get("techlevel")))
    except (TypeError, ValueError):
        pass
    sub = str(cp.get("subfolder", "")).upper()
    if "T3" in sub:
        return 3
    if "T2" in sub:
        return 2
    return 1


def domain_of(d, fam):
    if truthy(d.get("canfly")):
        return "air"
    if fam in ("BOAT", "SUB"):
        return "sea"
    return "land"


def max_default_damage(dmg):
    best = None
    for k, v in (dmg or {}).items():
        if str(k) in ("vtol", "subs"):
            continue
        try:
            x = float(v)
        except (TypeError, ValueError):
            continue
        best = x if best is None or x > best else best
    return best


def weapon_features(d):
    """DPS = damage x burst x projectiles / reload, split by what the mount can hit (onlytargetcategory / canattackground).
    Manual-fire (D-gun), shield and >= 60k 'damage' weapons are left out of DPS."""
    wd = {str(k): v for k, v in (d.get("weapondefs") or {}).items() if isinstance(v, dict)}
    mounts = [m for m in as_list(d.get("weapons")) if isinstance(m, dict)]
    pairs = []
    for m in mounts:
        w = wd.get(str(m.get("def", "")).lower())
        if w is not None:
            pairs.append((w, m))
    out = {"n_weapons": 0, "dps_ground": 0.0, "dps_air": 0.0, "max_range": 0.0, "max_aoe": 0.0, "weapon_velocity": 0.0,
           "has_paralyzer": 0, "trajectory_high": 0, "stockpile": 0, "is_bomber": 0, "hits_air_only": 0}
    for k in WEAPON_KINDS + ["other"]:
        out["wt_" + k] = 0
    n_air_only = 0
    for w, m in pairs:
        wt = str(w.get("weapontype", "")).lower()
        if wt == "shield" or truthy(w.get("commandfire")):
            continue
        out["n_weapons"] += 1
        out["wt_" + (wt if wt in WEAPON_KINDS else "other")] = 1
        dmg = w.get("damage") or {}
        dflt = max_default_damage(dmg) or 0.0
        vtol = num(dmg, "vtol", dflt) if isinstance(dmg, dict) else dflt
        reload = max(num(w, "reloadtime", 1.0), 0.05)
        shots = max(num(w, "burst", 1.0), 1.0) * max(num(w, "projectiles", 1.0), 1.0)
        # BAR mount categories: VTOL = air only; SURFACE / NOTAIR = ground only; NOTSUB / none = both
        only = set(str(m.get("onlytargetcategory", "")).lower().split())
        air_only = bool(only) and only <= {"vtol"}
        hits_air = (not only) or bool(only & {"vtol", "notsub", "all"})
        hits_ground = (not air_only) and w.get("canattackground") is not False
        if air_only:
            n_air_only += 1
        if dflt < 60000:
            if hits_ground:
                out["dps_ground"] += dflt * shots / reload
            if hits_air and vtol < 60000:
                out["dps_air"] += vtol * shots / reload
        out["max_range"] = max(out["max_range"], num(w, "range"))
        out["max_aoe"] = max(out["max_aoe"], num(w, "areaofeffect"))
        out["weapon_velocity"] = max(out["weapon_velocity"], num(w, "weaponvelocity"))
        cpw = w.get("customparams") or {}
        if truthy(w.get("paralyzer")) or str(cpw.get("damagetype", "")).lower() in ("emp", "paralyzer"):
            out["has_paralyzer"] = 1
        if truthy(w.get("hightrajectory")) or num(w, "trajectoryheight") > 0 or wt == "starburstlauncher":
            out["trajectory_high"] = 1
        if truthy(w.get("stockpile")):
            out["stockpile"] = 1
        if wt == "aircraftbomb" or (truthy(d.get("canfly")) and "bomb" in str(w.get("name", "")).lower()):
            out["is_bomber"] = 1
    if out["n_weapons"] and n_air_only == out["n_weapons"]:
        out["hits_air_only"] = 1
    return out


def unit_row(code, d, names, descs):
    cp = d.get("customparams") or {}
    fam = mc_family(d.get("movementclass"))
    row = {"code": code, "faction": code[:3], "name": names.get(code, ""), "desc": descs.get(code, ""),
           "subfolder": cp.get("subfolder", ""), "unitgroup": cp.get("unitgroup", ""),
           "movementclass": str(d.get("movementclass", "")).upper(), "family": fam,
           "tier": tier_of(d), "domain": domain_of(d, fam),
           "metalcost": num(d, "metalcost"), "energycost": num(d, "energycost"), "buildtime": num(d, "buildtime"),
           "health": num(d, "health"), "speed": num(d, "speed"), "maxacc": num(d, "maxacc"), "turnrate": num(d, "turnrate"),
           "sightdistance": num(d, "sightdistance"), "radardistance": num(d, "radardistance"),
           "sonardistance": num(d, "sonardistance"), "jamdistance": num(d, "radardistancejam"),
           "buildpower": num(d, "workertime"), "builddistance": num(d, "builddistance"),
           "cruisealtitude": num(d, "cruisealtitude"), "transportcapacity": num(d, "transportcapacity"),
           "airsightdistance": num(d, "airsightdistance"), "turnradius": num(d, "turnradius")}
    tag = UNITGROUP_TAGS.get(str(cp.get("unitgroup", "")).lower())
    for t in set(UNITGROUP_TAGS.values()):
        row["ug_" + t] = 1 if tag == t else 0
    row.update(weapon_features(d))
    canfly = truthy(d.get("canfly"))
    row["is_builder"] = 1 if truthy(d.get("builder")) and row["buildpower"] > 0 else 0
    row["is_transport"] = 1 if row["transportcapacity"] > 0 else 0
    row["is_commander"] = 1 if ("iscommander" in cp or "isdecoycommander" in cp or code in BASE_COMMANDERS) else 0
    row["is_gunship"] = 1 if canfly and truthy(d.get("hoverattack")) and row["n_weapons"] else 0
    row["is_fighter"] = 1 if canfly and (truthy(cp.get("fighter")) or row["hits_air_only"]) else 0
    row["is_scout"] = 1 if (not row["n_weapons"] and not row["is_builder"] and not row["is_transport"]) else 0
    row["cloak"] = 1 if truthy(d.get("cancloak")) else 0
    row["stealth"] = 1 if truthy(d.get("stealth")) else 0
    row["drone"] = 1 if truthy(cp.get("drone")) else 0
    row["is_rez"] = 1 if truthy(d.get("canresurrect")) else 0               # naming only (rez bots / ships)
    row["is_minelayer"] = 1 if truthy(cp.get("minesweeper")) else 0         # naming only (Groundhog, Trapper ...)
    for f in ("BOT", "ABOT", "TANK", "ATANK", "HOVER", "BOAT", "SUB", "SPIDER", "OTHER"):
        row["mc_" + f] = 1 if (fam == f and not canfly) else 0
    dps = row["dps_ground"] + row["dps_air"]
    metal = max(row["metalcost"], 1.0)
    row["dps"] = round(dps, 1)
    row["air_frac"] = round(row["dps_air"] / dps, 3) if dps > 0 else 0.0
    row["dps_per_metal"] = round(dps / metal, 4)
    row["health_per_metal"] = round(row["health"] / metal, 3)
    row["range_per_speed"] = round(row["max_range"] / max(row["speed"], 1.0), 3)
    row["weapon_velocity_low"] = 1 if 0 < row["weapon_velocity"] < 600 else 0
    for k in ("dps_ground", "dps_air"):
        row[k] = round(row[k], 1)
    return row


def group_of(row):
    t, dom = row["tier"], row["domain"]
    if t == 1:
        return "t1_" + dom
    if t == 2 and dom in ("air", "land"):
        return "t2_" + dom
    if t >= 3:
        return "t3"
    return None


# ------------------------------------------------------------------------------------------------------------------------------
# extract
# ------------------------------------------------------------------------------------------------------------------------------
def cmd_extract(a):
    from lupa import LuaRuntime
    entries = CAT.find_archive(a.bar_data)
    lua = LuaRuntime(unpack_returned_tuples=True)
    names, descs = {}, {}
    for p, h in entries.items():
        if p.lower() == "language/en/units.json":
            try:
                u = json.loads(CAT.read_pool(a.bar_data, h))["units"]
                names, descs = u.get("names", {}), u.get("descriptions", {})
            except Exception as e:  # noqa: BLE001
                print("  (no English names: %s)" % e)
    defs = {}
    for p, h in sorted(entries.items()):
        m = re.fullmatch(r"units/(?:[^/]+/)*([a-z0-9_]+)\.lua", p.lower())   # commanders sit directly in units/
        if not m:
            continue
        code = m.group(1)
        if not code.startswith(FACTIONS) or "_scav" in code:
            continue
        try:
            tbl = CAT.lua_to_py(lua.execute(CAT.read_pool(a.bar_data, h)))
            defs[code] = lower_keys(next(iter(tbl.values())))
        except Exception:  # noqa: BLE001
            continue
    buildable = set()
    for d in defs.values():
        buildable.update(str(x).lower() for x in as_list(d.get("buildoptions")))
    rows, inv_unit, inv_cp, inv_w, movecls, subs, ugroups = [], collections.Counter(), collections.Counter(), \
        collections.Counter(), collections.Counter(), collections.Counter(), collections.Counter()
    for code, d in sorted(defs.items()):
        if num(d, "speed") <= 0:
            continue
        cp = d.get("customparams") or {}
        if code not in buildable and code not in BASE_COMMANDERS:
            continue
        row = unit_row(code, d, names, descs)
        row["group"] = group_of(row)
        rows.append(row)
        inv_unit.update(d.keys())
        inv_cp.update(cp.keys())
        for w in (d.get("weapondefs") or {}).values():
            if isinstance(w, dict):
                inv_w.update(w.keys())
        movecls[row["movementclass"] or "-"] += 1
        subs[row["subfolder"]] += 1
        ugroups[row["unitgroup"] or "-"] += 1
    used = {"speed", "metalcost", "energycost", "buildtime", "health", "maxacc", "turnrate", "sightdistance",
            "radardistance", "sonardistance", "radardistancejam", "workertime", "builddistance", "cruisealtitude",
            "transportcapacity", "airsightdistance", "turnradius", "canfly", "hoverattack", "builder", "cancloak", "stealth", "movementclass", "weapondefs",
            "weapons", "customparams", "buildoptions"}
    print("Def keys on these %d mobile units not used as features (count):" % len(rows))
    print("  unit: " + ", ".join("%s %d" % kv for kv in inv_unit.most_common() if kv[0] not in used and kv[1] >= 5))
    print("  customparams: " + ", ".join("%s %d" % kv for kv in inv_cp.most_common() if kv[1] >= 3))
    print("  unitgroup values: " + ", ".join("%s %d" % kv for kv in ugroups.most_common()))
    print("  movementclass: " + ", ".join("%s %d" % kv for kv in movecls.most_common()))
    os.makedirs(OUT_DIR, exist_ok=True)
    json.dump({"source": "installed BAR archive", "n": len(rows), "units": rows}, open(FEATURES_JSON, "w"), indent=0)
    by_g = collections.Counter((r["group"] or "out of scope", r["faction"]) for r in rows)
    print("\nWrote %s: %d units" % (os.path.relpath(FEATURES_JSON, ROOT), len(rows)))
    for g in GROUPS + ("out of scope",):
        print("  %-13s " % g + "  ".join("%s %d" % (f, by_g.get((g, f), 0)) for f in FACTIONS))


# ------------------------------------------------------------------------------------------------------------------------------
# numpy models
# ------------------------------------------------------------------------------------------------------------------------------
def load_weights():
    w = json.loads(json.dumps(DEFAULT_WEIGHTS))
    if os.path.exists(WEIGHTS_JSON):
        got = json.load(open(WEIGHTS_JSON))
        w["groups"].update(got.get("groups", {}))
        w["features"].update(got.get("features", {}))
        for k in ("special_ratio", "k"):
            if k in got:
                w[k] = got[k]
    return w


def feature_vector(weights):
    return np.array([weights["groups"].get(g, 1.0) * weights["features"].get(f, 1.0) for f, _, g in FEATURES])


def raw_matrix(rows):
    cols = []
    for f, tr, _ in FEATURES:
        v = np.array([float(r.get(f, 0) or 0) for r in rows])
        cols.append(np.log1p(np.maximum(v, 0)) if tr == "log" else v)
    return np.stack(cols, axis=1)


Z_CLIP = 3.0     # a flag only 1 unit in 40 has standardises to z ~ 6; clipped, so one rare trait cannot outweigh everything else


def standardise(X):
    mu, sd = X.mean(0), X.std(0)
    sd[sd < 1e-9] = 1.0
    return np.clip((X - mu) / sd, -Z_CLIP, Z_CLIP), mu, sd


def pdist(X):
    s = (X * X).sum(1)
    return np.sqrt(np.maximum(s[:, None] + s[None, :] - 2 * X @ X.T, 0))


def kmeans(X, k, n_init=20, iters=100, seed=SEED):
    rng = np.random.default_rng(seed)
    best = (None, np.inf)
    for _ in range(n_init):
        c = [X[rng.integers(len(X))]]
        for _ in range(1, k):                          # k-means++
            d2 = np.min(((X[:, None, :] - np.array(c)[None]) ** 2).sum(-1), axis=1)
            p = d2 / d2.sum() if d2.sum() > 0 else None
            c.append(X[rng.choice(len(X), p=p)])
        c = np.array(c)
        for _ in range(iters):
            lab = np.argmin(((X[:, None, :] - c[None]) ** 2).sum(-1), axis=1)
            nc = np.array([X[lab == j].mean(0) if np.any(lab == j) else c[j] for j in range(k)])
            if np.allclose(nc, c):
                break
            c = nc
        inertia = ((X - c[lab]) ** 2).sum()
        if inertia < best[1]:
            best = (lab, inertia)
    return best[0]


def silhouette(D, lab):
    ks = np.unique(lab)
    if len(ks) < 2:
        return -1.0
    s = []
    for i in range(len(lab)):
        same = lab == lab[i]
        if same.sum() <= 1:
            s.append(0.0)
            continue
        a_ = D[i, same].sum() / (same.sum() - 1)
        b_ = min(D[i, lab == j].mean() for j in ks if j != lab[i])
        s.append((b_ - a_) / max(a_, b_, 1e-12))
    return float(np.mean(s))


def pca2(X):
    Xc = X - X.mean(0)
    u, s, vt = np.linalg.svd(Xc, full_matrices=False)
    return Xc @ vt[:2].T


def tsne2(X, perplexity=12.0, iters=800, seed=SEED):
    """t-SNE: scikit-learn's when installed, else the exact version below (van der Maaten 2008; fine for a few hundred points)."""
    n = len(X)
    perplexity = min(perplexity, max(2.0, (n - 1) / 3.0))
    try:
        from sklearn.manifold import TSNE
        return TSNE(n_components=2, perplexity=perplexity, init="pca", random_state=seed).fit_transform(X)
    except ImportError:
        pass
    D = pdist(X) ** 2
    P = np.zeros((n, n))
    target = math.log(perplexity)
    for i in range(n):
        lo, hi, beta = 0.0, np.inf, 1.0
        di = np.delete(D[i], i)
        for _ in range(60):
            p = np.exp(-di * beta)
            sp = max(p.sum(), 1e-12)
            h = math.log(sp) + beta * (di * p).sum() / sp
            if abs(h - target) < 1e-5:
                break
            if h > target:
                lo = beta
                beta = beta * 2 if hi == np.inf else (beta + hi) / 2
            else:
                hi = beta
                beta = (beta + lo) / 2
        P[i, np.arange(n) != i] = p / sp
    P = np.maximum((P + P.T) / (2 * n), 1e-12)
    rng = np.random.default_rng(seed)
    Y = rng.normal(0, 1e-4, (n, 2))
    vel, gains = np.zeros_like(Y), np.ones_like(Y)
    for it in range(iters):
        num_ = 1.0 / (1.0 + pdist(Y) ** 2)
        np.fill_diagonal(num_, 0)
        Q = np.maximum(num_ / num_.sum(), 1e-12)
        PQ = (P * (4.0 if it < 100 else 1.0)) - Q
        grad = 4 * ((PQ * num_)[:, :, None] * (Y[:, None, :] - Y[None, :, :])).sum(1)
        mom = 0.5 if it < 250 else 0.8
        gains = np.where(np.sign(grad) != np.sign(vel), gains + 0.2, gains * 0.8).clip(0.01)
        vel = mom * vel - 200.0 * gains * grad
        Y = Y + vel
        Y -= Y.mean(0)
    return Y


# ------------------------------------------------------------------------------------------------------------------------------
# naming
# ------------------------------------------------------------------------------------------------------------------------------
def auto_name(group, members):
    """A plain name from the members' profile: the dominant role, then the chassis."""
    n = len(members)
    frac = lambda k: sum(1 for m in members if m.get(k)) / n                 # noqa: E731
    avg = lambda k: sum(float(m.get(k, 0) or 0) for m in members) / n         # noqa: E731
    tier = group[:2].upper()
    dom = group[3:] or collections.Counter(m["domain"] for m in members).most_common(1)[0][0]   # t3: the members' domain
    if frac("is_commander") > 0.5:
        role = "commanders"
    elif frac("is_rez") > 0.5:
        role = "rez / repair"
    elif frac("is_minelayer") > 0.5:
        role = "mine layers"
    elif frac("is_builder") > 0.5:
        role = "constructors"
    elif frac("is_transport") > 0.5:
        role = "transports"
    elif frac("is_scout") > 0.5:
        role = "scouts / radar"
    elif frac("is_bomber") > 0.5:
        role = "bombers"
    elif frac("is_fighter") > 0.5:
        role = "fighters"
    elif frac("is_gunship") > 0.5:
        role = "gunships"
    elif frac("mc_SUB") > 0.5:
        role = "submarines"
    elif frac("wt_torpedolauncher") > 0.5:
        role = "torpedo boats"
    elif avg("air_frac") > 0.6:
        role = "anti-air"
    elif frac("has_paralyzer") > 0.5:
        role = "EMP / stun"
    elif avg("max_range") >= 900 or frac("trajectory_high") > 0.5:
        role = "artillery"
    elif avg("max_range") >= 450:
        role = "skirmishers"
    elif avg("metalcost") < 60 and avg("dps") < 60:
        role = "scouts"
    elif avg("metalcost") < 120:
        role = "light raiders"
    else:
        role = "assault"
    if dom == "land":
        fams = collections.Counter(m["family"] for m in members).most_common()
        chassis = {"BOT": "bots", "ABOT": "amphibious", "TANK": "vehicles", "ATANK": "amphibious", "HOVER": "hovers", "SPIDER": "spiders"}
        top = fams[0][0]
        tail = chassis.get(top, "") if fams[0][1] / n >= 0.75 else ""
        return "%s %s%s" % (tier, role, (" (" + tail + ")") if tail and role not in ("commanders",) else "")
    if dom == "air":
        return "%s air %s" % (tier, role)
    return "%s naval %s" % (tier, role)


def slug(s):
    s = re.sub(r"[^a-z0-9]+", "_", s.lower()).strip("_")
    return s or "type"


def seed_names(clusters):
    """Carry the hand-made names from bar-py-env's curated clusters (land combat, 2026-05-28) where members overlap."""
    if not os.path.exists(SEED_JSON):
        return
    seed = json.load(open(SEED_JSON)).get("clusters", [])
    for c in clusters:
        mem = set(c["members"])
        best, bj = None, 0.0
        for s in seed:
            ss = set(s.get("codes", []))
            j = len(mem & ss) / max(len(mem | ss), 1)
            if j > bj:
                best, bj = s, j
        if best and bj >= 0.34:
            c["seed_name"], c["seed_overlap"] = best["name"], round(bj, 2)


# ------------------------------------------------------------------------------------------------------------------------------
# fit
# ------------------------------------------------------------------------------------------------------------------------------
def explain(xw_a, xw_b, names, top=3):
    d = xw_b - xw_a
    idx = np.argsort(-np.abs(d))[:top]
    return [[names[i], round(float(d[i]), 2)] for i in idx if abs(d[i]) > 0.05]


def fit_group(gid, rows, weights, k_fixed=None):
    X, mu, sd = standardise(raw_matrix(rows))
    w = feature_vector(weights)
    Xw = X * w
    D = pdist(Xw)
    n = len(rows)
    if k_fixed:
        ks = [k_fixed]
    else:
        r = int(round(math.sqrt(n)))
        ks = list(range(max(2, r - 2), min(n - 1, r + 4) + 1))
    sil, best = [], (None, -2.0, None)
    for k in ks:
        lab = kmeans(Xw, k)
        s = silhouette(D, lab)
        sil.append([k, round(s, 3)])
        if s > best[1]:
            best = (k, s, lab)
    k, s, lab = best
    fnames = [f for f, _, _ in FEATURES]
    nn_med = float(np.median([np.sort(D[i])[1] for i in range(n)])) if n > 1 else 1.0
    units = {}
    for i, r in enumerate(rows):
        order = [j for j in np.argsort(D[i]) if j != i]
        nbrs = [[rows[j]["code"], round(float(D[i, j]), 3), explain(Xw[i], Xw[j], fnames)] for j in order[:6]]
        cps = {}
        for f in FACTIONS:
            if f == r["faction"]:
                continue
            js = [j for j in order if rows[j]["faction"] == f]
            if js:
                j = js[0]
                cps[f] = [rows[j]["code"], round(float(D[i, j]), 3), explain(Xw[i], Xw[j], fnames)]
        units[r["code"]] = {"group": gid, "cluster": "%s_%d" % (gid, int(lab[i])), "neighbors": nbrs, "counterpart": cps,
                            "pca": [round(float(v), 3) for v in pca2(Xw)[i]]}
    # mutual / special against the main pair (Armada <-> Cortex).  SPECIAL = no direct equivalent: the counterpart does not pick this
    # unit back (not mutual), or it is far on the scale of the whole group (ratio = distance / the group's median pairwise distance).
    # Mirror units are near-identical, so a median of counterpart distances is no scale: real pairs like Grunt <-> Pawn looked 5x far.
    spread = float(np.median(D[np.triu_indices(n, 1)])) if n > 1 else 1.0
    for r in rows:
        u = units[r["code"]]
        other = MAIN_PAIR.get(r["faction"])
        cp = u["counterpart"].get(other) if other else None
        if not cp:
            u["special"] = other is not None
            u["ratio"] = None
            continue
        back = units[cp[0]]["counterpart"].get(r["faction"])
        u["mutual"] = bool(back and back[0] == r["code"])
        u["ratio"] = round(cp[1] / max(spread, 1e-9), 3)
        u["special"] = (not u["mutual"]) or u["ratio"] > weights["special_ratio"]
    Y = tsne2(Xw) if n > 3 else pca2(Xw)
    P = pca2(Xw)
    for i, r in enumerate(rows):
        units[r["code"]]["tsne"] = [round(float(v), 3) for v in Y[i]]
        units[r["code"]]["pca"] = [round(float(v), 3) for v in P[i]]
    clusters = []
    for j in sorted(set(lab.tolist())):
        mem = [rows[i] for i in range(n) if lab[i] == j]
        clusters.append({"id": "%s_%d" % (gid, j), "group": gid, "members": [m["code"] for m in mem],
                         "auto_name": auto_name(gid, mem)})
    ginfo = {"n": n, "k": k, "silhouette": round(s, 3), "silhouettes": sil, "nn_median": round(nn_med, 3),
             "spread": round(spread, 3),
             "codes": [r["code"] for r in rows], "mean": [round(float(v), 5) for v in mu],
             "std": [round(float(v), 5) for v in sd], "X": [[round(float(v), 3) for v in x] for x in X]}
    return ginfo, units, clusters


def cmd_fit(a):
    rows = json.load(open(FEATURES_JSON))["units"]
    weights = load_weights()
    if not os.path.exists(WEIGHTS_JSON):
        json.dump(weights, open(WEIGHTS_JSON, "w"), indent=1)
    kfix = dict(weights.get("k", {}))
    kfix.update(dict(kv.split("=") for kv in a.k.split(",")) if a.k else {})
    groups, units, clusters = {}, {}, []
    for gid in GROUPS:
        sub = [r for r in rows if r.get("group") == gid]
        if len(sub) < 3:
            continue
        g, u, c = fit_group(gid, sub, weights, int(kfix[gid]) if gid in kfix else None)
        groups[gid], clusters = g, clusters + c
        units.update(u)
        print("%-8s n=%3d  k=%2d  silhouette %+.3f   (%s)" % (gid, g["n"], g["k"], g["silhouette"],
                                                             " ".join("k%d:%+.2f" % (k, s) for k, s in g["silhouettes"])))
    seed_names(clusters)
    used = collections.Counter()
    for c in clusters:
        c["name"] = c.get("seed_name") or c["auto_name"]
        tid = slug(c["name"])
        used[tid] += 1
        c["type_id"] = tid if used[tid] == 1 else "%s_%d" % (tid, used[tid])
    model = {"features": [{"name": f, "transform": t, "group": g} for f, t, g in FEATURES], "weights": weights,
             "groups": groups, "clusters": clusters, "units": units}
    json.dump(model, open(MODEL_JSON, "w"), separators=(",", ":"))
    print("Wrote %s" % os.path.relpath(MODEL_JSON, ROOT))
    report_clusters(model, {r["code"]: r for r in rows})


# ------------------------------------------------------------------------------------------------------------------------------
# types (curated > model), export, report
# ------------------------------------------------------------------------------------------------------------------------------
def current_types(model):
    """The curated types.json if present, else the model's clusters, as {types: [...], special: {code: why}}."""
    if os.path.exists(TYPES_JSON):
        return json.load(open(TYPES_JSON))
    special = {c: ("counterpart %s is not mutual" % u["counterpart"].get(MAIN_PAIR.get(c[:3]), ["-"])[0]
                   if not u.get("mutual") else "far counterpart (ratio %s)" % u.get("ratio")) for c, u in model["units"].items() if u.get("special")}
    return {"version": 1, "from": "model",
            "types": [{"id": c["type_id"], "name": c["name"], "group": c["group"], "members": c["members"]}
                      for c in model["clusters"]],
            "special": special, "counterparts": {}}


def lua_str_list(xs):
    return "{ " + ", ".join('"%s"' % x for x in xs) + " }"


def cmd_export(a):
    model = json.load(open(MODEL_JSON))
    rows = {r["code"]: r for r in json.load(open(FEATURES_JSON))["units"]}
    T = current_types(model)
    special = T.get("special", {})
    overrides = T.get("counterparts", {})
    cost = lambda c: rows.get(c, {}).get("metalcost", 0)                                 # noqa: E731
    lines = ["-- bar_framework/unit_types_data.lua   GENERATED by `python unit_types.py export` -- do not edit.",
             "-- Source: knowledge/unit_types/%s.  Faction-neutral unit TYPES (members per faction, cheapest first), each unit's"
             % ("types.json" if T.get("from") != "model" else "model.json (no curated types.json yet)"),
             "-- type, the special units (no counterpart: skipped), and each unit's nearest counterpart in the other faction.",
             "-- Read through bar_framework/unit_types.lua.", "return {", "    types = {"]
    type_of = {}
    for t in T["types"]:
        byf = {f: sorted([m for m in t["members"] if m.startswith(f)], key=cost) for f in FACTIONS}
        for m in t["members"]:
            type_of[m] = t["id"]
        lines.append('        %s = { name = "%s", group = "%s", arm = %s, cor = %s, leg = %s },' % (
            t["id"], t["name"].replace('"', "'"), t.get("group", ""), lua_str_list(byf["arm"]), lua_str_list(byf["cor"]),
            lua_str_list(byf["leg"])))
    lines.append("    },")
    lines.append("    type_of = {")
    for c in sorted(type_of):
        lines.append('        %s = "%s",' % (c, type_of[c]))
    lines.append("    },")
    lines.append("    special = {")
    for c in sorted(special):
        lines.append('        %s = true,   -- %s' % (c, str(special[c]).replace("\n", " ")))
    lines.append("    },")
    lines.append("    counterpart = {   -- [unit] = { arm = ..., cor = ..., leg = ... }: nearest unit of that faction (same tier / domain)")
    for c in sorted(model["units"]):
        u = model["units"][c]
        cp = dict((f, v[0]) for f, v in u["counterpart"].items())
        cp.update(overrides.get(c, {}))
        if c in special:
            cp = {f: v for f, v in cp.items() if f not in MAIN_PAIR.get(c[:3], "")}
        if cp:
            lines.append("        %s = { %s }," % (c, ", ".join('%s = "%s"' % kv for kv in sorted(cp.items()))))
    lines.append("    },")
    lines.append("}")
    open(LUA_OUT, "w", newline="\n").write("\n".join(lines) + "\n")
    print("Wrote %s: %d types, %d units, %d special" % (os.path.relpath(LUA_OUT, ROOT), len(T["types"]), len(type_of),
                                                         len(special)))


def label(rows, c):
    r = rows.get(c, {})
    return "%s (%s)" % (c, r.get("name", "")) if r.get("name") else c


def report_clusters(model, rows):
    T = current_types(model)
    special = T.get("special", {})
    for gid in GROUPS:
        ts = [t for t in T["types"] if t.get("group") == gid]
        if not ts:
            continue
        print("\n=== %s ===" % gid)
        for t in ts:
            print("  %-34s %s" % (t["name"] + ":", "  ".join(
                "%s%s" % (label(rows, m), "*" if m in special else "")
                for m in sorted(t["members"], key=lambda c: (c[:3], rows.get(c, {}).get("metalcost", 0))))))
    print("\n  * = special (no close counterpart in the other main faction)")


def report_unit(model, rows, code):
    u = model["units"].get(code)
    if not u:
        print("%s: not in the model (out of scope or unknown)" % code)
        return
    r = rows[code]
    print("\n%s  [%s, %s]  metal %d  hp %d  speed %.0f  dps %.0f (air %.2f)  range %.0f  ratio %s%s" % (
        label(rows, code), u["group"], u["cluster"], r["metalcost"], r["health"], r["speed"], r["dps"], r["air_frac"],
        r["max_range"], u.get("ratio"), "  SPECIAL" if u.get("special") else ""))
    for f, (c, d, why) in sorted(u["counterpart"].items()):
        print("  counterpart %s: %-28s d=%.2f  %s" % (f, label(rows, c), d, why))
    for c, d, why in u["neighbors"]:
        print("  neighbour     %-28s d=%.2f  %s" % (label(rows, c), d, why))


def cmd_report(a):
    model = json.load(open(MODEL_JSON))
    rows = {r["code"]: r for r in json.load(open(FEATURES_JSON))["units"]}
    if a.codes:
        for c in a.codes:
            report_unit(model, rows, c)
    else:
        report_clusters(model, rows)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)
    e = sp.add_parser("extract")
    e.add_argument("--bar-data", default=CAT.DEFAULT_DATA)
    f = sp.add_parser("fit")
    f.add_argument("--k", default="", help="fixed k per group, e.g. t1_land=9,t1_air=5 (default: best silhouette)")
    sp.add_parser("export")
    r = sp.add_parser("report")
    r.add_argument("codes", nargs="*")
    al = sp.add_parser("all")
    al.add_argument("--bar-data", default=CAT.DEFAULT_DATA)
    al.add_argument("--k", default="")
    a = ap.parse_args()
    if a.cmd == "extract":
        cmd_extract(a)
    elif a.cmd == "fit":
        cmd_fit(a)
    elif a.cmd == "export":
        cmd_export(a)
    elif a.cmd == "report":
        cmd_report(a)
    else:
        cmd_extract(a)
        cmd_fit(a)
        cmd_export(a)


if __name__ == "__main__":
    main()
