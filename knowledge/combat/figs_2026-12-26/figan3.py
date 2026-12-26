import pickle,math,json,collections as C
P,S,H,X,O,team=pickle.load(open('fig.pkl','rb')); 
exec(open('figan2.py').read().split("used=C")[0].split("pickle.load(open('fig.pkl','rb'))")[1])
dead={};cum=C.Counter()
for h in H:
    cum[h[1]]+=h[3]
    if cum[h[1]]>=156 and h[1] not in dead: dead[h[1]]=h[0]
ORD=[]
for r in json.load(open('figord2.json')):
    c=r['d'].get('command') or {}
    if not isinstance(c,dict): continue
    o=c.get('options') or {}
    if r['n']=='COMMAND': ids=r['ids']; nm=c.get('cmdName'); p=c.get('params') or []; alt=o.get('ALT_KEY')
    elif r['n']=='AICOMMANDS': ids=r['d'].get('unitIds') or []; nm='AI%s'%r['d'].get('refCmdId'); p=[]; alt=None
    else: continue
    tt=C.Counter(team[i] for i in ids if i in team)
    if tt: t=tt.most_common(1)[0][0]; ORD.append((r['t']*30,t,tt[t],nm,alt,p,ids))
sh=[s for s in S if at(s[1],s[0]) and at(s[2],s[0])]
for n,(a,b) in enumerate(FR):
    ss=[s for s in sh if a<=s[0]<=b]; f0=ss[0][0]
    part=set(s[1] for s in ss)|set(s[2] for s in ss)
    print(f"\n=== #{n+1} {f0//1800}:{f0/30%60:04.1f}")
    al=lambda t,f:[at(u,f) for u in part if team[u]==t and dead.get(u,1e9)>f and at(u,f)]
    cen=lambda q:(sum(p[0] for p in q)/len(q),sum(p[2] for p in q)/len(q))
    for df in(-60,-15):
        c0,c1=cen(al(0,f0+df)),cen(al(1,f0+df)); dx,dz=c1[0]-c0[0],c1[1]-c0[1]; D=math.hypot(dx,dz); dx/=D;dz/=D
        for t in(0,1):
            q=al(t,f0+df); c=cen(q); sg=1 if t==0 else -1
            lat=[(p[0]-c[0])*-dz+(p[2]-c[1])*dx for p in q]; dep=[(p[0]-c[0])*dx+(p[2]-c[1])*dz for p in q]
            sdv=lambda v:(sum(x*x for x in v)/len(v))**.5
            face=sum(hv(p[5])[0]*dx*sg+hv(p[5])[1]*dz*sg for p in q)/len(q)
            print(f"  {df/30:+.1f}s T{t} n={len(q)} apart {D:.0f} width {max(lat)-min(lat):.0f} (sd {sdv(lat):.0f}) depth {max(dep)-min(dep):.0f} (sd {sdv(dep):.0f}) facing {face:+.2f} speed {sum(math.hypot(p[3],p[4]) for p in q)/len(q)*30:.0f} height {sum(p[1] for p in q)/len(q):.0f}")
    # guns on: enemies in front (<=30 deg... shot angles mostly <45) within 700
    line=[]
    for i in range(-1,14):
        f=(f0+i*30)//3*3; q=[al(0,f),al(1,f)]; r=[]
        for t in(0,1):
            on=0;be=0
            for p in q[t]:
                x,z=hv(p[5]); ok=False
                for e in q[1-t]:
                    d=math.hypot(e[0]-p[0],e[2]-p[2])
                    if d<=700 and (x*(e[0]-p[0])+z*(e[2]-p[2]))>=.8*d: ok=True;break
                on+=ok
            r.append(f"{on}/{len(q[t])}")
        line.append(f"{i:+d}s {r[0]} v {r[1]}")
    print("  gun on somebody, T0 v T1:",' | '.join(line))
    for t in(0,1):
        v=[s for s in ss if team[s[1]]==t and s[0]<=f0+45]; u=len(set(s[2] for s in v))
        k=sum(1 for d,fr in dead.items() if team[d]==1-t and f0<=fr<=f0+120); k2=sum(1 for d,fr in dead.items() if team[d]==1-t and f0+120<fr<=b)
        print(f"  T{t}: first 1.5 s {len(v)} shots at {u} targets; kills first 4 s {k}, after {k2}")
    for o in ORD:
        if f0-150<=o[0]<=f0+420:
            c=cen(al(o[1],int(o[0]))) if al(o[1],int(o[0])) else (0,0); e=al(1-o[1],int(o[0])); ec=cen(e) if e else (0,0)
            g=''
            if o[5] and len(o[5])>=3 and o[3] in('MOVE','FIGHT'):
                gx,gz=o[5][0]-c[0],o[5][2]-c[1]; dx,dz=ec[0]-c[0],ec[1]-c[1]; D=math.hypot(dx,dz) or 1
                g=f"goal {math.hypot(gx,gz):.0f} away, {(gx*dx+gz*dz)/D:.0f} toward / {(gx*-dz+gz*dx)/D:.0f} side (enemy {D:.0f} away)"
            print(f"    {(o[0]-f0)/30:+.1f}s T{o[1]} x{o[2]} {'ALT ' if o[4] else ''}{o[3]} {g}")
print('\n#### last orders of each side before the fight, and waste')
for n,(a,b) in enumerate(FR):
    ss=[s for s in sh if a<=s[0]<=b]; f0=ss[0][0]
    for t in(0,1):
        l=[o for o in ORD if o[1]==t and o[0]<=f0][-3:]
        v=[s for s in ss if team[s[1]]==t]; wasted=late=0; sc=C.Counter()
        for f,u,g in v:
            if dead.get(g,1e9)<=f: late+=1
            sc[g]+=1
        k=sum(1 for d,fr in dead.items() if team[d]==1-t and a<=fr<=b)
        # simultaneous: missiles already flying at the target when this one was fired (last 20 frames)
        ov=sum(1 for i,(f,u,g) in enumerate(v) if sum(1 for q in v if q[2]==g and f-20<=q[0]<f or q[2]==g and q[0]==f and q[1]<u)>=2)
        print(f"#{n+1} T{t}: shots {len(v)} kills {k} = {len(v)/max(1,k):.1f} a kill; fired at one with 2+ missiles on the way {ov/len(v):.0%}, at a falling one {late/len(v):.0%} | last orders", [f"{(o[0]-f0)/30:.0f}s x{o[2]} {'ALT ' if o[4] else ''}{o[3]}" for o in l])
