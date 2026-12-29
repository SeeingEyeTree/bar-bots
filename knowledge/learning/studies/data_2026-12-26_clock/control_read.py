"""Reads control_history.py's rows.   python .../control_read.py <ctl.json> ..."""
import sys,json,math,collections as C
import numpy as np
J=[r for p in sys.argv[1:] for r in json.load(open(p))]; by=C.defaultdict(list)
for r in J: by[r['n']].append(r)
who=lambda n,s:('user' if n[0]=='u' and s==0 else 'v5' if n[0] in'vn' and s==0 else 'opponents')
W=[]
for n,L in by.items():
    for i,r in enumerate(L):
        for s in(0,1):
            a,b=r['army'][s],r['army'][1-s]
            if a+b<1500: continue
            q=dict(n=n,s=s,w=who(n,s),t=r['f']/1800,lr=math.log((a+300)/(b+300)),a=a,b=b,G=r['G'][s],Go=r['G'][1-s],fr=r['front'][s],fo=r['front'][1-s],back=r['back'][s],near=r['near'][s],Gb=r['Gb'][s])
            for k,h in((4,'60'),(8,'120')):
                if i+k<len(L): z=L[i+k]; q['G'+h]=z['G'][s]; q['lr'+h]=math.log((z['army'][s]+300)/(z['army'][1-s]+300)); q['eco'+h]=sum(L[j]['ecolost'][1-s] for j in range(i+1,i+k+1)); q['kill'+h]=sum(L[j]['lost'][1-s] for j in range(i+1,i+k+1)); q['loss'+h]=sum(L[j]['lost'][s] for j in range(i+1,i+k+1))
            W.append(q)
c=lambda a,b:np.corrcoef(a,b)[0,1]
print('looks',len(W)); print('1. middle third held, by army ratio (all sides)')
E=[-9,-1,-.5,-.2,.2,.5,1,9]; nm=['<0.37','0.4-0.6','0.6-0.8','0.8-1.2','1.2-1.6','1.6-2.7','>2.7']; mean={}
for i in range(7):
    a=[q for q in W if E[i]<=q['lr']<E[i+1]]; print('  ours/theirs %-8s %4d looks: middle held %3d%%  (by who: %s)  front %.2f'%(nm[i],len(a),100*np.mean([q['G'] for q in a]),', '.join('%s %d%% n%d'%(w,100*np.mean([q['G'] for q in a if q['w']==w] or [0]),sum(q['w']==w for q in a)) for w in('user','v5','opponents')),np.mean([q['fr'] for q in a])))
x=np.array([q['lr'] for q in W]); y=np.array([q['G'] for q in W]); X=np.c_[np.ones(len(x)),np.tanh(x),np.tanh(2*x),x]; co=np.linalg.lstsq(X,y,rcond=None)[0]; res=y-X@co; print('  army ratio explains %.0f%% of the middle held'%(100*(1-res.var()/y.var())))
print('2. where the army stands, and the middle held at the same army ratio (more = better placed)')
for w in('user','v5','opponents'):
    m=np.array([q['w']==w for q in W]); print('  %-9s extra middle %+.0f%%  | army over 20 s from its front %d%%, within 12 s %d%% | middle held %d%%, if all stood at the front %d%%'%(w,100*res[m].mean(),100*np.mean([q['back'] for q in W if q['w']==w]),100*np.mean([q['near'] for q in W if q['w']==w]),100*np.mean([q['G'] for q in W if q['w']==w]),100*np.mean([q['Gb'] for q in W if q['w']==w])))
print('  correlation of the extra with: share at the back %.2f, near the front %.2f'%(c(res,[q['back'] for q in W]),c(res,[q['near'] for q in W])))
print('3. what the middle buys: the next 2 minutes, by who holds more of it, army ratio 0.8-1.25 / ahead 1.25-2.5')
for lo,hi,t in((-.22,.22,'even army'),(.22,.92,'ahead')):
    for a_,b_,g in((-1,-.1,'they hold more'),(-.1,.1,'split'),(.1,1.01,'we hold more')):
        a=[q for q in W if lo<=q['lr']<hi and a_<=q['G']-q['Go']<b_ and 'eco120' in q and q['t']<14]
        if a: print('  %-9s %-15s %3d looks: we kill %4.1f of their eco, army killed/lost %.2f, army ratio after %.2f (was %.2f)'%(t,g,len(a),np.mean([q['eco120'] for q in a]),(sum(q['kill120'] for q in a)+1)/(sum(q['loss120'] for q in a)+1),math.exp(np.mean([q['lr120'] for q in a])),math.exp(np.mean([q['lr'] for q in a]))))
print('4. does the extra (placing) tell anything a minute later at the same army ratio?')
m=np.array(['lr60' in q for q in W]); d=np.array([q.get('lr60',0)-q['lr'] for q in W]); print('  correlation of placing now with the change of the army ratio in 60 s %.2f; of the share at the back %.2f'%(c(res[m],d[m]),c(np.array([q['back'] for q in W])[m],d[m])))
print('5. by game, side 0: middle held at 6,8,10,12 min / army ratio')
for n,L in by.items():
    print('  %-9s '%n+' | '.join((lambda r:'%2d%% v %2d%%  x%.1f back %2d%% v %2d%%'%(100*r['G'][0],100*r['G'][1],r['army'][0]/max(1,r['army'][1]),100*r['back'][0],100*r['back'][1]))(min(L,key=lambda r:abs(r['f']-m*1800))) for m in(6,8,10,12)))
