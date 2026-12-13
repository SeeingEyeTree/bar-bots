"""game_sim.py -- a stripped-down BAR that plays fights and whole bot-vs-bot games fast.  Plan: knowledge/game_sim.md.

    python game_sim.py run --bot1 CORE_v5 --bot2 CORE_T1G --seeds 1-4 --minutes 20      # games: result.json per seed
    python game_sim.py run --bot1 CORE_v5 --bot2 CORE_v5 --set1 heavy_push.ONE_GROUP=false --seeds 1-8

`run` plays the two bots' real widgets (every .lua in the folder, as the harness loads them, plus the headless stats widget
and the stats tracker) in ecosim/game_runner.lua: eco_sim's economy + gamesim/core.c's combat, LOS and radar.  Each seed
writes <out>/s<N>/team0.log, team1.log and result.json in bot_testing.py's MatchResult shape (bot_score.py, match_summary.py,
find_weakness.py read it).  Spawns: the real games' "close" preset (bot_testing.CLOSE_STARTPOS); --start far / "x0,z0;x1,z1".

    python game_sim.py arena                         # replay every level-1 arena duel in the core, compare with the real engine
    python game_sim.py arena --kinds duel,mixed --limit 300 --knob SPRAY=1.2 --knob SPLASH=0.8
    python game_sim.py arena --pairs corak:corstorm  # only these unit pairs (either side)
    python game_sim.py arena --save runs_gamesim/x.json

`arena` reads the real fights in knowledge/combat/arena_results.jsonl (combat_arena.py, BAR test-31620), sets each one up the
way combat_arena/referee.lua does (sides sep = min(3600, longest weapon + 600) apart, one /give block per unit type, 2 s settle,
FIGHT at the enemy's centre re-issued every 3 s, end on a side dead / nobody can hurt anybody / 180 s), runs it in
gamesim/core.c with the arena's defs (`Defs("arena")`), and reports: winner agreement, the winner's surviving value (hp-weighted,
as the referee's hpcost1) sim vs real, fight time, the worst unit pairs, and the per-unit strength order.
"""
import argparse, json, math, os, statistics, sys, time
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "gamesim"))
import core  # noqa: E402

RESULTS = ROOT / "knowledge" / "combat" / "arena_results.jsonl"
STATS = ROOT / "knowledge" / "combat" / "unit_stats.json"
CX = CZ = 6144.0
SETTLE_F, ORDER_EVERY, FIGHT_S = 60, 90, 180

_DEFS, _MEQ, _KNOBS = None, None, None


def _init(version, knobs):
    global _DEFS, _MEQ, _KNOBS
    _DEFS = core.Defs(version)
    _MEQ = {n: s.get("meq", s["cost"]) for n, s in json.load(open(STATS)).items()}
    _KNOBS = knobs


def cost(name):
    if name in _MEQ:
        return _MEQ[name]
    return _DEFS.info(name)["cost"]


def give(sim, name, n, team, x, z, heading):
    """The cheat /give block: a square of n units, one footprint apart (Spring's give command)."""
    inf = _DEFS.info(name)
    sq = max(1, math.ceil(math.sqrt(n)))
    dx, dz = inf["xsize"] * 8.0, inf["zsize"] * 8.0
    x0, z0 = x - sq * dx / 2 + dx / 2, z - sq * dz / 2 + dz / 2
    out = []
    for k in range(n):
        out.append(sim.spawn(name, team, x0 + (k % sq) * dx, z0 + (k // sq) * dz, heading))
    return out


def give_side(sim, comp, team, x, heading):
    names = sorted(comp)
    slots = []
    for i, name in enumerate(names):
        off = (i + 1 - (len(names) + 1) / 2) * 500
        slots += give(sim, name, comp[name], team, x, CZ + off, heading)
    return slots


def any_hurts(frm, to):
    hit_a = any(_DEFS.info(n)["hurts_air"] for n in frm)
    hit_g = any(_DEFS.info(n)["hurts_ground"] for n in frm)
    has_a = any(_DEFS.info(n)["air"] for n in to)
    has_g = any(not _DEFS.info(n)["air"] for n in to)
    return (hit_a and has_a) or (hit_g and has_g)


def fight(row):
    """Run one arena row in the core; returns the sim's version of the row's outcome."""
    seed = (abs(hash(row["id"])) % 2147483646) + 1 if False else (sum(ord(c) * (i + 1) for i, c in enumerate(row["id"])) % 2147483646) + 1
    sim = core.Sim(_DEFS, seed=seed, knobs=_KNOBS)
    ca, cb = row["a"]["units"], row["b"]["units"]
    rng = max([_DEFS.info(n)["range"] for n in list(ca) + list(cb)] or [0])
    sep = min(3600.0, rng + 600.0)
    d = 1 if row.get("west", True) else -1
    ax, bx = CX - d * sep / 2, CX + d * sep / 2
    side = {}
    for s in give_side(sim, ca, 0, ax, 0.0 if d == 1 else math.pi):
        side[s] = "a"
    for s in give_side(sim, cb, 1, bx, math.pi if d == 1 else 0.0):
        side[s] = "b"
    sim.step(SETTLE_F)
    for s in side:
        sim.states(s, 2, 2)

    def alive_list():
        out = {"a": [], "b": []}
        for s, sd in side.items():
            u = sim.unit(s)
            if u[6] > 0:
                out[sd].append((s, u))
        return out

    def orders(al):
        for sd, foe in (("a", "b"), ("b", "a")):
            if not al[foe]:
                continue
            fx = sum(u[0] for _, u in al[foe]) / len(al[foe])
            fz = sum(u[1] for _, u in al[foe]) / len(al[foe])
            for s, u in al[sd]:
                inf = _DEFS.info(sim.slot_def[s])
                if not inf["static"] and inf["armed"]:
                    sim.order(s, core.FIGHT, fx, fz)

    al = alive_list()
    orders(al)
    f, reason = 0, None
    while True:
        sim.step(30)
        f += 30
        al = alive_list()
        na = [sim.slot_def[s] for s, _ in al["a"]]
        nb = [sim.slot_def[s] for s, _ in al["b"]]
        if not na:
            reason = "a_dead"
        elif not nb:
            reason = "b_dead"
        elif not any_hurts(na, nb) and not any_hurts(nb, na):
            reason = "stalemate"
        elif f >= FIGHT_S * 30:
            reason = "timeout"
        if reason:
            break
        if f % ORDER_EVERY == 0:
            orders(al)
    out = {"id": row["id"], "reason": reason, "secs": f / 30.0}
    for sd in ("a", "b"):
        comp = row[sd]["units"]
        cost0 = sum(cost(n) * c for n, c in comp.items())
        cost1 = hpcost1 = 0.0
        alive = defaultdict(int)
        for s, u in al[sd]:
            n = sim.slot_def[s]
            alive[n] += 1
            cost1 += cost(n)
            hpcost1 += cost(n) * max(0.0, u[4] / u[5])
        out[sd] = {"cost0": cost0, "cost1": cost1, "hpcost1": hpcost1, "alive": dict(alive),
                   "dmg_dealt": sim.L.gs_team_dealt(0 if sd == "a" else 1)}
    return out


def fight_batch(rows):
    return [fight(r) for r in rows]


def fight_batch_k(arg):
    """(rows, knobs): a batch under its own knobs (fit)."""
    global _KNOBS
    rows, _KNOBS = arg
    return [fight(r) for r in rows]


def score(rows, sims):
    """(winner agreement, strength Spearman) without printing."""
    by = {r["id"]: r for r in rows}
    pairs = [(by[s["id"]], s) for s in sims if s["id"] in by]
    agree = sum(1 for r, s in pairs if winner(r) == winner(s)) / max(1, len(pairs))
    sc_r, sc_s = defaultdict(list), defaultdict(list)
    for r, s in pairs:
        if len(r["a"]["units"]) != 1 or len(r["b"]["units"]) != 1:
            continue
        na, nb = next(iter(r["a"]["units"])), next(iter(r["b"]["units"]))
        sc_r[na].append(frac(r, "a") - frac(r, "b")); sc_r[nb].append(frac(r, "b") - frac(r, "a"))
        sc_s[na].append(frac(s, "a") - frac(s, "b")); sc_s[nb].append(frac(s, "b") - frac(s, "a"))
    names = sorted(k for k in sc_r if len(sc_r[k]) >= 3)
    rho = spearman([statistics.mean(sc_r[k]) for k in names], [statistics.mean(sc_s[k]) for k in names]) if len(names) >= 3 else 0
    return agree, rho


def load_rows(kinds, level):
    rows = []
    for line in open(RESULTS, encoding="utf-8"):
        r = json.loads(line)
        if r.get("kind") in kinds and r.get("level") == level:
            rows.append(r)
    return rows


def cmd_fit(a):
    """Coordinate descent over a few knobs on half the fights (even ids), scored on the other half (held out)."""
    rows = load_rows(set(a.kinds.split(",")), a.level)
    train, test = rows[0::2], rows[1::2]          # alternate rows (ids all end in even numbers)
    core.lib()
    grid = {}
    for spec in a.knobs.split(","):
        k, vals = spec.split("=")
        grid[k.upper()] = [float(v) for v in vals.split("/")]
    best = {}
    with ProcessPoolExecutor(a.jobs, initializer=_init, initargs=(a.defs, {})) as ex:
        def run(rs, knobs):
            chunks = [(rs[i::a.jobs], knobs) for i in range(a.jobs)]
            return [s for part in ex.map(fight_batch_k, chunks) for s in part]

        def obj(knobs):
            ag, rho = score(train, run(train, knobs))
            return ag + 0.05 * rho, ag, rho
        cur = obj(best)
        print(f"start (defaults): train agreement {cur[1]:.1%}, Spearman {cur[2]:.2f}")
        for rnd in range(a.rounds):
            for k, vals in grid.items():
                for v in vals:
                    trial = dict(best, **{k: v})
                    res = obj(trial)
                    mark = ""
                    if res[0] > cur[0] + 1e-9:
                        best, cur, mark = trial, res, "  <- kept"
                    print(f"  round {rnd + 1} {k}={v:g}: train {res[1]:.1%} rho {res[2]:.2f}{mark}", flush=True)
        ag0, rho0 = score(test, run(test, {}))
        ag1, rho1 = score(test, run(test, best))
    print(f"best knobs {best}")
    print(f"held-out half ({len(test)} fights): defaults {ag0:.1%} / rho {rho0:.2f}  ->  fitted {ag1:.1%} / rho {rho1:.2f}")


def winner(r):
    a, b = r["a"]["hpcost1"], r["b"]["hpcost1"]
    if a <= 0 and b <= 0:
        return "-"
    return "a" if a > b else "b"


def frac(r, sd):
    c0 = r[sd]["cost0"]
    return r[sd]["hpcost1"] / c0 if c0 > 0 else 0.0


def pair_key(row):
    a, b = "+".join(sorted(row["a"]["units"])), "+".join(sorted(row["b"]["units"]))
    return tuple(sorted((a, b)))


def spearman(xs, ys):
    def rank(v):
        o = sorted(range(len(v)), key=lambda i: v[i])
        r = [0.0] * len(v)
        for k, i in enumerate(o):
            r[i] = k
        return r
    rx, ry = rank(xs), rank(ys)
    n = len(xs)
    mx, my = sum(rx) / n, sum(ry) / n
    num = sum((a - mx) * (b - my) for a, b in zip(rx, ry))
    den = math.sqrt(sum((a - mx) ** 2 for a in rx) * sum((b - my) ** 2 for b in ry))
    return num / den if den else 0.0


def report(real, sim, show=15):
    by = {r["id"]: r for r in real}
    pairs = [(by[s["id"]], s) for s in sim if s["id"] in by]
    n = len(pairs)
    agree = sum(1 for r, s in pairs if winner(r) == winner(s))
    decided = [(r, s) for r, s in pairs if r["reason"] in ("a_dead", "b_dead")]
    agree_d = sum(1 for r, s in decided if winner(r) == winner(s))
    # the winner's surviving value (fraction of its starting value, hp-weighted), sim vs real, on fights both call the same way
    errs, rel = [], []
    for r, s in pairs:
        w = winner(r)
        if w in ("a", "b") and winner(s) == w:
            fr, fs = frac(r, w), frac(s, w)
            errs.append(abs(fs - fr))
            if fr > 0.05:
                rel.append(abs(fs - fr) / fr)
    t_real = [r["secs"] for r, s in decided]
    t_sim = [s["secs"] for r, s in decided]
    print(f"\n{n} fights compared ({len(decided)} decided by a side dying in the real engine)")
    print(f"  winner agreement        {agree / max(1, n):.1%}   (decided fights: {agree_d / max(1, len(decided)):.1%})")
    if errs:
        within = sum(1 for e in rel if e <= 0.25) / max(1, len(rel))
        print(f"  winner's survivors      median |sim - real| {statistics.median(errs):.3f} of starting value; "
              f"within 25%: {within:.1%} of {len(rel)}")
    if t_real:
        ratio = [b / a for a, b in zip(t_real, t_sim) if a > 0]
        print(f"  fight time (decided)    median real {statistics.median(t_real):.1f} s, sim {statistics.median(t_sim):.1f} s, "
              f"median sim/real {statistics.median(ratio):.2f}")
    reasons = defaultdict(lambda: [0, 0])
    for r, s in pairs:
        reasons[r["reason"]][0] += 1
        reasons[s["reason"]][1] += 1
    print("  end reasons (real / sim): " + ", ".join(f"{k} {v[0]}/{v[1]}" for k, v in sorted(reasons.items())))
    # per pair: share of fights the sim calls the same way
    pk = defaultdict(list)
    for r, s in pairs:
        pk[pair_key(r)].append(winner(r) == winner(s))
    worst = sorted(pk.items(), key=lambda kv: (sum(kv[1]) / len(kv[1]), -len(kv[1])))
    print(f"  worst unit pairs (agreement, fights):")
    for k, v in worst[:show]:
        print(f"    {k[0]:>12s} v {k[1]:<12s} {sum(v) / len(v):.0%} of {len(v)}")
    # strength order: per unit, its mean (own survivors - foe survivors) over its duels, real vs sim
    sc_r, sc_s = defaultdict(list), defaultdict(list)
    for r, s in pairs:
        if len(r["a"]["units"]) != 1 or len(r["b"]["units"]) != 1:
            continue
        na, nb = next(iter(r["a"]["units"])), next(iter(r["b"]["units"]))
        sc_r[na].append(frac(r, "a") - frac(r, "b")); sc_r[nb].append(frac(r, "b") - frac(r, "a"))
        sc_s[na].append(frac(s, "a") - frac(s, "b")); sc_s[nb].append(frac(s, "b") - frac(s, "a"))
    names = sorted(k for k in sc_r if len(sc_r[k]) >= 3)
    if len(names) >= 3:
        xr = [statistics.mean(sc_r[k]) for k in names]
        xs = [statistics.mean(sc_s[k]) for k in names]
        print(f"  strength order          Spearman {spearman(xr, xs):.2f} over {len(names)} units")
        order = sorted(range(len(names)), key=lambda i: -xr[i])
        print("    unit          real    sim")
        for i in order:
            print(f"    {names[i]:<12s} {xr[i]:+.2f}  {xs[i]:+.2f}")
    return {"n": n, "agree": agree / max(1, n), "agree_decided": agree_d / max(1, len(decided)),
            "surv_med_err": statistics.median(errs) if errs else None}


# ── games ────────────────────────────────────────────────────────────────────

def _lua_table(lua, v):
    if isinstance(v, dict):
        t = lua.table()
        for k, x in v.items():
            t[k] = _lua_table(lua, x)
        return t
    if isinstance(v, (list, tuple)):
        t = lua.table()
        for i, x in enumerate(v, 1):
            t[i] = _lua_table(lua, x)
        return t
    return v


def _parse_set(items):
    """module.KEY=value (JSON value, else the string) -> {module: {KEY: value}}."""
    out = {}
    for kv in items or []:
        k, v = kv.split("=", 1)
        mod, key = k.split(".", 1)
        try:
            v = json.loads(v)
        except ValueError:
            pass
        out.setdefault(mod, {})[key] = v
    return out


def game(cfg):
    """One game in this process.  cfg: bot1, bot2, seed, minutes, set1, set2, knobs, start, out.  Writes the logs + result.json."""
    import lupa.luajit21 as L
    import bot_testing as bt
    import repo_layout as RL
    t0 = time.time()
    root = str(ROOT).replace("\\", "/") + "/"
    end_frame = int(cfg["minutes"] * 1800)
    stats_src = (bt.STATS_WIDGET.replace("__ADJ_SECS__", "1e9").replace("__END_FRAME__", str(end_frame))
                 .replace("__ECO_WEIGHT__", "60").replace("__QUIT_AFTER_END__", "false"))
    tracker = (ROOT / "metalbot_stats_tracker.lua").read_text(encoding="utf-8")
    widgets, names = {}, {}
    for team, spec in ((0, cfg["bot1"]), (1, cfg["bot2"])):
        d = ROOT / RL.resolve_bot(spec)
        names[team] = d.name
        ws = [{"name": "headless_stats.lua", "src": stats_src}, {"name": "metalbot_stats_tracker.lua", "src": tracker}]
        for f in sorted(d.glob("*.lua")):
            ws.append({"name": f"{RL.resolve_bot(spec)}/{f.name}", "src": f.read_text(encoding="utf-8")})
        widgets[team] = ws
    start = cfg.get("start") or "close"
    sp = {"close": bt.CLOSE_STARTPOS, "far": bt.FAR_STARTPOS}.get(start, start)
    (x0, z0), (x1, z1) = [tuple(float(v) for v in p.split(",")) for p in sp.split(";")]
    defs = core.Defs("current")
    lua = L.LuaRuntime(unpack_returned_tuples=True)
    run = lua.execute(f'return dofile("{root}ecosim/game_runner.lua")')
    args = {"root": root, "dll": str(core.lib()._name).replace("\\", "/"), "bots": {0: names[0], 1: names[1]},
            "widgets": widgets, "end_frame": end_frame, "seed": cfg["seed"], "defs": defs.table(),
            "set": {0: cfg.get("set1") or {}, 1: cfg.get("set2") or {}}, "knobs": cfg.get("knobs") or {},
            "start": [[x0, z0], [x1, z1]]}
    cur = ROOT / "gamesim" / "unitdefs_current.lua"          # the bots' UnitDefs from today's BAR (eco_sim.py defs <real result> --out ...)
    if cfg.get("unitdefs", "current") == "current" and cur.exists():
        args["unitdefs"] = str(cur).replace("\\", "/")
    import eco_sim
    res = eco_sim.lua2py(run(_lua_table(lua, args)))
    wall = time.time() - t0
    # per-team logs in the infolog's line format (the harness parsers read them)
    p = {0: [], 1: []}
    for fr, line in res.get("log", []):
        s_ = f"[t=00:00:00.000000][f={int(fr):07d}] {line}"
        if line.startswith("<T0> "):
            p[0].append(s_)
        elif line.startswith("<T1> "):
            p[1].append(s_)
        else:
            p[0].append(s_); p[1].append(s_)
    out = Path(cfg["out"])
    out.mkdir(parents=True, exist_ok=True)
    texts = {t: "\n".join(p[t]) + "\n" for t in (0, 1)}
    for t in (0, 1):
        (out / f"team{t}.log").write_text(texts[t], encoding="utf-8")
    r = bt._parse_logs(texts[0], texts[1], names[0], names[1], wall)
    d = r.to_dict()
    d["game_sim"] = {"seed": cfg["seed"], "minutes": cfg["minutes"], "over": res.get("over"), "last_frame": res.get("last_frame"),
                     "prof": res.get("prof"), "errors": res.get("errors"), "missing": res.get("missing"),
                     "timeline": res.get("timeline"), "stat": res.get("stat"), "set1": cfg.get("set1"), "set2": cfg.get("set2"), "knobs": cfg.get("knobs")}
    (out / "result.json").write_text(json.dumps(d, indent=1), encoding="utf-8")
    pf = d.get("phi_final") or {}
    return {"seed": cfg["seed"], "winner": d.get("winner"), "method": d.get("winner_method"), "wall": round(wall, 1),
            "frames": res.get("last_frame"), "errors": len(res.get("errors") or []),
            "phi": [pf.get("phi0"), pf.get("phi1")] if pf else None, "out": str(out), "stat": res.get("stat")}


def _game_job(cfg):
    try:
        return game(cfg)
    except Exception as ex:
        import traceback
        return {"seed": cfg["seed"], "crash": repr(ex), "trace": traceback.format_exc()[-3000:]}


def seeds_of(spec):
    out = []
    for part in str(spec).split(","):
        if "-" in part:
            a, b = part.split("-"); out += list(range(int(a), int(b) + 1))
        else:
            out.append(int(part))
    return out


def cmd_run(a):
    knobs = {}
    for kv in a.knob or []:
        k, v = kv.split("="); knobs[k.upper()] = float(v)
    core.lib()
    tag = a.tag or f"{Path(a.bot1).name}_vs_{Path(a.bot2).name}"
    base = ROOT / "gamesim" / "runs" / tag
    cfgs = [{"bot1": a.bot1, "bot2": a.bot2, "seed": s, "minutes": a.minutes, "set1": _parse_set(a.set1), "set2": _parse_set(a.set2),
             "knobs": knobs, "start": a.start, "unitdefs": a.unitdefs, "out": str(base / f"s{s}")} for s in seeds_of(a.seeds)]
    print(f"{len(cfgs)} game(s): {a.bot1} v {a.bot2}, {a.minutes} min -> {base}")
    t0 = time.time()
    if len(cfgs) == 1 or a.jobs <= 1:
        rows = [_game_job(c) for c in cfgs]
    else:
        with ProcessPoolExecutor(min(a.jobs, len(cfgs))) as ex:
            rows = list(ex.map(_game_job, cfgs))
    for r in rows:
        if "crash" in r:
            print(f"  seed {r['seed']}: CRASH {r['crash']}\n{r['trace']}")
        else:
            print(f"  seed {r['seed']}: winner {r['winner']} ({r['method']})  phi {r['phi']}  frames {r['frames']}  "
                  f"Lua errors {r['errors']}  {r['wall']} s")
            for t in ("0", "1"):
                st = (r.get("stat") or {}).get(t) or (r.get("stat") or {}).get(int(t)) or {}
                if st:
                    print(f"      team {t}: lifts {st.get('lifts')} (enemy {st.get('enemy_lifts')}), cargo lost {st.get('cargo_lost')}, "
                          f"EMP hits {st.get('para_hits')}, units stunned {st.get('stuns')} (killed while stunned {st.get('stunned_kills')})")
    print(f"all done in {time.time() - t0:.0f} s")


def cmd_arena(a):
    knobs = {}
    for kv in a.knob or []:
        k, v = kv.split("=")
        knobs[k.upper()] = float(v)
    kinds = set(a.kinds.split(","))
    rows = []
    for line in open(RESULTS, encoding="utf-8"):
        r = json.loads(line)
        if r.get("kind") in kinds and r.get("level") == a.level:
            rows.append(r)
    if a.pairs:
        want = [tuple(sorted(p.split(":"))) for p in a.pairs.split(",")]
        rows = [r for r in rows if pair_key(r) in want]
    if a.unit:
        rows = [r for r in rows if a.unit in r["a"]["units"] or a.unit in r["b"]["units"]]
    if a.limit:
        step = max(1, len(rows) // a.limit)
        rows = rows[::step][: a.limit]
    print(f"{len(rows)} arena fights ({','.join(sorted(kinds))}, level {a.level}); knobs {knobs or 'default'}; defs {a.defs}")
    core.lib()                      # build the core once here, not in every worker
    t0 = time.time()
    chunks = [rows[i::a.jobs] for i in range(a.jobs)]
    with ProcessPoolExecutor(a.jobs, initializer=_init, initargs=(a.defs, knobs)) as ex:
        sims = [s for part in ex.map(fight_batch, chunks) for s in part]
    print(f"ran in {time.time() - t0:.1f} s wall ({a.jobs} processes)")
    if a.detail:
        by = {s["id"]: s for s in sims}
        for r in rows:
            s = by[r["id"]]
            def sd(x):
                return f"{x['units'] if 'units' in x else ''}"
            print(f"{r['id']:>14s} {winner(r)}|{winner(s)} {r['reason']:>9s}/{s['reason']:<9s} {r['secs']:5.0f}/{s['secs']:<4.0f} "
                  f"{'+'.join(f'{n}:{c}' for n, c in r['a']['units'].items())} v {'+'.join(f'{n}:{c}' for n, c in r['b']['units'].items())}  "
                  f"surv a {frac(r, 'a'):.2f}/{frac(s, 'a'):.2f} b {frac(r, 'b'):.2f}/{frac(s, 'b'):.2f}  "
                  f"dealt a {r['a']['dmg_dealt']:.0f}/{s['a']['dmg_dealt']:.0f} b {r['b']['dmg_dealt']:.0f}/{s['b']['dmg_dealt']:.0f}")
    rep = report(rows, sims, show=a.show)
    if a.save:
        Path(a.save).parent.mkdir(parents=True, exist_ok=True)
        json.dump({"knobs": knobs, "defs": a.defs, "report": rep, "sim": sims}, open(a.save, "w"))
        print(f"saved {a.save}")


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("arena")
    p.add_argument("--kinds", default="duel")
    p.add_argument("--level", type=int, default=1)
    p.add_argument("--limit", type=int, default=0)
    p.add_argument("--pairs", default="")
    p.add_argument("--knob", action="append")
    p.add_argument("--defs", default="arena", choices=["arena", "current"])
    p.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) - 4))
    p.add_argument("--show", type=int, default=15)
    p.add_argument("--save")
    p.add_argument("--detail", action="store_true", help="one line per fight: winner real|sim, reason, secs, survivors, damage dealt")
    p.add_argument("--unit", default="", help="only fights with this unit on either side")
    p.set_defaults(fn=cmd_arena)
    p = sub.add_parser("run")
    p.add_argument("--bot1", required=True)
    p.add_argument("--bot2", required=True)
    p.add_argument("--seeds", default="1")
    p.add_argument("--minutes", type=float, default=20)
    p.add_argument("--set1", action="append", help="module.KEY=value for bot1 (JSON value)")
    p.add_argument("--set2", action="append", help="module.KEY=value for bot2")
    p.add_argument("--knob", action="append")
    p.add_argument("--start", default="close")
    p.add_argument("--tag")
    p.add_argument("--jobs", type=int, default=4)
    p.add_argument("--unitdefs", default="current", choices=["current", "eco"],
                   help="the bots' UnitDefs: today's BAR (gamesim/unitdefs_current.lua) or eco_sim's ecosim/unitdefs.lua")
    p.set_defaults(fn=cmd_run)
    p = sub.add_parser("fit")
    p.add_argument("--kinds", default="duel")
    p.add_argument("--level", type=int, default=1)
    p.add_argument("--knobs", default="SPACING=0.8/1.2,SEP=0.1/0.4,SPLASH=0.8/1.25,LEAD_ERR=0.7/1.4,STOP_FRAC=0.8/1.0,"
                                       "ENGAGE_PAD=200/700,UNIT_H=0.9/1.6,MUZZLE=0.5/1.0,AIR_PASS=0.7/1.5")
    p.add_argument("--rounds", type=int, default=2)
    p.add_argument("--defs", default="arena", choices=["arena", "current"])
    p.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) - 4))
    p.set_defaults(fn=cmd_fit)
    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
