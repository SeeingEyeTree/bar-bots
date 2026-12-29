"""gamesim/core.py -- Python binding of the combat core (gamesim/core.c, through ctypes) and the def loader.

    from gamesim import core
    defs = core.Defs(version="arena")          # "current" = gamesim/defs.json as dumped; "arena" = + defs_arena_overlay.json
    sim = core.Sim(defs, seed=1)
    a = sim.spawn("corak", 0, 3000, 6000)
    sim.order(a, core.FIGHT, 6000, 6000)
    sim.step(30)
    x, z, vx, vz, hp, maxhp, alive, team, *_ = sim.unit(a)

The float layouts passed to gs_def_unit / gs_def_weapon are the U_* / W_* enums at the top of core.c: keep the two in step.
"""
import ctypes, json, math, os
from pathlib import Path

HERE = Path(__file__).resolve().parent

U = ["HP", "SPEED", "ACC", "DEC", "TURN", "RADIUS", "SIGHT", "AIRSIGHT", "RADAR", "FLY", "HOVER", "ALT", "ARMOR", "STATIC",
     "NWEAP", "COST"]
W = ["RANGE", "RELOAD", "SALVO", "SALVO_DELAY", "PROJ", "AOE", "EDGE", "SPEED", "START_SPEED", "ACCEL", "KIND", "TRACKS", "HIGH",
     "SPRAY", "ACC", "MOVACC", "CAN_AIR", "CAN_GROUND", "BAD_AIR", "BAD_GROUND", "PARA", "PARA_TIME", "HEIGHTMOD", "PREDICT_BOOST", "BEAM_FRAMES"]
UI = {k: i for i, k in enumerate(U)}
WI = {k: i for i, k in enumerate(W)}
MAXW, NARM = 6, 16
K_HITSCAN, K_BALLISTIC, K_MISSILE, K_STARBURST, K_BOMB, K_LASER, K_FLAME, K_NONE = range(8)
STOP, MOVE, FIGHT, ATTACK, PATROL = range(5)
KNOBS = ["SPRAY", "SPLASH", "SPACING", "SEP", "AIR_TURN", "GRAVITY", "FF", "STOP_FRAC", "ENGAGE_PAD", "LEAD_ERR", "LINE", "UNIT_H", "BLOCK", "AIR_PASS", "PATH_FF", "MUZZLE", "BEAM_SPREAD", "SIDESTEP", "EMP_DECLINE", "LOS_EVERY", "AIR_HIT", "BADAIR_HIT"]
KIND = {"BeamLaser": K_HITSCAN, "LightningCannon": K_HITSCAN, "Rifle": K_HITSCAN, "Melee": K_HITSCAN,
        "Cannon": K_BALLISTIC, "EmgCannon": K_BALLISTIC, "MissileLauncher": K_MISSILE, "StarburstLauncher": K_STARBURST,
        "AircraftBomb": K_BOMB, "LaserCannon": K_LASER, "Flame": K_FLAME, "TorpedoLauncher": K_NONE, "DGun": K_NONE,
        "Shield": K_NONE}


def weapon_flags(w):
    """(can_air, can_ground, bad_air, bad_ground) from a unit weapon's onlyTargets / badTargets (the referee's rule for air)."""
    d = w["def"]
    only, bad = w.get("onlyTargets") or {}, w.get("badTargets") or {}
    if only.get("vtol") and not only.get("all"):
        can_air, can_ground = True, False
    else:
        can_air = not (only.get("surface") or only.get("notair") or set(only) == {"empable"})
        can_ground = True
    if d["type"] in ("AircraftBomb", "TorpedoLauncher"):
        can_air = False
    return can_air, can_ground, bool(bad.get("vtol")), bool(bad.get("notair") or bad.get("surface"))


class Defs:
    """Unit defs by name -> core arrays.  version "arena" applies defs_arena_overlay.json (BAR test-31620, the arena's game)."""

    def __init__(self, version="current", path=None):
        data = json.load(open(path or HERE / "defs.json", encoding="utf-8"))
        self.game = data.get("game")
        self.armor = {int(k): v for k, v in data["armor"].items()}
        self.units = data["units"]
        self.version = version
        self.overlay = {}
        if version == "arena":
            ov = json.load(open(HERE / "defs_arena_overlay.json", encoding="utf-8"))
            self.overlay = ov["units"]
            self.game = ov["from"]
        self.names = sorted(self.units)
        self.id = {n: i for i, n in enumerate(self.names)}
        self._cache = {}

    def get(self, name):
        """The def with the overlay applied (a copy)."""
        u = json.loads(json.dumps(self.units[name]))
        ov = self.overlay.get(name)
        if ov:
            for k, v in ov.items():
                if k != "weapons":
                    u[k] = v
            for w in u["weapons"]:
                c = ov.get("weapons", {}).get(w["def"]["name"])
                if c:
                    for k, v in c.items():
                        if k == "dmg_scale":
                            w["def"]["damages"] = {a: (x * v if isinstance(x, (int, float)) and a in self.armor.values() else x)
                                                   for a, x in w["def"]["damages"].items()}
                        else:
                            w["def"][k] = v
        return u

    def arrays(self, name):
        """(unit floats, [(weapon floats, damage floats)], info) for the core."""
        if name in self._cache:
            return self._cache[name]
        u = self.get(name)
        uf = [0.0] * len(U)
        uf[UI["HP"]] = u["health"]
        uf[UI["SPEED"]] = u["speed"] / 30.0
        uf[UI["ACC"]] = u.get("maxAcc", 0.1)
        uf[UI["DEC"]] = u.get("maxDec", 0.2)
        uf[UI["TURN"]] = u.get("turnRate", 0) * 2 * math.pi / 65536.0
        uf[UI["RADIUS"]] = u.get("radius", 16)
        uf[UI["SIGHT"]] = u.get("sightDistance", 0)
        uf[UI["AIRSIGHT"]] = u.get("airSightDistance", 0)
        uf[UI["RADAR"]] = u.get("radarDistance", 0)
        uf[UI["FLY"]] = 1.0 if u.get("canFly") else 0.0
        uf[UI["HOVER"]] = 1.0 if u.get("hoverAttack") else 0.0
        uf[UI["ALT"]] = u.get("cruiseAltitude", 0) if u.get("canFly") else 0
        uf[UI["ARMOR"]] = u.get("armorType", 0)
        uf[UI["STATIC"]] = 0.0 if (u.get("canMove") and u.get("speed", 0) > 0) else 1.0
        uf[UI["COST"]] = u.get("metalCost", 0) + u.get("energyCost", 0) / 70.0
        ws = []
        info = {"name": name, "air": bool(u.get("canFly")), "static": uf[UI["STATIC"]] > 0, "range": 0.0,
                "hurts_air": False, "hurts_ground": False, "xsize": u.get("xsize", 2), "zsize": u.get("zsize", 2),
                "cost": uf[UI["COST"]], "hp": u["health"]}
        for w in u["weapons"]:
            d = w["def"]
            info["range"] = max(info["range"], d.get("range", 0))       # every weapon, as the referee's SideRange
            kind = KIND.get(d["type"], K_BALLISTIC)
            dm = d.get("damages", {})
            dmg = [0.0] * NARM
            for idx, an in self.armor.items():
                if idx < NARM:
                    dmg[idx] = float(dm.get(an, dm.get("default", 0)))
            if kind == K_NONE or max(dmg) <= 0 or d.get("manualFire") or len(ws) >= MAXW:
                continue
            can_air, can_ground, bad_air, bad_ground = weapon_flags(w)
            wf = [0.0] * len(W)
            wf[WI["RANGE"]] = d.get("range", 0)
            wf[WI["RELOAD"]] = max(1.0, d.get("reload", 1) * 30)
            wf[WI["SALVO"]] = d.get("salvoSize", 1)
            wf[WI["SALVO_DELAY"]] = d.get("salvoDelay", 0) * 30
            wf[WI["PROJ"]] = d.get("projectiles", 1)
            wf[WI["AOE"]] = d.get("damageAreaOfEffect", 0)         # already a radius: the engine halves areaOfEffect (spy EMP: 180, the engine test)
            wf[WI["EDGE"]] = d.get("edgeEffectiveness", 0)
            wf[WI["SPEED"]] = d.get("projectilespeed", 10)
            wf[WI["START_SPEED"]] = d.get("startvelocity", 0)
            wf[WI["ACCEL"]] = d.get("weaponacceleration", 0)
            wf[WI["KIND"]] = kind
            wf[WI["TRACKS"]] = 1.0 if d.get("tracks") else 0.0
            wf[WI["HIGH"]] = d.get("highTrajectory", 2)
            wf[WI["SPRAY"]] = d.get("sprayAngle", 0)
            wf[WI["ACC"]] = d.get("accuracy", 0)
            wf[WI["MOVACC"]] = d.get("movingAccuracy", d.get("accuracy", 0))
            wf[WI["CAN_AIR"]] = 1.0 if can_air else 0.0
            wf[WI["CAN_GROUND"]] = 1.0 if can_ground else 0.0
            wf[WI["BAD_AIR"]] = 1.0 if bad_air else 0.0
            wf[WI["BAD_GROUND"]] = 1.0 if bad_ground else 0.0
            wf[WI["PARA"]] = 1.0 if d.get("paralyzer") else 0.0
            wf[WI["PARA_TIME"]] = dm.get("paralyzeDamageTime", 0)
            wf[WI["HEIGHTMOD"]] = d.get("heightMod", 0.2)
            wf[WI["PREDICT_BOOST"]] = d.get("predictBoost", 0)
            wf[WI["BEAM_FRAMES"]] = max(1, round(d.get("beamtime", 0) * 30)) if kind == K_HITSCAN else 1
            ws.append((wf, dmg))
            info["hurts_air"] |= can_air
            info["hurts_ground"] |= can_ground
        uf[UI["NWEAP"]] = len(ws)
        info["armed"] = bool(ws)
        # death (0) and self-destruct (1) explosions: radius, edge, paralyzer, paralyzeTime + damage per armour class
        ex = []
        for key in ("deathExplosionDef", "selfDExplosionDef"):
            e = u.get(key) or {}
            dm = e.get("damages", {})
            dmg = [0.0] * NARM
            for idx, an in self.armor.items():
                if idx < NARM:
                    dmg[idx] = float(dm.get(an, dm.get("default", 0)))
            ex.append(([e.get("damageAreaOfEffect", 0), e.get("edgeEffectiveness", 0), 1.0 if e.get("paralyzer") else 0.0,
                        float(dm.get("paralyzeDamageTime", 0))], dmg))
        info["ex"] = ex
        self._cache[name] = (uf, ws, info)
        return self._cache[name]

    def table(self):
        """Every def as plain lists for the Lua game runner: {name: {"id", "u", "w": [[wf, dmg]], "ex": [[p, dmg], [p, dmg]]}}."""
        out = {}
        for name in self.names:
            uf, ws, info = self.arrays(name)
            out[name] = {"id": self.id[name], "u": uf, "w": [[wf, dmg] for wf, dmg in ws], "ex": [[p, d] for p, d in info["ex"]]}
        return out

    def info(self, name):
        return self.arrays(name)[2]


_LIB = None


def lib():
    global _LIB
    if _LIB is None:
        import importlib.util
        spec = importlib.util.spec_from_file_location("gamesim_build", HERE / "build.py")
        b = importlib.util.module_from_spec(spec); spec.loader.exec_module(b)
        _LIB = ctypes.CDLL(str(b.build()))
        F, I, P = ctypes.c_float, ctypes.c_int, ctypes.POINTER(ctypes.c_float)
        IP = ctypes.POINTER(ctypes.c_int)
        sig = {"gs_reset": ([ctypes.c_uint32, I, I], None), "gs_knob": ([I, F], None), "gs_get_knob": ([I], F),
               "gs_def_unit": ([I, P], None), "gs_def_weapon": ([I, I, P, P], None),
               "gs_spawn": ([I, I, F, F, F], I), "gs_order": ([I, I, F, F, I], None), "gs_states": ([I, I, I], None),
               "gs_kill": ([I], None), "gs_unit": ([I, P], None), "gs_count": ([], I), "gs_frame": ([], I),
               "gs_team_dealt": ([I], F), "gs_team_stat": ([I, I], F), "gs_def_explosion": ([I, I, P, P], None), "gs_deaths": ([IP, IP, I], I), "gs_step": ([I], None)}
        for name, (args, res) in sig.items():
            f = getattr(_LIB, name)
            f.argtypes, f.restype = args, res
    return _LIB


def farr(v):
    return (ctypes.c_float * len(v))(*v)


class Sim:
    """One combat world (the core is a single global world: one Sim at a time per process)."""

    def __init__(self, defs, seed=1, size=12288, knobs=None):
        self.L, self.defs = lib(), defs
        self.L.gs_reset(seed, size, size)
        for k, v in (knobs or {}).items():
            self.L.gs_knob(KNOBS.index(k), float(v))
        self.loaded = set()
        self.slot_def = []
        self._o = (ctypes.c_float * 16)()

    def load(self, name):
        if name in self.loaded:
            return
        uf, ws, _ = self.defs.arrays(name)
        i = self.defs.id[name]
        self.L.gs_def_unit(i, farr(uf))
        for k, (wf, dmg) in enumerate(ws):
            self.L.gs_def_weapon(i, k, farr(wf), farr(dmg))
        for k, (p, dmg) in enumerate(self.defs.arrays(name)[2]["ex"]):
            self.L.gs_def_explosion(i, k, farr(p), farr(dmg))
        self.loaded.add(name)

    def spawn(self, name, team, x, z, heading=0.0):
        self.load(name)
        s = self.L.gs_spawn(self.defs.id[name], team, x, z, heading)
        self.slot_def.append(name)
        return s

    def order(self, slot, cmd, x=0.0, z=0.0, target=-1):
        self.L.gs_order(slot, cmd, x, z, target)

    def states(self, slot, fire=-1, move=-1):
        self.L.gs_states(slot, fire, move)

    def step(self, frames=1):
        self.L.gs_step(frames)

    def unit(self, slot):
        self.L.gs_unit(slot, self._o)
        return list(self._o[:14])

    def frame(self):
        return self.L.gs_frame()
