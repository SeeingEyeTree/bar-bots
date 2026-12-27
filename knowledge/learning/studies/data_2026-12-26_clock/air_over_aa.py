"""Air control = our fighters can deal with theirs AND our air-to-ground can stop or kill the AA there (user 2026-12-27).  Does it tell who lives?  (#351)
Every 15 s from 6:00, each cell of 700 with air-to-ground within 1,500 of the enemy: fighters (mean of now and 20 s, as the map), their AA within 900, and Shurikens / Wasps that can be there in 20 s against what stopping that AA needs
(2.5 Shurikens a T1 AA unit, 12.5 a T2 one;  Wasps: health / 1,670 + 3.25 x Furies ^ 1.4;  shares added).   Dead within 15 / 45 s: the air-to-ground, and the AA itself.    python .../air_over_aa.py <folder>"""
import sys,os,json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
HZ=(180,450,1350); SPD={'corveng':297.6,'corvamp':379}; US=json.load(open('knowledge/combat/unit_stats.json',encoding='utf8')); US=US.get('units',US)
T1={'cormist':1,'corcrash':1,'corban':1,'corrl':1,'corsent':5,'corflak':5,'cormadsam':2,'corerad':5}; FU={'corsent':1,'coraak':.65,'corflak':1.4,'corerad':1.6,'cormadsam':.5,'corrl':.1,'corban':.25}; HP={k:US.get(k,{}).get('hp',1500) for k in T1}
GR={'corbw':0,'corape':1,'corshad':2,'corhurc':3}
def one(p):
    U,B=R.load(p); o=[]
    for f in sorted(U):
        if f<10800 or f%450 or any(f+h not in U for h in HZ): continue
        fg=[np.array([(float(v[1]),float(v[2]),SPD[v[0]]*20+300,1.8 if v[0]=='corvamp' else 1) for v in U[f][t].values() if v[0] in FG] or np.zeros((0,4))) for t in(0,1)]; lb=[[(float(b[4]),float(b[5])) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap')] for t in(0,1)]
        AA=[[(float(v[1]),float(v[2]),v[0],[u not in U[f+h][t] for h in HZ]) for u,v in U[f][t].items() if v[0] in T1]+[(float(b[4]),float(b[5]),b[3],[b[1]<=f+h for h in HZ]) for b in B.values() if b[2]==t and b[0]<=f<b[1] and b[3] in T1] for t in(0,1)]
        def tone(x,z,t):
            r=[]
            for near in(1,0):
                n=[]
                for s in(t,1-t): d=np.hypot(fg[s][:,0]-x,fg[s][:,1]-z); n.append((fg[s][:,3]*(d<=(2000 if near else fg[s][:,2]))).sum()+4.1/60*sum(max(0,20-math.hypot(a-x,b-z)/300) for a,b in lb[s]))
                r+=n
            return r
        for t in(0,1):
            foe=np.array([(float(v[1]),float(v[2])) for v in U[f][1-t].values() if Q.tank(v[0])]+[(float(b[4]),float(b[5])) for b in B.values() if b[2]==1-t and b[0]<=f<b[1]] or [(1e9,1e9)]); C=collections.defaultdict(list)
            sh=np.array([(float(v[1]),float(v[2])) for v in U[f][t].values() if v[0]=='corbw'] or np.zeros((0,2))); wa=np.array([(float(v[1]),float(v[2])) for v in U[f][t].values() if v[0]=='corape'] or np.zeros((0,2)))
            for u,v in U[f][t].items():
                if v[0] in GR:
                    x,z=float(v[1]),float(v[2])
                    if ((foe[:,0]-x)**2+(foe[:,1]-z)**2).min()<2250000: C[(int(x//700),int(z//700))].append((x,z,GR[v[0]],*[u not in U[f+h][t] for h in HZ]))
            for L in C.values():
                x,z=np.mean([q[0] for q in L]),np.mean([q[1] for q in L]); a=[q for q in AA[1-t] if math.hypot(q[0]-x,q[1]-z)<=900]; ours=sum(T1[q[2]] for q in AA[t] if math.hypot(q[0]-x,q[1]-z)<=900); n=lambda A,r:(np.hypot(A[:,0]-x,A[:,1]-z)<=r).sum()
                o.append((*tone(x,z,t),ours,sum(T1[q[2]] for q in a),sum(FU.get(q[2],.15) for q in a),sum(HP[q[2]] for q in a),n(sh,5700),n(sh,1500),n(wa,3480),n(wa,1500),len(L),*[sum(q[3+i] for q in L) for i in range(3)],len(a),*[sum(q[3][i] for q in a) for i in range(3)],sum(q[2]==0 for q in L)))
    return os.path.basename(os.path.dirname(p)),o
if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    import pickle; pickle.dump(Z,open(sys.argv[1]+'/air_over_aa.pkl','wb')); print(sum(len(o) for _,o in Z),'groups of air-to-ground')
    # expected: over AA, fighters ours: enough to stop it = under 20% dead in 15 s, not enough = over 40%
    un=set(sorted(n for n,_ in Z)[1::2]); A=np.array([q for _,o in Z for q in o],float); O=np.array([n in un for n,o in Z for _ in o])
    lg=lambda f,g:np.log((f+1)/(g+1)); cl=lambda q:np.clip(q,-1.2,1.2); ours,aa,fu,hp,s20,s15,w20,w15,n=A[:,4:13].T; dead=A[:,13:16]; na=A[:,16]; ad=A[:,17:20]; fig=(cl(lg(A[:,0],A[:,1]))+cl(lg(A[:,2],A[:,3])))/2
    wn=hp/1670+3.25*fu**1.4; has=aa>0
    for nm,s,w in(('that can be there in 20 s',s20,w20),('there within 1,500',s15,w15)):
        sh=np.where(has,s/np.maximum(.1,2.5*aa)+w/np.maximum(.1,wn),99); print('--',nm)
        for fn,fm in(('fighters ours',fig>.4),('even',abs(fig)<=.4),('theirs',fig<-.4)):
            print('  %-14s'%fn,'   '.join('%s %.0f / %.0f%% (%d), AA dead %s'%(k,100*dead[m,1].sum()/max(1,n[m].sum()),100*dead[m,2].sum()/max(1,n[m].sum()),n[m].sum(),'%.0f / %.0f%%'%(100*ad[m,1].sum()/na[m].sum(),100*ad[m,2].sum()/na[m].sum()) if na[m].sum() else '-') for k,m in(('no AA',~has&fm),('enough x2',has&fm&(sh>=2)),('enough',has&fm&(sh>=1)&(sh<2)),('half',has&fm&(sh>=.5)&(sh<1)),('less',has&fm&(sh<.5)))))
    W=n.astype(int); Y=np.concatenate([[1]*int(d)+[0]*int(k-d) for k,d in zip(n,dead[:,1])])>0; sc=lambda v,m:auc(-np.repeat(v[m],W[m]),Y[np.repeat(m,W)])
    sh=s20/np.maximum(.1,2.5*aa)+w20/np.maximum(.1,wn)
    for nm,m in(('tuning',~O),('OTHER',O),('OTHER, AA there',O&has)):
        print('%-16s dead within 15 s told by: fighters %.3f'%(nm,sc(fig,m)),'  '.join('%s %.3f'%(k,sc(v,m)) for k,v in [('AA counted as %.2g fighters'%q,(cl(lg(A[:,0]+q*ours,A[:,1]+q*aa))+cl(lg(A[:,2]+q*ours,A[:,3]+q*aa)))/2) for q in(.25,.5,1,2)]+[('AA only what we cannot stop x%.2g'%q,(cl(lg(A[:,0]+q*ours,A[:,1]+q*aa*np.maximum(0,1-sh)))+cl(lg(A[:,2]+q*ours,A[:,3]+q*aa*np.maximum(0,1-sh))))/2) for q in(.5,1,2)]))
    print('fighters ours or even, AA there: how many times what stopping it needs')
    for nm,m0 in(('ours',fig>.4),('even',abs(fig)<=.4)):
        for a0,a1 in((1,1),(2,4),(5,9),(10,99)):
            print('  %-5s %d-%d T1 AA units  '%(nm,a0,a1),'  '.join('x%.3g-%.3g: %.0f%% (%d in %d), AA %.0f%%'%(lo,hi,100*dead[m,1].sum()/max(1,n[m].sum()),n[m].sum(),m.sum(),100*ad[m,2].sum()/max(1,na[m].sum())) for lo,hi in((0,1),(1,2),(2,3),(3,5),(5,9),(9,1e9)) for m in(m0&has&(aa>=a0)&(aa<=a1)&(sh>=lo)&(sh<hi),)))
    def show(nm,c): print('  %-34s'%nm,'   '.join('%s %.0f / %.0f%% (%d)'%(k,100*dead[m,1].sum()/n[m].sum(),100*dead[m,2].sum()/n[m].sum(),n[m].sum()) for k,v in(('blue',1),('grey',0),('orange',-1)) for m in(c==v,)))
    co=lambda v:np.where(v>.4,1,np.where(v<-.4,-1,0)); T=lambda q,k:(cl(lg(A[:,0]+q*ours,A[:,1]+q*aa*k))+cl(lg(A[:,2]+q*ours,A[:,3]+q*aa*k)))/2
    show('fighters alone',co(fig)); show('AA = fighters',co(T(1,1)))
    for K in(1,2,3): g=(sh>=K)|~has; show('AA = fighters unless x%d enough'%K,co(T(1,~g))); show('fighters; AA not stopped = not ours',np.where((co(fig)==1)&~g,0,co(fig))); show('  AA not stopped = theirs',np.where(~g,-1,co(fig)))
    # the rule: AA = fighters unless the other side's air-to-ground can stop it; blue only if theirs there can be stopped; red = our fighters hold it, their AA stands
    ok=(sh>=1)|~has; t=T(1,~ok); rule=np.where((co(t)==1)&~ok,0,co(t)); red=(co(fig)==1)&~ok
    show('THE RULE',np.where(red,9,rule)); m=red; print('    red: %.0f / %.0f%% (%d)'%(100*dead[m,1].sum()/n[m].sum(),100*dead[m,2].sum()/n[m].sum(),n[m].sum()))
    for nm,z in(('tuning',~O),('OTHER',O)): print('   ',nm,'  '.join('%s %.0f%% (%d)'%(k,100*dead[q,1].sum()/n[q].sum(),n[q].sum()) for k,v in(('blue',1),('red',9),('grey',0),('orange',-1)) for q in(z&(np.where(red,9,rule)==v),)))
