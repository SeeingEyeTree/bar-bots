"""What do the ground maps leave out, and does it matter?  (#354, user 2026-12-27: "What are the ground maps still missing?")   python .../ground_gaps.py <folder with fog*/>
FIGHTS  every 15 s from 5:00, each place where both sides' tanks stand within 900 (400+ metal of tanks dies within 1,200 in the next 21 s): who loses less, told by the control map (metal there in 20 s, by the truth) with and without:
        our own towers (theirs are in it), the commanders, Wasps, strength instead of metal, AA stopped or not.   RAIDS  the raids of paths.py (trips3.json): what the raid map says, and the Shurikens / fighters near (no air in that map)
DOTS    of their living tanks (metal): in the map | on radar now, no type known, so left out | not known at all
Expected (written before running): own towers: hardly any change in all, clearly better near a base; commander, Wasps: under .01; air near a raid: the biggest; dots under 10%."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from know import *
import math, hold as H, hold_new_fights as HN, paths_report as PR
AAU={'cormist':1,'corcrash':1,'corban':1,'corsent':5,'corrl':1,'corflak':5,'cormadsam':2,'corerad':5}; FG={'corveng':1,'corvamp':1.8}
def sky(s,f,g): return s*(f+1)/(g+1) if g>f else s
def airworth(U,B,f,s,x,z):
    """worth in metal of side s's Shurikens at x,z in 20 s (the control map's rule), the Shurikens, Wasps in 20 s, fighters ours / theirs near, their AA"""
    a,b=U[f][s].values(),U[f][1-s].values(); n=lambda L,k,r:sum(math.hypot(v[1]-x,v[2]-z)<=r for v in L if v[0]==k); fg=lambda L:sum(FG[v[0]] for v in L if v[0] in FG and math.hypot(v[1]-x,v[2]-z)<=2000)
    sh,wa,f1,f2=n(a,'corbw',5700),n(a,'corape',3480),fg(a),fg(b); aa=sum(AAU[v[0]] for v in b if v[0] in AAU and math.hypot(v[1]-x,v[2]-z)<=900)+sum(AAU[q[3]] for q in B.values() if q[2]==1-s and q[0]<=f<q[1] and q[3] in AAU and math.hypot(q[4]-x,q[5]-z)<=900)
    return 200*max(0,sky(sh,f1,f2)-2.5*aa),sh,sky(wa,f1,f2),f1,f2,aa
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]; tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}; tow=[b for b in B.values() if K.ms(b[3])>0 and b[3] not in AAU]; rng=lambda n:K.ST.get(n,{}).get('range_g') or 400
    home=[]
    for s in(0,1): q=[b for b in B.values() if b[2]==s and b[0]<7200]; home.append((float(np.median([b[4] for b in q])),float(np.median([b[5] for b in q]))))
    for f in fs:
        if f<9000 or f%450 or f+630 not in U: continue
        a,b=tk(f,0),tk(f,1)
        if not a or not b: continue
        for x,z in HN.meet(a,b):
            dead=[0,0]
            for g in range(f,f+630,90):
                if g in U and g+90 in U:
                    for s in(0,1): dead[s]+=sum(H.M(v[0]) for u,v in U[g][s].items() if Q.tank(v[0]) and u not in U[g+90][s] and HN.inr(v,x,z,1200))
            if sum(dead)<400: continue
            r=[f,*dead]
            for s in(0,1):
                L=[v for v in tk(f,s).values() if max(0,math.hypot(v[1]-x,v[2]-z)-500)*1.15/Q.sp(v[0])<=20]; T=[b for b in tow if b[2]==s and b[0]<=f<b[1] and math.hypot(b[4]-x,b[5]-z)<=rng(b[3])+200]
                com=sum(1 for v in U[f][s].values() if v[0] in('corcom','armcom') and math.hypot(v[1]-x,v[2]-z)<=900)
                r+=[sum(H.M(v[0]) for v in L),sum(K.ms(v[0]) for v in L),sum(q[6] for q in T),sum(K.ms(q[3]) for q in T),com,*airworth(U,B,f,s,x,z),math.hypot(x-home[s][0],z-home[s][1])]
            o.append(r)
    dots=[]
    for s in(0,1):
        S,_=see(p,s); typed=set(); sk=sorted(S); j=0; last={}
        for f in fs:
            while j<len(sk) and sk[j]<=f:
                for u,v in S[sk[j]].items():
                    last[u]=sk[j]
                    if v[0]!='?': typed.add(u)
                j+=1
            if f<7200 or f%900: continue
            t=[0,0,0,0]
            for u,v in tk(f,1-s).items(): t[0 if u in typed else 1 if f-last.get(u,-1e9)<=60 else 2]+=H.M(v[0])
            t[3]=sum(1 for u in last if u not in typed and f-last[u]<=60); dots.append((f,s,*t))
    return os.path.basename(os.path.dirname(p)),o,dots
if __name__=='__main__':
    S=sys.argv[1]
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,games(S)))
    A=np.array([r for _,o,_ in Z for r in o],float); un=np.array([i%2==1 for i,(n,o,_) in enumerate(Z) for _ in o]); f,d0,d1=A[:,:3].T; a,b=A[:,3:15],A[:,15:27]; y=d0<d1; w=np.maximum(d0,d1)/np.minimum(np.maximum(1,d0),np.maximum(1,d1))>=1.5
    lr=lambda p,q:np.log((np.maximum(0,p)+300)/(np.maximum(0,q)+300)); print(len(Z),'games,',len(A),'fights, clear ones (1.5x)',w.sum())
    def tone(own=0,com=0,wasp=0,st=0,air=1):
        k=1 if st else 0; p,q=a[:,k]+own*a[:,2+k]*1.,b[:,k]+own*b[:,2+k]; c=6.5 if st else 1
        # the map of side 0 has THEIR towers in it and not its own: own = 0 is judged from both sides
        wa,wb=[(e[:,5]+wasp*370*e[:,7])*c*air for e in(a,b)]
        return p+com*a[:,4]*c-np.minimum(p,wb),q+com*b[:,4]*c-np.minimum(q,wa)
    def score(P,m): 
        # both sides' maps, each fight twice
        return PR.auc(np.r_[P[0][m],P[1][m]],np.r_[y[m],~y[m]])
    def maps(own=1,**k):
        p,q=tone(own=0,**k); tp,tq=(a[:,3],b[:,3]) if k.get('st') else (a[:,2],b[:,2]); return lr(p+own*tp,q+tq),lr(q+own*tq,p+tp)
    near=np.minimum(a[:,11],b[:,11]); hasT=(a[:,2]+b[:,2])>0; hasC=(a[:,4]+b[:,4])>0; hasW=(a[:,7]+b[:,7])>=2
    SETS=(('all',w),('towers there',w&hasT),('commander there',w&hasC),('Wasps there',w&hasW),('within 3,000 of a base',w&(near<3000)),('before 8:00',w&(f<14400)),('OTHER games',w&un))
    print('%-34s'%'who loses less, AUC',' '.join('%s (%d)'%(n,m.sum()) for n,m in SETS))
    for nm,k in(('control map as it is',dict(own=0)),('+ our own towers',dict(own=1)),('+ own towers, commander 1000',dict(own=1,com=1000)),('+ own towers, commander 3000',dict(own=1,com=3000)),('+ own towers, Wasps',dict(own=1,wasp=1)),('strength, own towers',dict(own=1,st=1)),('ground alone, own towers',dict(own=1,air=0))):
        P=maps(**k); print('%-34s'%nm,'  '.join('%.3f'%score(P,m) if m.sum()>20 else '  -  ' for _,m in SETS))
    P0,P1=maps(own=0),maps(own=1); co=lambda v:np.where(v>.4,1,np.where(v<-.4,-1,0)); ch=np.r_[co(P0[0])!=co(P1[0]),co(P0[1])!=co(P1[1])]; print('own towers change the colour in %.0f%% of the fights with towers of ours there'%(100*ch[np.r_[a[:,2]>0,b[:,2]>0]].mean()))
    d=np.array([q for *_,q0 in Z for q in q0],float)
    for m0 in(4,6,8,10,12): q=d[(d[:,0]>=m0*1800)&(d[:,0]<(m0+2)*1800)]; t=q[:,2:5].sum(); print('min %d-%d: their tanks (metal): type known at some time %.0f%%, a dot now with no type %.0f%%, never seen or lost as a dot %.0f%%  (dots without a type %.1f at a time)'%(m0,m0+2,*(100*q[:,2+i].sum()/t for i in range(3)),q[:,5].mean()))
