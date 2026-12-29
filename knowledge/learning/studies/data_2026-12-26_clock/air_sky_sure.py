"""The new colour (fighters in 20 s + 4.1 a lab a minute, 20 s) from what a side knows v the truth, and sure / unsure.  (#348)   python .../air_sky_sure.py <folder>"""
import sys,os,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_known_map import *
AL=('corap','coraap'); TH=.4
T2=1.8      # (#349: a fighter within 2,000 and one within 20 s each give log(ours / theirs), held to 1.2; the colour is their mean.  A T2 fighter counts 1.8)
def sky(f,l):
    lab=4.1/60*sum((w*np.maximum(0,20-np.hypot(PX-x,PZ-z)/300) for x,z,w in l),np.zeros((32,32))); d=[((PX-x)**2+(PZ-z)**2,(T2 if v>330 else 1)*w,v) for x,z,v,w in f]
    return np.array([sum((w*(q<=r(v)**2) for q,w,v in d),lab.copy()) for r in(lambda v:2000,lambda v:v*20+300)])
def lg2(m,e): return np.clip(np.log((m+1)/(e+1)),-1.2,1.2).mean(0)
def one(a):
    p,s=a; U,B=R.load(p); S_,L=see(p,s); fs=sorted(U); sk=sorted(S_); j=0; Kn={}; first={}; prev={}; lk={}; out=[]; lb=[(u,q) for u,q in B.items() if q[3] in AL]
    for f in fs:
        while j<len(sk) and sk[j]<=f:
            for u,v in S_[sk[j]].items():
                if v[0] in SETS['fighters']: Kn[u]=(float(v[1]),float(v[2]),SP[v[0]],sk[j]); first.setdefault(u,sk[j])
            j+=1
        T={int(u) for u in U[f][1-s]}
        for u in list(Kn):
            if u in prev and u not in T and f-Kn[u][3]<=120 or f-Kn[u][3]>9000: del Kn[u]
        prev=T
        if f in L:
            for u,q in lb:
                if q[2]!=s and q[0]<=f<q[1] and L[f][0][min(47,int(q[5]//256)),min(47,int(q[4]//256))]: lk[u]=q
        if f<10800 or f%900 or f>25200: continue
        lab=lambda t:[(float(q[4]),float(q[5]),1) for u,q in lb if q[2]==t and q[0]<=f<q[1]]
        m=sky(full(U,B,f,s)['fighters'],lab(s)); tl=lab(1-s); t=sky(full(U,B,f,1-s)['fighters'],tl); kl=[(float(q[4]),float(q[5]),1) for q in lk.values() if q[1]>f]
        kn=[(x,z,v,1) for x,z,v,_ in Kn.values()]; n=len(kn); rate=sum(f-q<=5400 for q in first.values())/180; most=1.1*n+3+rate*min(120,(f-max(first.values(),default=0))/30); hx=(9230,5857) if s==0 else (3058,6431)
        K=sky(kn,kl); hf=[(x,z,v,most/n) for x,z,v,_ in kn] if n else [(*hx,298,most)]; lg=lambda e:lg2(m,e); r=[lg(t),lg(K)]
        for add in(0,1,2,3): r.append(lg(sky(hf,[(x,z,1+add/len(kl)) for x,z,_ in kl] if kl else [(*hx,1+add)])))
        out.append((np.array(r),len(kl),len(tl)))
    return os.path.basename(os.path.dirname(p)),s,out
if __name__=='__main__':
    G=games(sys.argv[1])
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,[(p,s) for p in G for s in(0,1)]))
    un=set(sorted({n for n,_,_ in Z})[1::2]); O=[o for n,_,q in Z if n in un for o in q]; A=np.array([o[0] for o in O]); print('air labs known %.1f of %.1f'%(np.mean([o[1] for o in O]),np.mean([o[2] for o in O])))
    c=lambda x:np.where(x>TH,1,np.where(x<-TH,-1,0)); t,b=c(A[:,0]),c(A[:,1]); print('same colour %.0f%%; ours that is not %.1f%% of ours; ours that is theirs %.1f%%'%(100*(t==b).mean(),100*(t<1)[b==1].mean(),100*(t==-1)[b==1].mean()))
    for i,add in enumerate((0,1,2,3)):
        u=c(A[:,2+i])!=b; o=b==1; print('  labs + %d: unsure %.0f%%, wrong when sure %.0f%% unsure %.0f%%;  of ours: unsure %.0f%%, wrong when sure %.1f%% unsure %.0f%%'%(add,100*u.mean(),100*(t!=b)[~u].mean(),100*(t!=b)[u].mean(),100*u[o].mean(),100*(t<1)[o&~u].mean(),100*(t<1)[o&u].mean()))
