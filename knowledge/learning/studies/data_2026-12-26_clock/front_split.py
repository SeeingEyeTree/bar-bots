"""The same front placed another way: does it shut the raid out?  python .../front_split.py name=infolog ...
Every 30 s from 7:00 to 11:30: the front (or, 'all': every tank we have) as it stood, and as 1, 2, 3 equal lumps on the best posts (in front of our eco, 1400-3400 from it, not within 900 of a group of theirs that size), judged by the soonest leak.  Paper: it asks where, not how to get there."""
import sys,math,numpy as np
from front_control import *
def leak(m,front,p=P):
    a,_=reach(shut(front,m['w'],p),m['src'],Q.sp(m['kind']),m['goal'],p['FREE']); v=a[m['goal']].min(); return float(v) if np.isfinite(v) else 999.
def best(m,s,v,n,C):
    at=[]; b=None
    for r in range(n):
        b,c=max(((leak(m,[(x,z,s/n,v) for x,z in at+[c]]),c) for c in C),key=lambda q:q[0]); at.append(c)
    for r in range(n if n>1 else 0):                                            # one round of moving each to a better post
        o=at[:r]+at[r+1:]; b2,c=max(((leak(m,[(x,z,s/n,v) for x,z in o+[c]]),c) for c in C),key=lambda q:q[0])
        if b2>b: b=b2; at[r]=c
    return b,at
def posts(m,B,f):
    """in FRONT of the eco: nearer to their labs than the front quarter of our eco is (a post behind it also 'shuts' on paper, but is no front)"""
    L=np.median([(q[4],q[5]) for q in B.values() if q[2]==1 and q[0]<=f<q[1] and q[3] in R.LAB],0); e=float(np.quantile(np.hypot(m['core'][:,0]-L[0],m['core'][:,1]-L[1]),.25))
    return [(XS[i],XS[j]) for i in range(1,N,2) for j in range(1,N,2) if 1400<=near(m['core'],XS[i],XS[j])<=3400 and math.hypot(XS[i]-L[0],XS[j]-L[1])<e and m['a0'][i,j]<999 and all(math.hypot(XS[i]-x,XS[j]-z)>900 for x,z in m['src'])]
def one(a):
    name,p,f=a; U,B=R.load(p); f=min(U,key=lambda q:abs(q-f)); m=moment(U,B,f)
    if not m or m['free'] is None: return None
    C=posts(m,B,f)
    o=dict(name=name,f=f,free=m['free'],w=m['w'],now=leak(m,m['front']),front=sum(q[2] for q in m['front']),own=sum(q[2] for q in m['own']))
    for k,L in(('front',m['front']),('all',m['own'])):
        s=sum(q[2] for q in L)
        for n in(1,2,3): b,at=best(m,s,72,n,C) if s and C else (0,[]); o[k+str(n)]=b; o[k+str(n)+'at']=[(float(x),float(z),round(near(m['core'],x,z))) for x,z in at]
    return o
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    J=[(a.split('=')[0],a.split('=')[1],f) for a in sys.argv[1:] for f in range(12600,20701,900)]
    with ProcessPoolExecutor(6) as ex: X=[r for r in ex.map(one,J) if r]
    json=__import__('json'); json.dump(X,open(os.environ.get('FC_OUT','fsplit.json'),'w'))
    ok=lambda r,k:r[k]-r['free']>=15
    for t,sel in(('you',lambda n:n[0]!='g'),('bot',lambda n:n[0]=='g')):
        L=[r for r in X if sel(r['name'])]
        for lo,hi in((0,3),(3,6),(6,99)):
            q=[r for r in L if lo<=r['front']/r['w']<hi]
            if q: print('%s front %d-%d raids (n %d): shut out or 15 s dearer: as it stood %.0f%% | best 1 lump %.0f%%  2 %.0f%%  3 %.0f%% || with all tanks out 1 %.0f%%  2 %.0f%%  3 %.0f%%'%(t,lo,hi,len(q),*[100*np.mean([ok(r,k) for r in q]) for k in('now','front1','front2','front3','all1','all2','all3')]))
