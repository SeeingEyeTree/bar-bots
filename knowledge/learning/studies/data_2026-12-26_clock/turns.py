"""Both sides at given moments: tanks, air, cons, mexes, metal killed since the last moment, and whose ground it is.  (study 2026-12-26_user_mirror2.md)   CLOCK_FOG=... python .../turns.py <name> <side> 3:57 4:30 ...
ground = share of the map that is ours / theirs if both commit;  middle = whose the 1500 round the map's middle is (-1..1);  gate = the same on their side of the middle, 1500-3500 toward their base"""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
n,s=sys.argv[1],int(sys.argv[2]); T=[int(a)*60+int(b) for a,b in(q.split(':') for q in sys.argv[3:])]; U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); FF=sorted(U); X,Z=CH.XX,CH.ZZ
fb=[np.median([(q[4],q[5]) for q in B.values() if q[2]==k and q[0]<9000],0) for k in(0,1)]; mid=(fb[0]+fb[1])/2; dv=(fb[1-s]-fb[s])/np.hypot(*(fb[1-s]-fb[s])); al=(X-mid[0])*dv[0]+(Z-mid[1])*dv[1]; md=np.hypot(X-mid[0],Z-mid[1])<=1500; gt=(al>1500)&(al<3500)
CON=('corcv','corca','cormuskrat','armcv','armca','corck','corack','coracv','coraca'); pk=[0,0]; pf=0
def kills(lo,hi):
    d=[0,0]; F=[f for f in FF if lo<=f<=hi]
    for a,b in zip(F,F[1:]):
        for k in(0,1): d[k]+=sum(H.M(v[0]) for u,v in U[a][k].items() if Q.tank(v[0]) and u not in U[b][k])
    return d
FA=np.array(FF); COST=lambda q:q[6]        # (the recording's own metal: raids.cost has 10,200 for a Twin Guard, 700 for a nano)
def hit(q,k):                                            # killed, not reclaimed or replaced: a unit of the other side that can shoot within 1000 of it just before
    f=FF[max(0,int(np.searchsorted(FA,q[1]))-1)]; return any(K.ST.get(v[0],{}).get('dps_g',0)>0 and math.hypot(v[1]-q[4],v[2]-q[5])<=1000 for v in U[f][k].values())
print('%5s | %-13s %-9s %-7s %-7s %-7s | %-15s %-15s | %-9s %-6s %-6s'%('time','tanks','Shurikens','fights','cons','mexes','tanks killed','eco+BP killed','ground','middle','gate')); p=0
for t in T:
    f=min(FF,key=lambda q:abs(q-t*30)); w=(s,1-s); c=lambda k,ok:sum(1 for v in U[f][k].values() if ok(v[0])); mm=[sum(H.M(v[0]) for v in U[f][k].values() if Q.tank(v[0])) for k in w]; A=[CH.grow(CH.side(U,B,f,k),X,Z) for k in(0,1)]; us=CH.held(A[s],A[1-s])[0]>0; th=CH.held(A[1-s],A[s])[0]>0; net=us.astype(int)-th.astype(int); d=kills(p,f)
    e=[sum(COST(q) for q in B.values() if q[2]==k and p<q[1]<=f and q[1]-q[0]>300 and hit(q,1-k)) for k in(0,1)]
    v=lambda ok:'%d v %d'%tuple(c(k,ok) for k in w)
    print('%2d:%02d | %-13s %-9s %-7s %-7s %-7s | %-15s %-15s | %-9s %+.2f  %+.2f'%(t//60,t%60,'%d v %d'%tuple(mm),v(lambda a:a=='corbw'),v(lambda a:a in('corveng','corvamp')),v(lambda a:a in CON),'%d v %d'%tuple(sum(1 for q in B.values() if q[2]==k and q[3]in('cormex','cormoho') and q[0]<=f<q[1]) for k in w),'%d for %d'%(d[1-s],d[s]),'%d for %d'%(e[1-s],e[s]),'%d%% v %d%%'%(100*us.mean(),100*th.mean()),net[md].mean(),net[gt].mean())); p=f
