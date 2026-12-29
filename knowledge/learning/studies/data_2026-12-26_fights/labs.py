"""python labs.py <ft_*.json> : fights near their labs v not, army losses only (no buildings), at the same strength and the same whole-army ratio."""
import json,sys,math,numpy as np
exec(open('predict.py').read().split("print(len(R)")[0])
net=lambda f:f['en_lost']-f['my_lost']; R=[f for f in R if f['en_lost']+f['my_lost']>0]
y=np.array([net(f)>0 for f in R],float); G=np.array([f['g'] for f in R])
print('ARMY LOSSES ONLY',len(R),'won %.2f'%y.mean())
for n in ('strength there','+ arriving in 20 s','+ arriving in 30 s','+ arriving 20 s, labs + nanos','whole armies only'):
    P=cv(S[n]); print('%-34s Brier %.3f AUC %.2f'%(n,np.mean((P-y)**2),auc(P,y)))
fn=lambda f:[lr(f['my_v'],f['en_v']+f['en_def']),lr(f['my_v']+f['my_r30'],f['en_v']+f['en_def']+f['en_r30']),lr(f['my_army'],f['en_army']),f['along'],float(f['en_labs']>0),float(f['my_labs']>0),math.log1p(f['en_nanos'])]
X=np.array([fn(f) for f in R]); X=(X-X.mean(0))/X.std(0); X=np.c_[np.ones(len(X)),X]; w=fit(X,y); p=1/(1+np.exp(-X@w)); se=np.sqrt(np.diag(np.linalg.inv(X.T@(X*(p*(1-p))[:,None])+np.eye(len(w)))))
for n,a,b in zip('there|there+30s|whole army|how far forward|their labs near|our labs near|their nanos'.split('|'),w[1:],se[1:]): print('  effect %-18s %+.2f (+- %.2f)'%(n,a,b))
r=lambda f:(f['my_v']+f['my_r20']+1)/(f['en_v']+f['en_def']+f['en_r20']+1)
for lo,hi in ((0,.8),(.8,1.25),(1.25,2),(2,99)):
    o=[]
    for nm,t in (('no lab',lambda f:f['en_labs']==0),('labs',lambda f:f['en_labs']>0)):
        L=[f for f in R if lo<=r(f)<hi and t(f)]; o.append('%-7s n %3d won %3d%% ratio %.2f'%(nm,len(L),100*np.mean([net(f)>0 for f in L]),sum(f['en_lost'] for f in L)/max(1,sum(f['my_lost'] for f in L))))
    print('  %.2f-%.2f  '%(lo,hi)+'   '.join(o))
# moments: rounds the person ordered, before 13:00, where the result differs most from what the numbers say, and what came next
P=cv(S['+ arriving in 30 s'])
L=sorted([(abs(p-(net(f)>0))*math.sqrt(f['my_lost']+f['en_lost']),p,f) for p,f in zip(P,R) if f['ordered'] and f['ord_pre']>=2 and f['f0']<13*1800],key=lambda q:-q[0])
seen=[];print('\nMOMENTS')
for w_,p,f in L:
    if any(h['g']==f['g'] and abs(h['f0']-f['f0'])<1500 for h in seen): continue
    seen.append(f)
    if len(seen)>16: break
    print(f['g'],'%d:%02d'%(f['f0']//1800,f['f0']//30%60),'at %d,%d (%.2f fwd, %+d off)'%(f['x'],f['z'],f['along'],f['off']),'chance %d%%'%(100*p),'| ours %d %s +%d in 30s | theirs %d %s +%d, towers %d, labs %d nanos %d | army lost %d v %d, bld %d v %d | then fwd %s, next 60 s killed %s (bld %s) lost %s | orders after %s'%(f['my_v'],f['my_comp'],f['my_r30'],f['en_v'],f['en_comp'],f['en_r30'],f['en_def'],f['en_labs'],f['en_nanos'],f['my_lost'],f['en_lost'],f['my_bn'],f['en_bn'],f.get('fwd'),f.get('aft_en'),f.get('aft_enb'),f.get('aft_my'),f['aft_ord'][:2]))
