"""python play.py [--port 8765]: play the hex war in the browser, watch bots, replay saved games, look at positions.
Only this PC can open the page.  Games are saved in hexwar/games/."""
import argparse
import json
import re
import threading
import time
import traceback
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import numpy as np

import bar_values as B
import bots
import position as P
import value
from core import B_CON, B_GROWTH, B_LAB, B_MEND, B_UNIT, HexWar, Orders
from routes import Standing

HERE = Path(__file__).resolve().parent
GAMES = HERE / "games"


def board(gm, flow=None):
    """One turn, small enough to keep them all."""
    left = np.where(gm.site[0] > 0, gm.travel[0] + np.maximum(gm.work[0], 0) / gm.bp()[0] / B.TURN_S, 0)
    cells = []
    for s in (0, 1):
        for t in np.nonzero((gm.units[0, s] > 0) | (gm.q[0, s] > 0) | gm.lab[0, s] | (gm.site[0, s] > 0))[0]:
            full = gm.lq[0, s, t] * B.LQ_HP if gm.lab[0, s, t] else max(1, gm.q[0, s, t]) * B.Q_HP
            cells.append([s, int(t), int(gm.units[0, s, t]), round(float(gm.hp[0, s, t] / B.UNIT_HP), 1), int(gm.q[0, s, t]), int(gm.lab[0, s, t]),
                          int(gm.site[0, s, t]), int(np.ceil(left[s, t])), round(float(gm.bhp[0, s, t] / full), 2), int(gm.lq[0, s, t])])
    ph, re = value.phi(gm), value.reach(gm)
    grow = np.where(gm.site == 1, gm.con_work()[1], 0).sum(-1)
    r = lambda x: np.round(x[0], 0).astype(int).tolist()  # noqa: E731
    moves = [] if flow is None else [[int(s), int(t), int(d), int(flow[0, s, t, d])] for s, t, d in np.argwhere(flow[0] > 0)]
    return dict(turn=int(gm.turn[0]), limit=int(gm.limit[0]), cells=cells, moves=moves, money=r(gm.money), cons=gm.cons[0].tolist(), income=r(gm.income()),
                busy=(gm.site[0] > 0).sum(-1).tolist(), grow=r(grow),
                army=r(ph["army"]), eco=r(ph["eco"]), phi=r(ph["total"]), reach=round(float(value.lead(re)[0]), 3), done=bool(gm.done[0]), winner=int(gm.winner[0]))


class Session:
    def __init__(self):
        self.lock, self.job = threading.RLock(), None
        self.new({})

    # ---- setting up
    def new(self, q):
        size = q.get("size", "small")
        self.me, self.foe = q.get("me", "you"), q.get("foe", "front")
        if q.get("start", "game") == "game":
            self.gm = HexWar(1, size)
        else:
            self.gm = P.midgame(size, turns=int(q.get("turns", 80)))
            for s, k in ((0, "start"), (1, "foe_start")):
                name = q.get(k, "lump")
                rng = np.random.default_rng()
                n = int(q.get("units", 30))
                P.put(self.gm, s, P.scatter(rng, self.gm.m, n, 3) if name == "random" else P.shape(self.gm.m, name, n))
            while (self.gm.units > 0).all(1).any():
                P.put(self.gm, 1, P.scatter(np.random.default_rng(), self.gm.m, 30, 3))
        self.begin()

    def player(self, kind, seed):
        """A bot, or net-<name> = a player trained by ppo.py."""
        if not kind.startswith("net-"):
            return bots.make(kind, 1, seed)
        import ppo
        return ppo.NetBot(kind[4:], seed, self.gm.size)

    def begin(self):
        seed = int(time.time() * 1000) % (1 << 30)
        self.stand = Standing(self.gm.m, 0)
        self.stand.see(self.gm)
        self.queue, self.once = [], {}
        self.bots = [None if self.me == "you" else self.player(self.me, seed), self.player(self.foe, seed + 1)]
        self.start, self.frames, self.saved = self.gm.copy(), [board(self.gm)], None

    def edit(self, q):
        """Draw a position: add or take units, only before the first turn."""
        gm, s, t = self.gm, int(q["side"]), int(q["hex"])
        if gm.turn[0] == 0 and gm.m.ok[t] and gm.units[0, 1 - s, t] == 0:
            gm.set_units(0, s, t, max(0, int(gm.units[0, s, t]) + int(q["n"])))
            self.begin()

    def back(self, q):
        """The same position again from its first turn."""
        self.gm = self.start.copy()
        self.begin()

    # ---- orders
    def order(self, q):
        self.stand.order(int(q["hex"]), int(q["n"]), int(q["goal"]), int(q.get("focus", 0)))

    def chain(self, q):
        self.stand.chain(int(q["hex"]), int(q["n"]), int(q["goal"]), int(q.get("focus", 0)), bool(q.get("more")))

    def focus(self, q):
        t, on = int(q["hex"]), int(q["on"])
        here = [g for g in self.stand.groups if g["hex"] == t]
        if not here:
            self.stand.order(t, self.stand.count.get(t, 0), t, on)
        for g in here:
            g["focus"] = on

    def rally(self, q):
        self.stand.rally[int(q["hex"])] = int(q["goal"])

    def lab(self, q):
        t, what = int(q["hex"]), q["what"]
        if what == "con":
            self.once[t] = B_CON
        else:
            self.stand.repeat[t] = B_UNIT if what == "unit" else 0
            if what == "none":
                self.once.pop(t, None)

    def build(self, q):
        """what: growth, lab, unqueue, or first = what waits here goes to the front.  first=1: a new one goes in at the front."""
        t, b = int(q["hex"]), {"growth": B_GROWTH, "lab": B_LAB}.get(q["what"])
        if q["what"] == "first":
            b = dict(self.queue).get(t)
        self.queue = [x for x in self.queue if x[0] != t]
        if b:
            self.queue.insert(0 if q.get("first") or q["what"] == "first" else len(self.queue), (t, b))

    # ---- a turn
    def _mine(self):
        gm = self.gm
        o = Orders(1, gm.m.T)
        for t, b in list(self.once.items()):
            if gm.lab[0, 0, t]:
                o.build[0, t] = b
        free, money, left = int(gm.cons[0, 0] - (gm.site[0, 0] > 0).sum()), float(gm.money[0, 0]), []
        for t, b in self.queue:
            price = B.LQ_COST if b == B_LAB else B.Q_COST
            if gm.q[0, 0, t] >= 4 or gm.lq[0, 0, t] >= 4 or gm.site[0, 0, t]:
                continue
            if free > 0 and money >= price and gm.units[0, 1, t] == 0:
                o.build[0, t], free, money = B_MEND if gm.lab[0, 0, t] else b, free - 1, money - price
            elif free > 0 and b == B_LAB:
                free = 0                                    # save up for the lab that is next in the queue
            left.append((t, b))
        self.queue = left
        self.stand.fill(gm, o)
        return o

    def end(self, q):
        gm = self.gm
        for _ in range(int(q.get("n", 1))):
            if gm.done[0]:
                break
            a = self._mine() if self.bots[0] is None else self.bots[0].act(gm, 0)
            b = self.bots[1].act(gm, 1)
            cons = int(gm.cons[0, 0])
            flow = gm.step(a, b)
            if self.bots[0] is None:
                self.stand.moved(flow)
                self.stand.see(gm)
                if gm.cons[0, 0] > cons:
                    self.once.clear()
            else:
                self.bots[0].after(gm, 0, flow)
            self.bots[1].after(gm, 1, flow)
            self.frames.append(board(gm, flow))
        if gm.done[0] and not self.saved:
            self.save({})

    def save(self, q):
        GAMES.mkdir(exist_ok=True)
        self.saved = self.saved or time.strftime("%Y%m%d_%H%M%S") + f"_{self.me}_v_{self.foe}.json"
        (GAMES / self.saved).write_text(json.dumps(dict(size=self.gm.size, me=self.me, foe=self.foe, frames=self.frames)))

    # ---- pictures
    def turnback(self, q):
        t, n, s = int(q["hex"]), int(q["n"]), int(q.get("side", 0))
        r = P.turn_map(self.gm, t, n, s, float(q.get("need", 0.5)), labs=False, away=7)
        b = P.bands(self.gm, t, n, s, float(q.get("need", 0.5)))
        return dict(kind="turnback", hex=t, n=n, value=r["spare"][0].tolist(), band=b["band"].tolist(), opens=b["opens"].round(2).tolist(), trap=b["trap"].tolist())

    def cancel(self, _=None):
        if self.job:
            self.job["stop"] = True

    def clear(self, q):
        """Everything that waits in the build queue; what is being built goes on."""
        self.queue = []

    def picture(self, q):
        """What-if map or best placement: takes a while, so it runs beside the page."""
        self.cancel()
        job = self.job = dict(kind=q["what"], busy=True, say="playing it out ...", t0=time.time(), turn=int(self.gm.turn[0]))
        gm = self.gm.copy()
        side = int(q.get("side", 0))

        def run():
            P._here.stop = lambda: job.get("stop")
            try:
                if q["what"] == "growth":
                    r = P.best_growth(gm, say=lambda x: job.update(say=x))
                    job.update(value=[None if np.isnan(x) else round(float(x), 4) for x in r["gain"]], top=r["top"])
                elif q["what"] == "whatif":
                    r = P.what_if(gm, int(q["hex"]), int(q["n"]), side, within=int(q.get("within", 4)))
                    f = lambda a: [None if np.isnan(x) else round(float(x), 4) for x in a]  # noqa: E731
                    job.update(hex=int(q["hex"]), n=int(q["n"]), value=f(r["gain"]), err=f(r["err"]), sure=r["sure"].tolist(), now=r["now"])
                else:
                    r = P.best_placement(gm, side, say=lambda x: job.update(say=x))
                    job["found"] = [{**x, "units": {int(t): int(x["units"][t]) for t in np.nonzero(x["units"])[0]}} for x in r]
                job["say"] = f"done in {time.time() - job['t0']:.0f} s"
            except P.Stopped:
                pass
            except Exception as e:                          # shown on the page instead of dying quietly in the thread
                job["say"] = f"failed: {type(e).__name__}: {e}"
            job["busy"] = False
        threading.Thread(target=run, daemon=True).start()

    # ---- what the page gets
    def state(self, _=None):
        m = self.gm.m
        turns, spend = self.gm.con_work()
        return dict(con_turns=np.ceil(turns[0, 0]).astype(int).tolist(), con_spend=np.round(spend[0, 0]).astype(int).tolist(), size=self.gm.size, H=m.H, W=m.W, me=self.me, foe=self.foe, frame=self.frames[-1], n=len(self.frames),
                    curve=[[f["phi"][0], f["phi"][1], f["reach"]] for f in self.frames],
                    groups=[{k: g[k] for k in ("hex", "n", "goal", "focus", "then")} for g in self.stand.groups],
                    rally=self.stand.rally, repeat=self.stand.repeat, once=self.once, queue=self.queue, saved=self.saved,
                    price=dict(unit=B.UNIT_COST, con=B.CON_COST, quarter=B.Q_COST, lab=B.LQ_COST, turn_s=B.TURN_S))

    def handle(self, q):
        do = q.get("do", "state")
        if do == "job":
            return dict(self.job or {}, frame=None)
        if do == "players":                                 # the trained ones, newest first
            import importlib.util
            got = sorted((GAMES / "ppo").glob("*.pt"), key=lambda p: -p.stat().st_mtime) if importlib.util.find_spec("torch") else []
            return ["net-" + p.stem for p in got if re.fullmatch(r"[\w-]+", p.stem)]
        if do == "games":
            return sorted((p.name for p in GAMES.glob("*.json")), reverse=True) if GAMES.exists() else []
        if do == "replay":
            p = GAMES / Path(q["name"]).name                # a name, never a path
            return json.loads(p.read_text())
        with self.lock:
            if do == "frames":
                return dict(size=self.gm.size, me=self.me, foe=self.foe, frames=self.frames)
            if do == "turnback":
                return self.turnback(q)
            if do in ("new", "edit", "back", "order", "chain", "focus", "rally", "lab", "build", "end", "save", "picture", "cancel", "clear"):
                getattr(self, do)(q)
            return self.state()


def serve(port, show):
    S = Session()

    class H(BaseHTTPRequestHandler):
        def _send(self, code, body, kind):
            self.send_response(code)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path.split("?")[0] == "/":
                self._send(200, (HERE / "play.html").read_bytes(), "text/html; charset=utf-8")
            else:
                self._send(404, b"", "text/plain")

        def do_POST(self):
            if self.headers.get("Content-Type", "") != "application/json":      # other web pages cannot send this unasked
                return self._send(400, b"{}", "application/json")
            try:
                q = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
                self._send(200, json.dumps(S.handle(q)).encode(), "application/json")
            except (KeyError, ValueError, IndexError, FileNotFoundError) as e:
                self._send(400, json.dumps(dict(error=f"{type(e).__name__}: {e}")).encode(), "application/json")
            except Exception as e:                          # a fault of ours: say so on the page and in the window
                traceback.print_exc()
                self._send(500, json.dumps(dict(error=f"{type(e).__name__}: {e}")).encode(), "application/json")

        def log_message(self, *a):
            pass
    srv = ThreadingHTTPServer(("127.0.0.1", port), H)
    print(f"Hex war: http://127.0.0.1:{port}  (Ctrl+C stops it)", flush=True)
    if show:
        webbrowser.open(f"http://127.0.0.1:{port}")
    srv.serve_forever()


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true")
    a = ap.parse_args()
    serve(a.port, not a.no_browser)
