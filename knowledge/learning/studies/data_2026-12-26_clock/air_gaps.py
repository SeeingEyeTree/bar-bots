"""What does the Air map leave out?  (#351)   1 ground AA under a fighter fight: does it tell who loses less, on top of the fighters near?  by T1 / T2 fighters
2 how many T1 / T2 fighters does a side know of (T2 is not on radar)   3 what does air-to-ground kill, and where: near their tanks or at their buildings, with how much AA there?     python .../air_gaps.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_known_map import *
import math
FG=('corveng','corvamp'); ATG=('corbw','corape','corshad','corhurc')
def auc(s,y):
    s,y=np.asarray(s,float),np.asarray(y,bool); u,inv,c=np.unique(s,return_inverse=True,return_counts=True); r=(np.cumsum(c)-(c-1)/2)[inv]; n=y.sum(); return (r[y].sum()-n*(n+1)/2)/max(1,n*(~y).sum())
def one(p):
    U,B=R.load(p); fs=sorted(U); F=[]; KN=[]; BD=[]
    for f in fs:
        if f<9000 or f%180 or f+180 not in U or f+450 not in U: continue
        al=[full(U,B,f,t)['AA'] for t in(0,1)]; P=[[(float(v[1]),float(v[2]),v[0]) for v in U[f][t].values() if v[0] in FG] for t in(0,1)]; C=collections.defaultdict(lambda:[[],[]])
        for t in(0,1):
            for u,v in U[f][t].items():
                if v[0] in FG: C[(int(float(v[1])//1500),int(float(v[2])//1500))][t].append((float(v[1]),float(v[2]),u not in U[f+180][t],u not in U[f+450][t],v[0]))
        for a,b in C.values():
            if len(a)<2 or len(b)<2: continue
            x,z=np.mean([q[0] for q in a+b]),np.mean([q[1] for q in a+b]); n=[sum(1.8 if q[2]=='corvamp' else 1 for q in P[t] if math.hypot(q[0]-x,q[1]-z)<=2000) for t in(0,1)]; aa=[sum(w for q,r,_,w in al[t] if math.hypot(q-x,r-z)<900) for t in(0,1)]
            da,db=sum(q[3] for q in a),sum(q[3] for q in b)
            if da+db>=2 and da*len(b)!=db*len(a): F.append((da/len(a)<db/len(b),*n,*aa,da,db,len(a),len(b)))
    first={int(u):q for u,q in B.items()}
    for s in(0,1):
        S_,L=see(p,s); sk=sorted(S_); Kn={}; j=0; prev={}
        for f in fs:
            while j<len(sk) and sk[j]<=f:
                for u,v in S_[sk[j]].items():
                    if v[0] in FG: Kn[u]=sk[j]
                j+=1
            T={int(u):v[0] for u,v in U[f][1-s].items() if v[0] in FG}
            for u in list(Kn):
                if u in prev and u not in T and f-Kn[u]<=120 or f-Kn[u]>9000: del Kn[u]
            prev=T
            if f>=10800 and f%900==0: KN.append([sum(1 for u,n in T.items() if n==k) for k in FG]+[sum(1 for u in Kn if T.get(u)==k) for k in FG]+[sum(1 for u,q in Kn.items() if T.get(u)==k and f-q<=450) for k in FG])
    return os.path.basename(os.path.dirname(p)),F,KN
if __name__=='__main__':
    with ProcessPoolExecutor(5) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    un=set(sorted(z[0] for z in Z)[1::2])
    for nm,k in(('tuning',False),('OTHER',True)):
        A=np.array(sum((q for g,q,_ in Z if (g in un)==k),[]),float); y=A[:,0]>0; l=np.log((A[:,1]+1)/(A[:,2]+1)); L=lambda c:np.log((A[:,3]+c)/(A[:,4]+c))
        print('1 %-6s %d fighter fights: fighters near %.3f, AA alone %.3f, both %s'%(nm,len(A),auc(l,y),auc(L(3),y),' '.join('x%.2f %.3f'%(w,auc(l+w*L(3),y)) for w in(.25,.5,.75,1)),))
        for w in(.25,.5,1,2): print('     each T1 AA unit = %.2f fighters: %.3f'%(w,auc(np.log((A[:,1]+w*A[:,3]+1)/(A[:,2]+w*A[:,4]+1)),y)))
    A=np.array(sum((q for _,q,_ in Z),[]),float); mv=A[:,3]-A[:,4]; e=np.abs(np.log((A[:,1]+1)/(A[:,2]+1)))
    for n,m in(('3+ more AA of ours',mv>=3),('about the same AA',abs(mv)<3),('3+ more AA of theirs',mv<=-3)): print('     %-22s %3d fights, even in fighters %3d: we lose less in %.0f%%;   lost %d for %d'%(n,m.sum(),(m&(e<.4)).sum(),100*A[m&(e<.4),0].mean(),A[m,5].sum(),A[m,6].sum()))
    K=np.array(sum((q for _,_,q in Z),[]),float); print('2 known of theirs: T1 fighters %.0f%% of %.1f, T2 %.0f%% of %.1f;  seen in the last 15 s: T1 %.0f%%, T2 %.0f%%'%(100*K[:,2].sum()/K[:,0].sum(),K[:,0].mean(),100*K[:,3].sum()/K[:,1].sum(),K[:,1].mean(),100*K[:,4].sum()/K[:,0].sum(),100*K[:,5].sum()/K[:,1].sum()))
