"""Fights that have not started: the map of now, at the place where both sides first meet 21 s later (no contact within 1,500 of it now); who has more army there after 21 s more of fighting (400+ metal dead)?  python .../hold_new_fights.py  (CLOCK_FOG)
against: who we know is within 1,200 of it now; the whole armies.  H = 20 and 40 s: the fight starts at 21 s and is judged at 42."""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, paths_report as PR, hold as H
inr=lambda v,x,z,r:math.hypot(v[1]-x,v[2]-z)<=r
def meet(us,en):
    C=[]
    for v in us.values():
        e=min(en.values(),key=lambda e:(e[1]-v[1])**2+(e[2]-v[2])**2)
        if inr(e,v[1],v[2],900):
            x,z=(v[1]+e[1])/2,(v[2]+e[2])/2
            if all(math.hypot(x-a,z-b)>1500 for a,b in C): C.append((x,z))
    return C
def one(a):
    name,side=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); end=20000 if name[0]=='v' else 26000; tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}; J={}
    for f in sorted(U):
        if not 9000<=f<end or f%450 or f+1260 not in U or f+630 not in U: continue
        a,b,c,d=tk(f,side),tk(f,1-side),tk(f+630,side),tk(f+630,1-side)
        if not(a and b and c and d): continue
        old=[((v[1]+e[1])/2,(v[2]+e[2])/2) for v in a.values() for e in b.values() if inr(e,v[1],v[2],900)]; new=[p for p in meet(c,d) if all(math.hypot(p[0]-x,p[1]-z)>1500 for x,z in old)]
        if new: J[f]=new
    pics=dict(K.play(name,side,{},ask={f:(lambda c,f,U,B,lua:(f,Q.ask(c,U,f,side))) for f in J})); out=[]; M=H.M
    for f,C in J.items():
        own,nn=H.mine(U,B,f,side); X,Z=zip(*C); Bal,A=H.balance(pics[f],own,nn,X,Z,dict(H.H0,H=60)); ab,aa,_=H.after(Bal,A); g=f+1260
        for i,(x,z) in enumerate(C):
            dead=[0,0]
            for q in range(f+630,g,90):
                if q in U and q+90 in U:
                    for s,k in((side,0),(1-side,1)): dead[k]+=sum(M(v[0]) for u,v in U[q][s].items() if Q.tank(v[0]) and u not in U[q+90][s] and inr(v,x,z,1200))
            if sum(dead)<200: continue
            left=[sum(M(v[0]) for v in tk(g,s).values() if inr(v,x,z,1200)) for s in(side,1-side)]; now=sum(M(v[0]) for v in tk(f,side).values() if inr(v,x,z,1200)); kn=sum(m for (p,q,_,v),m in zip(pics[f]['mv'],pics[f]['mm']) if math.hypot(p-x,q-z)<=1200)
            out.append((side,left[0]>left[1],now,kn,sum(M(v[0]) for v in tk(f,side).values()),sum(M(v[0]) for v in tk(f,1-side).values()),*[float(A[t//5,i]) for t in(20,40,60)],*[float(Bal[t//5,i]) for t in(20,40,60)],*dead,float(aa[i]),float(aa[i]-ab[i])))
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: a=np.array([r for q in ex.map(one,[(n,s) for n in NM for s in(0,1)]) for r in q],float)
    y=a[:,1]>0; lr=lambda p,q:np.log((p+300)/(np.maximum(0,q)+300)); m=[lr(a[:,6+i],a[:,6+i]-a[:,9+i]) for i in range(3)]; c=math.log(1.5)
    print('fights that start 21 s later: %d | who has more there 21 s into it: map 20 s %.3f, 40 s %.3f, 60 s %.3f | who we know is near it now %.3f | whole armies (true) %.3f'%(len(a),*[PR.auc(q,y) for q in m],PR.auc(lr(a[:,2],a[:,3]),y),PR.auc(lr(a[:,4],a[:,5]),y)))
    r=lr(a[:,14],a[:,15]); print('   20 s from our arrival: %.3f'%PR.auc(r,y))
    for h,L in(('20 s',m[0]),('40 s',m[1]),('20 s from arrival',r)): print('   map %s: '%h+' | '.join('%s n %d: we have more left %d%%, middle trade %.2f'%(nm,q.sum(),100*y[q].mean(),np.median(a[q,13]/np.maximum(1,a[q,12]))) for nm,q in(('theirs ahead',L<-c),('even',abs(L)<=c),('ours ahead',L>c)) if q.any()))
