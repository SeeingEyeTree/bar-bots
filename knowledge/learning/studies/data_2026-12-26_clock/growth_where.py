"""Which places does a side's growth come from?  Share of the eco added in the next minute, by box of 3 x 3 cells round each spot, told from what can be seen now.   python .../growth_where.py <folder>
corr = over the cells of a side; error = mean |told - true| of the share of the boxes that hold 5%+ of either"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from growth_case import *
N_=['what stands (value)','eco count','edge x room','cons','cons x eco beside','cons x room','cons beside + edge/3','built last minute','built last + cons']
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]
    for f in range(9000,int(fs[-1])-1800,1800):
        if f not in U: continue
        for s in(0,1):
            old=[b for b in B.values() if b[2]==s and b[0]<=f<b[1]]; eco=[b for b in old if CAT.get(b[3])=='eco']; new=[b for b in B.values() if b[2]==s and CAT.get(b[3])=='eco' and f<b[0]<=f+1800 and b[1]-b[0]>=450]
            if len(eco)<15 or len(new)<8: continue
            c=lambda L:cells(L); k=c([(b[4],b[5],1) for b in eco]); al=c([(b[4],b[5],1) for b in old]); con=c([(v[1],v[2],1) for v in U[f][s].values() if v[0] in R.BLD]); rec=c([(b[4],b[5],val(b[3])) for b in eco if b[0]>f-1800]); has=(box(k)>0)*1.; room=np.maximum(0,1-al/32.); ed=has*(box((k>0)*1.)<9)*room; n1=lambda x:x/max(1e-9,x.sum())
            T=(c([(b[4],b[5],val(b[3])) for b in old]),k,ed,con,con*has,con*has*room,n1(con*has)+n1(ed)/3,rec,n1(rec)+n1(con*has)); q=box(n1(c([(b[4],b[5],val(b[3])) for b in new])))
            r=[]
            for t in T:
                t=box(n1(t)); big=(t>.05)|(q>.05); r+=[np.corrcoef(t.ravel(),q.ravel())[0,1] if t.std()>0 else 0,abs(t-q)[big].mean()]
            o.append(r)
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: a=np.array([r for z in ex.map(one,games(sys.argv[1])) for r in z],float)
    print(len(a),'side-minutes'); [print('  %-24s corr %.2f  error %.3f'%(n,a[:,2*i].mean(),a[:,2*i+1].mean())) for i,n in enumerate(N_)]
