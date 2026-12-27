"""Step 2 without what was not a fight: the test games of v5 alone end at 12:00 with every unit self-destructing.  CLOCK_FOG=... python .../recheck.py"""
import sys,os,io,contextlib,math,json
sys.path.insert(0,'knowledge/learning/studies/data_2026-12-26_clock')
import numpy as np
with contextlib.redirect_stdout(io.StringIO()): import wrong as X
PR=X.PR; rows=X.rows; y,Z,g=X.y,X.Z,X.g; f=np.array([q['f'] for q in rows]); v=np.array([q['g'][0]=='v' for q in rows]); s=np.array([q['s'] for q in rows]); bad=v&(f>=21500)
ratio=np.array([max(q['lost'],1)/max(q['kill'],1) for q in rows]); clear=(ratio>1.5)|(ratio<1/1.5)
air0=np.array([np.log((q['o20']+300)/(q['e20']+300)) for q in rows])
for nm,k in(('as reported',f>0),('without the end-of-test self-destructs',~bad),('and only clear results (1.5x)',~bad&clear),('user side',~bad&~v&(s==0)),('v5 alone',~bad&v&(s==0))): print('%-42s n %3d | arena rule %.3f | ground only %.3f'%(nm,k.sum(),PR.auc(Z[k],y[k]),PR.auc(air0[k],y[k])))
A=[r for r in X.W if r[0]=='V' and not(r[1][0]=='v' and r[3]>=21000)]; m=np.array([r[5] for r in A])/1000; o=np.array([r[8] for r in A]); hot=np.array([r[10]['hot'] for r in A]); has=np.array([r[10]['safe'] is not None for r in A]); sf=np.array([r[10]['safe'] or [0]*7 for r in A],float)
print('RAIDS %d: how often the place is within 900 of a lab or their commander (true): where they went %d%%, the clock %d%%, nearest %d%%, richest %d%%'%(len(A),*(100*(hot<900).mean(0))))
print('  the clock without those and with the ground alone: a place left in %d; within 900 of one we did not know %d%% | truly open 12 s+ %d%% (clock as it was %d%%, nearest %d%%, went %d%%)'%(has.sum(),100*(sf[has,4]<900).mean(),100*(sf[has,1]>=12).mean(),*(100*(o[:,i,1]>=12).mean() for i in(1,2,0))))
z=lambda i:o[:,i,0]*(hot[:,i]>=900)/m; zs=sf[:,0]*(sf[:,4]>=900)/m
print('  value, a place by the labs / commander counted as 0: went %.1f | clock %.1f | nearest %.1f | richest %.1f | the careful clock %.1f'%(z(0).mean(),z(1).mean(),z(2).mean(),z(3).mean(),zs.mean()))
d=zs-z(2); print('  careful clock against nearest: better %d%%, worse %d%%, same %d%%; against where they went: better %d%%, worse %d%%'%(100*(d>.1).mean(),100*(d<-.1).mean(),100*(abs(d)<=.1).mean(),100*(zs-z(0)>.1).mean(),100*(zs-z(0)<-.1).mean()))
