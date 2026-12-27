"""Reads paper.json (paper.py) and prints the step 2 tables."""
import sys,os,json,math
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run as K
W=json.load(open(os.environ.get('PAPER_OUT') or os.path.join(K.FOG,'paper.json'))); tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
def auc(p,y): a,b=p[y==1],p[y==0]; return float(np.mean((a[:,None]>b)+.5*(a[:,None]==b))) if len(a) and len(b) else float('nan')
def fit(Z,y):
    w=np.zeros(Z.shape[1]); I=np.eye(len(w)); I[0,0]=1e-6
    for _ in range(40): p=1/(1+np.exp(-Z@w)); w+=np.linalg.solve(Z.T@(Z*(p*(1-p))[:,None])+I,Z.T@(y-p)-I@w)
    return w
def cv(fs,y,g):
    Z=np.column_stack([np.ones(len(y))]+fs); P=np.zeros(len(y))
    for q in set(g): t=g!=q; m,s=Z[t].mean(0),Z[t].std(0)+1e-9; m[0],s[0]=0,1; P[~t]=1/(1+np.exp(-((Z[~t]-m)/s)@fit((Z[t]-m)/s,y[t])))
    return P
def fights():
    L=[r for r in W if r[0]=='F']; g=np.array([r[1] for r in L]); s=np.array([r[2] for r in L]); f=np.array([r[3] for r in L]); A=np.array([r[4:] for r in L],float)
    o0,e0,o20,e20,sh,es,aa,ea=A[:,:8].T; t=A[:,8:]; mine,his=t[:,:7],t[:,7:14]; y=(mine[:,5]<his[:,5]).astype(float); r=lambda a,b,k=15:np.log((a+k)/(b+k)); q=lambda a,b:np.log1p(np.maximum(0,a))-np.log1p(np.maximum(0,b))
    print('FIGHTS: %d rounds x 2 sides = %d calls in %d games'%(len(L)//2,len(L),len(set(g))))
    S={'fog':([r(o0,e0)],[r(o0,e0),r(o20,e20)],[r(o0,e0),r(o20,e20),q(sh-2*ea,es-2*aa)]),
       'full view':([r(mine[:,0],his[:,0])],[r(mine[:,0],his[:,0]),r(mine[:,1],his[:,1])],[r(mine[:,0],his[:,0]),r(mine[:,1],his[:,1]),q(mine[:,2]-2*his[:,4],his[:,2]-2*mine[:,4])])}
    for n,fs in S.items(): print('  %-10s AUC there now %.3f | + 20 s %.3f | + Shurikens beyond the AA %.3f'%(n,*[auc(cv(x,y,g),y) for x in fs]))
    # the arena's swing (knowledge/combat/swing_2026-12-26): each Shuriken beyond 1.3 per AA unit = 300 metal of tanks (~800 of our strength measure); nothing fitted but one slope
    sw=lambda o,e,a,b,x,y_:np.log((o+800*np.maximum(0,a-1.3*y_)+300)/(e+800*np.maximum(0,b-1.3*x)+300))
    z=sw(o20,e20,sh,es,aa,ea); zt=sw(mine[:,1],his[:,1],mine[:,2],his[:,2],mine[:,4],his[:,4]); z0=sw(o20,e20,0*sh,0*es,aa,ea); print('  one number, the arena swing, no fitting: fog %.3f, full view %.3f; the same without the air: fog %.3f'%(auc(z,y),auc(zt,y),auc(z0,y)))
    k=z0<np.log(.7); k2=k&(z>np.log(1.1)); print('  behind on the ground (under 0.7), by the arena rule ahead with the air: won %d of %d; behind and not lifted: won %d of %d'%(y[k2].sum(),k2.sum(),y[k&~k2].sum(),(k&~k2).sum()))
    P=cv(S['fog'][2],y,g); rng=np.random.default_rng(1); G=sorted(set(g)); bs=[]
    for _ in range(1000): k=np.concatenate([np.where(g==q)[0] for q in rng.choice(G,len(G))]); bs.append(auc(P[k],y[k]))
    print('  fog, with the air: 90%% range over which games are in it %.2f-%.2f'%tuple(np.nanquantile(bs,[.05,.95])))
    for lo,hi in((0,.2),(.2,.4),(.4,.6),(.6,.8),(.8,1.01)): k=(P>=lo)&(P<hi); print('   says %.1f-%.1f: won %3d%% of %d'%(lo,min(1,hi),100*y[k].mean() if k.any() else 0,k.sum()))
    u=np.array([a[0]=='u' for a in g])
    for nm,k in(('user side',u&(s==0)),('v5 alone',~u&(s==0)),('their side',s==1)): print('   %-10s AUC %.2f, n %d; lost rounds: %d, of them called under 0.5: %d, under 0.35: %d'%(nm,auc(P[k],y[k]),k.sum(),(k&(y==0)).sum(),(k&(y==0)&(P<.5)).sum(),(k&(y==0)&(P<.35)).sum()))
    b=[(P[k],y[k]) for k in(e20>1.05*0,)]; seen=(his[:,1]+50)/(e20+50); print('  their ground in 20 s, true / believed: median %.2f, quartiles %.2f-%.2f'%(np.median(seen),*np.quantile(seen,[.25,.75])))
def raids():
    L=[r for r in W if r[0]=='R']; print('RAIDS of the user\'s side, 400+ metal, 5:30-12:00: %d'%len(L))
    for h in('score','nogun','near','rich'): print('  %-6s target first %2d, in the first 3 %2d of %d'%(h,sum(r[11][h][0] for r in L if r[11][h]),sum(any(r[11][h]) for r in L),len(L)))
    print('  picking 3 at random would give %.1f'%sum(r[12] for r in L))
    print('  buildings (15 s old or more) they killed: %d, of them known to the clock 20 s before: %d'%(sum(r[19] for r in L),sum(r[20] for r in L))); K_=[r for r in L if r[19]]; print('  only the %d raids that killed one: in the first 3: %d; where the clock knew one of them: %d of %d'%(len(K_),sum(any(r[11]['score']) for r in K_),sum(any(r[11]['score']) for r in K_ if r[20]),sum(r[20]>0 for r in K_)))
    for r in L: print('   %-8s %5s sent %5d killed %5d at %5d,%5d -> %5d,%5d (%d buildings, %d known, nearest place known %d away) | places %2d | target is no %s | first 3 (x, z, eco, way s, open s, score) %s | Shurikens %d'%(r[1],tm(r[3]),r[4],r[5],r[6],r[7],*r[18],r[19],r[20],r[21],r[10],r[14],r[13],r[17]))
def tests():
    L=[r for r in W if r[0]=='T']; z=[r for r in L if r[4]==0 and r[11]]; A=np.array([r[11] for r in z],float); kill=np.array([r[6]>0 for r in z],float); paid=np.array([r[6]>=r[5] for r in z],float)
    print('SMALL PARTIES: %d; killed something %d%%, paid %d%%'%(len(z),100*kill.mean(),100*paid.mean())); print('  AUC for "kills something": the clock\'s seconds until outgunned there %.2f, the true one %.2f | "pays": %.2f, %.2f'%(auc(A[:,0],kill),auc(A[:,1],kill),auc(A[:,0],paid),auc(A[:,1],paid)))
    for lo,hi in((0,3),(3,12),(12,30),(30,61)): k=(A[:,0]>=lo)&(A[:,0]<hi); print('   clock says %2d-%2d s: killed something %3d%% of %d'%(lo,hi,100*kill[k].mean() if k.any() else 0,k.sum()))
    h=A[:,2]>0; print('  where the clock would have sent them: open by its count %d s, truly %d s (median), eco there %d, way %d s; where they went: truly %d s'%(np.median(A[h,2]),np.median(A[h,3]),np.median(A[h,4]),np.median(A[h,5]),np.median(A[h,1])))
    print('   truly open 12 s or more: the clock\'s place %d%%, theirs %d%%'%(100*(A[h,3]>=12).mean(),100*(A[h,1]>=12).mean()))
    D={}
    for r in L: D.setdefault((r[1],r[2],r[3]),{})[r[4]]=r
    q=[(d[0][9]-d[-15][9],d[15][9]-d[0][9],d[30][9]-d[0][9],d[0][7]-d[0][8],d[0][10]) for d in D.values() if all(k in d for k in(-15,0,15,30))]; q=np.array(q,float)
    for nm,k in(('all',q[:,3]>-1),('they sent 800+ more',q[:,3]>=800),('under 800',q[:,3]<800)):
        if k.any(): print('  open for the rest of the army (eco, change; median, mean), %s, n %d: 15 s before %d, %d | 15 s after %d, %d | 30 s after %d, %d'%(nm,k.sum(),*sum(([np.median(q[k,i]),q[k,i].mean()] for i in range(3)),[])))
def value():
    L=[r for r in W if r[0]=='V']; print('VALUE by the true positions (eco killed per second of the group, per 1,000 metal of it); %d raids of both sides'%len(L))
    m=np.array([r[5] for r in L])/1000; o=np.array([r[8] for r in L]); best=np.array([r[9] for r in L]); u=np.array([r[1][0]=='u' and r[2]==0 for r in L]); T=np.array([r[7] for r in L])
    for nm,k in(('all',m>0),('the user side',u),('raids that killed a standing building',T),('to 800 metal',m<=.8),('over 800',m>.8)):
        print('  %-38s n %3d |'%(nm,k.sum()),' | '.join('%s %.1f (really open 12 s+: %d%%, %d eco, %d s away)'%(h,(o[k,i,0]/m[k]).mean(),100*(o[k,i,1]>=12).mean(),np.median(o[k,i,2]),np.median(o[k,i,3])) for i,h in enumerate(('went','clock','nearest','richest'))),'| best there was %.1f'%(best[k]/m[k]).mean())
    d=(o[:,1,0]-o[:,2,0])/m; e=(o[:,1,0]-o[:,0,0])/m; print('  clock against nearest: better %d%%, worse %d%%, same %d%% | clock against where they went: better %d%%, worse %d%%'%(100*(d>.1).mean(),100*(d<-.1).mean(),100*(abs(d)<=.1).mean(),100*(e>.1).mean(),100*(e<-.1).mean()))
fights(); raids(); value(); tests()
