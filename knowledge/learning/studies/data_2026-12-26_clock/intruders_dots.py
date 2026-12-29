"""Groups that came in unknown (under 15 s): how long before were they radar dots of no type?  (study 2026-12-26_map_control.md section 7)   python .../intruders_dots.py FOGDIR ...
dot = seconds before it crossed the ring at which half of it (by number) was on radar or in sight;   ring radar = share of the ring (our eco + 1300) our radar or sight covered when it crossed"""
import sys,os,json,math,re,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run, raids as R, paths as Q, hold as H
from intruders import ECO
rows=[]
for d in sys.argv[1:]:
    J=[r for r in json.load(open(d+'/in.json')) if r['known']<15]
    for name in sorted({r['n'] for r in J}):
        p=os.path.join(d,name); CS=collections.defaultdict(dict); CL={}; dims=None; f0='<T0>'
        for l in open(os.path.join(p,'infolog.txt'),encoding='utf-8',errors='replace'):
            if '[C' not in l or '<T1>' in l: continue
            m=re.search(r'\[CM\] (\d+) (\d+) (\d+)',l)
            if m: dims=tuple(map(int,m.groups())); continue
            m=re.search(r'\[CS\] (\d+) ?(\S*)',l)
            if m:
                for q in m[2].split(';'):
                    a=q.split(':')
                    if len(a)>3: CS[int(m[1])][a[0]]=a[1]
                continue
            m=re.search(r'\[CL\] (\d+) (\w+) (\w+)',l)
            if m: CL[int(m[1])]=(m[2],m[3])
        U,B=R.load(os.path.join(p,'infolog.txt'))
        for r in (r for r in J if r['n']==name):
            f1=r['f']; en={u:v for u,v in U[f1][1].items() if Q.tank(v[0])}; g=[]
            for q in R.groups(en):
                x,z=Q.med([en[u] for u in q])
                if math.hypot(x-r['x'],z-r['z'])<5: g=[str(u) for u in q]
            dot=typ=0; miss=0
            for s in range(0,60):
                S_=CS.get(f1-s*30,{}); 
                if sum(u in S_ for u in g)<.5*len(g): miss+=1
                else: dot=s; miss=0
                if miss>=8: break
            for s in range(0,60):
                S_=CS.get(f1-s*30,{})
                if sum(S_.get(u,'?')!='?' for u in g)>=.5*len(g): typ=s
            b=np.array([(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f1<q[1] and ECO(q[3])],float); k=max([k for k in CL if k<=f1] or [min(CL)]); C,nx,nz=dims
            bits=[np.array([int(c) for h in t for c in format(int(h,16),'04b')][:nx*nz],bool) for t in CL[k]]; X=np.array([(i+.5)*C for j in range(nz) for i in range(nx)]); Z=np.array([(j+.5)*C for j in range(nz) for i in range(nx)])
            dd=np.array([np.hypot(b[:,0]-x,b[:,1]-z).min() for x,z in zip(X,Z)]); ring=(dd<=1300)&(dd>500); out=(dd>1300)&(dd<=2600)
            rows.append(dict(r,dot=dot,typ=typ,cov=float((bits[0]|bits[1])[ring].mean()),cov2=float((bits[0]|bits[1])[out].mean())))
for c in sorted({r['n'][0] for r in rows}):
    a=[r for r in rows if r['n'][0]==c]; print('\n%s: %d groups came in unknown, eco lost %d a group | on radar 15 s+ before: %d%% of groups, %d%% of the loss | ring covered %d%%, the next 1300 %d%%'%(c,len(a),np.mean([r['eco'] for r in a]),100*np.mean([r['dot']>=15 for r in a]),100*sum(r['eco'] for r in a if r['dot']>=15)/max(1,sum(r['eco'] for r in a)),100*np.mean([r['cov'] for r in a]),100*np.mean([r['cov2'] for r in a])))
    if c!='u':
        for r in a:
            if r['eco']>400: print('   %-8s %2d:%02d %5d metal  a dot %2d s before, typed %2d s | eco lost %5d | ring %d%% covered, next %d%%'%(r['n'],r['f']//1800,r['f']//30%60,r['m'],r['dot'],r['typ'],r['eco'],100*r['cov'],100*r['cov2']))
