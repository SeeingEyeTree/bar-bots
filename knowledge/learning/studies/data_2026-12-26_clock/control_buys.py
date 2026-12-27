"""Does ground held open their eco, and what holds it?   python .../control_buys.py <dir with recordings and st.json> ..."""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run, raids as R, paths as Q, hold as H
from control_fights import ECO
W=[]
for d in sys.argv[1:]:
    J=json.load(open(os.path.join(d,'st.json')))
    for n in sorted({r['n'] for r in J}):
        U,B=R.load(os.path.join(d,n,'infolog.txt')); F=np.array(sorted(U)); dead=[]
        for q in B.values():
            if q[1]<10**9 and q[1]-q[0]>450 and q[3] in ECO:
                f=F[max(0,np.searchsorted(F,q[1])-1)]
                if any(Q.tank(v[0]) and math.hypot(v[1]-q[4],v[2]-q[5])<=600 for v in U[f][1-q[2]].values()): dead.append((q[1],q[2],q[6]))
        for r in J:
            if r['n']!=n or r['f']+3600>F[-1]: continue
            g=F[np.argmin(abs(F-r['f']-3600))]; am=lambda f,s:sum(H.M(v[0]) for v in U[f][s].values() if Q.tank(v[0])); s=r['s']; sp=[Q.sp(v[0]) for v in U[F[np.argmin(abs(F-r['f']))]][s].values() if Q.tank(v[0])]
            W.append(dict(r,lr=math.log((r['m']+300)/(r['e']+300)),got=sum(c for f,o,c in dead if o==1-s and r['f']<f<=r['f']+3600),lost=sum(c for f,o,c in dead if o==s and r['f']<f<=r['f']+3600),lr2=math.log((am(g,s)+300)/(am(g,1-s)+300)),sp=float(np.mean(sp))))
print(len(W),'looks'); z=lambda v:(np.array(v,float)-np.mean(v))/np.std(v); c=lambda a,b:np.corrcoef(a,b)[0,1]
def fit(y,ks,t):
    X=np.c_[np.ones(len(W)),*[z([r[k] for r in W]) for k in ks]]; b,*_=np.linalg.lstsq(X,y,rcond=None); e=y-X@b; se=np.sqrt(np.diag(np.linalg.inv(X.T@X))*e.var()); print(t,'explains %.0f%% |'%(100*(1-e.var()/y.var())),', '.join('%s %+.2f (%.1f sd)'%(k,b[i+1],b[i+1]/se[i+1]) for i,k in enumerate(ks))); return e
print('A. what holds ground (net, points of 100; effect of one standard deviation)'); y=100*np.array([r['now'] for r in W]); e=fit(y,['lr'],'  army ratio only'); e=fit(y,['lr','bp','bshare','sp'],'  + body forward, share in the body, speed')
for w,ok in(('user',lambda r:r['n'][0]=='u' and r['s']==0),('v5',lambda r:r['n'][0] in'vn' and r['s']==0)): 
    m=np.array([ok(r) for r in W]); e0=y-np.polyval(np.polyfit([r['lr'] for r in W],y,1),[r['lr'] for r in W]); print('  %s at the same army ratio: %+.0f points net'%(w,e0[m].mean()))
print('B. what the next 2 minutes bring'); fit(np.log1p([r['got'] for r in W]),['lr','now'],'  their eco killed (log)'); fit(np.log1p([r['got'] for r in W]),['lr','take','give'],'  their eco killed (log)'); fit(np.log1p([r['lost'] for r in W]),['lr','take','give'],'  our eco lost (log)'); fit(np.array([r['lr2']-r['lr'] for r in W]),['lr','now'],'  change of the army ratio')
for t,lo,hi in(('even army',-.35,.35),('ahead',.35,3)):
    for a_,b_ in((0,.05),(.05,.2),(.2,.4),(.4,1.01)):
        a=[r for r in W if lo<=r['lr']<hi and a_<=r['take']<b_]
        if len(a)>3: print('  %-9s we hold %2d-%2d%% of their half: %3d looks, their eco killed in 2 min: middle %4.0f, 1,000+ in %2d%%'%(t,100*a_,100*min(1,b_),len(a),np.median([r['got'] for r in a]),100*np.mean([r['got']>=1000 for r in a])))
