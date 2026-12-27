"""Won rounds (theirs lost 1.5x ours, 270+ metal of ours left): how close to their buildings the survivors get, and what dies near them in 60 s."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
if '--game' in sys.argv:
    ARGS=sys.argv[sys.argv.index('--game')+1:]
    import sys,math,re,json,collections as C
    import raids as R, numpy as np
    ST=R.ST; NO=R.NO
    def ms(n):
        s=ST.get(n,{})
        if s.get('static'):
            if s.get('dps_g',0)<=0 or n in('cormex','corwin','cornanotc'): return 100 if n=='cornanotc' else 0
            return 1.1*math.sqrt(s['dps_g']*max(1,s['hp']))*(max(230,s['range_g'])/230)**.7
        return s.get('meq') or 0
    def sp(n): return max(20,ST.get(n,{}).get('speed') or 60)
    U,B=R.load(ARGS[0]); side=0; name=ARGS[1]; F=sorted(U); BL=sorted(B.values(),key=lambda b:b[0])
    def arr(f,t): return np.array([(v[1],v[2],ms(v[0]),sp(v[0]),R.cost(v[0]),u) for u,v in U[f][t].items() if v[0] not in NO and v[0]!='corfav'],float).reshape(-1,6)
    A={(f,t):arr(f,t) for f in F for t in(0,1)}
    cut=F[-1]
    for f in F:
        if f>9000:
            a=A[f,side][:,2].sum(); b=A[f,1-side][:,2].sum()
            if b*3<a or a*3<b: cut=f; break
    soft_=lambda q:ST.get(q[3],{}).get('dps_g',0)<=0
    def go(s):
        e=1-s; K=[]
        for f,g in zip(F,F[1:]):
            for t in(0,1):
                now=set(U[g][t]); K+=[(f,t,r[0],r[1],r[4],r[2]) for r in A[f,t] if int(r[5]) not in now]
        G=[]; op=[]
        for k in K:
            op=[g for g in op if k[0]-g[0][0]<=600 and k[0]-g[-1][0]<=240]; b=None
            for g in op:
                w=sum(q[4] for q in g); d=math.hypot(sum(q[2]*q[4] for q in g)/w-k[2],sum(q[3]*q[4] for q in g)/w-k[3])
                if d<900 and(b is None or d<b[0]): b=(d,g)
            if b: b[1].append(k)
            else: g=[k]; op.append(g); G.append(g)
        out=[]
        for g in G:
            en=sum(q[4] for q in g if q[1]==e); my=sum(q[4] for q in g if q[1]==s); f1=g[-1][0]+90
            if en<270 or en<1.5*my or f1>=min(cut+1800,21600) or f1<5400 or f1+1800>F[-1] or (f1,s) not in A: continue
            w=en+my; x=sum(q[2]*q[4] for q in g)/w; z=sum(q[3]*q[4] for q in g)/w; a=A[f1,s]
            if not len(a): continue
            sv=a[np.hypot(a[:,0]-x,a[:,1]-z)<900]
            if sv[:,4].sum()<270: continue
            ids=set(int(u) for u in sv[:,5]); bs=[q for q in BL if q[2]==e and q[0]<=f1<q[1] and soft_(q)]
            if not bs: continue
            B_=np.array([(q[4],q[5]) for q in bs])
            def pos(df):
                n=A.get((f1+df,s)); 
                if n is None: return None
                m=np.array([int(u) in ids for u in n[:,5]],bool); return n[m] if m.any() else None
            def nb(p): return np.median(np.sqrt(((p[:,None,:2]-B_[None])**2).sum(-1)).min(1)) if p is not None else np.nan
            P=[pos(k) for k in range(0,1801,90)]; kill=0; kn=0
            for q in B.values():
                if q[2]==e and f1<q[1]<=f1+1800 and q[1]-q[0]>=R.LIFE:
                    p=P[min(20,(q[1]-f1)//90)]
                    if p is not None and (np.hypot(p[:,0]-q[4],p[:,1]-q[5])<500).any(): kill+=q[6]; kn+=1
            still=np.nan; p1=P[5]
            if p1 is not None:
                p0={int(r[5]):r for r in P[0]}; still=np.mean([math.hypot(r[0]-p0[int(r[5])][0],r[1]-p0[int(r[5])][1])<200 for r in p1])
            b=A[f1,e]; ea=b[np.maximum(0,np.hypot(b[:,0]-x,b[:,1]-z)-600)*1.15/b[:,3]<=20,2].sum() if len(b) else 0; o20=a[np.maximum(0,np.hypot(a[:,0]-x,a[:,1]-z)-600)*1.15/a[:,3]<=20,2].sum()
            out.append((f1,en,my,sv[:,4].sum(),nb(P[0]),nb(P[5]),nb(P[10]),nb(P[20]),0 if P[20] is None else len(P[20])/len(ids),kn,kill,still,(o20+100)/(ea+100)))
        return out
    for w,s in(('ours',side),('theirs',1-side)): print(json.dumps([name,w,[[float(v) for v in r] for r in go(s)]]))
else:
    DATA=GM.each(__file__,[n for n in GM.GAMES if n not in('u_BLZ1','u_BLZ2','u_BLZ3')])
    import sys,json,numpy as np
    D=DATA
    def show(n,L):
        a=np.array(L,float).reshape(-1,13)
        if not len(a): print('%-20s none'%n); return
        m=lambda i:np.nanmedian(a[:,i]); print('%-20s won %3d | left %5d | to nearest building %4d, 15 s %4d, 30 s %4d, 60 s %4d | alive %3d%% | killed something %3d%%, mean %4.1f bld %4d m | standing 15 s %2d%% | ratio 20 s %.1f'%(n,len(a),m(3),m(4),m(5),m(6),m(7),100*np.nanmean(a[:,8]),100*np.mean(a[:,9]>0),a[:,9].mean(),a[:,10].mean(),100*np.nanmean(a[:,11]),m(12)))
    for n,w,L in sorted(D): show(n+' '+w,L)
    for lo,hi in((5400,10800),(10800,16200),(16200,21600)):
        print('--',lo//1800,'-',hi//1800,'min'); [show(k+lab,[r for n,w,L in D if n.startswith(k[0]+'_') and w=='ours' for r in L if lo<=r[0]<hi and r[12]>q]) for lab,q in(('',0),(' ratio>1.5',1.5)) for k in('user','v5')]
