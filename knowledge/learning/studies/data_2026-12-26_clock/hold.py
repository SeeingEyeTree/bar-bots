"""Who has army value left at a place if both sides commit to it?  (user 2026-12-26, study 2026-12-26_paths_to_value.md section 9)
balance(place, t) = metal of ours that can be there by t (own speed, 1.15 x the straight way) + what our labs send - the same of theirs, as far as our side knows.  Trades are taken as metal for metal, so what is left = the balance; held = it is never below 0 from our arrival on.
python .../hold.py test        every 30 s, every place where both sides stand within 900: did the balance tell who has more army value within 1,200 of it 20 / 30 / 60 s later (fights where 400+ metal died there by then)   (CLOCK_FOG)"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, paths_report as PR
METAL={'corraid':235,'corgator':120,'correap':690,'corlevlr':220,'cormist':155,'corban':1000}
M=lambda n:METAL.get(n) or R.cost(n)
H0=dict(H=int(os.environ.get('HOLD_H','60')),REACH=500,NANO=2.7,EDGE=800,STEP=5)               # NANO: metal of tanks a second a nano beside a lab (the measured average, both sides)
def mine(U,B,f,side):
    """our army and our lab nanos, known exactly"""
    own=[(v[1],v[2],M(v[0]),Q.sp(v[0]),v[0] in Q.ASSAULT) for v in U[f][side].values() if Q.tank(v[0])]; L=[(b[4],b[5]) for b in B.values() if b[2]==side and b[0]<=f<b[1] and b[3] in R.LAB]
    return own,[(b[4],b[5]) for b in B.values() if b[2]==side and b[0]<=f<b[1] and b[3]=='cornanotc' and any(math.hypot(b[4]-x,b[5]-z)<600 for x,z in L)]
def at(pts,P): return np.arange(0,P['H']+1,P['STEP'])
def arrive(units,X,Z,P,ok=None):
    """metal there by each time step: units (x,z,metal,speed), places X,Z (1-d) -> [time, place]"""
    t=at(None,P); o=np.zeros((len(t),len(X)))
    if not units: return o
    a=np.array([u[:4] for u in units],float); d=np.maximum(0,np.hypot(a[:,None,0]-X,a[:,None,1]-Z)-P['REACH'])*1.15/a[:,None,3]; w=a[:,None,2]*(np.ones((len(a),len(X))) if ok is None else ok)
    for i,s in enumerate(t): o[i]=(w*(d<=s)).sum(0)
    return o
def sent(nanos,X,Z,P):
    t=at(None,P); o=np.zeros((len(t),len(X)))
    if not nanos: return o
    a=np.array(nanos,float); d=np.maximum(0,np.hypot(a[:,None,0]-X,a[:,None,1]-Z)-P['REACH'])*1.15/72
    for i,s in enumerate(t): o[i]=(P['NANO']*np.maximum(0,s-d)).sum(0)
    return o
def balance(pic,own,nanos,X,Z,P=H0):
    """[time, place] ours - theirs, and ours alone"""
    X,Z=np.asarray(X,float),np.asarray(Z,float); ok=np.ones((len(own),len(X)))
    if pic['nano'] and own:
        e=np.array(pic['nano'],float); near=(np.hypot(e[:,None,0]-X,e[:,None,1]-Z)<P['EDGE']).any(0); ok=np.where(np.array([u[4] for u in own])[:,None]|~near,1.,0.)
    A=arrive(own,X,Z,P,ok)+sent(nanos,X,Z,P); E=arrive([(x,z,m,v) for (x,z,_,v),m in zip(pic['mv'],pic['mm'])],X,Z,P)+sent(pic['nano'],X,Z,P)
    for (x,z,_,r),m in zip(pic['tw'],pic['tm']): E+=m*(np.hypot(X-x,Z-z)<=r+200)
    return A-E,A
def held(B,A,need=300):
    """what is left at the end; below 0 if it was lost on the way (from the first `need` metal of ours there)"""
    here=A>=need; low=np.where(here,B,np.inf).min(0); return np.where(here.any(0),np.minimum(B[-1],np.where(low<0,low,np.inf)),-np.inf)
def after(B,A,sec=20,need=300,P=H0):
    """the map of control: balance and ours, `sec` seconds after our first `need` metal can be there; time of arrival (inf = not in time)"""
    n=len(A); here=A>=need; i=np.where(here.any(0),here.argmax(0),n); j=np.minimum(n-1,i+int(sec/P['STEP'])); k=np.arange(A.shape[1]); return B[j,k],A[j,k],np.where(i<n,i*P['STEP'],np.inf)
def one(a):
    name,side=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=sorted(U); end=20000 if name[0]=='v' else 26000; T=[f for f in F if 9000<=f<end and f%900==0 and f+1800 in U]
    pics=dict(K.play(name,side,{},ask={f:(lambda c,f,U,B,lua:(f,Q.ask(c,U,f,side))) for f in T})); out=[]; tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}; inr=lambda v,x,z,r:math.hypot(v[1]-x,v[2]-z)<=r
    for f in T:
        us,en=tk(f,side),tk(f,1-side)
        if not us or not en: continue
        C=[]; 
        for u,v in us.items():
            e=min(en.values(),key=lambda e:(e[1]-v[1])**2+(e[2]-v[2])**2)
            if inr(e,v[1],v[2],900):
                x,z=(v[1]+e[1])/2,(v[2]+e[2])/2
                if all(math.hypot(x-a,z-b)>1500 for a,b in C): C.append((x,z))
        if not C: continue
        own,nn=mine(U,B,f,side); X=[c[0] for c in C]; Z=[c[1] for c in C]; Bal,A=balance(pics[f],own,nn,X,Z); ab,aa,_=after(Bal,A)
        for i,(x,z) in enumerate(C):
            now=[sum(M(v[0]) for v in d.values() if inr(v,x,z,1200)) for d in(us,en)]; kn=sum(m for (a,b,_,v),m in zip(pics[f]['mv'],pics[f]['mm']) if math.hypot(a-x,b-z)<=1200)+sum(m for (a,b,_,r),m in zip(pics[f]['tw'],pics[f]['tm']) if math.hypot(a-x,b-z)<=1200); W_=[]
            dead=[0,0]
            for q in range(f,f+1800,90):
                if q in U and q+90 in U:
                    for s,k in((side,0),(1-side,1)): dead[k]+=sum(M(v[0]) for u,v in U[q][s].items() if Q.tank(v[0]) and u not in U[q+90][s] and inr(v,x,z,1200))
                if q+90-f in(630,900,1800): W_.append([*[sum(M(v[0]) for v in tk(q+90,s).values() if inr(v,x,z,1200)) for s in(side,1-side)],*dead])
            if len(W_)==3: out.append(dict(n=name,s=side,f=f,now=now,kn=kn,w=W_,b=[float(Bal[int(t/5),i]) for t in(20,30,60)],a=[float(A[int(t/5),i]) for t in(20,30,60)],ar=[float(aa[i]),float(aa[i]-ab[i])]))
    return out
def show(W,t):
    lr=lambda a,b:np.log((np.asarray(a,float)+300)/(np.maximum(0,np.asarray(b,float))+300)); print(t)
    for k,sec in enumerate((20,30,60)):
        w=[r for r in W if sum(r['w'][k][2:])>=400 and min(r['w'][k][2:])>=60]; y=np.array([r['w'][k][0]>r['w'][k][1] for r in w]); d0,d1=[np.array([r['w'][k][i] for r in w],float) for i in(2,3)]
        P=[lr([r['a'][h] for r in w],[r['a'][h]-r['b'][h] for r in w]) for h in range(3)]; kn=lr([r['now'][0] for r in w],[r['kn'] for r in w]); tr=lr([r['now'][0] for r in w],[r['now'][1] for r in w]); L=P[k]; c=math.log(1.5)
        print('  after %d s (%d fights): map 20 s %.3f, 30 s %.3f, 60 s %.3f | 20 s from arrival %.3f | who we know is there now %.3f | who is really there now %.3f'%(sec,len(w),*[PR.auc(p,y) for p in P],PR.auc(lr([r['ar'][0] for r in w],[r['ar'][1] for r in w]),y),PR.auc(kn,y),PR.auc(tr,y)))
        print('      map %d s: '%sec+' | '.join('%s n %d: we have more left %d%%, middle trade %.2f'%(nm,q.sum(),100*y[q].mean(),np.median(d1[q]/np.maximum(1,d0[q]))) for nm,q in(('theirs ahead',L<-c),('even',abs(L)<=c),('ours ahead',L>c)) if q.any()))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: W=[r for q in ex.map(one,[(n,s) for n in NM for s in(0,1)]) for r in q]
    json.dump(W,open(os.path.join(K.FOG,'hold2.json'),'w')); show(W,'ALL'); show([r for r in W if r['s']==0],'side 0'); show([r for r in W if r['s']==1],'side 1')
