"""Confidence for the Air map (#346): a square is unsure when what they may have more than we know of would change its colour.   How often is a sure / unsure square wrong?   python .../air_sure.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import air_known_map as AK
from air_known_map import *
Z=None
def hi(p,s,k,Q=.85): return None
def one(a):
    p,s,H=a; U,B=R.load(p); S_,L=see(p,s); fs=sorted(U); sk=sorted(S_); j=0; Kn={}; first={k:{} for k in SETS}; ba={}; prev={}; out=[]; kind={n:k for k,q in SETS.items() for n in q}; bl=[(int(u),q) for u,q in B.items() if q[2]==1-s and q[3] in SETS['AA']]
    for f in fs:
        while j<len(sk) and sk[j]<=f:
            for u,v in S_[sk[j]].items():
                k=kind.get(v[0])
                if k: Kn[u]=(k,v[0],float(v[1]),float(v[2]),sk[j]); first[k].setdefault(u,sk[j])
            j+=1
        T={int(u) for u in U[f][1-s]}
        for u in list(Kn):
            if u in prev and u not in T and f-Kn[u][4]<=120 or f-Kn[u][4]>9000: del Kn[u]
        prev=T
        if f in L:
            for u,q in bl:
                if q[0]<=f<q[1] and L[f][0][min(47,int(q[5]//256)),min(47,int(q[4]//256))]: ba[u]=q
        ba={u:q for u,q in ba.items() if q[1]>f}
        if f<10800 or f%900 or f>25200: continue
        mine=full(U,B,f,s); tr=full(U,B,f,1-s); t={k:[] for k in SETS}; cnt={}
        for k,n,x,z,l in Kn.values(): t[k].append([x,z,SP.get(n,60),W.get(n,1)if k=='AA' else 1])
        for q in ba.values(): t['AA'].append([float(q[4]),float(q[5]),0,W.get(q[3],1)])
        for k in SETS:
            ft=list(first[k].values()); rate=sum(f-q<=5400 for q in ft)/180; seen=sum(1 for v in Kn.values() if v[0]==k and f-v[4]<=450); since=(f-max(ft,default=9000))/30
            cnt[k]=(len(tr[k]),len(t[k]),rate,since,seen,f)
        r=None
        if H:
            base=tone(mine,t); h={}
            for k in SETS:
                n,add,mul=len(t[k]),*H[k]; e=mul*n+add+cnt[k][2]*min(since if False else cnt[k][3],120); 
                h[k]=[[x,z,v,w*(e/n if n else 1)] for x,z,v,w in t[k]] if n else [[AK_HOME[1-s][0],AK_HOME[1-s][1],SP['corbw' if k=='shurikens' else 'corveng'] if k!='AA' else 0,e]]
            r=np.array([tone(mine,tr),base,tone(mine,h)])
        out.append((f,cnt,r))
    return os.path.basename(os.path.dirname(p)),s,out
AK_HOME=[(3058,6431),(9230,5857)]
if __name__=='__main__':
    G=games(sys.argv[1]); names=sorted({os.path.basename(os.path.dirname(p)) for p in G}); un=set(names[1::2])
    with ProcessPoolExecutor(7) as ex:
        A=list(ex.map(one,[(p,s,None) for p in G for s in(0,1)])); H={}
        for k in SETS:
            q=np.array([c[k] for n,_,O in A if n not in un for _,c,_ in O],float); best=None
            for mul in(1,1.1,1.2,1.35,1.5,1.7,2):
                for add in(0,1,2,3,4,6):
                    e=mul*q[:,1]+add+q[:,2]*np.minimum(q[:,3],120); cov=(q[:,0]<=e).mean()
                    if cov>=.88:
                        c=np.maximum(0,e-q[:,0]).mean()
                        if best is None or c<best[0]: best=(c,add,mul,cov)
            H[k]=best[1:3]; q=np.array([c[k] for n,_,O in A if n in un for _,c,_ in O],float); e=best[2]*q[:,1]+best[1]+q[:,2]*np.minimum(q[:,3],120); print('%-10s at most %.2f x known + %d + what they added since: holds in %.0f%% (untuned), mean known %.1f true %.1f at most %.1f'%(k,best[2],best[1],100*(q[:,0]<=e).mean(),q[:,1].mean(),q[:,0].mean(),e.mean()))
        Z=list(ex.map(one,[(p,s,H) for p in G for s in(0,1)]))
    c=lambda x:np.where(x>.15,1,np.where(x<-.15,-1,0))
    M=np.concatenate([r[None] for n,_,O in Z if n in un for _,_,r in O]); t,b,h=(c(M[:,i]) for i in range(3)); u=b!=h
    print('untuned games: unsure squares %.0f%%;  wrong when sure %.1f%%, when unsure %.0f%%;   of the squares we call ours: unsure %.0f%%, wrong when sure %.1f%%, when unsure %.0f%%;  wrong squares marked %.0f%%'%(100*u.mean(),100*(b!=t)[~u].mean(),100*(b!=t)[u].mean(),100*u[b==1].mean(),100*(b!=t)[(b==1)&~u].mean(),100*(b!=t)[(b==1)&u].mean(),100*u[b!=t].mean()))
    for n,s,O in Z:
        if n=='u_mirror':
            for f,cn,r in O:
                if (s,f//900) in((1,28),(1,29),(0,16),(1,13)): bb,hh,tt=c(r[1]),c(r[2]),c(r[0]); print('mirror side %d %d:%02d ours: known %.0f%% sure %.0f%% true %.0f%%   (true, known) %s'%(s,f//1800,f//30%60,100*(bb==1).mean(),100*((bb==1)&(hh==1)).mean(),100*(tt==1).mean(),{k:v[:2] for k,v in cn.items()}))
