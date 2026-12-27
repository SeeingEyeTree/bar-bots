"""How early is a raid answered?  python .../when_answered.py out.json(defend.py) infolog     per raid of 1500+ to 11:50: where it was at 40 / 30 / 20 / 10 s before it was within 1300 of our eco, was it seen then,
and how many of our tanks (strength) that later met it had turned toward it (150 nearer to where it came in) by then"""
import sys,os,json,math; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q
from vision import seen
J=json.load(open(sys.argv[1])); U,B=R.load(sys.argv[2]); F=sorted(U); CS=seen(sys.argv[2],0)[1]; k0=type(next(u for f in reversed(F) for u in U[f][0])); SF=np.array(sorted(CS)); at=lambda f:U[min(F,key=lambda x:abs(x-f))]
vis=lambda f:{k0(u) for h in SF[(SF>f-60)&(SF<=f+30)] for u in CS[h]}
for r in J:
    if r['raid']<1500 or r['f']>21300: continue
    f=r['f']; E=at(f)[1]; g=[u for u,v in E.items() if Q.tank(v[0]) and math.hypot(v[1]-r['x'],v[2]-r['z'])<900]
    m=set()
    for q in range(f,f+1200,90):
        S=at(q); e=[S[1][u] for u in g if u in S[1]]
        if e: m|={u for u,v in S[0].items() if Q.tank(v[0]) and min(math.hypot(v[1]-w[1],v[2]-w[2]) for w in e)<=700}
    out=[]
    for s in (40,30,20,10,0,-10):
        q=f-s*30; S=at(q); e=[S[1][u] for u in g if u in S[1]]; P=at(q-300)[0]; b=np.array([(k[4],k[5]) for k in B.values() if k[2]==0 and k[0]<=q<k[1]],float)
        if not e: out.append('%ds -'%s); continue
        x,z=np.mean([v[1] for v in e]),np.mean([v[2] for v in e]); t=sum(K.ms(S[0][u][0]) for u in m if u in S[0] and u in P and math.hypot(P[u][1]-r['x'],P[u][2]-r['z'])-math.hypot(S[0][u][1]-r['x'],S[0][u][2]-r['z'])>150); al=sum(K.ms(S[0][u][0]) for u in m if u in S[0])
        out.append('%ds: %4.0f out, seen %2d of %2d, ours coming %5.0f of %5.0f made'%(s,np.hypot(b[:,0]-x,b[:,1]-z).min(),len(vis(q)&set(g)),len(g),t,al))
    print('%d:%02d raid %5.0f\n   '%(f//1800,f//30%60,r['raid'])+'\n   '.join(out))
