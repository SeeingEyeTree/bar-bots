"""Who loses less in a round of ground fighting (deaths with an enemy tank within 1000, before one ground army is a third of the other): ground there, arrivals in 20 s, Shurikens beyond their AA, fighters.
Also: eco killed in the next minute by army and fighter lead, and how much of their eco our Shurikens are enough for.  AUC: each game predicted from the others."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
if '--game' in sys.argv:
    ARGS=sys.argv[sys.argv.index('--game')+1:]
    import sys,math,json,collections as C
    import raids as R, numpy as np
    ST=R.ST; NO=R.NO; AA={'cormist':1,'corcrash':1,'corban':1,'corsent':5,'corrl':1,'corflak':5,'cormadsam':2,'corerad':5}; FIG={'corveng','corvamp'}
    def ms(n):
        s=ST.get(n,{})
        if s.get('static'):
            if s.get('dps_g',0)<=0 or n in('cormex','corwin','cornanotc'): return 100 if n=='cornanotc' else 0
            return 1.1*math.sqrt(s['dps_g']*max(1,s['hp']))*(max(230,s['range_g'])/230)**.7
        return s.get('meq') or 0
    sp=lambda n:max(20,ST.get(n,{}).get('speed') or 60)
    U,B=R.load(ARGS[0]); name=ARGS[1]; F=sorted(U); BL=sorted(B.values(),key=lambda b:b[0])
    G={(f,t):np.array([(v[1],v[2],ms(v[0]),sp(v[0]),R.cost(v[0]),u,AA.get(v[0],0)) for u,v in U[f][t].items() if v[0] not in NO and v[0]!='corfav'],float).reshape(-1,7) for f in F for t in(0,1)}
    pts=lambda f,t,S_:np.array([(v[1],v[2]) for v in U[f][t].values() if v[0] in S_],float).reshape(-1,2)
    FAA=lambda f,t:np.array([(q[4],q[5],AA[q[3]]) for q in BL if q[2]==t and q[0]<=f<q[1] and q[3] in AA],float).reshape(-1,3)
    dist=lambda P,x,z:np.hypot(P[:,0]-x,P[:,1]-z)
    cut=F[-1]
    for f in F:
        a,b=G[f,0][:,2].sum(),G[f,1][:,2].sum()
        if f>9000 and (b*3<a or a*3<b): cut=f; break
    out={'name':name,'fights':[],'min':[],'aa':[]}
    K=[]
    for f,g in zip(F,F[1:]):
        if f>=cut: break
        for t in(0,1):
            now=U[g][t]; e=G[f,1-t]
            K+=[(f,t,r[0],r[1],r[4]) for r in G[f,t] if int(r[5]) not in now and len(e) and dist(e,r[0],r[1]).min()<1000]
    Gr=[]; op=[]
    for k in K:
        op=[g for g in op if k[0]-g[0][0]<=600 and k[0]-g[-1][0]<=240]; b=None
        for g in op:
            w=sum(q[4] for q in g); d=math.hypot(sum(q[2]*q[4] for q in g)/w-k[2],sum(q[3]*q[4] for q in g)/w-k[3])
            if d<900 and(b is None or d<b[0]): b=(d,g)
        if b: b[1].append(k)
        else: g=[k]; op.append(g); Gr.append(g)
    for g in Gr:
        w=sum(q[4] for q in g); f=g[0][0]; f1=g[-1][0]
        if w<250 or f<5400: continue
        x=sum(q[2]*q[4] for q in g)/w; z=sum(q[3]*q[4] for q in g)/w; p=max(F[0],f-90); row=[f]
        for t in(0,1):
            a=G[p,t]; d=dist(a,x,z) if len(a) else np.zeros(0); fa=FAA(f,t)
            v0=a[d<1200,2].sum() if len(a) else 0; v20=a[np.maximum(0,d-900)*1.2/a[:,3]<=20,2].sum() if len(a) else 0
            row+=[v0,v20,(dist(pts(p,t,{'corbw'}),x,z)<1500).sum(),(dist(pts(p,t,FIG),x,z)<2000).sum(),(a[d<1000,6].sum() if len(a) else 0)+(fa[dist(fa,x,z)<900,2].sum() if len(fa) else 0),sum(q[4] for q in g if q[1]==t),len(pts(p,t,{'corbw'}))]
        out['fights'].append([float(v) for v in row+[x,z]])
    for m in range(6,18):
        fs=[f for f in F if m*1800<=f<(m+1)*1800]; nx=[f for f in F if (m+1)*1800<=f<(m+2)*1800]
        if len(nx)<18: break
        M=lambda t:[np.mean([len(pts(f,t,FIG)) for f in fs[-6:]]),np.mean([len(pts(f,t,{'corbw','corape'})) for f in fs[-6:]]),np.mean([G[f,t][:,4].sum() for f in fs[-6:]])]
        eco=lambda t:sum(q[6] for q in BL if q[2]==t and q[0]<=nx[0]<q[1])
        out['min'].append([m]+[float(v) for v in M(0)+M(1)]+[float(sum(q[6] for q in BL if q[2]==t and nx[0]<=q[1]<=nx[-1])/max(1,eco(t))) for t in(0,1)])
    for f in F:
        if f%900 or not 14400<=f<=min(cut,23400): continue
        for s in(0,1):
            e=1-s; ns=len(pts(f,s,{'corbw'})); b=G[f,e]; aa=np.vstack([FAA(f,e),b[b[:,6]>0][:,[0,1,6]]]); soft=[(q[4],q[5],q[6]) for q in BL if q[2]==e and q[0]<=f<q[1] and ST.get(q[3],{}).get('dps_g',0)<=0]
            if not soft or not len(b): continue
            w=np.array([q[2] for q in soft]); n=np.array([aa[dist(aa,x,z)<900,2].sum() if len(aa) else 0 for x,z,_ in soft])
            tk=[aa[dist(aa,x,z)<900,2].sum() if len(aa) else 0 for x,z in b[:,:2]]
            out['aa'].append([f,s,ns,float(aa[:,2].sum()) if len(aa) else 0,float(w[n==0].sum()/w.sum()),float(w[n*2.5+4<=ns].sum()/w.sum()),float(n.max()),float(np.mean(np.array(tk)==0))])
    print(json.dumps(out))
else:
    DATA=GM.each(__file__,None)
    import sys,json,numpy as np
    D=DATA; L=lambda a:np.log(np.asarray(a,float))
    X=np.array([[i]+r for i,d in enumerate(D) for r in d['fights']],float); print('rounds with an enemy tank near, before the game is decided:',len(X),'in',len(set(X[:,0])),'games')
    v0,v20,sh,fg,aa,lo,ns=[(X[:,2+k],X[:,9+k]) for k in range(7)]; y=(lo[0]<lo[1]).astype(float)
    eff=[np.maximum(0,sh[0]-2*aa[1]),np.maximum(0,sh[1]-2*aa[0])]
    def fit(Z,y):
        w=np.zeros(Z.shape[1]); I=np.eye(len(w)); I[0,0]=1e-6
        for _ in range(40): p=1/(1+np.exp(-Z@w)); w+=np.linalg.solve(Z.T@(Z*(p*(1-p))[:,None])+I,Z.T@(y-p)-I@w)
        return w
    def auc(p,y): a,b=p[y==1],p[y==0]; return np.mean((a[:,None]>b)+.5*(a[:,None]==b))
    def cv(fs):
        Z=np.column_stack([np.ones(len(X))]+fs); P=np.zeros(len(y))
        for g in set(X[:,0]): t=X[:,0]!=g; m,s=Z[t].mean(0),Z[t].std(0)+1e-9; m[0],s[0]=0,1; P[~t]=1/(1+np.exp(-((Z[~t]-m)/s)@fit((Z[t]-m)/s,y[t])))
        return auc(P,y)
    r=lambda a,k=15:L((a[0]+k)/(a[1]+k)); q=lambda a:np.log1p(a[0])-np.log1p(a[1])
    print('AUC: there now %.2f | + arrivals 20 s %.2f | + Shurikens near %.2f | + Shurikens beyond their AA %.2f | + fighters near %.2f | + all %.2f'%(cv([r(v0)]),cv([r(v0),r(v20)]),cv([r(v0),r(v20),q(sh)]),cv([r(v0),r(v20),q(eff)]),cv([r(v0),r(v20),q(fg)]),cv([r(v0),r(v20),q(eff),q(fg)])))
    R_=(v20[0]+15)/(v20[1]+15); E=eff[0]-eff[1]; Y=np.vstack([np.column_stack([R_,E,lo[0],lo[1]]),np.column_stack([1/R_,-E,lo[1],lo[0]])])
    for a,b in((0,.35),(.35,.7),(.7,1.43),(1.43,1e9)): print('  ground with 20 s %.2f-%s:'%(a,'' if b>9 else b),' | '.join('%s %3d%% of %3d, killed/lost %.1f'%(n,100*(z[:,2]<z[:,3]).mean() if len(z) else 0,len(z),z[:,3].sum()/max(1,z[:,2].sum())) for n,z in [(n,Y[(Y[:,0]>=a)&(Y[:,0]<b)&c]) for n,c in(('4+ more Shurikens',Y[:,1]>=4),('neither',abs(Y[:,1])<4),('4+ fewer',Y[:,1]<=-4))]))
    print('--- closing out: share of their eco killed in the NEXT minute, 6:00 on, every side of every game')
    M=[]
    for i,d in enumerate(D):
        for m,f0,a0,g0,f1,a1,g1,e0,e1 in d['min']: M+= [(i,(f0+2)/(f1+2),(g0+500)/(g1+500),e1,(a0+2)/(a1+2),m),(i,(f1+2)/(f0+2),(g1+500)/(g0+500),e0,(a1+2)/(a0+2),m)]
    M=np.array(M); 
    for gl,gh in((.8,1.5),(1.5,3),(3,1e9)): print('  ground army %.1f-%s x theirs:'%(gl,'' if gh>9 else gh),' | '.join('fighters %s: %4.1f%% of their eco a minute (n %d, %d games)'%(n,100*z[:,3].mean() if len(z) else 0,len(z),len(set(z[:,0]))) for n,z in [(n,M[(M[:,2]>=gl)&(M[:,2]<gh)&(M[:,1]>=a)&(M[:,1]<b)]) for n,a,b in(('under 1 x',0,1),('1-2.5 x',1,2.5),('2.5 x +',2.5,1e9))]))
    A=np.array([[i]+r for i,d in enumerate(D) for r in d['aa']],float); print('--- their AA, 8:00 on, before decided: looks',len(A),'| T1-AA units they have %.0f (median) | their eco with no AA in 900: %.0f%% | tanks with none: %.0f%% | most AA at one place %.0f | eco our Shurikens are enough for: %.0f%%'%(np.median(A[:,4]),100*A[:,5].mean(),100*A[:,8].mean(),np.median(A[:,7]),100*A[:,6].mean()))
    for a,b in((0,10),(10,20),(20,99)):
        z=A[(A[:,3]>=a)&(A[:,3]<b)]; print('   with %d-%d Shurikens: enough for %.0f%% of their eco (n %d)'%(a,b,100*z[:,6].mean(),len(z)))
