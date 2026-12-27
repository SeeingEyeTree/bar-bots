"""Scores trust.py's pickle: a place (cell) and moment; y = 1,000+ strength of theirs that we do not see within 700 of it.   python .../trust_score.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from trust import *
Z=pickle.load(open(sys.argv[1]+'/trust.pkl','rb')); names=sorted({n for n,_,_ in Z}); A={os.path.basename(os.path.dirname(p)) for p in games(sys.argv[1])[::2]}
rng=np.random.default_rng(0); R_=[]
for n,s,O in Z:
    for o in O:
        f,(hl,pt,tr,trn,nd),ws,wl,wn,own,ago,cv,kn=o; un=max(0,.4*(kn+300)-300); i=rng.integers(0,N,(60,2)); a,b=i[:,0],i[:,1]
        i=(a>1)&(a<N-2)&(b>1)&(b<N-2); a,b=a[i],b[i]; R_.append(np.stack([np.full(len(a),n in A),np.full(len(a),f/1800),tr[a,b],hl[a,b],pt[a,b],un*nd[a,b],np.minimum(ago[a,b],300),cv[a,b],trn[a,b],np.full(len(a),n[0]=='u' and s==0)],1))
X=np.concatenate(R_); tu=X[:,0]==1; y=X[:,2]>=RAID; E=X[:,3]+X[:,5]; print('places',len(X),'a hidden raid there %.1f%%'%(100*y.mean()))
from math import log
best=min(((-np.mean(np.log(np.where(y,np.clip(1-np.exp(-(E/k)**g),1e-4,1-1e-4),1-np.clip(1-np.exp(-(E/k)**g),1e-4,1-1e-4)))[tu]),k,g) for k in(500,700,1000,1400,2000,2800) for g in(.6,.8,1,1.3,1.6))); k,g=best[1:]; p=1-np.exp(-(E/k)**g); print('chance = 1 - exp(-(hidden / %d) ^ %.1f)'%(k,g))
te=~tu
for nm,m in(('all places',te),('not in sight now',te&(X[:,7]<.5)),('  6:00-9:00, not in sight',te&(X[:,7]<.5)&(X[:,1]>=6)&(X[:,1]<9)),('  user side, not in sight',te&(X[:,7]<.5)&(X[:,9]==1))):
    print('%-28s ranks right (0.5 = coin): grid + never seen %.2f | grid only %.2f | the point %.2f | seconds since looked %.2f   (raid there %.1f%%)'%(nm,auc(y[m],E[m]),auc(y[m],X[m,3]),auc(y[m],X[m,4]),auc(y[m],X[m,6]),100*y[m].mean()))
print('says -> is (other games, all places):'); 
for lo,hi in((0,.02),(.02,.05),(.05,.1),(.1,.2),(.2,.35),(.35,.5),(.5,.7),(.7,1.01)):
    m=te&(p>=lo)&(p<hi); print('   %3.0f-%3.0f%%: n %6d  says %4.1f%%  is %4.1f%%'%(100*lo,100*hi,m.sum(),100*p[m].mean(),100*y[m].mean()))
a=te&(X[:,6]>0); 
print('only the clock of the last look: '+'  '.join('%d-%ds %.0f%%'%(l,h,100*y[te&(X[:,6]>=l)&(X[:,6]<h)].mean()) for l,h in((0,5),(5,15),(15,30),(30,60),(60,120),(120,301))))
