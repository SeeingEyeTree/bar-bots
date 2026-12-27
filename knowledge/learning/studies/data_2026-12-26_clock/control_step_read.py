import sys,json,numpy as np
J=[r for p in sys.argv[1:] for r in json.load(open(p))]; who=lambda r:'user' if r['n'][0]=='u' and r['s']==0 else 'v5' if r['n'][0] in'vn' and r['s']==0 else 'opponents'; m=lambda k,a:np.mean([r[k] for r in a])
for t,lo,hi in(('all',-9,9),('behind',-9,-.22),('even',-.22,.22),('ahead',.22,9)):
    for w in('user','v5','opponents'):
        a=[r for r in J if who(r)==w and lo<=r['lr']<hi]
        if len(a)>5: print('%-6s %-9s %3d steps | net ground: stay %+5.1f, went %+5.1f, best step %+5.1f, in two halves %+5.1f | rank of the step taken %.2f (chance .50, +-%.2f), toward the best in %2d%% | moved %4.0f'%(t,w,len(a),m('now',a),m('went',a),m('best',a),m('two',a),m('rank',a),np.std([r['rank'] for r in a])/len(a)**.5,100*np.mean([r['cos']>.5 for r in a]),m('mv',a)))
print('direction of the step (x runs base to base here): forward = toward them, side = off the line; metres')
for w in('user','v5','opponents'):
    a=[r for r in J if who(r)==w]; sg=lambda r:1 if r['s']==0 else -1; f=lambda k:np.array([(r[k][0]-r['frm'][0])*sg(r) for r in a]); z=lambda k:np.array([abs(r[k][1]-r['frm'][1]) for r in a]); off=np.array([abs(r['frm'][1]-6144) for r in a])
    print('  %-9s went: forward %+4.0f, sideways %4.0f | best: forward %+4.0f, sideways %4.0f; mostly sideways %d%% (went: %d%%) | the group stands %4.0f off the line; best place %4.0f'%(w,f('did').mean(),z('did').mean(),f('to').mean(),z('to').mean(),100*np.mean(z('to')>abs(f('to'))),100*np.mean(z('did')>abs(f('did'))),np.median(off),np.median([abs(r['to'][1]-6144) for r in a])))
    g=[r for r in a if r['best']-r['now']>=10]; print('            steps worth 10+ points: %d of %d; taken (half of it or more) %d%%'%(len(g),len(a),100*np.mean([r['went']-r['now']>=.5*(r['best']-r['now']) for r in g])))
