import sys,json,numpy as np
J=[r for p in sys.argv[1:] for r in json.load(open(p))]
for t,ok in(('all',lambda r:1),('240-700 metal',lambda r:r['m']<700),('700-2,000',lambda r:700<=r['m']<2000),('2,000+',lambda r:r['m']>=2000)):
    for w,c in(('user','u'),('v5','vn')):
        a=[r for r in J if r['n'][0] in c and ok(r)]
        if len(a)<3: continue
        P=lambda f:100*np.mean([f(r) for r in a]); print('%-14s %-5s %3d came in, %.1f a game | known: middle %2.0f s before, 15 s+ in %2d%% | could have met it (1.2 x): anybody %2d%%, without the main group %2d%% | met on entering %2d%%, in 10 s %2d%%, never in 60 s %2d%% | eco lost %4.0f a group, some in %2d%%'%(t,w,len(a),len(a)/len({r['n'] for r in a}),np.median([r['known'] for r in a]),P(lambda r:r['known']>=15),P(lambda r:r['could']>=1.2),P(lambda r:r['rear']>=1.2),P(lambda r:r['met']==0),P(lambda r:r['met'] is not None and r['met']<=10),P(lambda r:r['met'] is None),np.mean([r['eco'] for r in a]),P(lambda r:r['eco']>0)))
