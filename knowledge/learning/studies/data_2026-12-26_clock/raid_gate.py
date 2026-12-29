"""The bot's own Lua (ground_math Space, Raid, Places) on recorded games: every 10 s, may a party leave by the old test (front > 1.2 x theirs within 2500) and by the new one (space), and has the raid map a place for it?
python .../raid_gate.py name=infolog ... [--at name m:ss ...]     everything known (no fog)"""
import sys,os,math; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q, worth as W
CFG=dict(BUDGET=1.2,PER_M=.77,BOTH_S=16,THERE_K=.6); CFG.update(eval(os.environ.get('RG','{}')))
def one(a):
    import lupa.luajit21 as L
    n,p,ats=a; lua=L.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); T=lambda v:lua.table_from([lua.table_from(list(q)) for q in v]); nop=lua.eval('function() end'); G=GM.Grid(12288,12288)
    for k,v in CFG.items(): GM.R[k]=v
    U,B=R.load(p); F=sorted(U); o=[]; near=lambda f:min(F,key=lambda q:abs(q-f))
    for f in ([near(x) for x in ats] or [near(x) for x in range(10800,21301,300)]):
        side=lambda s:([ (v[1],v[2],K.ms(v[0]),R.cost(v[0]),Q.sp(v[0]),v[0] in Q.ASSAULT,u) for u,v in U[f][s].items() if Q.tank(v[0])],[q for q in B.values() if q[2]==s and q[0]<=f<q[1]])
        own,ob=side(0); en,eb=side(1)
        if not own or not en: continue
        def nanos(b): l=[(q[4],q[5]) for q in b if q[3] in R.LAB]; return [(q[4],q[5]) for q in b if q[3]=='cornanotc' and any(math.hypot(q[4]-x,q[5]-z)<600 for x,z in l)]
        lab=[(q[4],q[5]) for q in eb if q[3] in R.LAB]; tw=[(q[4],q[5],K.ms(q[3]),q[6],K.ST.get(q[3],{}).get('range') or 400) for q in eb if K.ms(q[3])>0 and not W.isecon(q[3])]
        pic=lua.table_from(dict(mv=T(en),tw=T(tw),nano=T(nanos(eb)),inc=2.4*sum(q[3]=='cormex' for q in eb)+9.6*sum(q[3]=='cormoho' for q in eb))); eco=GM.Core(T([(q[4],q[5]) for q in ob if W.isecon(q[3])]))
        body=max(R.groups({u[6]:('x',u[0],u[1]) for u in own if u[5]} or {0:('x',0,0)},900),key=len); by={u[6]:u for u in own}; b=[by[u] for u in body if u in by]
        if len(b)<3: o.append((f,0,0,0,None,None,0,0)); continue
        bx,bz=np.median([u[0] for u in b]),np.median([u[1] for u in b]); tot=sum(u[2] for u in b); foe=sum(e[2] for e in en if math.hypot(e[0]-bx,e[1]-bz)<=2500)
        s=GM.Space(pic,T(own),T(nanos(ob)),eco); old=min(tot-1.2*foe,.4*tot); new=min(s.spare,.4*tot) if s else 0; r=[]
        for sp,cap in((old,14),(new,16)):
            if sp<1500: r.append(None); continue
            g=[]; w=0
            for u in sorted(b,key=lambda u:(-u[4],u[6])):
                if len(g)>=cap or w+u[2]>sp: break
                g.append(u); w+=u[2]
            if len(g)<3: r.append(None); continue
            ids={u[6] for u in g}; _,res=GM.Raid(G,pic,lua.table_from([lua.table_from(dict(units=T(g),rest=T([u for u in own if u[6] not in ids])))]),nop)
            bl=T([(q[4],q[5],W.VW.get(q[3],100),any(math.hypot(q[4]-x,q[5]-z)<700 for x,z in lab)) for q in eb if W.isecon(q[3])]); GM.Edges(bl,nop); P=list(GM.Places(G,res[1],sum(u[3] for u in g),bl,T([(v[1],v[2],W.VW.get(v[0],100)) for v in U[f][1].values() if v[0] in R.BLD]),nop).values()); r.append((len(g),w,len(P),(P[0].x,P[0].z,P[0].eta,P[0].open,P[0].got) if P else None))
        o.append((f,tot,foe,old,r[0],r[1],s.spare if s else 0,s.T if s else 0,s.ours if s else 0,s.theirs if s else 0))
    return n,o
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    A=[]; i=1
    while i<len(sys.argv):
        if sys.argv[i]=='--at':
            n=sys.argv[i+1]; i+=2; t=[]
            while i<len(sys.argv) and ':' in sys.argv[i] and '=' not in sys.argv[i]: m,q=sys.argv[i].split(':'); t.append((int(m)*60+int(q))*30); i+=1
            A=[(a[0],a[1],t if a[0]==n else a[2]) for a in A]
        else: n,p=sys.argv[i].split('=')[:2]; A.append((n,p,[])); i+=1
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,A))
    tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
    for (n,o),a in zip(Z,A):
        if a[2]:
            for r in o: print(n,tm(r[0]),'front %.1fk v %.1fk'%(r[1]/1000,r[2]/1000),'| space: %.0fk v %.0fk in %.0f s, spare %.1fk'%(r[8]/1000,r[9]/1000,r[7],r[6]/1000),'| old:',r[4],'| new:',r[5])
        else:
            c=lambda m0,m1,k:'%2.0f%%'%(100*np.mean([bool(k(r)) for r in o if m0*1800<=r[0]<m1*1800] or [0])); print('%-6s'%n,' | '.join('%d-%d: may go old %s new %s, and a place open old %s new %s'%(a_,b_,c(a_,b_,lambda r:r[4]),c(a_,b_,lambda r:r[5]),c(a_,b_,lambda r:r[4] and r[4][3]),c(a_,b_,lambda r:r[5] and r[5][3])) for a_,b_ in((6,8),(8,10),(10,12))))
