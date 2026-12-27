"""Is the Air map closer to the truth when what we have not seen is guessed?  (#346)   Every 30 s from 6:00, every square, both sides: the colour from what the side knows v the colour with everything.
python .../air_known_map.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_count import *
SP={'corbw':270,'corveng':297.6,'corvamp':360}; W={'corsent':5,'corerad':5,'corflak':5,'cormadsam':2}; N=lambda w:(np.arange(32)+.5)*384
PX,PZ=np.meshgrid(N(0),N(0),indexing='ij')
def tone(m,t):
    def there(l,k): return sum((w*((PX-x)**2+(PZ-z)**2<=(v*20+300)**2) for x,z,v,w in l[k]),np.zeros((32,32)))
    def aa(l): return sum((w*((PX-x)**2+(PZ-z)**2<=810000) for x,z,v,w in l['AA']),np.zeros((32,32)))
    f,g=there(m,'fighters'),there(t,'fighters'); sky=lambda s,f,g:np.where(g>f,s*(f+1)/(g+1),s)
    a=200*np.maximum(0,sky(there(m,'shurikens'),f,g)-2.5*aa(t)); b=200*np.maximum(0,sky(there(t,'shurikens'),g,f)-2.5*aa(m)); return np.clip(np.log((a+300)/(b+300))/1.6,-1,1)
def full(U,B,f,s):
    o={k:[] for k in SETS}
    for v in U[f][s].values():
        for k,n in SETS.items():
            if v[0] in n: o[k].append((float(v[1]),float(v[2]),SP.get(v[0],60),W.get(v[0],1)if k=='AA' else 1))
    for b in B.values():
        if b[2]==s and b[0]<=f<b[1] and b[3] in SETS['AA']: o['AA'].append((float(b[4]),float(b[5]),0,W.get(b[3],1)))
    return o
def one(a):
    p,s=a; U,B=R.load(p); S_,L=see(p,s); fs=sorted(U); sk=sorted(S_); j=0; Kn={}; first={k:{} for k in SETS}; ba={}; prev={}; out=[]; kind={n:k for k,q in SETS.items() for n in q}
    bl=[(int(u),q) for u,q in B.items() if q[2]==1-s and q[3] in SETS['AA']]
    for f in fs:
        while j<len(sk) and sk[j]<=f:
            for u,v in S_[sk[j]].items():
                k=kind.get(v[0])
                if k: Kn[u]=(k,v[0],float(v[1]),float(v[2]),sk[j]); first[k].setdefault(u,sk[j])
            j+=1
        T={int(u) for u in U[f][1-s]}
        for u in list(Kn):
            if u in prev and u not in T and f-Kn[u][4]<=120: del Kn[u]
        prev=T
        if f in L:
            for u,q in bl:
                if q[0]<=f<q[1] and L[f][0][min(47,int(q[5]//256)),min(47,int(q[4]//256))]: ba[u]=q
        ba={u:q for u,q in ba.items() if q[1]>f}
        if f<10800 or f%900 or f>25200: continue
        mine=full(U,B,f,s); truth=tone(mine,full(U,B,f,1-s)); r=[truth]
        for mode in ('now60','known','mem300','count'):
            t={k:[] for k in SETS}
            for k,n,x,z,l in Kn.values():
                if mode=='now60' and k!='AA' and f-l>1800 or mode=='mem300' and f-l>9000: continue
                if mode=='now60' and k=='AA' and f-l>3600: continue
                t[k].append([x,z,SP.get(n,60),W.get(n,1)if k=='AA' else 1])
            for q in ba.values(): t['AA'].append([float(q[4]),float(q[5]),0,W.get(q[3],1)])
            if mode=='count':
                for k in('fighters','AA'):
                    kn=len(t[k]); ft=list(first[k].values()); rate=sum(f-q<=5400 for q in ft)/180
                    if not kn: continue
                    since=(f-max(ft,default=f))/30; est=kn+rate*min(since,120) if k=='fighters' else 1.3*kn+rate*min(since,240)+1
                    for q in t[k]: q[3]*=est/kn
            r.append(tone(mine,t))
        out.append((f,np.array(r)))
    return os.path.basename(os.path.dirname(p)),s,out
if __name__=='__main__':
    G=games(sys.argv[1])
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,[(p,s) for p in G for s in(0,1)]))
    names=sorted({n for n,_,_ in Z}); un={n for i,n in enumerate(names) if i%2}
    for nm,pick in(('all',lambda n:1),('games not used for the numbers',lambda n:n in un)):
        A=np.concatenate([q[None] for n,_,O in Z if pick(n) for _,q in O]); t=A[:,0]; c=lambda x:np.where(x>.15,1,np.where(x<-.15,-1,0)); print(nm,len(A),'moments')
        for i,m in enumerate(('seen in the last 60 s (now)','never forget','forget after 5 min','count and guess')):
            e=A[:,i+1]; print('   %-28s same colour %.0f%%  says ours, is theirs %.1f%%  says ours, is not %.1f%%  says theirs, is not %.1f%%  off by %.3f'%(m,100*(c(e)==c(t)).mean(),100*((c(e)==1)&(c(t)==-1)).mean(),100*((c(e)==1)&(c(t)<1)).mean(),100*((c(e)==-1)&(c(t)>-1)).mean(),np.abs(e-t).mean()))
