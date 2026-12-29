"""Where can a lost unit be?  (#341)  A grid of chances per lost tank, 384 cells, a step every 3 s: it goes on along its last way (dying off over TAU s) and spreads (VAR cells^2 a step); what we look at and find empty is
taken out; the rest is made 1 again.  Against: the clock's one point, and where it was last seen.   python .../doubt.py <folder with fog*/> [VAR TAU]
hit = the unit is really within the 10 best cells (the grid) / within a disc of the same area round the point"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from know import *
N,C=32,384.; XC=(np.arange(N)+.5)*C; GX,GZ=np.meshgrid(XC,XC,indexing='ij'); AG=(9,15,30,60,90); R10=(10*C*C/np.pi)**.5
def cover(l,r):
    """share of each 384 cell in sight or on radar: 3 x 3 points"""
    v=(l|r); o=np.zeros((N,N))
    for a in(64,192,320):
        for b in(64,192,320): o+=v[((np.arange(N)*C+b)//256).astype(int)][:,((np.arange(N)*C+a)//256).astype(int)].T
    return o/9
def step(p,mx,mz,var):
    """p (n,N,N); mean shift in cells, spread: a 3-point kernel each way"""
    for ax,m in((1,mx),(2,mz)):
        m=np.clip(m,-.95,.95)[:,None,None]; a=np.minimum(1,var+m*m); q=np.pad(p,[(0,0)]+[(1,1) if i==ax else (0,0) for i in(1,2)],mode='edge' if False else 'constant'); s=lambda i,j:np.take(q,range(i,j),axis=ax)
        p=s(1,N+1)*(1-a)+s(0,N)*(a+m)/2+s(2,N+2)*(a-m)/2
    return p
def run(a):
    p,s,VAR,TAU,Q0=a; U,B=R.load(p); S,L=see(p,s); out=[]; T={}; sk=sorted(S); j=0; ids={}; P=np.zeros((0,N,N)); I=[]
    for f in sorted(U):
        if f>21400: break
        fresh={}
        while j<len(sk) and sk[j]<=f+15:
            for u,(n,x,z) in S[sk[j]].items():
                if not Q.tank(n) and n!='?': continue
                t=T.get(u)
                if n=='?' and not t: continue
                if t and 0<sk[j]-t[0]<=120: dt=(sk[j]-t[0])/30; w=min(1,dt/3); vx,vz=t[3]+((x-t[1])/dt-t[3])*w,t[4]+((z-t[2])/dt-t[4])*w
                else: vx=vz=0.
                T[u]=[sk[j],x,z,vx,vz,t[5] if t else n]
            j+=1
        E=U[f][1-s]; al={int(u):q for u,q in E.items() if Q.tank(q[0])}
        lost=[u for u,t in T.items() if u in al and f-t[0]>45]; g=min(L,key=lambda q:abs(q-f)) if f not in L else f; cv=cover(*L[g])
        keep=[i for i,u in enumerate(I) if u in set(lost)]; P=P[keep]; I=[I[i] for i in keep]; new=[u for u in lost if u not in I]
        if new:
            q=np.zeros((len(new),N,N))
            for k,u in enumerate(new):
                t=T[u]; d=np.exp(-((GX-t[1])**2+(GZ-t[2])**2)/(2*200.**2)); q[k]=d/d.sum()
            P=np.concatenate([P,q]); I+=new
        if not I: continue
        age=np.array([(f-T[u][0])/30 for u in I]); dec=np.exp(-age/TAU)*3/C; P=step(P,np.array([T[u][3] for u in I])*dec,np.array([T[u][4] for u in I])*dec,VAR)
        P*=1-Q0*cv; m=P.sum((1,2)); bad=m<1e-9
        for k in np.where(bad)[0]: P[k]=1/N/N
        P/=P.sum((1,2))[:,None,None]
        for k,u in enumerate(I):
            for w in AG:
                if w<=age[k]<w+3:
                    x,z=al[u][1],al[u][2]; cx,cz=min(N-1,int(x//C)),min(N-1,int(z//C)); h=P[k]; o=np.sort(h.ravel())[::-1]; t=T[u]; near=(np.hypot(GX-x,GZ-z)<=700)
                    go=min(age[k]*.75,7.2)*max(0,min(1,1-(age[k]-20)/15)); ex,ez=t[1]+t[3]*go,t[2]+t[4]*go
                    out.append((w,h[cx,cz]>=o[9],h[near].sum(),np.hypot(ex-x,ez-z)<=R10,np.hypot(t[1]-x,t[2]-z)<=R10,-np.log(max(h[cx,cz],1e-6)),int(np.searchsorted(np.cumsum(o),.9)+1),h[cx,cz]>1e-6,int(np.searchsorted(np.cumsum(o),.9)+1)>=np.sum(h>h[cx,cz])+1))
    return out
if __name__=='__main__':
    G=games(sys.argv[1]); A,Bt=G[::2],G[1::2]
    def show(g,v,t,q=.95,tab=False):
        with ProcessPoolExecutor(7) as ex: Z=np.array([r for z in ex.map(run,[(p,s,v,t,q) for p in g for s in(0,1)]) for r in z],float)
        if tab:
            for w in AG:
                r=Z[Z[:,0]==w]; print('  lost %2d s (n %5d): in the 10 best cells %2.0f%% | disc round the clock\'s point %2.0f%%, round last seen %2.0f%% | chance given to within 700 of it %2.0f%% | the 90%% area = %3.0f cells, holds it %2.0f%%'%(w,len(r),*(100*r[:,[1,3,4,2]].mean(0)),np.median(r[:,6]),100*r[:,8].mean()))
        return Z[:,5].mean(),len(Z)
    if len(sys.argv)>3: show(Bt,float(sys.argv[2]),float(sys.argv[3]),tab=True); sys.exit()
    for v,t in((.05,8),(.1,8),(.2,8),(.1,3),(.1,15),(.2,15),(.3,15),(.2,25)): print('VAR %.2f TAU %2d: surprise %.3f n %d'%(v,t,*show(A[::2],v,t)),flush=True)
