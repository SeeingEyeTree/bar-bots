"""Allowed paths to value (#309 #310, study 2026-12-26_paths_to_value.md): where can THIS group get to before it is outgunned there?  Paper only.
shut(cell) = the second at which more than KEEP x the group's strength of theirs can be there: known units at their own speed (+ REACT s), known towers, and what known nanos beside labs add (NANO strength a second each).
A path is allowed when every cell on it is reached before it shuts (Dijkstra with arrival times: a cell only ever gets worse, so the soonest way is the best way).  stay(cell) = shut - arrival.
TRIPS  raids (raids.py, both sides) traced back to where they left their army; the clock is asked at that moment, under fog.
python .../paths.py [--out f.json] [--par n]   (CLOCK_FOG = recordings; names u_* / v_* / n_*)"""
import sys,os,json,math,heapq
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run as K, raids as R
CELL,N=384,32; HORIZON=120
P0=dict(KEEP=1.5,REACT=0.,NANO=7.,REACH=500,AIR=0.,PIN=.3,PUSH=0.)          # PUSH: within PUSH of their lab nanos the labs work at what they can make when pushed: 31 strength a nano a second, or all their known mex metal (2.55 strength a metal), the smaller
          # PIN: how much one of theirs counts while the REST of our army holds it (1 = as free as any)
XS=(np.arange(N)+.5)*CELL; CX,CZ=np.meshgrid(XS,XS,indexing='ij')
ASSAULT={'corraid','correap','corgator','armflash','armstump','armlatnk','armfast','armbull'}      # who may go into their ground (user: "banishers can't dive into enemy positions, they are not assault units ... let's just worry about assault units")
tank=lambda n:n not in R.NO and n!='corfav'
sp=lambda n:max(20,K.ST.get(n,{}).get('speed') or 60)
def picture(c,own,figs):
    """what the clock knows, as plain lists: movers (x,z,strength,speed), towers (x,z,strength,range), nanos beside labs (x,z), eco (x,z,value), their Shurikens if they hold the air"""
    mv=[(t.x,t.z,t.k.w,t.k.speed) for t in c.tracks.values() if t.k and t.k.w>0 and not t.k.air]; b=list(c.builds.values())
    tw=[(q.x,q.z,q.k.w,q.k.range) for q in b if q.k.w>0]; lab=[(q.x,q.z) for q in b if q.k.name in R.LAB]; nano=[(q.x,q.z) for q in b if q.k.name=='cornanotc' and any(math.hypot(q.x-x,q.z-z)<600 for x,z in lab)]
    eco=[(q.x,q.z,q.k.v) for q in b if q.k.w==0 and q.k.aa==0 and q.k.name not in R.LAB and q.k.name!='cornanotc']
    air=[(t.x,t.z) for t in c.tracks.values() if t.k and t.k.a2g and t.age<=60]; ff=sum(1 for t in c.tracks.values() if t.k and t.k.fig and t.age<=60)
    inc=2.4*sum(q.k.name=='cormex' for q in b)+9.6*sum(q.k.name=='cormoho' for q in b)
    mm=[t.k.m for t in c.tracks.values() if t.k and t.k.w>0 and not t.k.air]; tm=[q.k.m for q in b if q.k.w>0]      # (their metal, in the order of mv and tw)
    bld=[(q.x,q.z,q.k.name) for q in b]; con=[(t.x,t.z,t.k.name) for t in c.tracks.values() if t.k and t.k.name in R.BLD and t.age<=3]; com=[(t.x,t.z) for t in c.tracks.values() if t.k and t.k.com and t.age<=30]
    return dict(bld=bld,con=con,com=com,mm=mm,tm=tm,inc=inc,mv=mv,tw=tw,nano=nano,lab=lab,eco=eco,air=air if ff>figs else [])
def pinned(pic,r=1200):
    """0-1 per mover: our rest within r of it, against theirs around it: it cannot turn away without giving that fight up"""
    if not pic.get('rest') or not pic['mv']: return [0.]*len(pic['mv'])
    a=np.array(pic['rest'],float); e=np.array(pic['mv'],float); o=(a[None,:,2]*(np.hypot(e[:,None,0]-a[None,:,0],e[:,None,1]-a[None,:,1])<=r)).sum(1); t=(e[None,:,2]*(np.hypot(e[:,None,0]-e[None,:,0],e[:,None,1]-e[None,:,1])<=r)).sum(1)
    return list(np.minimum(1,o/np.maximum(1,t)))
def shut_map(pic,w,P=P0): return field(pic,w,P)[0]
def field(pic,w,P=P0):
    if P.get('PUSH') and pic['nano']:
        a=field(pic,w,dict(P,PUSH=0)); b=field(pic,w,dict(P,PUSH=0,NANO=max(P['NANO'],min(31.,2.55*pic['inc']/len(pic['nano']))))); near=np.zeros((N,N),bool)
        for x,z in pic['nano']: near|=np.hypot(CX-x,CZ-z)<=P['PUSH']
        return np.where(near,b[0],a[0]),np.where(near[None],b[1],a[1]),np.where(near[None],b[2],a[2])
    """seconds until each cell has more than KEEP*w of theirs (HORIZON = not in that time)"""
    lim=P['KEEP']*w; fix=np.zeros((N,N)); T,W=[],[]
    for x,z,q,r in pic['tw']: fix+=q*(np.hypot(CX-x,CZ-z)<=r+200)
    held=pinned(pic) if P['PIN']<1 else None
    for i,(x,z,q,v) in enumerate(pic['mv']):
        if held is not None: q*=1-(1-P['PIN'])*held[i]
        d=np.maximum(0,np.hypot(CX-x,CZ-z)-P['REACH'])*1.15/v; T.append(np.where(d>0,d+P['REACT'],0)); W.append(q)
    if P['AIR']:
        for x,z in pic['air']: T.append(np.maximum(0,np.hypot(CX-x,CZ-z)-400)/270+P['REACT']); W.append(P['AIR'])
    if P['NANO'] and pic['nano']:                                  # what a nano makes in each 10 s, driving at 75
        for x,z in pic['nano']:
            d=np.maximum(0,np.hypot(CX-x,CZ-z)-P['REACH'])*1.15/75
            for s in range(5,HORIZON,10): T.append(d+s); W.append(P['NANO']*10)
    if not T: return np.where(fix>lim,0.,HORIZON),fix[None],np.zeros((1,N,N))
    T=np.array(T); W=np.array(W,float); o=np.argsort(T,0); t=np.take_along_axis(T,o,0); s=fix+np.cumsum(W[o],0); i=np.argmax(s>lim,0); hit=(s>lim).any(0)
    return np.where(fix>lim,0.,np.where(hit,np.minimum(HORIZON,np.take_along_axis(t,i[None],0)[0]),HORIZON)),np.concatenate([fix[None],s]),np.concatenate([np.full((1,N,N),-1.),t])
ij=lambda x,z:(min(N-1,max(0,int(x//CELL))),min(N-1,max(0,int(z//CELL))))
NB=[(a,b,math.hypot(a,b)) for a in(-2,-1,0,1,2) for b in(-2,-1,0,1,2) if (a,b)!=(0,0) and math.gcd(a,b)==1]
def reach(shut,x,z,speed,free=900):
    """soonest arrival at every cell by allowed paths (inf = none), and the way back; within `free` of the start all cells are allowed (it stands there already)"""
    arr=np.full((N,N),np.inf); prev={}; s=ij(x,z); arr[s]=0; h=[(0.,s)]; ok0=np.hypot(CX-x,CZ-z)<=free
    while h:
        t,(i,j)=heapq.heappop(h)
        if t>arr[i,j] or t>HORIZON: continue
        for a,b,l in NB:
            p,q=i+a,j+b
            if 0<=p<N and 0<=q<N:
                u=t+l*CELL/speed
                if u<arr[p,q] and (ok0[p,q] or u<shut[p,q]) and (max(abs(a),abs(b))<2 or ok0[i+a//2 if a%2==0 else i+(a>0)-(a<0),j+b//2 if b%2==0 else j+(b>0)-(b<0)] or u<shut[min(N-1,max(0,i+round(a/2))),min(N-1,max(0,j+round(b/2)))]): arr[p,q]=u; prev[p,q]=(i,j); heapq.heappush(h,(u,(p,q)))
    return arr,prev
def quiet(F,x,z,speed,w,care=4.,free=900):
    """the way on which the fewest of them can meet the group: cost = seconds x (1 + care x their strength there by then / ours); only allowed cells.  arrival times, way back, worst ratio met on the way"""
    sh,S,T=F; cost=np.full((N,N),np.inf); arr=np.full((N,N),np.inf); worst=np.zeros((N,N)); prev={}; s=ij(x,z); cost[s]=arr[s]=0; h=[(0.,s)]; ok0=np.hypot(CX-x,CZ-z)<=free; done=set()
    while h:
        c,(i,j)=heapq.heappop(h)
        if (i,j) in done: continue
        done.add((i,j)); t=arr[i,j]
        for a,b,l in NB:
            p,q=i+a,j+b
            if 0<=p<N and 0<=q<N and (p,q) not in done:
                u=t+l*CELL/speed
                if u>HORIZON or not(ok0[p,q] or u<sh[p,q]): continue
                e=S[np.searchsorted(T[:,p,q],u,'right')-1,p,q]/max(1,w); d=c+l*CELL/speed*(1+care*e)
                if d<cost[p,q]: cost[p,q]=d; arr[p,q]=u; prev[p,q]=(i,j); worst[p,q]=max(worst[i,j],0 if ok0[p,q] else e); heapq.heappush(h,(d,(p,q)))
    return arr,prev,worst
def exposure(F,w,pts):
    """mean over the way [(seconds, x, z)] of their strength that can be there by then / ours"""
    sh,S,T=F; o=[]
    for t,x,z in pts: p,q=ij(x,z); o.append(min(5.,S[np.searchsorted(T[:,p,q],t,'right')-1,p,q]/max(1,w)))
    return float(np.mean(o)) if o else None
def way(prev,g):
    o=[g]
    while o[-1] in prev: o.append(prev[o[-1]])
    return [(XS[i],XS[j]) for i,j in o[::-1]]
def value(pic,shut,arr,m,rate=.025):
    """per cell: eco within 700 the group can kill while it is open there, by the time it takes"""
    V=np.zeros((N,N))
    for x,z,v in pic['eco']: V+=v*(np.hypot(CX-x,CZ-z)<=700)
    stay=np.where(np.isfinite(arr),np.minimum(60,shut-np.where(np.isfinite(arr),arr,0)),0); k=max(.1,rate*m); got=np.where(stay>=3,np.minimum(V,k*stay),0)
    return got/(np.where(np.isfinite(arr),arr,1e9)+np.minimum(60,V/k)+10),V,stay
def straight(shut,x,z,gx,gz,speed,t0=0,free=900):
    """share of the straight line that is open when the group gets there"""
    L=math.hypot(gx-x,gz-z)*1.0; k=max(1,int(L/150)); o=[]
    for i in range(k+1):
        a,b=x+(gx-x)*i/k,z+(gz-z)*i/k
        if math.hypot(a-x,b-z)>free: o.append(t0+math.hypot(a-x,b-z)/speed<shut[ij(a,b)])
    return float(np.mean(o)) if o else None
def med(v): return float(np.median([q[1] for q in v])),float(np.median([q[2] for q in v]))
def trips(U,B,p,side,m0=5.5,m1=14):
    """raids traced back to where they left the rest: start frame, units, the way (3 s steps)"""
    F=sorted(U); out=[]
    for r in R.run(p,side,m0,m1):
        if r['m']<250 or r['f0'] not in U: continue
        i0=F.index(r['f0']); s=i0; far=None; at=U[r['f0']][side]; us={u for u in r['u'] if u in at and tank(at[u][0]) and math.hypot(at[u][1]-r['x0'],at[u][2]-r['z0'])<=900}     # (not who joined later)
        if not us: continue
        for i in range(i0,max(0,i0-30)-1,-1):
            me=U[F[i]][side]; g=[me[u] for u in us if u in me]; rest={u:v for u,v in me.items() if u not in us and tank(v[0])}
            if len(g)<max(1,.6*len(us)) or not rest: break
            x,z=med(g)
            if sum(math.hypot(v[1]-x,v[2]-z)<700 for v in g)<.6*len(g): break
            s=i; big=max(R.groups(rest),key=lambda q:sum(R.cost(rest[u][0]) for u in q)); bx,bz=med([rest[u] for u in big]); near=min(math.hypot(rest[u][1]-x,rest[u][2]-z) for u in big)
            if near<700: far=(bx,bz); break
        out.append(dict(r=r,f=F[s],left=far,ids=[u for u in us if u in U[F[s]][side]]))
    return out
def ask(c,U,f,side): return picture(c,U[f][side],sum(v[0] in('corveng','corvamp') for v in U[f][side].values()))
def one(a):
    name,side=a; p=os.path.join(K.FOG,name,'infolog.txt'); U,B=R.load(p); F=sorted(U); T=[t for t in trips(U,B,p,side) if t['ids'] and not(name[0]=='v' and t['r']['f0']>=21000)]
    q={}
    for t in T: q.setdefault(t['f'],[]).append(t)
    got=K.play(name,side,{},ask={f:(lambda c,f,U,B,lua:(f,ask(c,U,f,side))) for f in q}); pics=dict(got); rows=[]
    for t in T:
        if t['f'] not in pics: continue
        r,f=t['r'],t['f']; me=U[f][side]; g=[me[u] for u in t['ids']]; x,z=med(g); w=sum(K.ms(v[0]) for v in g); m=sum(R.cost(v[0]) for v in g); v_=float(np.median([sp(v[0]) for v in g])); w_=[]
        for h in F:
            if f<=h<=max(r['last'],r['f0'])+90:
                L=[U[h][side][u] for u in t['ids'] if u in U[h][side]]
                if L: w_.append((h,*med(L),len(L)))
        rows.append(dict(name=name,side=side,f=f,f0=r['f0'],left=t['left'],n=len(g),x=x,z=z,w=w,m=m,speed=v_,way=w_,kv=r['kv'],drew=r['max']-r['st'],lost=r['lost']/max(1,r['n']),comp=r['comp'],pic=dict(pics[f],rest=[(v[1],v[2],K.ms(v[0])) for u,v in me.items() if u not in t['ids'] and tank(v[0])]),
            all=[sum(K.ms(v[0]) for v in U[f][s].values() if tank(v[0])) for s in(side,1-side)]))
    return rows
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    A=sys.argv[1:]; g=lambda k,d:A[A.index(k)+1] if k in A else d; NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(int(g('--par','4'))) as ex: rows=[r for q in ex.map(one,[(n,s) for n in NM for s in(0,1)]) for r in q]
    json.dump(rows,open(g('--out',os.path.join(K.FOG,'trips.json')),'w')); print(len(rows),'trips; left an army:',sum(r['left'] is not None for r in rows))
