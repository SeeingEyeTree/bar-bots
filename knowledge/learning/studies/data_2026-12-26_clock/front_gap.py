"""How far behind the edge of our ground does the main group stand, and does it move?  (study 2026-12-26_map_control.md section 10)   CLOCK_FOG=... python .../front_gap.py <name> <side> <from s> <to s> [step s]
gap = from the main group's middle, toward their base, to the last place that is ours if both commit (known truth, both sides);  moved = its middle in the last 10 s;  still = share of its units that moved under 60 in 10 s;  air = fighters ours v theirs alive"""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
def rows(n,s,lo,hi,step):
    U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); FF=sorted(U); X,Z=CH.XX,CH.ZZ; fb=np.array([(q[4],q[5]) for q in B.values() if q[2]==1-s and q[0]<9000],float); out=[]
    for t in range(lo,hi+1,step):
        f=min(FF,key=lambda q:abs(q-t*30)); fp=min(FF,key=lambda q:abs(q-f+300)); ids={u:v for u,v in U[f][s].items() if Q.tank(v[0])}
        if not ids: continue
        G=max(R.groups(ids),key=lambda q:sum(H.M(ids[u][0]) for u in q)); x,z=Q.med([ids[u] for u in G]); A=[CH.grow(CH.side(U,B,f,k),X,Z) for k in(0,1)]; us,_=CH.held(A[s],A[1-s]); g={(int(a//Q.CELL),int(b//Q.CELL)):v>0 for a,b,v in zip(X,Z,us)}
        e=[(q[4],q[5]) for q in B.values() if q[2]==1-s and q[0]<=f<q[1]]; ex,ez=np.median(e,0); L=math.hypot(ex-x,ez-z); gap=0
        for r in range(0,int(L),128):
            if g.get((int((x+(ex-x)*r/L)//Q.CELL),int((z+(ez-z)*r/L)//Q.CELL))): gap=r
            elif r-gap>400: break
        o=[U[fp][s][u] for u in G if u in U[fp][s]]; mv=math.hypot(x-Q.med(o)[0],z-Q.med(o)[1]) if o else 0; st=np.mean([math.hypot(ids[u][1]-U[fp][s][u][1],ids[u][2]-U[fp][s][u][2])<60 for u in G if u in U[fp][s]]) if o else 0
        ne=min([math.hypot(v[1]-x,v[2]-z) for v in U[f][1-s].values() if Q.tank(v[0])] or [9999]); fi=[sum(1 for v in U[f][k].values() if v[0] in('corveng','armfig','corvamp','armhawk')) for k in(s,1-s)]; sh=[sum(1 for v in U[f][k].values() if v[0]=='corbw') for k in(s,1-s)]
        out.append(dict(t=t,m=sum(H.M(ids[u][0]) for u in G),all=sum(H.M(v[0]) for v in ids.values()),en=sum(H.M(v[0]) for v in U[f][1-s].values() if Q.tank(v[0])),x=x,z=z,gap=gap,mv=mv,st=st,ne=ne,fi=fi,sh=sh,n=len(G)))
    return out
if __name__=='__main__':
    n,s,lo,hi=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4])
    for r in rows(n,s,lo,hi,int(sys.argv[5]) if len(sys.argv)>5 else 10): print('%d:%02d main %5d of %5d (theirs %5d) at %5d,%5d | gap to the edge %4d | moved %4d in 10 s, %3d%% still | nearest enemy %4d | fighters %d v %d, Shurikens %d v %d'%(r['t']//60,r['t']%60,r['m'],r['all'],r['en'],r['x'],r['z'],r['gap'],r['mv'],100*r['st'],r['ne'],*r['fi'],*r['sh']))
