"""The trust map (#341): how much of theirs that we do not see may be within 700 of a place, and how often is there really a raid (RAID strength = ~4 tanks)?
hidden = the lost ones (doubt2's grid, one per unit) + the never seen (a flow out of their labs, moved the same way, taken out where we look; its size = UN x what we know lives, or what we made ourselves)
python .../trust.py <folder>      tuned on half the games, shown on the others.   Against: seconds since we looked; the clock's kind of point (last seen, driven on 7 s)"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from doubt2 import *
import pickle
RAID=1000; DK=np.array([[np.hypot(a,b)*C<=700 for b in(-2,-1,0,1,2)] for a in(-2,-1,0,1,2)],float)
def disc(h):
    q=np.pad(h,2); return sum(q[a:a+N,b:b+N] for a in range(5) for b in range(5) if DK[a,b])
TURN,STAND,SP,Q0,LEAN=.3,.1,1.,.85,1.4; LAB=('corvp','coravp','armvp','armavp','corlab','armlab')
def play(a):
    p,s=a; U,B=R.load(p); S,L=see(p,s); T={}; sk=sorted(S); j=0; P=np.zeros((0,9,N,N)); I=[]; bs=[np.median([(q[4],q[5]) for q in B.values() if q[2]==t and q[0]<9000],0) for t in(0,1)]
    hx,hz=bs[s]; hd=np.maximum(300,np.hypot(GX-hx,GZ-hz)); WT=np.array([np.exp(LEAN*((hx-GX)*x+(hz-GZ)*z)/hd) for x,z in W8]); WT/=WT.sum(0); un=np.zeros((1,9,N,N)); looked=np.full((N,N),-9e9); out=[]
    def adv(P,v):
        for w,(x,z) in enumerate(W8): P[:,w]=move(P[:,w],v*x,v*z)
        tot=P.sum(1); tn=np.empty_like(P); tn[:,:8]=TURN*(1-STAND)*tot[:,None]*WT[None]; tn[:,8]=TURN*STAND*tot; return P*(1-TURN)+tn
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
        al={int(u):q for u,q in U[f][1-s].items() if Q.tank(q[0])}; cv=cover(*L[f if f in L else min(L,key=lambda q:abs(q-f))]); looked[cv>.6]=f
        lab=[(q[4],q[5]) for q in B.values() if q[2]==1-s and q[0]<=f<q[1] and q[3] in LAB]                # (their labs are found early; the truth here)
        un=adv(un,np.array([80*3/C])); 
        for x,z in lab: un[0,8,min(N-1,int(x//C)),min(N-1,int(z//C))]+=.05/len(lab)
        un*=1-Q0*cv; un*=.985
        lost=[u for u,t in T.items() if u in al and f-t[0]>45]; sl=set(lost); keep=[i for i,u in enumerate(I) if u in sl]; P=P[keep]; I=[I[i] for i in keep]; old=set(I); new=[u for u in lost if u not in old]
        if new:
            q=np.zeros((len(new),9,N,N))
            for k,u in enumerate(new):
                t=T[u]; d=np.exp(-((GX-t[1])**2+(GZ-t[2])**2)/(2*180.**2)); d/=d.sum(); v=np.hypot(t[3],t[4])
                if v<15: q[k,8]=d*.6; q[k,:8]=d*.05
                else:
                    c=np.array([(t[3]*x+t[4]*z)/v for x,z in W8]); c=np.maximum(0,c-.6); c/=c.sum(); q[k,:8]=c[:,None,None]*d*.92; q[k,8]=d*.08
            P=np.concatenate([P,q]); I+=new
        if I:
            P=adv(P,np.minimum(.95,np.array([Q.sp(T[u][5]) for u in I])*SP*3/C)); P*=1-Q0*cv; m=P.sum((1,2,3)); P[m<1e-9]=1/9/N/N; P/=P.sum((1,2,3))[:,None,None,None]
        if f%450 or f<9000: continue
        seen=[u for u,t in T.items() if u in al and f-t[0]<=45]; W=lambda us:sum(K.ms(al[u][0]) for u in us); nev=[u for u in al if u not in T]; own=sum(K.ms(q[0]) for q in U[f][s].values() if Q.tank(q[0]))
        hl=np.zeros((N,N)); pt=np.zeros((N,N)); tr=np.zeros((N,N)); trn=np.zeros((N,N))
        for k,u in enumerate(I): hl+=P[k].sum(0)*K.ms(al[u][0])
        for u in lost: t=T[u]; g=min((f-t[0])/30*.75,7.2); pt[min(N-1,max(0,int((t[1]+t[3]*g)//C))),min(N-1,max(0,int((t[2]+t[4]*g)//C)))]+=K.ms(al[u][0])
        for G_,us in((tr,lost+nev),(trn,nev)):
            for u in us: G_[min(N-1,int(al[u][1]//C)),min(N-1,int(al[u][2]//C))]+=K.ms(al[u][0])
        n=un[0].sum(0); out.append((f,[disc(q).astype(np.float32) for q in(hl,pt,tr,trn,n/max(1e-9,n.sum()))],W(seen),W(lost),W(nev),own,((f-looked)/30).astype(np.float32),cv.astype(np.float32),W([u for u in al if u in T])))
    return os.path.basename(os.path.dirname(p)),s,out
def auc(y,x): o=np.argsort(np.argsort(x,kind='stable'),kind='stable')+1.; n=y.sum(); return (o[y].sum()-n*(n+1)/2)/max(1,n*(len(y)-n))
if __name__=='__main__':
    G=games(sys.argv[1])
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(play,[(p,s) for p in G for s in(0,1)]))
    pickle.dump(Z,open(sys.argv[1]+'/trust.pkl','wb')); names=[os.path.basename(os.path.dirname(p)) for p in G]; A=set(names[::2])
    X=[(n in A,o) for n,s,O in Z for o in O]
    print('never seen, what tells it (median |log error|, tuned half -> other):')
    for nm,g in(('x what we know lives',lambda o:o[8]),('x our own army',lambda o:o[5])):
        r=lambda k:np.array([(o[4]+300)/(g(o)+300) for a,o in X if a==k]); c=np.median(r(True)); e=np.abs(np.log(r(False)/c)); print('  %-22s %.2f  error %.2f'%(nm,c,np.median(e)))
