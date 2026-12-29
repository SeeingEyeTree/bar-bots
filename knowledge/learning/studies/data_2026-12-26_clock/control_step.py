"""One step of 20 s by the main group (the rest stays): which place gains the most net ground (their half we hold - our half they hold), and where did the group really go?  (study 2026-12-26_map_control.md)
rank = share of the places it could step to that hold LESS net ground than the one it went to (.5 = chance).   Only places held now.  half = the group in two halves, each to its best place.
CLOCK_FOG=... python .../control_step.py out.json [step s]"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
XX,ZZ=CH.XX,CH.ZZ; T=np.arange(0,H.H0['H']+1,5); sub=np.array([i for i in range(len(XX)) if (i//Q.N)%2==0 and i%2==0])
def one(a):
    name,step=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if f>=8100]; T0=[f for i,f in enumerate(F) if i==0 or f//(30*step)!=F[i-1]//(30*step)]; home=[]; out=[]
    for s in(0,1): b=[q for q in B.values() if q[2]==s and q[0]<7200]; home.append((float(np.median([q[4] for q in b])),float(np.median([q[5] for q in b]))))
    X,Z=XX[sub],ZZ[sub]; d=[np.hypot(X-x,Z-z) for x,z in home]; pr=[d[s]/(d[0]+d[1]) for s in(0,1)]
    for f in T0:
        g=min(F,key=lambda q:abs(q-f-600))
        if abs(g-f-600)>90: continue
        o=[CH.side(U,B,f,s) for s in(0,1)]
        if min(len(o[0][0]),len(o[1][0]))<4: continue
        A=[CH.grow(q,X,Z) for q in o]
        for s in(0,1):
            ids={u:v for u,v in U[f][s].items() if Q.tank(v[0])}; G=max(R.groups(ids),key=lambda q:sum(H.M(ids[u][0]) for u in q)); G=set(G); still=[u for u in G if u in U[g][s]]
            if len(still)<3: continue
            body=[(ids[u][1],ids[u][2],H.M(ids[u][0]),Q.sp(ids[u][0])) for u in G]; rest=[(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for u,v in ids.items() if u not in G]; bx,bz=np.median([b[0] for b in body]),np.median([b[1] for b in body]); v=np.median([b[3] for b in body]); m=sum(b[2] for b in body)
            tx,tz=np.median([U[g][s][u][1] for u in still]),np.median([U[g][s][u][2] for u in still]); base=CH.grow((rest,o[s][1],o[s][2]),X,Z); far=pr[s]>.5
            full=CH.grow(o[s],XX,ZZ); hold,_=CH.held(full,CH.grow(o[1-s],XX,ZZ)); C=[i for i in range(len(XX)) if math.hypot(XX[i]-bx,ZZ[i]-bz)<=20*v/1.15+200 and hold[i]>0]
            if len(C)<6: continue
            put=lambda a_,x,z,w:a_+w*(np.maximum(0,np.hypot(X-x,Z-z)-500)*1.15/v<=T[:,None])
            def net(a_): h,_=CH.held(a_,A[1-s]); k,_=CH.held(A[1-s],a_); return 100*float((h[far]>0).mean()-(k[~far]>0).mean())
            sc=np.array([net(put(base,XX[i],ZZ[i],m)) for i in C]); b=C[int(sc.argmax())]; now=net(put(base,bx,bz,m)); went=net(put(base,tx,tz,m)); half=net(A[s])
            h1=np.array([net(put(put(base,bx,bz,m/2),XX[i],ZZ[i],m/2)) for i in C]); i1=C[int(h1.argmax())]; b1=put(base,XX[i1],ZZ[i1],m/2); two=max(net(put(b1,XX[i],ZZ[i],m/2)) for i in C)
            e=np.array([XX[b]-bx,ZZ[b]-bz]); w=np.array([tx-bx,tz-bz]); out.append(dict(n=name,s=s,f=f,n_=len(G),lr=math.log((m+sum(r[2] for r in rest)+300)/(sum(u[2] for u in o[1-s][0])+300)),now=now,best=float(sc.max()),went=went,two=float(two),rank=float((sc<went).mean()+.5*(sc==went).mean()),cos=float(e@w/max(1,np.hypot(*e)*np.hypot(*w))),mv=float(np.hypot(*w)),frm=[float(bx),float(bz)],to=[float(XX[b]),float(ZZ[b])],did=[float(tx),float(tz)],top=float((sc>=sc.max()-1).mean())))
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]; st=int(sys.argv[2]) if len(sys.argv)>2 else 40
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,[(n,st) for n in NM]) for r in q]
    json.dump(J,open(sys.argv[1],'w'))
