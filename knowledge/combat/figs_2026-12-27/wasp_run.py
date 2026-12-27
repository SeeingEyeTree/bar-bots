"""How many Wasps kill a group before it has driven D (user 2026-12-27: seen 3k out, not nearer than 1.3k = 1.7k of its travel).  Fits wasp_run_*.jsonl (group and Wasps start 3,000 apart, the group drives at them):
all dead after  T = meet + A + B x (health / Wasps),   meet = (3000 - 500) / (159 + its speed);  AA costs 3.25 x Furies ^ 1.4 Wasps more.     python knowledge/combat/figs_2026-12-27/wasp_run.py"""
import json,glob,os,collections,numpy as np
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../..')); U=json.load(open('knowledge/combat/unit_stats.json',encoding='utf8')); U=U.get('units',U)
FU=dict(corsent=1,cormist=.15,corban=.25,corsumo=.15,armraz=.15,corkarg=.5,cordemon=.5,armlatnk=.1,armamph=.1,armcroc=.1); NM=dict(corgator='Gators',corraid='Brutes',armflash='Blitz',corcan='Cans',armlatnk='Jaguars',armamph='Platypuses',armcroc='Turtles',corban='Banishers',corsumo='Mammoths',armraz='Razorback',corkarg='Karganeth',cordemon='Demon',corsent='Furies',cormist='Lashers')
P=lambda f:[(a,int(b)) for a,b in(q.split(':') for q in f.split('+'))]; g=collections.defaultdict(list)
for p in sorted(glob.glob('knowledge/combat/figs_2026-12-27/wasp_run_*.jsonl')):
    for l in open(p): s=json.loads(l)['stun']; g[(s['foe'],s['n'])].append(s)
hp=lambda f:sum(U[a]['hp']*n for a,n in P(f)); fu=lambda f:sum(FU.get(a,0)*n for a,n in P(f)); v=lambda f:min(U[a]['speed'] for a,n in P(f) if a not in('corsent','cormist')); meet=lambda f:2500/(159+v(f)); aa=lambda f:3.25*fu(f)**1.4
X=[(hp(f)/(n-aa(f)),np.mean([s['t'] for s in q])-meet(f)) for (f,n),q in g.items() if all(s['won'] for s in q) and n>1.5*aa(f)]; X=np.array(X); B,A=np.polyfit(X[:,0],X[:,1],1)
print('all dead after meet + %.1f + %.4f x health a Wasp   (%d cells, off by %.1f s on average)'%(A,B,len(X),np.abs(A+B*X[:,0]-X[:,1]).mean()))
left=lambda f,D:D/v(f)-(D+800)/(159+v(f))-A      # (the Wasps start at the base: D + 1,300 away, they shoot from ~500)
need=lambda f,D:B*hp(f)/max(.1,left(f,D))+aa(f)
ok=collections.Counter()
for (f,n),q in g.items(): ok[(n>=need(f,1700),np.mean([s['over']==0 and s['won'] for s in q])>.5)]+=1
print('for 1,700 of driving, by the rule: enough and it was %d, enough but it was not %d, not enough and it was not %d, not enough but it was %d'%(ok[1,1],ok[1,0],ok[0,0],ok[0,1]))
for f in sorted({f for f,_ in g},key=lambda f:-v(f)):
    print('%-26s speed %3d, %5.1fk health, 1,700 takes %2.0f s:  need %s   |  '%(' + '.join('%d %s'%(n,NM[a]) for a,n in P(f)),v(f),hp(f)/1000,1700/v(f),' / '.join('%s seen %.1fk out'%('%.0f'%need(f,D) if left(f,D)>1 else 'too late',(D+1300)/1000) for D in(1200,1700,2700))),'  '.join('%d: got %d%s'%(n,np.mean([s['adv'] for s in g[(f,n)]]),'' if all(s['won'] for s in g[(f,n)]) else ' not killed') for n in(5,10,20,40)))
