"""Fights away from a raid, while a raid is out: does the control sum call them better if what the raid holds is taken out of that side's reinforcements?  (user 2026-12-26, one budget a side; study 2026-12-26_user_mirror2.md section 5)
python .../budget_control.py <infolog.txt> -> rows as JSON;  no argument: reads all rows from stdin and reports.  Truth of both sides; raid = 240+ metal of tanks within 1200 of a building of the other side, 2000+ from the fight;
sum at the fight, 20 s after both can be there: units that get there + labs.  budget = the raided side's labs give the raid's metal first (K x), only what is left comes to the fight"""
import sys,os,math,json
sys.path[:0]=[os.path.dirname(os.path.abspath(__file__)),os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','data_2026-12-26_fights')]
import numpy as np, raids as R, paths as Q, hold as H
RATE=2.0; T=20
def one(p):
    U,B=R.load(p); FF=[f for f in sorted(U) if 10800<=f<=25200]; o=[]; last=-9e9
    for f in FF:
        if f-last<300: continue
        fe=min(FF,key=lambda q:abs(q-f-1200))
        if fe-f<900: break
        tk=[{u:v for u,v in U[f][s].items() if Q.tank(v[0])} for s in(0,1)]
        if len(tk[0])<5 or len(tk[1])<5: continue
        P=[np.array([(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for v in tk[s].values()],float) for s in(0,1)]; b=[[q for q in B.values() if q[2]==s and q[0]<=f<q[1]] for s in(0,1)]; bp=[np.array([(q[4],q[5]) for q in b[s]],float) for s in(0,1)]
        g=max(R.groups(tk[0]),key=lambda q:sum(H.M(tk[0][u][0]) for u in q)); x,z=Q.med([tk[0][u] for u in g]); d=[np.hypot(P[s][:,0]-x,P[s][:,1]-z) for s in(0,1)]
        if P[1][d[1]<=900,2].sum()<500 or P[0][d[0]<=900,2].sum()<500: continue
        inr=[np.array([np.hypot(bp[1-s][:,0]-q[0],bp[1-s][:,1]-q[1]).min()<=1200 for q in P[s]])&(d[s]>2000) for s in(0,1)]; raid=[float(P[s][inr[s],2].sum()) for s in(0,1)]
        last=f; come=[]; lab=[]
        for s in(0,1):
            ok=np.maximum(0,d[s]-500)*1.15/np.maximum(20,P[s][:,3])<=T; come.append(float(P[s][ok,2].sum())); L=[(q[4],q[5]) for q in b[s] if q[3] in R.LAB]; t=0
            for q in b[s]:
                if q[3]=='cornanotc' and any(math.hypot(q[4]-a,q[5]-c)<600 for a,c in L): t+=RATE*max(0,40-max(0,math.hypot(q[4]-x,q[5]-z)-500)*1.15/72)
            lab.append(t)
        dead=[0,0]; F=[q for q in FF if f<=q<=fe]
        for a,c in zip(F,F[1:]):
            for s in(0,1): dead[s]+=sum(H.M(v[0]) for u,v in U[a][s].items() if Q.tank(v[0]) and u not in U[c][s] and math.hypot(v[1]-x,v[2]-z)<=1500)
        if sum(dead)>=400: o.append(dict(g=p.replace('\\','/').split('/')[-2],f=f,come=come,lab=lab,raid=raid,dead=dead))
    return o
def auc(x,y): x,y=np.array(x,float),np.array(y,bool); p,n=x[y],x[~y]; return float(np.mean([(np.sum(q>n)+.5*np.sum(q==n))/len(n) for q in p])) if len(p) and len(n) else float('nan')
if __name__=='__main__':
    if len(sys.argv)>1: print(json.dumps(one(sys.argv[1]))); sys.exit()
    J=[r for l in sys.stdin if l.startswith('[') for r in json.loads(l)]; W=[r for r in J if max(r['raid'])>=240]; print(len(J),'fights,',len(W),'with a raid out elsewhere, in',len({r['g'] for r in W}),'games')
    y=[r['dead'][1]>r['dead'][0] for r in W]
    def S(r,k):
        a=[r['come'][s]+max(0,r['lab'][s]-k*r['raid'][1-s]) for s in(0,1)]; return math.log((a[0]+300)/(a[1]+300))
    for nm,k in(('labs count in full',0),('budget x1',1),('budget x1.5',1.5),('budget x3',3)): v=[S(r,k) for r in W]; print('%-20s AUC %.3f, right side %.0f%%'%(nm,auc(v,y),100*np.mean([(q>0)==t for q,t in zip(v,y)])))
    v=[math.log((r['come'][0]+300)/(r['come'][1]+300)) for r in W]; print('%-20s AUC %.3f'%('no labs at all',auc(v,y)))
    print('median: come %d v %d, labs %d v %d, raid %d'%(*[np.median([r[k][s] for r in W]) for k in('come','lab') for s in(0,1)],np.median([max(r['raid']) for r in W])))
