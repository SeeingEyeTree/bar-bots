"""python raids.py <infolog> <raiding side> [from_min] [to_min] [--rows] : every raid from start to finish ([PU] / [PB] rows, one look every 3 s).
group   that side's ground fighters (scouts too) linked within 450; followed from look to look by the units it shares.
raid    such a group within 700 of a building of the other side (its forward towers and mexes count), holding under half of that side's ground metal while that is over 1,500 (else it is the army).
        It is over after 15 s with nobody within 900 of a building, or when all are dead.  Same units back later = a new raid ("again").
Per raid: when, units, metal; labs of theirs within 1500 and their tanks (metal) within 1200 at the entry; first answer = seconds until their tanks within 900 are worth half of it;
        killed = buildings and builders that died within 600 of a member; drew = the most of their ground metal within 1500 less what was there at the entry; lost; out = how it ended."""
import sys,json,math,collections as C
ST=json.load(open('knowledge/combat/unit_stats.json')); COST={}
AIR={'corbw','corveng','corvamp','corape','corsent_','corshad','corhurc','corfink','corawac','corca','coraca','corvalk'}
BLD={'corcv','corck','cornecro','coracv','corack','corca','coraca','cormlv'}; ARM_AIR={'armfig','armkam','armthund','armpeep','armhawk','armawac','armbrawl','armpnix','armlance','armblade','armatlas','armdfly','armsehak','armca','armaca'}      # (Armada and holiday toys: 2026-12-26, a game against a person)
ARM_BLD={'armck','armcv','armack','armacv','armca','armaca','armrectr','armmlv','armfark','armconsul'}; TOY={'xmasball%d_%d'%(a,b) for a in range(1,4) for b in range(1,7)}
AIR|=ARM_AIR; BLD|=ARM_BLD; NO=AIR|BLD|TOY|{'corcom','corvrad','corseer','armcom','armseer','armjam','armflea'}
LAB={'armlab','armvp','armap','armalab','armavp','armaap','armshltx','corlab','corvp','corap','coralab','coravp','coraap','corgant'}
import os
LIFE=int(os.environ.get('RAID_LIFE','450'))    # a building counts as killed once it stood 15 s: under fire the bots place the same frame again and again (2026-12-26, clock step 2; 0 = the old count)
def cost(n): return ST.get(n,{}).get('mass') or ST.get(n,{}).get('cost') or 100
def load(p):
    U=C.defaultdict(lambda:({},{})); B={}
    for l in open(p,errors='replace'):
        i=l.find('[P')
        if i<0: continue
        k,r=l[i:i+4],l[i+5:]
        if k=='[PU]':
            f,t,q=r.split(' ',2)
            for a in q.strip().split(';'): u,n,x,z=a.split(':'); U[int(f)][int(t)][int(u)]=(n,int(x),int(z))
        elif k=='[PB]':
            a=r.split()
            if a[1]=='+': B[a[3]]=[int(a[0]),10**9,int(a[2]),a[4],float(a[5]),float(a[6]),float(a[7])]
            elif a[3] in B: B[a[3]][1]=int(a[0])
    return U,B
def groups(us,R=450):
    ids=list(us); seen=set(); out=[]; cell=C.defaultdict(list)
    for u in ids: cell[(us[u][1]//R,us[u][2]//R)].append(u)
    for s in ids:
        if s in seen: continue
        seen.add(s); st=[s]; g=[]
        while st:
            u=st.pop(); g.append(u); n,x,z=us[u]
            for a in(-1,0,1):
                for b in(-1,0,1):
                    for w in cell.get((x//R+a,z//R+b),()):
                        if w not in seen and math.hypot(us[w][1]-x,us[w][2]-z)<=R: seen.add(w); st.append(w)
        out.append(g)
    return out
def run(p,s,m0,m1):
    U,B=load(p); e=1-s; F=[f for f in sorted(U) if m0*1800<=f<m1*1800]; act=[]; done=[]; was=set()
    for i,f in enumerate(F):
        us={u:v for u,v in U[f][s].items() if v[0] not in NO}; en=[v for v in U[f][e].values() if v[0] not in NO and v[0]!='corfav']
        bs=[b for b in B.values() if b[2]==e and b[0]<=f<b[1]]; grid=C.defaultdict(list)
        for b in bs: grid[(int(b[4])//900,int(b[5])//900)].append(b)
        nb=lambda x,z,r:any(math.hypot(b[4]-x,b[5]-z)<=r for a in(-1,0,1) for c in(-1,0,1) for b in grid.get((x//900+a,z//900+c),()))
        tot=sum(cost(v[0]) for v in us.values()); G=groups(us); used=set()
        near=lambda x,z,r:sum(cost(v[0]) for v in en if math.hypot(v[1]-x,v[2]-z)<=r)
        for r in act:
            live=[u for u in r['u'] if u in us]; r['live']=live
            if live:
                r['x'],r['z']=sorted(us[u][1] for u in live)[len(live)//2],sorted(us[u][2] for u in live)[len(live)//2]
                if any(nb(us[u][1],us[u][2],900) for u in live): r['last']=f
                q=near(r['x'],r['z'],1500); r['max']=max(r['max'],q)
                if r['ans'] is None and near(r['x'],r['z'],900)>=.5*r['m']: r['ans']=(f-r['f0'])//30
                r['path'].append((r['x'],r['z']))
        for g in G:
            m=sum(cost(us[u][0]) for u in g)
            inn=[u for u in g if nb(us[u][1],us[u][2],700)]
            if not inn or (tot>1500 and m>.5*tot): continue
            h=None
            for r in act:
                if len(set(g)&r['u'])>=.3*min(len(g),len(r['live']) or 1) and set(g)&r['u']: h=r; break
            if h: new=set(g)-h['u']; h['u']|=new; h['m']+=sum(cost(us[u][0]) for u in new); h['n']+=len(new); continue
            x,z=sorted(us[u][1] for u in g)[len(g)//2],sorted(us[u][2] for u in g)[len(g)//2]
            r=dict(f0=f,last=f,u=set(g),n=len(g),m=m,comp=dict(C.Counter(us[u][0] for u in g).most_common(4)),x=x,z=z,x0=x,z0=z,labs=sum(b[3] in LAB and math.hypot(b[4]-x,b[5]-z)<1500 for b in bs),
                   at=near(x,z,1200),st=near(x,z,1500),max=near(x,z,1500),ans=None,path=[(x,z)],live=g,kb=0,kc=0,kv=0,again=len(set(g)&was)>=.5*len(g),lost=0)
            act.append(r)
        nx=F[i+1] if i+1<len(F) else None
        if nx:
            for r in act:
                P=[us[u][1:] for u in r['live']]; hit=lambda x,z:any(math.hypot(x-a,z-b)<=600 for a,b in P)
                for b in B.values():
                    if b[2]==e and f<b[1]<=nx and b[1]-b[0]>=LIFE and hit(b[4],b[5]) and not b[3].startswith('cordrag') : r['kb']+=1; r['kv']+=b[6]
                for u,v in U[f][e].items():
                    if v[0] in BLD and u not in U[nx][e] and hit(v[1],v[2]): r['kc']+=1; r['kv']+=cost(v[0])
        for r in act:
            r['lost']=r['n']-len(r['live'])
        for r in [r for r in act if not r['live'] or f-r['last']>450 or not nx]:
            act.remove(r); r['f1']=r['last'] if r['live'] else f; r['out']='dead' if not r['live'] else 'left' if nx else 'open'; was|=r['u']; done.append(r)
    return done
def show(D):
    t=lambda f:'%d:%02d'%(f//1800,f//30%60)
    for r in sorted(D,key=lambda r:r['f0']): print('  %s-%s %-5s n %2d (%4d) %s at %d,%d%s | labs %d, their tanks there %d | answer %s | killed %d bld %d cons (%d) | drew %d | lost %d | %s'%(t(r['f0']),t(r['f1']),'again' if r['again'] else '',r['n'],r['m'],r['comp'],r['x0'],r['z0'],'',r['labs'],r['at'],'%ds'%r['ans'] if r['ans'] is not None else 'none',r['kb'],r['kc'],r['kv'],r['max']-r['st'],r['lost'],r['out']))
def summ(n,D):
    k=max(1,len(D)); a=sorted(r['ans'] for r in D if r['ans'] is not None); dur=sorted((r['f1']-r['f0'])/30 for r in D)
    print('%-20s raids %3d  hit something %3d%%  bld %4d cons %3d worth %6d | lost metal ~%6d | answered %3d%%, median %s s | length %.0f s | all dead %3d%%'%(n,len(D),100*sum(r['kb']+r['kc']>0 for r in D)/k,sum(r['kb'] for r in D),sum(r['kc'] for r in D),sum(r['kv'] for r in D),sum(r['m']*r['lost']/r['n'] for r in D),100*len(a)/k,a[len(a)//2] if a else '-',dur[len(dur)//2] if dur else 0,100*sum(r['out']=='dead' for r in D)/k))
if __name__=='__main__':
    A=[a for a in sys.argv[1:] if a!='--rows']; D=run(A[0],int(A[1]),float(A[2]) if len(A)>2 else 3,float(A[3]) if len(A)>3 else 12)
    if '--rows' in sys.argv: show(D)
    summ(A[0].replace('\\','/').split('/')[-2][-19:]+' s'+A[1],D)
