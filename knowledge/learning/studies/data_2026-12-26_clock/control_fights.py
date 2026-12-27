"""Where fights happen, what they cost there, and what is done with a won one (study 2026-12-26_map_control.md).   CLOCK_FOG=... python .../control_fights.py
p = place between the two bases, 0 = own, 1 = theirs.   Army = tanks (no scouts, cons, air).
FIGHT: tanks that died within 1,200 / 12 s of each other, 500+ metal in all.   WON: they lost 1.5 x ours and 400+ more."""
import sys,os,json,math,collections as C
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
ECO={'cormex','cormoho','corwin','corfus','cornanotc','corsolar','armmex','armwin','armnanotc','armmoho'}
def one(name):
    U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if f>=5400]; home=[]
    for s in(0,1): b=[q for q in B.values() if q[2]==s and q[0]<7200]; home.append((float(np.median([q[4] for q in b])),float(np.median([q[5] for q in b]))))
    def P(x,z,s): a,b=math.hypot(x-home[s][0],z-home[s][1]),math.hypot(x-home[1-s][0],z-home[1-s][1]); return a/(a+b)
    tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}; D=[]
    for a,b in zip(F,F[1:]):
        for s in(0,1):
            for u,v in tk(a,s).items():
                if u not in U[b][s]: D.append((b,s,v[1],v[2],H.M(v[0])))
    ev=[]
    for d in sorted(D):
        for e in ev:
            if d[0]-e['f1']<=360 and math.hypot(d[2]-e['x'],d[3]-e['z'])<=1200: e['l'][d[1]]+=d[4]; e['f1']=d[0]; w=sum(e['l']); e['x']+=(d[2]-e['x'])*d[4]/w; e['z']+=(d[3]-e['z'])*d[4]/w; break
        else: ev.append(dict(f0=d[0],f1=d[0],x=d[2],z=d[3],l=[d[4]*(d[1]==0),d[4]*(d[1]==1)]))
    def army(f,s):
        g=min(F,key=lambda q:abs(q-f)); o=tk(g,s)
        if not o: return None
        w=np.array([H.M(v[0]) for v in o.values()],float); p=np.array([P(v[1],v[2],s) for v in o.values()]); i=np.argsort(p); c=np.cumsum(w[i])/w.sum(); q=lambda k:float(p[i][min(len(p)-1,np.searchsorted(c,k))])
        return dict(m=float(w.sum()),p50=q(.5),p75=q(.75),fwd=float(w[p>.5].sum()))
    out=[]
    for e in ev:
        if sum(e['l'])<500: continue
        for s in(0,1):
            r=dict(n=name,s=s,f0=e['f0'],f1=e['f1'],p=P(e['x'],e['z'],s),x=e['x'],z=e['z'],lost=e['l'][s],kill=e['l'][1-s],a={},b={})
            for t in(-15,0,15,30,45,60):
                g=e['f1']+t*30
                if F[0]<=g<=F[-1]: r['a'][t]=army(g,s); r['b'][t]=army(g,1-s)
            def eco(o,f0,f1): return sum(q[6] for q in B.values() if q[2]==o and f0<=q[1]<f1 and q[1]-q[0]>450 and q[3] in ECO and any(math.hypot(v[1]-q[4],v[2]-q[5])<=600 for v in tk(min(F,key=lambda k:abs(k-q[1])),1-o).values()))
            r['eco60']=eco(1-s,e['f1'],e['f1']+1800); out.append(r)
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,NM) for r in q]
    json.dump(J,open(sys.argv[1],'w')); print(len(J)//2,'fights')
