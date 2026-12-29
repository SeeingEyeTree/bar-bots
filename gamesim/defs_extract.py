"""Read the [DEFS] rows gamesim/defs_dump.lua wrote to an infolog and save gamesim/defs.json.

    python gamesim/defs_extract.py "C:/.../Beyond-All-Reason/data/infolog.txt"

Output: {"game": <BAR version>, "armor": {index: name}, "units": {name: def}}, one unit per line so two dumps diff line by line.
Cosmetic units (hats, shoulder badges) are dropped.
"""
import json, re, sys
from pathlib import Path

OUT = Path(__file__).resolve().parent / "defs.json"
COSMETIC = re.compile(r"_hat_|_leftshoulder_")


def main(path):
    units, armor, done, game = {}, None, None, None
    for line in open(path, encoding="utf-8", errors="replace"):
        if game is None:
            m = re.search(r'using game "([^"]+)"', line)
            if m:
                game = m.group(1)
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
    units = {k: v for k, v in units.items() if not COSMETIC.search(k)}
    head = [f'"game": {json.dumps(game)}', f'"armor": {json.dumps(armor, sort_keys=True)}']
    body = ",\n".join(f"{json.dumps(k)}: {json.dumps(units[k], sort_keys=True, separators=(',', ':'))}" for k in sorted(units))
    OUT.write_text("{\n" + ",\n".join(head) + ',\n"units": {\n' + body + "\n}}\n", encoding="utf-8")
    print(f"{len(units)} units ({game}) -> {OUT}")


if __name__ == "__main__":
    main(sys.argv[1])
