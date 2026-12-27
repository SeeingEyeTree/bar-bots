"""Scores air_map.py's pickle.   python .../air_map_score.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_map import *
Z=pickle.load(open(sys.argv[1]+'/air.pkl','rb')); T=set(games(sys.argv[1])[::2]); X=np.array([[p in T,s,os.path.basename(os.path.dirname(p))[0]=='u']+r for p,s,O in Z for r in O],float); tu=X[:,0]==1; usr=(X[:,2]==1)&(X[:,1]==0); X=X[:,3:]
keep=X[:,1]!=X[:,2]; y=X[:,1]>X[:,2]; y2=X[:,3]<X[:,4]; A,E=X[:,5],np.maximum(0,X[:,6]); lr=lambda a,b:np.log((a+300)/(b+300))
def worth(sh,figo,figt,aa,K,W):
    s=sh*np.where(figt>figo,(figo+1)/(figt+1),1.); return W*np.maximum(0,s-K*aa)
def view(r,known,K,W):
    o={5400:7,2500:11,1500:15}[r]; k={5400:21,2500:23,1500:25}[r]; sh0,sh1,f0,f1=[X[:,o+i] for i in range(4)]; a0,a1=X[:,19],X[:,20]
    if known: sh1,f1,a1=X[:,k],X[:,k+1],X[:,27]
    wa,wb=worth(sh0,f0,f1,a1,K,W),worth(sh1,f1,f0,a0,K,W); return lr(np.maximum(0,A-wb),np.maximum(0,E-wa)),wa,wb
sc=lambda v,m,t:PR.auc(v[m],t[m])
print('fights: tuned half %d, other half %d'%(tu.sum(),(~tu).sum())); base=lr(A,E); print('no air                          more left %.3f   loses less %.3f   | tuned half %.3f'%(sc(base,~tu&keep,y),sc(base,~tu,y2),sc(base,tu&keep,y)))
for kn in(0,1):
    for r in(5400,2500,1500):
        for K_,W_ in((1.3,300),(1.3,150),(1.3,75),(2.5,300),(2.5,150)):
            v,_,_=view(r,kn,K_,W_); print('%s Shurikens within %4d, %.1f per AA, %3d each: more left %.3f   loses less %.3f   | tuned %.3f %.3f'%('known' if kn else 'true ',r,K_,W_,sc(v,~tu&keep,y),sc(v,~tu,y2),sc(v,tu&keep,y),sc(v,tu,y2)))
v,wa,wb=view(1500,0,1.3,300); L=base; c=math.log(1.5)
for nm,m in(('ground even',abs(L)<=c),('ground: theirs 1.5x+',L<-c),('ground: ours 1.5x+',L>c)):
    for a,q in(('our air worth more by 1k+',wa-wb>1000),('about the same',abs(wa-wb)<=1000),('theirs by 1k+',wb-wa>1000)): k=m&q&keep; print('  %-22s %-26s n %4d  we have more left %2.0f%%  killed / lost %.2f'%(nm,a,k.sum(),100*y[k].mean() if k.any() else 0,X[k,4].sum()/max(1,X[k,3].sum())))
