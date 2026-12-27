"""How much of their army does a side know?  (#341)  By 2 minutes, all recordings, both sides: strength of their tanks in sight or on radar now / seen before, lost now / never seen;  and how long the lost ones have been unseen.
python .../know.py <folder with fog*/>        rec(name) and see(rec, side) are used by the other trust scripts"""
import sys,os,glob,collections,json; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, raids as R, paths as Q, clock_run as K
from concurrent.futures import ProcessPoolExecutor
def games(root):
    seen=set(); out=[]
    for p in sorted(glob.glob(root+'/fog*/*/infolog.txt')):
        n=os.path.basename(os.path.dirname(p)); d=os.path.basename(os.path.dirname(os.path.dirname(p)))
        if d=='fog' or n in seen: continue
        seen.add(n); out.append(p)
    return out
def see(p,side):
    """{frame: {uid: (name,x,z)}} each second, {frame: (los, radar)} each 3 s as 48x48 [z][x]"""
    ev=K.rows(p,side); S={}; L={}
    bits=lambda h:np.array([int(c) for q in h for c in format(int(q,16),'04b')],bool)[:2304].reshape(48,48)
    for f,r in ev.items():
        for k,a in r:
            if k=='S': S.setdefault(f,{}).update({int(q[0]):(q[1],float(q[2]),float(q[3])) for q in (x.split(':') for x in a.split(';') if x)})   # (40 units a row: several rows a second)
            elif k=='L': S.setdefault(f,{}); L[f]=tuple(bits(h) for h in a.split())
    return S,L
def one(a):
    p,s=a; U,B=R.load(p); S,L=see(p,s); last={}; o=[]; fs=sorted(U); sk=sorted(S)
    j=0
    for f in fs:
        while j<len(sk) and sk[j]<=f+15:
            for u in S[sk[j]]: last[u]=sk[j]
            j+=1
        if f<5400 or f%450 or f>21500: continue
        v=[0,0,0]; ag=[]
        for u,q in U[f][1-s].items():
            if not Q.tank(q[0]): continue
            w=K.ms(q[0]); a=f-last[int(u)] if int(u) in last else None; k=2 if a is None else 0 if a<=60 else 1; v[k]+=w
            if k==1: ag.append((a/30,w))
        o.append((f,v,ag))
    return os.path.basename(os.path.dirname(p)),s,o
if __name__=='__main__':
    G=games(sys.argv[1]); print(len(G),'games')
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,[(p,s) for p in G for s in(0,1)]))
    for who,pick in(('user side',lambda n,s:n[0]=='u' and s==0),('bots',lambda n,s:not(n[0]=='u' and s==0))):
        for m in range(3,12,1):
            r=[x for n,s,o in Z if pick(n,s) for x in o if m*1800<=x[0]<(m+1)*1800]; v=np.sum([x[1] for x in r],0); ag=[a for x in r for a in x[2]]
            if not v.sum(): continue
            t=np.array([a for a,_ in ag] or [0]); w=np.array([a for _,a in ag] or [1]); i=np.argsort(t); c=np.cumsum(w[i])/w.sum()
            print('%-9s %2d:00 their army %6.0f a side | seen now %2.0f%%, lost %2.0f%%, never seen %2.0f%% | lost for (median, 90%%) %3.0f s, %3.0f s'%(who,m,v.sum()/len(r),*(100*v/v.sum()),t[i][np.searchsorted(c,.5)],t[i][np.searchsorted(c,.9)]))
