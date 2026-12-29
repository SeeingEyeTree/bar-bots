"""Do raids that go where the enemy grows do better? (#355)   python .../growth_raids.py
206 recorded raids.  Place = where the raid first has 3+ of their eco buildings within 600 (raids that never do are left out).  growth = share of that side's growth (GM.Growth on paper: half last minute's eco, half cons beside eco) in the 3 x 3 cells round it, known at the START of the raid; value = the same of all that stands.
Outcome: their eco added in the 2 minutes from arrival / in the 2 minutes before the start; their cons lost in those 2 minutes.
Expected (written before): the third with the most growth leaves them building 0.1-0.2 slower than the third with the least, with more cons dead; value tells less."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from growth_case import *
import json
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'
def game(a):
    p,rows=a; U,B=R.load(p); fs=sorted(U); o=[]
    near=lambda f:min(fs,key=lambda q:abs(q-f))
    for r in rows:
        e=1-r['side']; f=near(r['f']); at=None
        eco=[b for b in B.values() if b[2]==e and CAT.get(b[3])=='eco' and b[1]-b[0]>=450]
        for w in r['way']:
            if sum(1 for b in eco if b[0]<=w[0]<b[1] and (b[4]-w[1])**2+(b[5]-w[2])**2<360000)>=3: at=w; break
        if not at or at[0]+3600>fs[-1]: continue
        old=[b for b in B.values() if b[2]==e and b[0]<=f<b[1]]; ec=[b for b in old if CAT.get(b[3])=='eco']
        if len(ec)<15: continue
        c=cells; k=c([(b[4],b[5],1) for b in ec]); has=(box(k)>0)*1.; con=c([(v[1],v[2],1) for v in U[f][e].values() if v[0] in R.BLD]); rec=c([(b[4],b[5],val(b[3])) for b in ec if b[0]>f-1800]); n1=lambda x:x/max(1e-9,x.sum())
        g=box((n1(rec)+n1(con*has))/2); v=box(n1(c([(b[4],b[5],val(b[3])) for b in old]))); hot=c([(at[1],at[2],1)])>0
        add=lambda a,b:sum(val(q[3]) for q in eco if a<q[0]<=b)
        before=add(f-3600,f); after=add(at[0],at[0]+3600)
        if before<=0: continue
        cs={u for u,q in U[near(at[0])][e].items() if q[0] in R.BLD}; dead=len(cs-set(U[near(at[0]+3600)][e]))/max(1,len(cs))
        o.append((g[hot].sum(),v[hot].sum(),after/before,dead,r['kv'],r['m'],r['lost'],np.log(max(1,r['all'][0])/max(1,r['all'][1])),r['f']/1800,r['name'][0]=='u' and r['side']==0))
    return o
if __name__=='__main__':
    J=[]
    for d in('fog2','fognew'):
        by={}
        for r in json.load(open(S+d+'/trips3.json')): by.setdefault(r['name'],[]).append(r)
        J+=[(S+d+'/'+n+'/infolog.txt',v) for n,v in by.items()]
    with ProcessPoolExecutor(3) as ex: a=np.array([r for z in ex.map(game,J) for r in z],float)
    print(len(a),'raids that reached their eco,',int(a[:,9].sum()),'the user')
    for nm,i in(('growth',0),('value',1)):
        q=np.argsort(a[:,i])
        for t,m in zip(('least','middle','most'),np.array_split(q,3)):
            x=a[m]; print('%-7s %-6s share %.2f | builds after/before %.2f (median) | cons dead in 2 min %2.0f%% | killed per metal %.2f | lost %2.0f%% | army ratio %.2f | minute %.1f'%(nm,t,x[:,i].mean(),np.median(x[:,2]),100*x[:,3].mean(),x[:,4].sum()/x[:,5].sum(),100*(x[:,6]*x[:,5]).sum()/x[:,5].sum(),np.exp(np.median(x[:,7])),x[:,8].mean()))
    y=np.log(np.clip(a[:,2],.05,20)); z=lambda x:(x-x.mean())/x.std(); X=np.c_[np.ones(len(a)),z(a[:,0]),z(a[:,1]),z(a[:,7]),z(a[:,8]),z(np.log(a[:,5]))]
    rng=np.random.default_rng(1); fit=lambda i:np.linalg.lstsq(X[i],y[i],rcond=None)[0]; b=fit(np.arange(len(a))); bs=np.array([fit(rng.integers(0,len(a),len(a))) for _ in range(500)]); lo,hi=np.percentile(bs,[5,95],0)
    for n,j in(('growth',1),('value',2),('army ratio',3),('minute',4),('raid size',5)): print('  builds after/before, one step more %-10s x%.2f  (90%%: %.2f-%.2f)'%(n,np.exp(b[j]),np.exp(lo[j]),np.exp(hi[j])))
    for nm,m in(('growth share 0.15+',a[:,0]>=.15),('under 0.15',a[:,0]<.15),('... 0.15+ and half or more came through',(a[:,0]>=.15)&(a[:,6]<=.5)),('under 0.15 and half or more came through',(a[:,0]<.15)&(a[:,6]<=.5)),('the user',a[:,9]>0),('killed 20%+ of the cons',a[:,3]>=.2),('killed under 5%',a[:,3]<.05)):
        x=a[m]; print('  %-42s n %2d share %.2f | after/before %.2f | cons dead %2.0f%% | army ratio %.2f'%(nm,len(x),x[:,0].mean(),np.median(x[:,2]),100*x[:,3].mean(),np.exp(np.median(x[:,7]))))
