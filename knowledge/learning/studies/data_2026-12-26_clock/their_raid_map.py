"""THEIR raid map (ground_math Raid + Places with the sides swapped): some seconds before a raid of theirs reaches us, does it say where the raid comes in?  (user 2026-12-26: "are we using that on the enemy units to cut off their raid paths?")
python .../their_raid_map.py name=infolog ...     every raid on side 0, 6:00-11:50, asked LEAD s before it is 700 from a building, if it was still outside the 1300 ring.  Everything known (no fog).
'in' = where it crossed the 1300 ring; a guess is right within 900 of it.  Against: straight at our nearest building, and its heading bent to our base (what ground_maps Threats does today)."""
import sys,os,math; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q, worth as W
from front_control import core,near,RING
def one(a):
    import lupa.luajit21 as L
    name,p,cfg=a; lua=L.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); T=lambda v:lua.table_from([lua.table_from(list(q)) for q in v]); nop=lua.eval('function() end'); G=GM.Grid(12288,12288)
    cfg=dict(cfg); vs=cfg.pop('vs','all'); edge=cfg.pop('edge',None)      # vs = what of ours stands in their way: all | front (tanks over 1300 out) | none
    if edge is not None: GM.W.EDGE=edge
    for k,v in cfg.items(): GM.R[k]=v
    U,B=R.load(p); F=sorted(U); out=[]; fr=lambda f:min(F,key=lambda q:abs(q-f))
    for r in R.run(p,1,6,11.83):
        if r['m']<240: continue
        way=lambda f:[U[f][1][u] for u in r['u'] if u in U[f][1] and Q.tank(U[f][1][u][0])]
        for lead in(20,30,40):
            f=fr(r['f0']-lead*30); c=core(B,f); us={u:U[f][1][u] for u in r['u'] if u in U[f][1] and Q.tank(U[f][1][u][0])}
            if not us: continue
            g=max(R.groups(us),key=len); x,z=Q.med([us[u] for u in g])
            if near(c,x,z)<=RING+100: continue
            cross=None
            for h in [h for h in F if f<h<=r['f0']+900]:
                q=[U[h][1][u] for u in g if u in U[h][1]]
                if q:
                    m=Q.med(q)
                    if near(c,*m)<=RING: cross=m; break
            if not cross: continue
            en=U[f][1]; st=[(v[1],v[2],K.ms(v[0]),R.cost(v[0]),Q.sp(v[0])) for u,v in en.items() if u in g]; rest=[(v[1],v[2],K.ms(v[0])) for u,v in en.items() if u not in g and Q.tank(v[0])]
            bl=[q for q in B.values() if q[2]==0 and q[0]<=f<q[1]]; labs=[(q[4],q[5]) for q in bl if q[3] in R.LAB]; nl=lambda x_,z_,d:any(math.hypot(x_-a_,z_-b_)<d for a_,b_ in labs)
            pic=lua.table_from(dict(mv=T([(v[1],v[2],K.ms(v[0]),R.cost(v[0]),Q.sp(v[0])) for v in U[f][0].values() if Q.tank(v[0]) and (vs=='all' or vs=='front' and near(c,v[1],v[2])>RING)]),tw=T([(q[4],q[5],K.ms(q[3]),q[6],K.ST.get(q[3],{}).get('range') or 400) for q in bl if K.ms(q[3])>0 and vs=='all']),nano=T([(q[4],q[5]) for q in bl if vs=='all' and q[3]=='cornanotc' and nl(q[4],q[5],600)]),inc=2.4*sum(q[3]=='cormex' for q in bl)+9.6*sum(q[3]=='cormoho' for q in bl)))
            gs=lua.table_from([lua.table_from(dict(units=T(st),rest=T(rest)))]); _,res=GM.Raid(G,pic,gs,nop); m=sum(s[3] for s in st)
            b=T([(q[4],q[5],W.VW.get(q[3],100),nl(q[4],q[5],700)) for q in bl if W.isecon(q[3])]); GM.Edges(b,nop); P=list(GM.Places(G,res[1],m,b,T([]),nop).values())
            def ring(pts):
                for i in range(len(pts)-1):
                    for k in range(8):
                        a_=pts[i][0]+(pts[i+1][0]-pts[i][0])*k/8,pts[i][1]+(pts[i+1][1]-pts[i][1])*k/8
                        if near(c,*a_)<=RING: return a_
                return pts[-1]
            miss=[math.dist(cross,ring([(x,z)]+[(q.x,q.z) for q in GM.Way(G,res[1],pl.cell).values()][1:]+[(pl.x,pl.z)])) for pl in P[:5]]
            e=c[np.argmin(np.hypot(c[:,0]-x,c[:,1]-z))]; hx,hz=c.mean(0); q0=[U[fr(f-150)][1][u] for u in g if u in U[fr(f-150)][1]]; v=(0,0)
            if q0: o=Q.med(q0); v=(x-o[0],z-o[1])
            l=math.hypot(*v); X,Z,s=x,z,0; u0=(v[0]/l,v[1]/l) if l>60 else ((hx-x)/math.hypot(hx-x,hz-z),(hz-z)/math.hypot(hx-x,hz-z))
            while near(c,X,Z)>RING and s<6000:
                d=math.hypot(hx-X,hz-Z); k=min(1,.25+s/1500); dx,dz=u0[0]*(1-k)+(hx-X)/d*k,u0[1]*(1-k)+(hz-Z)/d*k; w=max(.1,math.hypot(dx,dz)); X+=dx/w*100; Z+=dz/w*100; s+=100
            out.append((lead,miss,math.dist(cross,ring([(x,z),tuple(e)])),math.dist(cross,(X,Z)),name,r['f0'],math.dist(cross,(x,z)),m))
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    C={'map as watched':{},"the bot's numbers":dict(BUDGET=1.2,PER_M=.77,BOTH_S=16,THERE_K=.6),'only our front':dict(vs='front'),'front, any bld':dict(vs='front',edge=0),'nothing in way':dict(vs='none'),'nothing, any bld':dict(vs='none',edge=0)}; J=[(*a.split('='),c) for c in C.values() for a in sys.argv[1:]]
    with ProcessPoolExecutor(6) as ex: X=list(ex.map(one,J))
    n=len(sys.argv)-1
    for i,k in enumerate(C):
        D=[r for o in X[i*n:(i+1)*n] for r in o]
        for who,sel in(('bot',lambda r:r[4][0]=='g'),('user',lambda r:r[4][0]!='g')):
            for lead in(20,30,40):
                q=[r for r in D if r[0]==lead and sel(r)]; o=[r for r in q if r[1]]; pc=lambda v:'%3.0f%%'%(100*np.mean(v)) if len(v) else '-'
                print('%-17s %-4s %d s before: raids %3d | map gives a place %s | first right %s, one of 3 %s | nearest building %s | heading (today) %s | where shown: first %s, 3 %s, nearest %s, heading %s | median miss first %.0f nearest %.0f heading %.0f, still to go %.0f'%(k,who,lead,len(q),pc([bool(r[1]) for r in q]),pc([bool(r[1]) and r[1][0]<=900 for r in q]),pc([bool(r[1]) and min(r[1][:3])<=900 for r in q]),pc([r[2]<=900 for r in q]),pc([r[3]<=900 for r in q]),
                      pc([r[1][0]<=900 for r in o]),pc([min(r[1][:3])<=900 for r in o]),pc([r[2]<=900 for r in o]),pc([r[3]<=900 for r in o]),np.median([r[1][0] for r in o] or [0]),np.median([r[2] for r in q] or [0]),np.median([r[3] for r in q] or [0]),np.median([r[6] for r in q] or [0])))
