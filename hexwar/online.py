"""python online.py: two people play the hex war.  It prints your link and the link to send; Tailscale Funnel carries the second
one over the internet while this runs.  --local: this PC only (no Funnel), to try it in two tabs.

Each player sees the board turned so that they are blue on the left.  Both give orders at the same time; a turn is played when both
are ready, or when the turn clock runs out."""
import argparse
import json
import secrets
import shutil
import subprocess
import threading
import time
import traceback
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

import numpy as np

import bar_values as B
import play
import position as P
from core import STATE, HexWar, get_map
from routes import Standing

GONE_S = 15                 # a page that has not asked for this long is taken to be closed: the clock waits
CLOCKS = (0, 2, 3, 5, 10, 20)


def mirrored(gm):
    """The game with the two sides swapped and the map turned round: side 1's view as side 0."""
    o, rot = gm.copy(), gm.m.rot
    for k in STATE:
        a = getattr(o, k)
        if a.ndim == 3:
            setattr(o, k, a[:, ::-1][:, :, rot].copy())
        elif a.ndim == 2:
            setattr(o, k, a[:, ::-1].copy())
    o.winner = np.where(o.winner == 0, 1, np.where(o.winner == 1, 0, o.winner)).astype(np.int8)
    return o


class Seat(play.Session):
    """One player's board (always side 0 of it), orders and history.  The orders themselves are play.Session's."""
    def __init__(self, gm):                                     # not Session's: no bots here
        self.gm, self.me, self.foe, self.saved, self.job = gm, "you", "them", None, None
        self.stand = Standing(gm.m, 0)
        self.stand.see(gm)
        self.queue, self.once = [], {}
        self.frames = [play.board(gm)]

    def after(self, gm, flow):
        cons = int(self.gm.cons[0, 0])
        self.gm = gm
        self.stand.moved(flow)
        self.stand.see(gm)
        if gm.cons[0, 0] > cons:
            self.once.clear()
        self.frames.append(play.board(gm, flow))


class Room:
    def __init__(self):
        self.lock = threading.RLock()
        self.keys = [secrets.token_urlsafe(9), secrets.token_urlsafe(9)]     # host, guest
        self.seen = [0.0, 0.0]
        self.rev, self.invite = 0, ""
        self.new({})

    def new(self, q):
        size = q.get("size", "small")
        if size not in ("small", "fmp"):
            raise ValueError("no such map")
        if q.get("start", "game") == "game":
            gm = HexWar(1, size)
        else:
            gm = P.midgame(size, turns=80)
            rng = np.random.default_rng()
            n = min(max(int(q.get("units", 30)), 1), 300)
            for s, k in ((0, "start"), (1, "foe_start")):
                name = q.get(k, "lump")
                P.put(gm, s, P.scatter(rng, gm.m, n, 3) if name == "random" else P.shape(gm.m, name, n))
            while (gm.units > 0).all(1).any():
                P.put(gm, 1, P.scatter(rng, gm.m, n, 3))
        clock = int(q.get("clock", 3))
        self.clock = clock if clock in CLOCKS else 3
        self.gm = gm
        self.seats = [Seat(gm.copy()), Seat(mirrored(gm))]
        self.ready, self.started, self.paused, self.deadline, self.saved = [False, False], False, False, 0.0, False
        self.present = [False, False]
        self.rev += 1

    # ---- time
    def tick(self):
        with self.lock:
            now = time.time()
            present = [now - t < GONE_S for t in self.seen]
            if present != self.present:
                self.present = present
                self.rev += 1
            if self.gm.done[0]:
                return
            if not all(present) or self.paused or not self.started:
                self.deadline = now + self.clock
            if all(present) and not self.paused and (all(self.ready) or (self.started and self.clock and now >= self.deadline)):
                self.turn()

    def turn(self):
        a, b = self.seats[0]._mine(), self.seats[1]._mine().turned(self.gm.m)
        flow = self.gm.step(a, b)
        other = np.roll(flow[:, ::-1][:, :, self.gm.m.rot], 3, axis=3)
        self.seats[0].after(self.gm.copy(), flow)
        self.seats[1].after(mirrored(self.gm), other)
        self.ready, self.started, self.deadline = [False, False], True, time.time() + self.clock
        self.rev += 1
        if self.gm.done[0] and not self.saved:
            self.saved = True
            self.seats[0].save({})

    # ---- what a player asks for
    def check(self, q):
        """Hexes must be on the map and counts not below zero: a bad one must not reach the turn."""
        m = get_map(self.gm.size)
        for k in ("hex", "goal"):
            if k in q and not (0 <= int(q[k]) < m.T and m.ok[int(q[k])]):
                raise ValueError(f"no such hex: {q[k]}")
        if "n" in q and not 0 <= int(q["n"]) <= 100000:
            raise ValueError("no such number of units")

    def state(self, s):
        out = self.seats[s].state()
        left = max(0.0, self.deadline - time.time()) if self.clock and self.started and not self.paused and all(self.present) else None
        out["room"] = dict(rev=self.rev, host=s == 0, joined=self.seen[1 - s] > 0, there=self.present[1 - s], ready=self.ready[s],
                           them_ready=self.ready[1 - s], paused=self.paused, started=self.started, clock=self.clock, left=left,
                           invite=self.invite if s == 0 else None)
        return out

    def handle(self, s, q):
        do = q.get("do", "state")
        with self.lock:
            seat = self.seats[s]
            self.seen[s] = time.time()
            if do == "poll":
                return dict(same=True) if q.get("rev") == self.rev else self.state(s)
            if do == "players":
                return []
            self.check(q)
            if do == "turnback":
                return seat.turnback(dict(hex=q["hex"], n=max(1, int(q["n"])), need=float(q.get("need", 0.5))))
            if do in ("order", "chain", "focus", "rally", "lab", "build", "clear"):
                getattr(seat, do)(q)
            elif do == "ready":
                self.ready[s] = True
            elif do == "pause":
                self.paused = not self.paused
            elif do == "new":
                if s != 0:
                    raise ValueError("only the host starts a new game")
                self.new(q)
            elif do != "state":
                raise ValueError(f"not here: {do}")
            if do != "state":
                self.rev += 1
            return self.state(s)


def page():
    """play.html with the two-player parts: every request carries the seat's key, and online.js changes what differs."""
    html = (play.HERE / "play.html").read_text(encoding="utf-8")
    keyed = "<script>{const f=window.fetch;window.fetch=(u,o)=>f(u+location.search,o)}</script>\n"
    extra = "<script>\n" + (play.HERE / "online.js").read_text(encoding="utf-8") + "</script>\n"
    return html.replace("<script>", keyed + "<script>", 1).replace("</body>", extra + "</body>").encode("utf-8")


def server(room, port):
    class H(BaseHTTPRequestHandler):
        timeout = 30

        def _send(self, code, body, kind="application/json"):
            self.send_response(code)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            self.end_headers()
            self.wfile.write(body)

        def _seat(self):
            k = parse_qs(urlsplit(self.path).query).get("k", [""])[0]
            for s, key in enumerate(room.keys):
                if secrets.compare_digest(k.encode(), key.encode()):
                    return s
            return None

        def do_GET(self):
            if urlsplit(self.path).path != "/":
                return self._send(404, b"", "text/plain")
            if self._seat() is None:
                return self._send(403, b"This link is not good any more. Ask for a new one.", "text/plain")
            self._send(200, page(), "text/html; charset=utf-8")

        def do_POST(self):
            s = self._seat()
            if s is None:
                return self._send(403, json.dumps(dict(error="this link is not good any more")).encode())
            if self.headers.get("Content-Type", "") != "application/json":
                return self._send(400, b"{}")
            try:
                n = int(self.headers.get("Content-Length", 0))
                if not 0 <= n <= 10000:
                    return self._send(400, b"{}")
                self._send(200, json.dumps(room.handle(s, json.loads(self.rfile.read(n) or b"{}"))).encode())
            except (KeyError, ValueError, TypeError, IndexError, AttributeError) as e:
                self._send(400, json.dumps(dict(error=f"{type(e).__name__}: {e}")).encode())
            except Exception as e:
                traceback.print_exc()
                self._send(500, json.dumps(dict(error=type(e).__name__)).encode())

        def log_message(self, *a):
            pass
    return ThreadingHTTPServer(("127.0.0.1", port), H)


def clockwork(room):
    while True:
        time.sleep(0.05)
        try:
            room.tick()
        except Exception:                                       # keep the clock alive and show what broke
            traceback.print_exc()
            room.paused = True
            room.rev += 1


def funnel(port):
    """Starts Tailscale Funnel in front of the port: (the process, the public address)."""
    exe = shutil.which("tailscale") or r"C:\Program Files\Tailscale\tailscale.exe"
    status = json.loads(subprocess.run([exe, "status", "--json"], capture_output=True, text=True, check=True).stdout)
    name = status["Self"]["DNSName"].rstrip(".")
    proc = subprocess.Popen([exe, "funnel", str(port)])      # its own messages (a page to turn Funnel on) go to this window
    time.sleep(2)
    if proc.poll() is not None:
        raise SystemExit("Tailscale Funnel did not start (see the message above).")
    return proc, f"https://{name}"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port", type=int, default=8766)
    ap.add_argument("--local", action="store_true", help="no Funnel: both links work on this PC only")
    ap.add_argument("--no-browser", action="store_true")
    a = ap.parse_args()
    room = Room()
    srv = server(room, a.port)
    local = f"http://127.0.0.1:{a.port}"
    proc, public = (None, local) if a.local else funnel(a.port)
    room.invite = f"{public}/?k={room.keys[1]}"
    mine = f"{local}/?k={room.keys[0]}"
    print(f"\nHex war online.  Ctrl+C stops it and closes the link.\n\n  You:           {mine}\n  Send to them:  {room.invite}\n", flush=True)
    if proc:
        print("  If a page to turn Funnel on is shown above: open it once, allow it, then stop this and start it again.\n", flush=True)
    threading.Thread(target=clockwork, args=(room,), daemon=True).start()
    if not a.no_browser:
        webbrowser.open(mine)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        if proc:
            proc.terminate()


if __name__ == "__main__":
    main()
