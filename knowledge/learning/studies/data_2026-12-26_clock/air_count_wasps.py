"""air_sure.py's "at most" fit, with Wasps as their own line.  (#349)   python .../air_count_wasps.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_known_map import *
SETS['wasps']=('corape',)
from air_sure import one
if __name__=='__main__':
    G=games(sys.argv[1]); un=set(sorted({os.path.basename(os.path.dirname(p)) for p in G})[1::2])
    with ProcessPoolExecutor(4) as ex: A=list(ex.map(one,[(p,s,None) for p in G for s in(0,1)]))
    for k in SETS:
        q,r=(np.array([c[k] for n,_,O in A if (n in un)==h for _,c,_ in O],float) for h in(False,True)); best=None; e=lambda a,m,d:m*a[:,1]+d+a[:,2]*np.minimum(a[:,3],120)
        for m in(1,1.1,1.2,1.35,1.5,1.7,2):
            for d in(0,1,2,3,4,6):
                x=e(q,m,d); cov=(q[:,0]<=x).mean(); c=np.maximum(0,x-q[:,0]).mean()
                if cov>=.88 and (best is None or c<best[0]): best=(c,m,d)
        x=e(r,*best[1:]); h=r[:,0]>0; print('%-10s at most %.2f x known + %d: holds %.0f%% (%.0f%% when they have any, %d of %d moments); known %.1f true %.1f at most %.1f'%(k,*best[1:],100*(r[:,0]<=x).mean(),100*(r[:,0]<=x)[h].mean(),h.sum(),len(r),r[:,1].mean(),r[:,0].mean(),x.mean()))
