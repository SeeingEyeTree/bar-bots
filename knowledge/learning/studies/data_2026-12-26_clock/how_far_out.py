"""Where do their raiders die?  (#332, user 2026-12-26: defend 1.3k outside the base, not in it)   python .../how_far_out.py name=infolog ...
Their tanks that came within 1300 of our eco between 6:00 and 11:50: how near the eco each got, how far from it it died; and our eco killed by tanks (an enemy tank within 700, stood 15 s or more), per 2 minutes, to 11:50."""
import sys,os,math,statistics as sm; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, raids as R, paths as Q
ECO=lambda n:n in('cormex','cormoho','corwin','corfus','cornanotc','corafus') or n in R.LAB
def one(a):
    name,p=a.split('='); U,B=R.load(p); F=[f for f in sorted(U) if 10800<=f<=21300]; C={}
    def core(f):
        k=f//900
        if k not in C:
            b=np.array([(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f<q[1] and ECO(q[3])],float); C[k]=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5]
        return C[k]
    T={}
    for f in F:
        b=core(f)
        for u,v in U[f][1].items():
            if Q.tank(v[0]): T.setdefault(u,[]).append(float(np.hypot(b[:,0]-v[1],b[:,1]-v[2]).min()))
    L=[(min(t),t[-1]) for u,t in T.items() if min(t)<=1300 and u not in U[F[-1]][1]]
    lost={}
    for q in B.values():
        if q[2]==0 and ECO(q[3]) and 10800<=q[1]<=21300 and q[1]-q[0]>450:
            f=max(x for x in sorted(U) if x<=q[1]); b=core(q[1])
            if float(np.hypot(b[:,0]-q[4],b[:,1]-q[5]).min())<300 and any(Q.tank(v[0]) and math.hypot(v[1]-q[4],v[2]-q[5])<=700 for v in U[f][1].values()): lost[int(q[1]//3600)*2]=lost.get(int(q[1]//3600)*2,0)+q[6]
    md=lambda X:sm.median(X) if X else 0
    return '%-6s raiders that came in and died %3d | nearest to our eco, median %4.0f | died at %4.0f from it | got to our buildings (150) %2.0f%% | eco killed by minute %s = %.0f'%(name,len(L),md([a for a,_ in L]),md([b for _,b in L]),100*sum(a<150 for a,_ in L)/max(1,len(L)),{k:round(v) for k,v in sorted(lost.items())},sum(lost.values()))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: print('\n'.join(ex.map(one,sys.argv[1:])))
