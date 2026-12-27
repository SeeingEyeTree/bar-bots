"""How much of our tank strength is out front (over 1300 from our eco)?  python .../front_share.py name=infolog ...   mean per minute, 6:00-11:59, and both sides' tank strength"""
import sys,os; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q
ECO=lambda n:n in('cormex','cormoho','corwin','corfus','cornanotc','corafus') or n in R.LAB
def one(a):
    name,p=a.split('='); U,B=R.load(p); F=sorted(U); o=[]
    for m in range(6,12):
        r=[]; A=E=0
        for f in [f for f in F if m*1800<=f<(m+1)*1800][::3]:
            b=np.array([(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f<q[1] and ECO(q[3])],float); c=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5]
            T=[(K.ms(v[0]),float(np.hypot(c[:,0]-v[1],c[:,1]-v[2]).min())) for v in U[f][0].values() if Q.tank(v[0])]; t=sum(s for s,_ in T); A=t; E=sum(K.ms(v[0]) for v in U[f][1].values() if Q.tank(v[0]))
            if t: r.append(sum(s for s,d in T if d>1300)/t)
        o.append('%2d: %2.0f%% (%3.0fk v %3.0fk)'%(m,100*np.mean(r) if r else 0,A/1000,E/1000))
    return '%-6s front share '%name+' | '.join(o)
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: print('\n'.join(ex.map(one,sys.argv[1:])))
