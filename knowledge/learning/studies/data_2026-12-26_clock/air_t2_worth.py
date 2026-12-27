"""What is a T2 fighter worth in the recorded fighter fights?  who loses the smaller share in 6 / 15 s, by T1 + w x T2 within 2,000 of the fight.  (#349)   python .../air_t2_worth.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
def one(p):
    U,B=R.load(p); F=[]
    for f in sorted(U):
        if f<9000 or f%180 or f+180 not in U or f+450 not in U: continue
        C=collections.defaultdict(lambda:[[],[]]); P=[[(float(v[1]),float(v[2]),v[0]=='corvamp') for v in U[f][t].values() if v[0] in FG] for t in(0,1)]
        for t in(0,1):
            for u,v in U[f][t].items():
                if v[0] in FG: C[(int(float(v[1])//1500),int(float(v[2])//1500))][t].append((float(v[1]),float(v[2]),u not in U[f+180][t],u not in U[f+450][t]))
        for a,b in C.values():
            if len(a)<2 or len(b)<2: continue
            x,z=np.mean([q[0] for q in a+b]),np.mean([q[1] for q in a+b]); n=[sum(1 for q in P[t] if q[2]==k and math.hypot(q[0]-x,q[1]-z)<=2000) for t in(0,1) for k in(False,True)]
            for i in(2,3):
                da,db=sum(q[i] for q in a),sum(q[i] for q in b)
                if da+db>=2 and da*len(b)!=db*len(a): F.append([i,da/len(a)<db/len(b),*n])
    return F
if __name__=='__main__':
    with ProcessPoolExecutor(4) as ex: A=np.array(sum(ex.map(one,games(sys.argv[1])),[]),float)
    for nm,m in(('all with a T2 fighter',A[:,3]+A[:,5]>0),('one side has 2+ more T2, the other more T1',(A[:,3]-A[:,5])*(A[:,2]-A[:,4])<0)):
        for i in(2,3):
            q=A[m&(A[:,0]==i)]; print(nm,'%d s'%(6 if i==2 else 15),len(q),' '.join('x%.1f %.3f'%(w,auc(np.log((q[:,2]+w*q[:,3]+1)/(q[:,4]+w*q[:,5]+1)),q[:,1]>0)) for w in(0,.5,1,1.3,1.6,2,2.6,3.5,5)))
