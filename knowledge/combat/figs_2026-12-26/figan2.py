import pickle,math,collections as C
P,S,H,X,O,team=pickle.load(open('fig.pkl','rb'))
FR=[(4840,5440),(7140,7710),(9880,10470),(12660,13150),(15040,15690),(16700,17300),(23030,23760),(24700,25300),(25560,26120)]
def at(u,f):
    for d in(0,1,2,3,-1,-2,-3):
        q=P.get(f-d,{}).get(u)
        if q: return q
hv=lambda h:(math.sin(h*math.pi/32768),math.cos(h*math.pi/32768))
HU=C.defaultdict(list)
for h in H: HU[h[1]].append(h[0])
dead={}
cum=C.Counter()
for h in H:
    cum[h[1]]+=h[3]
    if cum[h[1]]>=156 and h[1] not in dead: dead[h[1]]=h[0]
used=C.defaultdict(set)
sh=[]
for f,u,t in S:
    a,b=at(u,f),at(t,f)
    if not a or not b: continue
    dx,dz=b[0]-a[0],b[2]-a[2]; d=math.hypot(dx,dz) or 1
    ax,az=hv(b[5]); asp=math.degrees(math.acos(max(-1,min(1,(ax*dx+az*dz)/d))))   # 0 = target flies away from us, 180 = at us
    sx,sz=hv(a[5]); off=math.degrees(math.acos(max(-1,min(1,(sx*dx+sz*dz)/d))))
    hit=None; already=dead.get(t,10**9)<=f
    for i,h in enumerate(HU[t]):
        if i not in used[t] and f+3<=h<=f+45: hit=h; used[t].add(i); break
    dt=dead.get(t,10**9)
    sh.append(dict(f=f,u=u,t=t,d=d,asp=asp,off=off,hit=hit,gone=hit is None and f<dt<=f+36,already=already,team=team[u],vt=math.hypot(b[3],b[4])*30))
def tab(key,bins,rows=sh):
    for lo,hi in zip(bins,bins[1:]):
        r=[s for s in rows if lo<=s[key]<hi]
        if r: print(f"   {key} {lo}-{hi}: n={len(r)} hit {sum(s['hit'] is not None for s in r)/len(r):.2f} target already dying {sum(s['gone'] for s in r)/len(r):.2f} missed {sum(s['hit'] is None and not s['gone'] for s in r)/len(r):.2f}")
print(len(sh),'shots; hit',sum(s['hit'] is not None for s in sh),'gone',sum(s['gone'] for s in sh))
print('at one already going down',sum(s['already'] for s in sh),'shots by dead',sum(dead.get(s['u'],10**9)<s['f'] for s in sh))
sh=[s for s in sh if not s['already']]
tab('asp',[0,30,60,90,120,150,181]); tab('d',[0,150,300,450,600,700,1200]); tab('off',[0,10,20,30,45,60,90,181])
for a0,a1 in((0,60),(60,120),(120,181)):
    print(' aspect',a0,a1); tab('d',[0,200,400,550,700,900],[s for s in sh if a0<=s['asp']<a1])
pickle.dump(sh,open('figsh.pkl','wb'))
for n,(a,b) in enumerate(FR):
    ss=[s for s in sh if a<=s['f']<=b]
    f0=ss[0]['f']
    part=set(s['u'] for s in ss)|set(s['t'] for s in ss)
    c=[at(u,f0) for u in part if at(u,f0)]
    print(f"\n#{n+1} {f0//1800}:{f0/30%60:04.1f}")
    for t in(0,1):
        me=[u for u in part if team[u]==t]; m=[s for s in ss if s['team']==t]
        g=lambda k:sum(s[k] for s in m)/max(1,len(m))
        ho=sum(s['asp']>120 for s in m)/max(1,len(m)); tail=sum(s['asp']<60 for s in m)/max(1,len(m))
        L=sum(1 for u in me if dead.get(u,10**9)<b)
        # frames ready to fire but no shot (reload 0), per second alive
        row=[]
        for i in range(0,16):
            F=[(f0+i*30+k)//3*3 for k in(0,9,18,27)]
            al=[sum(1 for u in me if u in P.get(f,{}) and dead.get(u,10**9)>f) for f in F]
            rd=[sum(1 for u in me if u in P.get(f,{}) and P[f][u][7]==0) for f in F]
            shn=sum(1 for s in m if f0+30*i<=s['f']<f0+30*i+30)
            hn=sum(1 for s in m if s['hit'] and f0+30*i<=s['f']<f0+30*i+30)
            row.append(f"{al[0]}:{shn}/{hn}")
        pos=[at(u,f0) for u in me if at(u,f0)]
        print(f" T{t} in fight {len(me)} (at start {len(pos)}) lost {L} | shots {len(m)} hit {sum(s['hit'] is not None for s in m)/len(m):.2f} dying {sum(s['gone'] for s in m)/len(m):.2f} | head-on {ho:.2f} from behind {tail:.2f} dist {g('d'):.0f}")
        print('    alive:shots/hits each s ',' '.join(row))
