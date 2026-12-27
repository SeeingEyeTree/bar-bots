# a raid followed from its first look: who is in gun range of whom, every 3 s, hp left of the raid
import sys,math,json; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import clock_run as K, raids as R, paths as Q
s=json.load(open('knowledge/combat/unit_stats.json')); s=s.get('units',s)
def rg(n):
    q=s.get(n) or {}; r=q.get('range') or q.get('maxrange')
    if isinstance(r,dict): r=max(r.values())
    return r or 250
def follow(name,p,f0,secs,gap=700,verbose=1):
    U,B=R.load(p); F=sorted(U); T=lambda f,k:{u:v for u,v in U[f][k].items() if Q.tank(v[0])}; b=[(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f0<q[1]]
    f=min(F,key=lambda x:abs(x-f0)); cx=sum(x for x,_ in b)/len(b); E=T(f,1); near=lambda v:min(math.hypot(v[1]-x,v[2]-z) for x,z in b)<=1300 and sum(math.hypot(v[1]-x,v[2]-z)<=2300 for x,z in b)>=20; g={u for u,v in E.items() if near(v)}
    ch=True
    while ch:
        ch=False
        for u,v in E.items():
            if u not in g and any(math.hypot(v[1]-E[w][1],v[2]-E[w][2])<=500 for w in g): g.add(u); ch=True
    n0=len(g); fs=[q for q in F if f<=q<=f+secs*30]; tot_n=tot_i=tot_c=0; st=K.ms
    print(name,'raid',n0,'sample',next(iter(E.values())) if E else '')
    for q in fs:
        e={u:v for u,v in T(q,1).items() if u in g}; o=T(q,0)
        if not e: print('   all dead after %ds'%((q-f)/30)); break
        d={u:min(math.hypot(v[1]-w[1],v[2]-w[2]) for w in e.values()) for u,v in o.items()}
        nr=sum(st(o[u][0]) for u in d if d[u]<=gap); inn=sum(st(o[u][0]) for u in d if d[u]<=rg(o[u][0])); th=sum(st(v[0]) for v in e.values() if min([math.hypot(v[1]-w[1],v[2]-w[2]) for w in o.values()] or [9e9])<=rg(v[0]))
        tot_n+=nr; tot_i+=inn; tot_c+=th
        if verbose: print('   +%2ds raid left %2d (%5.0f) ours near %6.0f, in range %5.0f | theirs in range of us %5.0f'%((q-f)/30,len(e),sum(st(v[0]) for v in e.values()),nr,inn,th))
    print('   %s: of our strength within %d, in gun range %.0f%% over the raid'%(name,gap,100*tot_i/max(1,tot_n)))
if __name__=='__main__':
    for a in sys.argv[1:]:
        n,p,t=a.split('|')[:3]; m,c=t.split(':'); follow(n,p,(int(m)*60+int(c))*30,60)
