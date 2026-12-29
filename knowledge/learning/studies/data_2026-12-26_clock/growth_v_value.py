"""What decides the eco lead three minutes on: the value that was killed, or the growth (constructors) that was?   python .../growth_v_value.py <folder>
Every minute from 5:00, the two sides against each other: in 60 s, the share of all its worth each side lost, and the share of its constructors; then log(eco ours / theirs) 1-4 minutes on less the same now, with the army ratio now held equal"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from growth_case import *
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]
    E=[np.array([(b[0],b[1],val(b[3]),CAT.get(b[3])=='eco',b[1]-b[0]>=450) for b in B.values() if b[2]==s and CAT.get(b[3]) in('eco','bp')],float) for s in(0,1)]; eco=lambda s,f:E[s][(E[s][:,0]<=f)&(E[s][:,1]>f)&(E[s][:,3]>0),2].sum()
    for f in range(9000,min(int(fs[-1])-7300,23400),1800):
        if any(f+k not in U for k in(0,1800)): continue
        r=[]
        for s in(0,1):
            c={u for u,v in U[f][s].items() if v[0] in R.BLD}; al=E[s][(E[s][:,0]<=f)&(E[s][:,1]>f),2].sum()+sum(val(U[f][s][u][0]) for u in c); d=c-set(U[f+1800][s]); q=E[s]; r+=[(q[(q[:,0]<=f)&(q[:,1]>f)&(q[:,1]<=f+1800)&(q[:,4]>0),2].sum()+sum(val(U[f][s][u][0]) for u in d))/max(1,al),len(d)/max(1,len(c)),len(c),sum(H.M(v[0]) for v in U[f+1800][s].values() if Q.tank(v[0]))]
        g=f+1800; e=[eco(s,h) for h in(g,g+5400) for s in(0,1)]
        if min(e)<=500 or min(r[2],r[6])<4: continue
        o.append((f/1800,r[4]-r[0],r[5]-r[1],math.log((r[3]+500)/(r[7]+500)),math.log(e[2]/e[3])-math.log(e[0]/e[1]),math.log(e[0]/e[1])))
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: a=np.array([r for z in ex.map(one,games(sys.argv[1])) for r in z],float)
    a=np.r_[a,np.c_[a[:,0],-a[:,1:]]]; y=a[:,4]; c=lambda x,z:np.corrcoef(x,z)[0,1]; print(len(a)//2,'minutes'); print('the change of the eco lead over the next 3 minutes goes with: value killed %.2f, constructors killed %.2f, army ratio %.2f'%(c(a[:,1],y),c(a[:,2],y),c(a[:,3],y)))
    X=a[:,1:4]; sd=X.std(0); b=np.linalg.lstsq(X/sd,y,rcond=None)[0]; print('all three together (per usual step): value %.3f, constructors %.3f, army %.3f;  per 10%% more of theirs than of ours: value %+.0f%%, constructors %+.0f%% of eco lead'%(*b,100*(math.exp(.1*b[0]/sd[0])-1),100*(math.exp(.1*b[1]/sd[1])-1)))
    for nm,q in(('constructors, little value (10%+ / under 4%)',(a[:,2]>=.1)&(a[:,1]<.04)),('10%+ of the constructors',a[:,2]>=.1),('20%+',a[:,2]>=.2),('neither',(abs(a[:,2])<.03)&(abs(a[:,1])<.02))): print('  %-46s n %3d: the lead grows x%.2f (middle) in 3 minutes'%(nm,q.sum(),math.exp(np.median(y[q]))) if q.sum()>4 else '  %s n %d'%(nm,q.sum()))
