"""Air control with lab time: fighters that can be at a place in T s + what the air labs can add in H s, less the flight from the lab.  (#348)
Judged by: does air-to-ground out near the enemy die in 15 / 45 s, and do FIGHTERS there die; games not used for the choice.   python .../air_control.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
HS=(20,40,60,90)
def one(p):
    U,B=R.load(p); fs=sorted(U); first={}; o=[]
    for f in fs:
        for t in(0,1):
            for u,v in U[f][t].items():
                if v[0] in BT: first.setdefault(u,(f,t,v[0]))
    for f in fs:
        if f<10800 or f%450 or f+1350 not in U: continue
        fg=[np.array([(float(v[1]),float(v[2]),SP[v[0]]) for v in U[f][t].values() if v[0] in FG] or np.zeros((0,3))) for t in(0,1)]; aa=[full(U,B,f,t)['AA'] for t in(0,1)]
        lt=[sum(BT[q[2]] for q in first.values() if q[1]==t and f-1800<q[0]<=f)/3330/60 for t in(0,1)]; fr=[sum(1 for q in first.values() if q[1]==t and f-1800<q[0]<=f and q[2] in FG)/60 for t in(0,1)]
        lb=[[(float(b[4]),float(b[5])) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap')] for t in(0,1)]
        for t in(0,1):
            foe=np.array([(float(v[1]),float(v[2])) for v in U[f][1-t].values() if Q.tank(v[0])]+[(float(b[4]),float(b[5])) for b in B.values() if b[2]==1-t and b[0]<=f<b[1]] or [(1e9,1e9)]); C=collections.defaultdict(list)
            for u,v in U[f][t].items():
                k=0 if v[0] in ATG else 1 if v[0] in FG else 2
                if k<2:
                    x,z=float(v[1]),float(v[2])
                    if ((foe[:,0]-x)**2+(foe[:,1]-z)**2).min()<2250000: C[(k,int(x//700),int(z//700))].append((x,z,u not in U[f+450][t],u not in U[f+1350][t]))
            for (k,_,_),L in C.items():
                x,z=np.mean([q[0] for q in L]),np.mean([q[1] for q in L]); r=[k,len(L),sum(q[2] for q in L),sum(q[3] for q in L)]
                for s in(t,1-t):
                    d=np.hypot(fg[s][:,0]-x,fg[s][:,1]-z); dl=[math.hypot(a-x,b-z)/300 for a,b in lb[s]]
                    r+=[(d<=fg[s][:,2]*10+300).sum(),(d<=fg[s][:,2]*20+300).sum(),sum(w for a,b,v,w in aa[s] if math.hypot(a-x,b-z)<900)]
                    for H in HS: q=np.mean([max(0,H-e) for e in dl]) if dl else 0; r+=[lt[s]*q,fr[s]*q,len(dl)*4.1/60*q]
                o.append(r)
    return os.path.basename(os.path.dirname(p)),o
if __name__=='__main__':
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    un=set(sorted(n for n,_ in Z)[1::2])
    for nm,pick in(('tuning half',lambda n:n not in un),('OTHER half',lambda n:n in un)):
        A=np.array(sum((o for n,o in Z if pick(n)),[]),float)
        for k,kn in((0,'air-to-ground'),(1,'fighters')):
            a=A[A[:,0]==k]; W=a[:,1].astype(int); X=np.repeat(a,W,0); ys=[np.concatenate([[1]*int(d)+[0]*int(n-d) for n,d in zip(a[:,1],a[:,c])])>0 for c in(2,3)]
            M=X[:,4:19]; E=X[:,19:34]; print(nm,kn,len(X),' die in 15 s %.0f%%, 45 s %.0f%%'%tuple(100*y.mean() for y in ys))
            cand={'fighters 10 s':(M[:,0],E[:,0]),'fighters 20 s':(M[:,1],E[:,1])}
            for i,H in enumerate(HS):
                for j,jn in enumerate(('all lab time','fighters made','4.1 a lab')): cand['20 s + %s, %d s'%(jn,H)]=(M[:,1]+M[:,3+3*i+j],E[:,1]+E[:,3+3*i+j])
            aa=.5*np.log((1+E[:,2])/(1+M[:,2]))
            print('   '+'\n   '.join('%-32s 15 s %.3f  45 s %.3f   with AA %.3f %.3f'%(n,*[auc(-np.log((m+1)/(e+1)),y) for y in ys],*[auc(-np.log((m+1)/(e+1))+aa,y) for y in ys]) for n,(m,e) in cand.items()))
