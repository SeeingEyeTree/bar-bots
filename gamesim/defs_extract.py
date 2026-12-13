"""Read the [DEFS] rows gamesim/defs_dump.lua wrote to an infolog and save gamesim/defs.json.

    python gamesim/defs_extract.py "C:/.../Beyond-All-Reason/data/infolog.txt"
"""
import json, re, sys
from pathlib import Path

OUT = Path(__file__).resolve().parent / "defs.json"


def main(path):
    units, armor, done = {}, None, None
    for line in open(path, encoding="utf-8", errors="replace"):
        i = line.find("[DEFS] ")
        if i < 0:
            continue
        body = line[i + 7:].strip()
        if body.startswith("armor "):
            armor = json.loads(body[6:])
        elif body.startswith("done "):
            done = int(body[5:])
        else:
            u = json.loads(body)
            units[u["name"]] = u
    if done is None or done != len(units):
        sys.exit(f"incomplete dump: {len(units)} units read, done row says {done}")
    OUT.write_text(json.dumps({"armor": armor, "units": units}, indent=0, sort_keys=True))
    print(f"{len(units)} units -> {OUT}")


if __name__ == "__main__":
    main(sys.argv[1])
