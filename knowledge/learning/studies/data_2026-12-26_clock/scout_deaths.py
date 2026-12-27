import sys,math,collections,json,statistics as sm; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import numpy as np, raids as R, paths as Q
s=json.load(open('knowledge/combat/unit_stats.json')); s=s.get('units',s); ST=lambda n:s.get(n) or {}
def one(a):
    name,p=a.split('='); U,B=R.load(p); F=[f for f in sorted(U) if f<=9*1800]; T={}; mk=collections.Counter(); 
    for f in F:
        for u,v in U[f][0].items():
            if v[0]=='corfav': T.setdefault(u,[]).append((f,v[1],v[2]))
    r=[]
    for u,t in T.items():
        if t[-1][0]>=F[-1]-90 : continue
        f,x,z=t[-1]; E=[(math.hypot(v[1]-x,v[2]-z),v[0]) for v in U[f][1].values()]; b=[(math.hypot(q[4]-x,q[5]-z),q[3]) for q in B.values() if q[2]==1 and q[0]<=f<q[1]]
        en=min([(d,n) for d,n in E if (ST(n).get('range') or 0)>50 and n!='corcom'] or [(9e9,'-')]); nb=min(b or [(9e9,'-')]); nano=min([q for q in b if q[1]=='cornanotc'] or [(9e9,'')])[0]; com=min([d for d,n in E if n in('corcom','armcom')] or [9e9])
        gun=min([q for q in b if (ST(q[1]).get('range') or 0)>50] or [(9e9,'-')])
        why='nano' if nano<=420 and en[0]>300 else 'tower '+gun[1] if gun[0]<=700 and en[0]>300 else 'commander' if com<=400 and en[0]>300 else 'unit '+en[1] if en[0]<=700 else '?'
        r.append((f,(f-t[0][0])/30,why,round(nb[0]),round(x),round(z)))
    g=[(f,v[0]) for f in F for v in ()]
    made={}
    for f in F:
        for u,v in U[f][0].items():
            if v[0] in('corgator','corraid') and u not in made: made[u]=f
    th={}
    for f in F:
        for u,v in U[f][1].items():
            if Q.tank(v[0]) and u not in th: th[u]=f
    cnt=lambda d,m:sum(f<=m*1800 for f in d.values())
    return name,r,[(m,cnt(made,m),cnt(th,m)) for m in (4,5,6,7,8)]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: O=list(ex.map(one,sys.argv[1:]))
    tot=collections.Counter()
    for n,r,m in O:
        print(n,'tanks made by minute (ours, theirs):',m); 
        for q in sorted(r)[:9]: print('   died %d:%02d after %3.0f s, %s, %d from their nearest building at %d,%d'%(q[0]//1800,q[0]//30%60,q[1],q[2],q[3],q[4],q[5]))
        tot.update(q[2] for q in r)
    print(tot)
