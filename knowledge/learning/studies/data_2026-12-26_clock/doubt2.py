"""doubt.py with a way each: a lost unit drives on (8 ways) or stands; every 3 s it changes its mind with chance TURN (a share STAND of those stop, the others take any way, LEAN = how much rather toward the side that looks for it).
python .../doubt2.py <folder> [TURN STAND SPEED Q LEAN]     without numbers: a sweep on half the games"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from doubt import *
W8=[(np.cos(a),np.sin(a)) for a in np.arange(8)*np.pi/4]
def move(h,mx,mz):
    """h (n,N,N) shifted by (mx,mz) cells (|m| <= .95, one per unit), a part of each cell goes over"""
    for ax,m in((1,mx),(2,mz)):
        m=m[:,None,None]; q=np.pad(h,[(0,0)]+[(1,1) if i==ax else (0,0) for i in(1,2)]); s=lambda i,j:np.take(q,range(i,j),axis=ax); h=s(1,N+1)*(1-abs(m))+s(0,N)*np.maximum(m,0)+s(2,N+2)*np.maximum(-m,0)
    return h
def run2(a):
    p,s,TURN,STAND,SP,Q0,LEAN,full=a; U,B=R.load(p); S,L=see(p,s); out=[]; T={}; sk=sorted(S); j=0; P=np.zeros((0,9,N,N)); I=[]; hx,hz=np.median([(q[4],q[5]) for q in B.values() if q[2]==s and q[0]<9000],0); hd=np.maximum(300,np.hypot(GX-hx,GZ-hz)); WT=np.array([np.exp(LEAN*((hx-GX)*x+(hz-GZ)*z)/hd) for x,z in W8]); WT/=WT.sum(0)
    for f in sorted(U):
        if f>21400: break
        while j<len(sk) and sk[j]<=f+15:
            for u,(n,x,z) in S[sk[j]].items():
                t=T.get(u)
                if n=='?' and not t or n!='?' and not Q.tank(n): continue
                if t and 0<sk[j]-t[0]<=120: dt=(sk[j]-t[0])/30; w=min(1,dt/3); vx,vz=t[3]+((x-t[1])/dt-t[3])*w,t[4]+((z-t[2])/dt-t[4])*w
                else: vx=vz=0.
                T[u]=[sk[j],x,z,vx,vz,t[5] if t else n]
            j+=1
        al={int(u):q for u,q in U[f][1-s].items() if Q.tank(q[0])}
        lost=[u for u,t in T.items() if u in al and f-t[0]>45]; sl=set(lost); cv=cover(*L[f if f in L else min(L,key=lambda q:abs(q-f))])
        keep=[i for i,u in enumerate(I) if u in sl]; P=P[keep]; I=[I[i] for i in keep]; old=set(I); new=[u for u in lost if u not in old]
        if new:
            q=np.zeros((len(new),9,N,N))
            for k,u in enumerate(new):
                t=T[u]; d=np.exp(-((GX-t[1])**2+(GZ-t[2])**2)/(2*180.**2)); d/=d.sum(); v=np.hypot(t[3],t[4])
                if v<15: q[k,8]=d*.6; q[k,:8]=d*.05
                else:
                    c=np.array([(t[3]*x+t[4]*z)/v for x,z in W8]); c=np.maximum(0,c-.6); c/=c.sum(); q[k,:8]=c[:,None,None]*d*.92; q[k,8]=d*.08
            P=np.concatenate([P,q]); I+=new
        if not I: continue
        v=np.array([Q.sp(T[u][5]) for u in I])*SP*3/C; v=np.minimum(v,.95)
        for w,(x,z) in enumerate(W8): P[:,w]=move(P[:,w],v*x,v*z)
        tot=P.sum(1); tn=np.empty_like(P); tn[:,:8]=TURN*(1-STAND)*tot[:,None]*WT[None]; tn[:,8]=TURN*STAND*tot; P=P*(1-TURN)+tn
        P*=1-Q0*cv; m=P.sum((1,2,3)); P[m<1e-9]=1/9/N/N; P/=P.sum((1,2,3))[:,None,None,None]; H=P.sum(1)
        for k,u in enumerate(I):
            age=(f-T[u][0])/30
            for w in AG:
                if w<=age<w+3:
                    x,z=al[u][1],al[u][2]; cx,cz=min(N-1,int(x//C)),min(N-1,int(z//C)); h=H[k]; o=np.sort(h.ravel())[::-1]; n9=int(np.searchsorted(np.cumsum(o),.9)+1); t=T[u]
                    out.append((w,h[cx,cz]>=o[9],h[np.hypot(GX-x,GZ-z)<=700].sum(),0,0,-np.log(max(h[cx,cz],1e-6)),n9,0,n9>=np.sum(h>h[cx,cz])+1))
    return out
def show(g,c,tab=False):
    with ProcessPoolExecutor(7) as ex: Z=np.array([r for z in ex.map(run2,[(p,s,*c,0) for p in g for s in(0,1)]) for r in z],float)
    if tab:
        for w in AG:
            r=Z[Z[:,0]==w]; print('  lost %2d s (n %5d): in the 10 best cells %2.0f%% | chance given to within 700 of it %2.0f%% | the 90%% area = %3.0f cells, holds it %2.0f%%'%(w,len(r),*(100*r[:,[1,2]].mean(0)),np.median(r[:,6]),100*r[:,8].mean()))
    return Z[:,5].mean(),len(Z)
if __name__=='__main__':
    G=games(sys.argv[1]); A,Bt=G[::2],G[1::2]
    if len(sys.argv)>2: print(sys.argv[2:],'surprise %.3f n %d'%show(Bt,[float(x) for x in sys.argv[2:7]],True)); sys.exit()
    for c in((.3,.1,1,.85,0),(.3,.1,1,.85,.7),(.3,.1,1,.85,1.4),(.3,.1,1,.85,2.5),(.2,.1,1,.85,1.4),(.45,.1,1,.85,1.4),(.3,.2,1,.85,1.4),(.3,.1,.9,.85,1.4)): print(c,'surprise %.3f n %d'%show(A[::3],c),flush=True)
