"""Does the air belong in the control map?  (#340)  Every 15 s, every place where both sides' tanks stand within 900 now (or first do 21 s later): who has more army within 1,200 of it after the next 21 s of fighting (400+ metal dead)?
control = metal that can be there by 20 s, ours v theirs as our side knows it;  + air: our Shurikens that can be there, fewer when they have more fighters there, less AA_K per AA unit of theirs, WORTH metal of their tanks taken out each; and the same for theirs.
python .../air_map.py <folder with fog*/>       (numbers from the arena: AA_K 1.3, WORTH 300)"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from know import *
import math, hold as H, hold_new_fights as HN, paths_report as PR, pickle
AAU={'cormist':1,'corcrash':1,'corban':1,'corsent':5,'corrl':1,'corflak':5,'cormadsam':2,'corerad':5}; FIG=('corveng','corvamp'); SH=('corbw',)
def one(a):
    p,side=a; name=os.path.relpath(os.path.dirname(p),K.FOG); U,B=R.load(p); tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}; J={}
    for f in sorted(U):
        if not 9000<=f<20000 or f%450 or f+1260 not in U: continue
        us,en=tk(f,side),tk(f,1-side)
        if not us or not en: continue
        now=HN.meet(us,en); J[f]=[(x,z,0) for x,z in now]; c,d=tk(f+630,side),tk(f+630,1-side)
        if c and d:
            old=[((v[1]+e[1])/2,(v[2]+e[2])/2) for v in us.values() for e in en.values() if HN.inr(e,v[1],v[2],900)]; J[f]+=[(x,z,1) for x,z in HN.meet(c,d) if all(math.hypot(x-a,z-b)>1500 for a,b in old)]
        if not J[f]: del J[f]
    def q(c,f,U,B,lua): return f,Q.ask(c,U,f,side),[(t.x,t.z,t.k.fig,t.k.a2g,t.k.aa,t.k.air) for t in c.tracks.values() if t.k and (t.k.air and (t.age or 0)<=60 or t.k.aa>0)],[(b.x,b.z,b.k.aa) for b in c.builds.values() if b.k.aa>0]
    out=[]; got={g[0]:g[1:] for g in K.play(name,side,{},ask={f:q for f in J})}
    for f,C in J.items():
        pic,tr,bd=got[f]; own,nn=H.mine(U,B,f,side); X=[c[0] for c in C]; Z=[c[1] for c in C]; Bal,A=H.balance(pic,own,nn,X,Z)
        air=[[(v[1],v[2],v[0]) for v in U[f][s].values()] for s in(side,1-side)]; tow=[[(b[4],b[5],AAU[b[3]]) for b in B.values() if b[2]==s and b[0]<=f<b[1] and b[3] in AAU] for s in(side,1-side)]
        for i,(x,z,new) in enumerate(C):
            t0=f+630*new; dead=[0,0]
            for g in range(t0,t0+630,90):
                if g in U and g+90 in U:
                    for s,k in((side,0),(1-side,1)): dead[k]+=sum(H.M(v[0]) for u,v in U[g][s].items() if Q.tank(v[0]) and u not in U[g+90][s] and HN.inr(v,x,z,1200))
            if sum(dead)<400 or t0+630 not in U: continue
            left=[sum(H.M(v[0]) for v in tk(t0+630,s).values() if HN.inr(v,x,z,1200)) for s in(side,1-side)]
            n=lambda L,S,r:sum(1 for a,b,k in L if k in S and math.hypot(a-x,b-z)<=r); aa=lambda L,T_:sum(AAU.get(k,0) for a,b,k in L if math.hypot(a-x,b-z)<=900)+sum(w for a,b,w in T_ if math.hypot(a-x,b-z)<=900)
            r=[]
            for rs in(5400,2500,1500): r+=[n(air[0],SH,rs),n(air[1],SH,rs),n(air[0],FIG,rs),n(air[1],FIG,rs)]
            kn=[]
            for rs in(5400,2500,1500): kn+=[sum(1 for a,b,fg,ag,_,ar in tr if ar and ag and math.hypot(a-x,b-z)<=rs),sum(1 for a,b,fg,ag,_,ar in tr if ar and fg and math.hypot(a-x,b-z)<=rs)]
            kaa=sum(w for a,b,_,_,w,ar in tr if not ar and math.hypot(a-x,b-z)<=900)+sum(w for a,b,w in bd if math.hypot(a-x,b-z)<=900)
            out.append([new,left[0],left[1],*dead,float(A[4,i]),float(A[4,i]-Bal[4,i]),*r,aa(air[0],tow[0]),aa(air[1],tow[1]),*kn,kaa,sum(1 for _,_,k in air[0] if k in SH),sum(1 for _,_,k in air[1] if k in SH)])
    return p,side,out
if __name__=='__main__':
    os.environ['CLOCK_FOG']=sys.argv[1]+'/fog2'
    G=games(sys.argv[1])
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,[(p,s) for p in G for s in(0,1)]))
    pickle.dump(Z,open(sys.argv[1]+'/air.pkl','wb')); print(sum(len(o) for _,_,o in Z),'fights')
