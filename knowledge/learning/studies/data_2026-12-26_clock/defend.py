"""Who meets a raid, from where, and does the front come back for it?  (#330 #331, user 2026-12-26: "What was I doing to defend raids?")   python .../defend.py out.json name=infolog ...      (side 0 = the defender)
raid   a linked group of their tanks, 240+ metal, whose middle comes within 1300 of our eco (intruders.py's core), not there 9 s before; the truth, no fog
who    our tanks as they stood 10 s before that: front = over 1300 from the eco, home = within it, new = came out of a lab after that.  Met by = strength of those that were within 700 of the raid at some look in the 40 s after
back   of the front's that met it: how far they came back along the line to the enemy base (median), s until the median one was again within 200 of where it had been (99 = not in 90 s); share = part of the front's strength that came
line   the whole front: how far its middle moved in the 30 s after (minus = back)"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
ECO=lambda n:n in('cormex','cormoho','corwin','corfus','cornanotc','corafus') or n in R.LAB
def one(a):
    name,p=a; U,B=R.load(p); F=[f for f in sorted(U) if f>=7200 and f<=16*1800]; tk=lambda f,k:{u:v for u,v in U[f][k].items() if Q.tank(v[0])}; cr={}; busy={}; ev=[]; st=lambda n:K.ms(n)
    def core(f):
        k=f//900
        if k not in cr:
            b=np.array([(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f<q[1] and ECO(q[3])],float); cr[k]=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5] if len(b) else b
        return cr[k]
    dist=lambda b,x,z:float(np.hypot(b[:,0]-x,b[:,1]-z).min()) if len(b) else 9e9
    fb=[np.median([(q[4],q[5]) for q in B.values() if q[2]==s and q[0]<9000],0) for s in(0,1)]; ax=(fb[1]-fb[0])/np.hypot(*(fb[1]-fb[0])); fw=lambda v:(v[1]-fb[0][0])*ax[0]+(v[2]-fb[0][1])*ax[1]
    for i,f in enumerate(F):
        if i<7: continue
        b=core(f); en=tk(f,1)
        if not en or not len(b): continue
        for g in R.groups(en):
            m=sum(H.M(en[u][0]) for u in g)
            if m<240: continue
            x,z=Q.med([en[u] for u in g]); pr=U[F[i-3]][1]; o=[pr[u] for u in g if u in pr]
            old=dist(b,x,z)>1300 or any(busy.get(u,-9e9)>f-900 for u in g) or not o or dist(b,*Q.med(o))<=1300
            if dist(b,x,z)<=1300:
                for u in g: busy[u]=f
            if old: continue
            f0=min(F,key=lambda q:abs(q-f+300)); us=tk(f0,0); front={u for u,v in us.items() if dist(b,v[1],v[2])>1300}; W=dict.fromkeys(('front','home','new'),0.); came=set(); got={}; J=[q for q in F[i:] if q<=f+1200]; end=f+1200; t_met=None; raid=sum(st(en[u][0]) for u in g)
            for q in J:
                L=[U[q][1][u] for u in g if u in U[q][1]]
                if not L: end=q; break
                E=np.array([(v[1],v[2]) for v in L],float); near=0
                for u,v in tk(q,0).items():
                    if np.hypot(E[:,0]-v[1],E[:,1]-v[2]).min()<=700:
                        near+=st(v[0])
                        if u not in got: got[u]=st(v[0]); W['front' if u in front else 'home' if u in us else 'new']+=st(v[0]); came.add(u)
                if t_met is None and near>=sum(st(v[0]) for v in L)*.8: t_met=(q-f)/30
            fr=[u for u in came if u in front]; back=[]; ret=[]
            for u in fr:
                a0=fw(us[u]); tr=[(q,fw(U[q][0][u])) for q in F if f0<=q<=f+2700 and u in U[q][0]]
                if len(tr)<3: continue
                k=min(range(len(tr)),key=lambda j:tr[j][1] if tr[j][0]<=f+1200 else 9e9); back.append(a0-tr[k][1]); r=[q for q,w in tr[k:] if w>=a0-200]; ret.append((r[0]-f)/30 if r else 99)
            eco=sum(q[6] for q in B.values() if q[2]==0 and f<=q[1]<=f+1800 and q[1]-q[0]>450 and any(u in U[min(F,key=lambda k:abs(k-q[1]))][1] and math.hypot(U[min(F,key=lambda k:abs(k-q[1]))][1][u][1]-q[4],U[min(F,key=lambda k:abs(k-q[1]))][1][u][2]-q[5])<=600 for u in g))
            late=min(F,key=lambda q:abs(q-f-1200)); fs=sum(st(us[u][0]) for u in front); l1=min(F,key=lambda q:abs(q-f-600)); both=[u for u in front if u in U[l1][0]]; mv=float(np.median([fw(U[l1][0][u])-fw(us[u]) for u in both])) if both else 0.
            ev.append(dict(n=name,f=f,raid=raid,k=len(g),x=x,z=z,met=W,t=t_met,army=sum(st(v[0]) for v in us.values()),front=fs,fd=float(np.median([dist(b,us[u][1],us[u][2]) for u in front])) if front else 0,share=sum(got[u] for u in fr)/max(1,fs),nf=len(fr),back=float(np.median(back)) if back else None,ret=float(np.median(ret)) if ret else None,line=mv,eco=eco,dead=sum(1 for u in g if u not in U[late][1])/len(g),lost=sum(got[u] for u in came if u not in U[late][0])))
    return ev
def show(J):
    for n in dict.fromkeys(r['n'] for r in J):
        print(n)
        for r in [r for r in J if r['n']==n]: print('  %2d:%02d raid %5.0f (%2d) | army %6.0f, front %6.0f at %4.0f out | met by front %5.0f home %5.0f new %5.0f after %3s s | front: %3.0f%% came, back %5s, again forward %3s s, the rest moved %+5.0f | eco lost %4.0f, raid dead %3.0f%%, we lost %5.0f'%(r['f']//1800,r['f']//30%60,r['raid'],r['k'],r['army'],r['front'],r['fd'],r['met']['front'],r['met']['home'],r['met']['new'],'-' if r['t'] is None else '%.0f'%r['t'],100*r['share'],'-' if r['back'] is None else '%.0f'%r['back'],'-' if r['ret'] is None else '%.0f'%r['ret'],r['line'],r['eco'],100*r['dead'],r['lost']))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: J=[r for q in ex.map(one,[a.split('=') for a in sys.argv[2:]]) for r in q]
    json.dump(J,open(sys.argv[1],'w')); show(J)
