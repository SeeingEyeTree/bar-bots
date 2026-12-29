"""The user's move / fight orders for 2+ tanks against ours / theirs there now and with 20 s of arrivals: in or away."""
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
    H=[]
    for l in open(ARGS[2],errors='replace'):
        if '[HCL] cmd' not in l: continue
        d=dict(re.findall(r'(\w+)=(\S+)',l))
        try: comp={a.split(':')[0]:int(a.split(':')[1]) for a in d['comp'].split(',')}
        except Exception: continue
        g=sum(v for k,v in comp.items() if k not in NO and k!='corfav')
        if g<2 or d['cmd'] not in('move','fight','attack'): continue
        H.append((int(d['f']),float(d['cx']),float(d['cz']),float(d['tx']),float(d['tz']),g))
    D=[h for i,h in enumerate(H) if not any(0<q[0]-h[0]<=120 and math.hypot(q[1]-h[1],q[2]-h[2])<600 for q in H[i+1:i+15])]
    e=1-side; rows=[]
    hb=[b for b in BL if b[0]<600]; ex,ez=[np.mean([b[k] for b in hb if b[2]==e]) for k in(4,5)]
    for f,cx,cz,tx,tz,g in D:
        if f<5400 or f>cut: continue
        f0=min(F,key=lambda q:abs(q-f)); a,b=A[f0,side],A[f0,e]
        if not len(a) or not len(b): continue
        da=np.hypot(a[:,0]-cx,a[:,1]-cz); db=np.hypot(b[:,0]-cx,b[:,1]-cz)
        bs=[q for q in BL if q[2]==e and q[0]<=f<q[1]]; stc=sum(ms(q[3]) for q in bs if not soft_(q) and math.hypot(q[4]-cx,q[5]-cz)<700)
        ar=lambda X,d,s:X[np.maximum(0,d-600)*1.15/X[:,3]<=s,2].sum()
        w=np.argsort(db)[:5]; mx,mz=b[w,0].mean(),b[w,1].mean(); dt=np.hypot(b[:,0]-tx,b[:,1]-tz)
        rows.append([f,db.min(),g,ar(a,da,0),ar(b,db,0)+stc,ar(a,da,20),ar(b,db,20)+stc,math.hypot(mx-cx,mz-cz)-math.hypot(mx-tx,mz-tz),math.hypot(ex-cx,ez-cz)-math.hypot(ex-tx,ez-tz),sum(q[6] for q in bs if soft_(q) and math.hypot(q[4]-tx,q[5]-tz)<450),b[dt<700,2].sum()])
    print(json.dumps([name,[[float(v) for v in r] for r in rows]]))
else:
    DATA=GM.each(__file__,[n for n in GM.GAMES if GM.GAMES[n][1]])
    import sys,json,numpy as np
    G=DATA; print('decisions',{n:len(r) for n,r in G}); R=np.array([r for n,g in G for r in g]); f,near,g,o0,e0,o20,e20,fwd,base,soft,tdef=R.T
    r0=(o0+100)/(e0+100); r2=(o20+100)/(e20+100); c=near<1100; print(len(R),'of them with an enemy tank within 1100:',c.sum())
    for n,m in(('in',c&(fwd>80)),('away',c&(fwd<-80)),('side',c&(abs(fwd)<=80))): print('%-5s %3d  ratio now %.2f, with 20 s arrivals %.2f (quartiles %.2f-%.2f)  soft at target %d%%  nearest %d'%(n,m.sum(),np.median(r0[m]),np.median(r2[m]),*np.quantile(r2[m],[.25,.75]),100*(soft[m]>0).mean(),np.median(near[m])))
    b=[0,.5,.8,1.2,1.8,3,1e9]; mv=c&(abs(fwd)>80)
    for nm,r in(('now',r0),('+20s',r2)): print('goes in, by ratio',nm,'  '.join('%.1f-%s: %d%% of %d'%(lo,'' if hi>99 else hi,100*(fwd[k]>80).mean() if k.any() else 0,k.sum()) for lo,hi in zip(b,b[1:]) for k in [mv&(r>=lo)&(r<hi)]))
    for nm,k in(('ahead now, behind in 20 s',mv&(r0>1.2)&(r2<.8)),('behind now, ahead in 20 s',mv&(r0<.8)&(r2>1.2))): print(nm,'goes in %d of %d'%((fwd[k]>80).sum(),k.sum()))
    k=~c; print('no enemy near: %d; toward their base %d%%, away %d%%; soft at target %d%%; no tank of theirs at target %d%%'%(k.sum(),100*(base[k]>150).mean(),100*(base[k]<-150).mean(),100*(soft[k]>0).mean(),100*(tdef[k]==0).mean()))
