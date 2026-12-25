r"""
Play against a bot on ONE computer: your normal BAR client hosts the game, and a hidden spring-headless process joins it over localhost as
the enemy player and runs the bot's widgets there (what TreeServer did, without the second PC).

  python play_bot.py                                  you v CORE_v5_BANDS_VECH, Full Metal Plate, close spawns
  python play_bot.py --bot candidates/CORE_T1G_BLITZ  another bot (--bot is always the ENEMY)
  .\deploy.ps1 -Bot candidates\BLITZ_HUMAN, then python play_bot.py --bot candidates/CORE_v5      you with Blitz v CORE_v5
  python play_bot.py --start far                      corner spawns ("x0,z0;x1,z1" works too: yours; the bot's)
  python play_bot.py --test 3                         no window: an idle stand-in plays your side for 3 game-minutes (checks the setup)

No cheats, no godmode, no shim: the bot is an ordinary player with its own fog, and so are you.  It does not read your start position
(METALBOT_BLIND_START).  Close BAR first: two clients cannot share its data folder.

YOUR side: whatever widgets are on in your own BAR run as always.  If a bot is deployed there and enabled (F11: Macro / Lab / Unit controller), it
plays your base with you: CORE_v5 v a bot if you want that, or switch those three off to play by hand.  To have your own orders recorded
switch on "Human Control Logger" too ([HCL] rows in BAR's infolog.txt; human_control_report.py).

Speed: Alt+= faster, Alt+- slower (0.5x to 20x), as in single player (playbot_speed.lua, copied into your widgets).  Late in the game the bot's
process may not keep up at a high speed and its orders come late, so go back to 1x for the part that matters.

The bot's log (tracker rows and all) stays in the folder printed at the start.  The replay goes to BAR's demos folder as usual.
"""
import argparse
import os
import random
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

import bot_testing as bt
import repo_layout as RL

NEVER = 10 ** 9


def script(host: bool, me: str, my_name: str, bot_name: str, port: int, args) -> str:
    speeds = (args.test_speed, args.test_speed) if args.test else (0.3, 20)
    s = (bt.render_host_script if host else bt.render_player_script)(
        me, bt.get_game_type(), args.map, True, port, my_name, bot_name, speeds)
    s = s.replace("        fullview=1;\n", "").replace("GameStartDelay=0", "GameStartDelay=5")
    s = s.replace("[MODOPTIONS]\n    {\n", "[MODOPTIONS]\n    {\n        metalbot_playbot=1;\n", 1)      # playbot_speed.lua acts only with this
    s = s.replace("HostIP=::1;", "HostIP=127.0.0.1;")
    if host:
        s = s.replace(f"HostPort={port};", f"HostIP=127.0.0.1;\n    HostPort={port};", 1)
    # FixedRNGSeed: only the test harness wants every game to roll the same dice
    return re.sub(r"\s*FixedRNGSeed=1;", "", s)


def other_cores() -> None:
    """Keep this process, and so the bot's engine it starts next, off the cores the person's engine takes.  Left alone every engine puts its main
    thread on the same core (0x1000 here): first real game, 2026-12-24, the bot's order delay went 3 frames -> 200 at 13:30 -> 858 at 15:00.
    The engine pins its threads to every second physical core (0x1 0x10 0x100 0x1000); 0xCCCC is the others.  springsettings' SetCoreAffinity
    is not reliable for this: 1024 was read and then ignored."""
    n = os.cpu_count() or 1
    if sys.platform != "win32" or n < 8 or n > 64:
        return
    import ctypes
    k = ctypes.windll.kernel32
    k.GetCurrentProcess.restype = ctypes.c_void_p
    k.SetProcessAffinityMask.argtypes = [ctypes.c_void_p, ctypes.c_size_t]
    if not k.SetProcessAffinityMask(k.GetCurrentProcess(), sum(1 << b for b in range(n) if b % 4 >= 2)):
        print("(could not give the bot its own CPU cores: it may fall behind late in the game)")


def client_running() -> bool:
    if sys.platform != "win32":
        return False
    out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq spring.exe", "/NH"], capture_output=True, text=True).stdout
    return "spring.exe" in out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bot", default="candidates/CORE_v5_BANDS_VECH")
    ap.add_argument("--map", default=bt.MAP_NAME)
    ap.add_argument("--start", default="close", help="close | far | x0,z0;x1,z1 (you; the bot)")
    ap.add_argument("--units", type=int, default=3000, help="unit cap")
    ap.add_argument("--name", default="Player", help="your name in the game")
    ap.add_argument("--test", type=float, default=0, metavar="MINUTES", help="headless check with an idle stand-in for you")
    ap.add_argument("--test-speed", type=float, default=20)
    args = ap.parse_args()

    if not args.test and client_running():
        sys.exit("BAR is open. Close it first (this starts its own BAR window), then run this again.")

    if Path(args.bot).name == "CORE_v5":   # the folder of that name is the old stance bot; "CORE_v5" as deployed and played is BANDS_VECH
        args.bot = "candidates/CORE_v5_BANDS_VECH"
        print("CORE_v5 here means CORE_v5_BANDS_VECH, the bot deployed under that name")
    bot_dir = (Path(__file__).resolve().parent / RL.resolve_bot(args.bot)).resolve()
    files = sorted(bot_dir.glob("*.lua"))
    if not files:
        sys.exit(f"no bot in {bot_dir}")
    # the unit tweak a bot needs (Blitz out of the Cortex vehicle plant), whether it is the enemy or the one deployed on your side; it applies to both sides
    yours = bt.BAR_DATA_DIR / "LuaUI" / "Widgets"
    bt.add_bot_tweakdefs(bot_dir, yours)
    label = re.search(r'(?m)^\s*NAME\s*=\s*"([^"]*)"', (yours / "macro_controller.lua").read_text(encoding="utf-8", errors="replace")) if (yours / "macro_controller.lua").is_file() else None
    print(f"Your side: {label.group(1) if label else 'no bot'} (deployed in your BAR)")
    os.environ["METALBOT_STARTPOS"] = args.start
    os.environ["METALBOT_MAXUNITS"] = str(args.units)
    os.environ["METALBOT_BLIND_START"] = "1"

    root = Path(os.environ.get("TEMP", "/tmp")) / f"playbot_{datetime.now():%Y%m%d_%H%M%S}"
    bot_wd, my_wd = root / "bot", (root / "stand_in") if args.test else bt.BAR_DATA_DIR
    data = str(bt.BAR_DATA_DIR)
    (root / "bot").mkdir(parents=True)
    # game_end_target / end_frame out of reach: the harness widgets must never end a person's game
    bt.setup_player(bot_wd, files, 1, "T1", include_stats=True, game_end_target=NEVER, do_selfd=False, end_frame=NEVER, spring_data=data)
    if args.test:
        my_wd.mkdir()
        bt.setup_player(my_wd, [], 0, "T0", include_stats=False, game_end_target=NEVER, do_selfd=False, end_frame=NEVER, spring_data=data)

    else:                                   # Alt+= / Alt+-: BAR's own speed keys do nothing with two players in the game
        shutil.copy2(Path(__file__).resolve().parent / "playbot_speed.lua", yours / "playbot_speed.lua")

    port = random.randint(20000, 30000)
    bot_name = bt.bot_player_name(bot_dir, 1)
    mine, theirs = root / "you.txt", root / "bot.txt"
    bt.write_script(mine, script(True, args.name, args.name, bot_name, port, args))
    bt.write_script(theirs, script(False, bot_name, args.name, bot_name, port, args))

    env = {**os.environ, "SPRING_DATADIR": data}
    print(f"Bot      : {bot_dir.name} as {bot_name}\nBot's log: {bot_wd / 'infolog.txt'}")
    headless = bt.find_engine("spring-headless.exe")
    exe = headless if args.test else bt.find_engine("spring.exe")

    def start(e, wd, scr, flags):
        with open(root / (scr.stem + ".out"), "wb") as fh:
            return subprocess.Popen([str(e), "--isolation", "--write-dir", str(wd), str(scr)], cwd=str(wd), stdout=fh, stderr=subprocess.STDOUT,
                                    env=env, creationflags=flags)

    me = start(exe, my_wd, mine, bt.engine_flags() if args.test else 0)
    time.sleep(2)
    other_cores()
    bot = start(headless, bot_wd, theirs, bt.engine_flags() if args.test else subprocess.CREATE_NEW_PROCESS_GROUP if sys.platform == "win32" else 0)
    print("Started. The bot leaves by itself when you close your game.")
    want = args.test * 1800
    t0 = time.monotonic()
    try:
        while me.poll() is None:
            time.sleep(1)
            if bot.poll() is not None:
                print(f"The bot's process ended (code {bot.returncode}); see its log.")
                if not args.test:
                    me.wait()
                break
            if args.test:
                log = bot_wd / "infolog.txt"
                f = [int(x) for x in re.findall(r"\[f=(\d+)\]", log.read_text(errors="replace"))[-1:]] if log.exists() else []
                if (f and f[0] >= want) or time.monotonic() - t0 > 600:
                    print(f"test over at frame {f[0] if f else 'none'} after {time.monotonic() - t0:.0f} s")
                    break
    except KeyboardInterrupt:
        pass
    finally:
        log = bot_wd / "infolog.txt"
        lat = re.findall(r"\[LAT\].*?frame=(\d+).*?med=(\d+)", log.read_text(errors="replace")) if log.exists() else []
        late = [(int(f), int(m)) for f, m in lat if int(m) > 30]
        if lat:
            print("Bot's order delay: " + (f"over 1 s from {late[0][0] // 1800}:{late[0][0] // 30 % 60:02d} (worst {max(m for _, m in late) / 30:.0f} s): "
                                           "it could not keep up after that" if late else "under 1 s all game"))
        bt.graceful_stop(bot)
        if not args.test:                       # BAR writes its log anew on every launch: keep this game's (the replay has every order you gave)
            try:
                shutil.copy2(bt.BAR_DATA_DIR / "infolog.txt", root / "you_infolog.txt")
                demos = sorted((bt.BAR_DATA_DIR / "demos").glob("*.sdfz"), key=lambda q: q.stat().st_mtime)
                (root / "replay.txt").write_text(str(demos[-1]) if demos else "", encoding="utf-8")
                print(f"Saved    : {root}" + (f"\nReplay   : {demos[-1].name}" if demos else ""))
            except OSError as e:
                print(f"(could not save your log: {e})")
        if args.test:
            bt.graceful_stop(me)


if __name__ == "__main__":
    main()
