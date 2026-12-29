"""Where each GROUP is, by what is round it (not by which half of the map).  python groups.py <infolog> [side] [from_min] [to_min] [--rows]
place   IN base (8+ enemy buildings within 700) | EDGE (one within 600) | BEHIND (edge, on the far side of their base) | WRECKS (300+ metal of wrecks within 600) |
        MIDDLE (35-65% of the way between the two building fronts, within 1500 of the line between the bases) | TOP / BOTTOM (further off that line; also 'side') |
        APPROACH theirs / ours (nearer their / our front) | HOME (6+ of our buildings within 700; a tower or radar post alone is not home)
company enemy fighting metal-cost-free count within 900 / ours in the group : alone, weaker, even, stronger
motion  the group's middle over the last 6 s: toward them / back / across / still (< 40 elmos/s... under 60 in 6 s)"""
import sys,math,re,collections as C
AIR={'corbw','corveng','corvamp','corape','corsent','corshad','corhurc','corfink','corawac','corca','coraca','corvalk'}
NOT={'corcv','corck','corcom','cornecro','coracv','corack','cormlv'}
B=((3058,6431),(9230,5857))
def load(p):
    U={};PB=[];W={}
    for l in open(p,errors='replace'):
        i=l.find('[PU] ')
        if i>=0:
            f,t,r=l[i+5:].split(' ',2); d=U.setdefault((int(f),int(t)),[])
            for q in r.strip().split(';'): a=q.split(':'); d.append((int(a[0]),a[1],int(a[2]),int(a[3])))
            continue
        i=l.find('[PB] ')
        if i>=0: a=l[i+5:].split(); PB.append((int(a[0]),a[1],int(a[2]),int(a[3]),a[4],float(a[5]),float(a[6]))); continue
        i=l.find('[PW] ')
        if i>=0:
            f,r=l[i+5:].split(' ',1); d=W.setdefault(int(f),[])
            for q in r.strip().split(';'): a=q.split(':'); d.append(((int(a[0])+.5)*400,(int(a[1])+.5)*400,int(a[2])))
    return U,PB,W
def run(p,side=0,m0=3,m1=14,rows=False):
    U,PB,W=load(p); foe=1-side; home,fb=B[side],B[foe]
    ax,az=fb[0]-home[0],fb[1]-home[1]; L=math.hypot(ax,az); ux,uz=ax/L,az/L
    alive=[{},{}]; pi=0; fr=sorted({k[0] for k in U}); wr=[]; prev=[]; T=C.defaultdict(C.Counter); out=[]
    for f in fr:
        while pi<len(PB) and PB[pi][0]<=f:
            g=PB[pi]; pi+=1
            if g[1]=='+': alive[g[2]][g[3]]=(g[5],g[6])
            else: alive[g[2]].pop(g[3],None)
        if f in W: wr=W[f]
        us=[u for u in U.get((f,side),[]) if u[1] not in AIR|NOT]; en=[u for u in U.get((f,foe),[]) if u[1] not in AIR|NOT and u[1]!='corfav']
        E=list(alive[foe].values()); O=list(alive[side].values())
        if not E or not O: continue
        mx=sum(e[0] for e in E)/len(E); mz=sum(e[1] for e in E)/len(E)
        # their / our front along the line between the bases: the 90th percentile building
        al=lambda x,z:(x-home[0])*ux+(z-home[1])*uz
        fo=sorted(al(*b) for b in O if sum(abs(b[0]-q[0])<600 and abs(b[1]-q[1])<600 for q in O[:150])>=6 and abs(-(b[0]-home[0])*uz+(b[1]-home[1])*ux)<1500) or [0]; fe=sorted(al(*b) for b in E if abs(-(b[0]-home[0])*uz+(b[1]-home[1])*ux)<1500) or [L]
        F0,F1=fo[int(.9*(len(fo)-1))],fe[int(.1*(len(fe)-1))]
        left=set(range(len(us))); gs=[]
        while left:
            st=[left.pop()]; g=[]
            while st:
                i=st.pop(); g.append(us[i])
                n=[j for j in left if math.hypot(us[j][2]-us[i][2],us[j][3]-us[i][3])<=450]; left-=set(n); st+=n
            gs.append(g)
        now=[]
        for g in gs:
            x=sum(u[2] for u in g)/len(g); z=sum(u[3] for u in g)/len(g); ids={u[0] for u in g}
            nE=[math.hypot(x-e[0],z-e[1]) for e in E]; dE=min(nE); dO=min(math.hypot(x-e[0],z-e[1]) for e in O)
            a=al(x,z); off=-(x-home[0])*uz+(z-home[1])*ux; wm=sum(w[2] for w in wr if math.hypot(x-w[0],z-w[1])<=600)
            k=(a-F0)/max(1,F1-F0)
            if sum(d<700 for d in nE)>=8: pl='IN base'
            elif dE<600: pl='BEHIND' if al(x,z)>al(mx,mz)+500 else 'EDGE'
            elif wm>=300: pl='WRECKS '+('mid' if abs(off)<1500 else 'side')
            elif sum(math.hypot(x-e[0],z-e[1])<700 for e in O)>=6: pl='HOME'
            elif abs(off)>=1500: pl='SIDE theirs' if k>.5 else 'SIDE ours'
            elif .35<=k<=.65: pl='MIDDLE'
            else: pl='APPROACH theirs' if k>.65 else 'APPROACH ours'
            ne=sum(math.hypot(x-e[2],z-e[3])<=900 for e in en); nf=sum(u[1]!='corfav' for u in g) or .3*len(g)
            co='alone' if ne==0 else 'stronger' if nf>1.3*ne else 'weaker' if nf<.77*ne else 'even'
            q=[r for r in prev if r[0]<=f-180]; mo='new'
            if q:
                b=max((r for r in q[-1][1]),key=lambda r:len(r[0]&ids),default=None)
                if b and b[0]&ids:
                    dx,dz=x-b[1],z-b[2]; d=math.hypot(dx,dz); c=(dx*ux+dz*uz)/max(1,d)
                    mo='still' if d<60 else 'forward' if c>.5 else 'back' if c<-.5 else 'across'
            now.append((ids,x,z)); m=f//1800
            if m0<=m<m1:
                T[m][pl]+=len(g); T[m]['#'+pl]+=1; T[m]['~'+co]+=len(g); T[m]['>'+mo]+=len(g); T[m]['n']+=len(g)
                if rows and f%450==0 and len(g)>=2: out.append(f"{f//1800}:{f//30%60:02d} {len(g):3d} {pl:15s} {co:8s} {mo:7s} at {x:.0f},{z:.0f}  wrecks {wm}  theirs {ne}  "+' '.join(f'{b}{a}' for a,b in C.Counter(u[1] for u in g).most_common(3)))
        prev=[r for r in prev if r[0]>=f-270]+[(f,now)]
        T[f//1800]['snap']+=1
    P=['HOME','APPROACH ours','SIDE ours','MIDDLE','WRECKS mid','WRECKS side','APPROACH theirs','SIDE theirs','EDGE','BEHIND','IN base']
    print(p,'side',side); print('average units (separate groups) by place'); print('min  '+' '.join(f'{q[:10]:>11}' for q in P)+' |  alone weaker even stronger % | still forward back across %')
    for m in range(m0,m1):
        c=T.get(m)
        if not c or not c['n']: continue
        s=c['snap'];n=c['n']
        print(f'{m:2d}-{m+1:2d} '+' '.join(f"{c[q]/s:5.1f} ({c['#'+q]/s:.1f})" if c[q] else '          -' for q in P)+' | '+' '.join(f"{100*c['~'+k]/n:3.0f}" for k in('alone','weaker','even','stronger'))+' | '+' '.join(f"{100*c['>'+k]/n:3.0f}" for k in('still','forward','back','across')))
    if out: print('\n'.join(out))
if __name__=='__main__':
    a=[x for x in sys.argv[1:] if x[:2]!='--']; run(a[0],int(a[1]) if len(a)>1 else 0,int(a[2]) if len(a)>2 else 3,int(a[3]) if len(a)>3 else 14,'--rows' in sys.argv)
