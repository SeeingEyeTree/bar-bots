# each raid that killed our buildings at 6:00-9:59: 30, 20, 10, 0 s before the first loss, how strong it was, how much of it we saw, how far off, and how much of ours could have been there in time (2026-12-26_vision.md 6)
# the enemy tanks on our ground 6:00-10:00: which groups, and our nearest free strength
import sys,math; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import raids as R, paths as Q, clock_run as K
from vision import *
for g in sys.argv[1:]:
    P0='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/fog%s/m_game%s/infolog.txt'%(g,g); U,B=R.load(P0); CL,CS,*_=seen(P0,0); k0=type(next(iter(U[max(U)][0]))); vis=lambda f:{k0(u) for h in CS if f-60<h<=f+30 for u in CS[h]}; F=sorted(U); last=[q for q in B.values() if q[2]==0]; print('game',g)
    n=0; tot=0; rows=[]
    for q in sorted(last,key=lambda q:q[1]):
        if not 6*1800<q[1]<10*1800: continue
        f=max(x for x in F if x<=q[1]); e=[(math.hypot(v[1]-q[4],v[2]-q[5]),u) for u,v in U[f][1].items() if Q.tank(v[0])]
        if not e or min(e)[0]>900: continue
        rows.append((q[1],q[4],q[5],q[6],[u for d,u in e if d<900]))
    ev=[]
    for r in rows:                                   # one raid = kills within 25 s and 1500 of the last
        if ev and r[0]-ev[-1][-1][0]<750 and math.hypot(r[1]-ev[-1][-1][1],r[2]-ev[-1][-1][2])<1500: ev[-1].append(r)
        else: ev.append([r])
    for v in ev:
        f0=v[0][0]; x,z=v[0][1:3]; ids={u for r in v for u in r[4]}; o=[]
        for back in (30,20,10,0):
            f=min(F,key=lambda a:abs(a-f0+back*30)); w=[(U[f][1][u][1],U[f][1][u][2],K.ms(U[f][1][u][0])) for u in ids if u in U[f][1]]
            if not w: o.append('-'); continue
            wx,wz=sorted(a[0] for a in w)[len(w)//2],sorted(a[1] for a in w)[len(w)//2]; foe=sum(a[2] for a in w); vs=vis(f); see=sum(K.ms(U[f][1][u][0]) for u in ids if u in U[f][1] and u in vs)/foe
            near=sum(K.ms(p[0]) for p in U[f][0].values() if Q.tank(p[0]) and max(0,math.hypot(p[1]-x,p[2]-z)-400)*1.15/Q.sp(p[0])<=back+5); o.append('%ds: they %.0f (seen %.0f%%), %.0f away, ours in time %.0f'%(back,foe,100*see,math.hypot(wx-x,wz-z),near))
        print('  %d:%02d lost %5.0f metal (%d) | '%(f0//1800,f0//30%60,sum(r[3] for r in v),len(v))+' | '.join(o))
