"""How far may a fighter come from to count at a place, and what is a T2 fighter worth?  (#349, user 2026-12-27: "figs that can be there in 6 seconds not 20 ... you might need to shorten it even more for t2, they move at 379")
Every 15 s, each clump of air-to-ground within 1,500 of the enemy: does it die in 15 / 45 s, told by fighters within a DISTANCE (1,700 = 20 s of a Gator = 5.7 s of a T1 fighter = 4.5 s of a T2 one) + air labs over H s.
python .../air_reach.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
RS=(700,1200,2000,3000,4500,6250)          # distance flown + 300
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]
    for f in fs:
        if f<10800 or f%450 or f+1350 not in U: continue
        fg=[[np.array([(float(v[1]),float(v[2])) for v in U[f][t].values() if v[0]==n] or np.zeros((0,2))) for n in('corveng','corvamp')] for t in(0,1)]; aa=[full(U,B,f,t)['AA'] for t in(0,1)]
        lb=[[[(float(b[4]),float(b[5])) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3]==n] for n in('corap','coraap')] for t in(0,1)]
        for t in(0,1):
            foe=np.array([(float(v[1]),float(v[2])) for v in U[f][1-t].values() if Q.tank(v[0])]+[(float(b[4]),float(b[5])) for b in B.values() if b[2]==1-t and b[0]<=f<b[1]] or [(1e9,1e9)]); C=collections.defaultdict(list)
            for u,v in U[f][t].items():
                if v[0] in ATG:
                    x,z=float(v[1]),float(v[2])
                    if ((foe[:,0]-x)**2+(foe[:,1]-z)**2).min()<2250000: C[(int(x//700),int(z//700))].append((x,z,u not in U[f+450][t],u not in U[f+1350][t]))
            for L in C.values():
                x,z=np.mean([q[0] for q in L]),np.mean([q[1] for q in L]); r=[len(L),sum(q[2] for q in L),sum(q[3] for q in L),f]
                for s in(t,1-t):
                    for n in(0,1): d=np.hypot(fg[s][n][:,0]-x,fg[s][n][:,1]-z); r+=[(d<=q).sum() for q in RS]
                    for n in(0,1):
                        e=[math.hypot(a-x,b-z)/300 for a,b in lb[s][n]]; r+=[sum(max(0,H-q) for q in e) for H in(6,20,40)]
                    r.append(sum(w for a,b,v,w in aa[s] if math.hypot(a-x,b-z)<900))
                o.append(r)
    return os.path.basename(os.path.dirname(p)),o
if __name__=='__main__':
    import pickle
    P=sys.argv[1]+'/air_reach.pkl'
    if not os.path.exists(P):
        with ProcessPoolExecutor(5) as ex: pickle.dump(list(ex.map(one,games(sys.argv[1]))),open(P,'wb'))
    Z=pickle.load(open(P,'rb')); un=set(sorted(n for n,_ in Z)[1::2]); nr=len(RS); S=2*nr+7
    A={k:np.array(sum((o for n,o in Z if (n in un)==k),[]),float) for k in(False,True)}
    def tell(A,ri,w2,H,c,na=False,t2=False):
        a=A
        if t2: a=a[(a[:,4+ri+nr]+a[:,4+S+ri+nr])>0]
        if na: a=a[a[:,4+S+S-1]==0]
        W=a[:,0].astype(int); g=lambda s:a[:,4+s*S+ri]+w2*a[:,4+s*S+nr+ri]+(4.1/60*(a[:,4+s*S+2*nr+H]+a[:,4+s*S+2*nr+3+H]) if H is not None else 0)
        d=-np.log((g(0)+1)/(g(1)+1)); y=np.concatenate([[1]*int(q)+[0]*int(n-q) for n,q in zip(a[:,0],a[:,c])])>0; return auc(np.repeat(d,W),y),len(y)
    print('1. reach (T2 = 2.6 T1).   columns: tuning half 15 s, 45 s | OTHER half 15 s, 45 s | other half, no enemy AA there 15 s, 45 s')
    for H,hn in((None,'fighters only'),(0,'+ labs 6 s'),(1,'+ labs 20 s'),(2,'+ labs 40 s')):
        for i,q in enumerate(RS): print('   %-14s within %4d  '%(hn,q),'  '.join('%.3f %.3f'%tuple(tell(A[k],i,2.6,H,c,na)[0] for c in(1,2)) for k,na in((False,False),(True,False),(True,True))))
    print('2. T2 worth (within 2,000, labs 20 s), only where a T2 fighter is within 2,000: n %d / %d'%(tell(A[False],2,1,1,1,t2=True)[1],tell(A[True],2,1,1,1,t2=True)[1]))
    for w in(1,1.5,2,2.6,3.2,4,6): print('   x%.1f  '%w,'  '.join('%.3f %.3f'%tuple(tell(A[k],2,w,1,c,t2=True)[0] for c in(1,2)) for k in(False,True)))
    a=np.concatenate(list(A.values())); a=a[a[:,4+S+S-1]==0]; g=lambda s,i:a[:,4+s*S+i]+2.6*a[:,4+s*S+nr+i]
    for i in(2,5):
        l=np.log((g(0,i)+1)/(g(1,i)+1)); print('3. dead in 15 s, fighters within %d, ours / theirs (no AA):'%RS[i],'  '.join('%s %.0f%% (%d)'%(k,100*a[q,1].sum()/max(1,a[q,0].sum()),a[q,0].sum()) for k,q in((k,(l>=lo)&(l<hi)) for k,lo,hi in(('<.5',-9,-.7),('.5-.8',-.7,-.2),('even',-.2,.2),('1.2-2',.2,.7),('2+',.7,9)))))
