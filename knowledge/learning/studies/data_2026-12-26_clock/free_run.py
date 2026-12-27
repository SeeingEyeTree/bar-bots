"""Can they CATCH a group that keeps moving?  (user 2026-12-26, mirror 11:22: "if you get to a spot can you just keep running and do some damage on the way")
A run = 30 s at the group's own speed: 15 s one way, then 15 s with a turn of up to 90 degrees (16 headings x 5 turns).  An enemy unit is met if it can get within 250 of us at some moment of the run (its own speed);
one behind us that is not faster never does.  Guns count when the run passes in their reach.  A run is free while what we meet is worth less than half of ours.
Raids of raids.py, both sides, 5:30-13:00, 2+ tanks, full view, at the moment they arrive.  Against the clock's question: seconds until they can outgun us if we stay at that spot."""
import sys,json,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
import numpy as np
def runs(x,z,v,w,E,G,S,T=30,turns=(-90,-45,0,45,90)):
    """E: x,z,speed,strength of their units; G: x,z,range,strength of guns; S: x,z,metal of soft buildings -> per run (met strength, eco within 450 of the way)"""
    t=np.arange(1,T+1.); out=[]
    for a in range(16):
        for b in turns:
            h1=a*math.pi/8; h2=h1+math.radians(b); s1=np.minimum(t,T/2)*v; s2=np.maximum(0,t-T/2)*v; X=x+s1*math.cos(h1)+s2*math.cos(h2); Z=z+s1*math.sin(h1)+s2*math.sin(h2)
            if X.min()<100 or Z.min()<100 or X.max()>12188 or Z.max()>12188: continue
            m=0
            if len(E): d=np.hypot(E[:,0,None]-X,E[:,1,None]-Z)-E[:,2,None]*t/1.15; m+=E[(d<=250).any(1),3].sum()
            if len(G): m+=G[(np.hypot(G[:,0,None]-X,G[:,1,None]-Z)<=G[:,2,None]).any(1),3].sum()
            e=S[(np.hypot(S[:,0,None]-X,S[:,1,None]-Z)<=450).any(1),2].sum() if len(S) else 0
            out.append((m,e))
    return np.array(out,float).reshape(-1,2)
if '--game' in sys.argv:
    import raids as R, clock_run as K
    p,name=sys.argv[sys.argv.index('--game')+1:][:2]; U,B=R.load(p); sp=lambda n:max(20,K.ST.get(n,{}).get('speed') or 60); T=lambda n:n not in R.NO and n!='corfav'; res=[]
    for s in(0,1):
        for r in R.run(p,s,5.5,13):
            f=r['f0']; us=[U[f][s][u] for u in r['u'] if u in U[f][s] and T(U[f][s][u][0])]
            if len(us)<2: continue
            x,z=np.median([v[1] for v in us]),np.median([v[2] for v in us]); v=min(sp(q[0]) for q in us); w=sum(K.ms(q[0]) for q in us)
            E=np.array([(q[1],q[2],sp(q[0]),K.ms(q[0])) for q in U[f][1-s].values() if T(q[0])],float).reshape(-1,4); bs=[b for b in B.values() if b[2]!=s and b[0]<=f<b[1]]
            G=np.array([(b[4],b[5],K.ST.get(b[3],{}).get('range_g',0)+50,K.ms(b[3])) for b in bs if K.ms(b[3])>0],float).reshape(-1,4); S=np.array([(b[4],b[5],b[6]) for b in bs if K.ms(b[3])==0],float).reshape(-1,3)
            q=runs(x,z,v,w,E,G,S); free=q[:,0]<.5*w
            t=sorted((max(0,math.hypot(e[0]-x,e[1]-z)-300)*1.15/e[2],e[3]) for e in E); c=sum(g[3] for g in G if math.hypot(g[0]-x,g[1]-z)<650); shut=0 if c>w else 60
            if shut:
                for a,m in t:
                    c+=m
                    if c>w: shut=min(60,a); break
            F=sorted(U) if not res else F; i=F.index(f); ids=[u for u in r['u'] if u in U[f][s] and T(U[f][s][u][0])]; pos=[]; k30=0
            for a_,b_ in zip(F[i:i+11],F[i+1:i+12]):                 # the next 30 s: way made by the middle of those still alive, standing eco killed near them, share of units lost
                P=[U[a_][s][u] for u in ids if u in U[a_][s]]; Q=[(U[a_][s][u],U[b_][s][u]) for u in ids if u in U[a_][s] and u in U[b_][s]]
                if Q: pos.append(np.median([math.hypot(q[1][1]-q[0][1],q[1][2]-q[0][2]) for q in Q])/3)
                k30+=sum(b[6] for b in B.values() if b[2]!=s and a_<b[1]<=b_ and b[1]-b[0]>=R.LIFE and any(math.hypot(b[4]-q[1],b[5]-q[2])<=600 for q in P))
            j=F[min(len(F)-1,i+10)]; l30=1-sum(u in U[j][s] for u in ids)/len(ids)
            res.append([f,len(us),r['m'],w,shut,float(free.mean()) if len(q) else 0,float(q[free,1].max()) if free.any() else 0,float(q[:,0].min()/w) if len(q) else 9,r['kv'],r['lost']/r['n'],(r['f1']-f)/30,v,float(np.mean(pos))/v if pos else 0,l30,k30,1 if name[0]=='u' and s==0 else 0])
    print(json.dumps([name,res]))
elif __name__=='__main__':
    a=np.array([r for n,L in GM.each(__file__) for r in L],float); f,n,m,w,shut,free,eco,least,kv,lost,dur,v,mov,l30,k30,usr=a.T; auc=lambda x,y:float(np.mean((x[y][:,None]>x[~y])+.5*(x[y][:,None]==x[~y])))
    print('raids of 2+ tanks: %d'%len(a))
    for nm,y in(('keeps half its units',lost<=.5),('killed something standing',kv>0),('killed a third of its price',kv>=.33*m)):
        print('  AUC for "%s" (%d): stay at the spot (seconds) %.2f | share of runs that are free %.2f | least it must meet %.2f | eco on the best free run / its price %.2f'%(nm,y.sum(),auc(shut,y),auc(free,y),auc(-least,y),auc(eco/m,y)))
    for lo,hi in((0,.001),(.001,.25),(.25,.6),(.6,1.01)):
        k=(free>=lo)&(free<hi); print('  free runs %3d-%3d%%: n %3d | lost %3d%% | killed something %3d%%, %.2f metal per metal sent'%(100*lo,100*min(1,hi),k.sum(),100*lost[k].mean(),100*(kv[k]>0).mean(),kv[k].sum()/m[k].sum()) if k.any() else '')
    for nm,k in(('spot says under 15 s, half of the runs free',(shut<15)&(free>=.5)),('spot says under 15 s, few free',(shut<15)&(free<.5)),('spot says 15 s+, half free',(shut>=15)&(free>=.5)),('spot says 15 s+, few free',(shut>=15)&(free<.5))):
        if k.any(): print('  %-46s n %3d | lost %3d%% | killed something %3d%%, %.2f per metal'%(nm,k.sum(),100*lost[k].mean(),100*(kv[k]>0).mean(),kv[k].sum()/m[k].sum()))
    print('THE NEXT 30 s, by how much the units moved (share of their top speed)')
    for nm,q in(('half of the runs free',free>=.5),('fewer free',free<.5)):
        for mn,k in(('kept moving (60%+)',mov>=.6),('in between',(mov>=.3)&(mov<.6)),('mostly stood (under 30%)',mov<.3)):
            k=k&q
            if k.any(): print('  %-22s %-26s n %3d | lost in 30 s %3d%% | standing eco killed in 30 s, per 1,000 metal sent %4d'%(nm,mn,k.sum(),100*l30[k].mean(),1000*k30[k].sum()/m[k].sum()))
    k=usr==1; print('  the user side: moved at %.0f%% of top speed (median, n %d); all others %.0f%%'%(100*np.median(mov[k]),k.sum(),100*np.median(mov[~k])))
    k=(mov>=.6); print('  those that kept moving: AUC for "lost under a fifth in 30 s": free runs %.2f, seconds at the spot %.2f, n %d (%d)'%(auc(free[k],l30[k]<.2),auc(shut[k],l30[k]<.2),k.sum(),(l30[k]<.2).sum()))
