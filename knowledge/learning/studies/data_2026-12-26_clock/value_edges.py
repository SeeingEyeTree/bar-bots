"""Does holding the ground beside an edge of their eco slow it THERE, without killing?  (#355)   python .../value_edges.py <folder with fog*/>
Every 30 s from 5:00: each 500 cell with eco of a side that has an empty cell beside it (an edge).  Tanks within 1,300 of it, both sides (metal).  Then: eco that side adds within 500 of it in the next 60 s, against what its other edges add at that time (1 = as usual), and what it loses there.
Expected: where the enemy is stronger, well under the usual (0.6 or less) even where nothing is lost."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from value_facts import *
def edges(p):
    U,B=R.load(p); o=[]; last=max(U)
    for s in(0,1):
        a=np.array([(b[0],b[1],b[4],b[5]) for b in B.values() if b[2]==s and b[3] in ECO and b[1]-b[0]>=450],float)
        for f in range(9000,min(last-1800,28800),900):
            if f not in U: continue
            old=a[(a[:,0]<=f)&(a[:,1]>f)]; new=a[(a[:,0]>f)&(a[:,0]<=f+1800)]; pre=a[(a[:,0]>f-1800)&(a[:,0]<=f)]
            if len(old)<20: continue
            C={}
            for q in old: C.setdefault((int(q[2]//500),int(q[3]//500)),[]).append(q)
            T=[np.array([(v[1],v[2],H.M(v[0])) for v in U[f][t].values() if Q.tank(v[0])] or [(1e9,1e9,0)],float) for t in(s,1-s)]; cons=np.array([(v[1],v[2]) for v in U[f][s].values() if v[0] in R.BLD] or [(1e9,1e9)],float); L=[]
            for c,v in C.items():
                if len(v)<2 or all((c[0]+i,c[1]+j) in C for i,j in((1,0),(-1,0),(0,1),(0,-1))): continue
                x,z=np.mean([q[2] for q in v]),np.mean([q[3] for q in v]); near=lambda A,r:np.hypot(A[:,-2]-x,A[:,-1]-z)<=r
                own,foe=[t[np.hypot(t[:,0]-x,t[:,1]-z)<=1300,2].sum() for t in T]; o500=near(old,500)
                L.append([f/1800,own,foe,near(new,500).sum(),near(pre,500).sum(),o500.sum(),(old[o500,1]<=f+1800).sum(),near(cons,700).sum()])
            if len(L)<4: continue
            L=np.array(L); mean=L[:,3].mean()
            if mean>=.5: o+=[[*r,r[3]/mean,L[:,4].mean()] for r in L]
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: A=np.array([r for o in ex.map(edges,games(sys.argv[1])) for r in o],float)
    m,own,foe,new,pre,n,ls,cons,rel,pm=A.T; r=foe/np.maximum(300,own); was=pre>=pm                       # was = it was growing at least as fast as the others in the minute before
    for t,z0 in(('all edges',m>0),('edges that were growing the minute before',was),('... and nothing lost there after',was&(ls==0)),('before 8:00, growing',was&(m<8)),('8:00-12:00, growing',was&(m>=8)&(m<12))):
        print(t); 
        for k,a,b in(('none of theirs',-1,.0001),('weaker',.0001,.67),('even',.67,1.5),('stronger',1.5,1e9)):
            z=z0&(r>=a)&(r<b)
            if z.sum()>15: print('   enemy tanks there: %-15s %5d  builds %.2f of the usual edge, before that %.2f;  cons near %.1f;  loses %.0f%% of what stands there'%(k,z.sum(),rel[z].mean(),(pre[z]/np.maximum(.5,pm[z])).mean(),cons[z].mean(),100*ls[z].sum()/n[z].sum()))
