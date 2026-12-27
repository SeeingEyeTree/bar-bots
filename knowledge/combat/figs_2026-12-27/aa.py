"""Ground AA v fighters flying past (#351, user 2026-12-27: "a few time to kills for gta for t1 vs t2 figs as well as range you might be able to live and just fly out").
python knowledge/combat/figs_2026-12-27/aa.py run <repeat> <out> [engines];   report <out>
guns: the same with tanks and laser towers that can hit aircraft (user: "Mammoths and Cans have passable AA v T1 at least"), v fighters and Shurikens:   aa.py guns <repeat> <out> [engines];   greport <out>"""
import sys,os,json,random,threading,collections,time
ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../..')); sys.path.insert(0,ROOT); os.chdir(ROOT)
AA=['cormist','armsam','corcrash','armjeth','corsent','armyork','coraak','armaak','corrl','cormadsam','corflak','armflak','corerad','corban']; FG=['corveng','corvamp','armhawk']; NM=dict(corveng='T1',corvamp='T2',armhawk='Arm T2',corbw='Shuriken',corape='Wasp')
def run(rep,out,eng):
    import combat_arena as C
    C.WASP_SET=True; S=[]
    add=lambda a,k,b,n,off,r:S.append({'kind':'stun','level':1,'west':r%2==0,'a':{'units':{a:k}},'b':{'units':{b:n}},'foe':'%s:%d'%(b,n),'us':'%s:%d'%(a,k),'fight_s':60,'ctl':{'a':{'name':'fly','cfg':{'off':off}}},'variant':'fly','rep':r})
    for b in AA:
        for a in FG:
            for r in range(rep):
                for off in(0,.5,.8): add(a,1,b,1,off,r)
                if a!='armhawk':
                    for n in((5,15) if b in('corgator','corraid') else (1,3)): add(a,10,b,n,0,r)
    random.Random(1).shuffle(S)
    for i,s in enumerate(S): s['id']='fly-%d'%i
    lock=threading.Lock()
    def work(L):
        src=C.referee_source(L,5000,2000,60,2600)+'''
for _, n in ipairs({ %s }) do local d = UnitDefNames[n]; for _, w in ipairs(d.weapons) do local q = WeaponDefs[w.weaponDef]; Spring.Echo("[ARS] info", n, d.translatedHumanName, "hit", q.damages[UnitDefNames.corveng.armorType], "x", q.salvoSize * q.projectiles, "reload", q.reload, "range", q.range, "speed", q.projectilespeed, "aoe", q.damageAreaOfEffect, q.type, q.name) end end
'''%','.join('"%s"'%n for n in AA)
        t=C.run_arena(src,duration=900,max_speed=100,verbose=False); fights,_,other=C.parse(t)
        with lock:
            with open(out,'a',encoding='utf8') as h: [h.write(json.dumps(f)+'\n') for f in fights]
            print(len(fights),'of',len(L)); [print(x.split('[ARS]')[-1][:190]) for x in other if ' info,' in x and L is S0 or 'rror' in x and 'ARS' not in x[:0] and 'Arena' in x][:60]
    P=[S[i::eng] for i in range(eng)]; S0=P[0]; T=[threading.Thread(target=work,args=(q,)) for q in P]
    for t in T: t.start(); time.sleep(5)
    for t in T: t.join()
def guns(rep,out,eng):
    global AA,FG
    AA=GUNS; FG=['corveng','corvamp','corbw','corape']; run(rep,out,eng)
GUNS=os.environ.get('GUNS','cormist,corsumo,corcan,corkarg,corhlt,corgator,corraid').split(',')      # (which units: GUNS=armlatnk,armamph)
def report(p):
    g=collections.defaultdict(list)
    for l in open(p):
        s=json.loads(l).get('stun')
        if s and len(s['F'])==int(s['us'].split(':')[1]): g[(s['foe'],s['us'],s['cfg']['off'] if isinstance(s['cfg'],dict) else 0)].append(s)
    av=lambda L:sum(L)/len(L) if L else -1
    for b in AA:
        R=next((v[0]['R'] for k,v in g.items() if k[0]==b+':1'),0); print('%s  range %d'%(b,R))
        for a in FG:
            o=[]
            for off in(0,.5,.8):
                F=[f for s in g.get((b+':1',a+':1',off),[]) for f in s['F']]
                if F: o.append('%3.0f%%: alive %3.0f%% hits %.1f hp %3.0f%% in range %.1fs%s'%(100*off,100*av([f['hp']>0 for f in F]),av([f['hits'] for f in F]),100*av([f['hp'] for f in F]),av([f['inR'] for f in F]),' dead at %.1fs'%av([f['dead'] for f in F if f['dead']>=0]) if any(f['dead']>=0 for f in F) else ''))
            k=['10 over %d: %.1f left'%(n,av([sum(f['hp']>0 for f in s['F']) for s in g[(b+':%d'%n,a+':10',0)]])) for n in(1,3,5,15) if g.get((b+':%d'%n,a+':10',0))]
            print('   %-7s'%NM[a],' | '.join(o+k))
if __name__=='__main__' and sys.argv[1] in('guns','greport'):
    if sys.argv[1]=='guns': guns(int(sys.argv[2]),sys.argv[3],int(sys.argv[4]) if len(sys.argv)>4 else 1)
    else: AA=GUNS; FG=['corveng','corvamp','corbw','corape']; report(sys.argv[2])
elif __name__=='__main__': run(int(sys.argv[2]),sys.argv[3],int(sys.argv[4]) if len(sys.argv)>4 else 1) if sys.argv[1]=='run' else report(sys.argv[2])
