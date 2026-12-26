"""python predict.py <ft_*.json> : does counting reinforcements predict a round better?  Logistic fit, each game predicted from the others (Brier: lower is better, AUC: higher)."""
import json,sys,math,numpy as np
R=[]
for a in sys.argv[1:]:
    for g,F in json.load(open(a)).items():
        dead=next((f['f0'] for f in F if f['f0']>9000 and f['en_army']*3<f['my_army']),10**9)
        R+=[dict(f,g=g) for f in F if f['f0']<dead and f['my_v']+f['en_v']>0]
net=lambda f:(f['en_lost']+f['en_blost'])-(f['my_lost']+f['my_blost'])
y=np.array([net(f)>0 for f in R],float); G=np.array([f['g'] for f in R])
lr=lambda a,b:math.log((a+15)/(b+15))
S={'strength there':lambda f:[lr(f['my_v'],f['en_v'])],'+ their towers':lambda f:[lr(f['my_v'],f['en_v']+f['en_def'])]}
for q in (10,20,30): S['+ arriving in %d s'%q]=(lambda q:lambda f:[lr(f['my_v'],f['en_v']+f['en_def']),lr(f['my_v']+f['my_r%d'%q],f['en_v']+f['en_def']+f['en_r%d'%q])])(q)
S['+ arriving 20 s, labs + nanos']=lambda f:S['+ arriving in 20 s'](f)+[math.log1p(f['en_labs']),math.log1p(f['en_nanos']),math.log1p(f['my_labs']),math.log1p(f['my_nanos'])]
S['whole armies only']=lambda f:[lr(f['my_army'],f['en_army'])]
def fit(X,y):
    w=np.zeros(X.shape[1]); I=np.eye(len(w))*1.0; I[0,0]=1e-6
    for _ in range(40):
        p=1/(1+np.exp(-X@w)); w+=np.linalg.solve(X.T@(X*(p*(1-p))[:,None])+I,X.T@(y-p)-I@w)
    return w
def auc(p,y): a,b=p[y==1],p[y==0]; return np.mean((a[:,None]>b)+.5*(a[:,None]==b))
def cv(fn):
    X=np.array([[1]+fn(f) for f in R],float); P=np.zeros(len(y))
    for g in set(G):
        t=G!=g; m,s=X[t].mean(0),X[t].std(0)+1e-9; m[0],s[0]=0,1; Z=(X-m)/s; P[~t]=1/(1+np.exp(-Z[~t]@fit(Z[t],y[t])))
    return P
print(len(R),'rounds, won',round(y.mean(),2),' always-guess Brier %.3f'%(y.mean()*(1-y.mean())))
for n,fn in S.items():
    P=cv(fn); per=[auc(P[G==g],y[G==g]) for g in set(G)]
    print('%-34s Brier %.3f  AUC %.2f  (per game %.2f to %.2f)'%(n,np.mean((P-y)**2),auc(P,y),min(per),max(per)))
print('\nsame strength (with 20 s of reinforcement), near their labs or not: won %, metal ratio')
r=lambda f:(f['my_v']+f['my_r20']+1)/(f['en_v']+f['en_def']+f['en_r20']+1)
for lo,hi in ((0,.8),(.8,1.25),(1.25,2),(2,99)):
    o=[]
    for nm,t in (('no lab',lambda f:f['en_labs']==0),('labs',lambda f:f['en_labs']>0)):
        L=[f for f in R if lo<=r(f)<hi and t(f)]; e=sum(f['en_lost']+f['en_blost'] for f in L); m=sum(f['my_lost']+f['my_blost'] for f in L)
        o.append('%-7s n %3d won %3d%% ratio %.2f'%(nm,len(L),100*np.mean([net(f)>0 for f in L]) if L else 0,e/max(1,m)))
    print('  %.2f-%.2f  '%(lo,hi)+'   '.join(o))
print('\nrounds inside the enemy half (along > 0.55), by who ordered it')
for nm,t in (('you',lambda f:f['ordered'] is not None and f['ord_pre']>0),('bot',lambda f:f['ordered']==0)):
    L=[f for f in R if t(f) and f['along']>.55]; a=np.array([[f['my_v'],f['en_v'],f['my_r20'],f['en_r20'],f['en_labs'],f['en_nanos'],f['n'],f.get('fwd',0),f.get('alive30',0)/max(1,f['surv'])] for f in L],float)
    print(' ',nm,len(L),'median: ours %d theirs %d | arriving 20 s ours %d theirs %d | their labs %.1f nanos %.0f | deaths %d | 30 s later: %d further on, %.0f%% of survivors alive'%(*np.median(a,0)[:8],100*np.median(a[:,8])),'| won %d%%'%(100*np.mean([net(f)>0 for f in L])))
