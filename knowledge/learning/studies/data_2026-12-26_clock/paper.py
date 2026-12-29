"""Step 2 on paper: what would bar_framework/map_clock.lua, fed only with what a side could see, have said?  (questions #304, #306; from the repo root: CLOCK_FOG=<fogged recordings> python .../paper.py)
FIGHTS  the rounds of rounds.py seen from each side: who loses less.  ours / theirs now and with 20 s, Shurikens beyond the AA.  AUC, each game predicted from the others; the same numbers from full view beside it
RAIDS   raids of the user's side, 400+ metal, 5:30-12:00: 20 s before they arrive the clock ranks their buildings for that very group.  Is the place among its first 3 (places 900 apart)?
        score = eco killed / seconds: V = metal + 60 s of mex income within 700; the group kills RATE of its own metal a second for as long as it is not outgunned (all the time with enough Shurikens); / (way + work + 10 s)
VALUE   every raid of both sides, 130+ metal, 5:30-13:00, 20 s before it arrives: the same score from the TRUE positions, for the place the clock names, the nearest and the richest it knows, where the raid went, the best there was
TESTS   small parties (to 800 metal, from 7:00): did the clock know which would kill something; does something open for the REST of the army while they answer"""
import sys,os,json,math,collections as C
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM, clock_run as K, raids as R
RATE,OPEN,SEP,HIT=.025,60,900,900
AAU=dict(cormist=1,corcrash=1,corban=1,corsent=5,corrl=1,corflak=5,cormadsam=1,corerad=5)
sp=lambda n:max(20,K.ST.get(n,{}).get('speed') or 60)
tank=lambda n:n not in R.NO and n!='corfav'
def group(us):                                            # {uid: (name,x,z)} -> the group as Doors takes it
    v=list(us); return dict(x=float(np.median([q[1] for q in v])),z=float(np.median([q[2] for q in v])),w=float(sum(K.ms(q[0]) for q in v)),speed=float(min(sp(q[0]) for q in v)),m=float(sum(R.cost(q[0]) for q in v)))
def doors(c,lua,g): return [dict(x=d.x,z=d.z,v=d.v,m=d.m,eta=d.eta,shut=d.shut,need=d.careful) for d in c.Doors(lua.table_from({k:g[k] for k in 'xzw'}|{'speed':g['speed']}),OPEN).values()]
def rank(D,g,ns,how='score'):
    for d in D:
        V=sum(q['v'] for q in D if math.hypot(q['x']-d['x'],q['z']-d['z'])<=700); op=OPEN if d['shut'] is None or ns>=d['need'] else d['shut']; k=max(.1,RATE*g['m']); d['open']=op; d['V']=V
        d['score']=0 if op<3 else min(V,k*op)/(d['eta']+min(op,V/k)+10); d['near']=-d['eta']; d['rich']=V; d['nogun']=min(V,k*OPEN)/(d['eta']+min(OPEN,V/k)+10)
    out=[]
    for d in sorted(D,key=lambda d:-d[how]):
        if all(math.hypot(q['x']-d['x'],q['z']-d['z'])>SEP for q in out): out.append(d)
    return out
def one(a):
    name,side,fights=a; p=os.path.join(K.FOG,name,'infolog.txt'); U,B=R.load(p); F=sorted(U); ask=C.defaultdict(list); snap=lambda f:min(F,key=lambda q:abs(q-f))
    def fight(row):
        def fn(c,f,U,B,lua):
            x,z=row[-2:]; o0,e0=c.At(x,z,0,1200); o20,e20=c.At(x,z,20,900); me=U[f][side].values(); near=lambda v,r:math.hypot(v[1]-x,v[2]-z)<=r
            sh=sum(v[0]=='corbw' and near(v,1500) for v in me); aa=sum(AAU.get(v[0],0) for v in me if near(v,1000))+sum(AAU.get(b[3],0) for b in B.values() if b[2]==side and b[0]<=f<b[1] and math.hypot(b[4]-x,b[5]-z)<=900)
            es=sum(1 for t in c.tracks.values() if t.k and t.k.a2g and t.age<=60 and math.hypot(t.x-x,t.z-z)<=1500)
            return ['F',name,side,f,o0,e0,o20,e20,sh,es,aa,c.AA(x,z,5)[0]]+[row[1+7*side+i] if i<7 else row[1+7*(1-side)+i-7] for i in range(14)]+[x,z]+[sum(K.ms(v[0]) for v in U[f][q].values() if tank(v[0])) for q in(side,1-side)]
        return fn
    for r in fights: ask[max(F[0],int(r[0])-90)].append(fight(r))
    def target(r):                                        # the middle of the standing buildings (15 s+) it killed: (x, z, them), or None
        k={}
        for a,b in zip(F[F.index(r['f0']):],F[F.index(r['f0'])+1:]):
            if a>r['f1']+90: break
            P=[U[a][side][u][1:] for u in r['u'] if u in U[a][side]]
            for u,q in B.items():
                if q[2]!=side and a<q[1]<=b and q[1]-q[0]>=R.LIFE and any(math.hypot(q[4]-x,q[5]-z)<=600 for x,z in P): k[u]=q
        w=sum(q[6] for q in k.values()); return (sum(q[4]*q[6] for q in k.values())/w,sum(q[5]*q[6] for q in k.values())/w,k) if w else None
    def raid(r,f0):
        T=target(r)
        def fn(c,f,U,B,lua):
            us=[U[f][side][u] for u in r['u'] if u in U[f][side] and tank(U[f][side][u][0])]
            if not us: return None
            g=group(us); ns=sum(v[0]=='corbw' for v in U[f][side].values()); D=doors(c,lua,g); out=['R',name,side,r['f0'],r['m'],r['kv'],g['x'],g['z'],r['x0'],r['z0'],len(D)]; P=[T[:2] if T else (r['x0'],r['z0'])]; kn=sum(int(u) in c.builds for u in T[2]) if T else 0
            hit=lambda d,Q:min(math.hypot(d['x']-x,d['z']-z) for x,z in Q)<=HIT
            res={h:[hit(d,P) for d in rank(D,g,ns,h)[:3]] for h in('score','nogun','near','rich')}
            al=rank(D,g,ns); n=len(D); h=sum(hit(d,P) for d in D); chance=1-math.prod((n-h-i)/(n-i) for i in range(3)) if n>3 else 1
            allr=sorted(D,key=lambda d:-d['score']); w=[i for i,d in enumerate(al) if hit(d,P)]
            return out+[res,chance,[[round(d['x']),round(d['z']),round(d['V']),round(d['eta']),round(d['open']),round(d['score'],1)] for d in al[:3]],w[0]+1 if w else None,[round(d['score'],1) for d in al[w[0]:w[0]+1]] if w else None,g['w'],ns,[round(P[0][0]),round(P[0][1])],len(T[2]) if T else 0,kn,round(min(math.hypot(d['x']-P[0][0],d['z']-P[0][1]) for d in D)) if D else 9999]
        return fn
    if name[0]=='u' and side==0:
        for r in R.run(p,0,5.5,12):
            if r['m']>=400: ask[snap(r['f0']-600)].append(raid(r,r['f0']))
    def value(r):
        T=target(r)
        def fn(c,f,U,B,lua):
            us=[U[f][side][u] for u in r['u'] if u in U[f][side] and tank(U[f][side][u][0])]
            if not us: return None
            g=group(us); ns=sum(v[0]=='corbw' for v in U[f][side].values()); D=doors(c,lua,g); E=[v for v in U[f][1-side].values() if tank(v[0])]; eb=[b for b in B.values() if b[2]!=side and b[0]<=f<b[1]]
            soft=np.array([(b[4],b[5],b[6]+(144 if b[3]=='cormex' else 0)) for b in eb if K.ms(b[3])==0 and not AAU.get(b[3]) and f-b[0]>=450] or [(0,0,0)],float); k=max(.1,RATE*g['m'])
            def tv(x,z):
                s_=sum(K.ms(b[3]) for b in eb if math.hypot(b[4]-x,b[5]-z)<650); op=OPEN
                if s_>g['w']: op=0
                else:
                    for t,m in sorted((max(0,math.hypot(v[1]-x,v[2]-z)-300)*1.15/sp(v[0]),K.ms(v[0])) for v in E):
                        s_+=m
                        if s_>g['w']: op=min(OPEN,t); break
                V=soft[np.hypot(soft[:,0]-x,soft[:,1]-z)<=700,2].sum(); eta=max(0,math.hypot(g['x']-x,g['z']-z)-250)*1.15/g['speed']
                return [0 if op<3 else min(V,k*op)/(eta+min(op,V/k)+10),op,V,eta]
            cells={}
            for x,z,m in soft: cells.setdefault((x//500,z//500),[]).append((x,z))
            pk=dict(at=[round(g['x']),round(g['z'])],ns=ns,went=None); pk['went']=[round(q) for q in(T[:2] if T else (r['x0'],r['z0']))]
            best=max(tv(*np.mean(q,0))[0] for q in cells.values()); P=T[:2] if T else (r['x0'],r['z0']); o=[tv(*P)]
            hot=[(b.x,b.z) for b in c.builds.values() if b.k.name in R.LAB]+[(t.x,t.z) for t in c.tracks.values() if t.k and t.k.com]; safe=[dict(d) for d in D if all(math.hypot(d['x']-x,d['z']-z)>900 for x,z in hot)]
            real=[(b[4],b[5]) for b in eb if b[3] in R.LAB]+[(v[1],v[2]) for v in U[f][1-side].values() if v[0] in('corcom','armcom')]; near=lambda x,z:min([math.hypot(x-a,z-b) for a,b in real] or [9999])
            q=rank(safe,g,0); pk['safe']=tv(q[0]['x'],q[0]['z'])+[near(q[0]['x'],q[0]['z']),round(q[0]['x']),round(q[0]['z'])] if q else None
            pk['hot']=[near(*P)]+[near(q[0]['x'],q[0]['z']) if q else 9999 for h in('score','near','rich') for q in [rank(D,g,ns,h)]]
            for h in('score','near','rich'): q=rank(D,g,ns,h); o.append(tv(q[0]['x'],q[0]['z']) if q else [0,0,0,0]); pk[h]=[round(q[0][k]) for k in('x','z','V','open','eta','need')]+[None if q[0]['shut'] is None else round(q[0]['shut'])] if q else None
            return ['V',name,side,r['f0'],r['m'],g['m'],r['kv'],bool(T),o,best,pk,r['lost']/r['n'],sum(K.ms(v[0]) for v in U[f][side].values() if tank(v[0]))/max(1,sum(K.ms(v[0]) for v in E))]
        return fn
    for r in R.run(p,side,5.5,13):
        if r['m']>=130: ask[snap(r['f0']-600)].append(value(r))
    def test(r,dt):
        def fn(c,f,U,B,lua):
            me=U[f][side]; us=[me[u] for u in r['u'] if u in me and tank(me[u][0])]; rest=[v for u,v in me.items() if u not in r['u'] and tank(v[0])]
            if not rest: return None
            G=max(R.groups({i:v for i,v in enumerate(rest)}),key=len); g=group([rest[i] for i in G]); D=doors(c,lua,g); op=sum(d['v'] for d in D if d['shut'] is None or d['shut']>=15); tot=sum(d['v'] for d in D)
            q=None
            if dt==0 and us:
                h=group(us); s=c.Outgunned(r['x0'],r['z0'],h['w'],OPEN); best=rank(doors(c,lua,h),h,0)
                E=[v for v in U[f][1-side].values() if tank(v[0])]; gun=lambda x,z:sum(K.ms(b[3]) for b in B.values() if b[2]!=side and b[0]<=f<b[1] and math.hypot(b[4]-x,b[5]-z)<650)
                def true(x,z):
                    s_=gun(x,z)
                    if s_>h['w']: return 0
                    for t,m in sorted((max(0,math.hypot(v[1]-x,v[2]-z)-300)*1.15/sp(v[0]),K.ms(v[0])) for v in E):
                        s_+=m
                        if s_>h['w']: return min(OPEN,t)
                    return OPEN
                q=[OPEN if s is None else s,true(r['x0'],r['z0'])]+([best[0]['open'],true(best[0]['x'],best[0]['z']),best[0]['V'],best[0]['eta']] if best else [0,0,0,0])+[sum(d['V'] for d in best if math.hypot(d['x']-r['x0'],d['z']-r['z0'])<900)]
            return ['T',name,side,r['f0'],dt,r['m'],r['kv'],r['max'],r['st'],op,tot,q]
        return fn
    for r in R.run(p,side,7,14):
        if 130<=r['m']<=800:
            for dt in(-15,0,15,30): ask[snap(r['f0']+30*dt)].append(test(r,dt))
    got=K.play(name,side,K.cfgof(os.environ.get('CLOCK_CFG')),ask={f:(lambda c,f,U,B,lua,L=L:[q(c,f,U,B,lua) for q in L]) for f,L in ask.items()})
    return [r for L in got for r in L if r]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    N=[n for n in GM.GAMES if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    RD={d['name']:d['fights'] for d in GM.each(os.path.join(GM.HERE,'rounds.py'),N)}
    with ProcessPoolExecutor(4) as ex: rows=[r for L in ex.map(one,[(n,s,RD[n]) for n in N for s in(0,1)]) for r in L]
    json.dump(rows,open(os.environ.get('PAPER_OUT') or os.path.join(K.FOG,'paper.json'),'w')); print(len(N),'games,',len(rows),'answers')
