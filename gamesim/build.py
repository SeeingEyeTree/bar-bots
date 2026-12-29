"""Build gamesim/core.c into a shared library: core.dll (MSVC cl, found with vswhere) on Windows, libcore.so (cc) elsewhere.

    python gamesim/build.py            # rebuilds only when core.c is newer than the library
    python gamesim/build.py --force

core.py calls build() on import, so this rarely needs running by hand.
"""
import os, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SRC = HERE / "core.c"
OBJ = HERE / "_build"


def lib_path():
    return HERE / ("core.dll" if os.name == "nt" else "libcore.so")


def _vcvars():
    vswhere = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Microsoft Visual Studio/Installer/vswhere.exe"
    if not vswhere.exists():
        raise RuntimeError("no C compiler: install Visual Studio Build Tools (C++), or put cc on PATH")
    root = subprocess.run([str(vswhere), "-latest", "-products", "*", "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
                           "-property", "installationPath"], capture_output=True, text=True).stdout.strip()
    bat = Path(root) / "VC/Auxiliary/Build/vcvars64.bat"
    if not bat.exists():
        raise RuntimeError(f"vcvars64.bat not found under {root!r}")
    return bat


def build(force=False):
    out = lib_path()
    if not force and out.exists() and out.stat().st_mtime >= SRC.stat().st_mtime:
        return out
    OBJ.mkdir(exist_ok=True)
    if os.name == "nt":
        # /fp:precise (the default) and no /arch flags: the same build gives the same float bits every run
        cmd = f'call "{_vcvars()}" >nul && cl /nologo /O2 /fp:precise /LD "{SRC}" /Fo"{OBJ}\\\\" /Fe"{out}" /link /NOLOGO /IMPLIB:"{OBJ / "core.lib"}"'
        r = subprocess.run(cmd, shell=True, capture_output=True, text=True, cwd=str(OBJ))
    else:
        r = subprocess.run(["cc", "-O2", "-shared", "-fPIC", "-o", str(out), str(SRC), "-lm"], capture_output=True, text=True)
    if r.returncode != 0 or not out.exists():
        raise RuntimeError("build failed:\n" + r.stdout[-3000:] + r.stderr[-3000:])
    return out


if __name__ == "__main__":
    print(build(force="--force" in sys.argv))
