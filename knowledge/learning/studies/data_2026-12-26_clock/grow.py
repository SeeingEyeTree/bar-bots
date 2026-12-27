import sys,os
sys.path.insert(0,'knowledge/learning/studies/data_2026-12-26_clock')
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
from concurrent.futures import ProcessPoolExecutor
def one(n):
    U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); o=[]
    for s in(0,1):
        mx=lambda f:sum((2.4 if b[3]=='cormex' else 9.6)*(b[2]==s and b[0]<=f<b[1]) for b in B.values() if b[3] in('cormex','cormoho')); ar=lambda f:sum(H.M(v[0]) for v in U[f][s].values() if Q.tank(v[0]))
        for m in range(5,13):
            f=m*1800
            if f+1800 in U and mx(f)>50 and ar(f)>500: o.append((m,*[mx(f+d)/mx(f) for d in(630,900,1800)],*[ar(f+d)/ar(f) for d in(630,900,1800)]))
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: a=np.array([r for q in ex.map(one,['u_mirror','u_UPG','u_NEEDS','u_DEF','u_BLZ1','u_BLZ2','u_BLZ3']) for r in q])
    for lo,hi in((5,8),(8,11),(11,13)): k=(a[:,0]>=lo)&(a[:,0]<hi); print('%d-%d min: mex metal x%.2f in 20 s, x%.2f in 30 s, x%.2f in 60 s (top tenth x%.2f) | army x%.2f, x%.2f, x%.2f'%(lo,hi,*np.median(a[k,1:4],0),np.quantile(a[k,3],.9),*np.median(a[k,4:7],0)))
