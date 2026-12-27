"""How many fighters / Shurikens / AA do they have?  (#346, user 2026-12-27: count them when you see them, take off what you killed, see how many were added by the next look)
Every 15 s from 6:00, both sides, all recordings; guesses v the truth.   now60 = seen in the last 60 s (what the Air map used);  known = every one ever seen, less those we saw die;
rate = known + what they have been adding a second, for the time since the last good look;     python .../air_count.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_games import *
SETS={'fighters':('corveng','corvamp'),'shurikens':('corbw',),'AA':('cormist','corcrash','corsent','corban','corrl','cormadsam','corerad','corflak')}
def one(a):
    p,s=a; U,B=R.load(p); S_,L=see(p,s); fs=sorted(U); sk=sorted(S_); out=[]; live={u for u in U[fs[0]][1-s]}
    st={k:dict(seen={},first={},dead=set(),look=0,hist=[]) for k in SETS}; j=0; bl=[(int(u),q) for u,q in B.items() if q[2]==1-s and q[3] in SETS['AA']]; bknown=set(); prev={}
    for f in fs:
        now=collections.defaultdict(set)
        while j<len(sk) and sk[j]<=f:
            for u,v in S_[sk[j]].items():
                for k,n in SETS.items():
                    if v[0] in n:
                        if u not in st[k]['seen']: st[k]['first'][u]=sk[j]
                        st[k]['seen'][u]=sk[j]
            j+=1
        T={int(u):v[0] for u,v in U[f][1-s].items()}
        if f in L:
            for u,q in bl:
                if q[0]<=f<q[1] and L[f][0][min(47,int(q[5]//256)),min(47,int(q[4]//256))]: bknown.add(u)
        for k,n in SETS.items():
            q=st[k]
            for u,t in list(q['seen'].items()):
                if u in prev and u not in T and f-t<=120: q['dead'].add(u)            # (died while we could see it)
        prev=T
        if f<10800 or f%450: continue
        for k,n in SETS.items():
            q=st[k]; true=sum(v in n for v in T.values())+(sum(1 for u,b in bl if b[0]<=f<b[1]) if k=='AA' else 0)
            extra=sum(1 for u in bknown if B[u if u in B else str(u)][1]>f) if k=='AA' else 0
            alive=[u for u in q['seen'] if u not in q['dead']]; now60=sum(1 for u in alive if f-q['seen'][u]<=1800)+extra
            known=len(alive)+extra; new=[t for t in q['first'].values() if f-t<=5400]; last=max(q['first'].values(),default=0); r=len(new)/180
            out.append((k,f,true,now60,known,r,(f-last)/30,min((f-t)/30 for t in q['seen'].values()) if q['seen'] else 999,sum(1 for u in alive if f-q['seen'][u]<=450)+extra,len(q['first'])+extra))
    return os.path.basename(os.path.dirname(p)),s,out
if __name__=='__main__':
    G=games(sys.argv[1])
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,[(p,s) for p in G for s in(0,1)]))
    import pickle; pickle.dump(Z,open(sys.argv[1]+'/air_count.pkl','wb'))
    names=sorted({n for n,_,_ in Z}); tune={n for i,n in enumerate(names) if i%2==0}
    for k in SETS:
        A=np.array([[*o[1:],n in tune,n[0]=='u' and s==0] for n,s,O in Z for o in O if o[0]==k and o[1]<=25200],float); f,t,n60,kn,r,sn,sa,n15,ev,tu,us=A.T; tu=tu>0
        X=np.c_[kn,r*np.minimum(sn,90),(f/1800-6)]; best=min(((np.abs(a*kn+b*r*np.minimum(sn,c)+d-t)[tu].mean(),a,b,c,d) for a in(1,1.15,1.3,1.5) for b in(0,.5,1,1.5) for c in(60,120,240) for d in(0,1,2)))
        G_={'now60':n60,'known':kn,'known less old (15 s look)':np.maximum(n15,.8*kn),'rate, plain':kn+r*np.minimum(sn,120),'known x 1.3':1.3*kn,'fitted %s'%(best[1:],):best[1]*kn+best[2]*r*np.minimum(sn,best[3])+best[4]}
        print('%s: %d moments, true mean %.1f'%(k,len(t),t.mean()))
        for g,e in G_.items():
            q=~tu; print('   %-44s off by %.1f (untuned games)  bias %+.1f   under half the truth %2.0f%%   over by half %2.0f%%'%(g,np.abs(e-t)[q].mean(),(e-t)[q].mean(),100*((e<t/2)&(t>=4))[q].mean(),100*((e>1.5*t+2))[q].mean()))
