"""Is the map of allowed ground true?  Every 30 s, every ground group of both sides (300+ metal, not in a fight yet: nothing of theirs within 900): the map from what its side knows; where it stands 20 s later, was that ground green (not outgunned there before it arrives)?
Then the next 30 s: metal lost, metal of theirs killed within 900, only where they met anything (theirs within 900 at some point).  Real metal (Brute 235).  python .../green_test.py  (CLOCK_FOG)"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, paths_report as PR
M=lambda n:{'corraid':235,'corgator':120,'correap':690}.get(n) or R.cost(n)
def one(a):
    name,side=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=sorted(U); end=20000 if name[0]=='v' else 25200; T=[f for f in F if 9000<=f<end-1530 and f%900==0 and all(f+d in U for d in(630,1530))]
    pics=dict(K.play(name,side,{},ask={f:(lambda c,f,U,B,lua:(f,Q.ask(c,U,f,side))) for f in T})); out=[]; tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}
    P=dict(Q.P0,PUSH=float(os.environ.get('PUSH','0')))
    for f in T:
        al_,en=tk(f,side),tk(f,1-side); us={u:v for u,v in al_.items() if v[0] in Q.ASSAULT} if os.environ.get('ASSAULT') else al_
        for g in R.groups(us):
            m=sum(M(us[u][0]) for u in g); x,z=Q.med([us[u] for u in g])
            if m<300 or any(math.hypot(v[1]-x,v[2]-z)<900 for v in en.values()): continue
            L=[U[f+630][side][u] for u in g if u in U[f+630][side]]
            if len(L)<.7*len(g): continue
            hx,hz=Q.med(L)
            if math.hypot(hx-x,hz-z)<500 or sum(math.hypot(v[1]-hx,v[2]-hz)<700 for v in L)<.6*len(L): continue          # it moved, and together
            w=sum(K.ms(us[u][0]) for u in g); pic=dict(pics[f],rest=[(v[1],v[2],K.ms(v[0])) for u,v in al_.items() if u not in g]); sh=Q.shut_map(pic,w,P); s=float(sh[Q.ij(hx,hz)])
            e0=tk(f+630,1-side); met=[u for u,v in e0.items() if math.hypot(v[1]-hx,v[2]-hz)<900]; later=[u for u,v in tk(f+1080,1-side).items() if (f+1080) in U and math.hypot(v[1]-hx,v[2]-hz)<900] if f+1080 in U else []
            if not met and not later: continue
            lost=sum(M(us[u][0]) for u in g if u in U[f+630][side] and u not in U[f+1530][side]); al={**tk(f+1080,1-side),**e0} if f+1080 in U else e0; kill=sum(M(al[u][0]) for u in set(met)|set(later) if u not in U[f+1530][1-side])
            bl=sum(b[6] for b in B.values() if b[2]==1-side and f+630<b[1]<=f+1530 and b[1]-b[0]>=450 and math.hypot(b[4]-hx,b[5]-hz)<900); near=sum(K.ms(v[0]) for v in en.values() if math.hypot(v[1]-hx,v[2]-hz)<900)
            mate=sum(K.ms(v[0]) for u,v in tk(f+630,side).items() if u not in g and math.hypot(v[1]-hx,v[2]-hz)<1300); air=sum(v[0] in('corbw','armkam') for v in U[f+630][side].values() if math.hypot(v[1]-hx,v[2]-hz)<1500)
            out.append((name,side,f,m,s,lost,kill,bl,w,near,mate,air))
    return out
def show(W,t):
    a=np.array([r[1:] for r in W],float); s,m,lost,kill,bl=a[:,3],a[:,2],a[:,4],a[:,5],a[:,6]; print(t,'moves into contact:',len(a))
    for nm,k in(('dark: shut before it is there (<20 s)',s<20),('closing (20-40 s)',(s>=20)&(s<40)),('green (40 s+)',s>=40)):
        if k.any(): print('   %-38s n %3d | lost %2d%% of the group in the next 30 s | killed %.2f of theirs for each metal lost, with eco %.2f | came out ahead %2d%%'%(nm,k.sum(),100*lost[k].sum()/m[k].sum(),kill[k].sum()/max(1,lost[k].sum()),(kill[k].sum()+bl[k].sum())/max(1,lost[k].sum()),100*((kill+bl)[k]>=lost[k]).mean()))
    y=(kill+bl)>=lost; n=a[:,8]; print('   tells "came out ahead" from "did not": map %.2f, who stood there when it left %.2f, the size of the group alone %.2f'%(PR.auc(s,y),PR.auc(np.log((a[:,7]+300)/(n+300)),y),PR.auc(m,y)))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: W=[r for q in ex.map(one,[(n,s) for n in NM for s in(0,1)]) for r in q]
    json.dump(W,open(os.path.join(K.FOG,'green%s%s.json'%('_assault' if os.environ.get('ASSAULT') else '','_push' if os.environ.get('PUSH') else '')),'w')); show(W,'ALL'); lone=[r for r in W if r[10]<.3*r[8]]; show(lone,'ALONE (others of its side within 1,300 under 30% of it)'); show([r for r in lone if r[11]<4],'ALONE, without Shurikens over it')
