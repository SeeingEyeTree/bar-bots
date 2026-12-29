# our buildings killed by their tanks and whether the nearest raider was seen 10 s before (2026-12-26_vision.md 5); S = the recordings, not in the repo
# our eco killed (buildings gone, real metal; reclaimed / replaced ones left out: an enemy tank within 900 at the look before) per 2 minutes, and was the nearest raider seen 10 s earlier
import sys,math; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
from vision import *
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'
g=sys.argv[1]; p=S+'fog%s/m_game%s/infolog.txt'%(g,g); U,B=R.load(p); F=sorted(U); CL,CS,*_=seen(p,0); k0=type(next(u for f in reversed(F) for u in U[f][0])); SF=np.array(sorted(CS)); vis=lambda f:{k0(u) for h in SF[(SF>f-60)&(SF<=f+30)] for u in CS[h]}
o={}
for q in B.values():
    if q[2]!=0 or q[1]>=F[-1] or q[1]>16*1800: continue
    f=max((x for x in F if x<=q[1]),default=None)
    if f is None: continue
    n=[(math.hypot(v[1]-q[4],v[2]-q[5]),u) for u,v in U[f][1].items() if Q.tank(v[0])]; d,u=min(n,default=(9e9,0))
    if d>900: continue
    f0=min(F,key=lambda x:abs(x-f+300)); r=o.setdefault(int(q[1]//3600)*2,[0,0,0]); r[0]+=1; r[1]+=q[6]; r[2]+=q[6]*(u not in vis(f0))
print('game',g,'our buildings killed by tanks, number / metal / share of it whose raider was unseen 10 s before:',' | '.join('%d:00 %d / %.0f / %.0f%%'%(k,v[0],v[1],100*v[2]/max(1,v[1])) for k,v in sorted(o.items())))
