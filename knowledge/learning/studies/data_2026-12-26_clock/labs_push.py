"""Do fights near the enemy's labs go worse than the clock says?  (user 2026-12-26: "every second nanos and labs are adding units in that location ... you may have 4k av but if you are pushing into labs the labs are adding 100 m/s")
made = metal of ground army that appeared within 700 of a side's labs in 20 s; the arena rule against who won, by where the fight was.  Reads paper.json + the recordings."""
import sys,os,math,json
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, io, contextlib
from concurrent.futures import ProcessPoolExecutor
T=lambda n:n not in R.NO and n!='corfav'
def one(n):
    U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); F=sorted(U); born=[]
    for t in(0,1):
        seen=set()
        for f in F:
            for u,v in U[f][t].items():
                if u not in seen: seen.add(u); born.append((f,t,v[1],v[2],R.cost(v[0]) if T(v[0]) else 0,K.ms(v[0]) if T(v[0]) else 0))
    A=np.array([b for b in born if b[4]>0],float); W=json.load(open(os.path.join(K.FOG,'paper.json'))); out=[]
    rate=[[n,t,m,A[(A[:,1]==t)&(A[:,0]>m*1800-900)&(A[:,0]<=m*1800+900),4].sum()/60,sum(b[3]=='cornanotc' and b[2]==t and b[0]<=m*1800<b[1] for b in B.values())] for t in(0,1) for m in range(6,15)]
    for r in W:
        if r[0]!='F' or r[1]!=n or (n[0]=='v' and r[3]>=21500): continue
        s,f=r[2],r[3]; x,z=r[26:28]; bp=lambda t:[(b[4],b[5],1 if b[3] in R.LAB else .5) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3] in R.LAB]
        d=[min([math.hypot(a-x,b-z) for a,b,_ in bp(t)] or [9999]) for t in(s,1-s)]
        mk=[A[(A[:,1]==t)&(A[:,0]>f)&(A[:,0]<=f+600)&(np.hypot(A[:,2]-x,A[:,3]-z)<1800),5].sum() for t in(s,1-s)]
        o0,e0,o20,e20,sh,es,aa,ea=r[4:12]; me,he=r[12:19],r[19:26]
        out.append([*d,*mk,o20+800*max(0,sh-1.3*ea),e20+800*max(0,es-1.3*aa),float(me[5]<he[5]),s,f,r[1][0]=='u'])
    return out,rate
if __name__=='__main__':
    with contextlib.redirect_stdout(io.StringIO()): import paper_report as PR
    N=sorted({r[1] for r in PR.W}); 
    with ProcessPoolExecutor(4) as ex: Q=list(ex.map(one,N))
    a=np.array([r for q,_ in Q for r in q],float); g=np.array([i for i,(q,_) in enumerate(Q) for r in q]); od,ed,om,em,o,e,y,s,f,u=a.T; z=np.log((o+300)/(e+300)); z2=np.log((o+om+300)/(e+em+300))
    print('fights',len(a),'| within 1,800 of the fight in the next 20 s appeared (strength): ours median %d, theirs %d'%(np.median(om),np.median(em)))
    P=PR.cv([z],y,g)
    for lo,hi in((0,1000),(1000,1800),(1800,3000),(3000,99999)):
        k=(ed>=lo)&(ed<hi)&(ed<od); 
        if k.any(): print('  their nearest lab %5d-%5d away: n %3d | the clock gave %2d%%, won %2d%% | theirs made in 20 s / theirs there %.2f'%(lo,hi,k.sum(),100*P[k].mean(),100*y[k].mean(),(em[k]/(e[k]+300)).mean()))
    print('AUC rule %.3f | rule + what the labs really made within 1,800 %.3f | rule + how much nearer their labs are than ours %.3f'%(PR.auc(z,y),PR.auc(z2,y),PR.auc(PR.cv([z,(od-ed)/1000],y,g),y)))
    r=[x for _,q in Q for x in q]; print('ground army made, metal/s (min - max over games)'); [print('   %d:00  side 0 %3d-%3d  side 1 %3d-%3d  | nanos side 1 %d-%d'%(m,*[h(x[3] for x in r if x[2]==m and x[1]==t) for t in(0,1) for h in(min,max)],*[h(x[4] for x in r if x[2]==m and x[1]==1) for h in(min,max)])) for m in range(6,13,2)]
    print('u_UPG side 1:',[(x[2],round(x[3])) for x in r if x[0]=='u_UPG' and x[1]==1])
