"""One budget a side: what they send at a raid is gone from the middle (user 2026-12-26; study 2026-12-26_user_mirror2.md section 5).   python .../budget.py [the user's mirror: CLOCK_FOG with u_mir2]
stay = the rest of our army / theirs if they ignore the party;  pull = the same if they take as much as the party is worth out of it;  before = all of ours / theirs.  Known units, strength.
Then 190 recorded raids: does `stay` at the start tell what comes of it?"""
import sys,os,math,json
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
S=os.path.join(os.environ['LOCALAPPDATA'],'Temp','claude','s','532574022365','scratchpad')
def mirror():
    U,B=R.load(os.path.join(K.FOG,'u_mir2','infolog.txt')); FF=sorted(U); near=lambda t:min(FF,key=lambda q:abs(q-t*30)); f0=near(520); ids=[u for u,v in U[f0][0].items() if v[0] in('corgator','corraid') and v[1]>6300 and v[2]<4800]
    print('the user\'s raid (metal, the truth): before = ours/theirs | party | stay | pull | where theirs were: within 2000 of the party, of the middle group')
    for t in range(450,611,10):
        f=near(t); me={u:H.M(v[0]) for u,v in U[f][0].items() if Q.tank(v[0])}; en=[v for v in U[f][1].values() if Q.tank(v[0])]; E=sum(H.M(v[0]) for v in en); w=sum(me.get(u,0) for u in ids); A=sum(me.values())
        L=[U[f][0][u] for u in ids if u in U[f][0]]; r=[v for u,v in U[f][0].items() if Q.tank(v[0]) and u not in ids and v[1]>4800]; px,pz=Q.med(L) if L else (0,0); mx,mz=Q.med(r) if r else (0,0)
        a=sum(H.M(v[0]) for v in en if math.hypot(v[1]-px,v[2]-pz)<=2000); b=sum(H.M(v[0]) for v in en if math.hypot(v[1]-mx,v[2]-mz)<=2000)
        print('%d:%02d  %5d / %5d = %.2f | %4d | %.2f | %.2f | %5d, %5d'%(t//60,t%60,A,E,A/E,w,(A-w)/E,(A-w)/max(1,E-w),a,b))
def auc(x,y): x,y=np.array(x,float),np.array(y,bool); p,n=x[y],x[~y]; return float(np.mean([(np.sum(q>n)+.5*np.sum(q==n))/len(n) for q in p]))
def raids():
    rows=[r for d in('fog2','fognew') for r in json.load(open(os.path.join(S,d,'trips3.json'))) if len(r['pic']['bld'])>=5]; D=[]
    for r in rows:
        E=sum(a[2] for a in r['pic']['mv']); rest=sum(a[2] for a in r['pic']['rest']); w=r['w']
        if E<=0: continue
        D.append(dict(before=(rest+w)/E,stay=rest/E,pull=rest/max(.05*E,E-w),share=w/(rest+w),con=r['kv']>=115,pay=r['kv']>r['m'],kv=r['kv'],m=r['m'],lost=r['lost'],user=r['name'][0]=='u' and r['side']==0))
    print('\n%d raids with something of theirs known'%len(D))
    for k in('before','stay','pull','share'): print('%-7s tells "killed a con or more" AUC %.2f, "paid for itself" %.2f, "most of it lived" %.2f'%(k,auc([d[k] for d in D],[d['con'] for d in D]),auc([d[k] for d in D],[d['pay'] for d in D]),auc([d[k] for d in D],[d['lost']<.5 for d in D])))
    for lo,hi in((0,.5),(.5,1),(1,1.5),(1.5,99)):
        L=[d for d in D if lo<=d['stay']<hi]
        if L: print('stay %.1f-%.1f: n %3d (user %2d) | a con or more %3.0f%% | paid %3.0f%% | killed per metal %.2f | lost %3.0f%%'%(lo,hi,len(L),sum(d['user'] for d in L),100*np.mean([d['con'] for d in L]),100*np.mean([d['pay'] for d in L]),sum(d['kv'] for d in L)/sum(d['m'] for d in L),100*sum(d['lost']*d['m'] for d in L)/sum(d['m'] for d in L)))
if __name__=='__main__': mirror(); raids()
