"""Held in 6 s and in 20 s: do losses fall between when the two disagree?  (#349)   air-to-ground near the enemy, dead within 6 / 15 / 45 s, and fighters, by who has more within 2,000 (T2 = 1.8, labs 20 s) and within 20 s.   python .../air_two_reaches.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
HZ=(180,450,1350); SPD={'corveng':297.6,'corvamp':379}
def one(p):
    U,B=R.load(p); o=[]
    for f in sorted(U):
        if f<10800 or f%450 or any(f+h not in U for h in HZ): continue
        fg=[np.array([(float(v[1]),float(v[2]),SPD[v[0]]*20+300,1.8 if v[0]=='corvamp' else 1) for v in U[f][t].values() if v[0] in FG] or np.zeros((0,4))) for t in(0,1)]; lb=[[(float(b[4]),float(b[5])) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap')] for t in(0,1)]
        def side(x,z,t,near):
            n=[]
            for s in(t,1-t): d=np.hypot(fg[s][:,0]-x,fg[s][:,1]-z); n.append((fg[s][:,3]*(d<=(2000 if near else fg[s][:,2]))).sum()+4.1/60*sum(max(0,20-math.hypot(a-x,b-z)/300) for a,b in lb[s]))
            l=math.log((n[0]+1)/(n[1]+1)); return l
        for t in(0,1):
            foe=np.array([(float(v[1]),float(v[2])) for v in U[f][1-t].values() if Q.tank(v[0])]+[(float(b[4]),float(b[5])) for b in B.values() if b[2]==1-t and b[0]<=f<b[1]] or [(1e9,1e9)]); C=collections.defaultdict(list)
            for u,v in U[f][t].items():
                k=0 if v[0] in ATG else 1 if v[0] in FG else 2
                if k<2:
                    x,z=float(v[1]),float(v[2])
                    if ((foe[:,0]-x)**2+(foe[:,1]-z)**2).min()<2250000: C[(k,int(x//700),int(z//700))].append((x,z,*[u not in U[f+h][t] for h in HZ]))
            for (k,_,_),L in C.items(): x,z=np.mean([q[0] for q in L]),np.mean([q[1] for q in L]); o.append((k,side(x,z,t,True),side(x,z,t,False),len(L),*[sum(q[2+i] for q in L) for i in range(3)]))
    return os.path.basename(os.path.dirname(p)),o
if __name__=='__main__':
    with ProcessPoolExecutor(5) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    un=set(sorted(n for n,_ in Z)[1::2]); c=lambda x:np.where(x>.4,1,np.where(x<-.4,-1,0)); N={1:'ours',0:'even',-1:'theirs'}
    for k,kn in((0,'air-to-ground'),(1,'fighters')):
        print(kn,'dead within 6 / 15 / 45 s  (rows: within 2,000;  columns: within 20 s)')
        A=np.array([q for _,o in Z for q in o if q[0]==k]); a,b=c(A[:,1]),c(A[:,2])
        for i in(1,0,-1): print('   %-7s'%N[i],'   '.join('%s %2.0f / %2.0f / %2.0f%% (%d)'%(N[j],*[100*A[m,4+h].sum()/max(1,A[m,3].sum()) for h in range(3)],A[m,3].sum()) for j in(1,0,-1) for m in((a==i)&(b==j),)))
        for nm,pick in(('tuning',lambda n:n not in un),('OTHER',lambda n:n in un)):
            A=np.array([q for n,o in Z if pick(n) for q in o if q[0]==k]); W=A[:,3].astype(int); l,w=A[:,1],A[:,2]; both=np.where(np.sign(l)==np.sign(w),np.sign(l)*np.minimum(abs(l),abs(w)),0)
            print('   %-7s'%nm,'  '.join('%s %s'%(s,' '.join('%.3f'%auc(-np.repeat(v,W),np.concatenate([[1]*int(d)+[0]*int(n-d) for n,d in zip(A[:,3],A[:,4+h])])>0) for h in range(3))) for s,v in(('6 s',l),('20 s',w),('both, the weaker',both),('mean',l+w),*[('mean, each at most %.1f'%q,np.clip(l,-q,q)+np.clip(w,-q,q)) for q in(.8,1.2,2)])))
        A=np.array([q for _,o in Z for q in o if q[0]==k])
        for q in(.8,1.2,2):
            v=(np.clip(A[:,1],-q,q)+np.clip(A[:,2],-q,q))/2; print('   colour by the mean, each at most %.1f:  '%q,'   '.join('%s %s%% (%d)'%(N[j],' / '.join('%.0f'%(100*A[m,4+h].sum()/A[m,3].sum()) for h in range(3)),A[m,3].sum()) for j in(1,0,-1) for m in(c(v)==j,)))
