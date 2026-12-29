"""Where should the army stand to hold the most ground near the enemy, and where does it stand?  (user 2026-12-26: "you fight in the middle since it lets you swap to either side faster but you are fighting for the most area near the enemy really")
Every step s, both sides, everything known.  A(where) = share of THEIR half (p > .5) we hold less the share of OUR half they hold (hold.py after()): take - give.  now = as the units stand; best = all of the army at the one place (384 grid) that gives the most; the place itself must be held.
CLOCK_FOG=... python .../control_stand.py out.json [step]"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
XX,ZZ=CH.XX,CH.ZZ; T=np.arange(0,H.H0['H']+1,5)
def one(a):
    name,step=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if f>=6300]; F=[f for i,f in enumerate(F) if i==0 or f//(30*step)!=F[i-1]//(30*step)]; home=[]; out=[]
    for s in(0,1): b=[q for q in B.values() if q[2]==s and q[0]<7200]; home.append((float(np.median([q[4] for q in b])),float(np.median([q[5] for q in b]))))
    d=[np.hypot(XX-x,ZZ-z) for x,z in home]; ax=np.array([home[1][0]-home[0][0],home[1][1]-home[0][1]]); L=np.hypot(*ax); ax=ax/L; pr=[d[s]/(d[0]+d[1]) for s in(0,1)]; cand=np.arange(0,len(XX),2)
    for f in F:
        o=[CH.side(U,B,f,s) for s in(0,1)]
        if min(len(o[0][0]),len(o[1][0]))<3: continue
        A=[CH.grow(q,XX,ZZ) for q in o]
        for s in(0,1):
            far=pr[s]>.5; h,_=CH.held(A[s],A[1-s]); ho,_=CH.held(A[1-s],A[s]); our=~far; take=float((h[far]>0).mean()); give=float((ho[our]>0).mean()); now=take-give; own=np.array([u[:4] for u in o[s][0]],float); m=own[:,2].sum(); base=CH.grow(([],o[s][1],o[s][2]),XX,ZZ); vs={}
            for v,w in zip(own[:,3],own[:,2]): vs[v]=vs.get(v,0)+w
            best=(-9,0); sc=np.full(len(cand),-1.); tg=np.zeros((len(cand),2))
            for i,c in enumerate(cand):
                if pr[s][c]>.8: continue
                D=np.maximum(0,np.hypot(XX-XX[c],ZZ-ZZ[c])-500)*1.15; a_=base.copy()
                for v,w in vs.items(): a_+=w*(D[None]<=T[:,None]*v)
                h2,_=CH.held(a_,A[1-s]); 
                h3,_=CH.held(A[1-s],a_)
                if h2[c]>0: tg[i]=((h2[far]>0).mean(),(h3[our]>0).mean()); sc[i]=tg[i][0]-tg[i][1]
                if sc[i]>best[0]: best=(sc[i],c)
            gx,gz=(own[:,0]*own[:,2]).sum()/m,(own[:,1]*own[:,2]).sum()/m; c=best[1]; g=max(R.groups({i:('x',u[0],u[1]) for i,u in enumerate(own)}),key=lambda g:sum(own[i][2] for i in g)); mg=own[g]; bx,bz=(mg[:,0]*mg[:,2]).sum()/mg[:,2].sum(),(mg[:,1]*mg[:,2]).sum()/mg[:,2].sum(); lat=lambda x,z:float((x-home[0][0])*-ax[1]+(z-home[0][1])*ax[0])/L; pp=lambda x,z:(lambda a,b:a/(a+b))(math.hypot(x-home[s][0],z-home[s][1]),math.hypot(x-home[1-s][0],z-home[1-s][1]))
            j=int(np.argmin(np.hypot(XX[cand]-bx,ZZ[cand]-bz))); bi=int(np.argmax(sc)); mid=int(np.argmin(np.hypot(XX[cand]-(home[0][0]+home[1][0])/2,ZZ[cand]-(home[0][1]+home[1][1])/2))); out.append(dict(take=take,give=give,btake=float(tg[bi][0]),bgive=float(tg[bi][1]),mid=float(sc[mid]),n=name,s=s,f=f,m=float(m),e=float(sum(u[2] for u in o[1-s][0])),now=now,best=float(best[0]),at=[float(XX[c]),float(ZZ[c])],p=pp(XX[c],ZZ[c]),lat=lat(XX[c],ZZ[c]),body=[float(bx),float(bz)],bp=pp(bx,bz),blat=lat(bx,bz),bshare=float(mg[:,2].sum()/m),there=float(sc[j]),off=float(math.hypot(XX[c]-bx,ZZ[c]-bz))))
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]; st=int(sys.argv[2]) if len(sys.argv)>2 else 45
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,[(n,st) for n in NM]) for r in q]
    json.dump(J,open(sys.argv[1],'w')); print(len(J),'looks')
