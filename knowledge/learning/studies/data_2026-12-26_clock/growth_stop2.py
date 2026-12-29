"""growth_stop.py with a wider net: cons lost in 30 s, whatever happened before; the pace against sides at the same minute that lost few.   python .../growth_stop2.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from growth_case import *
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]
    for s in(0,1):
        E=np.array([(b[0],b[1],val(b[3])) for b in B.values() if b[2]==s and CAT.get(b[3])=='eco' and b[1]-b[0]>=450],float); add=lambda a,b:E[(E[:,0]>a)&(E[:,0]<=b),2].sum(); has=lambda f:E[(E[:,0]<=f)&(E[:,1]>f),2].sum()
        for f in range(9000,min(int(fs[-1])-6400,23400),900):
            if f not in U or f+900 not in U: continue
            c={u for u,v in U[f][s].items() if v[0] in R.BLD}; h=has(f)
            if len(c)<5 or h<=0: continue
            o.append((f/1800,len(c-set(U[f+900][s]))/len(c),E[(E[:,1]>f)&(E[:,1]<=f+1800),2].sum()/h,add(f-900,f)/h,*[add(f+900*k,f+900*(k+1))/h for k in range(0,6)]))
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: a=np.array([r for z in ex.map(one,games(sys.argv[1])) for r in z],float)
    ok=a[:,1]<.03; exp=np.array([a[ok&(abs(a[:,0]-r[0])<=1),4:].mean(0) for r in a])
    print('eco added per 30 s after, 1 = a side at that minute that lost hardly a con   | 0-30, 30-60 ... 150-180 s')
    for lo,hi in((0,.03),(.03,.1),(.1,.2),(.2,.35),(.35,1.01)):
        z=(a[:,1]>=lo)&(a[:,1]<hi)
        for nm,q in(('',z),(' eco lost under 5%',z&(a[:,2]<.05))):
            if q.sum()>7: print('  %3.0f-%3.0f%% of cons die in 30 s%-20s n %4d  before %.2f |'%(100*lo,min(100,100*hi),nm,q.sum(),a[q,3].mean()/np.mean([a[ok&(abs(a[:,0]-t)<=1),3].mean() for t in a[q,0]])),'  '.join('%.2f'%(a[q,4+i].mean()/exp[q,i].mean()) for i in range(6)),'  eco lost in 60 s %.1f%%'%(100*a[q,2].mean()))
