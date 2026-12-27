"""python .../control_fights_read.py <json> ...  (control_fights.py's)"""
import sys,json,numpy as np
J=[r for p in sys.argv[1:] for r in json.load(open(p))]; J=[dict(r,a={int(k):v for k,v in r['a'].items()},b={int(k):v for k,v in r['b'].items()}) for r in J]
who=lambda r:'user' if r['n'][0]=='u' and r['s']==0 else 'v5' if r['n'][0] in'vn' and r['s']==0 else 'opponents'; BL=lambda r:'BLZ' in r['n']
print('A. metal killed for one lost, by where the fight is (0 own base, 1 theirs)')
for t,ok in(('no Blitz games',lambda r:not BL(r)),('Blitz games, side 0',lambda r:BL(r) and r['s']==0)):
    for lo,hi in((0,.25),(.25,.4),(.4,.6),(.6,.75),(.75,1)):
        a=[r for r in J if ok(r) and lo<=r['p']<hi]
        if a: print('  %-20s %.2f-%.2f  %3d fights  killed/lost %.2f   won %d%%'%(t,lo,hi,len(a),sum(r['kill'] for r in a)/max(1,sum(r['lost'] for r in a)),100*np.mean([r['kill']>r['lost'] for r in a])))
print('B. after a WON fight: where the army is (middle unit, and the front quarter), seconds after the last death')
for w in('user','v5','opponents'):
    a=[r for r in J if who(r)==w and r['kill']>=1.5*r['lost'] and r['kill']-r['lost']>=400 and all(r['a'].get(t) and r['b'].get(t) for t in(0,30,60))]
    if a: g=lambda k,t,sd='a':np.mean([r[sd][t][k] for r in a]); print('  %-9s %3d won at %.2f, %4.0f for %4.0f | middle unit %.2f -> %.2f -> %.2f  front quarter %.2f -> %.2f -> %.2f | their middle unit %.2f -> %.2f | goes on (front quarter +.03) %d%%, back (-.03) %d%% | eco killed in 60 s %4.0f, none in %d%%'%(w,len(a),np.mean([r['p'] for r in a]),np.mean([r['kill'] for r in a]),np.mean([r['lost'] for r in a]),g('p50',0),g('p50',30),g('p50',60),g('p75',0),g('p75',30),g('p75',60),g('p50',0,'b'),g('p50',60,'b'),100*np.mean([r['a'][60]['p75']>r['a'][0]['p75']+.03 for r in a]),100*np.mean([r['a'][60]['p75']<r['a'][0]['p75']-.03 for r in a]),np.mean([r['eco60'] for r in a]),100*np.mean([r['eco60']<100 for r in a])))
print('C. after a LOST fight')
for w in('user','v5','opponents'):
    a=[r for r in J if who(r)==w and r['lost']>=1.5*r['kill'] and r['lost']-r['kill']>=400 and all(r['a'].get(t) for t in(0,60))]
    if a: print('  %-9s %3d lost at %.2f, %4.0f for %4.0f | front quarter %.2f -> %.2f'%(w,len(a),np.mean([r['p'] for r in a]),np.mean([r['kill'] for r in a]),np.mean([r['lost'] for r in a]),np.mean([r['a'][0]['p75'] for r in a]),np.mean([r['a'][60]['p75'] for r in a])))
print('D. how much of the army is there: army ratio over the map, against killed/lost, fights in the middle (.35-.65)')
for w in('user','v5','opponents'):
    a=[r for r in J if who(r)==w and .35<=r['p']<.65 and r['a'].get(-15) and r['b'].get(-15)]
    for lo,hi in((0,.8),(.8,1.25),(1.25,99)):
        q=[r for r in a if lo<=r['a'][-15]['m']/max(1,r['b'][-15]['m'])<hi]
        if q: print('  %-9s army x%.1f-%.1f: %3d fights, killed/lost %.2f, won %d%%'%(w,lo,hi,len(q),sum(r['kill'] for r in q)/max(1,sum(r['lost'] for r in q)),100*np.mean([r['kill']>r['lost'] for r in q])))
