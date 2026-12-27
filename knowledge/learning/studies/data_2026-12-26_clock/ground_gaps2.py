"""Follow-up of ground_gaps.py (#354): is it strength, or the weight of the air?  And how much does not knowing their tanks cost?   python .../ground_gaps2.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from ground_gaps import *
import pickle
au=lambda v,y,m:PR.auc(np.r_[v[m],-v[m]],np.r_[y[m],~y[m]])                    # each fight from both sides, as in ground_gaps.py
def seen(p):
    """the control map as each side knows it (movers: last seen within 180 s, where they were; towers seen) against the truth, at the fights of one()"""
    U,B=R.load(p); fs=sorted(U); o=[]; tk=lambda f,s:{u:v for u,v in U[f][s].items() if Q.tank(v[0])}; S=[see(p,s)[0] for s in(0,1)]; sk=[sorted(q) for q in S]; last=[{},{}]; j=[0,0]
    die=[sorted((g,int(a)) for g,e in K.rows(p,s).items() for k,a in e if k=='D') for s in(0,1)]; dj=[0,0]      # (deaths this side saw: the clock forgets them)
    for f in fs:
        for s in(0,1):
            while j[s]<len(sk[s]) and sk[s][j[s]]<=f:
                for u,v in S[s][sk[s][j[s]]].items():
                    if v[0]!='?': last[s][u]=(sk[s][j[s]],*v)
                    elif u in last[s]: last[s][u]=(sk[s][j[s]],last[s][u][1],v[1],v[2])
                j[s]+=1
            while dj[s]<len(die[s]) and die[s][dj[s]][0]<=f: last[s].pop(die[s][dj[s]][1],None); dj[s]+=1
        if f<9000 or f%450 or f+630 not in U: continue
        a,b=tk(f,0),tk(f,1)
        if not a or not b: continue
        for x,z in HN.meet(a,b):
            dead=[0,0]
            for g in range(f,f+630,90):
                if g in U and g+90 in U:
                    for s in(0,1): dead[s]+=sum(H.M(v[0]) for u,v in U[g][s].items() if Q.tank(v[0]) and u not in U[g+90][s] and HN.inr(v,x,z,1200))
            if sum(dead)<400: continue
            r=[f,*dead]; ok=lambda v:max(0,math.hypot(v[1]-x,v[2]-z)-500)*1.15/Q.sp(v[0])<=20
            for s in(0,1):
                e=tk(f,1-s); kn={u:q[1:] for u,q in last[s].items() if f-q[0]<=5400 and Q.tank(q[1])}
                r+=[sum(K.ms(v[0]) for v in tk(f,s).values() if ok(v)),sum(K.ms(v[0]) for v in e.values() if ok(v)),sum(K.ms(v[0]) for v in kn.values() if ok(v)),sum(K.ms(v[0]) for v in e.values()),sum(K.ms(v[0]) for v in kn.values()),airworth(U,B,f,s,x,z)[0]/200,airworth(U,B,f,1-s,x,z)[0]/200]
            o.append(r)
    return o
def tables(Z):
    A=np.array([r for _,o,_ in Z for r in o],float); un=np.array([i%2==1 for i,(n,o,_) in enumerate(Z) for _ in o]); f,d0,d1=A[:,:3].T; a,b=A[:,3:15],A[:,15:27]; y=d0<d1; w=np.maximum(d0,d1)/np.minimum(np.maximum(1,d0),np.maximum(1,d1))>=1.5
    print('strength per metal, all tanks at the fights: %.2f'%((a[:,1]+b[:,1]).sum()/(a[:,0]+b[:,0]).sum()))
    def P(st,W,wasp=0):
        c=300*(1.9 if st else 1); e=lambda q:q[:,1]+q[:,3] if st else q[:,0]+q[:,2]; wa,wb=[W*q[:,5]/200+wasp*W*q[:,7] for q in(a,b)]; p,q=e(a),e(b); p,q=p-np.minimum(p,wb),q-np.minimum(q,wa); return np.log((p+c)/(q+c))
    tow=w&((a[:,2]+b[:,2])>0); wsp=w&((a[:,7]+b[:,7])>=2)
    print('one Shuriken left over is worth ... in metal (strength / 1.9)      tuning | OTHER games | towers there | Wasps there')
    for st in(0,1):
        for W in(100,200,400,700,1000): v=P(st,W*(1.9 if st else 1)); print('  %-9s %4d  '%('strength' if st else 'metal',W),'  '.join('%.3f'%au(v,y,m) for m in(w&~un,w&un,tow,wsp)))
    for q in(0,1,2,4): v=P(1,400*1.9,q); print('  strength 400, a Wasp = %d Shurikens  '%q,'  '.join('%.3f'%au(v,y,m) for m in(w&~un,w&un,tow,wsp)))
def knows(Y):
    C=np.array([r for o in Y for r in o],float); y=C[:,1]<C[:,2]; w=np.maximum(C[:,1],C[:,2])/np.maximum(1,np.minimum(C[:,1],C[:,2]))>=1.5; rows=[]
    for s in(0,1): q=C[:,3+7*s:10+7*s]; rows.append(np.c_[q,(y if s==0 else ~y),w,C[:,0]])
    q=np.concatenate(rows); own,tru,kn,allt,allk,ga,gb,y,w,f=q.T; y=y>0; w=w>0; L=lambda e:np.log((np.maximum(0,own-np.minimum(own,760*gb))+570)/(np.maximum(0,e-np.minimum(e,760*ga))+570))
    miss=allk/np.maximum(1,allt); print('what a side knows of their tanks: %.0f%% (middle half %.0f-%.0f%%); at the fight, in 20 s: %.0f%%'%(100*allk.sum()/allt.sum(),*(100*np.percentile(miss,[25,75])),100*kn.sum()/tru.sum()))
    co=lambda v:np.where(v>.4,1,np.where(v<-.4,-1,0))
    for nm,e in(('the truth',tru),('what they know',kn),('known, scaled up to their real total',kn*np.clip(allt/np.maximum(1,allk),1,3)),('known + a share of the unknown, spread',kn+np.maximum(0,allt-allk)*.1),('... .25',kn+np.maximum(0,allt-allk)*.25)):
        v=L(e); c=co(v); print('  %-40s AUC %.3f   blue %.0f%% of fights, lost %.0f%% of them; orange %.0f%%, won %.0f%%'%(nm,PR.auc(v[w],y[w]),100*(c==1)[w].mean(),100*(~y[w&(c==1)]).mean(),100*(c==-1)[w].mean(),100*y[w&(c==-1)].mean()))
if __name__=='__main__':
    S=sys.argv[1]; Gs=games(S); part=sys.argv[2]
    with ProcessPoolExecutor(3) as ex: Z=list(ex.map(one,Gs)) if part=='a' else []; Y=list(ex.map(seen,Gs)) if part=='b' else []
    if part=='a': tables(Z)
    else: knows(Y)
