"""check_lua_unbound.py -- a static check for the Lua modules split out of a larger file.

A split module is `function M.Install(X) ... end`; every name it uses that belongs to the parent file or a sibling must be bound at
its top (`local Clock = X.Clock`).  A missing binding is a global read that only fails when that code path runs (a 20-minute game
away).  This lists, for each module, the names of the original file's functions and constants that it uses without binding.

    python tests/check_lua_unbound.py bar_framework/line_transition            # modules of line_transition
    python tests/check_lua_unbound.py <dir> --names NAME,NAME                  # extra names to look for

A module (any depth, plus the bots' controllers) that calls its own `local function F` above the line that defines it is listed too: that
call reads a nil global (con_lab.lua ReleaseHelpers crashed CORE_v5_NEEDS' macro at 7:15, 2026-12-23).

The universe of names is every `local function` / `local NAME` of the directory's parent file (<dir>.lua) plus the names exported on X
by the modules themselves.  Exit status 1 when anything is unbound.
"""
import glob, os, re, sys

BACKSLASH = chr(92)


def strip_lua(s):
    """Source with comments removed and string contents emptied (long strings and comments handled)."""
    out, i, n = [], 0, len(s)
    while i < n:
        c = s[i]
        if s.startswith("--", i):
            m = re.match(r"--\[(=*)\[", s[i:])
            if m:
                e = s.find("]" + m.group(1) + "]", i)
                i = n if e < 0 else e + len(m.group(1)) + 2
            else:
                e = s.find("\n", i)
                i = n if e < 0 else e
        elif c in "\"'":
            q, i = c, i + 1
            while i < n and s[i] != q:
                i += 2 if s[i] == BACKSLASH else 1
            i += 1
            out.append('""')
        else:
            out.append(c)
            i += 1
    return "".join(out)


def declared(code, top=False):
    ind = "" if top else r"\s*"
    own = set(re.findall(r"^" + ind + r"local function (\w+)", code, re.M))
    for m in re.finditer(r"^" + ind + r"local ([\w, ]+?)\s*(?:=|$)", code, re.M):
        own |= {x.strip() for x in m.group(1).split(",")}
    return own


def early_calls(code):
    """(name, line) of each `local function` called above its definition with no earlier binding of that name."""
    out = []
    for m in re.finditer(r"^[ \t]*local function (\w+)", code, re.M):
        n, pre = m.group(1), code[:m.start()]
        if re.search(r"\blocal [\w, ]*\b%s\b|\blocal function %s\b|\bfunction[^\n(]*\([^)\n]*\b%s\b|\bfor [\w, ]*\b%s\b" % (n, n, n, n), pre):
            continue
        u = re.search(r"(?<![\w.:])%s\s*\(" % n, pre)
        if u:
            out.append((n, pre[:u.start()].count("\n") + 1))
    return out


def main():
    ap = sys.argv[1:]
    if not ap:
        print(__doc__)
        return 2
    d = ap[0].rstrip("/\\")
    extra = []
    if "--names" in ap:
        extra = ap[ap.index("--names") + 1].split(",")
    parent = d + ".lua"
    names = set(extra)
    if os.path.exists(parent):
        code = strip_lua(open(parent, encoding="utf-8").read())
        names |= set(re.findall(r"^local function (\w+)", code, re.M))
        names |= declared(code, top=True)
    files = sorted(glob.glob(os.path.join(d, "*.lua")))
    for f in files:
        names |= set(re.findall(r"\bX\.(\w+)\s*=", strip_lua(open(f, encoding="utf-8").read())))
    names.discard("X")      # the Install parameter
    bad = 0
    for f in files:
        code = strip_lua(open(f, encoding="utf-8").read())
        own = declared(code)
        for n in sorted(names - own):
            if re.search(r"(?<![\w.:])" + re.escape(n) + r"\b(?!\s*=[^=])", code):
                print(f"{f}: uses '{n}' without binding it")
                bad += 1
    deep = glob.glob(os.path.join(d, "**", "*.lua"), recursive=True) + glob.glob("bots/fmp/candidates/**/*.lua", recursive=True)
    for f in sorted(deep):
        for n, line in early_calls(strip_lua(open(f, encoding="utf-8", errors="replace").read())):
            print(f"{f}: calls '{n}' (about line {line}) above its local definition: a nil global")
            bad += 1
    # does every file parse at all?  (2026-12-25: a comment put in the middle of a line cut off its `end`; two real games ran with the raiders' module crashed)
    try:
        from lupa import lua51
    except ImportError:
        print("no lupa: syntax not checked")
    else:
        load = lua51.LuaRuntime(unpack_returned_tuples=True).eval("function(s, n) local f, e = loadstring(s, n) return f ~= nil, e end")
        for f in sorted(set(deep)):
            ok, err = load(open(f, encoding="utf-8", errors="replace").read(), "=" + os.path.basename(f))
            if not ok:
                print(f"{f}: does not parse: {err}")
                bad += 1
    print(f"{len(files)} modules, {bad} unbound")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
