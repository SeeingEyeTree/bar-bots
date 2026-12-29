"""The recorded games of the clock study, and the code its scripts share.  Run a script from the repo root: python knowledge/learning/studies/data_2026-12-26_clock/<script>.py
A recording = replay_logs.py <demo> --extra knowledge/learning/studies/data_2026-12-26_fights/fightobs.lua ; it lies outside the repo (Temp), <REC>/<name>/infolog.txt.
If it is gone: play the demo back again (demo = the stamp in the name) and set CLOCK_REC to the folder.  The user's orders ([HCL] rows): <temp>/playbot_<stamp>/you_infolog.txt."""
import os,sys,json,math,subprocess
from concurrent.futures import ThreadPoolExecutor
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,'..','data_2026-12-26_fights'))
TMP=os.path.join(os.environ.get('LOCALAPPDATA',''),'Temp'); REC=os.environ.get('CLOCK_REC') or os.path.join(TMP,'claude','s','204993278361','scratchpad')
# name -> recording, the user's order log.  The user (or v5 alone, v_) is side 0 in all
GAMES={'u_mirror':('fg_2026-12-25_23-40-26-364','20261225_154023'),'u_UPG':('fg_2026-12-26_04-12-43-085','20261225_201241'),'u_NEEDS':('fg_2026-12-26_05-51-27-241','20261225_215124'),
 'u_DEF':('fg_2026-12-26_04-57-34-952','20261225_205733'),'u_BLZ3':('fg_2026-12-25_23-07-49-371','20261225_150746'),'u_BLZ2':('fg_2026-12-25_22-26-37-514',None),'u_BLZ1':('fg_2026-12-25_21-53-09-361',None),
 'v_UPG1':('posba1',None),'v_UPG2':('pos_pd1',None),'v_UPG3':('pos_pd2',None),'v_BLZ1':('pos_pe1',None),'v_BLZ2':('pos_pe2',None)}
def each(script,names=None,par=4):
    """one process per game, at most 4 at once; every line a process prints is one JSON value"""
    def one(n):
        g,o=GAMES[n]; a=[sys.executable,'-W','ignore',script,'--game',os.path.join(REC,g,'infolog.txt'),n]+([os.path.join(TMP,'playbot_'+o,'you_infolog.txt')] if o else [])
        r=subprocess.run(a,capture_output=True,text=True)
        if r.returncode: raise SystemExit('%s: %s'%(n,r.stderr[-800:]))
        return [json.loads(l) for l in r.stdout.splitlines() if l.strip()]
    with ThreadPoolExecutor(par) as ex: return [v for L in ex.map(one,names or list(GAMES)) for v in L]
