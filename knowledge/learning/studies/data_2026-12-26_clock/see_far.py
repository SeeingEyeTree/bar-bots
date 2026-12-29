"""How far from our base is a raid when we first see it, and what did our ground scouts do?  Raids = first time a linked group (240+ metal) of their tanks is within 2600 of our eco's middle radius ... simple: per raider that came within 1300 of our eco: distance from the eco at the first look at it (sight or radar), and when it left their base (over 1000 from their eco)."""
import sys,math,json,statistics as sm; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import numpy as np, clock_run as K, raids as R, paths as Q
from vision import seen
def one(a):
    name,p=a.split('='); U,B=R.load(p); F=[f for f in sorted(U) if f<=12*1800]; CL,CS,*_=seen(p,0); k0=type(next(u for f in reversed(F) for u in U[f][0]))
    core={}
    def eco(s,f):
        k=(s,f//900)
        if k not in core:
            b=np.array([(q[4],q[5]) for q in B.values() if q[2]==s and q[0]<=f<q[1]],float); core[k]=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5] if len(b) else b
        return core[k]
    D=lambda b,x,z: float(np.hypot(b[:,0]-x,b[:,1]-z).min()) if len(b) else 9e9
    first={}
    for g in sorted(CS):
        for u in CS[g]: first.setdefault(k0(u),g)
    tr={}
    for f in F:
        for u,v in U[f][1].items():
            if Q.tank(v[0]) and v[0]!='corfav': tr.setdefault(u,[]).append((f,v[1],v[2],v[0]))
    out=[]
    for u,T in tr.items():
        near=next((t for t in T if D(eco(0,t[0]),t[1],t[2])<=1300),None)
        if not near: continue
        i=T.index(near); left=T[0]
        for t in T[:i]:
            if D(eco(1,t[0]),t[1],t[2])<=1000: left=t
        # last continuous look before arriving: first time it was seen after leaving
        s=next((t for t in T if t[0]>=left[0] and any(g in CS and str(u) in CS[g] or (g in CS and u in {k0(x) for x in CS[g]}) for g in SG(t[0],CS))),None)
        out.append((near[0],(near[0]-left[0])/30,(near[0]-s[0])/30 if s else 0,D(eco(0,s[0]),s[1],s[2]) if s else 0))
    sc={}
    for f in F:
        for u,v in U[f][0].items():
            if v[0]=='corfav': sc.setdefault(u,[]).append(f)
    return name,out,sc
def SG(f,CS,c={}):
    k=id(CS)
    if k not in c: c[k]=sorted(CS)
    import bisect; L=c[k]; i=bisect.bisect_left(L,f-45); return L[i:bisect.bisect_right(L,f+45)]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: R_=list(ex.map(one,sys.argv[1:]))
    for name,out,sc in R_:
        print(name)
        for a in range(2,12,2):
            L=[o for o in out if a*1800<=o[0]<(a+2)*1800]
            if L: print('  %2d-%2d raiders in %3d | trip %3.0f s | first seen %3.0f s before, at %4.0f from our eco (quarter worst %4.0f)'%(a,a+2,len(L),sm.median(o[1] for o in L),sm.median(o[2] for o in L),sm.median(o[3] for o in L),sorted(o[3] for o in L)[len(L)//4]))
        al=lambda m:sum(L[0]<=m*1800<=L[-1] for L in sc.values()); print('  scouts alive at 3,4,5,6,7,8:',[al(m) for m in (3,4,5,6,7,8)],'made by 4 / 8:',sum(L[0]<=7200 for L in sc.values()),sum(L[0]<=14400 for L in sc.values()),'median life s',sm.median((L[-1]-L[0])/30 for L in sc.values()) if sc else '-')
