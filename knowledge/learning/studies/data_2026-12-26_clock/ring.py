"""Is the ground within 1300 of our eco ours on the control map (as far as we know), and does it tell what comes?  (study 2026-12-26_map_control.md section 6)   CLOCK_FOG=... python .../ring.py out.json
Every 20 s, side 0: lost = share of the ring's cells theirs if both commit (known enemies only), worst = the largest deficit (metal) in it, the same without our main group; hurt = eco of ours killed in the next 30 s by tanks"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
from intruders import ECO,RING
XX,ZZ=CH.XX,CH.ZZ
def one(name):
    U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if f>=7200]; F=[f for i,f in enumerate(F) if i==0 or f//600!=F[i-1]//600]; allF=sorted(U); out=[]
    pics=dict(K.play(name,0,{},ask={f:(lambda c,f,U,B,lua:(f,Q.ask(c,U,f,0))) for f in F}))
    dead=[(q[1],q[6],q[4],q[5]) for q in B.values() if q[2]==0 and q[1]<10**9 and q[1]-q[0]>450]; hurtby=[]
    for t,c,x,z in dead:
        g=min(allF,key=lambda k:abs(k-t)); 
        if any(Q.tank(v[0]) and math.hypot(v[1]-x,v[2]-z)<=600 for v in U[g][1].values()): hurtby.append((t,c))
    for f in F:
        b=np.array([(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f<q[1] and ECO(q[3])],float)
        if len(b)<5 or f not in pics: continue
        b=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5]; 
        if not len(b): continue
        ring=np.array([np.hypot(b[:,0]-x,b[:,1]-z).min() for x,z in zip(XX,ZZ)])<=RING; X,Z=XX[ring],ZZ[ring]; p=pics[f]; own,nn=H.mine(U,B,f,0); us={u:v for u,v in U[f][0].items() if Q.tank(v[0])}
        if not us: continue
        G=set(max(R.groups(us),key=lambda q:sum(H.M(us[u][0]) for u in q))); rest=[(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for u,v in us.items() if u not in G]; tw=CH.side(U,B,f,0)[2]; E=CH.grow(([(x,z,m,v) for (x,z,_,v),m in zip(p['mv'],p['mm'])],p['nano'],[(x,z,m,r) for (x,z,_,r),m in zip(p['tw'],p['tm'])]),X,Z)
        def look(o):                                      # held against THEIR arrival: 20 s after their first 300 metal is there
            A=CH.grow((o,nn,tw),X,Z); b_,_,t=H.after(E-A,E); lost=np.isfinite(t)&(b_>0); return float(lost.mean()),float(np.where(lost,b_,0).max())
        a=look([u[:4] for u in own]); c=look(rest); out.append(dict(n=name,f=f,lost=a[0],worst=a[1],lost0=c[0],worst0=c[1],main=sum(H.M(us[u][0]) for u in G)/sum(H.M(v[0]) for v in us.values()),hurt=sum(k for t,k in hurtby if f<t<=f+900),cells=int(ring.sum())))
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,NM) for r in q]
    json.dump(J,open(sys.argv[1],'w'))
