"""How much of the ground it controls does a side see, and who walks in unseen?  (#328, user 2026-12-26: "You can't really control an area you don't have vision of")
python .../vision.py <infolog> <side> <from s> <to s>     per 2 minutes, from what the side saw ([CL] sight / radar, [CS] units) and the truth ([PU]):
ours = ground we win if both commit (the truth); edge = the part of it within 1000 of ground that is not; sees = sight or radar there; tanks in = metal-min of their tanks on our ground, the share of it unseen;
came = their tanks that stepped onto our ground, how many were unseen then, and the median seconds until seen; eyes = our radar towers, air scouts, ground scouts; cons = theirs, air / ground"""
import sys,os,math,re,collections; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
def seen(path,side):
    CL={}; CS=collections.defaultdict(set); ally=None; C=nx=nz=0; tag='<T%d>'%side; txt=open(path,encoding='utf-8',errors='replace').read().splitlines(); has=any(tag in l and '[CL]' in l for l in txt[:200000])
    for l in txt:
        i=l.find('[C')
        if i<0 or l[i:i+4] not in('[CM]','[CL]','[CS]') or (has and tag not in l): continue
        p=l[i:].split(' ')
        if p[0]=='[CM]': C,nx,nz=int(p[1]),int(p[2]),int(p[3])
        elif p[0]=='[CL]': CL[int(p[1])]=[np.array([int(c) for h in q.strip() for c in format(int(h,16),'04b')],bool)[:nx*nz].reshape(nz,nx) for q in p[2:4]]
        elif len(p)>2:
            for q in p[2].strip().split(';'):
                if q: CS[int(p[1])].add(q.split(':')[0])
    return CL,CS,C,nx,nz
def main(path,s,lo,hi,step=120):
    U,B=R.load(path); F=sorted(U); CL,CS,C,nx,nz=seen(path,s); CF=np.array(sorted(CL)); X,Z=np.meshgrid((np.arange(nx)+.5)*C,(np.arange(nz)+.5)*C); x,z=X.ravel(),Z.ravel(); k0=type(next(u for f in reversed(F) for u in U[f][0])); AIRS={'corfink','armpeep'}; GS={'corfav','armfav'}
    D=lambda a,b:np.hypot(a[:,None,0]-b[None,:,0],a[:,None,1]-b[None,:,1]).min(1) if len(a) and len(b) else np.full(len(a),9e9); xy=np.stack([x,z],1); st={}; came=[]
    SF=np.array(sorted(CS)); vis=lambda f:{k0(u) for g in SF[(SF>f-60)&(SF<=f+30)] for u in CS[g]}
    for m in range(lo,hi,step):
        r=[]; new=0; unseen=0; late=[]
        for f in [f for f in F if m*30<=f<(m+step)*30 and f%90==0][::2]:
            if not any(Q.tank(v[0]) for v in U[f][0].values()) or not any(Q.tank(v[0]) for v in U[f][1].values()): continue
            A=[CH.grow(CH.side(U,B,f,k),x,z) for k in(s,1-s)]; h=CH.held(A[0],A[1])[0]>0
            if not h.any(): continue
            no=xy[~h]; ed=h&(D(xy,no)<=1000); g=CF[np.argmin(abs(CF-f))]; L,Ra=[q.ravel() for q in CL[g]]; V=L|Ra; vs=vis(f); on=un=0
            for u,v in U[f][1-s].items():
                if not Q.tank(v[0]): continue
                c=min(nz-1,int(v[2]//C))*nx+min(nx-1,int(v[1]//C)); i=h[c]; M=H.M(v[0])
                if i:
                    on+=M; un+=M*(u not in vs)
                    if not st.get(u): new+=1; unseen+=u not in vs; st[u]=(f,u in vs)
                    elif not st[u][1] and u in vs: late.append((f-st[u][0])/30); st[u]=(f,True)
                else: st.pop(u,None)
            n=collections.Counter(v[0] for v in U[f][s].values()); e=collections.Counter(v[0] for v in U[f][1-s].values()); rad=sum(1 for q in B.values() if q[2]==s and q[0]<=f<q[1] and q[3] in('corrad','corarad','armrad'))
            r.append([h.mean(),L[h].mean(),V[h].mean(),L[ed].mean() if ed.any() else np.nan,V[ed].mean() if ed.any() else np.nan,on,un,rad,sum(n[k] for k in AIRS),sum(n[k] for k in GS),e['corca']+e['armca']+e['coraca'],e['corcv']+e['armcv']+e['corck']+e['coracv']])
        if not r: continue
        a=np.nanmean(np.array(r,float),0)
        print('%2d:%02d ours %2.0f%% of the map | seen %3.0f%% (in sight %2.0f%%) | the edge %3.0f%% (%2.0f%%) | their tanks on it %5.0f metal, unseen %3.0f%% | came in %3d, unseen then %3.0f%%, seen after %3.0f s | radars %4.1f air scouts %4.1f ground scouts %4.1f | their cons air %4.1f ground %4.1f'%(m//60,m%60,100*a[0],100*a[2],100*a[1],100*a[4],100*a[3],a[5],100*a[6]/max(1,a[5]),new,100*unseen/max(1,new),np.median(late) if late else 0,*a[7:12]))
if __name__=='__main__': print(sys.argv[1][-40:]); main(sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]))
