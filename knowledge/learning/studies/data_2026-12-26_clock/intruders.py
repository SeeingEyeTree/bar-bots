"""Groups of theirs that come within RING of our eco and build power: when did we know, who could have met them, when were they met?  (study 2026-12-26_map_control.md section 6)
CLOCK_FOG=... python .../intruders.py out.json
event  a linked group of their tanks, 240+ metal, whose middle comes within 1300 of a building of ours (eco / build power with 4 more within 1000), not there 9 s before.  Side s = whose base.
known  seconds before that at which half of its metal was known to us (seen, or lost under 10 s) and came nearer;   met = seconds after it entered until our tanks within 700 of it are worth half of it (0 = already)
could  our tanks (metal / its metal) that could be there when it enters, starting when it was known: all, and those not in the main group"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
RING=1300; ECO=lambda n:n in('cormex','cormoho','corwin','corfus','cornanotc','corafus') or n in R.LAB
def one(a):
    name,s=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if f>=7200]; tk=lambda f,k:{u:v for u,v in U[f][k].items() if Q.tank(v[0])}
    got=dict(K.play(name,s,{},ask={f:(lambda c,f,U,B,lua:(f,{int(u):(t.age or 0) for u,t in c.tracks.items()})) for f in F})); base={}
    def core(f):
        k=f//900
        if k not in base:
            b=np.array([(q[4],q[5]) for q in B.values() if q[2]==s and q[0]<=f<q[1] and ECO(q[3])],float)
            base[k]=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5] if len(b) else b
        return base[k]
    dist=lambda b,x,z:float(np.hypot(b[:,0]-x,b[:,1]-z).min()) if len(b) else 9e9; ev=[]; busy={}
    for i,f in enumerate(F):
        if i<4: continue
        b=core(f); en=tk(f,1-s)
        if not en: continue
        for g in R.groups(en):
            m=sum(H.M(en[u][0]) for u in g)
            if m<240: continue
            x,z=Q.med([en[u] for u in g])
            if dist(b,x,z)>RING or any(busy.get(u,-9e9)>f-900 for u in g): 
                for u in g:
                    if u in busy and dist(b,x,z)<=RING: busy[u]=f
                continue
            p=U[F[i-3]][1-s]; o=[p[u] for u in g if u in p]
            if not o or dist(b,*Q.med(o))<=RING: 
                for u in g: busy[u]=f
                continue
            for u in g: busy[u]=f
            known=0
            for j in range(i,max(0,i-20),-1):
                kn=got.get(F[j],{}); q=U[F[j]][1-s]; mk=sum(H.M(en[u][0]) for u in g if u in q and kn.get(int(u),99)<10)
                if mk<.5*m: break
                known=(f-F[j])/30
            t0=min(F,key=lambda q:abs(q-(f-known*30))); us=tk(t0,s); main=set(max(R.groups(us),key=lambda q:sum(H.M(us[u][0]) for u in q))) if us else set(); c=[0,0]
            for u,v in us.items():
                if (math.hypot(v[1]-x,v[2]-z)-400)*1.15/Q.sp(v[0])<=known+5: c[0]+=H.M(v[0]); c[1]+=H.M(v[0])*(u not in main)
            met=None; live=set(g); killed=0; end=f
            for j in range(i,min(len(F),i+20)):
                q=U[F[j]][1-s]; L=[q[u] for u in live if u in q]
                if not L: end=F[j]; met=met if met is not None else (F[j]-f)/30; break
                xx,zz=Q.med(L); end=F[j]
                if met is None and sum(H.M(v[0]) for v in tk(F[j],s).values() if math.hypot(v[1]-xx,v[2]-zz)<=700)>=.5*sum(H.M(v[0]) for v in L): met=(F[j]-f)/30
            for q in B.values():
                if q[2]==s and f<=q[1]<=f+1800 and q[1]-q[0]>450:
                    g_=U[min(F,key=lambda k:abs(k-q[1]))][1-s]
                    if any(u in g_ and math.hypot(g_[u][1]-q[4],g_[u][2]-q[5])<=600 for u in g): killed+=q[6]
            army=sum(H.M(v[0]) for v in us.values()); ev.append(dict(n=name,s=s,f=f,m=m,k=len(g),x=x,z=z,known=known,could=c[0]/m,rear=c[1]/m,met=met,eco=killed,army=army,main=sum(H.M(us[u][0]) for u in main)/max(1,army),dead=sum(1 for u in g if u not in U[min(F,key=lambda k:abs(k-f-900))][1-s])/len(g)))
    return ev
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,[(n,0) for n in NM]) for r in q]
    json.dump(J,open(sys.argv[1],'w'))
