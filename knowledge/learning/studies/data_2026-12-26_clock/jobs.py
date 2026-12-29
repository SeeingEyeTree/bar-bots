"""What is each side's army doing, and does the enemy step on its ground for free?  (user 2026-12-26: "you can't have army value doing nothing, not covering a raid, creating pressure, raiding ... standing in an area you control changes nothing"; "you can't let the enemy step where they are not allowed to for free"; study 2026-12-26_map_control.md section 12)
CLOCK_FOG=... python .../jobs.py out.json [from s] [to s]     the truth of both sides, every 10 s, tanks by metal; the first that fits:
fire = an enemy tank within its own range + 150, or a tower of theirs in its reach;  raid = a building of theirs within 700;  close = came 200+ nearer in 10 s to an enemy tank within 3000 (to help or to meet it);
edge = ground that is not ours within 500 (nobody near);  way = came 200+ nearer to their base;  behind = an enemy within 1500 and none of the above;  nothing = the rest.  (stood = behind or nothing, and moved under 100)
area = share of the map that is ours if both commit;  fe, fi = metal in 'fire' within 600 of ground that is not ours / further inside
free = metal of their tanks 500+ INSIDE our ground (ours if both commit) with no tank or tower of ours within 900"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
X,Z=CH.XX,CH.ZZ; KIND=('fire','raid','close','edge','way','behind','nothing')
def near(P,T):
    if not len(T): return np.full(len(P),9e9)
    return np.hypot(P[:,None,0]-T[None,:,0],P[:,None,1]-T[None,:,1]).min(1)
def arr(d,ks=None): return np.array([(d[u][1],d[u][2]) for u in (ks if ks is not None else d)],float).reshape(-1,2)
def one(a):
    name,lo,hi=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); FF=sorted(U); out=[]
    fb=[np.median([(q[4],q[5]) for q in B.values() if q[2]==s and q[0]<9000],0) for s in(0,1)]
    for t in range(lo,min(hi,FF[-1]//30-1)+1,10):
        f=min(FF,key=lambda q:abs(q-t*30)); fp=min(FF,key=lambda q:abs(q-f+300)); tk=[{u:v for u,v in U[f][s].items() if Q.tank(v[0])} for s in(0,1)]
        if not tk[0] or not tk[1]: continue
        A=[CH.grow(CH.side(U,B,f,k),X,Z) for k in(0,1)]
        for s in(0,1):
            us,_=CH.held(A[s],A[1-s]); g={(int(a//Q.CELL),int(b//Q.CELL)):v>0 for a,b,v in zip(X,Z,us)}; ours=lambda x,z:g.get((int(x//Q.CELL),int(z//Q.CELL)),False)
            nog=np.array([(a,b) for a,b,v in zip(X,Z,us) if not v>0],float).reshape(-1,2)
            ids=list(tk[s]); P=arr(tk[s]); m=np.array([H.M(tk[s][u][0]) for u in ids],float); E=arr(tk[1-s]); eb=[q for q in B.values() if q[2]==1-s and q[0]<=f<q[1]]; ob=[q for q in B.values() if q[2]==s and q[0]<=f<q[1]]
            tow=lambda bs:np.array([(q[4],q[5],K.ST[q[3]].get('range') or 0) for q in bs if K.ST.get(q[3],{}).get('dps_g',0)>0 and not K.ST[q[3]].get('speed')],float).reshape(-1,3)
            et,ot=tow(eb),tow(ob); O=np.array([U[fp][s].get(u,tk[s][u])[1:3] for u in ids],float); mv=np.hypot(*(P-O).T); on=np.array([ours(x,z) for x,z in E],bool)&(near(E,nog)>500)
            de=near(P,E); dt=(np.hypot(P[:,None,0]-et[None,:,0],P[:,None,1]-et[None,:,1])-et[None,:,2]).min(1) if len(et) else np.full(len(P),9e9)
            rg=np.array([(K.ST.get(tk[s][u][0],{}).get('range') or 300)+150 for u in ids],float); do=near(O,E); d1,d0=np.hypot(*(P-fb[1-s]).T),np.hypot(*(O-fb[1-s]).T)
            k=np.full(len(P),6); k[de<=1500]=5; k[d0-d1>=200]=4; k[near(P,nog)<=500]=3; k[(de<=3000)&(do-de>=200)]=2; k[near(P,np.array([(q[4],q[5]) for q in eb],float).reshape(-1,2))<=700]=1; k[(de<=rg)|(dt<=0)]=0
            em=np.array([H.M(v[0]) for v in tk[1-s].values()],float); an=(near(E,P)<=900)|((np.hypot(E[:,None,0]-ot[None,:,0],E[:,None,1]-ot[None,:,1])-ot[None,:,2]).min(1)<=200 if len(ot) else False)
            dn=near(P,nog); area=float(np.mean(us>0)); out.append(dict(n=name,s=s,t=t,area=area,fe=float(m[(k==0)&(dn<=600)].sum()),fi=float(m[(k==0)&(dn>600)].sum()),m=float(m.sum()),en=float(em.sum()),j=[float(m[k==i].sum()) for i in range(7)],stood=float(m[(k>=5)&(mv<100)].sum()),on=float(em[on].sum()),free=float(em[on&~an].sum())))
    return out
def show(J):
    keys=sorted({(r['n'],r['s']) for r in J}); print('%-12s %4s  %s | %6s | their metal on our ground, metal-min: %6s %6s %5s'%('game side','army','  '.join('%7s'%k for k in KIND),'stood','all','free','share'))
    for n,s in keys:
        L=[r for r in J if (r['n'],r['s'])==(n,s)]; T=sum(r['m'] for r in L); a=sum(r['on'] for r in L)/6; b=sum(r['free'] for r in L)/6
        print('%-10s %d %5.1fk %s | %5.0f%% | %36.0f %6.0f %4.0f%%'%(n,s,T/len(L)/1000,'  '.join('%6.0f%%'%(100*sum(r['j'][i] for r in L)/T) for i in range(7)),100*sum(r['stood'] for r in L)/T,a,b,100*b/max(1,a)))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    lo,hi=(int(sys.argv[2]),int(sys.argv[3])) if len(sys.argv)>3 else (420,840); NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,[(n,lo,hi) for n in NM]) for r in q]
    json.dump(J,open(sys.argv[1],'w')); show(J)
