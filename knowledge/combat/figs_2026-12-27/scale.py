"""T1 v T2 fighters, and mixes, from 20 to 300 T1 (user 2026-12-27: "it is an age old question ... how t1 vs t2 figs or a mix scale").  Real engine, both sides on attack-move, same block shape.
python knowledge/combat/figs_2026-12-27/scale.py run <set> <repeat> <out.jsonl> [engines]     sets below;   ... report <out.jsonl> ..."""
import sys,os,json,random,threading,collections
ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../..')); sys.path.insert(0,ROOT); os.chdir(ROOT)
M1,M2=439.11,1025.86; R=M2/M1; COST=dict(corveng=M1,corvamp=M2,armfig=454.65,armhawk=1152.48); NM=dict(corveng='Cor T1',corvamp='Cor T2',armfig='Arm T1',armhawk='Arm T2')
mix=lambda t1,q:{k:v for k,v in(('corveng',round(t1*(1-q))),('corvamp',round(t1*q/R))) if v}      # q = the share of the meq in T2
def pairs(name):
    P=[]
    if name=='equal':  P=[(mix(n,0),mix(n,1)) for n in(20,50,100,200,300)]
    if name=='even':   P=[(mix(n,0),{'corvamp':round(n/r)}) for n in(50,100,200,300) for r in(2,1.75,1.5,1.25)]
    if name=='mix':    P=[(mix(n,q),mix(n,e)) for n in(100,300) for q in(.25,.5,.75) for e in(0,1)]
    e=lambda u,n:{u:round(n*M1/COST[u])}      # equal meq, n in Cortex T1 fighters
    if name=='arm1': P=[(e('corveng',n),e('armfig',n)) for n in(20,50,100,200,300)]
    if name=='arm2': P=[(e('corvamp',n),e('armhawk',n)) for n in(20,50,100,200,300)]
    if name=='armx': P=[(e('corveng',n),e('armhawk',n)) for n in(50,100,300)]+[(e('armfig',n),e(u,n)) for n in(50,100,300) for u in('corvamp','armhawk')]
    if name=='radar': P=[(mix(n,0),{'corvamp':round(n/q)}) for n in(100,300) for q in(R,2,1.75,1.5)]      # (with an advanced radar on each side)
    return P
def run(name,rep,out,eng):
    import combat_arena as C
    C.WASP_SET=True; S=[]
    for a,b in pairs(name):
        for sp,ev in((200,2),(90,1.5)):
            for r in range(rep):
                x,y=(a,b) if r%4<2 else (b,a); S.append({'kind':'stun','level':1,'west':r%2==0,'a':{'units':x},'b':{'units':y},'foe':'+'.join('%s:%d'%q for q in y.items()),'fight_s':120,'ctl':{'a':{'name':'figs','cfg':{'duel':1,'go':3,'even':ev,'sp':sp,**({'rad':1} if name=='radar' else {})}}},'variant':'sp%d'%sp,'rep':r})
    random.Random(1).shuffle(S)
    for i,s in enumerate(S): s['id']='scale-%s-%d'%(name,i)
    lock=threading.Lock(); cell=11000
    def work(L):
        src=C.referee_source(L,cell,2000,120,2600)+'\nfor _, n in ipairs({ "corveng", "corvamp", "armfig", "armhawk" }) do local d = UnitDefNames[n]; local w = WeaponDefs[d.weapons[1].weaponDef]; Spring.Echo("[ARS] info", n, "stealth", tostring(d.stealth), "hp", d.health, "sight", d.sightDistance or d.losRadius, "air sight", d.airSightDistance or d.airLosRadius, "hit", w.damages[d.armorType], "reload", w.reload) end\n'
        t=C.run_arena(src,duration=900,max_speed=100,verbose=False); fights,_,other=C.parse(t)
        with lock:
            with open(out,'a',encoding='utf8') as h:
                for f in fights: h.write(json.dumps(f)+'\n')
            print(len(fights),'of',len(L),[x[-130:] for x in other if ' info' in x or 'rror' in x or ' sees ' in x][:16],flush=True)
    T=[threading.Thread(target=work,args=(S[i::eng],)) for i in range(eng)]
    import time
    for t in T: t.start(); time.sleep(5)
    for t in T: t.join()
def report(fs):
    O=list(NM); g=collections.defaultdict(list); V=lambda u:sum(COST.get(k,0)*v for k,v in u.items()); N=lambda u:' + '.join('%3d %s'%(u[k],NM[k]) for k in O if u.get(k)); K=lambda s:sum((O.index(k)%2*10+O.index(k)//2)*v*COST[k] for k,v in s['units'].items() if k in COST)/V(s['units'])
    for p in fs:
        for l in open(p):
            f=json.loads(l)
            if 'a' not in f: continue
            a,b=f['a'],f['b']; x,y=(a,b) if K(a)<=K(b) else (b,a)     # T1 before T2, Cortex before Arm
            g[(int(max(V(x['units']),V(y['units']))/M1+.5),N(x['units']),N(y['units']),f['variant'])].append((V(x['alive'])/V(x['units']),V(y['alive'])/V(y['units']),f['secs'],f['a'] is x))
    for k,v in sorted(g.items()):
        n=len(v); w=sum(p[0]>p[1] for p in v); print('%-24s v  %-24s %-5s %2d fights: first ahead %3.0f%%   left %3.0f%% v %3.0f%%   %3.0f s'%(k[1],k[2],{'sp200':'loose','sp90':'tight'}[k[3]],n,100*w/n,100*sum(p[0] for p in v)/n,100*sum(p[1] for p in v)/n,sum(p[2] for p in v)/n))
if __name__=='__main__':
    if sys.argv[1]=='run': run(sys.argv[2],int(sys.argv[3]),sys.argv[4],int(sys.argv[5]) if len(sys.argv)>5 else 1)
    else: report(sys.argv[2:])
