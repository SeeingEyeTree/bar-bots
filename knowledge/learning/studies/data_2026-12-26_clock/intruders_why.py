"""Why flank_guard let a known group in: its own rules on the recordings (study 2026-12-26_map_control.md section 7).   python .../intruders_why.py FOGDIR [FOGDIR]   (reads FOGDIR/in.json)
For each look from "known" to "entered":  front = its rule calls the raid the main group's own fight;  away = not coming closer (and not within 500);  far = over 75 s off;
else could the Incisors / Brutes meet it on the way it REALLY went: enough (1x its metal), some, none; loose = not in the body; all = every tank of ours"""
import sys,os,json,math,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run, raids as R, paths as Q, hold as H
LEAD=('corgator','corraid'); out=collections.Counter(); n=0
for d in sys.argv[1:]:
    J=[r for r in json.load(open(d+'/in.json')) if r['n'][0] in 'vn' and r['known']>=15 and not(r['met'] is not None and r['met']<=5)]
    for name in sorted({r['n'] for r in J}):
        U,B=R.load(os.path.join(d,name,'infolog.txt')); F=sorted(U)
        com=lambda s:next((q[4],q[5]) for q in sorted(B.values(),key=lambda q:q[0]) if q[2]==s)
        fx,fz=com(1)
        for r in (r for r in J if r['n']==name):
            f1=r['f']; en={u:v for u,v in U[f1][1].items() if Q.tank(v[0])}; g=[]
            for q in R.groups(en):
                x,z=Q.med([en[u] for u in q])
                if math.hypot(x-r['x'],z-r['z'])<5: g=q
            C=collections.Counter(); best=[0,0,0]
            for f in [f for f in F if f1-r['known']*30<=f<=f1]:
                L=[U[f][1][u] for u in g if u in U[f][1]]
                if not L: continue
                x,z=Q.med(L); b=[(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f<q[1]]; base=min(math.hypot(a-x,c-z) for a,c in b); hx,hz=sum(a for a,c in b)/len(b),sum(c for a,c in b)/len(b)
                L_=math.hypot(fx-hx,fz-hz); ax,az=(fx-hx)/L_,(fz-hz)/L_; us={u:v for u,v in U[f][0].items() if v[0] in LEAD}; al={u:v for u,v in U[f][0].items() if Q.tank(v[0])}
                bd=max(R.groups(us),key=len) if us else []; k=max(0,F.index(f)-1); o=[U[F[k]][1][u] for u in g if u in U[F[k]][1]]; px,pz=Q.med(o) if o else (x,z)
                sp=math.hypot(x-px,z-pz)/max(1,(f-F[k])/30); D0=math.hypot(hx-x,hz-z); near=(math.hypot(hx-px,hz-pz)-D0)/max(1,(f-F[k])/30); front=False
                if len(bd)>=3:
                    bx,bz=Q.med([us[u] for u in bd]); ex,ez=x-bx,z-bz; front=math.hypot(ex,ez)<=1300 or (x-hx)*ax+(z-hz)*az>(bx-hx)*ax+(bz-hz)*az and abs(-ex*az+ez*ax)<=1300
                m=sum(H.M(v[0]) for v in L); fut=[(q,Q.med([U[q][1][u] for u in g if u in U[q][1]])) for q in F if f<=q<=f1+240 and any(u in U[q][1] for u in g)]
                def can(P,skip=()): return sum(H.M(v[0]) for u,v in P.items() if u not in skip and any((math.hypot(v[1]-a,v[2]-c)-250)/(Q.sp(v[0])*.85)<=(q-f)/30+4 for q,(a,c) in fut))/m
                c=(can(us,set(bd)),can(us),can(al)); best=[max(p,q) for p,q in zip(best,c)]
                C['front' if front else 'away' if base>500 and not(sp>10 and near>.3*sp) else 'far' if base/max(20,sp)>75 else 'enough' if c[1]>=1 else 'some' if c[1]>.1 else 'none']+=1
            n+=1; T=sum(C.values()); out[C.most_common(1)[0][0]]+=1
            print('%-8s %2d:%02d %5d metal, eco lost %5d | %s | could meet it: loose %.1f, + body %.1f, any tank %.1f'%(name,f1//1800,f1//30%60,r['m'],r['eco'],', '.join('%s %d%%'%(k,100*v/T) for k,v in C.most_common()),*best))
print(n,dict(out))
