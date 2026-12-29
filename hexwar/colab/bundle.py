"""python hexwar/colab/bundle.py: everything the notebook needs in one file, hexwar/colab/hexwar_bundle.zip (upload it in Colab).
Run it again after changing a rule or a trained player.  Only the files listed here go in."""
import zipfile
from pathlib import Path

HEX = Path(__file__).resolve().parents[1]
ROOT = HEX.parent
CODE = "bar_values core value routes bots position env net ppo gpu selfplay".split()
PLAYERS = "better2 own strong0".split()                    # opponents and the teacher
FILES = [ROOT / "meq.py", ROOT / "gamesim" / "defs.json", *(HEX / f"{n}.py" for n in CODE),
         *(HEX / "games" / "ppo" / f"{n}.pt" for n in PLAYERS), *(HEX / "games" / "ppo" / f"bank_{s}.npz" for s in ("small", "fmp"))]

if __name__ == "__main__":
    out = HEX / "colab" / "hexwar_bundle.zip"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for f in FILES:
            z.write(f, Path("hexwar_bundle") / f.relative_to(ROOT))
    print(f"{out}  {out.stat().st_size / 1e6:.1f} MB, {len(FILES)} files")
