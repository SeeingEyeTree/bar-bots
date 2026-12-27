"""How much of each side's tank strength is shooting?  (#326: 3-4x their army and even trades)   python .../shooting.py <infolog> <side> <from s> <to s>
fire = an enemy tank or building within its own range + 60 (the truth, every 5 s);  far = the strength-weighted median distance of our tanks to their nearest tank;
tow = strength of their armed buildings that reach one of our tanks;  lost = strength of tanks gone in the minute, by type;  shur = Shurikens within 1500 of the fight (ours / theirs)"""
import sys,os,math,collections; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q
U,B=R.load(sys.argv[1]); s=int(sys.argv[2]); F=sorted(U); rg=lambda n:(K.ST.get(n,{}).get('range') or 300)
near=lambda t:min(F,key=lambda q:abs(q-t*30)); P=lambda L:np.array([(v[1],v[2]) for v in L],float).reshape(-1,2)
def D(a,b): return np.hypot(a[:,None,0]-b[None,:,0],a[:,None,1]-b[None,:,1]) if len(b) else np.full((len(a),1),9e9)
for m in range(int(sys.argv[3]),int(sys.argv[4]),60):
    r=[]; lost=[collections.Counter(),collections.Counter()]
    for t in range(m,m+60,5):
        f=near(t); T=[[v for v in U[f][k].values() if Q.tank(v[0])] for k in(s,1-s)]
        if not T[0] or not T[1]: continue
        bl=[[q for q in B.values() if q[2]==k and q[0]<=f<q[1]] for k in(s,1-s)]; o=[]
        for a in(0,1):
            A=P(T[a]); w=np.array([K.ms(v[0]) for v in T[a]]); g=np.array([rg(v[0])+60 for v in T[a]]); d=D(A,P(T[1-a])).min(1); b=D(A,np.array([(q[4],q[5]) for q in bl[1-a]],float).reshape(-1,2)).min(1)
            o+=[w.sum(),w[d<=g].sum(),w[(d>g)&(b<=g)].sum()]
            if a==0: far=np.median(np.repeat(d,np.maximum(1,(w/100).astype(int))))
        A=P(T[0]); tw=sum(K.ms(q[3]) for q in bl[1] if K.ST.get(q[3],{}).get('dps_g',0)>0 and not K.ST[q[3]].get('speed') and np.hypot(A[:,0]-q[4],A[:,1]-q[5]).min()<=rg(q[3]))
        c=np.median(P(T[1]),0); sh=[sum(1 for v in U[f][k].values() if v[0]=='corbw') for k in(s,1-s)]
        r.append(o+[far,tw]+sh)
    for x,y in zip([f for f in F if m*30<=f<=(m+60)*30],[f for f in F if m*30<f<=(m+60)*30]):
        for i,k in enumerate((s,1-s)):
            for u,v in U[x][k].items():
                if u not in U[y][k] and Q.tank(v[0]): lost[i][v[0]]+=K.ms(v[0])
    if not r: continue
    a=np.mean(r,0); q=lambda c:'%5.1fk (%s)'%(sum(c.values())/1000,' '.join('%s %.0f%%'%(n,100*v/sum(c.values())) for n,v in c.most_common(3)))
    print('%2d:%02d ours %5.1fk, shoots at tanks %2.0f%% + at buildings %2.0f%% | theirs %5.1fk, %2.0f%% + %2.0f%% | shooting at tanks %.1f v %.1f, towers %.1f | far %4.0f | Shurikens %2.0f v %2.0f | lost ours %s, theirs %s'%(m//60,m%60,a[0]/1e3,100*a[1]/a[0],100*a[2]/a[0],a[3]/1e3,100*a[4]/a[3],100*a[5]/a[3],a[1]/1e3,a[4]/1e3,a[7]/1e3,a[6],a[8],a[9],q(lost[0]),q(lost[1])))
