"""Sync every copy of the shared Liche widget from LICHE_RUSH (2026-12-11).

LICHE_RUSH/macro_controller.lua is the one source; LICHE_RUSH_MEX, LICHE_RUSH_6, LICHE_RUSH_4, ABDUCT_RUSH_4 and LICHE_HUNT are copies that
keep their own header (everything above the "-- LICHE_RUSH (2026-12-11)" line) and differ only in the CFG lines below.  Edit LICHE_RUSH,
then run this; it also compile-checks each copy (lupa, Lua 5.1).

    python bots/supreme/candidates/sync_liche.py
"""
from pathlib import Path
from lupa import lua51 as LM
R = str(Path(__file__).resolve().parent) + '/'
s = open(R + 'LICHE_RUSH/macro_controller.lua', encoding='utf-8').read()
M = ("    MEXES          = 0, ", "    MEXES          = 3, ")
COPIES = {
    'LICHE_RUSH_MEX': [M],
    'LICHE_RUSH_6': [M, ("    LICHES         = 2,", "    LICHES         = 1,"), ("    N_SOLARS       = 36,", "    N_SOLARS       = 25,")],
    'LICHE_RUSH_4': [M, ("    LICHES         = 2,", "    LICHES         = 1,"), ("    N_SOLARS       = 36,", "    N_SOLARS       = 8, "),
                     ("    SITE_R         = 175,", "    SITE_R         = 250,")],
    'ABDUCT_RUSH_4': [M, ("    N_SOLARS       = 36,", "    N_SOLARS       = 19,"), ('    PRODUCT        = "armliche",', '    PRODUCT        = "armdfly", ')],
    'LICHE_HUNT': [M, ('    QUEUE          = false, ', '    QUEUE          = { "armliche", "armawac", "armhawk", "armhawk", "armliche" }, '),
                   ('    SCOUT_T1       = false, ', '    SCOUT_T1       = true,  '), ('    REMOTE_LLTS    = 0,     ', '    REMOTE_LLTS    = 3,     '),
                   ('    HUNT           = false, ', '    HUNT           = true,  '), ('    FOLLOW_MEX     = false, ', '    FOLLOW_MEX     = true,  '),
                   ("    N_SOLARS       = 36,", "    N_SOLARS       = 30,"), ("    REMOTE_SOLARS  = 10, ", "    REMOTE_SOLARS  = 4,  "),
                   ("    HOME_AA        = 0, ", "    HOME_AA        = 5, "),
                   ("    HUNT_PROD      = false, ", "    HUNT_PROD      = true,  "), ("    SCALE          = false, ", "    SCALE          = true,  "),
                   ("    BOT_LAB        = false, ", "    BOT_LAB        = true,  "),
                   ("    PAIR           = false,", "    PAIR           = false,"),
                   ("    HUNT_REBUILD   = 2, ", "    HUNT_REBUILD   = 0, ")],
}
check = LM.LuaRuntime().eval('function(s) local fn, err = loadstring(s); return err end')
for name, subs in COPIES.items():
    p = R + name + '/macro_controller.lua'
    old = open(p, encoding='utf-8').read()
    new = old[:old.index('-- LICHE_RUSH (2026-12-11)')] + s
    for a, b in subs:
        assert new.count(a) == 1, (name, a)
        new = new.replace(a, b)
    open(p, 'w', encoding='utf-8').write(new)
    print(name, check(new) or 'ok')

