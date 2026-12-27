"""What ground does the FRONT control?  (user 2026-12-26: "an overlay of the control the front gives, part of it is to prevent or make leaks take too much time")   Side 0 = us.
front = our tanks more than RING from our eco.  A raid (N of their usual raider, strength W) may leave from any of their groups that big, or from their labs, now.  A cell is OURS when KEEP x W of the front can be there before the raid is;
the raid's soonest way to the ring that only uses cells it reaches first = the leak; its cost = seconds more than with no front.  Home units are not counted (they are what a leak meets afterwards).
python .../front_control.py pic out.png "title|infolog|m:ss" ...      python .../front_control.py games name=infolog ...      python .../front_control.py check name=infolog ..."""
import sys,os,math,heapq,statistics as sm; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q
CELL,N,CX,CZ,XS=Q.CELL,Q.N,Q.CX,Q.CZ,Q.XS; RING=1300; HOR=150
P=dict(NUM=8,KEEP=1.5,REACH=500,REACT=3.,ROAD=1.15,FREE=600)
ECO=lambda n:n in('cormex','cormoho','corwin','corfus','cornanotc','corafus','armmex','armmoho','armwin','armfus','armnanotc','armafus') or n in R.LAB
def core(B,f,side=0):
    b=np.array([(q[4],q[5]) for q in B.values() if q[2]==side and q[0]<=f<q[1] and ECO(q[3])],float)
    if not len(b): return b.reshape(0,2)
    c=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5]; return c if len(c) else b
def near(c,x,z): return float(np.hypot(c[:,0]-x,c[:,1]-z).min())
def shut(front,w,p=P):
    """second at which KEEP x w of the front can be in each cell"""
    if not front: return np.full((N,N),float(HOR))
    T=np.array([np.maximum(0,np.hypot(CX-x,CZ-z)-p['REACH'])*p['ROAD']/v for x,z,s,v in front]); W=np.array([q[2] for q in front]); T=np.where(T>0,T+p['REACT'],0)
    o=np.argsort(T,0); t=np.take_along_axis(T,o,0); s=np.cumsum(W[o],0); i=np.argmax(s>=p['KEEP']*w,0); return np.where(s[-1]>=p['KEEP']*w,np.minimum(HOR,np.take_along_axis(t,i[None],0)[0]),HOR)
def reach(sh,src,speed,goal,free=600):
    """soonest arrival from any of src; the ring's cells are where it ends"""
    arr=np.full((N,N),np.inf); prev={}; h=[]; ok=np.zeros((N,N),bool)
    for x,z in src: c=Q.ij(x,z); arr[c]=0; h.append((0.,c)); ok|=np.hypot(CX-x,CZ-z)<=free
    heapq.heapify(h)
    while h:
        t,(i,j)=heapq.heappop(h)
        if t>arr[i,j] or t>HOR or goal[i,j]: continue
        for a,b,l in Q.NB:
            p,q=i+a,j+b
            if 0<=p<N and 0<=q<N:
                u=t+l*CELL/speed
                if u>=arr[p,q] or not(ok[p,q] or u<sh[p,q]): continue
                if max(abs(a),abs(b))==2:
                    m=(i+(a//2 if abs(a)==2 else 0),j+(b//2 if abs(b)==2 else 0)); k=(i+(a//2 if abs(a)==2 else a),j+(b//2 if abs(b)==2 else b))
                    if not all(ok[c] or u<sh[c] for c in(m,k)): continue
                arr[p,q]=u; prev[p,q]=(i,j); heapq.heappush(h,(u,(p,q)))
    return arr,prev
def moment(U,B,f,p=P):
    c=core(B,f); goal=np.zeros((N,N),bool)
    for x,z in c: goal|=np.hypot(CX-x,CZ-z)<=RING
    own=[(v[1],v[2],K.ms(v[0]),Q.sp(v[0])) for v in U[f][0].values() if Q.tank(v[0])]; front=[q for q in own if near(c,q[0],q[1])>RING]; en={u:v for u,v in U[f][1].items() if Q.tank(v[0])}
    fast=[v[0] for v in en.values() if v[0] in Q.ASSAULT]; kind=os.environ.get('FC_KIND') or max(set(fast),key=lambda n:(fast.count(n),n)) if fast else 'armflash'; w=p['NUM']*K.ms(kind); sp=Q.sp(kind)
    src=[]
    for g in R.groups(en):
        if sum(K.ms(en[u][0]) for u in g)>=w:
            x,z=Q.med([en[u] for u in g])
            if near(c,x,z)>RING: src.append((x,z))
    src+=[(q[4],q[5]) for q in B.values() if q[2]==1 and q[0]<=f<q[1] and q[3] in R.LAB]
    if not src: return None
    sh=shut(front,w,p); a,prev=reach(sh,src,sp,goal,p['FREE']); a0,prev0=reach(np.full((N,N),1e9),src,sp,goal); ring=[(i,j) for i in range(N) for j in range(N) if goal[i,j]]
    f0=[q for q in ring if np.isfinite(a0[q])]; free=min((a0[q] for q in f0),default=None)
    mid=float(np.average([q[1] for q in front],weights=[q[2] for q in front])) if front else float(np.median(c[:,1]))
    leaks={}
    for q in ring:
        if not np.isfinite(a[q]): continue
        o=[q]
        while o[-1] in prev: o.append(prev[o[-1]])
        z=[XS[j] for i,j in o]; fx=float(np.average([r[0] for r in front],weights=[r[2] for r in front])) if front else 6144; k=min(range(len(o)),key=lambda m:abs(XS[o[m][0]]-fx)); s='north' if z[k]<mid else 'south'
        if s not in leaks or a[q]<leaks[s][0]: leaks[s]=(float(a[q]),[(XS[i],XS[j]) for i,j in o[::-1]])
    # ground between: cells outside the ring a raid could be in before it is at the ring; the share the front gets to first
    out=~goal&np.isfinite(a0)&(a0<=(free or 0)+30); ours=out&(sh<=a0)
    return dict(core=c,goal=goal,own=own,front=front,en=en,src=src,kind=kind,w=w,sh=sh,a=a,a0=a0,free=free,leaks=leaks,share=float(ours.sum()/max(1,out.sum())),soon=min((v[0] for v in leaks.values()),default=None))
FR=lambda U,ts:min(U,key=lambda q:abs(q-(int(ts.split(':')[0])*60+int(ts.split(':')[1]))*30))
def row(a):
    """every 10 s from 6:00 to 11:50: share of the ground, seconds the soonest leak costs, and whether a raid (4+ raiders' strength) came into the ring in the next 60 s"""
    name,p=a.split('='); U,B=R.load(p); F=sorted(U); o=[]; inside={}
    G=[f for f in F if 10800<=f<=21300]
    for f in G:
        c=core(B,f) if f//300!=getattr(row,'k',None) else row.c; row.k,row.c=f//300,c; inside[f]={u for u,v in U[f][1].items() if Q.tank(v[0]) and near(c,v[1],v[2])<=RING}
    t=0
    for f in G:
        if f<t: continue
        t=f+300; m=moment(U,B,f)
        if not m or m['free'] is None: continue
        new=set().union(*[inside[g] for g in G if f<g<=f+1800] or [set()])-inside[f]; ty={u:v[0] for g in G if f<=g<=f+1800 for u,v in U[g][1].items()}
        o.append((f,m['share'],m['free'],m['soon'],sum(K.ms(ty[u]) for u in new if u in ty)/m['w'],sum(q[2] for q in m['front'])/m['w'],sum(q[2] for q in m['own'])/m['w'],sorted(m['leaks'])))
    return name,o
def pool(A):
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(5) as ex: return list(ex.map(row,A))
def games(A):
    import json; X=pool(A); json.dump(X,open(os.environ.get('FC_OUT','fc.json'),'w'))
    for name,o in X:
        print('%-7s'%name+' | '.join('%d: %2.0f%% %s'%(m,100*np.mean([r[1] for r in q]),'shut %2.0f%% +%2.0fs'%(100*np.mean([r[3] is None for r in q]),np.mean([r[3]-r[2] for r in q if r[3] is not None] or [0]))) for m in range(6,12) for q in [[r for r in o if m*1800<=r[0]<(m+1)*1800]] if q))
def check(path):
    import json; X=json.load(open(path)); b=[('shut',lambda r:r[3] is None),('+15 s or more',lambda r:r[3] is not None and r[3]-r[2]>=15),('+5 to 15 s',lambda r:r[3] is not None and 5<=r[3]-r[2]<15),('under +5 s',lambda r:r[3] is not None and r[3]-r[2]<5)]
    for t,sel in(('all',lambda n:True),('user',lambda n:not n.startswith('g')),('bot',lambda n:n.startswith('g'))):
        L=[r for n,o in X if sel(n) for r in o]; print(t,len(L),' ; '.join('%s: n %d, half a raid or more in within 60 s %2.0f%%, mean %.2f raids'%(k,len(q),100*np.mean([r[4]>=.5 for r in q]) if q else 0,np.mean([r[4] for r in q]) if q else 0) for k,g in b for q in [[r for r in L if g(r)]]))
if __name__=='__main__':
    if sys.argv[1]=='games': games(sys.argv[2:])
    elif sys.argv[1]=='check': check(sys.argv[2])
    else:
        import front_control_picture as fp; fp.draw(sys.argv[2],sys.argv[3:])
