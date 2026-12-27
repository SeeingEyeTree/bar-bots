"""The same as air_reach.py by HOW SOON it dies: 3, 6, 9, 15, 45 s.  A short horizon should ask for a short reach.  Also the fighters there: who loses the bigger share in 6 / 15 s.   python .../air_reach2.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
RS=(700,1200,2000,3000,4500,6250); HZ=(90,180,270,450,1350)
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]; F=[]
    for f in fs:
        if f<10800 or f%180 or any(f+h not in U for h in HZ): continue
        fg=[[np.array([(float(v[1]),float(v[2])) for v in U[f][t].values() if v[0]==n] or np.zeros((0,2))) for n in('corveng','corvamp')] for t in(0,1)]
        lb=[[(float(b[4]),float(b[5])) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap')] for t in(0,1)]
        def feats(x,z,t):
            r=[]
            for s in(t,1-t):
                r+=[sum(w*(np.hypot(fg[s][n][:,0]-x,fg[s][n][:,1]-z)<=q).sum() for n,w in((0,1),(1,2.6))) for q in RS]+[4.1/60*sum(max(0,20-math.hypot(a-x,b-z)/300) for a,b in lb[s])]
            return r
        for t in(0,1):
            foe=np.array([(float(v[1]),float(v[2])) for v in U[f][1-t].values() if Q.tank(v[0])]+[(float(b[4]),float(b[5])) for b in B.values() if b[2]==1-t and b[0]<=f<b[1]] or [(1e9,1e9)]); C=collections.defaultdict(list)
            for u,v in U[f][t].items():
                if v[0] in ATG:
                    x,z=float(v[1]),float(v[2])
                    if ((foe[:,0]-x)**2+(foe[:,1]-z)**2).min()<2250000: C[(int(x//700),int(z//700))].append((x,z,*[u not in U[f+h][t] for h in HZ]))
            for L in C.values():
                x,z=np.mean([q[0] for q in L]),np.mean([q[1] for q in L]); o.append([len(L)]+[sum(q[2+i] for q in L) for i in range(5)]+feats(x,z,t))
        C=collections.defaultdict(lambda:[[],[]])
        for t in(0,1):
            for u,v in U[f][t].items():
                if v[0] in FG: C[(int(float(v[1])//1500),int(float(v[2])//1500))][t].append((float(v[1]),float(v[2]),u not in U[f+180][t],u not in U[f+450][t]))
        for a,b in C.values():
            if len(a)>1 and len(b)>1:
                for i in(2,3):
                    da,db=sum(q[i] for q in a),sum(q[i] for q in b)
                    if da+db>=2: x,z=np.mean([q[0] for q in a+b]),np.mean([q[1] for q in a+b]); F.append([i,da/len(a)<db/len(b),da/len(a)==db/len(b)]+feats(x,z,0))
    return os.path.basename(os.path.dirname(p)),o,F
if __name__=='__main__':
    with ProcessPoolExecutor(5) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    un=set(sorted(z[0] for z in Z)[1::2]); n=len(RS)+1
    for nm,k in(('tuning',False),('OTHER',True)):
        a=np.array(sum((o for g,o,_ in Z if (g in un)==k),[]),float); W=a[:,0].astype(int); X=a[:,6:]; F=np.array(sum((q for g,_,q in Z if (g in un)==k),[]),float)
        print(nm,'half: air-to-ground dead within',' '.join('%d s %.0f%%'%(h/30,100*a[:,1+i].sum()/W.sum()) for i,h in enumerate(HZ)),'| fighter fights 6 s %d, 15 s %d'%((F[:,0]==2).sum(),(F[:,0]==3).sum()))
        for i,q in enumerate(RS):
            r=[]
            for lab in(0,1):
                d=-np.log((X[:,i]+lab*X[:,n-1]+1)/(X[:,n+i]+lab*X[:,2*n-1]+1)); r.append(' '.join('%.3f'%auc(np.repeat(d,W),np.concatenate([[1]*int(w)+[0]*int(m-w) for m,w in zip(a[:,0],a[:,1+j])])>0) for j in range(5)))
            e=np.log((F[:,3+i]+1)/(F[:,3+n+i]+1)); s=[auc(e[z],F[z,1]>0) for z in((F[:,0]==c)&(F[:,2]==0) for c in(2,3))]
            print('   within %4d   fighters %s   + labs %s   | who wins the fighter fight 6 s %.3f 15 s %.3f'%(q,r[0],r[1],*s))
