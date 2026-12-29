"""bar_framework/ground_math.lua Places (the bot's own code) on the raids of paths.py's trips: is the place the raid went to among its places, and where in the ranking?  python .../places_test.py <trips.json> ... [--at name frame]"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, lupa.luajit21 as L, worth as W, paths as Q, clock_run as K, raids as R
lua=L.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); T=lambda v:lua.table_from([T(q) if isinstance(q,(list,tuple)) else q for q in v]); nop=lua.eval('function() end')
G=GM.Grid(12288,12288); any_lab=lambda x,z,lab:any(math.hypot(x-a,z-b)<700 for a,b in lab)
def ask(r,edge=.6,any=False):
    p=r['pic']; GM.W.EDGE=edge; mv=[(a[0],a[1],a[2],1.,a[3]) for a in p['mv']]; tw=[(a[0],a[1],a[2],1.,a[3]) for a in p['tw']]
    pic=lua.table_from(dict(mv=T(mv),tw=T(tw),nano=T(p['nano']),inc=p['inc'])); n=max(1,r['n']); u=T([(r['x'],r['z'],r['w']/n,r['m']/n,r['speed'])]*n)
    g=T([]); g[1]=lua.table_from(dict(units=u,rest=T(p['rest']))); _,res=GM.Raid(G,pic,g,nop)
    lab=p['lab']; b=T([(x,z,W.VW.get(k,100),any_lab(x,z,lab)) for x,z,k in p['bld'] if W.isecon(k)]); GM.Edges(b,nop); c=GM.Places(G,res[1],r['m'],b,T([(x,z,W.VW.get(k,100)) for x,z,k in p['con']]),nop,any)
    return [dict(x=q.x,z=q.z,n=q.n,v=q.v,got=q.got,eta=q.eta,open=q.open,s=q.s) for q in c.values()],[(q.x,q.z) for q in GM.Way(G,res[1],c[1].cell).values()] if len(c) else []
if __name__=='__main__':
    A=[a for a in sys.argv[1:] if a.endswith('.json')]; rows=[r for p in A for r in json.load(open(p)) if len(r['pic']['bld'])>=5]
    for nm,ed,an in(('edges .5',.5,False),('edges .6',.6,False),('edges .75',.75,False),('anything',0,True)):
        for who in(('u0',),('u1','v0','v1','n0','n1')):
            n=hit=0; rk=[]; near=[]; some=0
            for r in rows:
                if r['name'][0]+str(r['side']) not in who: continue
                w=[(x,z) for h,x,z,q in r['way'] if r['f0']<=h<=r['f0']+600]
                if not w: continue
                x,z=np.median(np.array(w),0); c,_=ask(r,ed,an); n+=1; some+=len(c)>0
                i=[k for k,q in enumerate(c) if math.hypot(q['x']-x,q['z']-z)<=900]
                if i: hit+=1; rk.append(i[0]+1); e=sorted(q['eta'] for q in c); near.append(e.index(min(c[k]['eta'] for k in i))+1)
            print('%-10s %-9s raids %3d, some place open %3d, went to one of ours %3d: first choice %d, top 3 %d (by soonest: %d, %d)'%(nm,'user' if who[0]=='u0' else 'others',n,some,hit,sum(k==1 for k in rk),sum(k<=3 for k in rk),sum(k==1 for k in near),sum(k<=3 for k in near)))
