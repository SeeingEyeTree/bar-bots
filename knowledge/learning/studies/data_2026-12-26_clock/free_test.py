"""Small parties as a cheap test of the enemy (user 2026-12-26, UPG 9:48).  price = metal sent / that side's army metal built per second then: how many seconds of army it costs.
Raids of raids.py, both sides, 12 games.  answer = the most of their ground metal within 1500 of it, over the raid's own metal."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
if '--game' in sys.argv:
    import raids as R
    p,name=sys.argv[sys.argv.index('--game')+1:][:2]; U,B=R.load(p); F=sorted(U); out=[]; mk=[]
    for s in(0,1):
        born={}
        for f in F:
            for u,v in U[f][s].items():
                if u not in born: born[u]=(f,R.cost(v[0]) if v[0] not in R.NO and v[0]!='corfav' else 0)
        rate=lambda f:sum(c for q,c in born.values() if f-1800<q<=f)/60
        if s==0: mk=[[m,rate(m*1800)] for m in range(4,16)]
        for r in R.run(p,s,3,14):
            if r['m']<130: continue
            tot=sum(R.cost(v[0]) for v in U[r['f0']][1-s].values() if v[0] not in R.NO)
            out.append([r['f0'],r['m'],r['n'],r['m']/max(.5,rate(r['f0'])),r['kv'],r['kc'],r['kb'],r['lost']/r['n'],r['max'],(r['f1']-r['f0'])/30,max(1,tot),r['st']])
    print(json.dumps([name,out,mk]))
else:
    import numpy as np
    D=GM.each(__file__); print('army metal built per second, side 0, the user games: '+' | '.join('%d:00 %d-%d'%(m,min(q),max(q)) for m in range(4,14) for q in [[x[1] for n,o,mk in D if n[0]=='u' for x in mk if x[0]==m]]))
    a=np.array([r for n,o,mk in D for r in o],float); f,m,n,price,kv,kc,kb,lost,mx,dur,tot,st=a.T; ans=mx/m
    def row(nm,k):
        if k.any(): print('  %-34s n %3d | sent %4d, killed %4d a raid (%.2f per metal) | killed something %3d%%, a con %3d%% | paid for itself %3d%% | lost %3d%% | lived %3.0f s | answered with %4.1f x (median)'%(nm,k.sum(),m[k].mean(),kv[k].mean(),kv[k].sum()/m[k].sum(),100*(kv[k]>0).mean(),100*(kc[k]>0).mean(),100*(kv[k]>=m[k]).mean(),100*lost[k].mean(),np.median(dur[k]),np.median(ans[k])))
    print('BY PRICE, seconds of army production'); [row('%s-%s s'%(lo,hi),(price>=lo)&(price<hi)) for lo,hi in((0,3),(3,8),(8,20),(20,60),(60,1e9))]
    late=f>=12600; small=m<=800
    print('SMALL PARTIES (to 800 metal) from 7:00, BY THEIR ANSWER'); [row(nm,late&small&(ans>=lo)&(ans<hi)) for nm,lo,hi in(('less than the party',0,1),('1-3 x',1,3),('3-8 x',3,8),('over 8 x',8,1e9))]
    row('all small, from 7:00',late&small); row('bigger, from 7:00',late&~small); row('small, 3:00-5:30',small&(f<9900))
    print('SMALL PARTIES from 7:00, BY WHAT STOOD WITHIN 1500 WHEN THEY WENT IN'); [row(nm,late&small&(st/m>=lo)&(st/m<hi)) for nm,lo,hi in(('less than the party',0,1),('1-4 x',1,4),('over 4 x',4,1e9))]
    k=late&small&(st<m*4); print('  of the %d that went in where their army was not: pulled in later (over what stood there): median %d metal, %.1f x the party, %d%% of their army; a quarter over %d%%'%(k.sum(),np.median((mx-st)[k]),np.median(((mx-st)/m)[k]),100*np.median(((mx-st)/tot)[k]),100*np.quantile(((mx-st)/tot)[k],.75)))
    print('  their price: median %.1f s of army production'%np.median(price[k]))
