"""Wasps that kill a group of tanks in T s: need = health / K + 1.25 x 2.6 x (AA in Furies)^1.4, against the arena's raids (4 fights a cell, knowledge/combat/wasp_2026-12-25/raid.jsonl).  (#349)   python .../wasp_need.py"""
import json,collections,numpy as np
U=json.load(open('knowledge/combat/unit_stats.json',encoding='utf8')); U=U.get('units',U); F=dict(corsent=1,cormist=.15,corban=.25,armamph=0)
g=collections.defaultdict(list)
for l in open('knowledge/combat/wasp_2026-12-25/raid.jsonl'):
    s=json.loads(l).get('stun')
    if s: g[(s['foe'],s['n'])].append(s)
P=lambda f:[(a,int(b)) for a,b in(q.split(':') for q in f.split('+'))]; hp=lambda f:sum(U[a]['hp']*b for a,b in P(f)); fu=lambda f:sum(F.get(a,0)*b for a,b in P(f))
R_=[(hp(k[0])/k[1],np.mean([s['secs'] for s in v])) for k,v in g.items() if all(s['won'] for s in v) and fu(k[0])==0]; A=np.array(R_); b,a=np.polyfit(A[:,0],A[:,1],1); print('seconds = %.1f + %.4f x health a Wasp   (off by %.1f s)'%(a,b,np.abs(a+b*A[:,0]-A[:,1]).mean()))
for T in(20,30):
    K=(T-a)/b; print('T = %d s: one Wasp for %.0f health'%(T,K)); ok=[0,0,0,0]
    for (f,n),v in sorted(g.items()):
        need=hp(f)/K+3.25*fu(f)**1.4; good=np.mean([s['won'] and s['secs']<=T+2 for s in v])>.5; i=(n>=need)*2+good; ok[i]+=1
        if (n>=need)!=good: print('   wrong: %-24s %d Wasps, need %.0f, killed in time %s, lost %.1f'%(f,n,need,good,np.mean([s['n']-s['left'] for s in v])))
    print('   enough and it was %d, enough but it was not %d, not enough and it was not %d, not enough but it was %d'%(ok[3],ok[2],ok[0],ok[1]))
