"""Play the real bar_framework/map_clock.lua over a fogged recording (fogobs.lua + fightobs.lua rows), outside the engine, and compare what it believes with the truth.
python clock_run.py [--cfg "TAU=8,MATE_R=0"] [--sides 0,1]   (from the repo root; recordings: $CLOCK_FOG/<game>/infolog.txt)
UNSEEN  an enemy ground army unit nobody of ours sees for 10 / 20 / 30 / 60 s and that lives: how far off is the clock, how far off is "where we last saw it"
PLACES  every 15 s from 6:00, every 500 cell of their buildings we know, and the biggest fight: is what the clock says about AA / tanks / arrivals there true when our Shurikens would arrive"""
import sys,os,json,math,re,collections as C
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
import raids as R
ST=R.ST
FOG=os.environ.get('CLOCK_FOG') or os.path.join(GM.TMP,'claude','s','532574022365','scratchpad','fog')
NAMES=['u_UPG','u_mirror','u_DEF','u_NEEDS','u_BLZ3']
def ms(n):
    s=ST.get(n,{})
    if s.get('static'): return 0 if s.get('dps_g',0)<=0 or n in('cormex','corwin','cornanotc') else 1.1*math.sqrt(s['dps_g']*max(1,s['hp']))*(max(230,s['range_g'])/230)**.7
    return s.get('meq') or 0
LUA=r'''
local ROWS = ...
local FW = "bar_framework/"
local cur = { f = 0, x = {}, own = {}, los = nil, rad = nil }
VFS = { Include = function(p) return dofile((p:gsub("LuaUI/Widgets/", ""))) end }
Game = { mapSizeX = 12288, mapSizeZ = 12288 }
local D = dofile("ecosim/unitdefs.lua")
UnitDefs, WeaponDefs, UnitDefNames = {}, D.weapons, {}
for _, d in pairs(D.units) do UnitDefs[d.id] = d; UnitDefNames[d.name] = d end
local CELL, NX = 256, 48
local function Bit(s, x, z)
    if not s then return false end
    local i, j = math.max(0, math.min(NX - 1, math.floor(x / CELL))), math.max(0, math.min(NX - 1, math.floor(z / CELL)))
    local k = j * NX + i; local h = tonumber(s:sub(math.floor(k / 4) + 1, math.floor(k / 4) + 1), 16)
    return math.floor(h / 2 ^ (3 - k % 4)) % 2 == 1
end
Spring = { GetGameFrame = function() return cur.f end, Echo = print, GetGroundHeight = function() return 0 end,
    IsPosInLos = function(x, _, z) return Bit(cur.los, x, z) end, IsPosInRadar = function(x, _, z) return Bit(cur.rad, x, z) end,
    GetUnitPosition = function(u) local p = cur.x[u] or cur.own[u]; if p then return p[2], p[4] * 100, p[3] end end,
    GetUnitDefID = function(u) local p = cur.x[u] or cur.own[u]; local d = p and UnitDefNames[p[1]]; return d and d.id end,
    GetUnitIsStunned = function(u) local p = cur.x[u]; return p and p[5] or false end,
    GetTeamUnits = function() local o = {}; for u in pairs(cur.own) do o[#o + 1] = u end table.sort(o) return o end }
local UQ, AC, MC = dofile(FW .. "unit_query.lua"), dofile(FW .. "air_cover.lua"), dofile(FW .. "map_clock.lua")
UQ.enemies = function() local o = {}; for u in pairs(cur.x) do o[#o + 1] = u end table.sort(o) return o end
UQ.snapshot = function() return { ids = Spring.GetTeamUnits() } end
return cur, function(ms, cfg)
    local MM = { Clamp = function(x, z, m) return math.max(m, math.min(12288 - m, x)), math.max(m, math.min(12288 - m, z)) end }
    return MC.New{ UQ = UQ, AC = AC, MM = MM, Worth = function(d) return ms((UnitDefs[d] or {}).name or "") end, teamID = 0, allyID = 0, cfg = cfg }
end, function(c) local o, n = {}, 0; for u, t in pairs(c.tracks) do if t.k and t.k.ground then n = n + 1; o[n] = { u, t.x, t.z, t.sx, t.sz, t.age, t.seen and 1 or 0, t.lost and 1 or 0 } end end return o end,
function(c) local o = {}; for q, d in ipairs(c.Doors(5, 60)) do o[q] = d end return o end
'''
def rows(p,side):
    """truth (all units, 3 s) and what the side saw (1 s)"""
    ev=C.defaultdict(list); pat='<T%d> [C'%side
    for l in open(p,errors='replace'):
        i=l.find(pat)
        if i<0: continue
        i=l.find('[C',i); k=l[i+2]; a=l[i+5:].split(None,1); f=a[0]; r=a[1].strip() if len(a)>1 else ''
        if k in 'SBDL': ev[int(f)].append((k,r))
    return ev
def unseen_at(name,side,frames): return play(name,side,{},set(frames))
def play(name,side,cfg,want=None,ask=None):
    """ask = {frame: fn(clock, frame, U, B, lua)} : questions put to the clock right after its step on that frame; the answers come back in the order of the frames"""
    import lupa.luajit21 as L
    p=os.path.join(FOG,name,'infolog.txt'); U,B=R.load(p); ev=rows(p,side); T=sorted(U); e=1-side; lua=L.LuaRuntime(); lt=lua.table_from
    cur,new,dump,doors=lua.execute(LUA); c=new(ms,lua.table_from(cfg,recursive=True)); g=lambda n,x,z,h,s=False:lt([n,x,z,h,s])
    known={}; bl=[b for b in B.values()]; AA={n:v for n,v in dict(cormist=1,corcrash=1,corban=1,corsent=5,corrl=1,corflak=5,cormadsam=1,corerad=5).items()}
    un=[]; pl=[]; end=T[-1]; got=[]
    for f in sorted(ev):
        see=dict(known)
        for k,r in ev[f]:
            if k=='S':
                for a in r.split(';'):
                    if a: q=a.split(':'); see[int(q[0])]=g(q[1],float(q[2]),float(q[3]),int(q[4]),len(q)>5 and q[5]=='1')
            elif k=='B':
                s,u,n,x,z=r.split()
                if s=='+': known[int(u)]=see[int(u)]=g(n,float(x),float(z),0)
                else: known.pop(int(u),None); see.pop(int(u),None)
            elif k=='D': known.pop(int(r),None); see.pop(int(r),None); c.Dead(int(r))
            elif k=='L': cur.los,cur.rad=r.split()
        cur.f=f; cur.x=lt(see)
        t=f-f%90
        if t in U: own=U[t][side]
        else: own={}
        if f%90==0 or not cur.own: cur.own=lt({u:g(v[0],v[1],v[2],0) for u,v in own.items()})
        c.Step(f)
        if ask is not None:
            if f in ask: got.append(ask[f](c,f,U,B,lua))
            continue
        if want is not None:
            if f in want: got+=[(f,q[1],q[2],q[3]) for q in dump(c).values() if not q[7]]
            continue
        if f%90 or f not in U or f<5400: continue
        tr=U[f][e]
        for q in dump(c).values():
            u,x,z,sx,sz,age,seen,lost=q.values()
            if seen: continue
            a=round(age)
            if any(w<=a<w+3 for w in(10,20,30,60)):
                w=max(w for w in(10,20,30,60) if w<=a); v=tr.get(u)
                un.append((f,w,1 if v else 0,math.hypot(v[1]-x,v[2]-z) if v else -1,math.hypot(v[1]-sx,v[2]-sz) if v else -1,lost,u))
        if f%450 or f<10800: continue
        sh=[(v[1],v[2]) for v in own.values() if v[0]=='corbw']; ns=len(sh)
        mid=(np.median([q[0] for q in sh]),np.median([q[1] for q in sh])) if sh else None
        P=[(d.x,d.z,0) for d in doors(c).values() if d.m>=100]
        A=np.array([(v[1],v[2],R.cost(v[0])) for v in own.values() if v[0] not in R.NO and v[0]!='corfav'],float).reshape(-1,3); E=np.array([(v[1],v[2]) for v in tr.values() if v[0] not in R.NO and v[0]!='corfav'],float).reshape(-1,2)
        if len(A) and len(E):
            d=np.hypot(A[:,None,0]-E[None,:,0],A[:,None,1]-E[None,:,1]); k=A[d.min(1)<700]
            if len(k) and k[:,2].sum()>=800: w=[k[np.hypot(k[:,0]-x,k[:,1]-z)<900,2].sum() for x,z,_ in k]; i=int(np.argmax(w)); P.append((float(k[i,0]),float(k[i,1]),1))
        for x,z,kind in P:
            fl=math.hypot(mid[0]-x,mid[1]-z)/270 if mid else 10; f2=f+90*round(fl/3)
            if f2 not in U: continue
            def true(ff,x,z):
                V=[v for v in U[ff][e].values() if not ST.get(v[0],{}).get('air')]; n=sum(AA.get(v[0],0) for v in V if math.hypot(v[1]-x,v[2]-z)<=900)+sum(AA.get(b[3],0) for b in bl if b[2]==e and b[0]<=ff<b[1] and math.hypot(b[4]-x,b[5]-z)<=900)
                return n,sum(1 for v in V if v[0] not in R.NO and v[0]!='corfav' and not AA.get(v[0]) and math.hypot(v[1]-x,v[2]-z)<=700)
            n,t_=true(f2,x,z); bn,late=c.AA(x,z,fl); bt=c.Tanks(x,z,700)
            v20=sum(ms(v[0]) for v in tr.values() if v[0] not in R.NO and v[0]!='corfav' and max(0,math.hypot(v[1]-x,v[2]-z)-900)*1.15<=20*(ST.get(v[0],{}).get('speed') or 60))
            v20+=sum(ms(b[3]) for b in bl if b[2]==e and b[0]<=f<b[1] and math.hypot(b[4]-x,b[5]-z)<=700)
            o20,b20=c.At(x,z,20,900)
            vw=c.Viewed(x,z); pl.append((f,kind,ns,n,t_,bn,bt,late,v20,b20,o20,fl,999 if vw is None else vw,c.AirNeed(x,z,fl)[1]))
    return got if want is not None or ask is not None else [name,side,un,pl]
def cfgof(s):
    d={}
    for a in filter(None,(s or '').split(',')):
        k,v=a.split('='); t=d
        for q in k.split('.')[:-1]: t=t.setdefault(q,{})
        t[k.split('.')[-1]]=float(v)
    return d
def runall(cfg='',names=None,sides=(0,1),par=5):
    from concurrent.futures import ProcessPoolExecutor
    J=[(n,s,cfgof(cfg)) for n in(names or [n for n in NAMES if os.path.exists(os.path.join(FOG,n,'infolog.txt'))]) for s in sides]
    with ProcessPoolExecutor(par) as ex: return list(ex.map(play,*zip(*J)))
def report(D,by=False):
    a=np.array([r for d in D for r in d[2]],float); print('UNSEEN enemy army units (samples; one unit counts each time it is lost)')
    for w in(10,20,30,60):
        q=a[(a[:,1]==w)&(a[:,2]==1)]; g=a[a[:,1]==w]
        if len(q): print('  %2d s: n %4d (%2d%% more were dead) | off by, median: clock %4d, last seen %4d | mean %4d / %4d | within 600: %2d%% / %2d%% | clock nearer %2d%%, further %2d%% | called lost %2d%%'%(w,len(q),100*(len(g)-len(q))/len(q),np.median(q[:,3]),np.median(q[:,4]),q[:,3].mean(),q[:,4].mean(),100*(q[:,3]<600).mean(),100*(q[:,4]<600).mean(),100*(q[:,3]<q[:,4]-50).mean(),100*(q[:,3]>q[:,4]+50).mean(),100*q[:,5].mean()))
    if by:
        for d in D:
            q=np.array(d[2],float); print('   ',d[0],'side',d[1],' '.join('%ds %d/%d (n %d)'%(w,np.median(z[:,3]),np.median(z[:,4]),len(z)) for w in(10,30) for z in [q[(q[:,1]==w)&(q[:,2]==1)]] if len(z)))
    P=np.array([r for d in D for r in d[3]],float); f,kind,ns,n,t,bn,bt,late,v20,b20,o20,fl,vw,careful=P.T; need=lambda a,b:2.5*a+1.1*b+4
    T=need(n,t); Bf=need(bn,bt); seen=Bf
    def acc(nm,k):
        if not k.any(): return
        y,p=ns[k]>=T[k],ns[k]>=Bf[k]; print('  %-26s n %5d | right %3d%% (always the commoner answer: %3d%%) | says enough: right %3d%% of %4d | says not enough: right %3d%% of %4d | need believed %4.1f, true %4.1f'%(nm,k.sum(),100*(y==p).mean(),100*max(y.mean(),1-y.mean()),100*y[p].mean() if p.any() else 0,p.sum(),100*(~y[~p]).mean() if (~p).any() else 0,(~p).sum(),Bf[k].mean(),T[k].mean()))
    print('ENOUGH SHURIKENS (4 or more owned; truth = what stands there when they arrive)')
    h=ns>=4; acc('their buildings',h&(kind==0)); acc('the biggest fight',h&(kind==1)); acc('8:00 on, buildings',h&(kind==0)&(f>=14400)); acc('10+ Shurikens, buildings',(ns>=10)&(kind==0))
    print('THE SAME, charged for what we may not have seen (careful)'); Bf=careful; acc('their buildings',h&(kind==0)); acc('the biggest fight',h&(kind==1)); Bf=seen
    print('BY THE LAST LOOK, buildings: '+' | '.join('%s: right %d%%, "enough" right %d%% of %d'%(q,100*(y==p).mean(),100*y[p].mean() if p.any() else 0,p.sum()) for q,lo,hi in(('now',0,1),('1-20 s',1,20),('20-60 s',20,60),('1-3 min',60,180),('3 min+',180,1e9)) for k in [h&(kind==0)&(vw>=lo)&(vw<hi)] if k.any() for y,p in [(ns[k]>=T[k],ns[k]>=Bf[k])]))
    if by:
        for d in D:
            z=np.array(d[3],float)
            if len(z): z=z[(z[:,2]>=4)]
            if len(z): y,p=z[:,2]>=need(z[:,3],z[:,4]),z[:,2]>=need(z[:,5],z[:,6]); print('   ',d[0],'side',d[1],'right %d%% of %d (enough is true %d%%)'%(100*(y==p).mean(),len(z),100*y.mean()))
    for nm,k in(('buildings',kind==0),('fights',kind==1)):
        r=(b20[k]+300)/(v20[k]+300); print('THEIR GROUND IN 20 s, %s: believed / true median %.2f (quartiles %.2f-%.2f), rank correlation %.2f'%(nm,np.median(r),*np.quantile(r,[.25,.75]),np.corrcoef(np.argsort(np.argsort(b20[k])),np.argsort(np.argsort(v20[k])))[0,1]))
if __name__=='__main__':
    A=sys.argv[1:]; g=lambda k,d='':A[A.index(k)+1] if k in A else d
    report(runall(g('--cfg'),g('--games').split(',') if '--games' in A else None,[int(s) for s in g('--sides','0,1').split(',')]),'--by' in A)
