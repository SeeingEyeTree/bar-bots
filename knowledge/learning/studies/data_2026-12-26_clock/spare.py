"""Were they doing anything there?  (#310, user: "is having 10 brutes in a fight going to change anything in the next 10 seconds?")  python .../spare.py [--par n]  (CLOCK_FOG)
For every trip that left an army (paths.py): the forecast of the fight at that army for the next 10 s with the group and without it (clock's picture; strength within 900 in 10 s; the curve fitted on paper.json's fights of the first 12 games).
ORDINARY  every 30 s, an army of 2,000+ strength with an enemy near: the same share (a random trip's) of it taken away.   ANSWER  their real strength within 2,000 of that army 45 s later against now, after a split and otherwise."""
import sys,os,json,math,random
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run as K, raids as R, paths as Q
A_=float(os.environ.get('CURVE','1.0'))
def curve(paper):
    W=[r for r in json.load(open(paper)) if r[0]=='F' and not(r[1][0]=='v' and r[3]>=21500)]; z=np.array([math.log((r[6]+300)/(r[7]+300)) for r in W]); y=np.array([r[12+5]<r[19+5] for r in W],float); a=1.
    for _ in range(50): p=1/(1+np.exp(-a*z)); a+=((y-p)*z).sum()/((p*(1-p)*z*z).sum())
    return a,len(W)
P=lambda o,e:1/(1+((e+300)/(o+300))**A_)
def there(L,x,z,s=10,r=900): return sum(q[2] for q in L if max(0,math.hypot(q[0]-x,q[1]-z)-r)*1.15<=s*q[3])
def fight(pic,own,x,z):
    """the place where that army meets them: the enemy mover nearest to it"""
    E=pic['mv']+[(a,b,w,1) for a,b,w,_ in pic['tw']]
    if not E: return None
    e=min(E,key=lambda q:math.hypot(q[0]-x,q[1]-z)); d=math.hypot(e[0]-x,e[1]-z)
    if d>1800: return None
    fx,fz=(x+e[0])/2,(z+e[1])/2; return fx,fz,there(own,fx,fz),there(pic['mv'],fx,fz)+sum(w for a,b,w,r in pic['tw'] if math.hypot(a-fx,b-fz)<=r+200)
def one(a):
    name,side=a; p=os.path.join(K.FOG,name,'infolog.txt'); U,B=R.load(p); F=sorted(U); T=[t for t in Q.trips(U,B,p,side) if t['left'] and t['ids'] and not(name[0]=='v' and t['r']['f0']>=21000)]; end=21000 if name[0]=='v' else 25200
    grid=[f for f in F if 9900<=f<end and f%900==0]; fr={t['f'] for t in T}|set(grid); pics=dict(K.play(name,side,{},ask={f:(lambda c,f,U,B,lua:(f,Q.ask(c,U,f,side))) for f in fr})); own=lambda f,no=():[(v[1],v[2],K.ms(v[0]),Q.sp(v[0])) for u,v in U[f][side].items() if Q.tank(v[0]) and u not in no]
    real=lambda f,x,z:sum(K.ms(v[0]) for v in U[f][1-side].values() if Q.tank(v[0]) and math.hypot(v[1]-x,v[2]-z)<=2000); later=lambda f:min(F,key=lambda q:abs(q-f-1350)); out=[]
    for t in T:
        f=t['f']; q=pics.get(f) and fight(pics[f],own(f),*t['left'])
        if q: o1=there(own(f,set(t['ids'])),*q[:2]); out.append(['S',name,side,f,P(q[2],q[3]),P(o1,q[3]),o1/max(1,q[2]),q[2],q[3],(real(later(f),*q[:2])+300)/(real(f,*q[:2])+300),t['r']['f0']])
    for f in grid:
        us={u:v for u,v in U[f][side].items() if Q.tank(v[0])}
        if f not in pics or not us or any(abs(f-t['f'])<1350 for t in T): continue
        g=max(R.groups(us),key=lambda g:sum(K.ms(us[u][0]) for u in g)); q=fight(pics[f],own(f),*Q.med([us[u] for u in g]))
        if q and q[2]>=2000: out.append(['O',name,side,f,P(q[2],q[3]),None,None,q[2],q[3],(real(later(f),*q[:2])+300)/(real(f,*q[:2])+300),0])
    return out
def report(W):
    EVEN=.45; rnd=random.Random(1); S=[r for r in W if r[0]=='S']; O=[r for r in W if r[0]=='O']
    for nm,k in(('user (side 0 of u_/n_)',lambda r:r[2]==0 and r[1][0]!='v'),('v5 alone (side 0 of v_)',lambda r:r[2]==0 and r[1][0]=='v'),('the bots on side 1',lambda r:r[2]==1)):
        s=[r for r in S if k(r)]; o=[r for r in O if k(r)]
        if len(s)<4 or not o: print('%-24s splits %d: too few'%(nm,len(s))); continue
        ds=np.array([r[4]-r[5] for r in s]); do=[]
        for r in o:
            for _ in range(5): h=rnd.choice(s)[6]; do.append((r[4]-P(r[7]*h,r[8]),P(r[7]*h,r[8])))
        dl=np.array([q[1] for q in do]); do=np.array([q[0] for q in do]); a=np.array([r[9] for r in s]); b=np.array([r[9] for r in o])
        print('%-24s splits %2d | forecast there %2d%% -> %2d%% without them | falls under 10 points: %2d%% of splits, %2d%% of %d ordinary moments with the same share gone | what stays is even or better (45%%+): %2d%% of splits, %2d%% ordinary | the group is %2d%% of what is there | theirs near the army 45 s later: x%.2f after a split, x%.2f otherwise (medians)'%(nm,len(s),100*np.mean([r[4] for r in s]),100*np.mean([r[5] for r in s]),100*(ds<.1).mean(),100*(do<.1).mean(),len(o),100*np.mean([r[5]>=EVEN for r in s]),100*(dl>=EVEN).mean(),100*np.mean([1-r[6] for r in s]),np.median(a),np.median(b)))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    A=sys.argv[1:]; NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    pp=os.path.join(K.FOG,'paper.json')
    pp=os.environ.get('PAPER',pp)
    if os.path.exists(pp): A_,n=curve(pp); os.environ['CURVE']=str(A_); print('curve: chance = 1/(1+(theirs/ours)^%.2f), from %d fights'%(A_,n))
    with ProcessPoolExecutor(4) as ex: W=[r for q in ex.map(one,[(n,s) for n in NM for s in(0,1)]) for r in q]
    json.dump(W,open(os.path.join(K.FOG,'spare.json'),'w')); report(W)
