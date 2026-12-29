"""Raids (raids.py) of 2+ tanks: seconds until their ground could outgun us there against when it did, and what the raid was worth."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
if '--game' in sys.argv:
    ARGS=sys.argv[sys.argv.index('--game')+1:]
    import sys,math,json
    import raids as R, numpy as np
    ST=R.ST; NO=R.NO
    def ms(n):
        s=ST.get(n,{})
        if s.get('static'):
            if s.get('dps_g',0)<=0 or n in('cormex','corwin','cornanotc'): return 100 if n=='cornanotc' else 0
            return 1.1*math.sqrt(s['dps_g']*max(1,s['hp']))*(max(230,s['range_g'])/230)**.7
        return s.get('meq') or 0
    p,name=ARGS[0],ARGS[1]; U,B=R.load(p); F=sorted(U); ix={f:i for i,f in enumerate(F)}; out=[]
    for s in (0,1):
        e=1-s
        for r in R.run(p,s,3,13):
            f=r['f0']; ids=[u for u in r['u'] if u in U[f][s] and U[f][s][u][0]!='corfav']; S_=sum(ms(U[f][s][u][0]) for u in ids)
            if len(ids)<2: continue
            x,z=r['x0'],r['z0']; E=[v for v in U[f][e].values() if v[0] not in NO and v[0]!='corfav']
            g=sum(ms(b[3]) for b in B.values() if b[2]==e and b[0]<=f<b[1] and math.hypot(b[4]-x,b[5]-z)<650)
            q=sorted((max(0,math.hypot(v[1]-x,v[2]-z)-300)*1.15/max(20,ST.get(v[0],{}).get('speed') or 60),ms(v[0])) for v in E); c=g; TA=0 if g>S_ else 99
            if TA:
                for t,m in q:
                    c+=m
                    if c>S_: TA=t; break
            # when they really were stronger there: follow the group's middle for 90 s
            real=99
            for j in range(0,31):
                i=ix[f]+j
                if i>=len(F): break
                P=[U[F[i]][s][u] for u in ids if u in U[F[i]][s]]
                if not P: real=min(real,j*3); break
                mx,mz=np.median([v[1] for v in P]),np.median([v[2] for v in P]); w=sum(ms(v[0]) for v in U[F[i]][e].values() if v[0] not in NO and v[0]!='corfav' and math.hypot(v[1]-mx,v[2]-mz)<700)+sum(ms(b[3]) for b in B.values() if b[2]==e and b[0]<=F[i]<b[1] and math.hypot(b[4]-mx,b[5]-mz)<500)
                if w>sum(ms(v[0]) for v in P): real=j*3; break
            here=sum(m for t,m in q if t==0)+g
            out.append([f,len(ids),S_,TA,real,r['kv'],r['m'],r['lost']/r['n'],here])
    print(json.dumps([name,out]))
else:
    DATA=GM.each(__file__,None)
    import sys,json,numpy as np
    D=DATA; a=np.array([r for n,L in D for r in L]); print('raids of 2+ tanks, both sides, 12 games:',len(a))
    f,n,S,TA,real,kv,m,lost,here=a.T
    for lo,hi in((0,.1),(.1,8),(8,16),(16,30),(30,98),(98,100)):
        k=(TA>=lo)&(TA<hi); 
        if k.any(): print('could be outgunned after %4.0f-%3.0f s: %3d raids | killed something %3d%%, metal killed per metal sent %.2f | lost %3d%% of units | really outgunned after %3.0f s (median), never in 90 s %3d%%'%(lo,hi,k.sum(),100*(kv[k]>0).mean(),kv[k].sum()/m[k].sum(),100*np.average(lost[k],weights=m[k]),np.median(real[k]),100*(real[k]>=99).mean()))
    def auc(x,y): p,q=x[y],x[~y]; return ((p[:,None]>q).mean()+.5*(p[:,None]==q).mean())
    good=(kv>0.5*m); print('raid pays (kills over half its price):',good.sum(),'of',len(a),'| AUC of seconds-until-outgunned %.2f, of strength v what is near now %.2f, of size alone %.2f'%(auc(TA,good),auc((S+100)/(here+100),good),auc(S,good)))
    k=(TA>0)&(TA<98)&(real<98); print('how late they answer (really - could): median %.0f s, quartiles %.0f to %.0f, n %d'%(np.median((real-TA)[k]),*np.quantile((real-TA)[k],[.25,.75]),k.sum()))
